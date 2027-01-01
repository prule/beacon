import Foundation

/// Pure state and operations for Beacon's tabbed boards.
///
/// Invariants:
/// - `tabs` is never empty.
/// - `selectedTabID` always matches the `id` of a tab in `tabs`.
struct TabBoard: Equatable, Sendable {
    private(set) var tabs: [BoardTab]
    private(set) var selectedTabID: UUID

    init(tabs: [BoardTab] = [BoardTab(name: BoardTab.defaultName)], selectedTabID: UUID? = nil) {
        let initial = tabs.isEmpty ? [BoardTab(name: BoardTab.defaultName)] : tabs
        self.tabs = initial
        if let selectedTabID, initial.contains(where: { $0.id == selectedTabID }) {
            self.selectedTabID = selectedTabID
        } else {
            self.selectedTabID = initial[0].id
        }
    }

    // MARK: - Queries

    var activeTabIndex: Int {
        tabs.firstIndex { $0.id == selectedTabID } ?? 0
    }

    var activeTab: BoardTab { tabs[activeTabIndex] }

    var activeApplications: [ServiceApp] { activeTab.applications }

    var allApplications: [ServiceApp] { tabs.flatMap(\.applications) }

    var unmutedApplications: [ServiceApp] {
        tabs.filter { !$0.muted }.flatMap(\.applications)
    }

    var canDeleteTab: Bool { tabs.count > 1 }

    func isMuted(appID: UUID) -> Bool {
        tabs.first { tab in tab.applications.contains { $0.id == appID } }?.muted ?? false
    }

    func shouldNotifyDown(
        appID: UUID, notifyOnDown: Bool, newState: HealthState, previousState: HealthState?
    ) -> Bool {
        notifyOnDown && !isMuted(appID: appID) && newState == .down && previousState != .down
    }

    func application(id: UUID) -> ServiceApp? {
        allApplications.first { $0.id == id }
    }

    func unmutedNeedsAttention(stateOf: (ServiceApp) -> HealthState) -> [ServiceApp] {
        unmutedApplications.filter { stateOf($0) != .up }
    }

    func menuBarLabel(stateOf: (ServiceApp) -> HealthState) -> String {
        let apps = unmutedApplications
        let up = apps.filter { stateOf($0) == .up }.count
        return "\(up)/\(apps.count)"
    }

    func menuBarSummary(stateOf: (ServiceApp) -> HealthState) -> String {
        let apps = unmutedApplications
        let failing = apps.filter { stateOf($0) != .up }.count
        return "\(apps.count) apps · \(apps.count - failing) up · \(failing) failing"
    }

    // MARK: - Tab mutations

    @discardableResult
    mutating func selectTab(id: UUID) -> Bool {
        guard tabs.contains(where: { $0.id == id }) else { return false }
        selectedTabID = id
        return true
    }

    @discardableResult
    mutating func addTab(name: String) -> BoardTab {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = trimmed.isEmpty ? "Tab \(tabs.count + 1)" : trimmed
        let tab = BoardTab(name: resolved)
        tabs.append(tab)
        selectedTabID = tab.id
        return tab
    }

    @discardableResult
    mutating func renameTab(id: UUID, to name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = tabs.firstIndex(where: { $0.id == id }) else { return false }
        tabs[index].name = trimmed
        return true
    }

    /// Removes the tab with `id` and returns the IDs of applications it contained.
    /// Does nothing when only one tab remains.
    @discardableResult
    mutating func deleteTab(id: UUID) -> [UUID] {
        guard tabs.count > 1, let index = tabs.firstIndex(where: { $0.id == id }) else { return [] }
        let removed = tabs.remove(at: index)
        if selectedTabID == id {
            let nextIndex = min(index, tabs.count - 1)
            selectedTabID = tabs[nextIndex].id
        }
        return removed.applications.map(\.id)
    }

    mutating func setMuted(_ muted: Bool, for id: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs[index].muted = muted
    }

    mutating func toggleMuted(id: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs[index].muted.toggle()
    }

    // MARK: - Application mutations

    mutating func addApplication(_ app: ServiceApp) {
        tabs[activeTabIndex].applications.append(app)
    }

    mutating func updateApplication(_ app: ServiceApp) {
        for tabIndex in tabs.indices {
            if let appIndex = tabs[tabIndex].applications.firstIndex(where: { $0.id == app.id }) {
                tabs[tabIndex].applications[appIndex] = app
                return
            }
        }
    }

    mutating func deleteApplication(id: UUID) {
        for tabIndex in tabs.indices {
            tabs[tabIndex].applications.removeAll { $0.id == id }
        }
    }

    mutating func resetImplementation(from oldID: String, to fallbackID: String) {
        for tabIndex in tabs.indices {
            for appIndex in tabs[tabIndex].applications.indices where tabs[tabIndex].applications[appIndex].implementationID == oldID {
                tabs[tabIndex].applications[appIndex].implementationID = fallbackID
            }
        }
    }

    // MARK: - Config merge

    /// Merges incoming tabs by case-insensitive name, skipping duplicate applications
    /// within each matched tab and appending new tabs with their muted state intact.
    mutating func merge(tabs incoming: [BoardTab]) {
        var existingIDs = Set(allApplications.map(\.id))
        for tab in incoming {
            if let targetIndex = tabs.firstIndex(where: {
                $0.name.caseInsensitiveCompare(tab.name) == .orderedSame
            }) {
                var seenKeys = Set(tabs[targetIndex].applications.map(Self.dedupKey))
                for app in tab.applications {
                    let key = Self.dedupKey(app)
                    guard !seenKeys.contains(key) else { continue }
                    seenKeys.insert(key)
                    var copy = app
                    if existingIDs.contains(copy.id) { copy.id = UUID() }
                    existingIDs.insert(copy.id)
                    tabs[targetIndex].applications.append(copy)
                }
            } else {
                var newTab = tab
                if tabs.contains(where: { $0.id == newTab.id }) { newTab.id = UUID() }
                newTab.applications = tab.applications.map { app in
                    var copy = app
                    if existingIDs.contains(copy.id) { copy.id = UUID() }
                    existingIDs.insert(copy.id)
                    return copy
                }
                tabs.append(newTab)
            }
        }
    }

    private static func dedupKey(_ app: ServiceApp) -> String {
        "\(app.name)|\(app.environment)|\(app.baseURL)"
    }
}
