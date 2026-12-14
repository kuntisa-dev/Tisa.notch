#!/bin/bash
# Double-click to build the latest Tisa Dynamic Island and install it in /Applications.
cd "$(dirname "$0")/.." || exit 1
log="build/install.log"; mkdir -p build; : > "$log"
exec > >(tee -a "$log") 2>&1
echo "==> Building Tisa Dynamic Island (this takes a few minutes)..."
if ! Scripts/build-release.sh; then echo "==> BUILD FAILED"; echo "INSTALL_RESULT=FAILED"; read -n1 -p "Press any key to close"; exit 1; fi
app="build/Build/Products/Release/Tisa Dynamic Island.app"
echo "==> Closing the running copy..."
osascript -e 'quit app "Tisa Dynamic Island"' 2>/dev/null; sleep 2; pkill -x "Tisa Dynamic Island" 2>/dev/null
echo "==> Installing to /Applications..."
rm -rf "/Applications/Tisa Dynamic Island.app"
ditto "$app" "/Applications/Tisa Dynamic Island.app" || { echo "INSTALL_RESULT=COPY_FAILED"; exit 1; }
# Remove build copies so Spotlight only shows the installed app
rm -rf "build/Build/Products/Release/Tisa Dynamic Island.app" "build/Build/Products/Debug/Tisa Dynamic Island.app"
echo "==> Opening Tisa Dynamic Island..."
open "/Applications/Tisa Dynamic Island.app"
echo "INSTALL_RESULT=OK"
echo "Done! You can close this window."
