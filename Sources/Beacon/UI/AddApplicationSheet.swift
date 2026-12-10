import SwiftUI

/// Add / edit an application. The implementation is picked first and the endpoint
/// fields below adapt to it.
struct AddApplicationSheet: View {
    @EnvironmentObject private var store: AppStore
    let editing: ServiceApp?
    let onClose: () -> Void

    @State private var app = ServiceApp()
    @State private var testState: TestState = .idle

    private enum TestState: Equatable {
        case idle
        case running
        case done(HealthState, String)
    }

    private var implementation: Implementation {
        store.implementation(id: app.implementationID) ?? Implementation.actuator
    }

    private var isValid: Bool {
        !app.name.trimmingCharacters(in: .whitespaces).isEmpty
            && !app.baseURL.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        SheetCard(width: 640) {
            VStack(alignment: .leading, spacing: 4) {
                Text(editing == nil ? "Add application" : "Edit application")
                    .font(Theme.display(16))
                    .foregroundStyle(Theme.ink)
                Text("Pick the implementation first — the fields below follow it.")
                    .font(Theme.ui(12))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 14)
        } content: {
            VStack(alignment: .leading, spacing: 20) {
                implementationPicker
                coreFields
                endpointFields
                resolvesTo
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 22)
        } footer: {
            HStack(spacing: 12) {
                Button(testLabel) { runTest() }
                    .buttonStyle(SecondaryButtonStyle(fontSize: 12))
                    .disabled(!isValid || testState == .running)

                if case .done(let state, let note) = testState {
                    HStack(spacing: 6) {
                        StatusDot(state: state, size: 7)
                        Text(note)
                            .font(Theme.mono(11))
                            .foregroundStyle(Theme.tone(state).fg)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                Button("Cancel", action: onClose)
                    .buttonStyle(SecondaryButtonStyle(horizontalPadding: 14, fontSize: 12))
                    .keyboardShortcut(.cancelAction)
                Button(editing == nil ? "Add application" : "Save changes") { save() }
                    .buttonStyle(PrimaryButtonStyle(horizontalPadding: 16, fontSize: 12))
                    .disabled(!isValid)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
        }
        .onAppear {
            if let editing {
                app = editing
            } else {
                app = ServiceApp()
                applyDefaults(of: Implementation.actuator)
            }
        }
    }

    private var testLabel: String {
        testState == .running ? "Testing…" : "Test connection"
    }

    // MARK: - Sections

    private var implementationPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "IMPLEMENTATION")
            VStack(spacing: 6) {
                ForEach(store.implementations) { candidate in
                    let selected = candidate.id == app.implementationID
                    Button {
                        app.implementationID = candidate.id
                        applyDefaults(of: candidate)
                    } label: {
                        HStack(spacing: 11) {
                            Circle()
                                .strokeBorder(
                                    selected ? Theme.accent : Theme.borderStrong,
                                    lineWidth: selected ? 4 : 1
                                )
                                .background(Circle().fill(Theme.panel))
                                .frame(width: 13, height: 13)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(candidate.name)
                                    .font(Theme.ui(13, .semibold))
                                    .foregroundStyle(Theme.ink)
                                Text(candidate.summary)
                                    .font(Theme.ui(11))
                                    .foregroundStyle(Theme.muted)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: 8)
                            ImplementationTag(tag: candidate.tag)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Theme.accentWash : Theme.panel))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(selected ? Theme.accent : Theme.border, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var coreFields: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "APPLICATION")
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                alignment: .leading, spacing: 12
            ) {
                FormField(label: "Name", placeholder: "Checkout API", text: $app.name)
                FormField(label: "Environment", placeholder: "Production", text: $app.environment)
                FormField(label: "Base URL", placeholder: "https://checkout.prod.internal", mono: true, text: $app.baseURL)
                FormField(label: "Team", hint: "optional", placeholder: "Payments", text: $app.team)
                FormField(label: "Group", hint: "optional", placeholder: "Tier 1", text: $app.group)
                IntervalPicker(label: "Refresh", inheritLabel: inheritLabel, minutes: $app.refreshMinutes)
            }
        }
    }

    /// `Inherit (10 min · team Payments)`: what this service gets without an interval of its own.
    private var inheritLabel: String {
        let inherited = store.settings.refresh.inherited(by: app)
        return "Inherit (\(inherited.minutes) min · \(inherited.source.label))"
    }

    private var endpointFields: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                SectionLabel(text: "ENDPOINTS")
                Text(implementation.hint)
                    .font(Theme.mono(10))
                    .foregroundStyle(Theme.faint)
            }
            // Fields are laid out two-up, except full-span ones which take a row of their own.
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(fieldRows.enumerated()), id: \.offset) { _, row in
                    HStack(alignment: .bottom, spacing: 12) {
                        ForEach(row) { field in
                            FormField(
                                label: field.label,
                                hint: field.hint,
                                placeholder: placeholder(for: field),
                                mono: field.mono,
                                text: binding(for: field.key))
                        }
                        if row.count == 1 && row[0].span == 1 {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }

    /// Packs the adapter fields into rows of two, giving full-span fields their own row.
    private var fieldRows: [[AdapterFormField]] {
        var rows: [[AdapterFormField]] = []
        var current: [AdapterFormField] = []
        for field in implementation.formFields {
            if field.span > 1 {
                if !current.isEmpty {
                    rows.append(current)
                    current = []
                }
                rows.append([field])
                continue
            }
            current.append(field)
            if current.count == 2 {
                rows.append(current)
                current = []
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }

    private var resolvesTo: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "RESOLVES TO")
            VStack(alignment: .leading, spacing: 5) {
                resolvedRow(
                    kind: "VERSION",
                    path: app.versionPath,
                    read: app.versionJSONPath.isEmpty ? implementation.reads.version : app.versionJSONPath)
                resolvedRow(
                    kind: "HEALTH",
                    path: app.healthPath,
                    read: app.healthJSONPath.isEmpty ? implementation.reads.health : app.healthJSONPath)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.chrome))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border, lineWidth: 1))
    }

    private func resolvedRow(kind: String, path: String, read: String) -> some View {
        let base = app.baseURL.isEmpty ? "https://…" : app.baseURL
        let url =
            path.trimmingCharacters(in: .whitespaces).isEmpty
            ? "—"
            : (Prober.resolve(base: base, path: path)?.absoluteString ?? base + path)
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(kind)
                .font(Theme.mono(10, .semibold))
                .tracking(0.5)
                .foregroundStyle(Theme.muted)
                .frame(width: 58, alignment: .leading)
            Text(url)
                .font(Theme.mono(11))
                .foregroundStyle(Theme.canvas)
                .lineLimit(1)
                .truncationMode(.middle)
            Text("→ " + read)
                .font(Theme.mono(11))
                .foregroundStyle(Theme.faint)
                .lineLimit(1)
        }
    }

    // MARK: - Behaviour

    private func applyDefaults(of implementation: Implementation) {
        app.versionPath = implementation.defaultVersionPath
        app.healthPath = implementation.defaultHealthPath
        if implementation.engine == .json && implementation.mappingIsPerApplication {
            if app.versionJSONPath.isEmpty { app.versionJSONPath = implementation.mapping.versionJSONPath }
            if app.healthJSONPath.isEmpty { app.healthJSONPath = implementation.mapping.healthJSONPath }
            if app.upValues.isEmpty { app.upValues = implementation.mapping.upValues.joined(separator: ", ") }
        } else {
            app.versionJSONPath = ""
            app.healthJSONPath = ""
            app.upValues = ""
        }
        testState = .idle
    }

    private func placeholder(for field: AdapterFormField) -> String {
        switch field.key {
        case .versionPath: return implementation.defaultVersionPath
        case .healthPath: return implementation.defaultHealthPath
        case .versionJSONPath: return "$.build.version"
        case .healthJSONPath: return "$.status"
        case .upValues: return "UP, ok, healthy"
        }
    }

    private func binding(for key: AdapterFieldKey) -> Binding<String> {
        Binding(
            get: { app.value(for: key) },
            set: { app.setValue($0, for: key) })
    }

    private func runTest() {
        testState = .running
        let candidate = app
        let implementation = implementation
        Task {
            let result = await Prober(timeout: store.settings.timeoutSeconds).check(candidate, using: implementation)
            var note = result.state.label
            if let error = result.error, !error.isEmpty { note += " · " + error }
            if let version = result.version { note += " · v" + version }
            testState = .done(result.state, note)
        }
    }

    private func save() {
        var candidate = app
        candidate.name = candidate.name.trimmingCharacters(in: .whitespaces)
        candidate.baseURL = candidate.baseURL.trimmingCharacters(in: .whitespaces)
        if candidate.environment.trimmingCharacters(in: .whitespaces).isEmpty {
            candidate.environment = "Production"
        }
        if editing == nil {
            store.addApplication(candidate)
        } else {
            store.updateApplication(candidate)
        }
        onClose()
    }
}

/// The white rounded card every sheet in the design sits in.
struct SheetCard<Header: View, Content: View, Footer: View>: View {
    let width: CGFloat
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            header
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }

            ScrollView {
                content.frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.automatic)

            footer
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.chrome)
                .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
        }
        .frame(width: width)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.panel))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: Color(hex: 0x16171a).opacity(0.4), radius: 30, y: 26)
    }
}
