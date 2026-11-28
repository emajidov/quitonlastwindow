import AppKit
import QuitOnLastWindowCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var permission: AccessibilityPermission

    var body: some View {
        VStack(spacing: 0) {
            if !permission.isTrusted {
                PermissionBanner(permission: permission)
                    .padding([.horizontal, .top])
            }
            TabView {
                AppsTab(settings: settings)
                    .tabItem { Label("Apps", systemImage: "square.grid.2x2") }
                GeneralTab(settings: settings)
                    .tabItem { Label("General", systemImage: "gearshape") }
            }
            .padding()
        }
        .frame(width: 520, height: 540)
    }
}

private struct PermissionBanner: View {
    @ObservedObject var permission: AccessibilityPermission

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
                .font(.title2)
            VStack(alignment: .leading, spacing: 4) {
                Text("Accessibility access required").font(.headline)
                Text("QuitOnLastWindow needs Accessibility access to see when windows close. Enable it in System Settings › Privacy & Security › Accessibility.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button("Grant Access…") { permission.requestAccess() }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.yellow.opacity(0.15)))
    }
}

// MARK: - Apps tab

private struct AppEntry: Identifiable {
    let bundleID: String
    let name: String
    let icon: NSImage?
    var id: String { bundleID }

    init(bundleID: String) {
        self.bundleID = bundleID
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
            icon = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            name = bundleID
            icon = nil
        }
    }
}

private struct AppsTab: View {
    @ObservedObject var settings: AppSettings
    @State private var selection: Set<String> = []

    private var entries: [AppEntry] {
        settings.listedBundleIDs.map(AppEntry.init).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var runningCandidates: [NSRunningApplication] {
        let listed = settings.listedBundleIDs
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications
            .filter { app in
                guard app.activationPolicy == .regular, let id = app.bundleIdentifier,
                      id != Bundle.main.bundleIdentifier, !listed.contains(id) else { return false }
                return seen.insert(id).inserted
            }
            .sorted { ($0.localizedName ?? "").localizedCaseInsensitiveCompare($1.localizedName ?? "") == .orderedAscending }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Quit on last window close:", selection: $settings.mode) {
                Text("All apps except excluded").tag(FilterMode.allExceptExcluded)
                Text("Only selected apps").tag(FilterMode.onlySelected)
            }
            .pickerStyle(.radioGroup)
            .onChange(of: settings.mode) { _ in selection = [] }

            Text(settings.mode == .allExceptExcluded ? "Excluded apps (never quit):" : "Selected apps (quit on last window close):")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            List(entries, selection: $selection) { entry in
                HStack {
                    if let icon = entry.icon {
                        Image(nsImage: icon).resizable().frame(width: 20, height: 20)
                    } else {
                        Image(systemName: "app.dashed").frame(width: 20, height: 20)
                    }
                    Text(entry.name)
                    Spacer()
                    Text(entry.bundleID).font(.caption).foregroundStyle(.secondary)
                }
                .tag(entry.bundleID)
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))

            HStack {
                Menu("Add Running App") {
                    let candidates = runningCandidates
                    if candidates.isEmpty {
                        Text("No other running apps")
                    }
                    ForEach(candidates, id: \.processIdentifier) { app in
                        Button(app.localizedName ?? app.bundleIdentifier ?? "Unknown") {
                            if let id = app.bundleIdentifier { settings.addToList(id) }
                        }
                    }
                }
                .fixedSize()
                Button("Choose App…", action: chooseApp)
                Button("Remove") {
                    selection.forEach(settings.removeFromList)
                    selection = []
                }
                .disabled(selection.isEmpty)
                Spacer()
                if settings.mode == .allExceptExcluded {
                    Button("Restore Defaults") { settings.restoreDefaultExclusions() }
                }
            }

            Text("Menu-bar-only apps and utilities like KeyBridge are always left running.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(8)
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            if let id = Bundle(url: url)?.bundleIdentifier { settings.addToList(id) }
        }
    }
}

// MARK: - General tab

private struct GeneralTab: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Toggle("Enable QuitOnLastWindow", isOn: $settings.isEnabled)

            Toggle("Launch at login", isOn: Binding(
                get: { settings.launchAtLogin },
                set: { settings.setLaunchAtLogin($0) }
            ))
            if let error = settings.launchAtLoginError {
                Text(error).font(.caption).foregroundStyle(.red)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Delay before quitting:")
                    Slider(value: $settings.quitDelay, in: AppSettings.delayRange, step: 0.5)
                    Text(settings.quitDelay == 0 ? "None" : String(format: "%.1f s", settings.quitDelay))
                        .monospacedDigit()
                        .frame(width: 50, alignment: .trailing)
                }
                Text("If the app opens a new window during the delay, it keeps running.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
    }
}
