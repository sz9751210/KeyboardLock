import AppKit

setvbuf(stdout, nil, _IONBF, 0)
var failures = 0
func check(_ name: String, _ ok: Bool) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }
func spin(_ s: TimeInterval) {
    let end = Date().addingTimeInterval(s)
    while Date() < end { RunLoop.main.run(mode: .default, before: min(end, Date().addingTimeInterval(0.02))) }
}
// Optional argument: directory for window snapshots.
func snapshot(_ d: AppDelegate, _ name: String) {
    guard CommandLine.arguments.count > 1, let v = d.window.contentView else { return }
    v.layoutSubtreeIfNeeded()
    let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    d.window.effectiveAppearance.performAsCurrentDrawingAppearance {
        NSColor.windowBackgroundColor.setFill(); v.bounds.fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    v.cacheDisplay(in: v.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: CommandLine.arguments[1] + "/\(name).png"))
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let d = AppDelegate()
d.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
spin(0.2)
snapshot(d, "idle")

// Event filter: fed directly, so it needs no permission and never touches the real keyboard.
do {
    let f = KeyboardLocker()
    func k(_ down: Bool, _ code: CGKeyCode = 90) -> Bool {
        f.shouldBlock(down ? .keyDown : .keyUp, CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)!)
    }
    func flags(_ v: CGEventFlags, _ code: CGKeyCode = 55) -> Bool {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true)!
        e.type = .flagsChanged; e.flags = v
        return f.shouldBlock(.flagsChanged, e)
    }
    func sys(_ subtype: Int16) -> Bool {
        let e = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: 0, context: nil, subtype: subtype, data1: (99 << 16) | 0x0A00, data2: -1)!.cgEvent!
        return f.shouldBlock(CGEventType(rawValue: 14)!, e)
    }
    check("filter: passes the release of a key held before the lock", !k(false, 80))
    check("filter: blocks key down and key up", k(true) && k(false))
    check("filter: blocks modifiers, passes their full release", flags(.maskCommand) && !flags([]))
    check("filter: with Caps Lock on, still passes the full release", !flags(.maskAlphaShift))
    check("filter: always blocks the Caps Lock key", flags(.maskAlphaShift, 57) && flags([], 57))
    check("filter: blocks media keys, passes extra mouse buttons", sys(8) && !sys(7))
    check("filter: counts blocked keys", f.blockedCount == 2)
}

// Caps Lock: flips the real state for a moment, then puts it back.
if let before = CapsLock.isOn {
    let flipped = CapsLock.set(!before) && CapsLock.isOn == !before
    check("caps lock: reads and sets the state", CapsLock.set(before) && flipped && CapsLock.isOn == before)
} else {
    check("caps lock: reads and sets the state", false)
}

// Version comparison: canned responses, no network.
do {
    func result(_ tag: String, _ current: String) -> UpdateChecker.Result {
        UpdateChecker.evaluate(Data("{\"tag_name\":\"\(tag)\"}".utf8), current: current)
    }
    check("update: finds a newer version", result("v1.1", "1.0") == .available("1.1"))
    check("update: compares numbers, not text", result("v1.10", "1.9") == .available("1.10"))
    check("update: same version, with or without a trailing zero",
          result("v1.0", "1.0") == .upToDate && result("v1.0.0", "1.0") == .upToDate)
    check("update: ignores an older release", result("v1.0", "1.1") == .upToDate)
    check("update: rejects bad data", result("nightly", "1.0") == .failed && result("v", "1.0") == .failed
          && UpdateChecker.evaluate(Data("oops".utf8), current: "1.0") == .failed)
    let item = NSApp.mainMenu?.item(at: 0)?.submenu?.item(at: 0)
    check("update: menu item is wired up", item?.action == #selector(AppDelegate.checkForUpdates)
          && item?.target === d && d.validateMenuItem(item!))
}

// Permission pane: its name and flow depend on the macOS version.
do {
    func guide(_ major: Int, _ minor: Int) -> PermissionGuide {
        PermissionGuide(OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0))
    }
    check("permission: macOS 13 to 26 use Accessibility", [(13, 0), (15, 5), (26, 4)].allSatisfy {
        guide($0.0, $0.1).pane == "「輔助使用」" && !guide($0.0, $0.1).mustAddManually })
    check("permission: macOS 27.0 to 27.2 use Device Control and Data Access", [0, 2].allSatisfy {
        guide(27, $0).pane.contains("Device Control") && !guide(27, $0).mustAddManually })
    check("permission: macOS 27.3 and later use System & App Protection Override", [(27, 3), (27, 4), (28, 0)].allSatisfy {
        guide($0.0, $0.1).pane.contains("Protection Override") && guide($0.0, $0.1).mustAddManually })
}

guard KeyboardLocker.hasPermission else {
    check("lock fails without permission", (try? d.locker.lock(for: 1)) == nil && !d.locker.isLocked)
    print("SKIP live blocking, unlock and timeout need the permission described in README.md")
    exit(failures == 0 ? 77 : 1)
}

// A listen-only tap further downstream shows whether F20, a harmless key, leaks through.
var seen: [UInt32] = []
let mask = [10, 11, 12, 14].reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1)) }
let observer = CGEvent.tapCreate(tap: .cgAnnotatedSessionEventTap, place: .tailAppendEventTap,
    options: .listenOnly, eventsOfInterest: mask,
    callback: { _, type, e, _ in
        if type.rawValue == 14 { if NSEvent(cgEvent: e)?.subtype.rawValue == 8 { seen.append(14) } }
        else if e.getIntegerValueField(.keyboardEventKeycode) == 90 { seen.append(type.rawValue) }
        return Unmanaged.passUnretained(e)
    }, userInfo: nil)!
CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, observer, 0), .commonModes)

func key(_ down: Bool) { CGEvent(keyboardEventSource: nil, virtualKey: 90, keyDown: down)!.post(tap: .cghidEventTap); spin(0.15) }
func media(_ down: Bool) {  // unused media key code 99, so the volume never changes
    NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, subtype: 8, data1: (99 << 16) | ((down ? 0x0A : 0x0B) << 8), data2: -1)!
        .cgEvent!.post(tap: .cghidEventTap); spin(0.15)
}

key(true); key(false); media(true); media(false)
check("unlocked: keys and media keys pass", seen == [10, 11, 14, 14])

seen = []; key(true)
d.buttonClicked()
check("button locks the keyboard", d.locker.isLocked)
key(false)
check("locked: passes the release of a key held before the lock", seen == [10, 11])
seen = []; key(true); key(false); media(true); media(false)
check("locked: blocks keys and media keys", seen.isEmpty && d.locker.blockedCount >= 2)
spin(0.3); snapshot(d, "locked")
d.button.performClick(nil)
check("button unlocks the keyboard", !d.locker.isLocked)
seen = []; key(true); key(false)
check("unlocked again: keys pass", seen == [10, 11])

let start = Date()
try! d.locker.lock(for: 1.5)
spin(1.0); check("stays locked before the timeout", d.locker.isLocked)
while d.locker.isLocked && Date().timeIntervalSince(start) < 4 { spin(0.02) }
check("unlocks on timeout", !d.locker.isLocked && Date().timeIntervalSince(start) < 2.2)
seen = []; key(true); key(false)
check("keys pass after the timeout", seen == [10, 11])
let caps = CapsLock.isOn!
try! d.locker.lock(for: 10); CapsLock.set(!caps); d.locker.unlock()
check("unlocking restores Caps Lock", CapsLock.isOn == caps)
CapsLock.set(caps)
try! d.locker.lock(for: 10)
NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil); spin(0.1)
check("unlocks on sleep", !d.locker.isLocked)
exit(failures == 0 ? 0 : 1)
