import Foundation
import Testing

@testable import Beacon

@Suite("TabBoard")
struct TabBoardTests {

    private func makeApp(_ name: String, env: String = "Production", url: String? = nil) -> ServiceApp {
        ServiceApp(name: name, baseURL: url ?? "https://\(name.lowercased()).example", environment: env)
    }

    // MARK: - Invariants & creation

    @Test("Initialises with a single unmuted Default tab when given an empty list")
    func initialisesDefaultTab() {
        let board = TabBoard(tabs: [], selectedTabID: UUID())
        #expect(board.tabs.count == 1)
        #expect(board.activeTab.name == BoardTab.defaultName)
        #expect(!board.activeTab.muted)
        #expect(board.selectedTabID == board.tabs[0].id)
        #expect(!board.canDeleteTab)
    }

    @Test("Creating a tab adds it unmuted and selects it")
    func createTabSelectsIt() {
        var board = TabBoard()
        let created = board.addTab(name: "  Portfolio  ")
        #expect(board.tabs.count == 2)
        #expect(created.name == "Portfolio")
        #expect(!created.muted)
        #expect(created.applications.isEmpty)
        #expect(board.selectedTabID == created.id)
        #expect(board.canDeleteTab)
    }

    @Test("Creating a tab with a blank name falls back to a numbered name")
    func createTabBlankNameFallback() {
        var board = TabBoard()
        let created = board.addTab(name: "   ")
        #expect(created.name == "Tab 2")
    }

    // MARK: - Rename & switch

    @Test("Renaming a tab preserves its id, applications and muted state")
    func renameTabPreservesContents() {
        let app = makeApp("Checkout")
        var board = TabBoard(tabs: [BoardTab(name: "Default", muted: true, applications: [app])])
        let id = board.tabs[0].id

        let renamed = board.renameTab(id: id, to: "  Samples ")
        #expect(renamed)
        #expect(board.tabs[0].id == id)
        #expect(board.tabs[0].name == "Samples")
        #expect(board.tabs[0].muted)
        #expect(board.tabs[0].applications == [app])
    }

    @Test("Renaming to a blank string or unknown id is rejected")
    func renameTabRejectsBlankAndUnknown() {
        var board = TabBoard()
        let id = board.tabs[0].id
        let blankRenamed = board.renameTab(id: id, to: "   ")
        #expect(!blankRenamed)
        #expect(board.tabs[0].name == BoardTab.defaultName)
        let unknownRenamed = board.renameTab(id: UUID(), to: "Other")
        #expect(!unknownRenamed)
    }

    @Test("Switching tabs changes the active tab and active applications")
    func switchTabsScopesApplications() {
        let prodApp = makeApp("API")
        let mockApp = makeApp("Mock", env: "Local")
        let portfolio = BoardTab(name: "Portfolio", applications: [prodApp])
        let samples = BoardTab(name: "Samples", applications: [mockApp])
        var board = TabBoard(tabs: [portfolio, samples], selectedTabID: portfolio.id)

        #expect(board.activeApplications == [prodApp])
        let switched = board.selectTab(id: samples.id)
        #expect(switched)
        #expect(board.activeTab.id == samples.id)
        #expect(board.activeApplications == [mockApp])
        let unknownSwitched = board.selectTab(id: UUID())
        #expect(!unknownSwitched)
    }

    // MARK: - Delete

    @Test("Deleting the active tab removes its apps and selects an adjacent tab")
    func deleteActiveTabSelectsAdjacent() {
        let firstApp = makeApp("First")
        let secondApp = makeApp("Second")
        let first = BoardTab(name: "Portfolio", applications: [firstApp])
        let second = BoardTab(name: "Samples", applications: [secondApp])
        var board = TabBoard(tabs: [first, second], selectedTabID: second.id)

        let removed = board.deleteTab(id: second.id)
        #expect(removed == [secondApp.id])
        #expect(board.tabs.map(\.id) == [first.id])
        #expect(board.selectedTabID == first.id)
    }

    @Test("Deleting the last remaining tab is refused")
    func deleteLastTabRefused() {
        let app = makeApp("Only")
        var board = TabBoard(tabs: [BoardTab(name: "Default", applications: [app])])
        let removed = board.deleteTab(id: board.tabs[0].id)
        #expect(removed.isEmpty)
        #expect(board.tabs.count == 1)
        #expect(board.activeApplications == [app])
    }

    // MARK: - Muting, menu bar & notifications

    @Test("Muting a tab excludes its applications from menu bar counts, failures and down notifications")
    func muteExcludesFromMenuBarAndNotifications() {
        let up1 = makeApp("SiteA")
        let up2 = makeApp("SiteB")
        let downMock = makeApp("MockDown", env: "Local")
        let portfolio = BoardTab(name: "Portfolio", muted: false, applications: [up1, up2])
        let samples = BoardTab(name: "Samples", muted: true, applications: [downMock])
        var board = TabBoard(tabs: [portfolio, samples], selectedTabID: samples.id)

        let states: [UUID: HealthState] = [up1.id: .up, up2.id: .up, downMock.id: .down]
        let stateOf: (ServiceApp) -> HealthState = { states[$0.id] ?? .unknown }

        // While muted: menu bar sees only Portfolio (2/2, 0 failing); Samples stays visible when selected.
        #expect(board.activeApplications == [downMock])
        #expect(board.menuBarLabel(stateOf: stateOf) == "2/2")
        #expect(board.menuBarSummary(stateOf: stateOf) == "2 apps · 2 up · 0 failing")
        #expect(board.unmutedNeedsAttention(stateOf: stateOf).isEmpty)
        #expect(!board.shouldNotifyDown(appID: downMock.id, notifyOnDown: true, newState: .down, previousState: .up))
        #expect(board.shouldNotifyDown(appID: up1.id, notifyOnDown: true, newState: .down, previousState: .up))
        #expect(!board.shouldNotifyDown(appID: up1.id, notifyOnDown: true, newState: .down, previousState: .down))
        #expect(!board.shouldNotifyDown(appID: up1.id, notifyOnDown: false, newState: .down, previousState: .up))

        // After unmuting: Samples rejoins menu bar and notifications.
        board.toggleMuted(id: samples.id)
        #expect(!board.isMuted(appID: downMock.id))
        #expect(board.menuBarLabel(stateOf: stateOf) == "2/3")
        #expect(board.menuBarSummary(stateOf: stateOf) == "3 apps · 2 up · 1 failing")
        #expect(board.unmutedNeedsAttention(stateOf: stateOf) == [downMock])
        #expect(board.shouldNotifyDown(appID: downMock.id, notifyOnDown: true, newState: .down, previousState: .up))
    }

    // MARK: - Application mutations & merge

    @Test("Application mutations operate on the active tab or locate the app across tabs")
    func applicationMutationsAcrossTabs() {
        var app = makeApp("Checkout")
        app.implementationID = "custom.legacy"
        var board = TabBoard(tabs: [BoardTab(name: "Portfolio")])
        board.addApplication(app)
        #expect(board.application(id: app.id) == app)

        var updated = app
        updated.name = "Checkout v2"
        board.updateApplication(updated)
        #expect(board.application(id: app.id)?.name == "Checkout v2")

        board.resetImplementation(from: "custom.legacy", to: Implementation.actuator.id)
        #expect(board.application(id: app.id)?.implementationID == Implementation.actuator.id)

        board.deleteApplication(id: app.id)
        #expect(board.application(id: app.id) == nil)
    }

    @Test("Merging tabs combines matching tab names without duplicates and appends new tabs")
    func mergeTabsDeduplicatesAndAppends() {
        let existing = makeApp("Checkout")
        let duplicate = ServiceApp(
            id: existing.id, name: "Checkout", baseURL: existing.baseURL, environment: existing.environment)
        let extra = makeApp("Billing")
        let mock = makeApp("Mock", env: "Local")

        var board = TabBoard(tabs: [BoardTab(name: "Portfolio", applications: [existing])])
        board.merge(tabs: [
            BoardTab(name: "portfolio", applications: [duplicate, extra]),
            BoardTab(name: "Samples", muted: true, applications: [mock]),
        ])

        #expect(board.tabs.count == 2)
        #expect(board.tabs[0].applications.map(\.name) == ["Checkout", "Billing"])
        #expect(board.tabs[1].name == "Samples")
        #expect(board.tabs[1].muted)
        #expect(board.tabs[1].applications.map(\.name) == ["Mock"])
    }

    // MARK: - AppStore integration & persistence

    @Test("AppStore scopes sidebar to active tab, excludes muted tabs from menu bar, and persists across restarts")
    @MainActor
    func storeScopingAndPersistence() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("beacon-tabs-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = AppStore(loadFromDisk: false, directory: dir)
        store.renameTab(store.selectedTabID, to: "Portfolio")
        let portfolioID = store.selectedTabID

        let prodA = makeApp("SiteA", env: "Production")
        let prodB = makeApp("SiteB", env: "Production")
        let mock = makeApp("Mock", env: "Local")

        let v2Config = BeaconConfig(
            tabs: [
                BoardTab(id: portfolioID, name: "Portfolio", muted: false, applications: [prodA, prodB]),
                BoardTab(name: "Samples", muted: true, applications: [mock]),
            ],
            selectedTabID: portfolioID)
        let exported = try ConfigCodec.export(v2Config, as: .json)
        try store.importConfig(exported, merge: false)

        // Portfolio is active: sidebar sees only Production and 2 apps.
        #expect(store.applications.count == 2)
        #expect(store.groupKeys == ["Production"])
        #expect(store.menuBarLabel == "0/2")
        #expect(store.menuBarNeedsAttention.count == 2)

        // Switching to Samples updates sidebar and resets filter.
        store.filter = .group("Production")
        let samplesID = store.tabs[1].id
        store.selectTab(samplesID)
        #expect(store.filter == .all)
        #expect(store.applications == [mock])
        #expect(store.groupKeys == ["Local"])
        // Menu bar still excludes muted Samples tab.
        #expect(store.menuBarLabel == "0/2")
        #expect(store.hasFailures)

        // Mute Portfolio too -> menu bar has 0 unmuted apps and no failures.
        store.setMuted(true, for: portfolioID)
        #expect(store.menuBarLabel == "0/0")
        #expect(!store.hasFailures)
        store.saveNow()

        // Reload into a fresh AppStore instance from the same directory.
        let reloaded = AppStore(loadFromDisk: true, directory: dir)
        #expect(reloaded.tabs.map(\.name) == ["Portfolio", "Samples"])
        #expect(reloaded.tabs.map(\.muted) == [true, true])
        #expect(reloaded.selectedTabID == samplesID)
        #expect(reloaded.applications.map(\.name) == ["Mock"])
        #expect(reloaded.activeTab.id == samplesID)
        #expect(reloaded.canDeleteTab)
        #expect(reloaded.application(id: prodA.id)?.name == "SiteA")
        #expect(reloaded.menuBarSummary == "0 apps · 0 up · 0 failing")

        // Exercise addTab, toggleMuted, deleteTab and merge import on AppStore.
        let scratch = reloaded.addTab(name: "Scratch")
        #expect(reloaded.tabs.count == 3)
        reloaded.toggleMuted(scratch.id)
        #expect(reloaded.activeTab.muted)
        reloaded.deleteTab(scratch.id)
        #expect(reloaded.tabs.count == 2)

        let extraConfig = BeaconConfig(tabs: [BoardTab(name: "Extra", applications: [makeApp("ExtraApp")])])
        try reloaded.importConfig(try ConfigCodec.export(extraConfig, as: .yaml), merge: true)
        #expect(reloaded.tabs.map(\.name) == ["Portfolio", "Samples", "Extra"])
    }
}
