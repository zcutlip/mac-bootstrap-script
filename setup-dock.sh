#!/bin/bash -eu
#
# setup-dock.sh - recreate this Mac's Dock items and appearance with dockutil.
#
# Run after setprefs.sh: that script also writes Dock size and magnification,
# and the values here should win.

log(){ echo "[+] $1"; }
log_err(){ echo "[!] $1" >&2; }

if ! command -v dockutil >/dev/null 2>&1; then
    log_err "dockutil not found; install it with: brew install dockutil"
    exit 1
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
    "/Applications/Orion.app"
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
