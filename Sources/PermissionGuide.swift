import Foundation

/// Where the permission KeyboardLock needs lives in System Settings. Apple renamed and moved it in macOS 27.
struct PermissionGuide {
    /// Pane name as shown in System Settings.
    let pane: String
    /// Since macOS 27.3 apps cannot ask to be listed, so the user adds them with the + button.
    let mustAddManually: Bool

    static let settingsURL =
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    static let current = PermissionGuide(ProcessInfo.processInfo.operatingSystemVersion)

    init(_ version: OperatingSystemVersion) {
        switch (version.majorVersion, version.minorVersion) {
        case (...26, _): pane = "「輔助使用」"
        case (27, ..<3): pane = "「裝置控制和資料取用」（Device Control and Data Access）"
        default: pane = "「覆蓋系統與App防護」（System & App Protection Override）"
        }
        mustAddManually = (version.majorVersion, version.minorVersion) >= (27, 3)
    }

    var instructions: String {
        guard mustAddManually else {
            return "請到「系統設定 → 隱私權與安全性」，在\(pane)打開 KeyboardLock。"
        }
        return """
            在「隱私權與安全性」最下方的\(pane)：
            1. 若有舊的 KeyboardLock，先按「−」移除
            2. 按「＋」加入 KeyboardLock
            3. 選「覆蓋系統防護」（Override…）
            """
    }
}
