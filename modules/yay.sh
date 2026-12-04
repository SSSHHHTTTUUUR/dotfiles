# shellcheck shell=bash

# Yay AUR Helper Installation

install_yay() {
    if [[ "$SKIP_YAY" == true ]]; then
        log_info "Skipping yay installation (--skip-yay flag)"
        return 0
    fi

    log_info "Checking yay AUR helper..."

    if [[ "$DISTRO" != arch ]]; then
        log_info "yay is an Arch helper; skipped on $DISTRO"
        return 0
    fi

    if command -v yay &> /dev/null; then
        log_info "yay is already installed"
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would install yay"
        return 0
    fi

    if ! confirm "Build and install yay from the AUR (PKGBUILD commit ${YAY_AUR_COMMIT:0:12})?"; then
        log_info "yay installation skipped by user"
        return 0
    fi

    log_info "Installing build dependencies for yay..."
    if ! sudo pacman -S --noconfirm --needed git base-devel; then
        log_error "Failed to install build dependencies for yay"
        return 1
    fi

    (
        local yay_dir
        yay_dir=$(mktemp -d "${TMPDIR:-/tmp}/yay-install.XXXXXXXXXX")
        trap 'rm -rf "$yay_dir"' EXIT

        log_info "Cloning yay repository..."
        if ! git clone https://aur.archlinux.org/yay.git "$yay_dir"; then
            log_error "Failed to clone yay repository"
            return 1
        fi

        if ! git -C "$yay_dir" -c advice.detachedHead=false checkout --quiet --detach "$YAY_AUR_COMMIT" ||
            [[ "$(git -C "$yay_dir" rev-parse HEAD)" != "$YAY_AUR_COMMIT" ]]; then
            log_error "yay repository does not have the pinned commit $YAY_AUR_COMMIT"
            return 1
        fi

        # Pacman shows the dependencies and the package and asks itself.
        local makepkg_flags=(-si)
        [[ "$ASSUME_DEFAULTS" == true ]] && makepkg_flags+=(--noconfirm)

        log_info "Building and installing yay..."
        cd "$yay_dir" || return 1
        if makepkg "${makepkg_flags[@]}"; then
            log_info "yay installed successfully"
        else
            log_error "Failed to build/install yay"
            return 1
        fi
    )
}
