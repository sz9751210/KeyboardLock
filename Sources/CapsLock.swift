import IOKit
import IOKit.hidsystem

/// Reads and sets the system Caps Lock state. An event tap cannot stop Caps Lock from toggling.
enum CapsLock {
    /// nil when the state cannot be read.
    static var isOn: Bool? {
        withConnection { connection in
            var state = false
            let result = IOHIDGetModifierLockState(connection, Int32(kIOHIDCapsLockState), &state)
            return result == KERN_SUCCESS ? state : nil
        }
    }

    @discardableResult
    static func set(_ on: Bool) -> Bool {
        withConnection { IOHIDSetModifierLockState($0, Int32(kIOHIDCapsLockState), on) == KERN_SUCCESS } ?? false
    }

    private static func withConnection<T>(_ body: (io_connect_t) -> T?) -> T? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(kIOHIDSystemClass))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connection) == KERN_SUCCESS
        else { return nil }
        defer { IOServiceClose(connection) }
        return body(connection)
    }
}
