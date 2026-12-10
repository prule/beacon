import Foundation

/// Reads and writes the Beacon configuration as JSON or YAML.
///
/// YAML support is intentionally narrow: it round-trips the shapes this app emits
/// (nested maps, lists of maps, scalars) so a config can be hand-edited and re-imported.
enum ConfigCodec {

    enum Format: String, CaseIterable {
        case json, yaml

        var fileExtension: String { self == .json ? "json" : "yaml" }
    }

    enum CodecError: LocalizedError {
        case unreadable(String)

        var errorDescription: String? {
            switch self {
            case .unreadable(let detail): return detail
            }
        }
    }

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    // MARK: - Export

    static func export(_ config: BeaconConfig, as format: Format) throws -> String {
        let data = try encoder().encode(config)
        switch format {
        case .json:
            return String(data: data, encoding: .utf8) ?? "{}"
        case .yaml:
            let object = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
            return YAML.emit(object)
        }
    }

    // MARK: - Import

    static func `import`(_ text: String) throws -> BeaconConfig {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw CodecError.unreadable("The file is empty.") }

        if trimmed.hasPrefix("{") {
            guard let data = trimmed.data(using: .utf8) else {
                throw CodecError.unreadable("The file is not valid UTF-8.")
            }
            return try decodeConfig(from: data)
        }

        guard let object = YAML.parse(trimmed) else {
            throw CodecError.unreadable("Could not parse the file as JSON or YAML.")
        }
        let data = try JSONSerialization.data(withJSONObject: object, options: [.fragmentsAllowed])
        return try decodeConfig(from: data)
    }

    private static func decodeConfig(from data: Data) throws -> BeaconConfig {
        do {
            return try decoder().decode(BeaconConfig.self, from: data)
        } catch {
            throw CodecError.unreadable("The file did not match Beacon's config shape — \(error.localizedDescription)")
        }
    }
}

// MARK: - Minimal YAML

enum YAML {

    // MARK: Emit

    static func emit(_ value: Any) -> String {
        var lines: [String] = []
        emit(value, indent: 0, into: &lines)
        return lines.joined(separator: "\n") + "\n"
    }

    private static func emit(_ value: Any, indent: Int, into lines: inout [String]) {
        let pad = String(repeating: "  ", count: indent)

        if let dict = value as? [String: Any] {
            if dict.isEmpty {
                lines.append(pad + "{}")
                return
            }
            for key in dict.keys.sorted() {
                let child = dict[key]!
                // Group, team and environment names are keys too, so quote them like values when needed.
                let shown = scalar(key)
                if isScalar(child) {
                    lines.append("\(pad)\(shown): \(scalar(child))")
                } else if let array = child as? [Any], array.isEmpty {
                    lines.append("\(pad)\(shown): []")
                } else if let map = child as? [String: Any], map.isEmpty {
                    lines.append("\(pad)\(shown): {}")
                } else {
                    lines.append("\(pad)\(shown):")
                    emit(child, indent: indent + 1, into: &lines)
                }
            }
            return
        }

        if let array = value as? [Any] {
            if array.isEmpty {
                lines.append(pad + "[]")
                return
            }
            for element in array {
                if isScalar(element) {
                    lines.append("\(pad)- \(scalar(element))")
                } else {
                    var child: [String] = []
                    emit(element, indent: indent + 1, into: &child)
                    guard let first = child.first else { continue }
                    // Hoist the first line onto the dash.
                    lines.append(pad + "- " + first.trimmingCharacters(in: .whitespaces))
                    lines.append(contentsOf: child.dropFirst())
                }
            }
            return
        }

        lines.append(pad + scalar(value))
    }

    private static func isScalar(_ value: Any) -> Bool {
        !(value is [String: Any]) && !(value is [Any])
    }

    private static func scalar(_ value: Any) -> String {
        if value is NSNull { return "null" }
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return number.boolValue ? "true" : "false" }
            if number.doubleValue == number.doubleValue.rounded(), abs(number.doubleValue) < 1e15 {
                return String(number.intValue)
            }
            return String(number.doubleValue)
        }
        let string = String(describing: value)
        return needsQuoting(string) ? "\"\(escape(string))\"" : string
    }

    private static func needsQuoting(_ string: String) -> Bool {
        if string.isEmpty { return true }
        if ["true", "false", "null", "yes", "no", "on", "off", "~"].contains(string.lowercased()) { return true }
        if Double(string) != nil { return true }
        let first = string.first!
        if "-?:,[]{}#&*!|>'\"%@`".contains(first) { return true }
        if string.contains(": ") || string.contains(" #") { return true }
        if string.hasSuffix(":") || string.contains("\n") || string.contains("\"") { return true }
        if string.hasPrefix(" ") || string.hasSuffix(" ") { return true }
        return false
    }

    private static func escape(_ string: String) -> String {
        string.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
    }

    // MARK: Parse

    private struct Line {
        var indent: Int
        var text: String
    }

    static func parse(_ text: String) -> Any? {
        var lines: [Line] = []
        for raw in text.components(separatedBy: .newlines) {
            let stripped = stripComment(raw)
            if stripped.trimmingCharacters(in: .whitespaces).isEmpty { continue }
            if stripped.trimmingCharacters(in: .whitespaces) == "---" { continue }
            let indent = stripped.prefix { $0 == " " }.count
            lines.append(Line(indent: indent, text: stripped.trimmingCharacters(in: .whitespaces)))
        }
        guard !lines.isEmpty else { return nil }
        var index = 0
        return parseBlock(lines, &index, indent: lines[0].indent)
    }

    private static func parseBlock(_ lines: [Line], _ index: inout Int, indent: Int) -> Any {
        if index < lines.count, lines[index].text.hasPrefix("- ") || lines[index].text == "-" {
            return parseSequence(lines, &index, indent: indent)
        }
        return parseMapping(lines, &index, indent: indent)
    }

    private static func parseMapping(_ lines: [Line], _ index: inout Int, indent: Int) -> [String: Any] {
        var result: [String: Any] = [:]
        while index < lines.count {
            let line = lines[index]
            if line.indent < indent { break }
            if line.indent > indent {
                index += 1
                continue
            }  // stray deeper line
            guard let split = splitKey(line.text) else {
                index += 1
                continue
            }
            index += 1

            if split.value.isEmpty {
                if index < lines.count, lines[index].indent > indent {
                    result[split.key] = parseBlock(lines, &index, indent: lines[index].indent)
                } else if index < lines.count, lines[index].indent == indent,
                    lines[index].text.hasPrefix("- ")
                {
                    // A sequence indented at the same level as its key.
                    result[split.key] = parseSequence(lines, &index, indent: indent)
                } else {
                    result[split.key] = NSNull()
                }
            } else {
                result[split.key] = parseScalar(split.value)
            }
        }
        return result
    }

    private static func parseSequence(_ lines: [Line], _ index: inout Int, indent: Int) -> [Any] {
        var result: [Any] = []
        while index < lines.count {
            let line = lines[index]
            if line.indent != indent || !(line.text.hasPrefix("- ") || line.text == "-") { break }
            let inline = line.text == "-" ? "" : String(line.text.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            index += 1

            if inline.isEmpty {
                if index < lines.count, lines[index].indent > indent {
                    result.append(parseBlock(lines, &index, indent: lines[index].indent))
                } else {
                    result.append(NSNull())
                }
                continue
            }

            if let split = splitKey(inline) {
                // `- key: value` starts a mapping whose remaining keys are indented deeper.
                var map: [String: Any] = [:]
                map[split.key] = split.value.isEmpty ? NSNull() : parseScalar(split.value)
                if split.value.isEmpty, index < lines.count, lines[index].indent > indent + 2 {
                    map[split.key] = parseBlock(lines, &index, indent: lines[index].indent)
                }
                if index < lines.count, lines[index].indent > indent {
                    let nested = parseMapping(lines, &index, indent: lines[index].indent)
                    for (key, value) in nested { map[key] = value }
                }
                result.append(map)
            } else {
                result.append(parseScalar(inline))
            }
        }
        return result
    }

    /// Splits `key: value`, ignoring colons inside quotes. Returns nil when the line is not a mapping entry.
    private static func splitKey(_ text: String) -> (key: String, value: String)? {
        var quote: Character?
        var index = text.startIndex
        while index < text.endIndex {
            let char = text[index]
            if let open = quote {
                if char == open { quote = nil }
            } else if char == "\"" || char == "'" {
                quote = char
            } else if char == ":" {
                let after = text.index(after: index)
                if after == text.endIndex || text[after] == " " {
                    let key = String(text[text.startIndex..<index]).trimmingCharacters(in: .whitespaces)
                    let value = String(text[after...]).trimmingCharacters(in: .whitespaces)
                    return (unquote(key), value)
                }
            }
            index = text.index(after: index)
        }
        return nil
    }

    private static func parseScalar(_ raw: String) -> Any {
        let text = raw.trimmingCharacters(in: .whitespaces)
        if text == "[]" { return [Any]() }
        if text == "{}" { return [String: Any]() }
        if text.hasPrefix("[") && text.hasSuffix("]") {
            let inner = String(text.dropFirst().dropLast())
            if inner.trimmingCharacters(in: .whitespaces).isEmpty { return [Any]() }
            return inner.split(separator: ",").map { parseScalar(String($0)) }
        }
        if text.hasPrefix("\"") || text.hasPrefix("'") { return unquote(text) }
        switch text.lowercased() {
        case "true", "yes": return true
        case "false", "no": return false
        case "null", "~": return NSNull()
        default: break
        }
        if let int = Int(text) { return int }
        if let double = Double(text) { return double }
        return text
    }

    private static func unquote(_ text: String) -> String {
        guard let first = text.first, first == "\"" || first == "'", text.count >= 2, text.last == first else {
            return text
        }
        let inner = String(text.dropFirst().dropLast())
        guard first == "\"" else { return inner }
        return inner.replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\\"", with: "\"")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }

    private static func stripComment(_ line: String) -> String {
        var quote: Character?
        var index = line.startIndex
        var previousWasSpace = true
        while index < line.endIndex {
            let char = line[index]
            if let open = quote {
                if char == open { quote = nil }
            } else if char == "\"" || char == "'" {
                quote = char
            } else if char == "#" && previousWasSpace {
                return String(line[line.startIndex..<index])
            }
            previousWasSpace = (char == " ")
            index = line.index(after: index)
        }
        return line
    }
}
