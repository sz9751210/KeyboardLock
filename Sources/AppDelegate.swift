import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    let locker = KeyboardLocker()
    private(set) var window: NSWindow!
    let title = NSTextField(labelWithString: "")
    let detail = NSTextField(wrappingLabelWithString: "")
    let button = NSButton(title: "", target: nil, action: nil)
    let durations = NSPopUpButton()
    private let durationRow = NSStackView()
    private var permissionTimer: Timer?
    private var notice: String?
    private var isCheckingUpdate = false
    private var pendingUpdate: UpdateChecker.Result?

    private static let choices: [(String, Int)] =
        [("30 秒", 30), ("1 分鐘", 60), ("2 分鐘", 120), ("5 分鐘", 300)]
    private static let durationKey = "durationSeconds"

    func applicationDidFinishLaunching(_ note: Notification) {
        buildMenu()
        buildWindow()
        locker.onTick = { [weak self] in self?.refresh() }
        locker.onUnlock = { [weak self] reason in self?.didUnlock(reason) }

        // Unlock on sleep or user switch, so the keyboard always works on return.
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.locker.unlock(.system)
            }
        }
        // Reflect permission changes made in System Settings.
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self, !self.locker.isLocked else { return }
            self.refresh()
        }
        refresh()
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ note: Notification) { locker.unlock() }

    @objc func buttonClicked() {
        if locker.isLocked { return locker.unlock() }
        guard KeyboardLocker.hasPermission else {
            requestPermission()
            return
        }
        notice = nil
        do {
            try locker.lock(for: TimeInterval(durations.selectedTag()))
            window.level = .floating  // keep the unlock button reachable
        } catch {
            notice = "無法鎖定鍵盤。請到\(PermissionGuide.current.pane)移除 KeyboardLock 後重新加入，再試一次。"
        }
        refresh()
    }

    private func requestPermission() {
        if PermissionGuide.current.mustAddManually {
            NSWorkspace.shared.open(PermissionGuide.settingsURL)
        } else {
            let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        }
    }

    @objc private func durationChanged() {
        UserDefaults.standard.set(durations.selectedTag(), forKey: Self.durationKey)
    }

    private func didUnlock(_ reason: KeyboardLocker.UnlockReason) {
        window.level = .normal
        switch reason {
        case .user: notice = "已解鎖，剛才擋下 \(locker.blockedCount) 次按鍵。"
        case .timeout: notice = "時間到，已自動解鎖，剛才擋下 \(locker.blockedCount) 次按鍵。"
        case .system: notice = "因睡眠或切換使用者而自動解鎖。"
        case .tapLost: notice = "失去系統權限，已自動解鎖。"
        }
        refresh()
        if let result = pendingUpdate {
            pendingUpdate = nil
            DispatchQueue.main.async { self.showUpdate(result) }
        }
    }

    // MARK: - Updates

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        item.action != #selector(checkForUpdates) || (!isCheckingUpdate && !locker.isLocked)
    }

    @objc func checkForUpdates() {
        isCheckingUpdate = true
        UpdateChecker.check { [weak self] result in
            self?.isCheckingUpdate = false
            self?.showUpdate(result)
        }
    }

    private func showUpdate(_ result: UpdateChecker.Result) {
        // A dialog would block the unlock button, so wait until the keyboard is unlocked.
        if locker.isLocked { pendingUpdate = result; return }
        let alert = updateAlert(for: result)
        if alert.runModal() == .alertFirstButtonReturn, result != .upToDate {
            NSWorkspace.shared.open(UpdateChecker.downloadPage)
        }
    }

    func updateAlert(for result: UpdateChecker.Result) -> NSAlert {
        let alert = NSAlert()
        let current = UpdateChecker.currentVersion
        switch result {
        case .upToDate:
            alert.messageText = "已是最新版本"
            alert.informativeText = "目前版本為 \(current)。"
            alert.addButton(withTitle: "好")
        case .available(let version):
            alert.messageText = "有新版本 \(version)"
            alert.informativeText = "目前版本為 \(current)。下載後請替換舊的 KeyboardLock，並可能需要重新授權。"
            alert.addButton(withTitle: "前往下載頁")
            alert.addButton(withTitle: "稍後")
        case .failed:
            alert.messageText = "無法檢查更新"
            alert.informativeText = "請確認網路連線後再試一次，或直接到下載頁查看。"
            alert.addButton(withTitle: "前往下載頁")
            alert.addButton(withTitle: "取消")
        }
        return alert
    }

    func refresh() {
        let locked = locker.isLocked
        durations.isEnabled = !locked
        detail.textColor = .secondaryLabelColor
        detail.alignment = .center
        if locked {
            let s = Int(locker.remaining.rounded(.up))
            title.stringValue = String(format: "🔒 已鎖定　%d:%02d", s / 60, s % 60)
            button.title = "解鎖鍵盤"
            if KeyboardLocker.isSecureInputActive {
                detail.stringValue = "⚠️ 有其他 app 正在使用安全輸入（例如密碼欄位），按鍵可能擋不住。"
                detail.textColor = .systemRed
            } else {
                detail.stringValue = "已擋下 \(locker.blockedCount) 次按鍵。用滑鼠點按鈕即可解鎖。"
            }
        } else if !KeyboardLocker.hasPermission {
            title.stringValue = "需要授權"
            button.title = "開啟授權"
            detail.stringValue = PermissionGuide.current.instructions
            detail.alignment = PermissionGuide.current.mustAddManually ? .left : .center
        } else {
            title.stringValue = "鍵盤使用中"
            button.title = "鎖定鍵盤"
            detail.stringValue = notice ?? "鎖定後可放心擦拭鍵盤。電源鍵／Touch ID 無法鎖定，請避開。"
        }
    }

    private func buildWindow() {
        title.font = .monospacedDigitSystemFont(ofSize: 22, weight: .semibold)
        detail.alignment = .center
        detail.preferredMaxLayoutWidth = 300
        button.target = self
        button.action = #selector(buttonClicked)
        button.bezelStyle = .regularSquare
        button.font = .systemFont(ofSize: 16, weight: .medium)
        button.refusesFirstResponder = true  // mouse only, never the space bar

        for (name, seconds) in Self.choices {
            durations.addItem(withTitle: name)
            durations.lastItem?.tag = seconds
        }
        let saved = UserDefaults.standard.integer(forKey: Self.durationKey)
        if !durations.selectItem(withTag: saved) { durations.selectItem(withTag: 60) }
        durations.target = self
        durations.action = #selector(durationChanged)
        durationRow.addArrangedSubview(NSTextField(labelWithString: "自動解鎖："))
        durationRow.addArrangedSubview(durations)

        let stack = NSStackView(views: [title, button, durationRow, detail])
        stack.orientation = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 300),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "KeyboardLock"
        window.isReleasedWhenClosed = false
        let content = window.contentView!
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            button.widthAnchor.constraint(equalToConstant: 220),
            button.heightAnchor.constraint(equalToConstant: 48),
            detail.widthAnchor.constraint(equalToConstant: 300),
        ])
    }

    private func buildMenu() {
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "檢查更新⋯", action: #selector(checkForUpdates), keyEquivalent: "").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "結束 KeyboardLock", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let item = NSMenuItem()
        item.submenu = appMenu
        let main = NSMenu()
        main.addItem(item)
        NSApp.mainMenu = main
    }
}
