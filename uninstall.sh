#!/bin/bash
# Entfernt VegaPPT. Nach einem Neustart lädt macOS die Kext nicht mehr.
set -eu
sudo rm -rf /Library/Extensions/VegaPPT.kext
sudo rm -f /usr/local/bin/vegappt
pkill -f "VegaPPT.app/Contents/MacOS/VegaPPT" 2>/dev/null || true
rm -rf /Applications/VegaPPT.app 2>/dev/null || sudo rm -rf /Applications/VegaPPT.app
echo "VegaPPT entfernt – bitte neu starten."
