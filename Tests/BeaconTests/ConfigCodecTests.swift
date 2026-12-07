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
