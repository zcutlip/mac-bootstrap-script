#!/bin/bash -eu
#
# setup-dock.sh - recreate this Mac's Dock items and appearance with dockutil.
#
# Usage:
#   ./setup-dock.sh                     # pin Orion
#   ./setup-dock.sh --browser           # full inventory and prompt
#   ./setup-dock.sh --browser chrome    # partial, case-insensitive match
#
# Run after setprefs.sh: that script also writes Dock size and magnification,
# and the values here should win.

BOLD=$'\033[1m'
DIM=$'\033[2m'
RED=$'\033[0;31m'
GREEN=$'\033[0;32m'
YELLOW=$'\033[1;33m'
CYAN=$'\033[0;36m'
NC=$'\033[0m'

STEP_TOTAL=4
STEP_CURRENT=0

log_success() { printf '  %s✓%s %s\n' "$GREEN" "$NC" "$*"; }
log_warn()    { printf '  %s⚠%s %s\n' "$YELLOW" "$NC" "$*"; }
log_err()     { printf '  %s✗%s %s\n' "$RED" "$NC" "$*"; }

usage() {
    printf 'Usage: %s [--browser [NAME]]\n\n' "$0"
    printf '  --browser [NAME]  prompt for the Dock browser\n'
    printf '                    NAME does a partial, case-insensitive match;\n'
    printf '                    multiple matches still prompt\n'
}

print_banner() {
    printf '\n'
    printf '  %s╭─ DOCK SETUP ──────────────────────────────────────────%s\n' "$CYAN" "$NC"
    printf '  %s│%s  pinned apps · appearance · Downloads\n' "$CYAN" "$NC"
    printf '  %s╰───────────────────────────────────────────────────────%s\n' "$CYAN" "$NC"
}

step() {
    STEP_CURRENT=$((STEP_CURRENT + 1))
    printf '\n  %s▸%s %s%02d/%02d%s  %s%s%s\n' \
        "$CYAN" "$NC" "$DIM" "$STEP_CURRENT" "$STEP_TOTAL" "$NC" "$BOLD$CYAN" "$1" "$NC"
    printf '  %s────────────────────────────────────────────────────────%s\n' "$DIM" "$NC"
}

BROWSER_APP="/Applications/Orion.app"
browser_filter=""
menu_names=()
menu_paths=()

browser_menu() {
    if [[ ! -t 0 ]]; then
        log_err "Browser selection requires an interactive terminal"
        exit 1
    fi

    local i
    printf '\n'
    for i in "${!menu_names[@]}"; do
        printf '    %s%2d%s) %s\n' "$CYAN" "$((i + 1))" "$NC" "${menu_names[$i]}"
    done
    printf '\n'

    local reply n
    while true; do
        read -r -p "  ${CYAN}Browser to pin${NC} [1-${#menu_names[@]}]: " reply || exit 1
        if [[ "$reply" =~ ^[0-9]+$ ]]; then
            n=$((10#$reply))
            if (( n >= 1 && n <= ${#menu_names[@]} )); then
                BROWSER_APP="${menu_paths[$((n - 1))]}"
                break
            fi
        fi
        log_err "Enter a number from 1 to ${#menu_names[@]}"
    done

    if [[ "$BROWSER_APP" == "__other__" ]]; then
        read -r -p "  Path to browser .app: " BROWSER_APP || exit 1
        if [[ ! -d "$BROWSER_APP" ]]; then
            log_err "Not an app bundle: $BROWSER_APP"
            exit 1
        fi
    fi

    if [[ -n "$BROWSER_APP" ]]; then
        log_success "Browser: $BROWSER_APP"
    else
        log_success "Browser: none"
    fi
}

choose_browser() {
    step "Browser"

    local browser_ids
    browser_ids=(
        com.apple.Safari
        com.apple.SafariTechnologyPreview
        com.kagi.kagimacOS
        com.google.Chrome
        com.google.Chrome.beta
        com.google.Chrome.dev
        com.google.Chrome.canary
        org.mozilla.firefox
        org.mozilla.firefoxdeveloperedition
        com.brave.Browser
        com.microsoft.edgemac
        com.microsoft.edgemac.Beta
        com.microsoft.edgemac.Dev
        company.thebrowser.Browser
        com.vivaldi.Vivaldi
        com.operasoftware.Opera
        com.operasoftware.OperaGX
        com.duckduckgo.macos.browser
        com.pushplaylabs.sidekick
        app.zen-browser.zen
    )
    local app plist bundle_id id known seen_ids
    local -a browser_names browser_paths
    browser_names=()
    browser_paths=()
    seen_ids=$'\n'

    for app in /Applications/*.app /System/Applications/*.app /Applications/Setapp/*.app \
        "$HOME"/Applications/*.app "$HOME"/Applications/Setapp/*.app; do
        [[ -d "$app" ]] || continue
        plist="$app/Contents/Info.plist"
        [[ -f "$plist" ]] || continue
        bundle_id=$(plutil -extract CFBundleIdentifier raw -o - "$plist" 2>/dev/null) || continue
        if [[ "$seen_ids" == *$'\n'"$bundle_id"$'\n'* ]]; then
            continue
        fi
        known=false
        for id in "${browser_ids[@]}"; do
            if [[ "$bundle_id" == "$id" ]]; then
                known=true
                break
            fi
        done
        [[ "$known" == "true" ]] || continue
        seen_ids+="$bundle_id"$'\n'
        browser_names+=("$(basename "$app" .app)")
        browser_paths+=("$app")
    done

    if [[ ${#browser_paths[@]} -eq 0 ]]; then
        log_err "No installed browsers found"
        exit 1
    fi

    if [[ -n "$browser_filter" ]]; then
        local i
        menu_names=()
        menu_paths=()
        shopt -s nocasematch
        for i in "${!browser_names[@]}"; do
            if [[ "${browser_names[$i]}" == *"$browser_filter"* ]]; then
                menu_names+=("${browser_names[$i]}")
                menu_paths+=("${browser_paths[$i]}")
            fi
        done
        shopt -u nocasematch

        case ${#menu_paths[@]} in
            0)
                log_err "No browser matches '$browser_filter'"
                log_err "Available: ${browser_names[*]}"
                exit 1
                ;;
            1)
                BROWSER_APP="${menu_paths[0]}"
                log_success "Browser: $BROWSER_APP"
                return 0
                ;;
            *)
                browser_menu
                return 0
                ;;
        esac
    fi

    menu_names=("${browser_names[@]}")
    menu_paths=("${browser_paths[@]}")
    menu_names+=("Other (enter path)")
    menu_paths+=("__other__")
    menu_names+=("None")
    menu_paths+=("")
    browser_menu
}

prompt_browser=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --browser)
            prompt_browser=true
            if [[ $# -gt 1 && "$2" != -* ]]; then
                browser_filter="$2"
                shift
            fi
            ;;
        --browser=*)
            prompt_browser=true
            browser_filter="${1#--browser=}"
            ;;
        -h|--help) usage; exit 0 ;;
        *) log_err "Unknown option: $1"; usage >&2; exit 1 ;;
    esac
    shift
done

if [[ "$prompt_browser" == "true" ]]; then
    STEP_TOTAL=5
fi

print_banner

if ! command -v dockutil >/dev/null 2>&1; then
    log_err "dockutil not found; install it with: brew install dockutil"
    exit 1
fi

if [[ "$prompt_browser" == "true" ]]; then
    choose_browser
fi

step "Backup"
dock_plist="$HOME/Library/Preferences/com.apple.dock.plist"
if [[ -f "$dock_plist" ]]; then
    backup="$dock_plist.bak.$(date +%Y%m%d-%H%M%S)"
    cp "$dock_plist" "$backup"
    log_success "Backup: $backup"
else
    log_warn "No Dock plist found; skipping backup"
fi

step "Appearance"
defaults write com.apple.dock orientation -string left
defaults write com.apple.dock tilesize -float 38
defaults write com.apple.dock largesize -float 55
defaults write com.apple.dock magnification -bool true
defaults write com.apple.dock mineffect -string genie
defaults write com.apple.dock autohide -bool false
defaults write com.apple.dock no-bouncing -bool false
defaults write com.apple.dock mru-spaces -bool false
defaults write com.apple.dock show-recents -bool true
log_success "left · 38px · magnify 55 · genie · autohide off · MRU off · recents on"

# Pinned apps, in Dock order.
apps=(
    "/System/Applications/Reminders.app"
    "/System/Applications/Mail.app"
)
if [[ -n "$BROWSER_APP" ]]; then
    apps+=("$BROWSER_APP")
fi
apps+=(
    "$HOME/Applications/Setapp/BusyCal.app"
    "/System/Applications/Messages.app"
    "/Applications/Obsidian.app"
    "/System/Applications/Siri AI.app"
)

step "Items"
printf '  %s$ dockutil --remove all%s\n' "$DIM" "$NC"
dockutil --remove all --no-restart

for app in "${apps[@]}"; do
    if [[ ! -e "$app" ]]; then
        log_warn "Skipped $(basename "$app" .app): not installed"
        continue
    fi
    label=$(basename "$app" .app)
    if [[ "$app" == "/System/Applications/Siri AI.app" ]]; then
        label="Siri"
        dockutil --add "$app" --label "$label" --no-restart
    else
        dockutil --add "$app" --no-restart
    fi
    log_success "Pinned $label"
done

dockutil --add "$HOME/Downloads" --section others \
    --view auto --display folder --sort datemodified --no-restart
log_success "Pinned Downloads (auto · folder · date modified)"

step "Restart"
killall Dock
log_success "Dock restarted"

printf '\n  %s✓ Dock configured%s\n\n' "$GREEN" "$NC"
