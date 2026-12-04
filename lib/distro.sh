# shellcheck shell=bash

# Distribution detection and the package-manager calls the modules share.

detect_distro() {
    DISTRO=unknown
    local id="" like=""

    if [[ -r /etc/os-release ]]; then
        # shellcheck disable=SC1091
        source /etc/os-release
        id=${ID:-}
        like=${ID_LIKE:-}
    fi

    case "$id" in
        fedora) DISTRO=fedora ;;
        arch|artix|cachyos|endeavouros) DISTRO=arch ;;
        *)
            case "$like" in
                *fedora*) DISTRO=fedora ;;
                *arch*) DISTRO=arch ;;
            esac
            ;;
    esac

    if [[ "$DISTRO" == unknown && -f /etc/arch-release ]]; then
        DISTRO=arch
    fi
}

# pkg_install <packages...>: non-interactive install of packages that are
# already known to exist. Callers check the distro first.
pkg_install() {
    case "$DISTRO" in
        arch)
            sudo pacman -S --noconfirm --needed "$@"
            ;;
        fedora)
            sudo dnf install -y "$@"
            ;;
        *)
            log_error "No package manager for this system ($DISTRO)"
            return 1
            ;;
    esac
}

# Passwordless sudo, or an interactive prompt we are allowed to wait for.
can_sudo() {
    if sudo -n true 2>/dev/null; then
        return 0
    fi
    if [[ -t 0 && "$ASSUME_DEFAULTS" == false ]]; then
        return 0
    fi
    return 1
}
