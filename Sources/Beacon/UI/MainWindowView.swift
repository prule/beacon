import SwiftUI

/// Which overlay sheet is on top of the dashboard.
enum ActiveSheet: Identifiable, Equatable {
    case add(ServiceApp?)
    case detail(UUID)
    case implementations
    case importExport

    var id: String {
        switch self {
        case .add(let app): return "add-\(app?.id.uuidString ?? "new")"
        case .detail(let id): return "detail-\(id)"
        case .implementations: return "implementations"
        case .importExport: return "import-export"
        }
    }
}

struct MainWindowView: View {
    @EnvironmentObject private var store: AppStore
    @State private var sheet: ActiveSheet?

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                header
                Divider().overlay(Theme.border)
                TabBarView()
                Divider().overlay(Theme.border)
                HStack(spacing: 0) {
                    sidebar
                    Divider().overlay(Theme.border)
                    content
                }
            }
            .background(Theme.panel)

            if let sheet {
                sheetOverlay(sheet)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.12), value: sheet)
        .frame(minWidth: 980, minHeight: 640)
        .background(Theme.panel)
        .onReceive(NotificationCenter.default.publisher(for: .beaconOpenAddSheet)) { _ in
            sheet = .add(nil)
        }
        .onReceive(NotificationCenter.default.publisher(for: .beaconOpenImportExport)) { _ in
            sheet = .importExport
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 0) {
            // Left cell lines up with the sidebar; the leading padding clears the traffic lights.
            HStack(spacing: 8) {
                Text("Beacon")
                    .font(Theme.display(13))
                    .tracking(0.26)
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
            }
            .padding(.leading, 78)
            .padding(.trailing, 16)
            .frame(width: 236, alignment: .leading)
            .frame(maxHeight: .infinity)
            .overlay(alignment: .trailing) { Rectangle().fill(Theme.border).frame(width: 1) }

            HStack(spacing: 16) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(store.scopeTitle)
                        .font(Theme.display(17))
                        .foregroundStyle(Theme.ink)
                    Text(store.scopeSummary)
                        .font(Theme.mono(12, .medium))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 8)

                Segmented(
                    selection: Binding(
                        get: { store.settings.layout },
                        set: { store.settings.layout = $0 }),
                    options: [(.grid, "Grid"), (.table, "Table")])

                Button {
                    store.refreshAll()
                } label: {
                    HStack(spacing: 7) {
                        if store.isRefreshing {
                            ProgressView().controlSize(.small).scaleEffect(0.7).frame(width: 13, height: 13)
                        } else {
                            Text("↻").font(Theme.mono(13))
                        }
                        Text("Refresh all")
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(store.isRefreshing || store.allApplications.isEmpty)
                .keyboardShortcut("r", modifiers: .command)

                Button {
                    sheet = .add(nil)
                } label: {
                    HStack(spacing: 7) {
                        Text("+").font(.system(size: 15))
                        Text("Add application")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut("n", modifiers: .command)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .frame(height: 54)
        .background(Theme.chrome)
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 2) {
                        SectionLabel(text: "VIEWS", size: 10)
                            .padding(.horizontal, 8)
                            .padding(.bottom, 6)
                        navRow(
                            label: "All applications",
                            count: store.applications.count,
                            active: store.filter == .all
                        ) { store.filter = .all }
                        navRow(
                            label: "Needs attention",
                            count: store.needsAttention.count,
                            active: store.filter == .needsAttention
                        ) { store.filter = .needsAttention }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            SectionLabel(text: store.settings.groupBy.heading, size: 10)
                            Spacer()
                            Button {
                                store.settings.groupBy = store.settings.groupBy.next
                                store.filter = .all
                            } label: {
                                Text("SWITCH")
                                    .font(Theme.mono(10, .semibold))
                                    .tracking(0.4)
                                    .foregroundStyle(Theme.muted)
                            }
                            .buttonStyle(.plain)
                            .help("Group by environment, team or custom group")
                        }
                        .padding(.horizontal, 8)
                        .padding(.bottom, 6)

                        ForEach(store.groupKeys, id: \.self) { key in
                            navRow(
                                label: key,
                                count: store.applications.filter { store.groupKey(for: $0, by: store.settings.groupBy) == key }.count,
                                active: store.filter == .group(key)
                            ) { store.filter = .group(key) }
                        }
                    }
                }
                .padding(.vertical, 14)
            }
            .scrollIndicators(.never)

            Divider().overlay(Theme.border)

            VStack(alignment: .leading, spacing: 2) {
                sidebarAction(
                    label: "Implementations",
                    trailing: "\(store.implementations.count)"
                ) { sheet = .implementations }
                sidebarAction(label: "Import / export config", trailing: nil) { sheet = .importExport }
            }
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .padding(.horizontal, 10)
        .frame(width: 236)
        .frame(maxHeight: .infinity)
        .background(Theme.chrome)
    }

    private func navRow(label: String, count: Int, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(label)
                    .font(Theme.ui(13, active ? .semibold : .medium))
                    .foregroundStyle(active ? Theme.ink : Theme.ink3)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("\(count)")
                    .font(Theme.mono(11, .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.faint)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 6).fill(active ? Theme.border : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func sidebarAction(label: String, trailing: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(label)
                    .font(Theme.ui(13, .medium))
                    .foregroundStyle(Theme.ink3)
                Spacer(minLength: 4)
                if let trailing {
                    Text(trailing)
                        .font(Theme.mono(11))
                        .foregroundStyle(Theme.faint)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if store.applications.isEmpty {
            emptyState
        } else {
            ScrollView {
                switch store.settings.layout {
                case .grid:
                    GridContent(groups: store.groupedApplications) { sheet = .detail($0.id) }
                case .table:
                    TableContent(groups: store.groupedApplications) { sheet = .detail($0.id) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.panel)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Text("No applications yet")
                .font(Theme.display(17))
                .foregroundStyle(Theme.ink)
            Text("Add an application and pick the implementation that knows how to read its version and health.")
                .font(Theme.ui(13))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
            HStack(spacing: 8) {
                Button("Add application") { sheet = .add(nil) }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Import config") { sheet = .importExport }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.panel)
    }

    // MARK: - Sheets

    @ViewBuilder
    private func sheetOverlay(_ active: ActiveSheet) -> some View {
        ZStack(alignment: .top) {
            Color(hex: 0x16171a).opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture { sheet = nil }

            Group {
                switch active {
                case .add(let existing):
                    AddApplicationSheet(editing: existing) { sheet = nil }
                        .padding(.top, 46)
                        .padding(.bottom, 30)
                case .detail(let id):
                    if let app = store.application(id: id) {
                        DetailSheet(
                            app: app,
                            onEdit: { sheet = .add(app) },
                            onClose: { sheet = nil }
                        )
                        .padding(.top, 40)
                        .padding(.bottom, 26)
                    }
                case .implementations:
                    ImplementationsSheet { sheet = nil }
                        .padding(.top, 46)
                        .padding(.bottom, 30)
                case .importExport:
                    ImportExportSheet { sheet = nil }
                        .padding(.top, 46)
                        .padding(.bottom, 30)
                }
            }
        }
    }
}

extension Notification.Name {
    static let beaconOpenAddSheet = Notification.Name("beacon.openAddSheet")
    static let beaconOpenImportExport = Notification.Name("beacon.openImportExport")
    static let beaconNewTab = Notification.Name("beacon.newTab")
}
