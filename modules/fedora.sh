# shellcheck shell=bash

# Fedora package installation.
#
# Fedora 45 does not ship Hyprland. The Hyprland wiki points at the
# lionheartp/Hyprland COPR, which publishes current Fedora builds. Official
# RPMs are used for everything that COPR is not required for.

# Named by https://wiki.hypr.land/Getting-Started/Installation/ for Fedora.
readonly FEDORA_HYPR_COPR="lionheartp/Hyprland"

fedora_repoquery() {
    dnf -q repoquery --available "$1" 2>/dev/null | grep -q .
}

fedora_enable_hypr_copr() {
    # A dry run must not refresh repodata. The real install checks below.
    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would enable COPR $FEDORA_HYPR_COPR when hyprland is not already available"
        return 0
    fi

    if fedora_repoquery hyprland; then
        log_info "hyprland is already available from the enabled repos"
        return 0
    fi

    log_warn "Fedora's official repos do not ship Hyprland (removed before Fedora 45)"
    if ! confirm "Enable the COPR ${FEDORA_HYPR_COPR} for Hyprland and the tools around it?"; then
        log_error "Hyprland cannot be installed without that COPR or another repo you enable yourself"
        return 1
    fi

    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would enable COPR $FEDORA_HYPR_COPR"
        return 0
    fi

    if ! rpm -q dnf5-plugins >/dev/null 2>&1 && ! rpm -q dnf-plugins-core >/dev/null 2>&1; then
        log_info "Installing dnf5-plugins so COPR repositories can be enabled"
        sudo dnf install -y dnf5-plugins
    fi

    sudo dnf copr enable -y "$FEDORA_HYPR_COPR"
}

# dnf install, then upgrade the same names so a later run picks up updates
# without upgrading the rest of the system.
fedora_install_set() {
    local label="$1"
    shift
    local packages=("$@")

    if ((${#packages[@]} == 0)); then
        return 0
    fi

    log_info "$label: ${packages[*]}"

    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would run dnf install ${packages[*]}"
        return 0
    fi

    local dnf_flags=(-y --setopt=install_weak_deps=False)
    if ! sudo dnf install "${dnf_flags[@]}" "${packages[@]}"; then
        log_error "dnf install failed ($label)"
        return 1
    fi
    if ! sudo dnf upgrade "${dnf_flags[@]}" "${packages[@]}"; then
        log_error "dnf upgrade failed ($label)"
        return 1
    fi
}

install_fedora_packages() {
    if ! command -v dnf >/dev/null 2>&1; then
        log_error "dnf not found"
        return 1
    fi

    # The Lua config, hypridle and Waybar call these by name. wlogout is a
    # normal Fedora package. Hyprland itself comes from the COPR above.
    # hyprshot's RPM requires grim, slurp and notify-send; they are listed
    # so a later run still installs them if that dependency line changes.
    local desktop_packages=(
        git
        curl
        unzip
        ca-certificates
        hyprland
        hyprlock
        hypridle
        hyprpolkitagent
        hyprpicker
        hyprshot
        xdg-desktop-portal
        xdg-desktop-portal-hyprland
        xdg-desktop-portal-gtk
        waybar
        wofi
        gcc
        meson
        ninja-build
        pkgconf-pkg-config
        gtk3-devel
        wayland-devel
        cpio
        mako
        wlogout
        kitty
        awww
        thunar
        gvfs
        gvfs-mtp
        tumbler
        xfconf
        cliphist
        wl-clipboard
        # wl-copy calls xdg-mime (weak dep of wl-clipboard, skipped above) to
        # detect binary/image MIME types when --type is omitted.
        xdg-utils
        grim
        slurp
        libnotify
        jq
        brightnessctl
        playerctl
        pavucontrol
        wireplumber
        pipewire
        pipewire-pulseaudio
        pipewire-alsa
        qt5ct
        qt6ct
        kvantum
        qt5-qtwayland
        qt6-qtwayland
        fish
        firefox
        power-profiles-daemon
        upower
        NetworkManager
        NetworkManager-wifi
        bluez
        blueman
        polkit
        greetd
        tuigreet
        mesa-dri-drivers
        xorg-x11-server-Xwayland
        jetbrains-mono-fonts
        google-noto-sans-fonts
        google-noto-color-emoji-fonts
        papirus-icon-theme
        adw-gtk3-theme
        ImageMagick
        sqlite
        policycoreutils-python-utils
        gsettings-desktop-schemas
    )

    # Nice to have. A missing name must not fail the desktop transaction.
    # satty is the annotate step of one screenshot bind. Fedora 45 and the
    # Hyprland COPR do not ship it (checked 2026-12-04). bibata is the cursor
    # theme the config names; Hyprland falls back when the theme is absent.
    local optional_packages=(
        chromium
        fastfetch
        bibata-cursor-themes
        satty
    )

    log_info "Checking Fedora packages..."
    log_info "Packages: ${desktop_packages[*]}"

    if ! confirm "Install these packages with dnf?"; then
        log_info "Package installation skipped by user"
        return 0
    fi

    fedora_enable_hypr_copr

    if [[ "$DRY_RUN" == true ]]; then
        log_info "DRY-RUN: Would run dnf install ${desktop_packages[*]}"
        return 0
    fi

    fedora_install_set "Desktop packages" "${desktop_packages[@]}"
    bash "$SOURCE_DIR/system/wofi/build.sh" \
        || log_warn "Patched Wofi build failed; using the Fedora package unless a previous build is installed"

    local optional=()
    local name
    for name in "${optional_packages[@]}"; do
        if fedora_repoquery "$name"; then
            optional+=("$name")
        else
            log_warn "Optional package is not in the enabled repos: $name"
        fi
    done
    if ((${#optional[@]} > 0)); then
        fedora_install_set "Optional packages" "${optional[@]}" \
            || log_warn "Some optional packages were not installed"
    fi

    # The bar and the terminal name this family. Fedora has no Nerd Font RPM
    # for it; the checksummed release in fonts/ is the same one Arch's
    # optional font step uses.
    if ! fc-list : family 2>/dev/null | grep -q 'JetBrainsMono Nerd Font'; then
        log_info "Installing JetBrainsMono Nerd Font from the pinned Nerd Fonts release"
        install_nerd_font_zips JetBrainsMono
    else
        log_info "JetBrainsMono Nerd Font is already installed"
    fi
}
