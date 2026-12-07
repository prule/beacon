import Foundation
import Testing

@testable import Beacon

@Suite("JSONPath")
struct JSONPathTests {

    private func json(_ text: String) throws -> Any {
        try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])
    }

    @Test("Parses dotted keys, bracketed keys and indexes")
    func parsesSupportedSyntax() {
        #expect(JSONPath.parse("$.build.version") == [.key("build"), .key("version")])
        #expect(JSONPath.parse("$['status']") == [.key("status")])
        #expect(JSONPath.parse("$[\"a b\"].c") == [.key("a b"), .key("c")])
        #expect(JSONPath.parse("$.git.tags[0]") == [.key("git"), .key("tags"), .index(0)])
        #expect(JSONPath.parse("build.version") == [.key("build"), .key("version")])
        #expect(JSONPath.parse("$") == [])
    }

    @Test(
        "Rejects unsupported or malformed syntax",
        arguments: [
            "", "   ", "$..version", "$.*", "$.a[", "$['a'", "$[x]", "$.", "$.a..b",
        ])
    func rejectsUnsupported(_ expression: String) {
        #expect(JSONPath.parse(expression) == nil)
    }

    @Test("Reads nested values and array elements")
    func readsValues() throws {
        let doc = try json(#"{"build":{"version":"1.4.2"},"git":{"tags":["v9","v8"]},"n":null}"#)
        #expect(JSONPath.string(in: doc, at: "$.build.version") == "1.4.2")
        #expect(JSONPath.string(in: doc, at: "$.git.tags[1]") == "v8")
        #expect(JSONPath.string(in: doc, at: "$.git.tags[5]") == nil)
        #expect(JSONPath.string(in: doc, at: "$.missing") == nil)
        #expect(JSONPath.value(in: doc, at: "$.n") == nil)
    }

    @Test("Renders numbers, booleans and objects for display")
    func describesValues() throws {
        let doc = try json(#"{"i":42,"d":1.5,"t":true,"f":false,"o":{"a":1}}"#)
        #expect(JSONPath.string(in: doc, at: "$.i") == "42")
        #expect(JSONPath.string(in: doc, at: "$.d") == "1.5")
        #expect(JSONPath.string(in: doc, at: "$.t") == "true")
        #expect(JSONPath.string(in: doc, at: "$.f") == "false")
        #expect(JSONPath.string(in: doc, at: "$.o") == #"{"a":1}"#)
    }
}
