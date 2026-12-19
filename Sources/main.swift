import Cocoa
import CoreGraphics
import ServiceManagement

// DisplayFix: menu bar button that runs the manual "drop resolution, then restore" fix
// on every active display. Left-click = fix now. Right-click = menu.

let lowWidth = 3008, lowHeight = 1692   // intermediate mode used by the manual fix
let holdSeconds = 3.0                   // time spent at the low mode so the link fully retrains

func log(_ s: String) {
    let line = "\(ISO8601DateFormatter().string(from: Date())) \(s)\n"
    let dir = NSHomeDirectory() + "/Library/Logs/DisplayFix"
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let path = dir + "/displayfix.log"
    if let h = FileHandle(forWritingAtPath: path) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); h.closeFile() }
    else { try? line.write(toFile: path, atomically: true, encoding: .utf8) }
}

func activeDisplays() -> [CGDirectDisplayID] {
    var n: UInt32 = 0
    CGGetActiveDisplayList(0, nil, &n)
    var ids = [CGDirectDisplayID](repeating: 0, count: Int(n))
    CGGetActiveDisplayList(n, &ids, &n)
    return ids.filter { CGDisplayIsBuiltin($0) == 0 }
}

func allModes(_ d: CGDirectDisplayID) -> [CGDisplayMode] {
    let opts = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
    return (CGDisplayCopyAllDisplayModes(d, opts) as? [CGDisplayMode]) ?? []
}

func setMode(_ pairs: [(CGDirectDisplayID, CGDisplayMode)]) -> Bool {
    var cfg: CGDisplayConfigRef?
    guard CGBeginDisplayConfiguration(&cfg) == .success else { return false }
    for (d, m) in pairs { CGConfigureDisplayWithDisplayMode(cfg, d, m, nil) }
    return CGCompleteDisplayConfiguration(cfg, .permanently) == .success
}


// Menu bar icon: HDMI cable + plug on the left (pointing at the monitor), monitor on the right (template image).
func makeIcon(busy: Bool = false) -> NSImage {
    let img = NSImage(size: NSSize(width: 36, height: 18), flipped: false) { _ in
        NSColor.black.setStroke(); NSColor.black.setFill()
        // monitor
        let screen = NSBezierPath(roundedRect: NSRect(x: 19.5, y: 6.0, width: 15, height: 10.5), xRadius: 1.8, yRadius: 1.8)
        screen.lineWidth = 1.5; screen.stroke()
        let stand = NSBezierPath(); stand.lineWidth = 1.5
        stand.move(to: NSPoint(x: 27, y: 6.0)); stand.line(to: NSPoint(x: 27, y: 3.0))
        stand.move(to: NSPoint(x: 23.5, y: 2.2)); stand.line(to: NSPoint(x: 30.5, y: 2.2))
        stand.stroke()
        if busy { NSBezierPath(ovalIn: NSRect(x: 25, y: 9.5, width: 4, height: 4)).fill() }
        // HDMI plug: horizontal, facing the monitor, chamfered lower-right corner (HDMI type A shape)
        let plug = NSBezierPath()
        plug.move(to: NSPoint(x: 8.5, y: 13.5))
        plug.line(to: NSPoint(x: 17.0, y: 13.5))
        plug.line(to: NSPoint(x: 17.0, y: 10.5))
        plug.line(to: NSPoint(x: 15.0, y: 8.5))
        plug.line(to: NSPoint(x: 8.5, y: 8.5))
        plug.close(); plug.fill()
        // strain relief + cable heading left and down
        NSBezierPath(roundedRect: NSRect(x: 5.5, y: 9.3, width: 3.5, height: 3.4), xRadius: 0.8, yRadius: 0.8).fill()
        let cable = NSBezierPath(); cable.lineWidth = 1.7; cable.lineCapStyle = .round
        cable.move(to: NSPoint(x: 5.5, y: 11.0))
        cable.curve(to: NSPoint(x: 1.2, y: 3.0), controlPoint1: NSPoint(x: 2.0, y: 11.0), controlPoint2: NSPoint(x: 1.2, y: 7.0))
        cable.stroke()
        return true
    }
    img.isTemplate = true
    return img
}

/// The intermediate mode: 3008x1692 if the display offers it, otherwise the largest mode with the
/// same aspect ratio that is at most 85% of the current width. Prefers 120 Hz, then the highest rate.
func pickLowMode(for d: CGDirectDisplayID, current cur: CGDisplayMode) -> CGDisplayMode? {
    let usable = allModes(d).filter { $0.isUsableForDesktopGUI() }
    func best(_ c: [CGDisplayMode]) -> CGDisplayMode? {
        c.first(where: { Int($0.refreshRate.rounded()) == 120 }) ?? c.max(by: { $0.refreshRate < $1.refreshRate })
    }
    if let m = best(usable.filter { $0.width == lowWidth && $0.height == lowHeight }) { return m }
    let aspect = Double(cur.width) / Double(cur.height)
    let smaller = usable.filter {
        abs(Double($0.width) / Double($0.height) - aspect) < 0.01 && Double($0.width) <= Double(cur.width) * 0.85
    }
    guard let w = smaller.map({ $0.width }).max() else { return nil }
    return best(smaller.filter { $0.width == w })
}

var fixing = false

func runFix(completion: @escaping (String) -> Void) {
    if fixing { return }
    fixing = true
    let displays = activeDisplays()
    var originals: [(CGDirectDisplayID, CGDisplayMode)] = []
    var lows: [(CGDirectDisplayID, CGDisplayMode)] = []
    for d in displays {
        guard let cur = CGDisplayCopyDisplayMode(d) else { continue }
        // prefer 120 Hz at the low size (what macOS picks in Settings), else any refresh
        guard let low = pickLowMode(for: d, current: cur) else {
            log("display \(d): no suitable low mode found"); continue
        }
        originals.append((d, cur)); lows.append((d, low))
        log("display \(d): \(cur.width)x\(cur.height)@\(cur.refreshRate) -> \(low.width)x\(low.height)@\(low.refreshRate) -> back")
    }
    guard !lows.isEmpty else { fixing = false; completion("No displays to fix"); return }
    guard setMode(lows) else { fixing = false; log("lowering failed"); completion("Failed to lower resolution"); return }
    DispatchQueue.main.asyncAfter(deadline: .now() + holdSeconds) {
        let ok = setMode(originals)
        log(ok ? "restored" : "RESTORE FAILED")
        fixing = false
        completion(ok ? "Displays fixed" : "Restore failed: set resolution manually in Settings > Displays")
    }
}

final class App: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let autoKey = "autoFixAfterWake"

    func applicationDidFinishLaunching(_ n: Notification) {
        item.button?.image = makeIcon()
        item.button?.toolTip = "Click: fix displays. Right-click: monitors & settings."
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke),
            name: NSWorkspace.screensDidWakeNotification, object: nil)
    }

    @objc func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp { showMenu() } else { fix() }
    }

    func fix() {
        item.button?.image = makeIcon(busy: true)
        runFix { [weak self] msg in
            self?.item.button?.image = makeIcon()
            self?.item.button?.toolTip = msg
        }
    }

    @objc func woke() {
        guard UserDefaults.standard.bool(forKey: autoKey) else { return }
        log("screens woke; auto-fix in 8 s")
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { self.fix() }
    }

    // MARK: menu

    func showMenu() {
        let m = NSMenu()
        m.addItem(withTitle: "Fix Displays Now", action: #selector(menuFix), keyEquivalent: "").target = self
        m.addItem(.separator())

        let infos = onlineDisplays().map(monitorInfo)
        let monitors = m.addItem(withTitle: "Monitors (\(infos.count))", action: nil, keyEquivalent: "")
        monitors.submenu = monitorsMenu(infos)
        m.addItem(.separator())

        let a = m.addItem(withTitle: "Auto-fix After Display Wake", action: #selector(toggleAuto), keyEquivalent: "")
        a.target = self; a.state = UserDefaults.standard.bool(forKey: autoKey) ? .on : .off
        let l = m.addItem(withTitle: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
        l.target = self; l.state = SMAppService.mainApp.status == .enabled ? .on : .off
        m.addItem(.separator())
        m.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = m; item.button?.performClick(nil); item.menu = nil
    }

    func monitorsMenu(_ infos: [MonitorInfo]) -> NSMenu {
        let sub = NSMenu()
        let flats = infos.map { $0.flat }
        for info in infos {
            let mi = sub.addItem(withTitle: "\(info.name)  —  \(info.summary)", action: nil, keyEquivalent: "")
            mi.image = NSImage(systemSymbolName: CGDisplayIsBuiltin(info.id) != 0 ? "laptopcomputer" : "display", accessibilityDescription: nil)
            mi.submenu = detailMenu(info, allFlats: flats)
        }
        if infos.count > 1 {
            sub.addItem(.separator())
            let c = sub.addItem(withTitle: "Differences Between Monitors", action: nil, keyEquivalent: "")
            c.submenu = compareMenu(infos)
        }
        return sub
    }

    /// One monitor's settings. A row with an orange dot differs from at least one other monitor.
    /// Click a row to copy its value.
    func detailMenu(_ info: MonitorInfo, allFlats: [[String: String]]) -> NSMenu {
        let sub = NSMenu()
        for (idx, s) in info.sections.enumerated() {
            if idx > 0 { sub.addItem(.separator()) }
            sub.addItem(NSMenuItem.sectionHeader(title: s.title))
            for r in s.rows {
                let key = "\(s.title)|\(r.label)"
                let differs = allFlats.first?[key] != nil && Set(allFlats.map { $0[key] ?? "-" }).count > 1
                let line = NSMutableAttributedString(string: "\(r.label):  ", attributes: [.foregroundColor: NSColor.secondaryLabelColor])
                line.append(NSAttributedString(string: r.value, attributes: [.foregroundColor: NSColor.labelColor]))
                if differs { line.append(NSAttributedString(string: "   ●", attributes: [.foregroundColor: NSColor.systemOrange])) }
                let mi = NSMenuItem(title: "\(r.label): \(r.value)", action: #selector(copyValue(_:)), keyEquivalent: "")
                mi.attributedTitle = line
                mi.representedObject = r.value
                mi.target = self
                sub.addItem(mi)
            }
        }
        return sub
    }

    /// Only the settings whose values differ between monitors, one submenu per setting.
    func compareMenu(_ infos: [MonitorInfo]) -> NSMenu {
        let sub = NSMenu()
        let flats = infos.map { $0.flat }
        var any = false
        for (idx, s) in (infos.first?.sections ?? []).enumerated() {
            var header: NSMenuItem? = nil
            for r in s.rows {
                let key = "\(s.title)|\(r.label)"
                let vals = flats.map { $0[key] ?? "-" }
                guard flats.first?[key] != nil, Set(vals).count > 1 else { continue }
                if header == nil {
                    if any || idx > 0, sub.items.last?.isSeparatorItem == false { sub.addItem(.separator()) }
                    header = NSMenuItem.sectionHeader(title: s.title); sub.addItem(header!)
                }
                any = true
                let parent = sub.addItem(withTitle: r.label, action: nil, keyEquivalent: "")
                let rows = NSMenu()
                for (i, info) in infos.enumerated() {
                    let mi = NSMenuItem(title: "\(info.name): \(vals[i])", action: #selector(copyValue(_:)), keyEquivalent: "")
                    mi.representedObject = vals[i]; mi.target = self
                    rows.addItem(mi)
                }
                parent.submenu = rows
                parent.attributedTitle = NSAttributedString(string: "\(r.label):  " + Array(Set(vals)).sorted().joined(separator: "  ≠  "),
                                                            attributes: [.foregroundColor: NSColor.systemOrange])
            }
        }
        if !any { let n = sub.addItem(withTitle: "No differences in reported settings", action: nil, keyEquivalent: ""); n.isEnabled = false }
        return sub
    }

    @objc func copyValue(_ s: NSMenuItem) {
        guard let v = s.representedObject as? String else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(v, forType: .string)
    }

    @objc func toggleLogin() {
        let svc = SMAppService.mainApp
        do {
            if svc.status == .enabled { try svc.unregister(); log("launch at login: off") }
            else { try svc.register(); log("launch at login: on (status \(svc.status.rawValue))") }
        } catch {
            log("launch at login failed: \(error)")
            let a = NSAlert(); a.messageText = "Couldn't change Launch at Login"
            a.informativeText = error.localizedDescription; a.runModal()
        }
        if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
    @objc func menuFix() { fix() }
    @objc func toggleAuto() { let d = UserDefaults.standard; d.set(!d.bool(forKey: autoKey), forKey: autoKey) }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = App()
app.delegate = delegate
app.run()
