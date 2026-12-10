import Foundation
import Testing

@testable import Beacon

@Suite("ConfigCodec")
struct ConfigCodecTests {

    private var sample: BeaconConfig {
        var config = BeaconConfig()
        config.settings.layout = .table
        config.settings.groupBy = .team
        config.applications = [
            ServiceApp(
                name: "Checkout", baseURL: "https://checkout.prod", environment: "Production",
                team: "Payments", group: "Core"),
            ServiceApp(
                name: "Ledger: v2", baseURL: "http://127.0.0.1:8099/ledger", environment: "Staging",
                implementationID: Implementation.jsonPath.id, versionPath: "/status",
                healthPath: "/status", versionJSONPath: "$.release.tag",
                healthJSONPath: "$['state']", upValues: "UP, ok"),
        ]
        config.implementations = [
            Implementation(
                id: "custom.a", name: "Legacy # status", engine: .json, isBuiltIn: false,
                summary: "", hint: "", defaultVersionPath: "/v", defaultHealthPath: "/h",
                mapping: ValueMapping(
                    versionJSONPath: "$.v", healthJSONPath: "$.h",
                    upValues: ["GREEN"], downValues: ["RED"]))
        ]
        return config
    }

    @Test("Round-trips through export and import", arguments: ConfigCodec.Format.allCases)
    func roundTrip(_ format: ConfigCodec.Format) throws {
        let original = sample  // computed: each access mints new UUIDs
        let text = try ConfigCodec.export(original, as: format)
        #expect(try ConfigCodec.import(text) == original)
    }

    @Test("Refresh intervals round-trip, whatever the names hold", arguments: ConfigCodec.Format.allCases)
    func refreshRoundTrip(_ format: ConfigCodec.Format) throws {
        var original = sample
        original.settings.refresh = RefreshSettings(
            minutes: 10, environments: ["Production": 5], teams: ["Payments": 30],
            groups: ["Ops: EU": 1, "yes": 60, "2026": 15])
        original.applications[0].refreshMinutes = 2
        let text = try ConfigCodec.export(original, as: format)
        #expect(try ConfigCodec.import(text) == original)
    }

    @Test("A config without refresh settings loads with the defaults")
    func loadsWithoutRefresh() throws {
        let text = """
            {"version": 1,
             "settings": {"layout": "grid", "groupBy": "environment", "notifyOnDown": true, "timeoutSeconds": 5},
             "applications": [{"id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "name": "Checkout",
               "baseURL": "https://checkout.prod", "environment": "Production", "team": "", "group": "",
               "implementationID": "builtin.actuator", "versionPath": "/actuator/info", "healthPath": "/actuator/health",
               "versionJSONPath": "", "healthJSONPath": "", "upValues": ""}],
             "implementations": []}
            """
        let config = try ConfigCodec.import(text)
        #expect(config.settings.refresh == RefreshSettings())
        #expect(config.settings.refresh.minutes == 15)
        #expect(config.applications[0].refreshMinutes == nil)
    }

    @Test("A settings block missing older keys still loads them with their defaults")
    func loadsPartialSettings() throws {
        let config = try ConfigCodec.import(
            #"{"version": 1, "settings": {"refresh": {"minutes": 5}}, "applications": [], "implementations": []}"#)
        #expect(config.settings.layout == .grid)
        #expect(config.settings.timeoutSeconds == 5)
        #expect(config.settings.refresh == RefreshSettings(minutes: 5))
    }

    @Test(
        "Imports the shipped example configs",
        arguments: [
            "beacon-config.json", "beacon-config.yaml", "local-mock-config.yaml", "sample-config.yaml",
        ])
    func importsExamples(_ name: String) throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("examples/\(name)")
        let config = try ConfigCodec.import(String(contentsOf: url, encoding: .utf8))
        #expect(!config.applications.isEmpty)
    }

    @Test("Rejects empty and unparseable input")
    func rejectsBadInput() {
        #expect(throws: ConfigCodec.CodecError.self) { try ConfigCodec.import("   ") }
        #expect(throws: ConfigCodec.CodecError.self) { try ConfigCodec.import("{ not json") }
    }
}
