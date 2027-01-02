import Foundation

/// Performs the HTTP work for one application and turns the responses into a `CheckResult`.
///
/// Adding a new adapter means adding a case to `AdapterEngine` and a branch in
/// `readHealth` / `readVersion`; nothing else in the app needs to change.
struct Prober {

    var timeout: TimeInterval = 5
    var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    func check(_ app: ServiceApp, using implementation: Implementation) async -> CheckResult {
        let started = Date()

        async let healthTask = fetch(app: app, path: app.healthPath)
        async let versionTask = fetch(app: app, path: app.versionPath)
        let health = await healthTask
        let version = await versionTask

        let latency = Int(Date().timeIntervalSince(started) * 1000)

        var result = CheckResult(checkedAt: Date(), state: .unknown, version: nil, latencyMS: latency)
        result.healthExchange = health
        result.versionExchange = version

        // A transport failure on the health endpoint means the service is unreachable.
        if let exchange = health, let error = exchange.error {
            result.state = .down
            result.error = error
            result.latencyMS = nil
            return result
        }
        if health == nil, let exchange = version, let error = exchange.error {
            result.state = .down
            result.error = error
            result.latencyMS = nil
            return result
        }

        let evaluation = readHealth(exchange: health, app: app, implementation: implementation)
        result.state = evaluation.state
        result.components = evaluation.components
        result.error = evaluation.note

        result.version = readVersion(exchange: version, app: app, implementation: implementation)
        return result
    }

    // MARK: - Health

    private func readHealth(
        exchange: RawExchange?,
        app: ServiceApp,
        implementation: Implementation
    ) -> (state: HealthState, components: [HealthComponent], note: String?) {
        guard let exchange else {
            // No health endpoint configured: fall back to whether the version call worked.
            return (.unknown, [], "No health path configured")
        }

        switch implementation.engine {
        case .plainText, .website:
            if exchange.isFailure {
                return (.down, [], "HTTP \(exchange.codeLabel)")
            }
            return (.up, [], nil)

        case .actuator:
            // Actuator answers 503 with a valid body when the service is DOWN, so the
            // body is parsed regardless of the status code.
            guard let json = jsonObject(from: exchange.body) as? [String: Any] else {
                if exchange.isFailure { return (.down, [], "HTTP \(exchange.codeLabel)") }
                return (.unknown, [], "Health response was not Actuator JSON")
            }
            let raw = (json["status"] as? String) ?? "UNKNOWN"
            let state = actuatorState(raw)
            let components = actuatorComponents(json)
            let note = state == .up ? nil : "$.status = \(raw)"
            return (state, components, note)

        case .json:
            let mapping =
                implementation.mappingIsPerApplication
                ? ValueMapping(
                    versionJSONPath: app.versionJSONPath,
                    healthJSONPath: app.healthJSONPath,
                    upValues: Self.splitList(app.upValues.isEmpty ? "UP, ok, healthy" : app.upValues))
                : implementation.mapping

            guard !mapping.healthJSONPath.isEmpty else {
                return exchange.isFailure ? (.down, [], "HTTP \(exchange.codeLabel)") : (.up, [], nil)
            }
            guard let json = jsonObject(from: exchange.body) else {
                if exchange.isFailure { return (.down, [], "HTTP \(exchange.codeLabel)") }
                return (.unknown, [], "Health response was not JSON")
            }
            guard let value = JSONPath.string(in: json, at: mapping.healthJSONPath) else {
                return (.unknown, [], "\(mapping.healthJSONPath) not found")
            }
            let state = classify(value, mapping: mapping)
            let note = state == .up ? nil : "\(mapping.healthJSONPath) = \(value)"
            return (state, [], note)
        }
    }

    private func actuatorState(_ raw: String) -> HealthState {
        switch raw.uppercased() {
        case "UP": return .up
        case "DOWN": return .down
        case "OUT_OF_SERVICE": return .degraded
        default: return .unknown
        }
    }

    /// Flattens the `components` map documented for the Actuator health endpoint.
    private func actuatorComponents(_ json: [String: Any]) -> [HealthComponent] {
        guard let components = json["components"] as? [String: Any] else { return [] }
        return components.keys.sorted().compactMap { name in
            guard let body = components[name] as? [String: Any] else { return nil }
            let state = actuatorState((body["status"] as? String) ?? "UNKNOWN")
            var detail = "—"
            if let details = body["details"] as? [String: Any], !details.isEmpty {
                detail = details.keys.sorted().prefix(2).compactMap { key in
                    guard let value = details[key], let rendered = JSONPath.describe(value) else { return nil }
                    return "\(key) \(rendered)"
                }.joined(separator: " · ")
            } else if let nested = body["components"] as? [String: Any], !nested.isEmpty {
                detail = "\(nested.count) sub-components"
            }
            return HealthComponent(name: name, state: state, detail: detail.isEmpty ? "—" : detail)
        }
    }

    /// Matches a value against the configured UP / DEGRADED / DOWN lists.
    private func classify(_ value: String, mapping: ValueMapping) -> HealthState {
        let needle = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        func matches(_ list: [String]) -> Bool {
            list.contains { $0.trimmingCharacters(in: .whitespaces).lowercased() == needle }
        }
        if matches(mapping.upValues) { return .up }
        if matches(mapping.degradedValues) { return .degraded }
        if matches(mapping.downValues) { return .down }
        // Nothing matched — fall back to the well-known vocabulary.
        switch needle {
        case "up", "ok", "healthy", "green", "true", "pass": return .up
        case "degraded", "warn", "warning", "amber", "partial", "out_of_service": return .degraded
        case "down", "red", "halted", "false", "fail": return .down
        default: return .unknown
        }
    }

    // MARK: - Version

    private func readVersion(
        exchange: RawExchange?,
        app: ServiceApp,
        implementation: Implementation
    ) -> String? {
        guard let exchange, exchange.error == nil else { return nil }

        switch implementation.engine {
        case .plainText:
            guard !exchange.isFailure else { return nil }
            let body = exchange.body.trimmingCharacters(in: .whitespacesAndNewlines)
            return body.isEmpty ? nil : body

        case .website:
            // An SPA can answer 200 with its HTML shell here, which is not JSON and so gives no version.
            guard !exchange.isFailure, let json = jsonObject(from: exchange.body) else { return nil }
            func value(_ path: String) -> String? {
                JSONPath.string(in: json, at: path).flatMap { $0.isEmpty ? nil : $0 }
            }
            let commit = value("$.commit")
            guard let version = value("$.version") else { return commit }
            return commit.map { "\(version) (\($0))" } ?? version

        case .actuator:
            guard let json = jsonObject(from: exchange.body) else { return nil }
            for path in ["$.build.version", "$.git.tags[0]", "$.version", "$.git.build.version"] {
                if let value = JSONPath.string(in: json, at: path), !value.isEmpty { return value }
            }
            return nil

        case .json:
            let path =
                implementation.mappingIsPerApplication
                ? app.versionJSONPath
                : implementation.mapping.versionJSONPath
            guard !path.isEmpty, let json = jsonObject(from: exchange.body) else { return nil }
            let value = JSONPath.string(in: json, at: path)
            return (value?.isEmpty ?? true) ? nil : value
        }
    }

    // MARK: - Transport

    private func fetch(app: ServiceApp, path: String) async -> RawExchange? {
        let trimmed = path.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        guard let url = Self.resolve(base: app.baseURL, path: trimmed) else {
            return RawExchange(url: app.baseURL + trimmed, statusCode: nil, body: "", error: "Invalid URL")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        request.httpMethod = "GET"
        request.setValue("application/json, text/plain;q=0.9, */*;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("Beacon/1.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode
            let body = String(data: data, encoding: .utf8) ?? "<\(data.count) bytes of non-text data>"
            return RawExchange(url: url.absoluteString, statusCode: code, body: body, error: nil)
        } catch {
            return RawExchange(url: url.absoluteString, statusCode: nil, body: "", error: Self.describe(error))
        }
    }

    /// Joins a base URL and a path, tolerating a missing scheme and stray slashes.
    static func resolve(base: String, path: String) -> URL? {
        var base = base.trimmingCharacters(in: .whitespaces)
        guard !base.isEmpty else { return nil }
        if !base.contains("://") { base = "https://" + base }
        while base.hasSuffix("/") { base.removeLast() }
        let suffix = path.hasPrefix("/") ? path : "/" + path
        return URL(string: base + suffix)
    }

    static func splitList(_ csv: String) -> [String] {
        csv.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private func jsonObject(from body: String) -> Any? {
        guard let data = body.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    /// Turns URLSession errors into the short form the design shows on cards.
    private static func describe(_ error: Error) -> String {
        let nsError = error as NSError
        guard nsError.domain == NSURLErrorDomain else { return nsError.localizedDescription }
        switch nsError.code {
        case NSURLErrorCannotConnectToHost: return "connect ECONNREFUSED"
        case NSURLErrorTimedOut: return "timeout"
        case NSURLErrorCannotFindHost: return "DNS lookup failed"
        case NSURLErrorNotConnectedToInternet: return "offline"
        case NSURLErrorNetworkConnectionLost: return "connection lost"
        case NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateUntrusted:
            return "TLS handshake failed"
        default: return nsError.localizedDescription
        }
    }
}
