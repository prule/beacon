import AppKit
import SwiftUI

/// Colours, type and small shared primitives, taken from the design bundle.
enum Theme {

    // MARK: Palette

    static let canvas = Color(hex: 0x232529)
    static let panel = Color.white
    static let chrome = Color(hex: 0xf6f7f8)
    static let border = Color(hex: 0xdde0e4)
    static let borderStrong = Color(hex: 0xc3c8ce)
    static let hairline = Color(hex: 0xedeef1)
    static let hairlineSoft = Color(hex: 0xf2f3f5)

    static let ink = Color(hex: 0x16171a)
    static let ink2 = Color(hex: 0x34373c)
    static let ink3 = Color(hex: 0x4b4f56)
    static let muted = Color(hex: 0x6c7178)
    static let faint = Color(hex: 0x969ca5)

    static let accent = Color(hex: 0xee4d2d)
    static let accentDeep = Color(hex: 0xa92c15)
    static let accentWash = Color(hex: 0xfff6f3)
    static let accentTagBG = Color(hex: 0xffe7dd)

    static let downCardBorder = Color(hex: 0xf3b7b0)
    static let downRowBG = Color(hex: 0xfef7f6)

    // MARK: Status tones

    struct Tone {
        let fg: Color
        let bg: Color
        let dot: Color
    }

    static func tone(_ state: HealthState) -> Tone {
        switch state {
        case .up:
            return Tone(fg: Color(hex: 0x0f7540), bg: Color(hex: 0xd8f2e2), dot: Color(hex: 0x17914f))
        case .degraded:
            return Tone(fg: Color(hex: 0xb98105), bg: Color(hex: 0xfbedcb), dot: Color(hex: 0xe0a106))
        case .down:
            return Tone(fg: Color(hex: 0xb42318), bg: Color(hex: 0xfbe0dd), dot: Color(hex: 0xd92d20))
        case .unknown:
            return Tone(fg: Color(hex: 0x4b4f56), bg: Color(hex: 0xedeef1), dot: Color(hex: 0x969ca5))
        }
    }

    // MARK: Type
    //
    // The design uses Archivo / Archivo Expanded / IBM Plex Mono. Those are used when
    // installed and otherwise fall back to the system faces, which keeps metrics close.

    private static let hasArchivo = NSFont(name: "Archivo", size: 12) != nil
    private static let hasArchivoExpanded = NSFont(name: "Archivo Expanded", size: 12) != nil
    private static let hasPlexMono = NSFont(name: "IBM Plex Mono", size: 12) != nil

    static func ui(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        hasArchivo ? .custom("Archivo", size: size).weight(weight) : .system(size: size, weight: weight)
    }

    /// The display face used for headings ("Beacon", sheet titles).
    static func display(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        if hasArchivoExpanded { return .custom("Archivo Expanded", size: size).weight(weight) }
        if hasArchivo { return .custom("Archivo", size: size).weight(weight) }
        return .system(size: size, weight: weight).width(.expanded)
    }

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        hasPlexMono
            ? .custom("IBM Plex Mono", size: size).weight(weight)
            : .system(size: size, weight: weight, design: .monospaced)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xff) / 255,
            green: Double((hex >> 8) & 0xff) / 255,
            blue: Double(hex & 0xff) / 255,
            opacity: 1)
    }
}

// MARK: - Shared primitives

/// The 9px all-caps section label used everywhere in the design.
struct SectionLabel: View {
    let text: String
    var size: CGFloat = 9
    var color: Color = Theme.faint

    var body: some View {
        Text(text)
            .font(Theme.ui(size, .bold))
            .tracking(size * 0.12)
            .foregroundStyle(color)
    }
}

/// The square status dot.
struct StatusDot: View {
    let state: HealthState
    var size: CGFloat = 8

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(Theme.tone(state).dot)
            .frame(width: size, height: size)
    }
}

/// The pill showing UP / DEGRADED / DOWN.
struct StatusBadge: View {
    let state: HealthState
    var compact: Bool = true

    var body: some View {
        let tone = Theme.tone(state)
        HStack(spacing: 6) {
            StatusDot(state: state, size: compact ? 8 : 8)
            Text(state.label)
                .font(Theme.mono(compact ? 10 : 11, .semibold))
                .tracking((compact ? 10 : 11) * 0.06)
                .foregroundStyle(tone.fg)
        }
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, compact ? 3 : 4)
        .background(Capsule().fill(tone.bg))
        .fixedSize()
    }
}

/// BUILT-IN / CUSTOM tag.
struct ImplementationTag: View {
    let tag: String

    var body: some View {
        let custom = tag == "CUSTOM"
        Text(tag)
            .font(Theme.mono(9, .semibold))
            .tracking(0.72)
            .foregroundStyle(custom ? Theme.accentDeep : Theme.muted)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(custom ? Theme.accentTagBG : Theme.hairline))
            .fixedSize()
    }
}

// MARK: - Buttons

/// White button with a grey border — the app's default action.
struct SecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 30
    var horizontalPadding: CGFloat = 12
    var fontSize: CGFloat = 13

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.ui(fontSize, .semibold))
            .foregroundStyle(Theme.ink2)
            .padding(.horizontal, horizontalPadding)
            .frame(height: height)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.borderStrong, lineWidth: 1))
            .brightness(configuration.isPressed ? -0.06 : 0)
            .contentShape(Rectangle())
    }
}

/// Filled accent button — the primary action.
struct PrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 30
    var horizontalPadding: CGFloat = 13
    var fontSize: CGFloat = 13
    var fill: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.ui(fontSize, .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, horizontalPadding)
            .frame(height: height)
            .background(RoundedRectangle(cornerRadius: 8).fill(fill))
            .brightness(configuration.isPressed ? -0.06 : 0)
            .contentShape(Rectangle())
    }
}

/// The two-up segmented control (Grid/Table, Health/Version).
struct Segmented<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(value: Value, label: String)]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.value) { option in
                let active = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(Theme.ui(12, .semibold))
                        .foregroundStyle(active ? Theme.ink : Theme.muted)
                        .padding(.horizontal, 13)
                        .frame(height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(active ? Theme.panel : .clear)
                                .shadow(color: active ? Color.black.opacity(0.12) : .clear, radius: 1, y: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.hairline))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border, lineWidth: 1))
    }
}

/// Labelled text field used across the add / implementation forms.
struct FormField: View {
    let label: String
    var hint: String = ""
    var placeholder: String = ""
    var mono: Bool = false
    @Binding var text: String

    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(label)
                    .font(Theme.ui(11, .semibold))
                    .foregroundStyle(Theme.ink2)
                if !hint.isEmpty {
                    Text(hint)
                        .font(Theme.ui(10))
                        .foregroundStyle(Theme.faint)
                }
            }
            TextField(
                "", text: $text,
                prompt: Text(placeholder)
                    .font(mono ? Theme.mono(12) : Theme.ui(12))
                    .foregroundColor(Theme.faint)
            )
            .textFieldStyle(.plain)
            .font(mono ? Theme.mono(12) : Theme.ui(12))
            .foregroundStyle(Theme.ink)
            .focused($focused)
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(focused ? Theme.accent : Theme.borderStrong, lineWidth: 1))
        }
    }
}

/// A monospaced, selectable block that scrolls in both directions and stays left-aligned.
///
/// The `minWidth` is what pins it: inside a horizontally scrollable container, content
/// narrower than the viewport would otherwise be centred.
struct CodeBlock: View {
    let text: String
    var lineSpacing: CGFloat = 4

    @State private var viewportWidth: CGFloat = 0

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            Text(text)
                .font(Theme.mono(11))
                .lineSpacing(lineSpacing)
                .foregroundStyle(Theme.ink2)
                .textSelection(.enabled)
                .fixedSize(horizontal: true, vertical: true)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(minWidth: viewportWidth, alignment: .leading)
        }
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { viewportWidth = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, new in viewportWidth = new }
            }
        )
    }
}

// MARK: - Formatting

enum Relative {
    /// "12s ago", "1m ago", "3h ago".
    static func ago(_ date: Date?) -> String {
        guard let date else { return "never" }
        let seconds = Int(max(0, Date().timeIntervalSince(date)))
        switch seconds {
        case 0..<60: return "\(seconds)s ago"
        case 60..<3600: return "\(seconds / 60)m ago"
        case 3600..<86_400: return "\(seconds / 3600)h ago"
        default: return "\(seconds / 86_400)d ago"
        }
    }
}
