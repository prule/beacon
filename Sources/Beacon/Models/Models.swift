import Foundation

// MARK: - Health

/// The overall state Beacon renders for an application.
enum HealthState: String, Codable, CaseIterable {
    case up = "UP"
    case degraded = "DEGRADED"
    case down = "DOWN"
    case unknown = "UNKNOWN"

    var isHealthy: Bool { self == .up }
    var label: String { rawValue }
}

/// One sub-component reported by an adapter (Actuator rolls these up under `components`).
struct HealthComponent: Codable, Hashable, Identifiable {
    var name: String
    var state: HealthState
    var detail: String

    var id: String { name }
}

/// A single HTTP exchange, kept verbatim so the detail sheet can show it.
struct RawExchange: Codable, Hashable {
    var url: String
    var statusCode: Int?
    var body: String
    var error: String?

    var codeLabel: String {
        if let error, !error.isEmpty { return error }
        if let statusCode { return String(statusCode) }
        return "—"
    }

    var isFailure: Bool {
        if error != nil { return true }
        guard let statusCode else { return true }
        return !(200..<300).contains(statusCode)
    }
}

/// The result of probing one application once.
struct CheckResult: Codable, Hashable {
    var checkedAt: Date
    var state: HealthState
    var version: String?
    var components: [HealthComponent] = []
    var latencyMS: Int?
    var error: String?
    var healthExchange: RawExchange?
    var versionExchange: RawExchange?
}

/// A trimmed-down history point. Full results are not retained forever.
struct HistoryPoint: Codable, Hashable, Identifiable {
    var at: Date
    var state: HealthState
    var latencyMS: Int?

    var id: Date { at }
}

// MARK: - Implementations (adapters)

/// The probing engine behind an implementation. New engines can be added here and
/// they immediately become selectable when adding an application.
enum AdapterEngine: String, Codable, CaseIterable {
    /// Spring Boot Actuator: documented `/actuator/health` + `/actuator/info` contract.
    case actuator
    /// Body is the value itself; HTTP status is the health.
    case plainText
    /// Static site or SPA: HTTP status is the health, `/version.json` holds the release and commit.
    case website
    /// Arbitrary JSON, read through JSONPath expressions.
    case json
}

/// How a value is located in a response.
struct ValueMapping: Codable, Hashable {
    var versionJSONPath: String = ""
    var healthJSONPath: String = ""
    var upValues: [String] = []
    var degradedValues: [String] = []
    var downValues: [String] = []

    static let empty = ValueMapping()
}

/// A named way of reading a version / health payload. Built-ins ship with the app;
/// custom ones are defined in-app and persist with the config.
struct Implementation: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var engine: AdapterEngine
    var isBuiltIn: Bool
    var summary: String
    /// Short note shown next to the ENDPOINTS heading in the add sheet.
    var hint: String
    var defaultVersionPath: String
    var defaultHealthPath: String
    /// Fixed mapping. Empty for built-ins that ask for the mapping per application.
    var mapping: ValueMapping = .empty
    /// True when each application using this implementation supplies its own JSONPaths.
    var mappingIsPerApplication: Bool = false
    var createdAt: Date?

    var tag: String { isBuiltIn ? "BUILT-IN" : "CUSTOM" }

    /// The two lines shown in the Implementations sheet.
    var mappingRows: [(label: String, value: String)] {
        switch engine {
        case .actuator:
            return [
                ("VERSION", "$.build.version → falls back to $.git.tags[0]"),
                ("HEALTH", "$.status  ·  UP / OUT_OF_SERVICE / DOWN / UNKNOWN"),
            ]
        case .plainText:
            return [
                ("VERSION", "response body, trimmed"),
                ("HEALTH", "2xx → UP  ·  anything else → DOWN"),
            ]
        case .website:
            return [
                ("VERSION", "$.version ($.commit), or whichever is present"),
                ("HEALTH", "2xx → UP  ·  anything else → DOWN"),
            ]
        case .json where mappingIsPerApplication:
            return [
                ("VERSION", "per-app JSONPath"),
                ("HEALTH", "per-app JSONPath + UP value list"),
            ]
        case .json:
            var health = mapping.healthJSONPath.isEmpty ? "HTTP status" : mapping.healthJSONPath
            if !mapping.upValues.isEmpty { health += "  ·  UP: " + mapping.upValues.joined(separator: ", ") }
            if !mapping.degradedValues.isEmpty { health += "  ·  DEGRADED: " + mapping.degradedValues.joined(separator: ", ") }
            if !mapping.downValues.isEmpty { health += "  ·  DOWN: " + mapping.downValues.joined(separator: ", ") }
            return [
                ("VERSION", mapping.versionJSONPath.isEmpty ? "—" : mapping.versionJSONPath),
                ("HEALTH", health),
            ]
        }
    }

    /// What the "RESOLVES TO" block shows when no per-app override is present.
    var reads: (version: String, health: String) {
        switch engine {
        case .actuator: return ("$.build.version", "$.status")
        case .plainText: return ("body", "HTTP status")
        case .website: return ("$.version ($.commit)", "HTTP status")
        case .json:
            return (
                mapping.versionJSONPath.isEmpty ? "$.build.version" : mapping.versionJSONPath,
                mapping.healthJSONPath.isEmpty ? "$.status" : mapping.healthJSONPath
            )
        }
    }

    /// Which extra endpoint fields the add-application form should show.
    var formFields: [AdapterFormField] {
        var fields: [AdapterFormField] = [
            .init(key: .versionPath, label: "Version path", hint: "optional", mono: true, span: 1)
        ]
        if engine == .json && mappingIsPerApplication {
            fields.append(.init(key: .versionJSONPath, label: "Version JSONPath", hint: "", mono: true, span: 1))
            fields.append(.init(key: .healthPath, label: "Health path", hint: "optional", mono: true, span: 1))
            fields.append(.init(key: .healthJSONPath, label: "Health JSONPath", hint: "", mono: true, span: 1))
            fields.append(.init(key: .upValues, label: "Treat as UP", hint: "comma separated", mono: true, span: 2))
        } else {
            fields.append(.init(key: .healthPath, label: "Health path", hint: "optional", mono: true, span: 1))
        }
        return fields
    }

    // MARK: Built-ins

    static let actuator = Implementation(
        id: "builtin.actuator",
        name: "Spring Boot Actuator",
        engine: .actuator,
        isBuiltIn: true,
        summary: "Reads the documented Actuator payload — status plus rolled-up components.",
        hint: "no JSONPath needed",
        defaultVersionPath: "/actuator/info",
        defaultHealthPath: "/actuator/health"
    )

    static let plainText = Implementation(
        id: "builtin.plain",
        name: "Plain text",
        engine: .plainText,
        isBuiltIn: true,
        summary: "The response body is the value itself. Any 2xx counts as UP.",
        hint: "body used verbatim",
        defaultVersionPath: "/version",
        defaultHealthPath: "/health"
    )

    static let website = Implementation(
        id: "builtin.website",
        name: "Website",
        engine: .website,
        isBuiltIn: true,
        summary: "Any 2xx from the site counts as UP. The release and commit come from /version.json.",
        hint: "no JSONPath needed",
        defaultVersionPath: "/version.json",
        defaultHealthPath: "/"
    )

    static let jsonPath = Implementation(
        id: "builtin.json",
        name: "JSON + JSONPath",
        engine: .json,
        isBuiltIn: true,
        summary: "Any JSON response, mapped field by field.",
        hint: "JSONPath required per value",
        defaultVersionPath: "/info",
        defaultHealthPath: "/health",
        mapping: ValueMapping(
            versionJSONPath: "$.build.version",
            healthJSONPath: "$.status",
            upValues: ["UP", "ok", "healthy"]),
        mappingIsPerApplication: true
    )

    static let builtIns: [Implementation] = [.actuator, .plainText, .website, .jsonPath]
}

/// The endpoint fields an implementation can ask for.
enum AdapterFieldKey: String, Codable {
    case versionPath, healthPath, versionJSONPath, healthJSONPath, upValues
}

struct AdapterFormField: Identifiable, Hashable {
    var key: AdapterFieldKey
    var label: String
    var hint: String
    var mono: Bool
    var span: Int

    var id: String { key.rawValue }
}

// MARK: - Applications

/// A configured application on the dashboard.
struct ServiceApp: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var name: String = ""
    var baseURL: String = ""
    var environment: String = "Production"
    var team: String = ""
    /// Optional user-defined grouping, independent of environment and team.
    var group: String = ""
    var implementationID: String = Implementation.actuator.id
    var versionPath: String = "/actuator/info"
    var healthPath: String = "/actuator/health"
    /// Per-application overrides, used by the built-in JSON + JSONPath implementation.
    var versionJSONPath: String = ""
    var healthJSONPath: String = ""
    var upValues: String = ""
    /// The service's own refresh interval in minutes; nil inherits from its group, team, environment or the global setting.
    var refreshMinutes: Int?

    /// `checkout.prod.internal` from `https://checkout.prod.internal`.
    var host: String {
        guard let url = URL(string: baseURL), let host = url.host else {
            return baseURL.replacingOccurrences(of: "https://", with: "")
                .replacingOccurrences(of: "http://", with: "")
        }
        if let port = url.port { return "\(host):\(port)" }
        return host
    }

    func value(for key: AdapterFieldKey) -> String {
        switch key {
        case .versionPath: return versionPath
        case .healthPath: return healthPath
        case .versionJSONPath: return versionJSONPath
        case .healthJSONPath: return healthJSONPath
        case .upValues: return upValues
        }
    }

    mutating func setValue(_ value: String, for key: AdapterFieldKey) {
        switch key {
        case .versionPath: versionPath = value
        case .healthPath: healthPath = value
        case .versionJSONPath: versionJSONPath = value
        case .healthJSONPath: healthJSONPath = value
        case .upValues: upValues = value
        }
    }
}

// MARK: - View settings

enum LayoutMode: String, Codable { case grid, table }

enum GroupBy: String, Codable, CaseIterable {
    case environment, team, group

    var heading: String {
        switch self {
        case .environment: return "ENVIRONMENTS"
        case .team: return "TEAMS"
        case .group: return "GROUPS"
        }
    }

    var next: GroupBy {
        switch self {
        case .environment: return .team
        case .team: return .group
        case .group: return .environment
        }
    }
}

enum SidebarFilter: Hashable {
    case all
    case needsAttention
    case group(String)
}

struct Settings: Codable, Hashable {
    var layout: LayoutMode = .grid
    var groupBy: GroupBy = .environment
    var notifyOnDown: Bool = true
    /// Seconds before a probe is abandoned.
    var timeoutSeconds: Double = 5
    var refresh = RefreshSettings()

    init() {}

    /// Every key is optional, so a config written before a setting existed still loads with its default.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Settings()
        layout = try container.decodeIfPresent(LayoutMode.self, forKey: .layout) ?? defaults.layout
        groupBy = try container.decodeIfPresent(GroupBy.self, forKey: .groupBy) ?? defaults.groupBy
        notifyOnDown = try container.decodeIfPresent(Bool.self, forKey: .notifyOnDown) ?? defaults.notifyOnDown
        timeoutSeconds = try container.decodeIfPresent(Double.self, forKey: .timeoutSeconds) ?? defaults.timeoutSeconds
        refresh = try container.decodeIfPresent(RefreshSettings.self, forKey: .refresh) ?? defaults.refresh
    }
}

// MARK: - Refresh intervals

/// Where a service's refresh interval comes from, most specific first.
enum RefreshSource: Hashable {
    case service
    case group(String)
    case team(String)
    case environment(String)
    case global

    /// `team Payments`, `global setting`.
    var label: String {
        switch self {
        case .service: return "this service"
        case .group(let name): return "group \(name)"
        case .team(let name): return "team \(name)"
        case .environment(let name): return "environment \(name)"
        case .global: return "global setting"
        }
    }
}

/// How often Beacon checks services on its own: a global interval and overrides per environment, team and group.
struct RefreshSettings: Codable, Hashable {
    static let defaultMinutes = 15
    /// What the pickers offer, in minutes; a stored value outside these is offered too.
    static let choices = [1, 5, 10, 15, 30, 60]

    var minutes: Int = RefreshSettings.defaultMinutes
    var environments: [String: Int] = [:]
    var teams: [String: Int] = [:]
    var groups: [String: Int] = [:]

    init(
        minutes: Int = RefreshSettings.defaultMinutes, environments: [String: Int] = [:],
        teams: [String: Int] = [:], groups: [String: Int] = [:]
    ) {
        self.minutes = minutes
        self.environments = environments
        self.teams = teams
        self.groups = groups
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        minutes = try container.decodeIfPresent(Int.self, forKey: .minutes) ?? RefreshSettings.defaultMinutes
        environments = try container.decodeIfPresent([String: Int].self, forKey: .environments) ?? [:]
        teams = try container.decodeIfPresent([String: Int].self, forKey: .teams) ?? [:]
        groups = try container.decodeIfPresent([String: Int].self, forKey: .groups) ?? [:]
    }

    /// The service's interval and its source: its own, then its group's, team's and environment's override,
    /// then the global interval. An empty team or group is no grouping. Never below 1 minute.
    func interval(for app: ServiceApp) -> (minutes: Int, source: RefreshSource) {
        let (minutes, source) = resolved(for: app)
        return (max(1, minutes), source)
    }

    /// The interval the service would inherit if it set none of its own.
    func inherited(by app: ServiceApp) -> (minutes: Int, source: RefreshSource) {
        var inheriting = app
        inheriting.refreshMinutes = nil
        return interval(for: inheriting)
    }

    private func resolved(for app: ServiceApp) -> (Int, RefreshSource) {
        if let own = app.refreshMinutes { return (own, .service) }
        if !app.group.isEmpty, let value = groups[app.group] { return (value, .group(app.group)) }
        if !app.team.isEmpty, let value = teams[app.team] { return (value, .team(app.team)) }
        if !app.environment.isEmpty, let value = environments[app.environment] {
            return (value, .environment(app.environment))
        }
        return (minutes, .global)
    }

    /// The override for the environment, team or group named `name`; nil when it inherits.
    func override(for kind: GroupBy, named name: String) -> Int? {
        switch kind {
        case .environment: return environments[name]
        case .team: return teams[name]
        case .group: return groups[name]
        }
    }

    /// Sets the override for `name`; nil removes it, so it inherits again.
    mutating func setOverride(_ minutes: Int?, for kind: GroupBy, named name: String) {
        switch kind {
        case .environment: environments[name] = minutes
        case .team: teams[name] = minutes
        case .group: groups[name] = minutes
        }
    }

    /// The picker choices, with `current` added when it isn't one of them.
    static func choices(including current: Int?) -> [Int] {
        guard let current, !choices.contains(current) else { return choices }
        return (choices + [current]).sorted()
    }
}

// MARK: - Tabs

/// A named board of applications. Muting a tab hides its applications from the menu bar
/// count, failure indicator, popover and down notifications.
struct BoardTab: Codable, Hashable, Identifiable {
    static let defaultName = "Default"

    var id: UUID = UUID()
    var name: String
    var muted: Bool = false
    var applications: [ServiceApp] = []

    init(id: UUID = UUID(), name: String, muted: Bool = false, applications: [ServiceApp] = []) {
        self.id = id
        self.name = name
        self.muted = muted
        self.applications = applications
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        muted = try container.decodeIfPresent(Bool.self, forKey: .muted) ?? false
        applications = try container.decodeIfPresent([ServiceApp].self, forKey: .applications) ?? []
    }
}

// MARK: - Persisted document

/// The whole configuration, as written to disk and as exported to JSON / YAML.
struct BeaconConfig: Codable, Hashable {
    static let currentVersion = 2

    var version: Int = BeaconConfig.currentVersion
    var settings: Settings = Settings()
    var tabs: [BoardTab] = [BoardTab(name: BoardTab.defaultName)]
    var selectedTabID: UUID?
    /// Custom implementations only — built-ins ship with the app.
    var implementations: [Implementation] = []

    /// Every application across all tabs, in tab order.
    var allApplications: [ServiceApp] { tabs.flatMap(\.applications) }

    init(
        version: Int = BeaconConfig.currentVersion,
        settings: Settings = Settings(),
        tabs: [BoardTab] = [BoardTab(name: BoardTab.defaultName)],
        selectedTabID: UUID? = nil,
        implementations: [Implementation] = []
    ) {
        self.version = version
        self.settings = settings
        self.tabs = tabs.isEmpty ? [BoardTab(name: BoardTab.defaultName)] : tabs
        self.selectedTabID = selectedTabID
        self.implementations = implementations
    }

    private enum CodingKeys: String, CodingKey {
        case version
        case settings
        case tabs
        case selectedTabID
        case applications
        case implementations
    }

    /// Decodes both v2 configs (`tabs`) and legacy v1 configs (flat `applications` list).
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        settings = try container.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
        implementations = try container.decodeIfPresent([Implementation].self, forKey: .implementations) ?? []

        if let decodedTabs = try container.decodeIfPresent([BoardTab].self, forKey: .tabs) {
            version = try container.decodeIfPresent(Int.self, forKey: .version) ?? Self.currentVersion
            tabs = decodedTabs.isEmpty ? [BoardTab(name: BoardTab.defaultName)] : decodedTabs
            selectedTabID = try container.decodeIfPresent(UUID.self, forKey: .selectedTabID)
        } else {
            let legacyApps = try container.decodeIfPresent([ServiceApp].self, forKey: .applications) ?? []
            version = Self.currentVersion
            tabs = [BoardTab(name: BoardTab.defaultName, applications: legacyApps)]
            selectedTabID = nil
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(version, forKey: .version)
        try container.encode(settings, forKey: .settings)
        try container.encode(tabs, forKey: .tabs)
        try container.encodeIfPresent(selectedTabID, forKey: .selectedTabID)
        try container.encode(implementations, forKey: .implementations)
    }
}
