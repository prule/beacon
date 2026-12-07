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

    static let builtIns: [Implementation] = [.actuator, .plainText, .jsonPath]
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
}

// MARK: - Persisted document

/// The whole configuration, as written to disk and as exported to JSON / YAML.
struct BeaconConfig: Codable, Hashable {
    var version: Int = 1
    var settings: Settings = Settings()
    var applications: [ServiceApp] = []
    /// Custom implementations only — built-ins ship with the app.
    var implementations: [Implementation] = []
}
