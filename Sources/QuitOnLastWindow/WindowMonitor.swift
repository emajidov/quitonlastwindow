import AppKit
import ApplicationServices
import QuitOnLastWindowCore

/// Watches every running app's windows via the Accessibility API and quits an app when its last window closes.
@MainActor
final class WindowMonitor {
    private struct TrackedApp {
        let app: NSRunningApplication
        let element: AXUIElement
        let observer: AXObserver
        /// Open windows (including minimized) after the last observed change.
        var windowCount: Int
    }

    /// Short grace period so apps that immediately reopen a window (e.g. a welcome screen) aren't quit.
    private static let minimumQuitDelay: TimeInterval = 0.3

    private let settings: AppSettings
    private var tracked: [pid_t: TrackedApp] = [:]
    private var pendingQuits: [pid_t: DispatchWorkItem] = [:]
    private var workspaceObservers: [NSObjectProtocol] = []
    private(set) var isRunning = false

    init(settings: AppSettings) {
        self.settings = settings
    }

    func start() {
        guard !isRunning, AXIsProcessTrusted() else { return }
        isRunning = true
        let center = NSWorkspace.shared.notificationCenter
        workspaceObservers = [
            center.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] note in
                guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                MainActor.assumeIsolated {
                    self?.track(app)
                    // Some apps aren't AX-ready right after launch; refresh once they've settled.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self?.refresh(pid: app.processIdentifier) }
                }
            },
            center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                MainActor.assumeIsolated { self?.untrack(pid: app.processIdentifier) }
            },
            center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if self.tracked[app.processIdentifier] == nil { self.track(app) } else { self.refresh(pid: app.processIdentifier) }
                }
            },
        ]
        NSWorkspace.shared.runningApplications.forEach(track)
    }

    func stop() {
        workspaceObservers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        workspaceObservers = []
        Array(tracked.keys).forEach(untrack)
        isRunning = false
    }

    // MARK: - Tracking

    private func track(_ app: NSRunningApplication) {
        let pid = app.processIdentifier
        guard tracked[pid] == nil, pid != ProcessInfo.processInfo.processIdentifier,
              app.activationPolicy == .regular else { return }

        var observerRef: AXObserver?
        guard AXObserverCreate(pid, axCallback, &observerRef) == .success, let observer = observerRef else { return }
        let element = AXUIElementCreateApplication(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        AXObserverAddNotification(observer, element, kAXWindowCreatedNotification as CFString, refcon)
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)

        let windows = Self.windows(of: element) ?? []
        windows.forEach { watchDestruction(of: $0, observer: observer) }
        tracked[pid] = TrackedApp(app: app, element: element, observer: observer, windowCount: windows.count)
    }

    private func untrack(pid: pid_t) {
        cancelPendingQuit(pid: pid)
        guard let entry = tracked.removeValue(forKey: pid) else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(entry.observer), .defaultMode)
    }

    private func watchDestruction(of window: AXUIElement, observer: AXObserver) {
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        // Re-registering an already watched window returns an error, which is fine.
        AXObserverAddNotification(observer, window, kAXUIElementDestroyedNotification as CFString, refcon)
    }

    /// Re-reads the window list, watching any windows we missed (e.g. created before AX was ready).
    private func refresh(pid: pid_t) {
        guard var entry = tracked[pid], let windows = Self.windows(of: entry.element) else { return }
        windows.forEach { watchDestruction(of: $0, observer: entry.observer) }
        entry.windowCount = windows.count
        tracked[pid] = entry
        if !windows.isEmpty { cancelPendingQuit(pid: pid) }
    }

    /// All of the app's windows, including minimized ones; nil if the app didn't answer.
    private static func windows(of element: AXUIElement) -> [AXUIElement]? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return nil }
        return windows.filter { role(of: $0) == kAXWindowRole as String }
    }

    private static func role(of element: AXUIElement) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    // MARK: - Events

    fileprivate func handle(notification: String, element: AXUIElement, observer: AXObserver) {
        guard let pid = tracked.first(where: { $0.value.observer == observer })?.key else { return }
        switch notification {
        case kAXWindowCreatedNotification as String:
            if let entry = tracked[pid] { watchDestruction(of: element, observer: entry.observer) }
            refresh(pid: pid)
        case kAXUIElementDestroyedNotification as String:
            windowDestroyed(pid: pid)
        default:
            break
        }
    }

    private func windowDestroyed(pid: pid_t) {
        guard var entry = tracked[pid], let windows = Self.windows(of: entry.element) else { return }
        let before = entry.windowCount
        entry.windowCount = windows.count
        tracked[pid] = entry

        let decision = settings.policy.decision(for: Self.snapshot(of: entry.app), windowsBefore: before, windowsAfter: windows.count)
        if decision == .quit { scheduleQuit(pid: pid) }
    }

    private func scheduleQuit(pid: pid_t) {
        cancelPendingQuit(pid: pid)
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.quitIfStillWindowless(pid: pid) }
        }
        pendingQuits[pid] = work
        let delay = max(settings.quitDelay, Self.minimumQuitDelay)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelPendingQuit(pid: pid_t) {
        pendingQuits.removeValue(forKey: pid)?.cancel()
    }

    private func quitIfStillWindowless(pid: pid_t) {
        pendingQuits[pid] = nil
        guard let entry = tracked[pid], let windows = Self.windows(of: entry.element), windows.isEmpty,
              settings.policy.appDecision(for: Self.snapshot(of: entry.app)) == .quit else { return }
        // Normal terminate: the app can still show "unsaved changes" dialogs or refuse to quit.
        entry.app.terminate()
    }

    private static func snapshot(of app: NSRunningApplication) -> AppSnapshot {
        let policy: AppActivationPolicy
        switch app.activationPolicy {
        case .regular: policy = .regular
        case .accessory: policy = .accessory
        default: policy = .prohibited
        }
        return AppSnapshot(
            bundleIdentifier: app.bundleIdentifier,
            activationPolicy: policy,
            isHidden: app.isHidden,
            isTerminated: app.isTerminated,
            declaresUIElement: declaresUIElement(app)
        )
    }

    private static func declaresUIElement(_ app: NSRunningApplication) -> Bool {
        guard let url = app.bundleURL, let info = Bundle(url: url)?.infoDictionary else { return false }
        func flag(_ key: String) -> Bool {
            switch info[key] {
            case let value as Bool: return value
            case let value as NSNumber: return value.boolValue
            case let value as String: return value == "1" || value.lowercased() == "yes" || value.lowercased() == "true"
            default: return false
            }
        }
        return flag("LSUIElement") || flag("LSBackgroundOnly")
    }
}

private func axCallback(observer: AXObserver, element: AXUIElement, notification: CFString, refcon: UnsafeMutableRawPointer?) {
    guard let refcon else { return }
    let monitor = Unmanaged<WindowMonitor>.fromOpaque(refcon).takeUnretainedValue()
    let name = notification as String
    MainActor.assumeIsolated {
        monitor.handle(notification: name, element: element, observer: observer)
    }
}
