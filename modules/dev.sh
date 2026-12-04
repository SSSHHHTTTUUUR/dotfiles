# shellcheck shell=bash

# Optional development profile. Off unless --with-dev or --only-dev.
# No API keys are written. Codex and Zed sign-in stays outside this repo.

setup_dev() {
    if [[ "$SKIP_DEV" == true ]]; then
        log_info "Skipping the development profile (pass --with-dev to install it)"
        return 0
    fi

    log_info "Development profile: Zed, Codex CLI, the Codex ACP adapter, direnv and Docker"

    if [[ "$NO_PKG" == false ]]; then
        install_dev_packages
    else
        log_warn "Package installation is off; only the user-level Codex and Zed installers will run"
    fi

    install_codex_cli
    install_codex_acp
    install_zed_editor
    merge_zed_settings
    merge_claude_lsp
}

install_dev_packages() {
    local packages=()

    case "$DISTRO" in
        fedora)
            packages=(git direnv fzf ripgrep fd-find nodejs bubblewrap jq)
            ;;
        arch)
            packages=(git direnv fzf ripgrep fd nodejs npm bubblewrap jq)
            ;;
        *)
            log_warn "No development packages for $DISTRO"
            return 0
            ;;
    esac

    if ! confirm "Install development packages (${packages[*]})?"; then
        log_info "Development packages skipped"
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would install ${packages[*]}"
        return 0
    fi

    pkg_install "${packages[@]}"

    if [[ "$DISTRO" == fedora ]] && fedora_repoquery broot; then
        fedora_install_set "broot" broot || log_warn "broot was not installed"
    fi
}

install_codex_cli() {
    if command -v codex >/dev/null 2>&1; then
        log_info "Codex CLI is already on PATH: $(command -v codex)"
        return 0
    fi

    if ! confirm "Install Codex CLI with OpenAI's installer (https://chatgpt.com/codex/install.sh)?" "Y"; then
        log_info "Codex CLI skipped"
        return 0
    fi

    local env_prefix=()
    if [[ "$ASSUME_DEFAULTS" == true ]]; then
        env_prefix=(env CODEX_NON_INTERACTIVE=1)
    fi

    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would install Codex CLI"
        return 0
    fi

    local script
    script=$(mktemp)
    if ! curl -fsSL https://chatgpt.com/codex/install.sh -o "$script"; then
        log_error "Could not download the Codex installer"
        rm -f "$script"
        return 1
    fi
    if ! grep -q 'codex' "$script"; then
        log_error "The Codex installer did not look like OpenAI's script; not running it"
        rm -f "$script"
        return 1
    fi
    "${env_prefix[@]}" bash "$script"
    local status=$?
    rm -f "$script"
    if ((status != 0)); then
        log_error "Codex installer failed"
        return 1
    fi
    log_info "Codex CLI installed. Sign in with 'codex' when you want to; no key is stored by this installer."
}

install_codex_acp() {
    if command -v codex-acp >/dev/null 2>&1; then
        log_info "codex-acp is already on PATH"
        return 0
    fi
    if ! command -v npm >/dev/null 2>&1; then
        log_warn "npm is not installed, so the Codex ACP adapter was not installed. Zed can still install it from the ACP registry on the first Codex thread."
        return 0
    fi

    if ! confirm "Install @agentclientprotocol/codex-acp into ~/.local (Zed's Codex agent)?" "Y"; then
        log_info "Codex ACP adapter skipped"
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would npm install -g --prefix ~/.local @agentclientprotocol/codex-acp"
        return 0
    fi

    if npm install -g --prefix "$HOME/.local" @agentclientprotocol/codex-acp; then
        log_info "codex-acp installed to ~/.local/bin"
    else
        log_warn "codex-acp was not installed. Zed's own ACP registry install still works."
    fi
}

install_zed_editor() {
    if command -v zeditor >/dev/null 2>&1 || command -v zed >/dev/null 2>&1; then
        log_info "Zed is already on PATH"
        return 0
    fi

    if ! confirm "Install Zed with the upstream installer (https://zed.dev/install.sh)?" "Y"; then
        log_info "Zed skipped"
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would install Zed"
        return 0
    fi

    local script
    script=$(mktemp)
    if ! curl -fsSL https://zed.dev/install.sh -o "$script"; then
        log_error "Could not download the Zed installer"
        rm -f "$script"
        return 1
    fi
    if ! grep -q 'zed.dev' "$script"; then
        log_error "The Zed installer did not look like the upstream script; not running it"
        rm -f "$script"
        return 1
    fi
    bash "$script"
    local status=$?
    rm -f "$script"
    return "$status"
}

# Deep-merge a JSON object into a user file. A file jq cannot parse (JSONC,
# or a symlink we should not clobber blindly) is left alone.
merge_json_file() {
    local file="$1"
    local fragment="$2"

    if [[ "$DRY_RUN" == true ]]; then
        log_debug "DRY-RUN: Would merge JSON into $file"
        return 0
    fi
    if ! command -v jq >/dev/null 2>&1; then
        log_warn "jq is not installed; not merging $file"
        return 0
    fi

    mkdir -p "$(dirname "$file")"
    if [[ -L "$file" ]]; then
        log_warn "$file is a symlink; left untouched"
        return 0
    fi
    [[ -s "$file" ]] || printf '%s\n' '{}' >"$file"

    local merged
    if ! merged=$(jq -s '.[0] * .[1]' "$file" <(printf '%s\n' "$fragment")); then
        log_warn "$file is not plain JSON; left untouched"
        return 0
    fi
    printf '%s\n' "$merged" >"$file"
    log_info "Merged settings into $file"
}

merge_zed_settings() {
    local fragment='{"session":{"trust_all_worktrees":false}}'
    if command -v codex-acp >/dev/null 2>&1; then
        fragment='{"session":{"trust_all_worktrees":false},"agent_servers":{"codex":{"type":"custom","command":"codex-acp","env":{}}}}'
    fi
    merge_json_file "${XDG_CONFIG_HOME:-$HOME/.config}/zed/settings.json" "$fragment"
}

# The Nix claude-code module merges the official rust-analyzer plugin and
# nothing else. Host-specific proxy and hooks already in the file survive.
merge_claude_lsp() {
    local file="$HOME/.claude/settings.json"
    if [[ ! -e "$file" ]] && ! command -v claude >/dev/null 2>&1; then
        log_info "Claude Code is not installed and has no settings file; LSP defaults were not written"
        return 0
    fi

    local fragment
    fragment=$(cat <<'EOF'
{
  "enabledPlugins": {
    "rust-analyzer-lsp@claude-plugins-official": true
  },
  "env": {
    "ENABLE_LSP_TOOL": "1"
  },
  "extraKnownMarketplaces": {
    "claude-plugins-official": {
      "source": {
        "source": "github",
        "repo": "anthropics/claude-plugins-official"
      }
    }
  }
}
EOF
)
    merge_json_file "$file" "$fragment"
}
