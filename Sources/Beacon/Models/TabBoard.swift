import Foundation

/// Where an imported configuration's applications should be placed.
enum ImportTarget: Equatable, Sendable {
    case existing(UUID)
    case new(String)
}

/// How imported applications are applied to the target tab.
enum ImportMode: String, CaseIterable, Equatable, Sendable {
    case merge
    case replace
}

/// Outcome of a tab-targeted import, used for store updates and status feedback.
struct TabImportResult: Equatable, Sendable {
    var targetTabID: UUID
    var targetTabName: String
    var mode: ImportMode
    var addedApps: [ServiceApp]
    var skippedCount: Int
    var removedAppIDs: [UUID]
    var addedImplementations: [Implementation]

    var summary: String {
        switch mode {
        case .replace:
            let noun = addedApps.count == 1 ? "app" : "apps"
            return "Imported \(addedApps.count) \(noun) into \(targetTabName)"
        case .merge:
            return "Added \(addedApps.count), skipped \(skippedCount) in \(targetTabName)"
        }
    }
}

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

    // MARK: - Tab-targeted import

    /// Returns true when replacing an existing tab that currently holds applications.
    func requiresReplaceConfirmation(target: ImportTarget, mode: ImportMode) -> Bool {
        guard mode == .replace, case .existing(let id) = target else { return false }
        guard let tab = tabs.first(where: { $0.id == id }) else { return false }
        return !tab.applications.isEmpty
    }

    /// Imports `incoming` applications into `target` using `mode`, leaving all other tabs untouched.
    mutating func importApplications(
        _ incoming: [ServiceApp], into target: ImportTarget, mode: ImportMode
    ) -> TabImportResult {
        let targetIndex: Int
        switch target {
        case .existing(let id):
            targetIndex = tabs.firstIndex { $0.id == id } ?? activeTabIndex
            selectedTabID = tabs[targetIndex].id
        case .new(let name):
            let created = addTab(name: name)
            targetIndex = tabs.firstIndex { $0.id == created.id } ?? activeTabIndex
        }

        let targetTab = tabs[targetIndex]
        switch mode {
        case .replace:
            let removedIDs = targetTab.applications.map(\.id)
            var otherIDs = Set(
                tabs.enumerated()
                    .filter { $0.offset != targetIndex }
                    .flatMap { $0.element.applications.map(\.id) }
            )
            var added: [ServiceApp] = []
            for app in incoming {
                var copy = app
                if otherIDs.contains(copy.id) { copy.id = UUID() }
                otherIDs.insert(copy.id)
                added.append(copy)
            }
            tabs[targetIndex].applications = added
            return TabImportResult(
                targetTabID: targetTab.id,
                targetTabName: targetTab.name,
                mode: .replace,
                addedApps: added,
                skippedCount: 0,
                removedAppIDs: removedIDs,
                addedImplementations: []
            )

        case .merge:
            var existingIDs = Set(allApplications.map(\.id))
            var seenKeys = Set(targetTab.applications.map(Self.dedupKey))
            var added: [ServiceApp] = []
            var skipped = 0
            for app in incoming {
                let key = Self.dedupKey(app)
                if seenKeys.contains(key) {
                    skipped += 1
                    continue
                }
                seenKeys.insert(key)
                var copy = app
                if existingIDs.contains(copy.id) { copy.id = UUID() }
                existingIDs.insert(copy.id)
                tabs[targetIndex].applications.append(copy)
                added.append(copy)
            }
            return TabImportResult(
                targetTabID: targetTab.id,
                targetTabName: targetTab.name,
                mode: .merge,
                addedApps: added,
                skippedCount: skipped,
                removedAppIDs: [],
                addedImplementations: []
            )
        }
    }

    /// Returns custom implementations from `incoming` that are referenced by `apps` and not already present.
    static func referencedImplementations(
        for apps: [ServiceApp], from incoming: [Implementation], existing: [Implementation]
    ) -> [Implementation] {
        let referencedIDs = Set(apps.map(\.implementationID))
        let existingIDs = Set(Implementation.builtIns.map(\.id) + existing.map(\.id))
        var seen: Set<String> = []
        var result: [Implementation] = []
        for implementation in incoming {
            guard referencedIDs.contains(implementation.id),
                !existingIDs.contains(implementation.id),
                !seen.contains(implementation.id)
            else { continue }
            seen.insert(implementation.id)
            var copy = implementation
            copy.isBuiltIn = false
            result.append(copy)
        }
        return result
    }

    private static func dedupKey(_ app: ServiceApp) -> String {
        "\(app.name)|\(app.environment)|\(app.baseURL)"
    }
}
