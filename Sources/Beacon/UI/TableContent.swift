import SwiftUI

/// The compact table layout: one row per application, grouped with sub-headings.
struct TableContent: View {
    @EnvironmentObject private var store: AppStore
    let groups: [AppGroup]
    let onOpen: (ServiceApp) -> Void

    @State private var width: CGFloat = 900

    /// Column widths from the design: 1.5fr, 108px, 1.1fr, 1.4fr, 1.6fr, 96px with a 14px gap, plus a 56px refresh interval.
    private var columns: [CGFloat] {
        let gaps: CGFloat = 14 * 6
        let fixed: CGFloat = 108 + 96 + 56
        let available = max(320, width - 48 - gaps - fixed)
        let weights: [CGFloat] = [1.5, 1.1, 1.4, 1.6]
        let total = weights.reduce(0, +)
        let flexible = weights.map { available * $0 / total }
        return [flexible[0], 108, flexible[1], flexible[2], flexible[3], 96, 56]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerRow
            ForEach(groups) { group in
                HStack(spacing: 10) {
                    Text(group.label)
                        .font(Theme.ui(10, .bold))
                        .tracking(1.3)
                        .foregroundStyle(Theme.ink2)
                    Text(store.summary(for: group.items))
                        .font(Theme.mono(11))
                        .monospacedDigit()
                        .foregroundStyle(Theme.faint)
                }
                .padding(.horizontal, 24)
                .padding(.top, 14)
                .padding(.bottom, 6)

                ForEach(group.items) { app in
                    TableRow(app: app, columns: columns) { onOpen(app) }
                }
            }
        }
        .padding(.top, 14)
        .padding(.bottom, 32)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            GeometryReader { proxy in
                Color.clear.onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, new in width = new }
            }
        )
    }

    private var headerRow: some View {
        HStack(spacing: 14) {
            cell("APPLICATION", 0)
            cell("HEALTH", 1)
            cell("VERSION", 2)
            cell("ADAPTER", 3)
            cell("BASE URL", 4)
            SectionLabel(text: "CHECKED")
                .frame(width: columns[5], alignment: .trailing)
            SectionLabel(text: "EVERY")
                .frame(width: columns[6], alignment: .trailing)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.border).frame(height: 1) }
    }

    private func cell(_ text: String, _ index: Int) -> some View {
        SectionLabel(text: text).frame(width: columns[index], alignment: .leading)
    }
}

struct TableRow: View {
    @EnvironmentObject private var store: AppStore
    let app: ServiceApp
    let columns: [CGFloat]
    let onOpen: () -> Void

    @State private var hovering = false

    var body: some View {
        let result = store.result(for: app)
        let interval = store.settings.refresh.interval(for: app)
        let state = result?.state ?? .unknown
        let isDown = state == .down

        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 1) {
                Text(app.name)
                    .font(Theme.ui(13, .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(app.team.isEmpty ? app.environment : app.team)
                    .font(Theme.ui(11))
                    .foregroundStyle(Theme.faint)
                    .lineLimit(1)
            }
            .frame(width: columns[0], alignment: .leading)

            HStack(spacing: 6) {
                StatusDot(state: state)
                Text(state.label)
                    .font(Theme.mono(11, .semibold))
                    .tracking(0.55)
                    .foregroundStyle(Theme.tone(state).fg)
            }
            .frame(width: columns[1], alignment: .leading)

            Text(result?.version ?? "—")
                .font(Theme.mono(12, .medium))
                .monospacedDigit()
                .foregroundStyle(result?.version == nil ? Theme.borderStrong : Theme.canvas)
                .lineLimit(1)
                .frame(width: columns[2], alignment: .leading)

            Text(store.implementation(for: app).name)
                .font(Theme.mono(11))
                .foregroundStyle(Theme.ink3)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: columns[3], alignment: .leading)

            Text(app.host)
                .font(Theme.mono(11))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: columns[4], alignment: .leading)

            Text(store.inFlight.contains(app.id) ? "…" : Relative.ago(result?.checkedAt))
                .font(Theme.mono(11))
                .monospacedDigit()
                .foregroundStyle(Theme.faint)
                .frame(width: columns[5], alignment: .trailing)

            Text("\(interval.minutes)m")
                .font(Theme.mono(11))
                .monospacedDigit()
                .foregroundStyle(Theme.faint)
                .frame(width: columns[6], alignment: .trailing)
                .help("Checked every \(interval.minutes) min · \(interval.source.label)")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isDown ? Theme.downRowBG : (hovering ? Theme.chrome : Color.clear))
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairlineSoft).frame(height: 1) }
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .onHover { hovering = $0 }
        .contextMenu {
            Button("Check now") { Task { await store.check(app) } }
            Button("Open details", action: onOpen)
            Divider()
            Button("Delete", role: .destructive) { store.deleteApplication(app) }
        }
    }
}
