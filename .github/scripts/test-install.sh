#!/usr/bin/env bash
# End-to-end run of install.sh into the current $HOME, which must be a fresh
# user's: CI creates one per job. Checks what the installer promises, not just
# its exit status.
#
#   full    Arch: packages, yay and the AUR too, then every command the
#           configs call must resolve
#   no-pkg  any distro: no pacman, so configs, Firefox and helper scripts only

set -Eeuo pipefail

mode=${1:-}
case $mode in
    full | no-pkg) ;;
    *) echo "usage: $0 full|no-pkg" >&2; exit 2 ;;
esac

repo=$(realpath "$(dirname "$(realpath "$0")")/../..")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

backups=$HOME/.dotfiles_backups
profile=$HOME/.config/mozilla/firefox/ci.default
export PATH=$HOME/.local/bin:$PATH

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "ok: $*"; }

# install <log> <args...>: run the installer, keep its output in <log>,
# show it, and return its status.
install() {
    local log="$work/$1"
    shift
    echo "::group::install.sh $*"
    local status=0
    "$repo/install.sh" "$@" </dev/null >"$log" 2>&1 || status=$?
    cat "$log"
    echo "::endgroup::"
    return "$status"
}

run_dirs() {
    find "$backups" -mindepth 1 -maxdepth 1 -name '[0-9]*' 2>/dev/null | wc -l
}

# --- Before the first run: a user with their own config and Firefox profile

mkdir -p "$HOME/.config/mako" "$profile"
echo '# ci: user original' >"$HOME/.config/mako/config"
: >"$profile/prefs.js"
echo 'user_pref("ci.keep", true);' >"$profile/user.js"

# --- A non-terminal stdin without --defaults is refused

if install refused.log --skip-deps; then
    fail "install.sh ran with a non-terminal stdin and no --defaults"
fi
grep -q 'stdin is not a terminal' "$work/refused.log" ||
    fail "refusal without the 'stdin is not a terminal' message"
pass "non-terminal stdin without --defaults is refused"

args=(--defaults --skip-shell)
# Fedora has dnf, so a real run here would install the desktop. This job
# checks configs. A separate dry run below checks that Fedora would use dnf.
fedora=false
[[ -f /etc/fedora-release ]] && fedora=true

# --- Dry run changes nothing

install dry.log --dry-run "${args[@]}" || fail "dry run exited $?"
if [[ $fedora == true ]]; then
    grep -q 'DRY-RUN: Would run dnf install' "$work/dry.log" ||
        fail "Fedora dry run did not plan a dnf install"
    pass "Fedora dry run plans dnf install"
fi
[[ ! -e $HOME/.config/kitty && ! -e $HOME/.local/bin ]] ||
    fail "dry run wrote configs or scripts"
[[ $(<"$profile/user.js") == 'user_pref("ci.keep", true);' ]] ||
    fail "dry run changed user.js"
pass "dry run changes nothing"

# --- Real run

if [[ $mode == no-pkg && $fedora == true ]]; then
    args+=(--no-pkg)
fi

install first.log "${args[@]}" || fail "install.sh exited $?"
if [[ $mode == no-pkg && $fedora == false ]]; then
    grep -q 'pacman not found' "$work/first.log" ||
        fail "no pacman, yet the package steps were not skipped"
fi
if [[ $mode == no-pkg && $fedora == true ]]; then
    grep -q 'Skipping dependency installation' "$work/first.log" ||
        fail "Fedora --no-pkg did not skip package installation"
fi
pass "install.sh exits 0"

while IFS= read -r -d '' rel; do
    [[ -f $HOME/.config/$rel ]] || fail "not installed: ~/.config/$rel"
done < <(find "$repo/config" -type f -printf '%P\0')
pass "every file in config/ is in ~/.config"

[[ ! -e $HOME/.config/hypr/hyprland.conf ]] ||
    fail "legacy hyprland.conf was installed"

if grep -rnE '@(base0[0-9A-F]|zed_[a-z_]+)@' "$HOME/.config"; then
    fail "theme placeholders left unrendered"
fi
grep -q '@DEFAULT_AUDIO_SINK@' "$HOME/.config/hypr/hyprland.lua" ||
    fail "wpctl's @DEFAULT_AUDIO_SINK@ was substituted"
if grep -nE '@(monitors|terminal|file_manager|launcher|browser|messenger|kb_layout|kb_options|lid_switch_binds|extra_config|cursor_size|cursor_theme)@' \
    "$HOME/.config/hypr/hyprland.lua"; then
    fail "host-profile placeholders left unrendered"
fi
pass "theme placeholders rendered, others kept"

for script in "$repo"/bin/*; do
    [[ -x $HOME/.local/bin/${script##*/} ]] ||
        fail "not installed or not executable: ~/.local/bin/${script##*/}"
done
pass "helper scripts installed"

grep -qx '# ci: user original' "$backups/original/config/mako/config" ||
    fail "the user's own mako config was not kept in original/"
pass "the user's original config is kept"

grep -qF 'user_pref("ci.keep", true);' "$profile/user.js" ||
    fail "user.js lost the user's own pref"
grep -qxF '// BEGIN dotfiles: firefox.txt' "$profile/user.js" ||
    fail "firefox.txt block missing from user.js"
pass "Firefox user.js written, user's prefs kept"

# --- Helper scripts run outside a session

status=0
on-ac || status=$?
(( status <= 1 )) || fail "on-ac exited $status"
pass "on-ac runs"
# Outside a session it modesets every live Hyprland: only where there is none.
if ! compgen -G '/run/user/*/hypr' >/dev/null; then
    env -u HYPRLAND_INSTANCE_SIGNATURE display-power-mode ||
        fail "display-power-mode exited $? outside a session"
    pass "display-power-mode runs outside a session"
fi

# --- Full install: everything the configs call by name resolves

if [[ $mode == full ]]; then
    luac -p "$HOME/.config/hypr/hyprland.lua" || fail "hyprland.lua does not parse"
    pass "hyprland.lua parses"

    # First word of every command hyprland.lua starts: exec_cmd("...") and
    # exec_cmd(var) with var a string local. `a; b`, `a | b`, `a && b` are
    # split into a and b.
    lua=$HOME/.config/hypr/hyprland.lua
    mapfile -t lua_vars < <(grep -oE 'exec_cmd\([A-Za-z_]+\)' "$lua" | sed -E 's/^exec_cmd\(|\)$//g' | sort -u)
    for var in "${lua_vars[@]}"; do
        grep -qE "^local $var *= *\"[^\"]+\"" "$lua" || fail "exec_cmd($var): no string local $var"
    done
    mapfile -t lua_cmds < <(
        {
            grep -oE 'exec_cmd\("[^"]+"' "$lua"
            for var in "${lua_vars[@]}"; do
                grep -oE "^local $var *= *\"[^\"]+\"" "$lua"
            done
        } | sed -E 's/^[^"]*"//; s/"$//; s/(;|\||&&)/\n/g' |
            awk 'NF { print $1 }' | sort -u
    )
    # hypridle.conf, waybar and wlogout, by hand: shell syntax there
    cmds=(
        "${lua_cmds[@]}"
        Hyprland hyprctl hyprlock pidof loginctl brightnessctl systemctl
        playerctl wpctl pavucontrol cliphist wl-copy magick sqlite3 fish yay
    )
    missing=()
    for cmd in "${cmds[@]}"; do
        command -v "$cmd" >/dev/null || missing+=("$cmd")
    done
    (( ${#missing[@]} == 0 )) || fail "configs call commands that are not installed: ${missing[*]}"
    pass "all ${#cmds[@]} commands resolve: ${cmds[*]}"

    [[ -f /usr/lib/systemd/user/hyprpolkitagent.service ]] ||
        fail "hyprpolkitagent.service, started by hyprland.lua, is missing"
    pass "hyprpolkitagent user unit present"

    for family in 'JetBrains Mono' 'JetBrainsMono Nerd Font'; do
        fc-list : family | grep -qF "$family" || fail "font not installed: $family"
    done
    pass "fonts the configs name are installed"

    zed-recent-projects || fail "zed-recent-projects exited $?"
    entry=$HOME/.local/share/applications/dev.zed.Zed.desktop
    grep -q '^Exec=' "$entry" || fail "zed-recent-projects wrote no usable $entry"
    pass "zed-recent-projects shadows Zed's desktop entry"
fi

# --- Second run: nothing to do, nothing backed up

before=$(run_dirs)
install second.log --defaults --skip-shell --no-pkg || fail "second run exited $?"
grep -qF "Already up to date: $HOME/.config" "$work/second.log" ||
    fail "second run changed configs"
grep -qF "Already up to date: $HOME/.local/bin" "$work/second.log" ||
    fail "second run changed scripts"
grep -qF 'Firefox preferences already up to date' "$work/second.log" ||
    fail "second run rewrote user.js"
(( $(run_dirs) == before )) || fail "second run made a backup of unchanged files"
pass "second run is a no-op"

# --- A local edit to a managed file is backed up, then replaced

echo '# ci: local edit' >>"$HOME/.config/kitty/kitty.conf"
install third.log --defaults --only-configs || fail "--only-configs exited $?"
if grep -q '# ci: local edit' "$HOME/.config/kitty/kitty.conf"; then
    fail "the edited kitty.conf was not replaced"
fi
grep -rqx '# ci: local edit' "$backups"/[0-9]*/config/kitty/kitty.conf ||
    fail "the edited kitty.conf was not backed up"
[[ ! -e $backups/original/config/kitty/kitty.conf ]] ||
    fail "a file the installer wrote was taken for the user's original"
pass "local edits are backed up before being replaced"

echo "All install checks passed ($mode)"
