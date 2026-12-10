import SwiftUI

/// Per-service detail: stats, check history, configuration, health components and
/// the raw responses the last check produced.
struct DetailSheet: View {
    @EnvironmentObject private var store: AppStore
    let app: ServiceApp
    let onEdit: () -> Void
    let onClose: () -> Void

    private enum RawTab: Hashable { case health, version }
    @State private var rawTab: RawTab = .health

    private var result: CheckResult? { store.result(for: app) }
    private var state: HealthState { result?.state ?? .unknown }
    private var implementation: Implementation { store.implementation(for: app) }

    var body: some View {
        SheetCard(width: 760) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(app.name)
                        .font(Theme.display(17))
                        .foregroundStyle(Theme.ink)
                    HStack(spacing: 8) {
                        Text(scopeLine)
                            .font(Theme.mono(11, .semibold))
                            .tracking(0.66)
                            .foregroundStyle(Theme.muted)
                        Text(app.host)
                            .font(Theme.mono(11))
                            .foregroundStyle(Theme.faint)
                    }
                }
                Spacer(minLength: 8)
                HStack(spacing: 8) {
                    if store.inFlight.contains(app.id) {
                        ProgressView().controlSize(.small).scaleEffect(0.7)
                    } else {
                        StatusBadge(state: state, compact: false)
                    }
                    Button("Check now") { Task { await store.check(app) } }
                        .buttonStyle(SecondaryButtonStyle(height: 28, horizontalPadding: 11, fontSize: 12))
                    Button("Edit", action: onEdit)
                        .buttonStyle(SecondaryButtonStyle(height: 28, horizontalPadding: 11, fontSize: 12))
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 16)
        } content: {
            VStack(alignment: .leading, spacing: 20) {
                stats
                checkHistory
                configuration
                if let components = result?.components, !components.isEmpty {
                    healthComponents(components)
                }
                rawResponse
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 24)
        } footer: {
            HStack {
                Text(footNote)
                    .font(Theme.mono(11))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("Done", action: onClose)
                    .buttonStyle(SecondaryButtonStyle(horizontalPadding: 16, fontSize: 12))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
        }
    }

    private var scopeLine: String {
        var parts = [app.environment.uppercased()]
        if !app.team.isEmpty { parts.append(app.team.uppercased()) }
        if !app.group.isEmpty { parts.append(app.group.uppercased()) }
        return parts.joined(separator: " · ")
    }

    private var footNote: String {
        if let error = result?.error, !error.isEmpty { return error }
        let interval = store.settings.refresh.interval(for: app)
        let every = "every \(interval.minutes) min · \(interval.source.label)"
        guard let result else { return "Not checked yet · \(every)" }
        return "Last checked \(Relative.ago(result.checkedAt)) · \(every)"
    }

    // MARK: - Sections

    private var stats: some View {
        HStack(spacing: 12) {
            statCard(
                label: "VERSION",
                value: result?.version ?? "—",
                dimmed: result?.version == nil)
            statCard(label: "UPTIME · 24H", value: store.uptime24h(for: app))
            statCard(
                label: "LAST RESPONSE",
                value: result?.latencyMS.map { "\($0) ms" } ?? (state == .down ? "timeout" : "—"))
        }
    }

    private func statCard(label: String, value: String, dimmed: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            SectionLabel(text: label)
            Text(value)
                .font(Theme.mono(17, .semibold))
                .monospacedDigit()
                .foregroundStyle(dimmed ? Theme.borderStrong : Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border, lineWidth: 1))
    }

    private var checkHistory: some View {
        let points = Array(store.history(for: app).suffix(28))
        let failures = points.filter { $0.state != .up }.count

        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                SectionLabel(text: "CHECK HISTORY")
                Text(
                    points.isEmpty
                        ? "no checks recorded yet"
                        : "\(points.count) checks · \(failures > 0 ? "\(failures) failing" : "no failures")"
                )
                .font(Theme.mono(10))
                .foregroundStyle(Theme.faint)
            }

            HStack(alignment: .bottom, spacing: 3) {
                if points.isEmpty {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Theme.hairline)
                        .frame(height: 26)
                } else {
                    ForEach(points) { point in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Theme.tone(point.state).dot)
                            // Capped so a handful of checks stay slim instead of stretching.
                            .frame(maxWidth: 24)
                            .frame(height: barHeight(point.state))
                            .help("\(point.state.label) · \(point.at.formatted(date: .abbreviated, time: .shortened))")
                    }
                    if points.count < 28 { Spacer(minLength: 0) }
                }
            }
            .frame(height: 44, alignment: .bottom)

            HStack {
                Text(points.first.map { Relative.ago($0.at) } ?? "—")
                    .font(Theme.mono(10))
                    .foregroundStyle(Theme.faint)
                Spacer()
                Text("now")
                    .font(Theme.mono(10))
                    .foregroundStyle(Theme.faint)
            }
        }
    }

    private func barHeight(_ state: HealthState) -> CGFloat {
        switch state {
        case .up: return 26
        case .degraded: return 34
        case .down: return 44
        case .unknown: return 20
        }
    }

    private var configuration: some View {
        let rows: [(String, String, String)] = [
            ("ADAPTER", implementation.name, implementation.isBuiltIn ? "built-in" : "custom"),
            ("BASE URL", app.baseURL, ""),
            ("VERSION", app.versionPath.isEmpty ? "—" : app.versionPath, versionRead),
            ("HEALTH", app.healthPath.isEmpty ? "—" : app.healthPath, healthRead),
        ]

        return VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "CONFIGURATION")
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    HStack(spacing: 12) {
                        SectionLabel(text: row.0).frame(width: 88, alignment: .leading)
                        Text(row.1)
                            .font(Theme.mono(11))
                            .foregroundStyle(Theme.canvas)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(row.2)
                            .font(Theme.mono(11))
                            .foregroundStyle(Theme.faint)
                            .lineLimit(1)
                            .frame(width: 200, alignment: .trailing)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .overlay(alignment: .bottom) {
                        if index < rows.count - 1 {
                            Rectangle().fill(Theme.hairlineSoft).frame(height: 1)
                        }
                    }
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border, lineWidth: 1))
        }
    }

    private var versionRead: String {
        app.versionJSONPath.isEmpty ? implementation.reads.version : app.versionJSONPath
    }

    private var healthRead: String {
        app.healthJSONPath.isEmpty ? implementation.reads.health : app.healthJSONPath
    }

    private func healthComponents(_ components: [HealthComponent]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                SectionLabel(text: "HEALTH COMPONENTS")
                Text("reported by the adapter")
                    .font(Theme.mono(10))
                    .foregroundStyle(Theme.faint)
            }
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                alignment: .leading, spacing: 8
            ) {
                ForEach(components) { component in
                    HStack(spacing: 9) {
                        StatusDot(state: component.state, size: 7)
                        Text(component.name)
                            .font(Theme.mono(12, .medium))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        Text(component.detail)
                            .font(Theme.mono(11))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border, lineWidth: 1))
                }
            }
        }
    }

    private var rawResponse: some View {
        let exchange = rawTab == .health ? result?.healthExchange : result?.versionExchange
        let failed = exchange?.isFailure ?? true

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 12) {
                SectionLabel(text: "RAW RESPONSE")
                Spacer()
                Segmented(selection: $rawTab, options: [(.health, "Health"), (.version, "Version")])
            }

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Text("GET")
                        .font(Theme.mono(10, .semibold))
                        .tracking(0.5)
                        .foregroundStyle(Theme.muted)
                    Text(exchange?.url ?? "—")
                        .font(Theme.mono(11))
                        .foregroundStyle(Theme.canvas)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(exchange?.codeLabel ?? "—")
                        .font(Theme.mono(10, .semibold))
                        .foregroundStyle(failed ? Theme.tone(.down).fg : Theme.tone(.up).fg)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(failed ? Theme.tone(.down).bg : Theme.tone(.up).bg))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Theme.chrome)
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.border).frame(height: 1) }

                CodeBlock(text: bodyText(exchange))
                    .frame(height: 208)
                    .background(Theme.panel)
            }
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func bodyText(_ exchange: RawExchange?) -> String {
        guard let exchange else { return "No response recorded — run a check." }
        if let error = exchange.error {
            return "Connection failed\n\n  \(error)\n  \(exchange.url)"
        }
        return prettyPrinted(exchange.body)
    }

    /// Re-indents JSON bodies so they read like the design's raw pane.
    private func prettyPrinted(_ body: String) -> String {
        guard let data = body.data(using: .utf8),
            let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
            JSONSerialization.isValidJSONObject(object),
            let pretty = try? JSONSerialization.data(
                withJSONObject: object,
                options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]),
            let text = String(data: pretty, encoding: .utf8)
        else {
            return body.isEmpty ? "(empty body)" : body
        }
        return text
    }
}
