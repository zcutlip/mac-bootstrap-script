#!/bin/bash -eu
#
# setup-dock.sh - recreate this Mac's Dock items and appearance with dockutil.
#
# Usage:
#   ./setup-dock.sh             # pin Orion
#   ./setup-dock.sh --browser   # list installed browsers and prompt
#
# Run after setprefs.sh: that script also writes Dock size and magnification,
# and the values here should win.

log(){ echo "[+] $1"; }
log_err(){ echo "[!] $1" >&2; }

usage() {
    printf 'Usage: %s [--browser]\n' "$0"
    printf '  --browser  list installed browsers and prompt for the Dock browser\n'
}

BROWSER_APP="/Applications/Orion.app"

choose_browser() {
    if [[ ! -t 0 ]]; then
        log_err "--browser requires an interactive terminal"
        exit 1
    fi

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

    browser_names+=("Other (enter path)")
    browser_paths+=("__other__")
    browser_names+=("None")
    browser_paths+=("")

    local choice chosen REPLY
    local PS3="Browser to pin in the Dock: "
    chosen=false
    select choice in "${browser_names[@]}"; do
        if [[ -n "$choice" ]]; then
            BROWSER_APP="${browser_paths[$((REPLY - 1))]}"
            chosen=true
            break
        fi
        echo "Invalid selection" >&2
    done

    if [[ "$chosen" != "true" ]]; then
        log_err "No browser selected"
        exit 1
    fi

    if [[ "$BROWSER_APP" == "__other__" ]]; then
        read -r -p "Path to browser .app: " BROWSER_APP
        if [[ ! -d "$BROWSER_APP" ]]; then
            log_err "Not an app bundle: $BROWSER_APP"
            exit 1
        fi
    fi

    if [[ -n "$BROWSER_APP" ]]; then
        log "Browser: $BROWSER_APP"
    else
        log "Browser: none"
    fi
}

prompt_browser=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --browser) prompt_browser=true ;;
        -h|--help) usage; exit 0 ;;
        *) log_err "Unknown option: $1"; usage >&2; exit 1 ;;
    esac
    shift
done

if ! command -v dockutil >/dev/null 2>&1; then
    log_err "dockutil not found; install it with: brew install dockutil"
    exit 1
fi

if [[ "$prompt_browser" == "true" ]]; then
    choose_browser
fi

dock_plist="$HOME/Library/Preferences/com.apple.dock.plist"
if [[ -f "$dock_plist" ]]; then
    backup="$dock_plist.bak.$(date +%Y%m%d-%H%M%S)"
    cp "$dock_plist" "$backup"
    log "Backed up Dock preferences to $backup"
fi

log "Configuring Dock appearance"
defaults write com.apple.dock orientation -string left
defaults write com.apple.dock tilesize -float 38
defaults write com.apple.dock largesize -float 55
defaults write com.apple.dock magnification -bool true
defaults write com.apple.dock mineffect -string genie
defaults write com.apple.dock autohide -bool false
defaults write com.apple.dock no-bouncing -bool false
defaults write com.apple.dock mru-spaces -bool false
defaults write com.apple.dock show-recents -bool true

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

log "Resetting Dock items"
dockutil --remove all --no-restart

for app in "${apps[@]}"; do
    if [[ ! -e "$app" ]]; then
        log_err "Skipping missing app: $app"
        continue
    fi
    if [[ "$app" == "/System/Applications/Siri AI.app" ]]; then
        dockutil --add "$app" --label "Siri" --no-restart
    else
        dockutil --add "$app" --no-restart
    fi
done

# Downloads: automatic view, displayed as a folder, sorted by date modified.
log "Adding Downloads"
dockutil --add "$HOME/Downloads" --section others \
    --view auto --display folder --sort datemodified --no-restart

log "Restarting Dock"
killall Dock

log "Done."
