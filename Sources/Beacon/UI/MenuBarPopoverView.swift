import SwiftUI

/// The status-item popover: what needs attention, and the two things you'd do about it.
struct MenuBarPopoverView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.openWindow) private var openWindow
    let openDashboard: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("BEACON")
                    .font(Theme.display(12))
                    .tracking(0.24)
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(store.menuBarSummary)
                    .font(Theme.mono(11, .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
                Button {
                    AboutPanel.show()
                } label: {
                    Image(systemName: "info.circle")
                        .foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
                .help("About Beacon")
                .accessibilityLabel("About Beacon")
                Button {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: WindowID.feedback)
                } label: {
                    Image(systemName: "bubble.left")
                        .foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
                .help("Send Feedback")
                .accessibilityLabel("Send Feedback")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }

            VStack(alignment: .leading, spacing: 0) {
                SectionLabel(text: store.hasFailures ? "NEEDS ATTENTION" : "ALL SERVICES UP")
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, 6)

                if store.menuBarNeedsAttention.isEmpty {
                    Text(emptyMessage)
                        .font(Theme.ui(12))
                        .foregroundStyle(Theme.muted)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 12)
                } else {
                    // The popover window gives the scroll view no height of its own,
                    // so it is sized to its rows and capped.
                    ScrollView {
                        VStack(spacing: 2) {
                            ForEach(store.menuBarNeedsAttention) { app in
                                row(app)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.bottom, 8)
                    }
                    .frame(height: min(CGFloat(store.menuBarNeedsAttention.count) * 45 + 8, 264))
                    .scrollIndicators(.never)
                }
            }

            HStack(spacing: 6) {
                Button("Refresh all") { store.refreshAll() }
                    .buttonStyle(PopoverButtonStyle(fill: Theme.chrome, stroke: Theme.border, foreground: Theme.ink2))
                    .disabled(store.isRefreshing || store.allApplications.isEmpty)
                Button("Open dashboard", action: openDashboard)
                    .buttonStyle(PopoverButtonStyle(fill: Theme.ink, stroke: Theme.ink, foreground: .white))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
        }
        .frame(width: 318)
        .background(Theme.panel)
    }

    private var emptyMessage: String {
        if store.allApplications.isEmpty { return "No applications configured yet." }
        if store.unmutedApplications.isEmpty { return "All tabs are muted." }
        return "Every application reported UP on the last check."
    }

    private func row(_ app: ServiceApp) -> some View {
        let result = store.result(for: app)
        let state = result?.state ?? .unknown
        return HStack(spacing: 9) {
            StatusDot(state: state)
            VStack(alignment: .leading, spacing: 1) {
                Text(app.name)
                    .font(Theme.ui(12, .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(result?.error.flatMap { $0.isEmpty ? nil : $0 } ?? app.host)
                    .font(Theme.mono(10))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 4)
            Text(state.label)
                .font(Theme.mono(11, .semibold))
                .tracking(0.55)
                .foregroundStyle(Theme.tone(state).fg)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct PopoverButtonStyle: ButtonStyle {
    var fill: Color
    var stroke: Color
    var foreground: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.ui(12, .semibold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 6).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(stroke, lineWidth: 1))
            .brightness(configuration.isPressed ? -0.05 : 0)
            .contentShape(Rectangle())
    }
}
