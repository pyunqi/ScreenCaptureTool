import AppKit
import UserNotifications

class ScreenshotManager {
    let screenshotDirectory: URL = {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent("Screenshots")
    }()

    init() {
        ensureDirectoryExists()
    }

    // MARK: - Screenshot

    func takeScreenshot() {
        let todayDir = todayDirectory()
        let fileName = generateFileName()
        let filePath = todayDir.appendingPathComponent(fileName).path

        Logger.log("Taking screenshot → \(filePath)")

        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-i", filePath]

            let errPipe = Pipe()
            process.standardError = errPipe

            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                Logger.log("screencapture launch failed: \(error.localizedDescription)")
                DispatchQueue.main.async {
                    self.showNotification(title: "截图失败", body: "无法启动 screencapture: \(error.localizedDescription)")
                }
                return
            }

            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errStr = String(data: errData, encoding: .utf8) ?? ""
            if !errStr.isEmpty {
                Logger.log("screencapture stderr: \(errStr)")
            }

            DispatchQueue.main.async {
                if FileManager.default.fileExists(atPath: filePath) {
                    self.copyToClipboard(filePath)
                    self.showNotification(title: "截图已保存", body: "路径已复制到剪贴板")
                    Logger.log("Screenshot saved, path copied to clipboard")
                } else {
                    Logger.log("Screenshot cancelled by user")
                }
            }
        }
    }

    // MARK: - Cleanup

    /// Returns summary of all date directories and their file counts/sizes
    func cleanupSummary() -> [(dir: String, count: Int, totalSize: UInt64)] {
        let fm = FileManager.default
        guard let dirs = try? fm.contentsOfDirectory(atPath: screenshotDirectory.path) else { return [] }

        var result: [(dir: String, count: Int, totalSize: UInt64)] = []
        for dir in dirs.sorted() {
            let dirPath = screenshotDirectory.appendingPathComponent(dir)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: dirPath.path, isDirectory: &isDir), isDir.boolValue else { continue }
            // Only match date directories (yyyy-MM-dd)
            guard dir.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil else { continue }

            let files = (try? fm.contentsOfDirectory(atPath: dirPath.path)) ?? []
            var totalSize: UInt64 = 0
            for file in files {
                let attrs = try? fm.attributesOfItem(atPath: dirPath.appendingPathComponent(file).path)
                totalSize += (attrs?[.size] as? UInt64) ?? 0
            }
            result.append((dir: dir, count: files.count, totalSize: totalSize))
        }
        return result
    }

    /// Delete screenshot directories older than the given number of days
    func cleanupOlderThan(days: Int) -> (deletedDirs: Int, deletedFiles: Int, freedBytes: UInt64) {
        let fm = FileManager.default
        let calendar = Calendar.current
        let cutoff = calendar.date(byAdding: .day, value: -days, to: Date())!
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        var deletedDirs = 0
        var deletedFiles = 0
        var freedBytes: UInt64 = 0

        let summary = cleanupSummary()
        for entry in summary {
            guard let dirDate = dateFormatter.date(from: entry.dir), dirDate < cutoff else { continue }
            let dirPath = screenshotDirectory.appendingPathComponent(entry.dir)
            do {
                try fm.removeItem(at: dirPath)
                deletedDirs += 1
                deletedFiles += entry.count
                freedBytes += entry.totalSize
                Logger.log("Cleaned up: \(entry.dir) (\(entry.count) files, \(formatBytes(entry.totalSize)))")
            } catch {
                Logger.log("Failed to delete \(entry.dir): \(error.localizedDescription)")
            }
        }
        return (deletedDirs, deletedFiles, freedBytes)
    }

    func formatBytes(_ bytes: UInt64) -> String {
        let mb = Double(bytes) / 1_048_576
        if mb >= 1024 {
            return String(format: "%.1f GB", mb / 1024)
        } else if mb >= 1 {
            return String(format: "%.1f MB", mb)
        } else {
            return String(format: "%.0f KB", Double(bytes) / 1024)
        }
    }

    // MARK: - File Naming

    private func generateFileName() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH-mm-ss"
        let timestamp = formatter.string(from: Date())
        return "screenshot_\(timestamp).png"
    }

    /// Returns today's subdirectory (e.g. ~/Screenshots/2026-02-27/) and creates it if needed
    private func todayDirectory() -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateStr = formatter.string(from: Date())
        let dir = screenshotDirectory.appendingPathComponent(dateStr)
        let fm = FileManager.default
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    // MARK: - Clipboard

    private func copyToClipboard(_ path: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(path, forType: .string)
    }

    // MARK: - Notification

    func showNotification(title: String, body: String) {
        let center = UNUserNotificationCenter.current()

        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }

            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default

            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(request)
        }
    }

    // MARK: - Directory

    private func ensureDirectoryExists() {
        let fm = FileManager.default
        if !fm.fileExists(atPath: screenshotDirectory.path) {
            try? fm.createDirectory(at: screenshotDirectory, withIntermediateDirectories: true)
        }
    }
}
