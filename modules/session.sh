# shellcheck shell=bash

# System integration that Home Manager and the NixOS modules used to own:
# portals are configured as files, power helpers land on the default PATH,
# and services are enabled when systemd is actually running.

setup_session() {
    if [[ "$SKIP_SESSION" == true ]]; then
        log_info "Skipping session setup (--skip-session)"
        return 0
    fi

    if [[ "$DISTRO" != fedora && "$DISTRO" != arch ]]; then
        log_info "Session services are installed on Fedora and Arch; this system is $DISTRO"
        return 0
    fi

    if ! can_sudo; then
        log_warn "sudo is not available non-interactively; skipping system files and services"
        return 0
    fi

    if ! confirm "Install power helpers, logind lid handling and desktop services?"; then
        log_info "Session setup skipped by user"
        return 0
    fi

    install_power_helpers
    install_logind_and_udev
    enable_desktop_services
    configure_display_manager
    apply_gtk_settings
    apply_selinux_contexts
}

install_system_file() {
    local src="$1"
    local dest="$2"
    local mode="$3"

    if [[ "$DRY_RUN" == true ]]; then
        log_info "DRY-RUN: Would install $dest"
        return 0
    fi

    if [[ -f "$dest" ]] && cmp -s "$src" "$dest"; then
        log_debug "Unchanged: $dest"
        return 0
    fi

    create_backup "$dest" "system/${dest#/}"
    sudo mkdir -p "$(dirname "$dest")"
    sudo cp "$src" "$dest"
    sudo chmod "$mode" "$dest"
    log_info "Installed: $dest"
}

install_power_helpers() {
    local script
    for script in on-ac wake-displays display-power-mode; do
        install_system_file "$SOURCE_DIR/bin/$script" "/usr/local/bin/$script" 755
    done

    install_system_file \
        "$SOURCE_DIR/system/display-power-mode.service" \
        /etc/systemd/system/display-power-mode.service \
        644
    install_system_file \
        "$SOURCE_DIR/system/display-power-mode.sleep" \
        /usr/lib/systemd/system-sleep/display-power-mode \
        755
    install_system_file \
        "$SOURCE_DIR/system/99-display-power-mode.rules" \
        /etc/udev/rules.d/99-display-power-mode.rules \
        644
}

install_logind_and_udev() {
    install_system_file \
        "$SOURCE_DIR/system/hyprland-lid.conf" \
        /etc/systemd/logind.conf.d/hyprland-lid.conf \
        644

    if [[ "$DRY_RUN" == true ]]; then
        return 0
    fi

    if [[ -d /run/systemd/system ]]; then
        sudo udevadm control --reload || log_warn "udevadm control --reload failed"
        sudo systemctl daemon-reload || log_warn "systemctl daemon-reload failed"
    else
        log_warn "systemd is not running; unit files are installed but not loaded"
    fi
}

enable_unit_if_present() {
    local unit="$1"
    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would enable $unit if it exists"
        return 0
    fi
    if [[ ! -d /run/systemd/system ]]; then
        return 0
    fi
    if ! systemctl cat "$unit" >/dev/null 2>&1; then
        log_warn "Unit not installed, skipped: $unit"
        return 0
    fi
    sudo systemctl enable --now "$unit"
}

enable_desktop_services() {
    # Leave an existing networkd setup alone. A machine with neither gets
    # NetworkManager, which is what the panel's network widget talks to.
    if [[ "$DRY_RUN" == false && -d /run/systemd/system ]]; then
        if systemctl is-enabled systemd-networkd.service >/dev/null 2>&1 \
            && ! systemctl is-enabled NetworkManager.service >/dev/null 2>&1; then
            log_warn "systemd-networkd is enabled; NetworkManager was not enabled"
        else
            enable_unit_if_present NetworkManager.service
        fi

        # One power manager. tlp and power-profiles-daemon fight each other.
        if systemctl is-enabled tlp.service >/dev/null 2>&1; then
            log_warn "tlp is enabled; power-profiles-daemon was not enabled"
        else
            enable_unit_if_present power-profiles-daemon.service
        fi
    else
        enable_unit_if_present NetworkManager.service
        enable_unit_if_present power-profiles-daemon.service
    fi

    enable_unit_if_present bluetooth.service

    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would enable pipewire and wireplumber for this user"
        return 0
    fi

    if [[ -S "${XDG_RUNTIME_DIR:-}/systemd/private" ]]; then
        systemctl --user enable --now pipewire.socket pipewire-pulse.socket wireplumber.service \
            || log_warn "Could not enable PipeWire user services; a graphical login still socket-activates them"
    else
        log_info "No user service manager in this shell; PipeWire starts when the graphical session does"
    fi
}

configure_display_manager() {
    if [[ "$DISTRO" != fedora ]]; then
        log_info "Display manager setup is part of the Fedora path; Arch is left as it is"
        return 0
    fi

    if ! command -v greetd >/dev/null 2>&1 && ! command -v tuigreet >/dev/null 2>&1; then
        log_warn "greetd is not installed; start Hyprland from a TTY with the Hyprland command, or re-run after the package step"
        return 0
    fi

    if ! confirm "Enable greetd on VT 1 so the next boot opens a Hyprland session?" "Y"; then
        log_info "greetd left disabled"
        return 0
    fi

    install_system_file \
        "$SOURCE_DIR/system/greetd-config.toml" \
        /etc/greetd/config.toml \
        644

    if [[ "$DRY_RUN" == true ]]; then
        return 0
    fi

    if ! getent passwd greeter >/dev/null 2>&1; then
        log_warn "The greeter user does not exist. The greetd package normally creates it; greetd will not start until it does."
    fi

    if [[ -d /run/systemd/system ]]; then
        sudo systemctl enable greetd.service || log_warn "Could not enable greetd.service"
        log_info "greetd will take VT 1 on the next boot. It was not started over this login."
    fi
}

apply_gtk_settings() {
    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would set the dark color-scheme with gsettings"
        return 0
    fi
    if ! command -v gsettings >/dev/null 2>&1; then
        log_info "gsettings is not installed; GTK settings.ini is still in place"
        return 0
    fi

    gsettings set org.gnome.desktop.interface color-scheme prefer-dark || true
    gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-dark || true
    gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark || true
    gsettings set org.gnome.desktop.interface cursor-theme Bibata-Modern-Ice || true
    gsettings set org.gnome.desktop.interface cursor-size 24 || true
}

apply_selinux_contexts() {
    if [[ "$DISTRO" != fedora ]]; then
        return 0
    fi
    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would restorecon the installed system files"
        return 0
    fi
    if ! command -v restorecon >/dev/null 2>&1; then
        log_info "restorecon is not installed; SELinux labels were left to the policy defaults"
        return 0
    fi

    # Label the files this step wrote. SELinux stays enforcing.
    sudo restorecon -F \
        /usr/local/bin/on-ac \
        /usr/local/bin/wake-displays \
        /usr/local/bin/display-power-mode \
        /etc/systemd/system/display-power-mode.service \
        /usr/lib/systemd/system-sleep/display-power-mode \
        /etc/udev/rules.d/99-display-power-mode.rules \
        /etc/systemd/logind.conf.d/hyprland-lid.conf \
        /etc/greetd/config.toml \
        2>/dev/null || true
    log_info "SELinux contexts restored on the installed system files"
}
