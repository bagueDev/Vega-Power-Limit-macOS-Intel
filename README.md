<div align="center">
  <img src="assets/icon-256.png" width="160" alt="VegaPPT-Symbol: leuchtender Blitz, darunter VegaPPT by bagueDev">

# VegaPPT – Power-Limit für die AMD Radeon RX Vega 56/64 unter macOS

</div>

Unter Linux setzt man das Power-Limit der Vega mit [LACT](https://github.com/ilya-zlobintsev/LACT) oder `amdgpu`, unter Windows mit dem Radeon-Treiber – unter macOS gab es dafür bisher nichts. **VegaPPT** schließt die Lücke: eine kleine Kernel-Erweiterung (Kext), die der Karte das Limit direkt übergibt, dazu eine **Menüleisten-App** und der Befehl `vegappt` mit Profilen.

**Menüleiste:** Das ⚡-Symbol zeigt die echte Leistung der Karte (z. B. „⚡ 135 W“). Im Menü stehen Temperatur, GPU-Takt, Lüfter und Last, die Profile LLM / Spiele / Leise mit Häkchen beim aktiven, „Eigener Wert …“ und „Beim Anmelden starten“. Kein Dock-Symbol, kein Passwort.

<img src="assets/menubar.png" width="320" alt="Menü der VegaPPT-App unter LLM-Last: Leistung 135 W, Temperatur 54 °C, GPU-Takt 1252 MHz, Lüfter 42 %, GPU-Last 97 %, Power-Limit 135 W; Profile LLM (aktiv), Spiele, Leise, Eigener Wert">

```text
$ vegappt
Vega:        134 W  ·  57 °C  ·  1281 MHz  ·  Lüfter 42 %  ·  Last 100 %
Power-Limit: 135 W (llm)
Automatisch: 135 W bei jedem Einstecken

$ vegappt spiele
Power-Limit: 200 W (spiele)
```

## Wozu?

Mit vollem Power-Limit fällt die Vega als eGPU unter Compute-Last (z. B. LLM-Inferenz mit llama.cpp) nach Sekunden bis Minuten **vom PCIe-Bus** – macOS hängt danach. Ursache sind Lastspitzen, nicht Hitze: Die Karte fiel bei nur 54 °C aus. Mit 135 W lief dieselbe Karte 11,4 Minuten Dauerlast ohne Ausfall, bei rund 7 % weniger Tempo. Spiele laufen auch mit mehr Leistung stabil – deshalb die Profile.

Das betrifft nicht nur llama.cpp (Vulkan/MoltenVK): Auch **Bildgenerierung mit [Draw Things](https://drawthings.ai)** (Stable Diffusion, Metal) läuft mit 135 W stabil. Das Limit hilft bei allem, was die Vega dauerhaft voll auslastet.

Messprotokoll mit Diagrammen und Rohdaten: [BENCHMARKS.md im Vega-Launcher](https://github.com/bagueDev/Vega56-64-MacOs-LLAMA.CPP-Launcher/blob/main/BENCHMARKS.md)

## Profile

| Befehl | Limit | Wofür |
|---|---|---|
| `vegappt llm` | 135 W | LLM-Inferenz, Bildgenerierung (Draw Things), Rendering – alles mit Dauer-Rechenlast – **Standard beim Einstecken** |
| `vegappt spiele` | 200 W | Spiele (höchster erlaubter Wert) |
| `vegappt leise` | 110 W | leise und sparsam |
| `vegappt 150` | 80–200 W | eigener Wert |
| `vegappt` / `vegappt watch` | – | Status einmal bzw. jede Sekunde: echte Leistung, Temperatur, Takt, Lüfter, Last |

- Das Limit gilt **sofort** und bei jedem weiteren Einstecken der eGPU – bis zum Neustart. Danach setzt die Kext automatisch wieder 135 W.
- **Kein `sudo` nötig.** Die Kext nimmt nur Werte von 80 bis 200 W an, mehr ist nie möglich – egal wer es versucht.
- Die angezeigte Leistung kommt **direkt von der Karte** (SMU). Der Wert, den macOS selbst meldet („Total Power“), ist unter Last etwa 2,5-mal zu hoch.

> **Wichtig:** Nach dem Spielen wieder `vegappt llm` setzen, bevor ein LLM startet – mit 200 W kann die Vega unter Dauer-Rechenlast wieder abstürzen.

## Voraussetzungen

- Intel-Mac mit AMD Radeon RX **Vega 56 oder 64** (PCI-ID `1002:687F`), getestet als eGPU
- **SIP so weit gelockert, dass Kexts ohne Apple-Signatur laden** (getestet mit `csrutil disable` in der Recovery)
- Mac mit T2-Chip: Startsicherheitsdienstprogramm → **Reduzierte Sicherheit**, Kernel-Erweiterungen erlauben
- Zum Selberbauen: **Xcode**

Getestet: Mac mini 2018 (i7-8700B), macOS 15.8.3, Razer Core X, ASUS ROG Strix Vega 56.

> ⚠️ **Auf eigene Gefahr.** VegaPPT schreibt in Register der Grafikkarte, die auch Apples Treiber benutzt. Im Test lief das ohne Probleme, eine Garantie gibt es nicht.

## Installation

Im Terminal (fragt nach dem Administrator-Passwort):

```bash
git clone https://github.com/bagueDev/Vega-Power-Limit-macOS-Intel.git
cd Vega-Power-Limit-macOS-Intel
./install.sh          # baut Kext und App (oder nimmt eine entpackte VegaPPT.kext aus dem Release daneben)
```

macOS meldet danach eine blockierte Systemerweiterung → **Systemeinstellungen → Datenschutz & Sicherheit → Erlauben**, dann `sudo kmutil load -p /Library/Extensions/VegaPPT.kext` noch einmal ausführen und **neu starten**.

> Nicht `kmutil install --update-all` benutzen – das will auch die System-Kexts neu bauen und scheitert ohne Apples Kernel Development Kit. Jede neu gebaute Kext muss erneut freigegeben werden.

Prüfen: `vegappt` zeigt Limit und Leistung; im Systemprotokoll steht nach dem Einstecken `VegaPPT: auto-applied power limit 135 W`.

**Entfernen:** `./uninstall.sh` und neu starten. Startet die Vega mit VegaPPT nicht mehr: eGPU abziehen (der Mac läuft dann über die interne Grafik) und die Kext löschen.

## Wie es funktioniert

Das Power-Limit verwaltet die **SMU**, ein kleiner Prozessor auf der Grafikkarte. Linux schickt ihr dafür eine einzige Nachricht (`PPSMC_MSG_SetPptLimit`, siehe `vega10_powertune.c` und `smu9_smumgr.c` im Linux-Kernel). VegaPPT schickt dieselbe Nachricht über dieselben Postfach-Register:

| Register | Adresse (BAR5) | Zweck |
|---|---|---|
| `MP1_SMN_C2PMSG_66` | `0x58A08` | Nachricht (`0x08` = SetPptLimit, `0x61` = GetCurrPkgPwr) |
| `MP1_SMN_C2PMSG_82` | `0x58A48` | Parameter / Rückgabewert (Watt) |
| `MP1_SMN_C2PMSG_90` | `0x58A68` | Antwort (`1` = OK) |

- Apples AMD-Treiber bleibt der Besitzer der Karte; VegaPPT greift nur für die Dauer einer Nachricht auf die Register zu und wartet, wenn das Postfach belegt ist.
- Sobald die Vega erscheint (Boot oder Einstecken), setzt VegaPPT nach 5 Sekunden das zuletzt gewählte Limit – nach einem Neustart den Wert `PowerLimitWatts` aus `kext/Info.plist` (Standard 135).
- Schnittstelle für eigene Werkzeuge: `sysctl debug.vegappt.limit` (lesen/setzen, 80–200), `debug.vegappt.target` (automatischer Wert), `debug.vegappt.power` (echte Leistung, nicht in `sysctl -a` sichtbar), `debug.vegappt.lasterr`.

**Was nicht funktioniert hat:** Eine Soft-PowerPlay-Tabelle (`PP_PhmSoftPowerPlayTable`, wie VGTab) – unter macOS 15 startet die eGPU damit gar nicht mehr, selbst mit unveränderter Tabelle. Ein geändertes VBIOS lässt sich nicht flashen, weil Vega die Signatur prüft.

## Dateien

| Pfad | Inhalt |
|---|---|
| `kext/VegaPPT.cpp` | Kext: Postfach-Zugriff, `sysctl`-Schnittstelle, automatisches Setzen beim Einstecken |
| `kext/Info.plist` | Bundle-Infos, Start beim Booten, `PowerLimitWatts` |
| `kext/build.sh` | baut `kext/VegaPPT.kext` (x86_64) mit Xcode, ad-hoc signiert |
| `cli/vegappt` | Befehl mit Profilen und Statusanzeige (Bash, keine Abhängigkeiten) |
| `app/VegaPPTMenu.swift` | Menüleisten-App (Swift/AppKit, macOS 13+), liest/setzt direkt per `sysctl` und IORegistry |
| `app/build.sh` | baut `app/VegaPPT.app` mit `swiftc` |
| `app/icon/make_icon.py` | erzeugt das App-Symbol (`AppIcon.png`, `AppIcon.icns`) mit Pillow |
| `install.sh` / `uninstall.sh` | Installation und Entfernen |

## Lizenz

MIT – siehe [LICENSE](LICENSE).
