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

    // MARK: - Tab-targeted import

    @Test("Replace confirmation is required only when replacing a non-empty existing tab")
    func replaceConfirmationRules() {
        let nonEmpty = BoardTab(name: "Portfolio", applications: [makeApp("SiteA")])
        let empty = BoardTab(name: "Empty")
        let board = TabBoard(tabs: [nonEmpty, empty], selectedTabID: nonEmpty.id)

        #expect(board.requiresReplaceConfirmation(target: .existing(nonEmpty.id), mode: .replace))
        #expect(!board.requiresReplaceConfirmation(target: .existing(nonEmpty.id), mode: .merge))
        #expect(!board.requiresReplaceConfirmation(target: .existing(empty.id), mode: .replace))
        #expect(!board.requiresReplaceConfirmation(target: .new("Fresh"), mode: .replace))
        #expect(!board.requiresReplaceConfirmation(target: .existing(UUID()), mode: .replace))
    }

    @Test("Replace modifies only the chosen tab and leaves other tabs untouched")
    func replaceSingleTabLeavesOthersUntouched() {
        let oldProd = makeApp("OldProd")
        let sampleApp = makeApp("Mock", env: "Local")
        let portfolio = BoardTab(name: "Portfolio", applications: [oldProd])
        let samples = BoardTab(name: "Samples", muted: true, applications: [sampleApp])
        var board = TabBoard(tabs: [portfolio, samples], selectedTabID: samples.id)

        let incoming = ServiceApp(id: sampleApp.id, name: "NewProd", baseURL: "https://new.example", environment: "Production")
        let outcome = board.importApplications([incoming], into: .existing(portfolio.id), mode: .replace)

        #expect(outcome.targetTabID == portfolio.id)
        #expect(outcome.removedAppIDs == [oldProd.id])
        #expect(outcome.addedApps.count == 1)
        #expect(outcome.addedApps[0].id != sampleApp.id)
        #expect(outcome.skippedCount == 0)
        #expect(outcome.summary == "Imported 1 app into Portfolio")
        #expect(board.selectedTabID == portfolio.id)
        #expect(board.tabs[0].applications.map(\.name) == ["NewProd"])
        #expect(board.tabs[1].applications == [sampleApp])
        #expect(board.tabs[1].muted)
    }

    @Test("Merge appends non-duplicates, skips duplicates, and leaves other tabs untouched")
    func mergeSingleTabReportsAddedAndSkipped() {
        let existing = makeApp("Checkout")
        let duplicate = ServiceApp(
            id: existing.id, name: "Checkout", baseURL: existing.baseURL, environment: existing.environment)
        let extra = makeApp("Billing")
        let sampleApp = makeApp("Mock", env: "Local")

        let portfolio = BoardTab(name: "Portfolio", applications: [existing])
        let samples = BoardTab(name: "Samples", applications: [sampleApp])
        var board = TabBoard(tabs: [portfolio, samples], selectedTabID: portfolio.id)

        let outcome = board.importApplications([duplicate, extra], into: .existing(portfolio.id), mode: .merge)

        #expect(outcome.addedApps.map(\.name) == ["Billing"])
        #expect(outcome.skippedCount == 1)
        #expect(outcome.removedAppIDs.isEmpty)
        #expect(outcome.summary == "Added 1, skipped 1 in Portfolio")
        #expect(board.tabs[0].applications.map(\.name) == ["Checkout", "Billing"])
        #expect(board.tabs[1].applications == [sampleApp])
    }

    @Test("Importing into a new tab creates it, switches to it, and populates it")
    func importIntoNewTabCreatesAndSwitches() {
        let existing = makeApp("Existing")
        let portfolio = BoardTab(name: "Portfolio", applications: [existing])
        var board = TabBoard(tabs: [portfolio], selectedTabID: portfolio.id)

        let importedA = makeApp("SiteA")
        let importedB = makeApp("SiteB")
        let outcome = board.importApplications([importedA, importedB], into: .new("  Websites  "), mode: .replace)

        #expect(board.tabs.count == 2)
        #expect(board.activeTab.name == "Websites")
        #expect(board.selectedTabID == outcome.targetTabID)
        #expect(board.activeApplications.map(\.name) == ["SiteA", "SiteB"])
        #expect(board.tabs[0].applications == [existing])
        #expect(outcome.summary == "Imported 2 apps into Websites")
    }

    @Test("Referenced custom implementations filter keeps only newly needed custom implementations")
    func referencedImplementationsFilter() {
        var appUsingCustom = makeApp("CustomSvc")
        appUsingCustom.implementationID = "custom.used"
        let used = Implementation(
            id: "custom.used", name: "Used", engine: .json, isBuiltIn: true,
            summary: "", hint: "", defaultVersionPath: "/v", defaultHealthPath: "/h")
        let unused = Implementation(
            id: "custom.unused", name: "Unused", engine: .json, isBuiltIn: false,
            summary: "", hint: "", defaultVersionPath: "/v", defaultHealthPath: "/h")
        let already = Implementation(
            id: "custom.existing", name: "Existing", engine: .json, isBuiltIn: false,
            summary: "", hint: "", defaultVersionPath: "/v", defaultHealthPath: "/h")

        let merged = TabBoard.referencedImplementations(
            for: [appUsingCustom], from: [used, used, unused, already], existing: [already])

        #expect(merged.map(\.id) == ["custom.used"])
        #expect(!merged[0].isBuiltIn)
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

        let prodExport = try ConfigCodec.export(
            BeaconConfig(tabs: [BoardTab(name: "Portfolio", applications: [prodA, prodB])]), as: .json)
        let prodOutcome = try store.importConfig(prodExport, into: .existing(portfolioID), mode: .replace, autoCheck: false)
        #expect(prodOutcome.addedApps.count == 2)

        let mockExport = try ConfigCodec.export(
            BeaconConfig(tabs: [BoardTab(name: "Samples", applications: [mock])]), as: .yaml)
        let samplesOutcome = try store.importConfig(mockExport, into: .new("Samples"), mode: .replace, autoCheck: false)
        let samplesID = samplesOutcome.targetTabID
        store.setMuted(true, for: samplesID)
        store.selectTab(portfolioID)

        // Portfolio is active: sidebar sees only Production and 2 apps.
        #expect(store.applications.count == 2)
        #expect(store.groupKeys == ["Production"])
        #expect(store.menuBarLabel == "0/2")
        #expect(store.menuBarNeedsAttention.count == 2)
        #expect(store.requiresReplaceConfirmation(target: .existing(portfolioID), mode: .replace))

        // Switching to Samples updates sidebar and resets filter.
        store.filter = .group("Production")
        store.selectTab(samplesID)
        #expect(store.filter == .all)
        #expect(store.applications.map(\.name) == ["Mock"])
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

        // Exercise addTab, toggleMuted, deleteTab, and merge import with referenced custom implementation.
        let scratch = reloaded.addTab(name: "Scratch")
        #expect(reloaded.tabs.count == 3)
        reloaded.toggleMuted(scratch.id)
        #expect(reloaded.activeTab.muted)
        reloaded.deleteTab(scratch.id)
        #expect(reloaded.tabs.count == 2)

        var customApp = makeApp("ExtraApp")
        customApp.implementationID = "custom.extra"
        let customImpl = Implementation(
            id: "custom.extra", name: "Extra", engine: .json, isBuiltIn: false,
            summary: "", hint: "", defaultVersionPath: "/v", defaultHealthPath: "/h")
        let unusedImpl = Implementation(
            id: "custom.unused", name: "Unused", engine: .json, isBuiltIn: false,
            summary: "", hint: "", defaultVersionPath: "/v", defaultHealthPath: "/h")
        let extraConfig = BeaconConfig(
            tabs: [BoardTab(name: "Extra", applications: [prodA, customApp])],
            implementations: [customImpl, unusedImpl])
        let mergeOutcome = try reloaded.importConfig(
            try ConfigCodec.export(extraConfig, as: .yaml),
            into: .existing(portfolioID),
            mode: .merge,
            autoCheck: false)
        #expect(mergeOutcome.addedApps.map(\.name) == ["ExtraApp"])
        #expect(mergeOutcome.skippedCount == 1)
        #expect(mergeOutcome.addedImplementations.map(\.id) == ["custom.extra"])
        #expect(reloaded.customImplementations.map(\.id) == ["custom.extra"])
    }
}
