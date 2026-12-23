#!/bin/bash
# Double-click to build the latest Super Notch and install it in /Applications.
cd "$(dirname "$0")/.." || exit 1
log="build/install.log"; mkdir -p build; : > "$log"
exec > >(tee -a "$log") 2>&1
echo "==> Building Super Notch (this takes a few minutes)..."
if ! Scripts/build-release.sh; then echo "==> BUILD FAILED"; echo "INSTALL_RESULT=FAILED"; read -n1 -p "Press any key to close"; exit 1; fi
app="build/Build/Products/Release/Super Notch.app"
echo "==> Closing the running copy..."
osascript -e 'quit app "Super Notch"' 2>/dev/null; sleep 2; pkill -x "Super Notch" 2>/dev/null
# The app used to be called Tisa Dynamic Island; remove that copy so only one notch app runs
osascript -e 'quit app "Tisa Dynamic Island"' 2>/dev/null; pkill -x "Tisa Dynamic Island" 2>/dev/null
rm -rf "/Applications/Tisa Dynamic Island.app"
echo "==> Installing to /Applications..."
rm -rf "/Applications/Super Notch.app"
ditto "$app" "/Applications/Super Notch.app" || { echo "INSTALL_RESULT=COPY_FAILED"; exit 1; }
# Remove build copies so Spotlight only shows the installed app
rm -rf "build/Build/Products/Release/Super Notch.app" "build/Build/Products/Debug/Super Notch.app"
echo "==> Opening Super Notch..."
open "/Applications/Super Notch.app"
echo "INSTALL_RESULT=OK"
echo "Done! You can close this window."
