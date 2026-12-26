import AppKit
import Carbon.HIToolbox  // IsSecureEventInputEnabled

/// Drops keyboard events with a CGEventTap. The mouse and trackpad are unaffected.
/// Call every method on the main thread. The tap dies with the process, so quitting restores the keyboard.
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
    private var capsLockBefore: Bool?

    static var hasPermission: Bool { AXIsProcessTrusted() }
    /// While another app uses secure keyboard entry (such as a password field), macOS hides key events from taps.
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
        capsLockBefore = CapsLock.isOn
        deadline = ProcessInfo.processInfo.systemUptime + seconds
        isLocked = true
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        // .common keeps the countdown running while a menu is open or the window is dragged.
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
        // Wiping the keyboard can toggle Caps Lock, so put it back.
        if let before = capsLockBefore, CapsLock.isOn != before { CapsLock.set(before) }
        onUnlock?(reason)
    }

    private func tick() {
        if remaining <= 0 { return unlock(.timeout) }
        // Let go as soon as permission is revoked, so a dead tap cannot block input.
        guard Self.hasPermission, let tap else { return unlock(.tapLost) }
        if !CGEvent.tapIsEnabled(tap: tap) {
            CGEvent.tapEnable(tap: tap, enable: true)
            if !CGEvent.tapIsEnabled(tap: tap) { return unlock(.tapLost) }
        }
        onTick?()
    }

    // MARK: - Event filter

    static let systemDefined: UInt32 = 14      // NX_SYSDEFINED: brightness, volume, playback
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
            // Pass the release of a key held since before the lock, or other apps think it is stuck.
            return swallowedKeys.remove(key) != nil
        case .flagsChanged:
            // Same reason: pass the event once every modifier is released, even while Caps Lock is on.
            let held: CGEventFlags = [.maskCommand, .maskShift, .maskControl, .maskAlternate, .maskSecondaryFn]
            return key == Int64(kVK_CapsLock) || !event.flags.isDisjoint(with: held)
        default:
            // systemDefined also carries extra mouse buttons, so block media keys only.
            guard type.rawValue == Self.systemDefined,
                  let e = NSEvent(cgEvent: event), e.subtype.rawValue == Self.mediaKeySubtype
            else { return false }
            if (e.data1 & 0xFF00) >> 8 == 0x0A { blockedCount += 1 }  // 0x0A = key down
            return true
        }
    }
}
