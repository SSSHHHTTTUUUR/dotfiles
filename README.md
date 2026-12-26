# Dotfiles for Hyprland

<p align="center">
  <a href="https://github.com/SSSHHHTTTUUUR/dotfiles/stargazers">
    <img src="https://img.shields.io/github/stars/SSSHHHTTTUUUR/dotfiles?style=for-the-badge&color=blue">
  </a>
  <a href="https://github.com/SSSHHHTTTUUUR/dotfiles/commits/main">
    <img src="https://img.shields.io/github/last-commit/SSSHHHTTTUUUR/dotfiles?style=for-the-badge&color=blue">
  </a>
</p>

**Personal Hyprland desktop for Fedora, with the same installer still able to set up Arch.** Configs are the current ones from the Nix setup (Lua session, Zed Ayu Dark, supervised clipboard and idle units), applied with files, packages and systemd instead of Nix.

![Screenshot](data/screenshot.png)

Nix is not required.

## Install Fedora, then the desktop

1. Install [Fedora 45](https://fedoraproject.org/) (the current stable release) from the Everything netinstall and pick the minimal environment. Do not install a desktop environment.
2. Create your user, give it `sudo`, and log in on a TTY.
3. Clone and run:

```bash
git clone https://github.com/SSSHHHTTTUUUR/dotfiles
cd dotfiles
./install.sh --dry-run   # preview, changes nothing
./install.sh
```

The package step uses DNF5. Fedora 45 does not ship Hyprland, so that step offers the COPR the [Hyprland wiki](https://wiki.hypr.land/Getting-Started/Installation/) names for Fedora, `lionheartp/Hyprland` (Hyprland 0.57.x, which speaks the Lua session). The rest of the required set is official RPMs, including `NetworkManager-wifi` for a minimal install. Answer yes to the display-manager question: greetd on VT 1 starts Hyprland on the next boot. Reboot, sign in at tuigreet.

Satty and the Bibata cursor theme are optional: the installer adds them when an enabled repo has them, and warns when it does not. The annotate shortcut and the cursor name stay in the config either way. Telegram is the `Super+T` binding and has no Fedora RPM in this installer; install that client yourself if you use the binding.

Arch is the same command. There the package step is `pacman` plus `yay` for `wlogout`, and the installer does not replace a display manager you already have.

`--defaults` answers every question with its default and never reboots. It needs a terminal or it refuses to run, and the system steps need passwordless `sudo` (a normal interactive run prompts instead).

## What gets installed

| Step | What it does | Skip with |
|------|--------------|-----------|
| Dependencies | Hyprland, Kitty, Waybar, Wofi, Mako, Hyprlock/Hypridle, Thunar, Firefox, fish, portals, PipeWire, NetworkManager, Bluetooth, power-profiles-daemon, greetd and the fonts the theme names. Satty and Bibata when the repos have them. Fedora: `dnf`, and the Hyprland COPR when the official repos do not have Hyprland. Arch: `pacman -Syu` first, because Arch does not allow partial upgrades | `--skip-deps` |
| yay + AUR | Arch only. Builds `yay` from a pinned commit, installs `wlogout` | `--skip-yay`, `--skip-aur` |
| Docker | Asked separately, default no. Fedora installs `moby-engine`; adding you to the `docker` group is a second question, default no | `--skip-docker` |
| Development | Off unless requested. Zed, Codex CLI, the Codex ACP adapter, direnv, fzf, ripgrep and (with the Docker step) Docker. No API keys are written | `--with-dev` to turn it on |
| Nerd Fonts | Extra fonts into `~/.local/share/fonts`. JetBrainsMono Nerd Font is installed with the Fedora package step even when this menu is declined, because the theme names it | `--skip-nerdfonts` |
| Firefox | Writes `firefox.txt` (arkenfox user.js 144 plus local overrides) into the profile's `user.js` | `--skip-firefox` |
| Shell | Changes the login shell to fish | `--skip-shell` |
| Configs | `config/*` into `~/.config`, `bin/*` into `~/.local/bin`, palette and host profile filled in | `--skip-configs` |
| Session | `/usr/local/bin` copies of the power helpers, the refresh-rate unit and udev rule, logind lid lock, PipeWire, and greetd on Fedora. SELinux stays enforcing; `restorecon` is run on the files this step writes | `--skip-session` |
| Reboot | Offers a reboot at the end | `--skip-reboot` |

`--only-<step>` runs one step. `--no-pkg` skips every step that needs a package manager. `./install.sh --help` lists them.

Re-running the installer updates packages and replaces managed configs. It is safe to run again after a `git pull`.

### Firefox (arkenfox)

`firefox.txt` is the [arkenfox user.js](https://github.com/arkenfox/user.js) release 144 (MIT, see `ARKENFOX-LICENSE.txt`) followed by local overrides. Release 144 is the newest upstream release (checked 2026-12-26), and the file was applied and checked against Firefox 162.0.2. The overrides keep compact UI density, the Startpage homepage, fullscreen without fade (but with the fullscreen warning), background tab unloading on Linux, video/PiP aspect ratio under Hyprland, and the Battery Status API disabled. Obsolete entries from the old list (Pocket, VA-API, DNT and duplicates already covered by arkenfox) were dropped, and arkenfox prefs that Firefox 162 no longer reads are marked `[FF162]` and left inactive.

The installer writes the whole file into the profile's `user.js` between `// BEGIN dotfiles: firefox.txt` and `// END dotfiles`. Re-running with `--only-firefox` updates it and keeps other `user.js` prefs. Arkenfox enables Enhanced Tracking Protection Strict and clears cookies/site data on shutdown; add an override to the bottom section if you want a login to survive a restart. To update arkenfox, replace everything above the local overrides block with the new release's `user.js` and keep the block.

## After installing

Monitors, the lid panel and device rules are not in the shared config. Hyprland's own defaults cover every output until you add a host profile.

```bash
cp profiles/host.env.example profiles/host.env
# edit profiles/host.env, then:
./install.sh --only-configs
```

`~/.config/dotfiles/host.env` is read as well, and survives a fresh clone. `profiles/host.env` is gitignored.

`hyprctl monitors` prints connector names. A laptop sets `LID_SWITCH_BINDS` so closing the lid turns that panel off and leaves an external monitor up. Logind is set to lock on lid close rather than suspend; the drop-in is `/etc/systemd/logind.conf.d/hyprland-lid.conf`.

Keyboard layout defaults to `us,ru` with Caps Lock or Alt+Shift. Change `KB_LAYOUT` and `KB_OPTIONS` in the host profile.

### Development profile

```bash
./install.sh --with-dev
```

Zed comes from Zed's installer, Codex CLI from OpenAI's installer, and `@agentclientprotocol/codex-acp` is installed into `~/.local`. Zed's settings gain `trust_all_worktrees: false` and a `codex` agent entry when `codex-acp` is on `PATH`. Sign in with `codex` afterwards. The first Codex thread inside Zed can also install the adapter from Zed's ACP registry if the npm package was skipped.

Docker stays a separate confirmation. `--with-dev` only changes its default to yes.

### Backups and restoring

Every file the installer replaces is copied to `~/.dotfiles_backups`:

- `~/.dotfiles_backups/<run>/`: that run. The last 10 runs are kept.
- `~/.dotfiles_backups/original/`: the first version of every replaced file. Never pruned.
- `~/.dotfiles_backups/original/legacy/`: backup runs of installer 2.1 and older. Never pruned.

System files it replaces (`/etc/greetd/config.toml`, the logind drop-in, the udev rule) are stored under that run's `system/` directory.

To undo a config, copy it back from `original/` into `~/.config`. Firefox settings live in the profile's `user.js`. Removing a line from `firefox.txt` does not revert a value Firefox already copied into `prefs.js`; reset that one in `about:config`.

Pass one `--only-*` flag at a time; combining two runs nothing.

## Desktop

The session loads `config/hypr/hyprland.lua` (Hyprland 0.55 or newer, Lua API). Colours are `@base05@` and `@zed_*@` placeholders filled from `lib/palette.env`, the Zed Ayu Dark palette. `legacy/hyprland.conf` is the old Hyprlang file and is not installed. If an older installer left `~/.config/hypr/hyprland.conf` behind, delete it: a Hyprland without the Lua API would load that file instead.

| File | Purpose |
|------|---------|
| `hyprland.lua` | Monitors, autostart, input, binds, window rules |
| `hypridle.conf` | Dim, lock, screen off, suspend. `on-ac` picks the power source |
| `hyprlock.conf` | Lock screen |
| `gtk-3.0`, `gtk-4.0`, `gtk-2.0` | Zed Ayu Dark for GTK |
| `systemd/user/` | hypridle and the cliphist watchers, started from the Lua session |

The desktop palette matches the NixOS `themes/zed-ayu-dark.yaml` and
`themes/zed-ui.nix` values. GTK 4 apps use the desktop's dark color-scheme
preference. For Telegram Desktop, import the
[Ayu Dark Gold theme](data/zed-ayu-dark-gold.tdesktop-theme) from Chat Settings.
That app theme carries the custom gold unmuted and gray muted unread badges.

`on-ac`, `wake-displays` and `display-power-mode` are also copied to `/usr/local/bin`, because the user service manager does not search `~/.local/bin`. The internal panel drops to the mode nearest 60 Hz on battery and returns to its highest rate on AC. A udev rule and a system-sleep hook re-apply that.

Waybar's workspace click still sends a hyprlang dispatcher. Hyprland's Lua config rejects it, so a click does nothing until Waybar itself speaks Lua. Keyboard workspace binds work. The same is true of a few wofi options that need a patched wofi (`key_delete`, uniform rows, Right to expand). Unpatched distro builds run without those.

PipeWire, the portals (`hyprland` plus `gtk` for the file chooser) and polkit's agent are started with the session. SELinux is left enforcing.

## Key bindings

| Shortcut | Action |
|------------|----------|
| `Super + Q` | Terminal (Kitty) |
| `Super + B` | Browser (Firefox) |
| `Super + T` | Telegram |
| `Super + E` | File manager (Thunar) |
| `Super + R` | Launcher (`zed-recent-projects`, Wofi) |
| `Super + C` | Close window |
| `Super + L` | Lock (`hyprlock`) |
| `Super + Escape` | Session menu (`wlogout`: lock, suspend, logout, reboot, shutdown) |
| `Super + V` | Clipboard history (`cliphist-wofi`) |
| `Super + Shift + V` | Toggle floating |
| `Super + P` | Toggle pseudo-tile |
| `Super + J` / `Super + K` | Toggle / swap split |
| `Super + F` | Toggle maximized |
| `Super + Shift + F` | Toggle fullscreen |
| `Super + D` | Toggle special workspace (`magic`) |
| `Super + Shift + D` | Move window to special workspace |
| `Super + 1..0` | Focus workspace 1..10 |
| `Super + Shift + 1..0` | Move window to workspace 1..10 |
| `Super + left/right/up/down` | Move focus |
| `Super + scroll` | Next / previous workspace |
| `Super + drag` (LMB / RMB) | Move / resize window |
| `Super + Shift + S` | Region screenshot to clipboard (`hyprshot`) |
| `Super + Ctrl + Shift + S` | Region screenshot into Satty |
| `Super + Shift + C` | Pick a colour (`hyprpicker`) |
| Media keys | Volume (5% steps), mute, mic mute, brightness (10% steps), player controls |

Media and volume keys need no modifier; the player controls keep working on the lock screen.

## License

Original files in this repository are licensed under the [MIT License](LICENSE). Third-party files keep their own licenses:

- `firefox.txt` is based on [arkenfox user.js](https://github.com/arkenfox/user.js) (MIT, see [ARKENFOX-LICENSE.txt](ARKENFOX-LICENSE.txt)).
- `system/wofi/patches/` contains patches derived from Wofi (GPL-3.0-only, see [system/wofi/COPYING.md](system/wofi/COPYING.md)).
- `wallpapers/` and `data/zed-ayu-dark-gold.tdesktop-theme` are not covered by the repository MIT license and have no separate upstream license recorded here.
