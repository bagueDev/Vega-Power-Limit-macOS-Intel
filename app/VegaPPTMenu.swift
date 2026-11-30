// VegaPPT – Menüleisten-App: Power-Limit-Profile und Live-Werte der Vega 56/64.
// Liest und setzt über die VegaPPT-Kext (sysctl debug.vegappt.*), GPU-Werte aus dem IORegistry.
import Cocoa
import IOKit
import ServiceManagement

let profiles: [(name: String, watts: Int, hint: String)] = [
    ("LLM", 135, "stabil unter Dauer-Rechenlast"),
    ("Spiele", 200, "höchster erlaubter Wert"),
    ("Leise", 110, "leise und sparsam"),
]
let minWatts = 80, maxWatts = 200

// MARK: - Kext (sysctl)

func sysctlInt(_ name: String) -> Int? {
    var value: Int32 = 0
    var size = MemoryLayout<Int32>.size
    return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : nil
}

/// Setzt das Limit; nil = OK, sonst Fehlertext.
func setLimit(_ watts: Int) -> String? {
    var value = Int32(watts)
    if sysctlbyname("debug.vegappt.limit", nil, nil, &value, MemoryLayout<Int32>.size) == 0 { return nil }
    let err = errno
    switch err {
    case EPERM: return "Keine Berechtigung – VegaPPT-Kext 2.0 oder neuer installieren."
    case EINVAL: return "Erlaubt sind \(minWatts)–\(maxWatts) W."
    case ENODEV: return "Keine Vega gefunden – ist die eGPU angeschlossen?"
    case EBUSY: return "SMU-Postfach belegt – bitte gleich noch einmal versuchen."
    case ENOENT: return "VegaPPT-Kext ist nicht geladen."
    default: return "Setzen fehlgeschlagen (errno \(err))."
    }
}

// MARK: - GPU-Werte (IORegistry)

func gpuStats() -> [String: Int] {
    let service = IOServiceGetMatchingService(kIOMainPortDefault,
                                              IOServiceMatching("AMDRadeonX5000_AMDVega10GraphicsAccelerator"))
    guard service != 0 else { return [:] }
    defer { IOObjectRelease(service) }
    guard let prop = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString,
                                                     kCFAllocatorDefault, 0)?.takeRetainedValue(),
          let dict = prop as? [String: Any] else { return [:] }
    var out: [String: Int] = [:]
    for (key, value) in dict { if let n = value as? NSNumber { out[key] = n.intValue } }
    return out
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: "VegaPPT")
            button.imagePosition = .imageLeading
        }
        menu.delegate = self
        item.menu = menu
        refreshTitle()
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.refreshTitle() }
    }

    func refreshTitle() {
        guard let button = item.button else { return }
        if sysctlInt("debug.vegappt.limit") == nil {
            button.title = " Kext?"
        } else if let power = sysctlInt("debug.vegappt.power") {
            button.title = " \(power) W"
        } else {
            button.title = " –"
        }
    }

    func menuWillOpen(_ menu: NSMenu) { rebuildMenu() }

    func info(_ text: String) {
        let entry = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        entry.isEnabled = false
        menu.addItem(entry)
    }

    /// Infozeile "Bezeichnung<Tab>Wert": Werte stehen in einer Spalte, Ziffern mit fester Breite.
    func row(_ label: String, _ value: String) {
        let style = NSMutableParagraphStyle()
        style.tabStops = [NSTextTab(textAlignment: .left, location: 118)]
        let size = NSFont.menuFont(ofSize: 0).pointSize
        let title = NSMutableAttributedString(string: label + "\t", attributes: [
            .font: NSFont.menuFont(ofSize: 0), .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: style])
        title.append(NSAttributedString(string: value, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: .regular),
            .foregroundColor: NSColor.labelColor, .paragraphStyle: style]))
        let entry = NSMenuItem(title: label + " " + value, action: nil, keyEquivalent: "")
        entry.attributedTitle = title
        entry.isEnabled = false
        menu.addItem(entry)
    }

    func rebuildMenu() {
        menu.removeAllItems()
        guard let limit = sysctlInt("debug.vegappt.limit") else {
            info("VegaPPT-Kext ist nicht geladen")
            info("Installation: siehe README")
            menu.addItem(.separator())
            menu.addItem(NSMenuItem(title: "Beenden", action: #selector(quit), keyEquivalent: "q"))
            return
        }
        let target = sysctlInt("debug.vegappt.target") ?? 0
        let stats = gpuStats()
        if let power = sysctlInt("debug.vegappt.power") {
            row("Leistung", "\(power) W")
            if let t = stats["Temperature(C)"] { row("Temperatur", "\(t) °C") }
            if let c = stats["Core Clock(MHz)"] { row("GPU-Takt", "\(c) MHz") }
            if let f = stats["Fan Speed(%)"] { row("Lüfter", "\(f) %") }
            if let a = stats["GPU Activity(%)"] { row("GPU-Last", "\(a) %") }
        } else {
            info("Vega nicht angeschlossen")
        }
        row("Power-Limit", limit > 0 ? "\(limit) W" : "nicht gesetzt (VBIOS)")
        menu.addItem(.separator())

        for p in profiles {
            let entry = NSMenuItem(title: "\(p.name) – \(p.watts) W", action: #selector(chooseProfile(_:)),
                                   keyEquivalent: "")
            entry.target = self
            entry.tag = p.watts
            entry.toolTip = p.hint
            entry.state = (limit == p.watts) ? .on : .off
            menu.addItem(entry)
        }
        let custom = NSMenuItem(title: "Eigener Wert …", action: #selector(customValue), keyEquivalent: "")
        custom.target = self
        if limit > 0 && !profiles.contains(where: { $0.watts == limit }) {
            custom.state = .on
            custom.title = "Eigener Wert (\(limit) W) …"
        }
        menu.addItem(custom)
        if target > 0 { row("Beim Einstecken", "\(target) W") }
        menu.addItem(.separator())

        let login = NSMenuItem(title: "Beim Anmelden starten", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        let quitItem = NSMenuItem(title: "Beenden", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    func apply(_ watts: Int) {
        if let error = setLimit(watts) {
            let alert = NSAlert()
            alert.messageText = "Power-Limit nicht gesetzt"
            alert.informativeText = error
            alert.runModal()
        }
        refreshTitle()
    }

    @objc func chooseProfile(_ sender: NSMenuItem) { apply(sender.tag) }

    @objc func customValue() {
        let alert = NSAlert()
        alert.messageText = "Power-Limit in Watt"
        alert.informativeText = "Erlaubt sind \(minWatts)–\(maxWatts) W. Gilt sofort und bei jedem Einstecken bis zum Neustart."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 120, height: 24))
        field.stringValue = String(sysctlInt("debug.vegappt.limit") ?? 135)
        alert.accessoryView = field
        alert.addButton(withTitle: "Setzen")
        alert.addButton(withTitle: "Abbrechen")
        NSApp.activate(ignoringOtherApps: true)
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        guard let watts = Int(field.stringValue.trimmingCharacters(in: .whitespaces)),
              (minWatts...maxWatts).contains(watts) else {
            let warn = NSAlert()
            warn.messageText = "Ungültiger Wert"
            warn.informativeText = "Bitte eine Zahl von \(minWatts) bis \(maxWatts) eingeben."
            warn.runModal()
            return
        }
        apply(watts)
    }

    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Anmeldeobjekt nicht geändert"
            alert.informativeText = "\(error.localizedDescription)\n\nAlternativ: Systemeinstellungen → Allgemein → Anmeldeobjekte → VegaPPT hinzufügen."
            alert.runModal()
        }
    }

    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
