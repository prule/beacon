import SwiftUI

/// Lists the adapters Beacon can use and lets a custom one be defined in-app.
struct ImplementationsSheet: View {
    @EnvironmentObject private var store: AppStore
    let onClose: () -> Void

    @State private var editorOpen = false
    @State private var draft = CustomDraft()
    @State private var editingID: String?
    @State private var expanded: Set<String> = []

    /// The in-app form for a custom implementation.
    private struct CustomDraft {
        var name = ""
        var versionPath = "/status"
        var healthPath = "/status"
        var versionJSONPath = ""
        var healthJSONPath = ""
        var upValues = ""
        var degradedValues = ""
        var downValues = ""

        var isValid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    var body: some View {
        SheetCard(width: 700) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Implementations")
                        .font(Theme.display(16))
                        .foregroundStyle(Theme.ink)
                    Text("How Beacon reads a version or health payload. Built-ins ship with the app; custom ones map your own response shape.")
                        .font(Theme.ui(12))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Button("New implementation") {
                    editingID = nil
                    draft = CustomDraft()
                    editorOpen.toggle()
                }
                .buttonStyle(PrimaryButtonStyle(fontSize: 12))
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 14)
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                if editorOpen { editor }
                ForEach(store.implementations) { implementation in
                    card(implementation)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 22)
        } footer: {
            HStack {
                Spacer()
                Button("Done", action: onClose)
                    .buttonStyle(SecondaryButtonStyle(horizontalPadding: 16, fontSize: 12))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
        }
    }

    // MARK: - Editor

    private var editor: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(text: editingID == nil ? "NEW CUSTOM IMPLEMENTATION" : "EDIT CUSTOM IMPLEMENTATION")

            VStack(spacing: 12) {
                FormField(label: "Name", placeholder: "Ledger status v2", text: $draft.name)
                HStack(alignment: .bottom, spacing: 12) {
                    FormField(label: "Default version path", placeholder: "/status", mono: true, text: $draft.versionPath)
                    FormField(label: "Default health path", placeholder: "/status", mono: true, text: $draft.healthPath)
                }
                HStack(alignment: .bottom, spacing: 12) {
                    FormField(label: "Version JSONPath", placeholder: "$.release.tag", mono: true, text: $draft.versionJSONPath)
                    FormField(label: "Health JSONPath", placeholder: "$.state.overall", mono: true, text: $draft.healthJSONPath)
                }
                HStack(alignment: .bottom, spacing: 12) {
                    FormField(label: "UP when value is", hint: "comma separated", placeholder: "green, live", mono: true, text: $draft.upValues)
                    FormField(label: "DEGRADED when", hint: "comma separated", placeholder: "amber, partial", mono: true, text: $draft.degradedValues)
                }
                FormField(label: "DOWN when", hint: "comma separated", placeholder: "red, halted", mono: true, text: $draft.downValues)
            }

            HStack(spacing: 8) {
                Spacer()
                Button("Cancel") { editorOpen = false }
                    .buttonStyle(SecondaryButtonStyle(height: 28, horizontalPadding: 13, fontSize: 12))
                Button("Save implementation") { save() }
                    .buttonStyle(PrimaryButtonStyle(height: 28, horizontalPadding: 14, fontSize: 12, fill: Theme.ink))
                    .disabled(!draft.isValid)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.accent, lineWidth: 1))
    }

    private func save() {
        let mapping = ValueMapping(versionJSONPath: draft.versionJSONPath.trimmingCharacters(in: .whitespaces),
                                   healthJSONPath: draft.healthJSONPath.trimmingCharacters(in: .whitespaces),
                                   upValues: Prober.splitList(draft.upValues),
                                   degradedValues: Prober.splitList(draft.degradedValues),
                                   downValues: Prober.splitList(draft.downValues))
        var implementation = Implementation(
            id: editingID ?? "",
            name: draft.name.trimmingCharacters(in: .whitespaces),
            engine: .json,
            isBuiltIn: false,
            summary: summaryLine,
            hint: "mappings come from the saved implementation",
            defaultVersionPath: draft.versionPath,
            defaultHealthPath: draft.healthPath,
            mapping: mapping,
            mappingIsPerApplication: false
        )

        if let editingID, let existing = store.implementation(id: editingID) {
            implementation.createdAt = existing.createdAt
            implementation.summary = existing.summary.hasPrefix("Added by you") ? existing.summary : summaryLine
            store.updateCustomImplementation(implementation)
        } else {
            store.addCustomImplementation(implementation)
        }
        editorOpen = false
        editingID = nil
    }

    private var summaryLine: String {
        "Added by you · " + Date().formatted(.dateTime.day().month(.abbreviated).year())
    }

    // MARK: - Cards

    private func card(_ implementation: Implementation) -> some View {
        let usage = store.usageCount(of: implementation)
        let users = store.applications.filter { $0.implementationID == implementation.id }

        return VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(implementation.name)
                            .font(Theme.ui(13, .bold))
                            .foregroundStyle(Theme.ink)
                        ImplementationTag(tag: implementation.tag)
                    }
                    Text(implementation.summary)
                        .font(Theme.ui(11))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                HStack(spacing: 12) {
                    Text("\(usage) app\(usage == 1 ? "" : "s")")
                        .font(Theme.mono(11))
                        .monospacedDigit()
                        .foregroundStyle(Theme.faint)
                    Button(implementation.isBuiltIn ? "Inspect" : "Edit") {
                        if implementation.isBuiltIn {
                            toggleExpanded(implementation.id)
                        } else {
                            beginEditing(implementation)
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle(height: 26, horizontalPadding: 11, fontSize: 11))
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(implementation.mappingRows.enumerated()), id: \.offset) { _, row in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        SectionLabel(text: row.label).frame(width: 62, alignment: .leading)
                        Text(row.value)
                            .font(Theme.mono(11))
                            .foregroundStyle(Theme.canvas)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }

                if expanded.contains(implementation.id) {
                    Divider().overlay(Theme.hairlineSoft).padding(.vertical, 4)
                    if users.isEmpty {
                        Text("No applications use this implementation yet.")
                            .font(Theme.ui(11))
                            .foregroundStyle(Theme.faint)
                    } else {
                        ForEach(users) { app in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                SectionLabel(text: "USED BY").frame(width: 62, alignment: .leading)
                                Text("\(app.name) · \(app.environment)")
                                    .font(Theme.mono(11))
                                    .foregroundStyle(Theme.canvas)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }
            .padding(.top, 10)
            .overlay(alignment: .top) { Rectangle().fill(Theme.hairlineSoft).frame(height: 1) }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border, lineWidth: 1))
        .contextMenu {
            if !implementation.isBuiltIn {
                Button("Edit") { beginEditing(implementation) }
                Button("Delete", role: .destructive) { store.deleteCustomImplementation(implementation) }
            }
        }
    }

    private func toggleExpanded(_ id: String) {
        if expanded.contains(id) { expanded.remove(id) } else { expanded.insert(id) }
    }

    private func beginEditing(_ implementation: Implementation) {
        editingID = implementation.id
        draft = CustomDraft(name: implementation.name,
                            versionPath: implementation.defaultVersionPath,
                            healthPath: implementation.defaultHealthPath,
                            versionJSONPath: implementation.mapping.versionJSONPath,
                            healthJSONPath: implementation.mapping.healthJSONPath,
                            upValues: implementation.mapping.upValues.joined(separator: ", "),
                            degradedValues: implementation.mapping.degradedValues.joined(separator: ", "),
                            downValues: implementation.mapping.downValues.joined(separator: ", "))
        editorOpen = true
    }
}
