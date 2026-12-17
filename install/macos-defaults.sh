#!/bin/bash

set -e
set -o pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
# shellcheck source=lib/helpers.sh
source "$SCRIPT_DIR/lib/helpers.sh"

if ! is_macos; then
    echo "Not macOS. Skipping macOS defaults."
    exit 0
fi

if ! is_true "${APPLY_MACOS_DEFAULTS:-0}"; then
    echo "macOS defaults are opt-in. Set APPLY_MACOS_DEFAULTS=1 to apply them."
    exit 0
fi

echo "Applying macOS system defaults..."

# Close System Settings only if it is currently running (avoids launching it on macOS 13+).
for settings_app in "System Settings" "System Preferences"; do
    if pgrep -xq "$settings_app"; then
        osascript -e "tell application \"$settings_app\" to quit" 2>/dev/null || true
    fi
done

###############################################################################
# General UI/UX                                                               #
###############################################################################

# Expand save panel by default
defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode -bool true
defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode2 -bool true

# Expand print panel by default
defaults write NSGlobalDomain PMPrintingExpandedStateForPrint -bool true
defaults write NSGlobalDomain PMPrintingExpandedStateForPrint2 -bool true

# Save to disk (not iCloud) by default
defaults write NSGlobalDomain NSDocumentSaveNewDocumentsToCloud -bool false

# Opt-in: disable the "Are you sure you want to open this application?" dialog.
# Kept off by default so macOS download quarantine prompts remain active.
if is_true "${DISABLE_MACOS_QUARANTINE:-0}"; then
    defaults write com.apple.LaunchServices LSQuarantine -bool false
fi

# Disable automatic termination of inactive apps
defaults write NSGlobalDomain NSDisableAutomaticTermination -bool true

###############################################################################
# Keyboard & Input                                                            #
###############################################################################

# Disable auto-correct
defaults write NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false

# Disable automatic capitalization
defaults write NSGlobalDomain NSAutomaticCapitalizationEnabled -bool false

# Disable smart dashes
defaults write NSGlobalDomain NSAutomaticDashSubstitutionEnabled -bool false

# Disable smart quotes
defaults write NSGlobalDomain NSAutomaticQuoteSubstitutionEnabled -bool false

# Disable auto period substitution
defaults write NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled -bool false

# Enable full keyboard access for all controls (Tab in modal dialogs)
defaults write NSGlobalDomain AppleKeyboardUIMode -int 2

# Disable press-and-hold accent picker globally in favor of key repeat (useful in editors and terminals)
defaults write NSGlobalDomain ApplePressAndHoldEnabled -bool false

# Set fast key repeat rate
defaults write NSGlobalDomain KeyRepeat -int 2
defaults write NSGlobalDomain InitialKeyRepeat -int 15

###############################################################################
# Finder                                                                      #
###############################################################################

# Show hidden files by default
defaults write com.apple.finder AppleShowAllFiles -bool true

# Show all filename extensions
defaults write NSGlobalDomain AppleShowAllExtensions -bool true

# Show status bar
defaults write com.apple.finder ShowStatusBar -bool true

# Show path bar
defaults write com.apple.finder ShowPathbar -bool true

# Display full POSIX path in Finder title bar
defaults write com.apple.finder _FXShowPosixPathInTitle -bool true

# Keep folders on top when sorting by name
defaults write com.apple.finder _FXSortFoldersFirst -bool true

# When performing a search, search the current folder by default
defaults write com.apple.finder FXDefaultSearchScope -string "SCcf"

# Disable the warning when changing a file extension
defaults write com.apple.finder FXEnableExtensionChangeWarning -bool false

# Avoid creating .DS_Store files on network or USB volumes
defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true
defaults write com.apple.desktopservices DSDontWriteUSBStores -bool true

# Use list view in all Finder windows by default (icnv, clmv, glyv)
defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"

###############################################################################
# Dock                                                                        #
###############################################################################

# Set Dock icon size
defaults write com.apple.dock tilesize -int 36

# Enable Dock magnification
defaults write com.apple.dock magnification -bool true
defaults write com.apple.dock largesize -int 54

# Minimize windows using scale effect (instead of genie)
defaults write com.apple.dock mineffect -string "scale"

# Don't show recent applications in Dock
defaults write com.apple.dock show-recents -bool false

# Automatically hide and show the Dock
defaults write com.apple.dock autohide -bool true

# Remove the auto-hiding Dock delay
defaults write com.apple.dock autohide-delay -float 0

# Shorten the animation when hiding/showing the Dock
defaults write com.apple.dock autohide-time-modifier -float 0.3

###############################################################################
# Screenshots                                                                 #
###############################################################################

# Save screenshots to ~/Screenshots
mkdir -p "$HOME/Screenshots"
defaults write com.apple.screencapture location -string "$HOME/Screenshots"

# Save screenshots in PNG format (other options: BMP, GIF, JPG, PDF, TIFF)
defaults write com.apple.screencapture type -string "png"

# Disable shadow in screenshots
defaults write com.apple.screencapture disable-shadow -bool true

###############################################################################
# Safari & WebKit                                                             #
###############################################################################

# Safari preferences live in a TCC-protected container on modern macOS and
# require Full Disk Access for the terminal. Fail softly so the rest of the
# defaults still apply.
SAFARI_DEFAULTS_APPLIED=0
if defaults write com.apple.Safari ShowFullURLInSmartSearchField -bool true 2>/dev/null &&
    defaults write com.apple.Safari IncludeDevelopMenu -bool true 2>/dev/null &&
    defaults write com.apple.Safari WebKitDeveloperExtrasEnabledPreferenceKey -bool true 2>/dev/null &&
    defaults write com.apple.Safari com.apple.Safari.ContentPageGroupIdentifier.WebKit2DeveloperExtrasEnabled -bool true 2>/dev/null; then
    SAFARI_DEFAULTS_APPLIED=1
else
    echo "Skipping Safari defaults (grant Full Disk Access to your terminal to configure Safari)."
fi

# Add a context menu item for showing the Web Inspector in web views
defaults write NSGlobalDomain WebKitDeveloperExtras -bool true

###############################################################################
# Terminal & iTerm 2                                                          #
###############################################################################

# Only use UTF-8 in Terminal.app
defaults write com.apple.terminal StringEncodings -array 4

###############################################################################
# Activity Monitor                                                            #
###############################################################################

# Show the main window when launching Activity Monitor
defaults write com.apple.ActivityMonitor OpenMainWindow -bool true

# Show all processes in Activity Monitor
defaults write com.apple.ActivityMonitor ShowCategory -int 0

# Sort Activity Monitor results by CPU usage
defaults write com.apple.ActivityMonitor SortColumn -string "CPUUsage"
defaults write com.apple.ActivityMonitor SortDirection -int 0

###############################################################################
# TextEdit                                                                    #
###############################################################################

# Use plain text mode by default
defaults write com.apple.TextEdit RichText -int 0

# Open and save files as UTF-8
defaults write com.apple.TextEdit PlainTextEncoding -int 4
defaults write com.apple.TextEdit PlainTextEncodingForWrite -int 4

###############################################################################
# Restart affected applications                                               #
###############################################################################

# Avoid killing user apps like Safari (would discard open tabs/form state).
APPS_TO_RESTART=(
    "Finder"
    "Dock"
    "SystemUIServer"
)

for app in "${APPS_TO_RESTART[@]}"; do
    killall "$app" &>/dev/null || true
done

if [ "$SAFARI_DEFAULTS_APPLIED" -eq 1 ]; then
    echo "Restart Safari for Safari defaults to take effect."
fi
echo "macOS defaults applied. Some changes may require a logout/restart to take effect."
