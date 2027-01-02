import Foundation
import Testing

@testable import Beacon

/// Serves canned responses to `Prober` without a network. Each test uses its
/// own host, so suites can run in parallel without sharing stubs.
final class StubProtocol: URLProtocol {

    struct Reply {
        var status: Int = 200
        var body: String = ""
        var error: URLError.Code?
    }

    private static let lock = NSLock()
    // A URLProtocol is created by URLSession, so the stub's replies must be static. Every read and
    // write takes `lock`, which the compiler can't see: hence nonisolated(unsafe), in a test only.
    nonisolated(unsafe) private static var replies: [String: Reply] = [:]

    static func stub(_ url: String, _ reply: Reply) {
        lock.lock()
        defer { lock.unlock() }
        replies[url] = reply
    }

    private static func reply(for url: URL) -> Reply? {
        lock.lock()
        defer { lock.unlock() }
        return replies[url.absoluteString]
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, let reply = Self.reply(for: url) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
            return
        }
        if let code = reply.error {
            client?.urlProtocol(self, didFailWithError: URLError(code))
            return
        }
        // Fails only for a malformed URL, and this one was already requested.
        // swift-format-ignore: NeverForceUnwrap
        let response = HTTPURLResponse(url: url, statusCode: reply.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@Suite("Prober")
struct ProberTests {

    private let base = "https://\(UUID().uuidString.lowercased()).test"

    private var prober: Prober {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubProtocol.self]
        return Prober(timeout: 2, session: URLSession(configuration: config))
    }

    private func app(
        _ implementation: Implementation,
        health: String = "/health", version: String = "/version",
        configure: (inout ServiceApp) -> Void = { _ in }
    ) -> ServiceApp {
        var app = ServiceApp(
            name: "svc", baseURL: base, implementationID: implementation.id,
            versionPath: version, healthPath: health)
        configure(&app)
        return app
    }

    // MARK: - Actuator

    @Test("Actuator UP reads status, components and build version")
    func actuatorUp() async {
        StubProtocol.stub(
            base + "/health",
            .init(
                body: """
                    {"status":"UP","components":{"db":{"status":"UP","details":{"database":"PostgreSQL"}},
                     "disk":{"status":"OUT_OF_SERVICE"}}}
                    """))
        StubProtocol.stub(base + "/version", .init(body: #"{"build":{"version":"3.2.1"}}"#))

        let result = await prober.check(app(.actuator), using: .actuator)

        #expect(result.state == .up)
        #expect(result.version == "3.2.1")
        #expect(result.error == nil)
        #expect(result.components.map(\.name) == ["db", "disk"])
        #expect(result.components[0].detail == "database PostgreSQL")
        #expect(result.components[1].state == .degraded)
    }

    @Test("Actuator DOWN with a 503 body is read, not treated as unreachable")
    func actuatorDownBody() async {
        StubProtocol.stub(base + "/health", .init(status: 503, body: #"{"status":"DOWN"}"#))
        StubProtocol.stub(base + "/version", .init(body: #"{"git":{"tags":["v7"]}}"#))

        let result = await prober.check(app(.actuator), using: .actuator)

        #expect(result.state == .down)
        #expect(result.error == "$.status = DOWN")
        #expect(result.version == "v7")
    }

    @Test("Actuator non-JSON 500 is DOWN")
    func actuatorNonJSONFailure() async {
        StubProtocol.stub(base + "/health", .init(status: 500, body: "oops"))

        let result = await prober.check(app(.actuator, version: ""), using: .actuator)

        #expect(result.state == .down)
        #expect(result.error == "HTTP 500")
    }

    // MARK: - Plain text

    @Test("Plain text: 2xx is UP and the trimmed body is the version")
    func plainTextUp() async {
        StubProtocol.stub(base + "/health", .init(body: "fine"))
        StubProtocol.stub(base + "/version", .init(body: "  1.0.0\n"))

        let result = await prober.check(app(.plainText), using: .plainText)

        #expect(result.state == .up)
        #expect(result.version == "1.0.0")
    }

    @Test("Plain text: non-2xx is DOWN and the version is not read from an error page")
    func plainTextDown() async {
        StubProtocol.stub(base + "/health", .init(status: 502, body: "bad gateway"))
        StubProtocol.stub(base + "/version", .init(status: 404, body: "not found"))

        let result = await prober.check(app(.plainText), using: .plainText)

        #expect(result.state == .down)
        #expect(result.error == "HTTP 502")
        #expect(result.version == nil)
    }

    // MARK: - Website

    private var website: ServiceApp {
        app(.website, health: Implementation.website.defaultHealthPath, version: Implementation.website.defaultVersionPath)
    }

    @Test("Website is a built-in that defaults to / and /version.json and asks for no JSONPath")
    func websiteDefaults() {
        #expect(Implementation.builtIns.contains(.website))
        #expect(Implementation.website.defaultHealthPath == "/")
        #expect(Implementation.website.defaultVersionPath == "/version.json")
        #expect(Implementation.website.formFields.map(\.key) == [.versionPath, .healthPath])
    }

    @Test("Website tells the user which keys and status it reads")
    func websiteDescription() {
        let website = Implementation.website
        #expect(
            website.mappingRows.map(\.value) == [
                "$.version ($.commit), or whichever is present", "2xx → UP  ·  anything else → DOWN",
            ])
        #expect(website.reads.version == "$.version ($.commit)")
        #expect(website.reads.health == "HTTP status")
    }

    @Test(
        "Website: 2xx is UP and the version shows the release, the commit, or both",
        arguments: [
            (#"{"version":"1.2.3","commit":"abc1234","builtAt":"2027-01-01T00:00:00Z"}"#, "1.2.3 (abc1234)"),
            (#"{"version":"1.2.3"}"#, "1.2.3"),
            (#"{"version":"1.2.3","commit":""}"#, "1.2.3"),
            (#"{"commit":"abc1234"}"#, "abc1234"),
            (#"{"version":"","commit":"abc1234"}"#, "abc1234"),
        ])
    func websiteVersion(body: String, expected: String) async {
        StubProtocol.stub(base + "/", .init(body: "<html></html>"))
        StubProtocol.stub(base + "/version.json", .init(body: body))

        let result = await prober.check(website, using: .website)

        #expect(result.state == .up)
        #expect(result.version == expected)
    }

    @Test(
        "Website: a missing, invalid or failing /version.json leaves it UP with no version",
        arguments: [
            StubProtocol.Reply(status: 404, body: "not found"),
            StubProtocol.Reply(status: 404, body: #"{"version":"error page"}"#),
            StubProtocol.Reply(body: "<html>SPA shell</html>"),
            StubProtocol.Reply(body: "{}"),
            StubProtocol.Reply(error: .timedOut),
        ])
    func websiteWithoutVersion(reply: StubProtocol.Reply) async {
        StubProtocol.stub(base + "/", .init(body: "<html></html>"))
        StubProtocol.stub(base + "/version.json", reply)

        let result = await prober.check(website, using: .website)

        #expect(result.state == .up)
        #expect(result.error == nil)
        #expect(result.version == nil)
    }

    @Test("Website: non-2xx on / is DOWN")
    func websiteDown() async {
        StubProtocol.stub(base + "/", .init(status: 503, body: "unavailable"))

        let result = await prober.check(website, using: .website)

        #expect(result.state == .down)
        #expect(result.error == "HTTP 503")
    }

    @Test("Website: a network error on / is DOWN even when /version.json answers")
    func websiteUnreachable() async {
        StubProtocol.stub(base + "/", .init(error: .cannotConnectToHost))
        StubProtocol.stub(base + "/version.json", .init(body: #"{"version":"1.2.3"}"#))

        let result = await prober.check(website, using: .website)

        #expect(result.state == .down)
        #expect(result.error == "connect ECONNREFUSED")
    }

    // MARK: - JSON + JSONPath

    @Test("Per-application JSONPath mapping reads health and version")
    func jsonPerApplication() async {
        StubProtocol.stub(base + "/status", .init(body: #"{"state":{"overall":"healthy"},"release":{"tag":"r42"}}"#))

        let svc = app(.jsonPath, health: "/status", version: "/status") {
            $0.healthJSONPath = "$.state.overall"
            $0.versionJSONPath = "$.release.tag"
            $0.upValues = "UP, ok, healthy"
        }
        let result = await prober.check(svc, using: .jsonPath)

        #expect(result.state == .up)
        #expect(result.version == "r42")
    }

    @Test("Custom implementation classifies values with its UP / DEGRADED / DOWN lists")
    func customMapping() async {
        let custom = Implementation(
            id: "custom.x", name: "X", engine: .json, isBuiltIn: false, summary: "", hint: "",
            defaultVersionPath: "/v", defaultHealthPath: "/h",
            mapping: ValueMapping(
                versionJSONPath: "$.v", healthJSONPath: "$.h",
                upValues: ["GREEN"], degradedValues: ["AMBERISH"], downValues: ["BROKEN"]))
        StubProtocol.stub(base + "/h", .init(body: #"{"h":"amberish"}"#))
        StubProtocol.stub(base + "/v", .init(body: #"{"v":"9"}"#))

        let result = await prober.check(app(custom, health: "/h", version: "/v"), using: custom)

        #expect(result.state == .degraded)
        #expect(result.error == "$.h = amberish")
        #expect(result.version == "9")
    }

    @Test("A JSONPath that matches nothing gives UNKNOWN with a note")
    func jsonPathMissing() async {
        StubProtocol.stub(base + "/health", .init(body: #"{"other":1}"#))

        let svc = app(.jsonPath, version: "") { $0.healthJSONPath = "$.status" }
        let result = await prober.check(svc, using: .jsonPath)

        #expect(result.state == .unknown)
        #expect(result.error == "$.status not found")
    }

    // MARK: - Unreachable

    @Test("A transport failure on the health endpoint is DOWN with a short reason")
    func unreachable() async {
        StubProtocol.stub(base + "/health", .init(error: .cannotConnectToHost))

        let result = await prober.check(app(.actuator, version: ""), using: .actuator)

        #expect(result.state == .down)
        #expect(result.error == "connect ECONNREFUSED")
        #expect(result.latencyMS == nil)
    }

    @Test("With no health path, a failing version call marks the service DOWN")
    func unreachableVersionOnly() async {
        StubProtocol.stub(base + "/version", .init(error: .timedOut))

        let result = await prober.check(app(.plainText, health: ""), using: .plainText)

        #expect(result.state == .down)
        #expect(result.error == "timeout")
    }

    // MARK: - Helpers

    @Test("resolve joins base and path, adding a scheme and trimming slashes")
    func resolve() {
        #expect(Prober.resolve(base: "example.com/", path: "health")?.absoluteString == "https://example.com/health")
        #expect(Prober.resolve(base: "http://h:8080//", path: "/x")?.absoluteString == "http://h:8080/x")
        #expect(Prober.resolve(base: "  ", path: "/x") == nil)
    }

    @Test("splitList trims entries and drops blanks")
    func splitList() {
        #expect(Prober.splitList(" UP, ok ,, healthy ") == ["UP", "ok", "healthy"])
    }
}
