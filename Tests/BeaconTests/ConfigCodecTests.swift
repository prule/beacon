import Foundation
import Testing

@testable import Beacon

@Suite("ConfigCodec")
struct ConfigCodecTests {

    private var sample: BeaconConfig {
        var config = BeaconConfig()
        config.settings.layout = .table
        config.settings.groupBy = .team
        let portfolio = BoardTab(
            name: "Portfolio",
            muted: false,
            applications: [
                ServiceApp(
                    name: "Checkout", baseURL: "https://checkout.prod", environment: "Production",
                    team: "Payments", group: "Core"),
                ServiceApp(
                    name: "Ledger: v2", baseURL: "http://127.0.0.1:8099/ledger", environment: "Staging",
                    implementationID: Implementation.jsonPath.id, versionPath: "/status",
                    healthPath: "/status", versionJSONPath: "$.release.tag",
                    healthJSONPath: "$['state']", upValues: "UP, ok"),
            ])
        let samples = BoardTab(
            name: "Samples",
            muted: true,
            applications: [
                ServiceApp(name: "Local Mock", baseURL: "http://127.0.0.1:8099/search", environment: "Local")
            ])
        config.tabs = [portfolio, samples]
        config.selectedTabID = samples.id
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
        original.tabs[0].applications[0].refreshMinutes = 2
        let text = try ConfigCodec.export(original, as: format)
        #expect(try ConfigCodec.import(text) == original)
    }

    @Test("A v1 config without tabs or refresh settings loads into a Default tab without data loss")
    func loadsV1WithoutTabsOrRefresh() throws {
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
        #expect(config.version == BeaconConfig.currentVersion)
        #expect(config.tabs.count == 1)
        #expect(config.tabs[0].name == BoardTab.defaultName)
        #expect(!config.tabs[0].muted)
        #expect(config.settings.refresh == RefreshSettings())
        #expect(config.settings.refresh.minutes == 15)
        #expect(config.tabs[0].applications.count == 1)
        #expect(config.tabs[0].applications[0].name == "Checkout")
        #expect(config.tabs[0].applications[0].refreshMinutes == nil)
    }

    @Test("A settings block missing older keys still loads them with their defaults")
    func loadsPartialSettings() throws {
        let config = try ConfigCodec.import(
            #"{"version": 1, "settings": {"refresh": {"minutes": 5}}, "applications": [], "implementations": []}"#)
        #expect(config.settings.layout == .grid)
        #expect(config.settings.timeoutSeconds == 5)
        #expect(config.settings.refresh == RefreshSettings(minutes: 5))
        #expect(config.tabs.count == 1)
        #expect(config.tabs[0].applications.isEmpty)
    }

    @Test(
        "Imports the shipped v1 example configs into a Default tab",
        arguments: [
            "beacon-config.json", "beacon-config.yaml", "local-mock-config.yaml", "sample-config.yaml",
        ])
    func importsExamples(_ name: String) throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("examples/\(name)")
        let config = try ConfigCodec.import(String(contentsOf: url, encoding: .utf8))
        #expect(config.tabs.count == 1)
        #expect(config.tabs[0].name == BoardTab.defaultName)
        #expect(!config.allApplications.isEmpty)
    }

    @Test("Minimal v2 tab objects and empty tabs arrays load with safe defaults")
    func loadsMinimalV2Tabs() throws {
        let minimal = try ConfigCodec.import(#"{"version": 2, "tabs": [{"name": "Minimal"}]}"#)
        #expect(minimal.tabs.count == 1)
        #expect(minimal.tabs[0].name == "Minimal")
        #expect(!minimal.tabs[0].muted)
        #expect(minimal.tabs[0].applications.isEmpty)

        let empty = try ConfigCodec.import(#"{"version": 2, "tabs": []}"#)
        #expect(empty.tabs.count == 1)
        #expect(empty.tabs[0].name == BoardTab.defaultName)
    }

    @Test("Rejects empty and unparseable input")
    func rejectsBadInput() {
        #expect(throws: ConfigCodec.CodecError.self) { try ConfigCodec.import("   ") }
        #expect(throws: ConfigCodec.CodecError.self) { try ConfigCodec.import("{ not json") }
    }
}
