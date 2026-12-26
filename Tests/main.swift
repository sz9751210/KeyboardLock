import AppKit

setvbuf(stdout, nil, _IONBF, 0)
var failures = 0
func check(_ name: String, _ ok: Bool) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }
func spin(_ s: TimeInterval) {
    let end = Date().addingTimeInterval(s)
    while Date() < end { RunLoop.main.run(mode: .default, before: min(end, Date().addingTimeInterval(0.02))) }
}
// 可選參數：輸出畫面截圖的資料夾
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

// 過濾邏輯：直接餵事件，不需要權限，也不會影響真正的鍵盤。
do {
    let f = KeyboardLocker()
    func k(_ down: Bool, _ code: CGKeyCode = 90) -> Bool {
        f.shouldBlock(down ? .keyDown : .keyUp, CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)!)
    }
    func flags(_ v: CGEventFlags) -> Bool {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: 55, keyDown: true)!
        e.type = .flagsChanged; e.flags = v
        return f.shouldBlock(.flagsChanged, e)
    }
    func sys(_ subtype: Int16) -> Bool {
        let e = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: 0, context: nil, subtype: subtype, data1: (99 << 16) | 0x0A00, data2: -1)!.cgEvent!
        return f.shouldBlock(CGEventType(rawValue: 14)!, e)
    }
    check("過濾：鎖定前按下的鍵，放開會放行", !k(false, 80))
    check("過濾：按下與放開都擋", k(true) && k(false))
    check("過濾：擋修飾鍵按下，放行全部放開", flags(.maskCommand) && !flags([]))
    check("過濾：擋媒體鍵，放行滑鼠側鍵事件", sys(8) && !sys(7))
    check("過濾：按鍵計數", f.blockedCount == 2)
}

guard KeyboardLocker.hasPermission else {
    check("無權限時 lock 會拋出錯誤", (try? d.locker.lock(for: 1)) == nil && !d.locker.isLocked)
    print("SKIP 沒有輔助使用權限，攔截／解鎖／逾時未測")
    exit(failures == 0 ? 77 : 1)
}

// 在更下游放一個只聽不擋的 tap，觀察 F20（無副作用的鍵）有沒有漏過去。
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
func media(_ down: Bool) {  // 未使用的媒體鍵代碼 99，不會真的改音量
    NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, subtype: 8, data1: (99 << 16) | ((down ? 0x0A : 0x0B) << 8), data2: -1)!
        .cgEvent!.post(tap: .cghidEventTap); spin(0.15)
}

key(true); key(false); media(true); media(false)
check("未鎖定：按鍵與媒體鍵會通過", seen == [10, 11, 14, 14])

seen = []; key(true)
d.buttonClicked()
check("按一下按鈕即鎖定", d.locker.isLocked)
key(false)
check("鎖定前按著的鍵，放開事件會放行", seen == [10, 11])
seen = []; key(true); key(false); media(true); media(false)
check("鎖定中：按鍵與媒體鍵全部擋下", seen.isEmpty && d.locker.blockedCount >= 2)
spin(0.3); snapshot(d, "locked")
d.button.performClick(nil)
check("再按一下按鈕即解鎖", !d.locker.isLocked)
seen = []; key(true); key(false)
check("解鎖後按鍵恢復", seen == [10, 11])

let start = Date()
try! d.locker.lock(for: 1.5)
spin(1.0); check("逾時前仍鎖定", d.locker.isLocked)
while d.locker.isLocked && Date().timeIntervalSince(start) < 4 { spin(0.02) }
check("逾時自動解鎖", !d.locker.isLocked && Date().timeIntervalSince(start) < 2.2)
seen = []; key(true); key(false)
check("逾時解鎖後按鍵恢復", seen == [10, 11])
try! d.locker.lock(for: 10)
NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil); spin(0.1)
check("睡眠時自動解鎖", !d.locker.isLocked)
exit(failures == 0 ? 0 : 1)
