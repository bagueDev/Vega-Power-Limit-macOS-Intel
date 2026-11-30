#!/bin/bash
# Entfernt VegaPPT. Nach einem Neustart lädt macOS die Kext nicht mehr.
set -eu
sudo rm -rf /Library/Extensions/VegaPPT.kext
sudo rm -f /usr/local/bin/vegappt
echo "VegaPPT entfernt – bitte neu starten."
