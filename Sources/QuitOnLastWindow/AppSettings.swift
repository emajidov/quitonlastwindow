import AppKit
import Combine
import QuitOnLastWindowCore
import ServiceManagement

/// User preferences, persisted in UserDefaults.
@MainActor
final class AppSettings: ObservableObject {
    private enum Key {
        static let isEnabled = "isEnabled"
        static let mode = "mode"
        static let excluded = "excludedBundleIDs"
        static let selected = "selectedBundleIDs"
        static let delay = "quitDelaySeconds"
    }

    static let delayRange: ClosedRange<Double> = 0...10

    private let defaults: UserDefaults

    @Published var isEnabled: Bool { didSet { defaults.set(isEnabled, forKey: Key.isEnabled) } }
    @Published var mode: FilterMode { didSet { defaults.set(mode.rawValue, forKey: Key.mode) } }
    @Published var excludedBundleIDs: Set<String> {
        didSet { defaults.set(excludedBundleIDs.sorted(), forKey: Key.excluded) }
    }
    @Published var selectedBundleIDs: Set<String> {
        didSet { defaults.set(selectedBundleIDs.sorted(), forKey: Key.selected) }
    }
    @Published var quitDelay: Double {
        didSet {
            let clamped = min(max(quitDelay, Self.delayRange.lowerBound), Self.delayRange.upperBound)
            if clamped != quitDelay { quitDelay = clamped; return }
            defaults.set(quitDelay, forKey: Key.delay)
        }
    }
    @Published private(set) var launchAtLogin: Bool
    @Published private(set) var launchAtLoginError: String?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEnabled = defaults.object(forKey: Key.isEnabled) as? Bool ?? true
        mode = defaults.string(forKey: Key.mode).flatMap(FilterMode.init(rawValue:)) ?? .allExceptExcluded
        excludedBundleIDs = (defaults.stringArray(forKey: Key.excluded)).map(Set.init) ?? QuitPolicy.defaultExcludedBundleIDs
        selectedBundleIDs = Set(defaults.stringArray(forKey: Key.selected) ?? [])
        let delay = defaults.object(forKey: Key.delay) as? Double ?? 0
        quitDelay = min(max(delay, Self.delayRange.lowerBound), Self.delayRange.upperBound)
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    var policy: QuitPolicy {
        QuitPolicy(
            isEnabled: isEnabled,
            mode: mode,
            excludedBundleIDs: excludedBundleIDs,
            selectedBundleIDs: selectedBundleIDs,
            ownBundleIdentifier: Bundle.main.bundleIdentifier
        )
    }

    /// Bundle IDs shown in the Apps tab for the current mode.
    var listedBundleIDs: Set<String> {
        mode == .allExceptExcluded ? excludedBundleIDs : selectedBundleIDs
    }

    func addToList(_ bundleID: String) {
        if mode == .allExceptExcluded { excludedBundleIDs.insert(bundleID) } else { selectedBundleIDs.insert(bundleID) }
    }

    func removeFromList(_ bundleID: String) {
        if mode == .allExceptExcluded { excludedBundleIDs.remove(bundleID) } else { selectedBundleIDs.remove(bundleID) }
    }

    /// Whether the app is excluded under the current mode (not excluded / not selected).
    func isExcluded(_ bundleID: String) -> Bool {
        mode == .allExceptExcluded ? excludedBundleIDs.contains(bundleID) : !selectedBundleIDs.contains(bundleID)
    }

    func setExcluded(_ bundleID: String, _ excluded: Bool) {
        switch mode {
        case .allExceptExcluded:
            if excluded { excludedBundleIDs.insert(bundleID) } else { excludedBundleIDs.remove(bundleID) }
        case .onlySelected:
            if excluded { selectedBundleIDs.remove(bundleID) } else { selectedBundleIDs.insert(bundleID) }
        }
    }

    func restoreDefaultExclusions() {
        excludedBundleIDs = QuitPolicy.defaultExcludedBundleIDs
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            launchAtLoginError = nil
        } catch {
            launchAtLoginError = error.localizedDescription
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}
