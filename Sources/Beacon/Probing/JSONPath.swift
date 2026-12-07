import Foundation

/// A deliberately small JSONPath reader — enough for the shapes health and version
/// endpoints actually return.
///
/// Supported: `$`, `.key`, `['key with spaces']`, `[0]`, and chains of those
/// (`$.build.version`, `$.git.tags[0]`, `$['status']`). Filters, wildcards,
/// recursive descent and slices are not supported.
enum JSONPath {

    enum Segment: Equatable {
        case key(String)
        case index(Int)
    }

    /// Parses an expression into segments. Returns nil when the syntax is not supported.
    static func parse(_ expression: String) -> [Segment]? {
        var path = expression.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return nil }
        if path.hasPrefix("$") { path.removeFirst() }

        var segments: [Segment] = []
        let chars = Array(path)
        var i = 0

        while i < chars.count {
            switch chars[i] {
            case ".":
                i += 1
                // `..` (recursive descent) is not supported.
                if i < chars.count, chars[i] == "." { return nil }
                var name = ""
                while i < chars.count, chars[i] != ".", chars[i] != "[" {
                    name.append(chars[i])
                    i += 1
                }
                guard !name.isEmpty else { return nil }
                if name == "*" { return nil }
                segments.append(.key(name))

            case "[":
                i += 1
                guard i < chars.count else { return nil }
                if chars[i] == "'" || chars[i] == "\"" {
                    let quote = chars[i]
                    i += 1
                    var name = ""
                    while i < chars.count, chars[i] != quote {
                        name.append(chars[i])
                        i += 1
                    }
                    guard i < chars.count else { return nil }
                    i += 1  // closing quote
                    guard i < chars.count, chars[i] == "]" else { return nil }
                    i += 1
                    segments.append(.key(name))
                } else {
                    var digits = ""
                    while i < chars.count, chars[i] != "]" {
                        digits.append(chars[i])
                        i += 1
                    }
                    guard i < chars.count, let index = Int(digits.trimmingCharacters(in: .whitespaces)) else { return nil }
                    i += 1  // closing bracket
                    segments.append(.index(index))
                }

            default:
                // A bare leading key, e.g. `build.version`.
                var name = ""
                while i < chars.count, chars[i] != ".", chars[i] != "[" {
                    name.append(chars[i])
                    i += 1
                }
                guard !name.isEmpty else { return nil }
                segments.append(.key(name))
            }
        }
        return segments
    }

    /// Evaluates the expression against parsed JSON, returning the raw value.
    static func value(in json: Any, at expression: String) -> Any? {
        guard let segments = parse(expression) else { return nil }
        var current: Any? = json
        for segment in segments {
            guard let node = current else { return nil }
            switch segment {
            case .key(let name):
                guard let dict = node as? [String: Any], let next = dict[name] else { return nil }
                current = next
            case .index(let index):
                guard let array = node as? [Any], array.indices.contains(index) else { return nil }
                current = array[index]
            }
        }
        if current is NSNull { return nil }
        return current
    }

    /// Evaluates and renders the result as a display string.
    static func string(in json: Any, at expression: String) -> String? {
        guard let value = value(in: json, at: expression) else { return nil }
        return describe(value)
    }

    static func describe(_ value: Any) -> String? {
        switch value {
        case let string as String:
            return string
        case let number as NSNumber:
            // Bools arrive as NSNumber; render them as true/false.
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return number.boolValue ? "true" : "false" }
            if number.doubleValue == number.doubleValue.rounded(), abs(number.doubleValue) < 1e15 {
                return String(number.intValue)
            }
            return String(describing: number.doubleValue)
        case is NSNull:
            return nil
        default:
            guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed]) else { return nil }
            return String(data: data, encoding: .utf8)
        }
    }
}
