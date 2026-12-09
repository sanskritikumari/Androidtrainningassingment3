import Foundation
import UIKit
import os

/// Which layer a lifecycle callback belongs to.
enum Layer: String {
    case app = "APP"        // UIApplicationDelegate + UIApplication notifications
    case scene = "SCENE"    // UIWindowSceneDelegate
    case vc = "VC"          // UIViewController
    case view = "VIEW"      // UIView
    case job = "JOB"        // the real work a lifecycle method performs
}

/// Small persistent store used to demonstrate which lifecycle method saves/restores data.
final class AppData {
    static let shared = AppData()
    private let defaults = UserDefaults.standard

    private init() {
        // The scenario test starts from a clean slate so its assertions are repeatable.
        if ProcessInfo.processInfo.arguments.contains("-resetTrace") {
            ["draft", "screenBVisits", "launchCount"].forEach { defaults.removeObject(forKey: $0) }
        }
    }

    var draft: String {
        get { defaults.string(forKey: "draft") ?? "" }
        set { defaults.set(newValue, forKey: "draft") }
    }
    var screenBVisits: Int {
        get { defaults.integer(forKey: "screenBVisits") }
        set { defaults.set(newValue, forKey: "screenBVisits") }
    }
    var launchCount: Int {
        get { defaults.integer(forKey: "launchCount") }
        set { defaults.set(newValue, forKey: "launchCount") }
    }
    /// When the scene last became active (for the "session clock" job).
    var activeSince: Date?
}

struct LifecycleEntry {
    let seq: Int
    let time: Date
    let layer: Layer
    let source: String
    let event: String
    let detail: String
}

/// Records every lifecycle callback, in the exact order it executes.
/// Each entry goes to: the in-app log screen, the console ("LIFECYCLE ..."),
/// and Documents/lifecycle_trace.txt (read back by CI after the UI test).
final class LifecycleLog {
    static let shared = LifecycleLog()
    static let didChange = Notification.Name("LifecycleLogDidChange")

    private(set) var entries: [LifecycleEntry] = []
    private var onceKeys = Set<String>()
    private var refreshScheduled = false
    private let fileURL: URL
    private let logger = Logger(subsystem: "com.example.LifecycleDemo", category: "LIFECYCLE")
    let formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = docs.appendingPathComponent("lifecycle_trace.txt")
        let reset = ProcessInfo.processInfo.arguments.contains("-resetTrace")
        if reset || !FileManager.default.fileExists(atPath: fileURL.path) {
            try? Data().write(to: fileURL)
        }
    }

    func log(_ layer: Layer, _ source: String, _ event: String, _ detail: String = "") {
        let entry = LifecycleEntry(seq: entries.count + 1, time: Date(), layer: layer,
                                   source: source, event: event, detail: detail)
        entries.append(entry)
        let line = "\(formatter.string(from: entry.time))|\(layer.rawValue)|\(source)|\(event)|\(detail)"
        logger.info("\(line, privacy: .public)")
        print("LIFECYCLE \(line)")
        append(line + "\n")
        scheduleRefresh()
    }

    /// Layout and drawing callbacks can fire many times per frame.
    /// Log only the FIRST one per appearance cycle so the trace stays readable.
    func logOnce(_ layer: Layer, _ source: String, _ event: String, _ detail: String = "") {
        if onceKeys.insert("\(source).\(event)").inserted { log(layer, source, event, detail) }
    }

    /// Called when a view/controller (re)appears, so its first layout pass is logged again.
    func resetCycle(for source: String) {
        onceKeys = onceKeys.filter { !$0.hasPrefix(source + ".") }
    }

    func clearScreen() {
        entries.removeAll()
        scheduleRefresh()
    }

    private func append(_ text: String) {
        guard let data = text.data(using: .utf8),
              let handle = try? FileHandle(forWritingTo: fileURL) else { return }
        handle.seekToEndOfFile()
        handle.write(data)
        try? handle.close()
    }

    /// Coalesce UI refreshes so updating the log screen never floods the main thread.
    private func scheduleRefresh() {
        guard !refreshScheduled else { return }
        refreshScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.refreshScheduled = false
            NotificationCenter.default.post(name: LifecycleLog.didChange, object: nil)
        }
    }
}

extension UIApplication.State {
    var name: String {
        switch self {
        case .active: return "active"
        case .inactive: return "inactive"
        case .background: return "background"
        @unknown default: return "unknown"
        }
    }
}
