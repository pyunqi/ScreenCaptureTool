import AppKit
import Carbon

// Global Carbon hot key callback
private func carbonHotKeyHandler(
    _: EventHandlerCallRef?,
    event: EventRef?,
    userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event = event, let userData = userData else { return OSStatus(eventNotHandledErr) }

    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard status == noErr, hotKeyID.id == 1 else { return OSStatus(eventNotHandledErr) }

    let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
    delegate.handleHotKey()
    return noErr
}

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    let screenshotManager = ScreenshotManager()
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusBar()
        registerCarbonHotKey()
        Logger.log("App launched")
    }

    // MARK: - Status Bar

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "camera.fill", accessibilityDescription: "Screenshot")
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "截图 (⌘⌃S)", action: #selector(takeScreenshot), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "打开截图目录", action: #selector(openScreenshotFolder), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())

        let cleanupMenu = NSMenu()
        cleanupMenu.addItem(NSMenuItem(title: "清理 7 天前", action: #selector(cleanup7Days), keyEquivalent: ""))
        cleanupMenu.addItem(NSMenuItem(title: "清理 30 天前", action: #selector(cleanup30Days), keyEquivalent: ""))
        cleanupMenu.addItem(NSMenuItem(title: "清理 90 天前", action: #selector(cleanup90Days), keyEquivalent: ""))
        let cleanupItem = NSMenuItem(title: "清理截图...", action: nil, keyEquivalent: "")
        cleanupItem.submenu = cleanupMenu
        menu.addItem(cleanupItem)

        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "退出", action: #selector(quitApp), keyEquivalent: "q"))

        statusItem.menu = menu
    }

    // MARK: - Global Hot Key (Carbon)

    private func registerCarbonHotKey() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        let handlerResult = InstallEventHandler(
            GetApplicationEventTarget(),
            carbonHotKeyHandler,
            1,
            &eventType,
            selfPtr,
            &eventHandlerRef
        )
        Logger.log("InstallEventHandler result: \(handlerResult)")

        // Cmd+Ctrl+S
        let hotKeyID = EventHotKeyID(signature: OSType(0x53435054), id: 1)
        let modifiers = UInt32(cmdKey | controlKey)
        let result = RegisterEventHotKey(
            UInt32(kVK_ANSI_S),
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        Logger.log("RegisterEventHotKey Cmd+Ctrl+S result: \(result)")
    }

    func handleHotKey() {
        Logger.log("Hotkey Cmd+Ctrl+S triggered")
        screenshotManager.takeScreenshot()
    }

    // MARK: - Actions

    @objc private func takeScreenshot() {
        Logger.log("Menu item clicked")
        screenshotManager.takeScreenshot()
    }

    @objc private func openScreenshotFolder() {
        let folderURL = screenshotManager.screenshotDirectory
        NSWorkspace.shared.open(folderURL)
    }

    @objc private func cleanup7Days() { confirmAndCleanup(days: 7) }
    @objc private func cleanup30Days() { confirmAndCleanup(days: 30) }
    @objc private func cleanup90Days() { confirmAndCleanup(days: 90) }

    private func confirmAndCleanup(days: Int) {
        let summary = screenshotManager.cleanupSummary()
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date())!

        let toDelete = summary.filter {
            guard let date = dateFormatter.date(from: $0.dir) else { return false }
            return date < cutoff
        }

        if toDelete.isEmpty {
            let alert = NSAlert()
            alert.messageText = "无需清理"
            alert.informativeText = "没有 \(days) 天前的截图。"
            alert.alertStyle = .informational
            alert.runModal()
            return
        }

        let totalFiles = toDelete.reduce(0) { $0 + $1.count }
        let totalSize = toDelete.reduce(UInt64(0)) { $0 + $1.totalSize }

        let alert = NSAlert()
        alert.messageText = "确认清理"
        alert.informativeText = "将删除 \(days) 天前的截图：\n\n"
            + "• \(toDelete.count) 个日期目录\n"
            + "• \(totalFiles) 个截图文件\n"
            + "• 共 \(screenshotManager.formatBytes(totalSize))\n\n"
            + "日期范围：\(toDelete.first?.dir ?? "") ~ \(toDelete.last?.dir ?? "")\n\n"
            + "此操作不可撤销。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "删除")
        alert.addButton(withTitle: "取消")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            let result = screenshotManager.cleanupOlderThan(days: days)
            screenshotManager.showNotification(
                title: "清理完成",
                body: "已删除 \(result.deletedDirs) 个目录，\(result.deletedFiles) 个文件，释放 \(screenshotManager.formatBytes(result.freedBytes))"
            )
        }
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let hotKeyRef = hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandlerRef = eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }
}
