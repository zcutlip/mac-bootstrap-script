#!/bin/bash -eu

# PS4 used by 'set -x' to prefix tracing outpu
export PS4='+(${BASH_SOURCE}:${LINENO}): ${FUNCNAME[0]:+${FUNCNAME[0]}(): }'
ECHO_CMD=2
log(){
    echo "[+] $1"
}
log_err(){
    echo "[!] $1" >&2
}
log "test"
quit(){
    if [ $# -gt 1 ];
    then
        log_err "$1"
        shift
    fi
    exit "$1"
}

_genprefcmd(){
    # _sudo=""
    action="write"
    host_arg=""
    cmd=""

    if [ "$1" = "use_sudo" ];
    then
        _sudo="sudo"
        shift
    fi


    if [ "$1" = "delete" ];
    then
        action="delete"
        shift
    elif [ "$1" = "read" ];
    then
        action="read"
        shift
    fi

    if [ "$1" = "currentHost" ];
    then
        host_arg="-currentHost"
        shift
    fi


    domain="$1"
    shift

    key="$1"
    shift

    type_arg=""
    if [ ! "$action" = "delete" ] && [ ! "$action" = "read" ];
    then
        if [ "$1" != "none" ];
        then
            type_arg="$1"
        fi
        shift
    fi

    if [ "$type_arg" = "-dict-add" ];
    then
        dict_key="$1"
        shift
    fi

    value="$*"

    if [ -n "${_sudo:+x}" ];
    then
        cmd="sudo defaults"
    else
        cmd="defaults"
    fi

    if [ -n "${host_arg:+x}" ];
    then
        cmd="$cmd $host_arg"
    fi


    cmd="$cmd $action"

    cmd=$(printf "%s %q" "$cmd" "$domain")

    cmd=$(printf "%s %q" "$cmd" "$key")

    if [ -n "${type_arg:+x}" ];
    then
        cmd=$(printf "%s %q" "$cmd" "$type_arg")
    fi

    if [ -n "${dict_key:+x}" ];
    then
        cmd=$(printf "%s %q" "$cmd" "$dict_key")
    fi

    if [ "$action" != "delete" ] && [ "$action" != "read" ];
    then
        [ -z "${value:+x}" ] && quit "Value unset" 1
        cmd=$(printf "%s %q" "$cmd" "$value")
    fi
    printf "%s" "$cmd"
    # if [ "$type_arg" = "none" ];
    # then
    #     echo "no type arg"
    #     printf "$_sudo defaults %q %q %q %q %q" "$host_arg" "$action" "$domain" "$key" "$value"
    # elif [ ! -z "$dict_key" ];
    # then
    #     echo "dict key"
    #     printf "$_sudo defaults %q %q %q %q %q %q" "$host_arg" "$action" "$domain" "$key" "$type_arg" "$dict_key" "$value"
    # elif [ ! -z "$host_arg" ];
    # then
    #     printf "$_sudo defaults %s %s %q %q %q %q" "$host_arg" "$action" "$domain" "$key" "$type_arg" "$value"
    # elif [ "$action" = "delete" ];
    # then
    #     printf "$_sudo defaults %s %s %q %q" "$host_arg" "$action" "$domain" "$key"
    # else
    #     printf "$_sudo defaults %s %q %q %q %q" "$action" "$domain" "$key" "$type_arg" "$value"
    # fi
}

_runcmd(){
    _cmd="$1"
    if [ -n "${ECHO_CMD:+x}" ] && [ "$ECHO_CMD" -eq 1 ];
    then
        echo "$_cmd"
    elif [ -n "${ECHO_CMD:+x}" ] && [ "$ECHO_CMD" -eq 2 ];
    then
        echo "$_cmd"
        sh -c "$_cmd"
    else
        sh -c "$_cmd"
    fi
}

readpref(){
    msg="$1"
    shift
    cmd="$(_genprefcmd read "$@")"
    log "$msg"
    _runcmd "$cmd"
}

deletepref(){
    msg="$1"
    shift
    if ! readpref "checking if preference exists" "$@";
    then
        ret=$?
        log "Preference wasn't found. Nothing to delete."
        return $ret
    fi

    cmd="$(_genprefcmd delete "$@")"
    log "$msg"
    _runcmd "$cmd" || log "Possible delete pref failure"
}

setpref(){
    msg="$1"
    shift
    cmd="$(_genprefcmd "$@")"
    echo "$msg"
    _runcmd "$cmd" || quit "setpref failed" $?
}

sudo_setpref(){
    if [ "${NO_SUDO:-0}" -eq 1 ];
    then
        log "Sudo disabled. Not configuring $1"
        return
    fi
    msg="$1"
    shift
    cmd=$(_genprefcmd use_sudo "$@")
    log "[SUDO] $msg"
    _runcmd "$cmd" || quit "sudo setpref failed" $?
}



restart_thing(){
    _thing="$1"
    log "Restarting $_thing"
    _cmd="killall \"$_thing\""
    _runcmd "$_cmd" || quit "restart \'$1\' failed" $?
}

# Safari
do_safari(){
    setpref "Safari default search engine: Duck Duck Go" "com.apple.Safari" SearchProviderIdentifier -string com.duckduckgo
    setpref "Safari disable auto-open safe downloads" "com.apple.Safari" AutoOpenSafeDownloads -bool False
    setpref "Safari disable password auto-fill" com.apple.Safari AutoFillPasswords -bool False
    setpref "Safari disallow websites to ask to send notifications" 'com.apple.Safari' 'CanPromptForPushNotifications' -bool False
    setpref "Safari show status bar" 'com.apple.Safari' 'ShowOverlayStatusBar' -bool True
    setpref "Safari enable Developer menu" 'com.apple.Safari' 'IncludeDevelopMenu' -bool True
    setpref "Safari enable Developer menu" 'com.apple.Safari' 'WebKitPreferences.developerExtrasEnabled' -bool True
    setpref "Safari enable Developer menu" 'com.apple.Safari' 'WebKitDeveloperExtrasEnabledPreferenceKey' -bool True
    setpref "Safari enable Developer menu" 'com.apple.Safari.SandboxBroker' ShowDevelopMenu -bool True
    setpref "Safari find on page match contains" "com.apple.Safari" FindOnPageMatchesWordStartsOnly -bool False
    setpref "Enable Hide IP address, set 'for trackers only'" "com.apple.Safari" WBSPrivacyProxyAvailabilityTraffic -int 33422564
    setpref "Disable privacy-preserving ad measurement" 'com.apple.Safari' WebKitPreferences.privateClickMeasurementEnabled -bool False
    setpref "Use Advanced tracking and fingerprinting protections for all websited" com.apple.Safari EnableEnhancedPrivacyInRegularBrowsing -bool True


}

# Finder
do_finder(){
    setpref "Finder: show path bar" com.apple.finder ShowPathbar -bool true
    setpref "Finder: show status bar" 'com.apple.finder' 'ShowStatusBar' -bool True
    setpref "Finder: show all filename extensions" NSGlobalDomain AppleShowAllExtensions -bool true
    setpref "Finder: preferred view - columns" 'com.apple.finder' 'FXPreferredViewStyle' -string clmv
    setpref "Finder: Show hard drives on desktop" 'com.apple.finder' 'ShowHardDrivesOnDesktop' -bool True
    setpref "Finder: set new window target path to /Users/$USER/" com.apple.finder NewWindowTargetPath -string "file:///Users/$USER/"
    setpref "Finder: set new window target to Home" com.apple.finder NewWindowTarget -string PfHm
    setpref "Finder: show mounted servers on desktop" 'com.apple.finder' 'ShowMountedServersOnDesktop' -bool True
    setpref "Finder: Use stacks" com.apple.finder FXPreferredGroupBy -string Kind
    setpref "Finder: User stacks" com.apple.finder DesktopViewSettings -dict-add IconViewSettings '<dict><key>arrangeBy</key><string>dateAdded</string><key>backgroundColorBlue</key><real>1.0</real><key>backgroundColorGreen</key><real>1.0</real><key>backgroundColorRed</key><real>1.0</real><key>backgroundType</key><integer>0</integer><key>gridOffsetX</key><real>0.0</real><key>gridOffsetY</key><real>0.0</real><key>gridSpacing</key><real>54.0</real><key>iconSize</key><real>64.0</real><key>labelOnBottom</key><true /><key>showIconPreview</key><true /><key>showItemInfo</key><false /><key>textSize</key><real>12.0</real><key>viewOptionsVersion</key><integer>1</integer></dict>'
    setpref "Finder: User stacks" com.apple.finder DesktopViewSettings -dict-add GroupBy '<string>Kind</string>'
    restart_thing Finder
}


# Trackpad, mouse & keyboard
do_trackpad_mouse_keyboard(){
    setpref "Trackpad: enable set tap to click" com.apple.AppleMultitouchTrackpad Clicking -bool True
    setpref "Trackpad (bluetooth): enable tap to click" com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool True
    setpref "All trackpads: enable tap to click" NSGlobalDomain com.apple.mouse.tapBehavior -int 0
    setpref "All trackpads: enable tap to click" currentHost NSGlobalDomain com.apple.mouse.tapBehavior -int 0
    setpref "Set mouse speed" '.GlobalPreferences' 'com.apple.mouse.scaling' -float 1.5
    setpref "User keyboard navigation to move focus between controls" '.GlobalPreferences' 'AppleKeyboardUIMode' -int 2
}

# Menu bar
do_menubar()
{
    setpref "Disable AirPlay in menu bar" 'com.apple.airplay' 'showInMenuBarIfPresent' -bool False
    deletepref "Disable AirPlay in menu bar" 'com.apple.systemuiserver' 'NSStatusItem Visible com.apple.menuextra.airplay'
    deletepref "Disable AirPlay in menu bar" 'com.apple.systemuiserver' 'NSStatusItem Preferred Position com.apple.menuextra.airplay'
    setpref "Disable AirPlay in menu bar" 'com.apple.controlcenter' 'NSStatusItem Preferred Position com.apple.menuextra.airplay' -bool False
    setpref "Set of enabled menu extras" 'com.apple.systemuiserver' 'menuExtras' "none" '<array><string>/System/Library/CoreServices/Menu Extras/AirPort.menu</string><string>/System/Library/CoreServices/Menu Extras/TimeMachine.menu</string><string>/System/Library/CoreServices/Menu Extras/Clock.menu</string><string>/System/Library/CoreServices/Menu Extras/VPN.menu</string><string>/System/Library/CoreServices/Menu Extras/Volume.menu</string><string>/System/Library/CoreServices/Menu Extras/User.menu</string></array>'

    setpref "Disable Siri in the menu bar" currentHost com.apple.controlcenter Siri -int 8
    setpref "Disable Spotlight in the menu bar" currentHost com.apple.Spotlight MenuItemHidden -bool True

}

# Dock & Mission Control
do_dock_mission_control(){
    # Top left: Desktop
    setpref "Hot corner top left: Desktop" 'com.apple.dock' 'wvous-tl-corner' -int 4
    setpref "Hot corner top left: no modifier" 'com.apple.dock' 'wvous-tl-modifier' -int 0
    # Bottom left: screen saver
    setpref "Hot corner bottom left: Start Screen Saver" 'com.apple.dock' 'wvous-bl-corner' -int 5
    setpref "Hot corner bottom left: no modifier" 'com.apple.dock' 'wvous-bl-modifier' -int 0
    # Top right: Mission Control
    setpref "Hot corner top right: Mission Control"  'com.apple.dock' 'wvous-tr-corner' -int 2
    setpref "Hot corner top right: no modifier" 'com.apple.dock' 'wvous-tr-modifier' -int 0
    # Bottom right: Application Windows
    setpref "Hot corner bottom right: Application Windows" 'com.apple.dock' 'wvous-br-corner' -int 3
    setpref "Hot corner bottom right: no modifier" 'com.apple.dock' 'wvous-br-modifier' -int 0

    setpref "Spaces: disable most recent use arrangement" 'com.apple.dock' 'mru-spaces' -bool False
    setpref "Dock: set size" 'com.apple.dock' 'tilesize' -float 33.0
    setpref "Dock: enable magnification" 'com.apple.dock' 'magnification' -bool True
    setpref "Dock: set magnification size" 'com.apple.dock' 'largesize' -float 51.0
    setpref "Dock: set orientation to Left" 'com.apple.dock' 'orientation' -string left
    restart_thing Dock
}


do_misc(){
    setpref "Set screen capture location to ~/Pictures/Screenshots" com.apple.screencapture location -string "~/Pictures/Screenshots"
    setpref "Enable dark mode" '.GlobalPreferences' 'AppleInterfaceStyle' -string Dark
    # iterm2 wants this
    setpref "Disable close windows when quitting application" NSGlobalDomain NSQuitAlwaysKeepsWindows -bool False
    setpref "Activity Monitor: show all processes" com.apple.ActivityMonitor ShowCategory -int 100
    setpref "Set scrollbars to Always" NSGlobalDomain AppleShowScrollBars -string Always
}

# TextEdit
do_textedit(){
    setpref "TextEdit: Format for new documents - Plain text"  'com.apple.TextEdit' 'RichText' -int 0
}


# Mail
do_mail(){
    setpref "Mail: add mark as read/unread toolbar buttons" com.apple.mail 'NSToolbar Configuration MainWindow' -dict-add 'TB Item Identifiers' '<array><string>checkNewMail:</string><string>showComposeWindow:</string><string>NSToolbarSpaceItem</string><string>unread_read</string><string>NSToolbarFlexibleSpaceItem</string><string>archiveMessages:</string><string>delete_junk</string><string>reply_replyAll_forward</string><string>FlaggedStatus</string><string>muteFromToolbar:</string><string>moveMessagesFromToolbar:</string><string>NSToolbarFlexibleSpaceItem</string><string>Search</string></array>' || exit 1
    setpref "Mail: add mark as read/unread toolbar buttons" com.apple.mail 'NSToolbar Configuration MainWindow' -dict-add 'TB Default Item Identifiers' '<array><string>checkNewMail:</string><string>showComposeWindow:</string><string>NSToolbarSpaceItem</string><string>NSToolbarFlexibleSpaceItem</string><string>archiveMessages:</string><string>delete_junk</string><string>reply_replyAll_forward</string><string>FlaggedStatus</string><string>muteFromToolbar:</string><string>moveMessagesFromToolbar:</string><string>NSToolbarFlexibleSpaceItem</string><string>Search</string></array>'
    setpref "Mail: fixed-width font for plain text messages" com.apple.mail AutoSelectFont -bool True
}

do_system_stuff_with_sudo(){
    sudo_setpref "Login window: Name and password" '/Library/Preferences/com.apple.loginwindow.plist' 'SHOWFULLNAME' -bool True
    sudo_setpref "Firewall: enable in Security & Privacy" '/Library/Preferences/com.apple.alf.plist' 'globalstate' -int 1
    #defaults write /Library/Preferences/com.apple.com.apple.PowerManagement.plist 'AC Power' -dict-add 'System Sleep Timer' '<integer>0</integer>'

    sudo_setpref "AC Power: turn display off after 15 minutes" /Library/Preferences/com.apple.com.apple.PowerManagement.plist 'AC Power' -dict-add 'Display Sleep Timer' '<integer>15</integer>'
    sudo_setpref "Battery: turn display off after 10 minutes" /Library/Preferences/com.apple.com.apple.PowerManagement.plist 'Battery Power' -dict-add 'Display Sleep Timer' '<integer>10</integer>'
}

do_iterm2(){
    # defaults write /Users/zach/Library/Containers/com.tapbots.TweetbotMac/Data/Library/Preferences/com.tapbots.TweetbotMac.plist showStatusItem -bool False
    setpref "iterm2: enable custom prefs location" 'com.googlecode.iterm2' 'LoadPrefsFromCustomFolder' -bool True
    setpref "iTerm2: set custom prefs location to: /Users/$USER/.dotfiles/iterm-2" 'com.googlecode.iterm2' 'PrefsCustomFolder' -string /Users/"$USER"/.dotfiles/iterm-2
    setpref "iTerm2: Save changes to folder when quitting" 'com.googlecode.iterm2' 'NoSyncNeverRemindPrefsChangesLostForFile_selection' -int 0
}

do_orion(){
    setpref "Orion: vertical tabs" com.kagi.kagimacOS TabStyle -string treeStyle
    setpref "Orion: default search engine in private windows" com.kagi.kagimacOS UseDefaultSearchEngineInPrivateMode -bool True
    setpref "Orion: use third-party password provider" com.kagi.kagimacOS PasswordProvider -string thirdParty
    setpref "Orion: auto-update content blockers" com.kagi.kagimacOS ContentBlockerAutoUpdate -bool True
    setpref "Orion: 120 fps page rendering" com.kagi.kagimacOS ExperimentalFeatures "none" '<dict><key>Prefer Page Rendering Updates near 120fps</key><true /><key>Prefer Page Rendering Updates near 60fps</key><false /></dict>'
}

do_test()
{
    setpref "Disable AirPlay in menu bar" "$HOME/test.plist" 'showInMenuBarIfPresent' -bool False
    deletepref "Disable AirPlay in menu bar" "$HOME/test.plist" 'NSStatusItem Visible com.apple.menuextra.airplay'
    deletepref "Disable AirPlay in menu bar" "$HOME/test.plist" 'NSStatusItem Preferred Position com.apple.menuextra.airplay'
    setpref "Disable AirPlay in menu bar" "$HOME/test.plist" 'NSStatusItem Preferred Position com.apple.menuextra.airplay' -bool False
    setpref "Set of enabled menu extras" "$HOME/test.plist" 'menuExtras' "none" '<array><string>/System/Library/CoreServices/Menu Extras/AirPort.menu</string><string>/System/Library/CoreServices/Menu Extras/TimeMachine.menu</string><string>/System/Library/CoreServices/Menu Extras/Clock.menu</string><string>/System/Library/CoreServices/Menu Extras/VPN.menu</string><string>/System/Library/CoreServices/Menu Extras/Volume.menu</string><string>/System/Library/CoreServices/Menu Extras/User.menu</string></array>'
}

do_smb_server(){
    # configure smb server defaults in case we later turn it on
    # these settings are not exposed in the sharing preference pane
    # - disable auto-sharing of home directories
    # - disable aut-sharing of mounted volumes
    sudo_setpref "Disable default sharing of user home directories" "/Library/Preferences/SystemConfiguration/com.apple.smb.server.plist" VirtualHomeShares -bool False
    sudo_setpref "Disable default sharing of mounted Volumes" "/Library/Preferences/SystemConfiguration/com.apple.smb.server.plist" VirtualAdminShares -bool False

}

do_software_update_disable(){
    # disable automatic downloads
    # sudo_setpref 'turn off "download new updates when available"' /Library/Preferences/com.apple.SoftwareUpdate.plist AutomaticDownload -bool False

    # disable os update installation
    sudo_setpref 'turn off "install macOS updates"' /Library/Preferences/com.apple.SoftwareUpdate.plist AutomaticallyInstallMacOSUpdates -bool False

    # disable App Store auto-updates
    sudo_setpref 'turn off "install application updaets from the App Store"' /Library/Preferences/com.apple.commerce.plist AutoUpdate -bool False

    # disable critical OS updates, xprotect updates, etc.
    # sudo_setpref 'turn off "install security responses and system files"' /Library/Preferences/com.apple.SoftwareUpdate.plist CriticalUpdateInstall -bool False
    # sudo_setpref 'turn off "install security responses and system files"' /Library/Preferences/com.apple.SoftwareUpdate.plist ConfigDataInstall -bool False
}


do_safari
do_finder
do_trackpad_mouse_keyboard
do_menubar
do_dock_mission_control
do_misc
do_textedit
do_mail
do_system_stuff_with_sudo
do_smb_server
do_software_update_disable
do_iterm2
do_orion
# do_test
log "Done."
