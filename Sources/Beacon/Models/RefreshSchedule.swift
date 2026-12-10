import Foundation

/// Which services Beacon should check on its own now.
enum RefreshSchedule {

    /// How often the store looks for due services; a service is checked at most this long after it falls due.
    static let tick: Duration = .seconds(30)

    /// The services due at `now`: never checked, or last checked at least their interval ago.
    /// A service already being checked is never due.
    static func due(
        apps: [ServiceApp], results: [UUID: CheckResult], inFlight: Set<UUID>,
        refresh: RefreshSettings, now: Date
    ) -> [ServiceApp] {
        apps.filter { app in
            guard !inFlight.contains(app.id) else { return false }
            guard let last = results[app.id]?.checkedAt else { return true }
            let interval = TimeInterval(refresh.interval(for: app).minutes * 60)
            return last.addingTimeInterval(interval) <= now
        }
    }
}
