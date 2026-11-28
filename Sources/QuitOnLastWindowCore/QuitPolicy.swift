import Foundation

/// Which apps QuitOnLastWindow manages.
public enum FilterMode: String, Codable, CaseIterable, Sendable {
    /// Every regular app except those in the excluded list.
    case allExceptExcluded
    /// Only apps in the selected list.
    case onlySelected
}

/// Mirrors `NSApplication.ActivationPolicy` without depending on AppKit.
public enum AppActivationPolicy: Sendable {
    case regular
    case accessory
    case prohibited
}

/// Snapshot of the app whose window was closed.
public struct AppSnapshot: Equatable, Sendable {
    public var bundleIdentifier: String?
    public var activationPolicy: AppActivationPolicy
    public var isHidden: Bool
    public var isTerminated: Bool
    /// The app's Info.plist declares `LSUIElement` or `LSBackgroundOnly`. Such utilities (e.g. KeyBridge)
    /// temporarily become regular apps while showing a settings window, but must keep running when it closes.
    public var declaresUIElement: Bool

    public init(
        bundleIdentifier: String?,
        activationPolicy: AppActivationPolicy = .regular,
        isHidden: Bool = false,
        isTerminated: Bool = false,
        declaresUIElement: Bool = false
    ) {
        self.bundleIdentifier = bundleIdentifier
        self.activationPolicy = activationPolicy
        self.isHidden = isHidden
        self.isTerminated = isTerminated
        self.declaresUIElement = declaresUIElement
    }
}

public enum QuitDecision: Equatable, Sendable {
    case quit
    case ignore(IgnoreReason)
}

public enum IgnoreReason: Equatable, Sendable {
    case disabled
    case ownApp
    case alreadyTerminated
    case notRegularApp
    case utilityApp
    case missingBundleIdentifier
    case hidden
    /// No window was open before, e.g. an app that launched without a window.
    case noWindowWasClosed
    case windowsRemain
    case excluded
    case notSelected
}

/// Pure decision logic: should closing a window of `app` quit it?
public struct QuitPolicy: Equatable, Sendable {
    public static let defaultExcludedBundleIDs: Set<String> = [
        "com.apple.finder",
        "com.apple.Music",
        "com.apple.mail",
        "com.apple.MobileSMS",
        "com.apple.iCal",
        "io.github.keybridge.KeyBridge",
    ]

    public var isEnabled: Bool
    public var mode: FilterMode
    public var excludedBundleIDs: Set<String>
    public var selectedBundleIDs: Set<String>
    public var ownBundleIdentifier: String?

    public init(
        isEnabled: Bool = true,
        mode: FilterMode = .allExceptExcluded,
        excludedBundleIDs: Set<String> = QuitPolicy.defaultExcludedBundleIDs,
        selectedBundleIDs: Set<String> = [],
        ownBundleIdentifier: String? = nil
    ) {
        self.isEnabled = isEnabled
        self.mode = mode
        self.excludedBundleIDs = excludedBundleIDs
        self.selectedBundleIDs = selectedBundleIDs
        self.ownBundleIdentifier = ownBundleIdentifier
    }

    /// Whether the app is eligible at all, independent of window counts.
    public func appDecision(for app: AppSnapshot) -> QuitDecision {
        guard isEnabled else { return .ignore(.disabled) }
        guard !app.isTerminated else { return .ignore(.alreadyTerminated) }
        guard let bundleID = app.bundleIdentifier, !bundleID.isEmpty else {
            return .ignore(.missingBundleIdentifier)
        }
        if let own = ownBundleIdentifier, own == bundleID { return .ignore(.ownApp) }
        guard app.activationPolicy == .regular else { return .ignore(.notRegularApp) }
        if app.declaresUIElement { return .ignore(.utilityApp) }
        if app.isHidden { return .ignore(.hidden) }
        switch mode {
        case .allExceptExcluded:
            if excludedBundleIDs.contains(bundleID) { return .ignore(.excluded) }
        case .onlySelected:
            if !selectedBundleIDs.contains(bundleID) { return .ignore(.notSelected) }
        }
        return .quit
    }

    /// Decision after a window of `app` was destroyed.
    /// - Parameters:
    ///   - windowsBefore: open windows (including minimized) known before the close.
    ///   - windowsAfter: open windows (including minimized) after the close.
    public func decision(for app: AppSnapshot, windowsBefore: Int, windowsAfter: Int) -> QuitDecision {
        let base = appDecision(for: app)
        guard base == .quit else { return base }
        guard windowsBefore > 0 else { return .ignore(.noWindowWasClosed) }
        guard windowsAfter <= 0 else { return .ignore(.windowsRemain) }
        return .quit
    }
}
