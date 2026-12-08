import AppKit
import SwiftUI

@main
struct BeaconApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var store = AppStore()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("Beacon", id: WindowID.main) {
            MainWindowView()
                .environmentObject(store)
                .preferredColorScheme(.light)
                .frame(minWidth: 980, idealWidth: 1200, minHeight: 640, idealHeight: 812)
                .onAppear { store.refreshAll() }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1200, height: 812)
        .commands { commands }

        MenuBarExtra {
            MenuBarPopoverView {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: WindowID.main)
            }
            .environmentObject(store)
            .preferredColorScheme(.light)
        } label: {
            // Menu bar labels are rendered as template images, so this has to read
            // in monochrome — hence a symbol rather than a coloured dot.
            HStack(spacing: 4) {
                if store.hasFailures {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                Text(store.menuBarLabel).monospacedDigit()
            }
        }
        .menuBarExtraStyle(.window)
    }

    @CommandsBuilder
    private var commands: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Beacon") { AboutPanel.show() }
        }
        CommandGroup(replacing: .newItem) {
            Button("Add Application…") {
                NotificationCenter.default.post(name: .beaconOpenAddSheet, object: nil)
            }
            .keyboardShortcut("n", modifiers: .command)
        }
        CommandGroup(after: .newItem) {
            Button("Import / Export Config…") {
                NotificationCenter.default.post(name: .beaconOpenImportExport, object: nil)
            }
            .keyboardShortcut("i", modifiers: [.command, .shift])
        }
        CommandMenu("Dashboard") {
            Button("Refresh All") { store.refreshAll() }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(store.isRefreshing)
            Divider()
            Picker(
                "Layout",
                selection: Binding(
                    get: { store.settings.layout },
                    set: { store.settings.layout = $0 })
            ) {
                Text("Grid").tag(LayoutMode.grid)
                Text("Table").tag(LayoutMode.table)
            }
            Picker(
                "Group by",
                selection: Binding(
                    get: { store.settings.groupBy },
                    set: { store.settings.groupBy = $0 })
            ) {
                Text("Environment").tag(GroupBy.environment)
                Text("Team").tag(GroupBy.team)
                Text("Custom group").tag(GroupBy.group)
            }
        }
    }
}

enum WindowID {
    static let main = "beacon.main"
}

/// The standard About panel, with a link to the source in the credits.
@MainActor
enum AboutPanel {
    static let repoURL = URL(string: "https://github.com/prule/beacon")!

    static func show() {
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        let credits = NSAttributedString(
            string: "github.com/prule/beacon",
            attributes: [.link: repoURL, .paragraphStyle: centered])
        NSApp.activate(ignoringOtherApps: true)
        var options: [NSApplication.AboutPanelOptionKey: Any] = [.credits: credits]
        // build-app.sh stamps GitCommit; the panel shows it in brackets after the version.
        let info = Bundle.main.infoDictionary ?? [:]
        if let commit = info["GitCommit"] as? String {
            options[.version] = "\(info["CFBundleVersion"] as? String ?? "?"), \(commit)"
        }
        NSApp.orderFrontStandardAboutPanel(options: options)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let notifier = Notifier()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        notifier.requestAuthorizationIfNeeded()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // The status item keeps Beacon useful after the window is closed.
        false
    }
}
