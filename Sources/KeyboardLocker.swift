import AppKit
import Carbon.HIToolbox  // IsSecureEventInputEnabled

/// 用 CGEventTap 攔截並丟棄鍵盤事件。滑鼠與觸控板不受影響。
/// 所有方法都必須在主執行緒呼叫。程式結束時 tap 會隨之消失，鍵盤自動恢復。
final class KeyboardLocker {
    enum UnlockReason { case user, timeout, system, tapLost }
    enum LockError: Error { case noPermission, tapFailed }

    private(set) var isLocked = false
    private(set) var blockedCount = 0
    var onTick: (() -> Void)?
    var onUnlock: ((UnlockReason) -> Void)?

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var timer: Timer?
    private var deadline: TimeInterval = 0
    private var swallowedKeys = Set<Int64>()

    static var hasPermission: Bool { AXIsProcessTrusted() }
    /// 其他 app 啟用「安全鍵盤輸入」（如密碼欄位）時，系統不會把按鍵交給 tap。
    static var isSecureInputActive: Bool { IsSecureEventInputEnabled() }

    var remaining: TimeInterval {
        isLocked ? max(0, deadline - ProcessInfo.processInfo.systemUptime) : 0
    }

    func lock(for seconds: TimeInterval) throws {
        guard !isLocked else { return }
        guard Self.hasPermission else { throw LockError.noPermission }

        let types: [UInt32] = [CGEventType.keyDown.rawValue, CGEventType.keyUp.rawValue,
                               CGEventType.flagsChanged.rawValue, Self.systemDefined]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << CGEventMask($1)) }
        let callback: CGEventTapCallBack = { _, type, event, info in
            let locker = Unmanaged<KeyboardLocker>.fromOpaque(info!).takeUnretainedValue()
            return locker.shouldBlock(type, event) ? nil : Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                eventsOfInterest: mask, callback: callback,
                userInfo: Unmanaged.passUnretained(self).toOpaque()),
              let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        else { throw LockError.tapFailed }

        self.tap = tap
        self.source = source
        blockedCount = 0
        swallowedKeys = []
        deadline = ProcessInfo.processInfo.systemUptime + seconds
        isLocked = true
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        // .common：開著選單或拖曳視窗時，倒數仍會繼續。
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func unlock(_ reason: UnlockReason = .user) {
        guard isLocked else { return }
        isLocked = false
        timer?.invalidate()
        timer = nil
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        source = nil
        tap = nil
        onUnlock?(reason)
    }

    private func tick() {
        if remaining <= 0 { return unlock(.timeout) }
        // 權限中途被關掉時立刻放手，避免留下失效的 tap 卡住輸入。
        guard Self.hasPermission, let tap else { return unlock(.tapLost) }
        if !CGEvent.tapIsEnabled(tap: tap) {
            CGEvent.tapEnable(tap: tap, enable: true)
            if !CGEvent.tapIsEnabled(tap: tap) { return unlock(.tapLost) }
        }
        onTick?()
    }

    // MARK: - 事件過濾

    static let systemDefined: UInt32 = 14      // NX_SYSDEFINED：亮度、音量、播放等媒體鍵
    private static let mediaKeySubtype: Int16 = 8  // NX_SUBTYPE_AUX_CONTROL_BUTTONS

    func shouldBlock(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let key = event.getIntegerValueField(.keyboardEventKeycode)
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if isLocked, let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        case .keyDown:
            swallowedKeys.insert(key)
            blockedCount += event.getIntegerValueField(.keyboardEventAutorepeat) == 0 ? 1 : 0
            return true
        case .keyUp:
            // 鎖定前就按著的鍵，要放行它的「放開」，否則其他 app 會以為它一直按著。
            return swallowedKeys.remove(key) != nil
        case .flagsChanged:
            // 同理，所有修飾鍵都已放開時放行。
            let held: CGEventFlags = [.maskCommand, .maskShift, .maskControl, .maskAlternate,
                                      .maskSecondaryFn, .maskAlphaShift]
            return !event.flags.isDisjoint(with: held)
        default:
            // systemDefined 也包含滑鼠側鍵等事件，只擋媒體鍵。
            guard type.rawValue == Self.systemDefined,
                  let e = NSEvent(cgEvent: event), e.subtype.rawValue == Self.mediaKeySubtype
            else { return false }
            if (e.data1 & 0xFF00) >> 8 == 0x0A { blockedCount += 1 }  // 0x0A = 按下
            return true
        }
    }
}
