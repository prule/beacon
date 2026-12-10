import Foundation
import Testing

@testable import Beacon

@Suite("Refresh intervals")
struct RefreshIntervalTests {

    private let app = ServiceApp(
        name: "Checkout", baseURL: "https://checkout.prod", environment: "Production", team: "Payments",
        group: "Tier 1")

    /// A resolved interval, comparable in `#expect`.
    private struct Resolved: Equatable {
        let minutes: Int
        let source: RefreshSource

        init(_ minutes: Int, _ source: RefreshSource) {
            self.minutes = minutes
            self.source = source
        }
    }

    private func intervalOf(_ app: ServiceApp, _ refresh: RefreshSettings) -> Resolved {
        let resolved = refresh.interval(for: app)
        return Resolved(resolved.minutes, resolved.source)
    }

    // MARK: The most specific refresh interval wins

    @Test("The default is 15 minutes, from the global setting")
    func defaultIsFifteen() {
        #expect(intervalOf(app, RefreshSettings()) == Resolved(15, .global))
    }

    @Test("The service's own interval beats every override")
    func serviceWins() {
        var own = app
        own.refreshMinutes = 2
        let refresh = RefreshSettings(
            minutes: 15, environments: ["Production": 30], teams: ["Payments": 10], groups: ["Tier 1": 5])
        #expect(intervalOf(own, refresh) == Resolved(2, .service))
    }

    @Test("A group override beats team and environment")
    func groupBeatsTeamAndEnvironment() {
        let refresh = RefreshSettings(
            environments: ["Production": 30], teams: ["Payments": 10], groups: ["Tier 1": 5])
        #expect(intervalOf(app, refresh) == Resolved(5, .group("Tier 1")))
    }

    @Test("A team override beats the environment")
    func teamBeatsEnvironment() {
        let refresh = RefreshSettings(environments: ["Production": 30], teams: ["Payments": 10])
        #expect(intervalOf(app, refresh) == Resolved(10, .team("Payments")))
    }

    @Test("An environment override beats the global interval")
    func environmentBeatsGlobal() {
        let refresh = RefreshSettings(minutes: 15, environments: ["Production": 30])
        #expect(intervalOf(app, refresh) == Resolved(30, .environment("Production")))
    }

    @Test("An override for another name does not apply")
    func otherNameDoesNotApply() {
        let refresh = RefreshSettings(minutes: 20, environments: ["Staging": 60], groups: ["Tier 2": 1])
        #expect(intervalOf(app, refresh) == Resolved(20, .global))
    }

    @Test("An empty team or group is no grouping")
    func emptyGroupingDoesNotApply() {
        var ungrouped = app
        ungrouped.team = ""
        ungrouped.group = ""
        let refresh = RefreshSettings(minutes: 15, teams: ["": 1], groups: ["": 2])
        #expect(intervalOf(ungrouped, refresh) == Resolved(15, .global))
    }

    @Test("Zero or less is treated as one minute", arguments: [0, -5])
    func belowOneIsOne(_ minutes: Int) {
        #expect(intervalOf(app, RefreshSettings(minutes: minutes)) == Resolved(1, .global))
        var own = app
        own.refreshMinutes = minutes
        #expect(intervalOf(own, RefreshSettings()) == Resolved(1, .service))
    }

    @Test("Inherited ignores the service's own interval")
    func inheritedSkipsService() {
        var own = app
        own.refreshMinutes = 2
        let inherited = RefreshSettings(teams: ["Payments": 10]).inherited(by: own)
        #expect(inherited.minutes == 10)
        #expect(inherited.source == .team("Payments"))
        #expect(inherited.source.label == "team Payments")
    }

    @Test("Picker choices add a stored value that isn't one of them")
    func choicesIncludeStoredValue() {
        #expect(RefreshSettings.choices(including: nil) == [1, 5, 10, 15, 30, 60])
        #expect(RefreshSettings.choices(including: 15) == [1, 5, 10, 15, 30, 60])
        #expect(RefreshSettings.choices(including: 45) == [1, 5, 10, 15, 30, 45, 60])
    }

    @Test("Setting an override stores it per kind; nil removes it so it inherits again")
    func overridesSetAndClear() {
        var refresh = RefreshSettings()
        refresh.setOverride(5, for: .environment, named: "Production")
        refresh.setOverride(10, for: .team, named: "Payments")
        refresh.setOverride(1, for: .group, named: "Tier 1")
        #expect(refresh.environments == ["Production": 5])
        #expect(refresh.teams == ["Payments": 10])
        #expect(refresh.override(for: .group, named: "Tier 1") == 1)

        refresh.setOverride(nil, for: .group, named: "Tier 1")
        #expect(refresh.groups.isEmpty)
        #expect(refresh.override(for: .group, named: "Tier 1") == nil)
        #expect(refresh.interval(for: app).source == .team("Payments"))
    }

    // MARK: Beacon checks each service on its own at its refresh interval

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func checked(minutesAgo: Double) -> CheckResult {
        CheckResult(checkedAt: now.addingTimeInterval(-minutesAgo * 60), state: .up)
    }

    private func due(results: [UUID: CheckResult], inFlight: Set<UUID> = []) -> [UUID] {
        RefreshSchedule.due(
            apps: [app], results: results, inFlight: inFlight, refresh: RefreshSettings(), now: now
        ).map(\.id)
    }

    @Test("A service checked its interval ago is due")
    func dueAtInterval() {
        #expect(due(results: [app.id: checked(minutesAgo: 15)]) == [app.id])
    }

    @Test("A service not yet due is left alone")
    func notYetDue() {
        #expect(due(results: [app.id: checked(minutesAgo: 14)]).isEmpty)
    }

    @Test("A service never checked is due")
    func neverCheckedIsDue() {
        #expect(due(results: [:]) == [app.id])
    }

    @Test("A service being checked is not due")
    func inFlightIsNotDue() {
        #expect(due(results: [app.id: checked(minutesAgo: 60)], inFlight: [app.id]).isEmpty)
    }

    @Test("Each service is due at its own resolved interval")
    func eachAtItsOwnInterval() {
        let staging = ServiceApp(name: "Ledger", baseURL: "https://ledger.staging", environment: "Staging")
        let refresh = RefreshSettings(minutes: 15, environments: ["Production": 5])
        let results = [app.id: checked(minutesAgo: 6), staging.id: checked(minutesAgo: 6)]
        let dueApps = RefreshSchedule.due(
            apps: [app, staging], results: results, inFlight: [], refresh: refresh, now: now)
        #expect(dueApps.map(\.id) == [app.id])
    }
}
