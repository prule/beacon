import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Export the whole configuration as JSON or YAML, and import one back.
struct ImportExportSheet: View {
    @EnvironmentObject private var store: AppStore
    let onClose: () -> Void

    private enum TargetChoice: Hashable {
        case existing(UUID)
        case newTab
    }

    private struct PendingReplace {
        let text: String
        let target: ImportTarget
        let targetName: String
        let existingCount: Int
        let incomingCount: Int
    }

    @State private var format: ConfigCodec.Format = .json
    @State private var targetChoice: TargetChoice = .newTab
    @State private var newTabName = ""
    @State private var mode: ImportMode = .merge
    @State private var pendingReplace: PendingReplace?
    @State private var message: (text: String, ok: Bool)?

    private var preview: String {
        (try? store.exportConfig(as: format)) ?? "Could not render the configuration."
    }

    private var resolvedTarget: ImportTarget {
        switch targetChoice {
        case .existing(let id): return .existing(id)
        case .newTab: return .new(newTabName)
        }
    }

    private var canImport: Bool {
        if case .newTab = targetChoice {
            return !newTabName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return true
    }

    private var importHint: String {
        if case .newTab = targetChoice {
            return "Creates a new tab, switches to it, and checks imported applications."
        }
        switch mode {
        case .merge:
            return "Appends new applications to the chosen tab, skips duplicates, and leaves other tabs untouched."
        case .replace:
            return "Replaces only the chosen tab's applications while leaving all other tabs untouched."
        }
    }

    var body: some View {
        SheetCard(width: 640) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Import / export config")
                    .font(Theme.display(16))
                    .foregroundStyle(Theme.ink)
                Text("Applications, custom implementations and view settings travel together.")
                    .font(Theme.ui(12))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 14)
        } content: {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 12) {
                        SectionLabel(text: "EXPORT")
                        Spacer()
                        Segmented(selection: $format, options: [(.json, "JSON"), (.yaml, "YAML")])
                    }
                    CodeBlock(text: preview, lineSpacing: 3)
                        .frame(height: 240)
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    HStack(spacing: 8) {
                        Button("Copy to clipboard") { copy() }
                            .buttonStyle(SecondaryButtonStyle(fontSize: 12))
                        Button("Save file…") { saveFile() }
                            .buttonStyle(SecondaryButtonStyle(fontSize: 12))
                    }
                }

                VStack(alignment: .leading, spacing: 11) {
                    SectionLabel(text: "IMPORT")
                    HStack(spacing: 12) {
                        Picker("Target tab", selection: $targetChoice) {
                            ForEach(store.tabs) { tab in
                                Text("\(tab.name) (\(tab.applications.count))")
                                    .tag(TargetChoice.existing(tab.id))
                            }
                            Divider()
                            Text("New tab…").tag(TargetChoice.newTab)
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(maxWidth: 240, alignment: .leading)
                        .accessibilityLabel("Target tab")

                        Spacer()

                        Segmented(selection: $mode, options: [(.merge, "Merge"), (.replace, "Replace")])
                    }

                    if case .newTab = targetChoice {
                        FormField(label: "New tab name", placeholder: "Portfolio", text: $newTabName)
                    }

                    HStack(spacing: 10) {
                        Button("Choose file…") { openFile() }
                            .buttonStyle(SecondaryButtonStyle(fontSize: 12))
                            .disabled(!canImport)
                        Button("Paste from clipboard") { pasteFromClipboard() }
                            .buttonStyle(SecondaryButtonStyle(fontSize: 12))
                            .disabled(!canImport)
                    }

                    Text(importHint)
                        .font(Theme.ui(11))
                        .foregroundStyle(Theme.faint)
                }

                refreshSettings

                VStack(alignment: .leading, spacing: 9) {
                    SectionLabel(text: "NOTIFICATIONS")
                    Toggle(
                        "Notify when a service goes down",
                        isOn: Binding(
                            get: { store.settings.notifyOnDown },
                            set: { store.settings.notifyOnDown = $0 })
                    )
                    .toggleStyle(.checkbox)
                    .font(Theme.ui(12))
                    .foregroundStyle(Theme.ink3)
                    Text("Config file · \(store.configFileURL.path)")
                        .font(Theme.mono(10))
                        .foregroundStyle(Theme.faint)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 22)
        } footer: {
            HStack {
                if let message {
                    HStack(spacing: 6) {
                        StatusDot(state: message.ok ? .up : .down, size: 7)
                        Text(message.text)
                            .font(Theme.mono(11))
                            .foregroundStyle(message.ok ? Theme.tone(.up).fg : Theme.tone(.down).fg)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                Button("Done", action: onClose)
                    .buttonStyle(SecondaryButtonStyle(horizontalPadding: 16, fontSize: 12))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
        }
        .onAppear {
            targetChoice = .existing(store.selectedTabID)
        }
        .alert(
            "Replace applications in \"\(pendingReplace?.targetName ?? "")\"?",
            isPresented: Binding(
                get: { pendingReplace != nil },
                set: { if !$0 { pendingReplace = nil } })
        ) {
            Button("Cancel", role: .cancel) { pendingReplace = nil }
            Button("Replace", role: .destructive) {
                if let pending = pendingReplace {
                    performImport(pending.text, into: pending.target, mode: .replace)
                }
                pendingReplace = nil
            }
        } message: {
            if let pending = pendingReplace {
                let existing = "\(pending.existingCount) existing \(pending.existingCount == 1 ? "application" : "applications")"
                let incoming = "\(pending.incomingCount) imported \(pending.incomingCount == 1 ? "application" : "applications")"
                Text("This replaces \(existing) with \(incoming). Other tabs are untouched.")
            }
        }
    }

    // MARK: - Refresh

    /// The global interval, then an override for each environment, team and group in use.
    private var refreshSettings: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "REFRESH")
            IntervalPicker(
                label: "Check every service every",
                minutes: Binding(
                    get: { store.settings.refresh.minutes },
                    set: { if let minutes = $0 { store.settings.refresh.minutes = minutes } })
            )
            ForEach([GroupBy.environment, .team, .group], id: \.self) { kind in
                ForEach(names(for: kind), id: \.self) { name in
                    IntervalPicker(
                        label: "\(kindLabel(kind)) · \(name)",
                        inheritLabel: "Inherit",
                        minutes: Binding(
                            get: { store.settings.refresh.override(for: kind, named: name) },
                            set: { store.settings.refresh.setOverride($0, for: kind, named: name) })
                    )
                }
            }
            Text("A service's own interval wins, then its group's, team's and environment's, then this one.")
                .font(Theme.ui(11))
                .foregroundStyle(Theme.faint)
        }
    }

    /// The environment, team or group names the applications use, sorted; empty names are no grouping.
    private func names(for kind: GroupBy) -> [String] {
        let names = store.allApplications.map { app -> String in
            switch kind {
            case .environment: return app.environment
            case .team: return app.team
            case .group: return app.group
            }
        }
        return Set(names).filter { !$0.isEmpty }.sorted()
    }

    private func kindLabel(_ kind: GroupBy) -> String {
        switch kind {
        case .environment: return "Environment"
        case .team: return "Team"
        case .group: return "Group"
        }
    }

    // MARK: - Actions

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(preview, forType: .string)
        message = ("Copied \(format.rawValue.uppercased()) to the clipboard", true)
    }

    private func saveFile() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "beacon-config.\(format.fileExtension)"
        panel.allowedContentTypes = format == .json ? [.json] : [UTType(filenameExtension: "yaml") ?? .plainText]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try preview.write(to: url, atomically: true, encoding: .utf8)
            message = ("Saved to \(url.lastPathComponent)", true)
        } catch {
            message = ("Could not save: \(error.localizedDescription)", false)
        }
    }

    private func openFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.json, .plainText, .yaml, UTType(filenameExtension: "yml") ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            beginImport(text)
        } catch {
            message = (error.localizedDescription, false)
        }
    }

    private func pasteFromClipboard() {
        guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else {
            message = ("The clipboard is empty", false)
            return
        }
        beginImport(text)
    }

    private func beginImport(_ text: String) {
        let target = resolvedTarget
        do {
            let parsed = try ConfigCodec.import(text)
            if store.requiresReplaceConfirmation(target: target, mode: mode),
                case .existing(let id) = target,
                let tab = store.tabs.first(where: { $0.id == id })
            {
                pendingReplace = PendingReplace(
                    text: text,
                    target: target,
                    targetName: tab.name,
                    existingCount: tab.applications.count,
                    incomingCount: parsed.allApplications.count)
                return
            }
            performImport(text, into: target, mode: mode)
        } catch {
            message = (error.localizedDescription, false)
        }
    }

    private func performImport(_ text: String, into target: ImportTarget, mode: ImportMode) {
        do {
            let outcome = try store.importConfig(text, into: target, mode: mode)
            targetChoice = .existing(outcome.targetTabID)
            newTabName = ""
            message = (outcome.summary, true)
        } catch {
            message = (error.localizedDescription, false)
        }
    }
}

extension UTType {
    fileprivate static var yaml: UTType { UTType(filenameExtension: "yaml") ?? .plainText }
}
