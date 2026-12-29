import Foundation

/// One submission to the shared feedback Google Form (`docs/rules/rules/app.md`).
struct Feedback: Equatable, Sendable {
    // A constant, valid URL.
    // swift-format-ignore: NeverForceUnwrap
    static let formURL = URL(
        string: "https://docs.google.com/forms/d/e/1FAIpQLSeps5i99iOC_4nUHMjV1UN_5wZwYiBmNUn2GZkFKftdfCaUJw/formResponse")!

    var app: String
    var version: String
    var build: String
    var message: String
    var email: String

    /// The `application/x-www-form-urlencoded` POST body. The entry ids come from the form's pre-filled link.
    var formBody: String {
        [
            ("entry.1110684748", app),
            ("entry.453646121", version),
            ("entry.728029446", build),
            ("entry.1447915239", message),
            ("entry.1551617301", email),
        ]
        .map { "\($0)=\(Self.encode($1))" }
        .joined(separator: "&")
    }

    /// Encodes everything but RFC 3986 unreserved characters, so `+`, `&` and `=` in a message survive.
    static func encode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }

    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
}
