import Cocoa
import CoreGraphics

struct InfoSection { let title: String; let rows: [(label: String, value: String)] }

struct MonitorInfo: Identifiable {
    let id: CGDirectDisplayID
    let name: String
    let summary: String            // "3840x2160 @ 144 Hz"
    let sections: [InfoSection]
    /// "Section|Label" -> value, for comparisons. Labels that are different by definition
    /// between any two displays are left out so they never show up as "differences".
    var flat: [String: String] {
        let skip: Set<String> = ["Name", "Display ID", "UUID", "Position", "Main display", "Mirroring", "Asleep", "Built-in"]
        var d: [String: String] = [:]
        for s in sections { for r in s.rows where !skip.contains(r.label) { d["\(s.title)|\(r.label)"] = r.value } }
        return d
    }
}

private func screen(for d: CGDirectDisplayID) -> NSScreen? {
    NSScreen.screens.first {
        ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == d
    }
}

private func yn(_ b: Bool) -> String { b ? "Yes" : "No" }
private func f(_ v: Double, _ digits: Int = 2) -> String { String(format: "%.\(digits)f", v) }

func onlineDisplays() -> [CGDirectDisplayID] {
    var n: UInt32 = 0
    CGGetOnlineDisplayList(0, nil, &n)
    var ids = [CGDirectDisplayID](repeating: 0, count: Int(n))
    CGGetOnlineDisplayList(n, &ids, &n)
    // built-in first, then main, then by ID
    return ids.sorted { a, b in
        let ka = (CGDisplayIsBuiltin(a) != 0 ? 0 : (CGDisplayIsMain(a) != 0 ? 1 : 2), a)
        let kb = (CGDisplayIsBuiltin(b) != 0 ? 0 : (CGDisplayIsMain(b) != 0 ? 1 : 2), b)
        return ka < kb
    }
}

func monitorInfo(_ d: CGDirectDisplayID) -> MonitorInfo {
    let scr = screen(for: d)
    let builtin = CGDisplayIsBuiltin(d) != 0
    let name = scr?.localizedName ?? (builtin ? "Built-in Display" : "Display \(d)")
    let mode = CGDisplayCopyDisplayMode(d)
    let hz = mode?.refreshRate ?? 0
    let w = mode?.width ?? 0, h = mode?.height ?? 0
    let pw = mode?.pixelWidth ?? 0, ph = mode?.pixelHeight ?? 0
    let summary = mode == nil ? "no mode" : "\(w)x\(h) @ \(hz > 0 ? f(hz, hz.rounded() == hz ? 0 : 2) : "?") Hz"

    // Identity
    var uuidStr = "unknown"
    if let u = CGDisplayCreateUUIDFromDisplayID(d)?.takeRetainedValue(), let s = CFUUIDCreateString(nil, u) { uuidStr = s as String }
    let identity = InfoSection(title: "Identity", rows: [
        ("Name", name),
        ("Display ID", "\(d)"),
        ("UUID", uuidStr),
        ("Vendor ID", String(format: "0x%04X", CGDisplayVendorNumber(d))),
        ("Model ID", String(format: "0x%04X (%u)", CGDisplayModelNumber(d), CGDisplayModelNumber(d))),
        ("Serial", CGDisplaySerialNumber(d) == 0 ? "none" : "\(CGDisplaySerialNumber(d))"),
        ("Built-in", yn(builtin)),
        ("Main display", yn(CGDisplayIsMain(d) != 0)),
        ("Mirroring", CGDisplayIsInMirrorSet(d) != 0 ? "On (of \(CGDisplayMirrorsDisplay(d)))" : "Off"),
        ("Asleep", yn(CGDisplayIsAsleep(d) != 0)),
    ])

    // Mode
    var maxHz = 0.0
    var modeCount = 0
    for m in (CGDisplayCopyAllDisplayModes(d, nil) as? [CGDisplayMode]) ?? [] where m.pixelWidth == pw && m.pixelHeight == ph && m.width == w {
        maxHz = max(maxHz, m.refreshRate); modeCount += 1
    }
    let scale = w > 0 ? Double(pw) / Double(w) : 0
    let modeSec = InfoSection(title: "Mode", rows: [
        ("Resolution (points)", "\(w) x \(h)"),
        ("Resolution (pixels)", "\(pw) x \(ph)"),
        ("Scale", "\(f(scale, 1))x" + (scale > 1 ? " (HiDPI)" : "")),
        ("Refresh rate", hz > 0 ? "\(f(hz)) Hz" : "unreported"),
        ("Max refresh at this size", maxHz > 0 ? "\(f(maxHz)) Hz" : "unknown"),
        ("Mode ID", mode.map { "\($0.ioDisplayModeID)" } ?? "-"),
        ("I/O flags", mode.map { String(format: "0x%X", $0.ioFlags) } ?? "-"),
        ("Desktop-usable mode", mode.map { yn($0.isUsableForDesktopGUI()) } ?? "-"),
    ])

    // Geometry
    let b = CGDisplayBounds(d)
    let mm = CGDisplayScreenSize(d)
    let diag = (mm.width > 0 && mm.height > 0) ? (mm.width * mm.width + mm.height * mm.height).squareRoot() / 25.4 : 0
    let ppi = mm.width > 0 ? Double(pw) / (Double(mm.width) / 25.4) : 0
    let geo = InfoSection(title: "Geometry", rows: [
        ("Position", "\(Int(b.origin.x)), \(Int(b.origin.y))"),
        ("Rotation", "\(Int(CGDisplayRotation(d)))°"),
        ("Physical size", mm.width > 0 ? "\(Int(mm.width)) x \(Int(mm.height)) mm" : "unreported"),
        ("Diagonal", diag > 0 ? "\(f(diag, 1)) in" : "unreported"),
        ("Pixel density", ppi > 0 ? "\(Int(ppi.rounded())) ppi" : "unknown"),
    ])

    // Color
    var csName = "unknown"
    if let cs = CGDisplayCopyColorSpace(d).name { csName = cs as String }
    var color: [(String, String)] = [("Color profile", scr?.colorSpace?.localizedName ?? csName),
                                     ("Color space ID", csName)]
    if let scr = scr {
        color.append(("Bits per sample", "\(scr.depth.bitsPerSample)"))
        color.append(("EDR max (potential)", f(Double(scr.maximumPotentialExtendedDynamicRangeColorComponentValue))))
        color.append(("EDR max (now)", f(Double(scr.maximumExtendedDynamicRangeColorComponentValue))))
        color.append(("EDR reference", f(Double(scr.maximumReferenceExtendedDynamicRangeColorComponentValue))))
        color.append(("Backing scale", "\(f(Double(scr.backingScaleFactor), 1))x"))
    } else {
        color.append(("Screen details", "not visible to AppKit"))
    }
    color.append(("Unit has ICC profile", yn(CGDisplayCopyColorSpace(d).copyICCData() != nil)))
    let colorSec = InfoSection(title: "Color", rows: color)

    return MonitorInfo(id: d, name: name, summary: summary, sections: [identity, modeSec, geo, colorSec])
}
