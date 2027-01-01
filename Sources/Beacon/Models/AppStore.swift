import Foundation
import SwiftUI

/// A group of applications as rendered in the content area.
struct AppGroup: Identifiable {
    var key: String
    var label: String
    var items: [ServiceApp]

    var id: String { key }
}

/// The single source of truth: configuration, last check results, history and persistence.
@MainActor
final class AppStore: ObservableObject {

    @Published private(set) var board = TabBoard()
    @Published private(set) var customImplementations: [Implementation] = []
    @Published var settings = Settings() { didSet { if settings != oldValue { scheduleSave() } } }

    /// The active tab's applications (drives the main window sidebar and content).
    var applications: [ServiceApp] { board.activeApplications }
    /// All applications across every tab (drives background checks and implementation usage).
    var allApplications: [ServiceApp] { board.allApplications }
    /// Applications in unmuted tabs (drives the menu bar count, indicator and popover).
    var unmutedApplications: [ServiceApp] { board.unmutedApplications }
    var tabs: [BoardTab] { board.tabs }
    var activeTab: BoardTab { board.activeTab }
    var selectedTabID: UUID { board.selectedTabID }
    var canDeleteTab: Bool { board.canDeleteTab }

    /// Last result per application.
    @Published private(set) var results: [UUID: CheckResult] = [:]
    /// Rolling history per application, oldest first.
    @Published private(set) var history: [UUID: [HistoryPoint]] = [:]
    @Published private(set) var isRefreshing = false
    /// Applications currently being checked.
    @Published private(set) var inFlight: Set<UUID> = []

    @Published var filter: SidebarFilter = .all
    @Published var lastError: String?

    private let store: ConfigStore
    private let notifier = Notifier()
    private var saveWorkItem: DispatchWorkItem?
    private var autoRefresh: Task<Void, Never>?

    /// Kept so per-app history stays bounded on disk.
    private let historyLimit = 200

    init(loadFromDisk: Bool = true, directory: URL? = nil) {
        store = ConfigStore(directory: directory)
        guard loadFromDisk else { return }
        if let config = store.load() {
            apply(config)
        }
        history = store.loadHistory()
        results = store.loadResults()
        startAutoRefresh()
    }

    // MARK: - Implementations

    var implementations: [Implementation] { Implementation.builtIns + customImplementations }

    func implementation(for app: ServiceApp) -> Implementation {
        implementations.first { $0.id == app.implementationID } ?? Implementation.actuator
    }

    func implementation(id: String) -> Implementation? {
        implementations.first { $0.id == id }
    }

    func usageCount(of implementation: Implementation) -> Int {
        allApplications.filter { $0.implementationID == implementation.id }.count
    }

    func addCustomImplementation(_ implementation: Implementation) {
        var new = implementation
        if new.id.isEmpty { new.id = "custom." + UUID().uuidString.prefix(8).lowercased() }
        new.isBuiltIn = false
        new.createdAt = new.createdAt ?? Date()
        customImplementations.append(new)
        scheduleSave()
    }

    func updateCustomImplementation(_ implementation: Implementation) {
        guard let index = customImplementations.firstIndex(where: { $0.id == implementation.id }) else { return }
        customImplementations[index] = implementation
        scheduleSave()
    }

    func deleteCustomImplementation(_ implementation: Implementation) {
        customImplementations.removeAll { $0.id == implementation.id }
        // Applications pointing at it fall back to Actuator rather than disappearing.
        board.resetImplementation(from: implementation.id, to: Implementation.actuator.id)
        scheduleSave()
    }

    // MARK: - Tabs

    func selectTab(_ id: UUID) {
        guard board.selectTab(id: id) else { return }
        filter = .all
        scheduleSave()
    }

    @discardableResult
    func addTab(name: String) -> BoardTab {
        let tab = board.addTab(name: name)
        filter = .all
        scheduleSave()
        return tab
    }

    func renameTab(_ id: UUID, to name: String) {
        guard board.renameTab(id: id, to: name) else { return }
        scheduleSave()
    }

    func deleteTab(_ id: UUID) {
        let before = board.tabs.count
        let removedIDs = board.deleteTab(id: id)
        guard board.tabs.count != before else { return }
        for appID in removedIDs {
            results[appID] = nil
            history[appID] = nil
        }
        filter = .all
        scheduleSave()
    }

    func setMuted(_ muted: Bool, for id: UUID) {
        board.setMuted(muted, for: id)
        scheduleSave()
    }

    func toggleMuted(_ id: UUID) {
        board.toggleMuted(id: id)
        scheduleSave()
    }

    // MARK: - Applications

    func application(id: UUID) -> ServiceApp? { board.application(id: id) }

    func addApplication(_ app: ServiceApp) {
        board.addApplication(app)
        scheduleSave()
        Task { await check(app) }
    }

    func updateApplication(_ app: ServiceApp) {
        guard board.application(id: app.id) != nil else { return }
        board.updateApplication(app)
        scheduleSave()
        Task { await check(app) }
    }

    func deleteApplication(_ app: ServiceApp) {
        board.deleteApplication(id: app.id)
        results[app.id] = nil
        history[app.id] = nil
        scheduleSave()
    }

    func result(for app: ServiceApp) -> CheckResult? { results[app.id] }

    func state(of app: ServiceApp) -> HealthState { results[app.id]?.state ?? .unknown }

    func history(for app: ServiceApp) -> [HistoryPoint] { history[app.id] ?? [] }

    // MARK: - Checking

    /// Checks due services every `RefreshSchedule.tick` for as long as the store lives.
    func startAutoRefresh() {
        autoRefresh?.cancel()
        autoRefresh = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: RefreshSchedule.tick)
                await self?.checkDue()
            }
        }
    }

    /// Checks every service due at `now`, together, unless Refresh all is already running.
    func checkDue(now: Date = Date()) async {
        guard !isRefreshing else { return }
        let due = RefreshSchedule.due(
            apps: allApplications, results: results, inFlight: inFlight, refresh: settings.refresh, now: now)
        guard !due.isEmpty else { return }
        await withTaskGroup(of: Void.self) { group in
            for app in due {
                group.addTask { await self.check(app) }
            }
        }
    }

    func refreshAll() {
        guard !isRefreshing else { return }
        let apps = allApplications
        guard !apps.isEmpty else { return }
        isRefreshing = true
        Task {
            await withTaskGroup(of: Void.self) { group in
                for app in apps {
                    group.addTask { await self.check(app) }
                }
            }
            self.isRefreshing = false
            self.persistRuntime()
        }
    }

    func check(_ app: ServiceApp) async {
        inFlight.insert(app.id)
        defer { inFlight.remove(app.id) }

        let implementation = implementation(for: app)
        let prober = Prober(timeout: settings.timeoutSeconds)
        let result = await prober.check(app, using: implementation)

        let previous = results[app.id]?.state
        results[app.id] = result

        var points = history[app.id] ?? []
        points.append(HistoryPoint(at: result.checkedAt, state: result.state, latencyMS: result.latencyMS))
        if points.count > historyLimit { points.removeFirst(points.count - historyLimit) }
        history[app.id] = points

        if board.shouldNotifyDown(appID: app.id, notifyOnDown: settings.notifyOnDown, newState: result.state, previousState: previous) {
            notifier.serviceWentDown(
                name: app.name,
                environment: app.environment,
                reason: result.error ?? "unreachable")
        }
        persistRuntime()
    }

    /// Uptime over the last 24 hours, from recorded checks.
    func uptime24h(for app: ServiceApp) -> String {
        let cutoff = Date().addingTimeInterval(-24 * 3600)
        let recent = history(for: app).filter { $0.at >= cutoff }
        guard !recent.isEmpty else { return "—" }
        let up = recent.filter { $0.state == .up }.count
        let ratio = Double(up) / Double(recent.count) * 100
        return String(format: ratio == 100 ? "%.0f%%" : "%.1f%%", ratio)
    }

    // MARK: - Grouping and filtering

    func groupKey(for app: ServiceApp, by groupBy: GroupBy) -> String {
        let value: String
        switch groupBy {
        case .environment: value = app.environment
        case .team: value = app.team
        case .group: value = app.group
        }
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "Ungrouped" : trimmed
    }

    /// All distinct group keys in display order.
    var groupKeys: [String] {
        var keys: [String] = []
        for app in applications {
            let key = groupKey(for: app, by: settings.groupBy)
            if !keys.contains(key) { keys.append(key) }
        }
        return keys.sorted(by: Self.groupOrder)
    }

    /// Well-known environments lead; everything else is alphabetical.
    static func groupOrder(_ lhs: String, _ rhs: String) -> Bool {
        let known = ["Production", "Prod", "Staging", "Stage", "QA", "Test", "Development", "Dev", "Local"]
        let lhsRank = known.firstIndex { $0.caseInsensitiveCompare(lhs) == .orderedSame } ?? Int.max
        let rhsRank = known.firstIndex { $0.caseInsensitiveCompare(rhs) == .orderedSame } ?? Int.max
        if lhsRank != rhsRank { return lhsRank < rhsRank }
        if lhs == "Ungrouped" { return false }
        if rhs == "Ungrouped" { return true }
        return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
    }

    var visibleApplications: [ServiceApp] {
        switch filter {
        case .all:
            return applications
        case .needsAttention:
            return applications.filter { state(of: $0) != .up }
        case .group(let key):
            return applications.filter { groupKey(for: $0, by: settings.groupBy) == key }
        }
    }

    var groupedApplications: [AppGroup] {
        var groups: [AppGroup] = []
        for app in visibleApplications {
            let key = groupKey(for: app, by: settings.groupBy)
            if let index = groups.firstIndex(where: { $0.key == key }) {
                groups[index].items.append(app)
            } else {
                groups.append(AppGroup(key: key, label: key.uppercased(), items: [app]))
            }
        }
        groups.sort { Self.groupOrder($0.key, $1.key) }
        for index in groups.indices {
            groups[index].items.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        return groups
    }

    func summary(for apps: [ServiceApp]) -> String {
        let failing = apps.filter { state(of: $0) != .up }.count
        return "\(apps.count)" + (failing > 0 ? " · \(failing) failing" : " · all up")
    }

    var needsAttention: [ServiceApp] {
        applications.filter { state(of: $0) != .up }
    }

    var scopeTitle: String {
        switch filter {
        case .all: return "All applications"
        case .needsAttention: return "Needs attention"
        case .group(let key): return key
        }
    }

    var scopeSummary: String {
        let apps = visibleApplications
        let failing = apps.filter { state(of: $0) != .up }.count
        return "\(apps.count) apps · \(apps.count - failing) up · \(failing) failing"
    }

    var menuBarNeedsAttention: [ServiceApp] {
        board.unmutedNeedsAttention { state(of: $0) }
    }

    var menuBarLabel: String {
        board.menuBarLabel { state(of: $0) }
    }

    var menuBarSummary: String {
        board.menuBarSummary { state(of: $0) }
    }

    var hasFailures: Bool { !menuBarNeedsAttention.isEmpty }

    // MARK: - Import / export

    var currentConfig: BeaconConfig {
        BeaconConfig(
            version: BeaconConfig.currentVersion,
            settings: settings,
            tabs: board.tabs,
            selectedTabID: board.selectedTabID,
            implementations: customImplementations)
    }

    func exportConfig(as format: ConfigCodec.Format) throws -> String {
        try ConfigCodec.export(currentConfig, as: format)
    }

    func requiresReplaceConfirmation(target: ImportTarget, mode: ImportMode) -> Bool {
        board.requiresReplaceConfirmation(target: target, mode: mode)
    }

    /// Imports applications from `text` into a single target tab (existing or new),
    /// replacing or merging only that tab and leaving all other tabs untouched.
    @discardableResult
    func importConfig(
        _ text: String, into target: ImportTarget, mode: ImportMode, autoCheck: Bool = true
    ) throws -> TabImportResult {
        let config = try ConfigCodec.import(text)
        var outcome = board.importApplications(config.allApplications, into: target, mode: mode)
        let addedImplementations = TabBoard.referencedImplementations(
            for: outcome.addedApps, from: config.implementations, existing: customImplementations)
        customImplementations.append(contentsOf: addedImplementations)
        outcome.addedImplementations = addedImplementations

        for removedID in outcome.removedAppIDs {
            results[removedID] = nil
            history[removedID] = nil
        }
        filter = .all
        saveNow()

        if autoCheck, !outcome.addedApps.isEmpty {
            let added = outcome.addedApps
            Task {
                await withTaskGroup(of: Void.self) { group in
                    for app in added {
                        group.addTask { await self.check(app) }
                    }
                }
                self.persistRuntime()
            }
        }
        return outcome
    }

    private func apply(_ config: BeaconConfig) {
        board = TabBoard(tabs: config.tabs, selectedTabID: config.selectedTabID)
        filter = .all
        customImplementations = config.implementations.map {
            var implementation = $0
            implementation.isBuiltIn = false
            return implementation
        }
        settings = config.settings
    }

    // MARK: - Persistence

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.saveNow() }
        }
        saveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func saveNow() {
        do {
            try store.save(currentConfig)
        } catch {
            lastError = "Could not save config: \(error.localizedDescription)"
        }
    }

    private func persistRuntime() {
        store.saveHistory(history)
        store.saveResults(results)
    }

    var configFileURL: URL { store.configURL }
}

// MARK: - Disk

/// Reads and writes files under `~/Library/Application Support/Beacon`.
struct ConfigStore {

    let directory: URL

    init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else {
            let base =
                FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            self.directory = base.appendingPathComponent("Beacon", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
    }

    var configURL: URL { directory.appendingPathComponent("config.json") }
    private var historyURL: URL { directory.appendingPathComponent("history.json") }
    private var resultsURL: URL { directory.appendingPathComponent("last-results.json") }

    func load() -> BeaconConfig? {
        guard let data = try? Data(contentsOf: configURL) else { return nil }
        return try? ConfigCodec.decoder().decode(BeaconConfig.self, from: data)
    }

    func save(_ config: BeaconConfig) throws {
        let data = try ConfigCodec.encoder().encode(config)
        try data.write(to: configURL, options: .atomic)
    }

    func loadHistory() -> [UUID: [HistoryPoint]] {
        guard let data = try? Data(contentsOf: historyURL),
            let decoded = try? ConfigCodec.decoder().decode([String: [HistoryPoint]].self, from: data)
        else { return [:] }
        return decoded.reduce(into: [:]) { result, entry in
            if let id = UUID(uuidString: entry.key) { result[id] = entry.value }
        }
    }

    func saveHistory(_ history: [UUID: [HistoryPoint]]) {
        let keyed = history.reduce(into: [String: [HistoryPoint]]()) { $0[$1.key.uuidString] = $1.value }
        guard let data = try? ConfigCodec.encoder().encode(keyed) else { return }
        try? data.write(to: historyURL, options: .atomic)
    }

    func loadResults() -> [UUID: CheckResult] {
        guard let data = try? Data(contentsOf: resultsURL),
            let decoded = try? ConfigCodec.decoder().decode([String: CheckResult].self, from: data)
        else { return [:] }
        return decoded.reduce(into: [:]) { result, entry in
            if let id = UUID(uuidString: entry.key) { result[id] = entry.value }
        }
    }

    func saveResults(_ results: [UUID: CheckResult]) {
        let keyed = results.reduce(into: [String: CheckResult]()) { $0[$1.key.uuidString] = $1.value }
        guard let data = try? ConfigCodec.encoder().encode(keyed) else { return }
        try? data.write(to: resultsURL, options: .atomic)
    }
}
