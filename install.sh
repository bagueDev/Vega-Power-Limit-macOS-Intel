#!/bin/bash
# Installiert VegaPPT: Kext nach /Library/Extensions, Befehl vegappt nach /usr/local/bin.
# Aufruf im Terminal (fragt nach dem Administrator-Passwort):  ./install.sh
set -eu
cd "$(dirname "$0")"

KEXT=kext/VegaPPT.kext
if [ ! -d "$KEXT" ]; then
    if [ -d VegaPPT.kext ]; then
        KEXT=VegaPPT.kext                 # entpackte Kext aus dem Release daneben gelegt
    else
        echo "Baue die Kext (braucht Xcode) …"
        ./kext/build.sh
    fi
fi

echo "Installiere $KEXT nach /Library/Extensions …"
sudo rm -rf /Library/Extensions/VegaPPT.kext
sudo cp -R "$KEXT" /Library/Extensions/
sudo chown -R root:wheel /Library/Extensions/VegaPPT.kext

echo "Installiere vegappt nach /usr/local/bin …"
sudo mkdir -p /usr/local/bin
sudo install -m 755 cli/vegappt /usr/local/bin/vegappt

echo "Melde die Kext bei macOS an …"
if ! sudo kmutil load -p /Library/Extensions/VegaPPT.kext; then
    echo
    echo "macOS muss die Kext erst freigeben:"
    echo "  Systemeinstellungen → Datenschutz & Sicherheit → Erlauben"
    echo "danach noch einmal:  sudo kmutil load -p /Library/Extensions/VegaPPT.kext"
fi
echo
echo "Fertig. Nach einem Neustart ist VegaPPT aktiv – prüfen mit:  vegappt"
