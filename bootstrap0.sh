#!/usr/bin/env bash
#
# bootstrap0.sh - Stage 0 bootstrap for fresh Mac
#
# Breaks the SSH/1Password/dotfiles dependency cycle by front-loading
# 1Password installation before any private git clones. This script is
# public-safe — it contains only an opaque UUID-based 1Password reference,
# no git server addresses or paths.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/zcutlip/mac-bootstrap-script/refs/heads/main/bootstrap0.sh | bash
#   OR
#   bash bootstrap0.sh
#

set -e  # Exit on error
set -u  # Exit on undefined variable

# Colors and glyphs
BOLD=$'\033[1m'
DIM=$'\033[2m'
RED=$'\033[0;31m'
GREEN=$'\033[0;32m'
YELLOW=$'\033[1;33m'
CYAN=$'\033[0;36m'
NC=$'\033[0m'

STEP_TOTAL=11
STEP_CURRENT=0

# Configuration
# This is a UUID-based op:// reference to a 1Password secure note.
# It's opaque and useless without being signed into the account.
# To set it up:
#   1. Create a secure note in 1Password with the body:
#      DOTFILES_REPO="git@<host>:/<path>/dotfiles.git"
#   2. Get its UUID reference and paste it here:
#      op item get "dotfiles-bootstrap" --format json | jq -r '"\(.vault.id)/\(.id)"'
#   3. The format is: op://<vault-uuid>/<item-uuid>/notesPlain
#
# Optional lines in the same note:
#   TAILSCALE_AUTHKEY_REF="op://<vault>/<item>/password"
#     Reusable Tailscale auth key. If omitted, Tailscale prints a login URL to open manually.
#   OP_SSH_AGENT_TOML_REF
#     Body of ~/.config/1Password/ssh/agent.toml. If omitted, the 1Password
#     agent offers every SSH key in the account.
OP_SSH_AGENT_TOML_REF="op://kvj3nhzsnosk57qofp4u45rbsy/h62o3up4sv6jybfpdf3pzb7cdi/notesPlain"
CONFIG_REF="op://kvj3nhzsnosk57qofp4u45rbsy/4zqr26nxshpln3lpydl5xu3ebi/notesPlain"

DOTFILES_DIR="$HOME/src/dotfiles"
BOOTSTRAP_DIR="$HOME/src/mac-bootstrap-script"
BOOTSTRAP_REPO_SSH="git@github.com:zcutlip/mac-bootstrap-script.git"
BOOTSTRAP_REPO_HTTPS="https://github.com/zcutlip/mac-bootstrap-script.git"
CONFIG_FILE="${BOOTSTRAP0_CONFIG:-$HOME/.config/bootstrap0.conf}"

log_info() {
    printf '  %s•%s %s\n' "$CYAN" "$NC" "$*"
}

log_success() {
    printf '  %s✓%s %s\n' "$GREEN" "$NC" "$*"
}

log_warn() {
    printf '  %s⚠%s %s\n' "$YELLOW" "$NC" "$*"
}

log_error() {
    printf '  %s✗%s %s\n' "$RED" "$NC" "$*"
}

# Dim $ line marks a command the script is running; the command's own output
# is unprefixed, which is what distinguishes it from script messages.
log_cmd() {
    printf '  %s$ %s%s\n' "$DIM" "$*" "$NC"
}

print_banner() {
    local title_pad tagline_pad
    printf -v title_pad '%31s' ''
    printf -v tagline_pad '%12s' ''

    printf '\n  %s╭────────────────────────────────────────────────────────╮%s\n' "$CYAN" "$NC"
    printf '  %s│%s  %s%sMAC BOOTSTRAP · STAGE 0%s%s%s│%s\n' \
        "$CYAN" "$NC" "$BOLD" "$CYAN" "$NC" "$title_pad" "$CYAN" "$NC"
    printf '  %s│%s  fresh Mac → 1Password → tailnet → dotfiles%s%s│%s\n' \
        "$CYAN" "$NC" "$tagline_pad" "$CYAN" "$NC"
    printf '  %s╰────────────────────────────────────────────────────────╯%s\n' "$CYAN" "$NC"
}

step() {
    STEP_CURRENT=$((STEP_CURRENT + 1))
    printf '\n  %s▸%s %s%02d/%02d%s  %s%s%s\n' \
        "$CYAN" "$NC" "$DIM" "$STEP_CURRENT" "$STEP_TOTAL" "$NC" "$BOLD$CYAN" "$1" "$NC"
    printf '  %s────────────────────────────────────────────────────────%s\n' "$DIM" "$NC"
}

# Step 1: Install Homebrew if absent
install_homebrew() {
    step "Homebrew"

    if command -v brew >/dev/null 2>&1; then
        log_success "Homebrew already installed: $(brew --version | head -n1)"
        return 0
    fi

    log_info "Installing Homebrew"
    # shellcheck disable=SC2016  # display the literal command, do not expand it
    log_cmd '/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
    # When this script is piped (curl | bash), stdin is the script itself.
    # Homebrew's installer refuses to sudo when stdin is not a TTY, so hand it
    # the terminal for the sudo prompt.
    if [[ ! -t 0 && -r /dev/tty ]]; then
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" < /dev/tty
    else
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    fi

    # Add brew to PATH for current shell
    if [[ $(uname -m) == "arm64" ]]; then
        BREW_PREFIX="/opt/homebrew"
    else
        BREW_PREFIX="/usr/local"
    fi

    if [[ -x "$BREW_PREFIX/bin/brew" ]]; then
        eval "$($BREW_PREFIX/bin/brew shellenv)"
        log_success "Homebrew installed and added to PATH"
    else
        log_error "Homebrew installation failed"
        exit 1
    fi
}

# Step 2: Install 1Password + CLI
install_1password() {
    step "1Password"

    local needs_install=false

    if [[ ! -d "/Applications/1Password.app" ]]; then
        log_info "1Password app not found, will install"
        needs_install=true
    else
        log_success "1Password app already installed"
    fi

    if ! command -v op >/dev/null 2>&1; then
        log_info "1Password CLI not found, will install"
        needs_install=true
    else
        log_success "1Password CLI already installed: $(op --version)"
    fi

    if [[ "$needs_install" == "true" ]]; then
        log_info "Installing 1Password and CLI"
        log_cmd "brew install --cask 1password 1password-cli"
        brew install --cask 1password 1password-cli
        log_success "1Password installation complete"
    fi
}

# True when the CLI can see at least one account (macOS data-sharing included).
op_can_see_account() {
    local accounts
    accounts=$(op account list --format=json 2>/dev/null) || return 1
    [[ "$accounts" == *"{"* ]]
}

# Fail with the macOS fix when the CLI cannot see an account.
verify_1password_cli() {
    if ! op_can_see_account; then
        log_error "1Password CLI cannot see an account"
        log_error "Check: signed in to the app and 'Integrate with 1Password CLI' enabled"
        log_error "If both are set, allow terminal access: Privacy & Security → Files & Folders"
        log_error "  → 'Data shared by 1Password', then quit/reopen the terminal and re-run"
        exit 1
    fi
    log_success "1Password CLI can see your account"
}

# Step 3: Pause for manual 1Password setup (skipped when already configured)
wait_for_1password_setup() {
    step "1Password setup"

    local agent_toml="$HOME/.config/1Password/ssh/agent.toml"
    local group_sock="$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
    local agent_sock="$HOME/.1password/agent.sock"

    # Re-run: socket + agent.toml + a visible account means no manual step.
    if [[ -f "$agent_toml" ]] \
        && { [[ -S "$group_sock" ]] || [[ -S "$agent_sock" ]]; } \
        && op_can_see_account; then
        log_success "1Password already set up; skipping manual step"
        return 0
    fi

    echo ""
    log_warn "MANUAL STEP REQUIRED: Set up 1Password SSH Agent & CLI"
    echo ""
    echo "  Please complete the following steps:"
    echo ""
    echo "  1. Open 1Password app"
    echo "  2. Sign in to your account"
    echo "  3. Go to: Settings → Developer"
    printf '  4. Enable: %sUse the SSH agent%s\n' "$CYAN" "$NC"
    echo "     (This will offer to add an IdentityAgent line to ~/.ssh/config)"
    printf '  5. Enable: %sIntegrate with 1Password CLI%s\n' "$CYAN" "$NC"
    echo "     (This allows 'op' to authenticate via the desktop app)"
    echo "  6. Allow terminal access to 1Password data if macOS prompts"
    echo "     (Privacy & Security → Files & Folders → 'Data shared by 1Password')"
    echo "  7. Ensure your SSH key is unlocked/authorized in 1Password"
    echo ""
    echo "  Once complete, press ENTER to continue..."
    # Read from /dev/tty so this works when script is piped via curl | bash
    read -r < /dev/tty

    # The first `op` call can trigger macOS's data-sharing prompt. Verify here
    # so a denied permission fails with the exact fix instead of op's
    # "No accounts configured" guidance.
    verify_1password_cli
}

# Step 4: Load config from 1Password and write to local file
load_config() {
    step "Configuration"

    # Check if config already exists (re-run case)
    if [[ -f "$CONFIG_FILE" ]]; then
        log_success "Config file already exists: $CONFIG_FILE"
        # shellcheck disable=SC1090
        source "$CONFIG_FILE"

        if [[ -z "${DOTFILES_REPO:-}" ]]; then
            log_error "Config file exists but DOTFILES_REPO is not set"
            exit 1
        fi

        log_success "Loaded DOTFILES_REPO from existing config"
        return 0
    fi

    # Fetch config from 1Password
    log_info "Fetching config from 1Password..."

    if [[ "$CONFIG_REF" == *"REPLACE_WITH"* ]]; then
        log_error "CONFIG_REF has not been configured"
        log_error "Please edit this script and replace the CONFIG_REF placeholder with your actual 1Password secret reference"
        log_error "See the comments at the top of the script for instructions"
        exit 1
    fi

    local config_content
    if ! config_content=$(op read "$CONFIG_REF" 2>&1); then
        log_error "Failed to fetch config from 1Password"
        log_error "Error: $config_content"
        log_error ""
        log_error "Please verify:"
        log_error "  - 1Password CLI integration is enabled (Settings → Developer)"
        log_error "  - Terminal access is allowed: Privacy & Security → Files & Folders"
        log_error "    → 'Data shared by 1Password'"
        log_error "  - The secure note exists and CONFIG_REF is correct"
        log_error "  - You are signed into 1Password"
        log_error "If you just granted terminal access, quit and reopen the terminal, then re-run"
        exit 1
    fi

    # Write config to file
    mkdir -p "$(dirname "$CONFIG_FILE")"
    echo "$config_content" > "$CONFIG_FILE"
    chmod 600 "$CONFIG_FILE"
    log_success "Config written to $CONFIG_FILE (mode 600)"

    # Source it
    # shellcheck disable=SC1090
    source "$CONFIG_FILE"

    if [[ -z "${DOTFILES_REPO:-}" ]]; then
        log_error "Config fetched but DOTFILES_REPO is not set"
        log_error "Check the content of your 1Password secure note"
        exit 1
    fi

    log_success "Loaded DOTFILES_REPO from 1Password"
}

# Step 5: Configure the 1Password SSH agent
configure_1password_agent() {
    step "SSH agent"

    local agent_toml_dir="$HOME/.config/1Password/ssh"
    local agent_toml="$agent_toml_dir/agent.toml"
    local agent_sock="$HOME/.1password/agent.sock"
    local group_sock="$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"

    # agent.toml limits which vault keys the agent offers. Without it the
    # agent offers every key, which can trip MaxAuthTries on the server.
    mkdir -p "$agent_toml_dir"
    if [[ -n "${OP_SSH_AGENT_TOML_REF:-}" ]]; then
        local toml_content
        if ! toml_content=$(op read "$OP_SSH_AGENT_TOML_REF" 2>&1); then
            log_error "Failed to fetch agent.toml from 1Password"
            log_error "Error: $toml_content"
            exit 1
        fi
        if [[ -f "$agent_toml" ]] && [[ "$(cat "$agent_toml")" == "$toml_content" ]]; then
            log_success "agent.toml already matches 1Password: $agent_toml"
        else
            if [[ -f "$agent_toml" ]]; then
                local backup
                backup="$agent_toml.bak.$(date +%Y%m%d-%H%M%S)"
                cp "$agent_toml" "$backup"
                chmod 600 "$backup"
                log_success "Backed up existing agent.toml to $backup"
            fi
            printf '%s\n' "$toml_content" > "$agent_toml"
            chmod 600 "$agent_toml"
            log_success "Wrote $agent_toml"
        fi
    elif [[ -f "$agent_toml" ]]; then
        log_success "agent.toml already exists: $agent_toml"
    else
        log_warn "OP_SSH_AGENT_TOML_REF not set; agent will offer all keys"
    fi

    # Stable path for SSH_AUTH_SOCK, independent of the app's container path.
    if [[ -S "$group_sock" ]]; then
        mkdir -p "$(dirname "$agent_sock")"
        ln -sfn "$group_sock" "$agent_sock"
        log_success "Linked $agent_sock"
    elif [[ -S "$agent_sock" ]]; then
        log_success "SSH agent socket already present: $agent_sock"
    else
        log_error "1Password SSH agent socket not found at:"
        log_error "  $group_sock"
        log_error "Enable Settings → Developer → Use the SSH agent, then re-run"
        exit 1
    fi

    export SSH_AUTH_SOCK="$agent_sock"
    log_success "SSH_AUTH_SOCK=$SSH_AUTH_SOCK"
}

# Step 6: Install Tailscale
install_tailscale() {
    step "Tailscale"

    if command -v tailscale >/dev/null 2>&1; then
        log_success "Tailscale already installed: $(tailscale version | head -n1)"
    else
        log_info "Installing Tailscale"
        log_cmd "brew install tailscale"
        brew install tailscale
    fi

    # Daemon liveness only. Plain `tailscale status` exits 1 when the node is
    # logged out (NeedsLogin), which is every fresh node before `tailscale up`;
    # the JSON form exits 0 whenever tailscaled answers.
    if tailscale status --json >/dev/null 2>&1; then
        log_success "tailscaled is running"
        return 0
    fi

    log_info "Starting tailscaled"
    log_cmd "sudo brew services start tailscale"
    sudo brew services start tailscale

    local _i
    for _i in $(seq 1 10); do
        tailscale status --json >/dev/null 2>&1 && break
        sleep 1
    done
    if ! tailscale status --json >/dev/null 2>&1; then
        log_error "tailscaled did not start"
        log_error "Check: sudo brew services list"
        exit 1
    fi

    log_success "Tailscale installed and running"
}

# Step 7: Join the tailnet, leaving subnet routes to WireGuard
connect_tailscale() {
    step "Tailnet"

    # accept-routes is deliberately not set. Off-LAN, the WireGuard profile
    # (installed later from dotfiles) carries 10.0.1.0/24; a tailnet route for
    # the same prefix would overlap it, so leave RouteAll alone.
    if tailscale status --json 2>/dev/null | grep -q '"BackendState": "Running"'; then
        log_success "Tailscale already connected"
    else
        if [[ -n "${TAILSCALE_AUTHKEY_REF:-}" ]]; then
            local authkey
            if ! authkey=$(op read "$TAILSCALE_AUTHKEY_REF" 2>&1); then
                log_error "Failed to fetch Tailscale auth key from 1Password"
                log_error "Error: $authkey"
                exit 1
            fi
            log_info "Logging in with auth key from 1Password"
            log_cmd "tailscale up --auth-key=***"
            if ! tailscale up --auth-key="$authkey"; then
                log_error "tailscale up failed"
                log_error "If other settings were changed manually, run:"
                log_error "  tailscale up --reset"
                exit 1
            fi
        else
            log_warn "TAILSCALE_AUTHKEY_REF not set; follow the login URL below"
            log_cmd "tailscale up"
            if ! tailscale up; then
                log_error "tailscale up failed"
                log_error "If other settings were changed manually, run:"
                log_error "  tailscale up --reset"
                exit 1
            fi
        fi

        log_success "Tailscale connected"
    fi

    # Warn rather than change prefs if accept-routes was turned on elsewhere.
    if tailscale debug prefs 2>/dev/null | grep -q '"RouteAll": true'; then
        log_warn "accept-routes is enabled; it overlaps WireGuard's 10.0.1.0/24 route"
        log_warn "Turn it off with: tailscale set --accept-routes=false"
    fi

    # Off-LAN without WireGuard the git host is unreachable. Warn early; the
    # SSH check below is still the authoritative test.
    local ssh_host="${DOTFILES_REPO%%:*}"
    ssh_host="${ssh_host#*@}"
    if ! nc -z -G 2 "$ssh_host" 22 >/dev/null 2>&1; then
        log_warn "Cannot reach $ssh_host:22"
        log_warn "Off-LAN, WireGuard must be connected; accept-routes is deliberately left alone"
    fi
}

# Step 8: Verify SSH auth works
verify_ssh_auth() {
    # Derive SSH host from the repo URL
    local ssh_host="${DOTFILES_REPO%%:*}"

    step "SSH auth"
    log_info "Verifying authentication to $ssh_host"

    # Check if ssh-add can list keys from the 1Password agent
    if ssh-add -l >/dev/null 2>&1; then
        log_success "SSH agent is running with keys loaded"
    else
        log_warn "No SSH keys found via ssh-add -l, but will try $ssh_host anyway"
    fi

    # Try to connect to the git server (git servers typically reject shell sessions)
    # We expect either a success or a "shell access denied" message, but not "permission denied"
    # -n: stdin /dev/null so an auth'd login server opens a shell that sees
    # immediate EOF and exits; without it the session stays open forever.
    # BatchMode: no interactive prompts (password/passphrase/kbd-interactive) —
    # a failure here must fail fast, not wait for input in a bootstrap run.
    # ssh exits 255 on connection/auth errors; a denied shell request exits 1
    # after successful auth, so rc 255 is the reliable network-failure signal.
    local ssh_output ssh_status
    ssh_output=$(ssh -n -T -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new "$ssh_host" 2>&1) && ssh_status=0 || ssh_status=$?

    if [[ "$ssh_status" -eq 255 ]] || grep -qE "denied \(publickey|permission denied" <<< "$ssh_output"; then
        log_error "SSH check to $ssh_host failed"
        if [[ -n "$ssh_output" ]]; then
            log_error "$ssh_output"
        fi
        log_error "Please verify:"
        log_error "  - 1Password SSH agent is enabled"
        log_error "  - The correct SSH key is unlocked in 1Password"
        log_error "  - The key is authorized for $ssh_host"
        log_error "  - Off-LAN: WireGuard is connected (accept-routes is off on purpose)"
        exit 1
    fi

    log_success "SSH authentication verified"
}

# Step 9: Clone dotfiles over SSH
clone_dotfiles() {
    step "Dotfiles"

    if [[ -d "$DOTFILES_DIR" ]]; then
        if [[ -d "$DOTFILES_DIR/.git" ]]; then
            log_success "Dotfiles already cloned at $DOTFILES_DIR"

            # Verify it's the right remote
            pushd "$DOTFILES_DIR" >/dev/null
            local current_remote
            current_remote=$(git remote get-url origin 2>/dev/null || echo "")
            if [[ "$current_remote" == "$DOTFILES_REPO" ]]; then
                log_success "Remote is correct: $current_remote"
            else
                log_warn "Remote mismatch. Expected: $DOTFILES_REPO"
                log_warn "                    Got: $current_remote"
                log_warn "Run 'git remote set-url origin $DOTFILES_REPO' if needed"
            fi
            popd >/dev/null
            return 0
        else
            log_error "$DOTFILES_DIR exists but is not a git repository"
            log_error "Please remove or rename it, then re-run this script"
            exit 1
        fi
    fi

    log_cmd "git clone $DOTFILES_REPO $DOTFILES_DIR"
    mkdir -p "$(dirname "$DOTFILES_DIR")"

    if git clone "$DOTFILES_REPO" "$DOTFILES_DIR"; then
        log_success "Dotfiles cloned successfully"
    else
        log_error "Failed to clone dotfiles"
        exit 1
    fi
}

# Step 10: Clone this bootstrap repo (SSH first, HTTPS fallback)
clone_bootstrap_repo() {
    step "Bootstrap repo"

    if [[ -d "$BOOTSTRAP_DIR/.git" ]]; then
        log_success "Bootstrap repo already cloned at $BOOTSTRAP_DIR"
        return 0
    fi

    if [[ -e "$BOOTSTRAP_DIR" ]]; then
        log_warn "$BOOTSTRAP_DIR exists but is not a git repository; skipping clone"
        return 0
    fi

    mkdir -p "$(dirname "$BOOTSTRAP_DIR")"

    # SSH is expected to work by now; BatchMode keeps a missing GitHub key from
    # prompting, and accept-new records github.com's host key non-interactively.
    log_cmd "git clone $BOOTSTRAP_REPO_SSH $BOOTSTRAP_DIR"
    if GIT_SSH_COMMAND='ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new' \
        git clone "$BOOTSTRAP_REPO_SSH" "$BOOTSTRAP_DIR"; then
        log_success "Bootstrap repo cloned via SSH to $BOOTSTRAP_DIR"
        return 0
    fi

    log_warn "SSH clone failed; falling back to HTTPS"
    log_cmd "git clone $BOOTSTRAP_REPO_HTTPS $BOOTSTRAP_DIR"
    if git clone "$BOOTSTRAP_REPO_HTTPS" "$BOOTSTRAP_DIR"; then
        log_success "Bootstrap repo cloned via HTTPS to $BOOTSTRAP_DIR"
    else
        log_warn "Failed to clone bootstrap repo; continuing"
    fi
}

# Handoff
print_handoff() {
    step "Handoff"

    printf '\n'
    log_success "Stage 0 bootstrap complete"
    printf '\n  Next steps\n\n'
    printf '    1. %scd %s%s\n' "$CYAN" "$DOTFILES_DIR" "$NC"
    printf '    2. Run one of:\n\n'
    printf '       %smake personal-install%s   # personal/home\n' "$GREEN" "$NC"
    printf '       %smake work-install%s       # work machines\n\n' "$GREEN" "$NC"
    printf '  After install, your shell configs are active.\n'
    printf '  Other private repos clone via the 1Password SSH agent.\n\n'
}

# Main execution
main() {
    STEP_CURRENT=0
    print_banner

    install_homebrew
    install_1password
    wait_for_1password_setup
    load_config
    configure_1password_agent
    install_tailscale
    connect_tailscale
    verify_ssh_auth
    clone_dotfiles
    clone_bootstrap_repo
    print_handoff
}

main "$@"
