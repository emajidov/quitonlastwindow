import Testing
@testable import QuitOnLastWindowCore

private let textEdit = AppSnapshot(bundleIdentifier: "com.apple.TextEdit")

@Suite struct QuitPolicyTests {
    @Test func quitsWhenLastWindowCloses() {
        #expect(QuitPolicy().decision(for: textEdit, windowsBefore: 1, windowsAfter: 0) == .quit)
    }

    @Test func keepsRunningWhileWindowsRemain() {
        // Minimized windows are counted by the caller, so they keep the app alive too.
        #expect(QuitPolicy().decision(for: textEdit, windowsBefore: 2, windowsAfter: 1) == .ignore(.windowsRemain))
    }

    @Test func ignoresAppsThatHadNoWindow() {
        #expect(QuitPolicy().decision(for: textEdit, windowsBefore: 0, windowsAfter: 0) == .ignore(.noWindowWasClosed))
    }

    @Test func ignoresWhenDisabled() {
        let policy = QuitPolicy(isEnabled: false)
        #expect(policy.decision(for: textEdit, windowsBefore: 1, windowsAfter: 0) == .ignore(.disabled))
    }

    @Test func ignoresHiddenApps() {
        var app = textEdit
        app.isHidden = true
        #expect(QuitPolicy().decision(for: app, windowsBefore: 1, windowsAfter: 0) == .ignore(.hidden))
    }

    @Test func ignoresTerminatedApps() {
        var app = textEdit
        app.isTerminated = true
        #expect(QuitPolicy().decision(for: app, windowsBefore: 1, windowsAfter: 0) == .ignore(.alreadyTerminated))
    }

    @Test(arguments: [AppActivationPolicy.accessory, .prohibited])
    func ignoresMenuBarAndBackgroundApps(policy activation: AppActivationPolicy) {
        let app = AppSnapshot(bundleIdentifier: "com.example.menubar", activationPolicy: activation)
        #expect(QuitPolicy().decision(for: app, windowsBefore: 1, windowsAfter: 0) == .ignore(.notRegularApp))
    }

    @Test func ignoresUIElementUtilitiesTemporarilyRegular() {
        let app = AppSnapshot(bundleIdentifier: "com.example.utility", declaresUIElement: true)
        #expect(QuitPolicy().decision(for: app, windowsBefore: 1, windowsAfter: 0) == .ignore(.utilityApp))
    }

    @Test func ignoresOwnApp() {
        let policy = QuitPolicy(ownBundleIdentifier: "com.apple.TextEdit")
        #expect(policy.decision(for: textEdit, windowsBefore: 1, windowsAfter: 0) == .ignore(.ownApp))
    }

    @Test func ignoresAppsWithoutBundleIdentifier() {
        let app = AppSnapshot(bundleIdentifier: nil)
        #expect(QuitPolicy().decision(for: app, windowsBefore: 1, windowsAfter: 0) == .ignore(.missingBundleIdentifier))
    }

    @Test(arguments: ["com.apple.finder", "com.apple.Music", "com.apple.mail", "com.apple.MobileSMS", "com.apple.iCal",
                      "io.github.keybridge.KeyBridge"])
    func defaultExclusions(bundleID: String) {
        let app = AppSnapshot(bundleIdentifier: bundleID)
        #expect(QuitPolicy().decision(for: app, windowsBefore: 1, windowsAfter: 0) == .ignore(.excluded))
    }

    @Test func userExclusionsCanBeRemoved() {
        var policy = QuitPolicy()
        policy.excludedBundleIDs.remove("com.apple.Music")
        let music = AppSnapshot(bundleIdentifier: "com.apple.Music")
        #expect(policy.decision(for: music, windowsBefore: 1, windowsAfter: 0) == .quit)
    }

    @Test func onlySelectedModeQuitsSelectedApps() {
        let policy = QuitPolicy(mode: .onlySelected, selectedBundleIDs: ["com.apple.TextEdit"])
        #expect(policy.decision(for: textEdit, windowsBefore: 1, windowsAfter: 0) == .quit)
        let preview = AppSnapshot(bundleIdentifier: "com.apple.Preview")
        #expect(policy.decision(for: preview, windowsBefore: 1, windowsAfter: 0) == .ignore(.notSelected))
    }

    @Test func onlySelectedModeIgnoresExclusionList() {
        let finder = AppSnapshot(bundleIdentifier: "com.apple.finder")
        let policy = QuitPolicy(mode: .onlySelected, selectedBundleIDs: ["com.apple.finder"])
        #expect(policy.decision(for: finder, windowsBefore: 1, windowsAfter: 0) == .quit)
    }
}
