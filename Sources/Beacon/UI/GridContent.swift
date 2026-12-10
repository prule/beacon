import SwiftUI

/// The dense card grid: three columns per group.
struct GridContent: View {
    @EnvironmentObject private var store: AppStore
    let groups: [AppGroup]
    let onOpen: (ServiceApp) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 12) {
                    GroupHeading(label: group.label, summary: store.summary(for: group.items))
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                        ForEach(group.items) { app in
                            ServiceCard(app: app) { onOpen(app) }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 32)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GroupHeading: View {
    let label: String
    let summary: String

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
                .font(Theme.ui(10, .bold))
                .tracking(1.3)
                .foregroundStyle(Theme.ink2)
            Text(summary)
                .font(Theme.mono(11, .medium))
                .monospacedDigit()
                .foregroundStyle(Theme.faint)
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
    }
}

struct ServiceCard: View {
    @EnvironmentObject private var store: AppStore
    let app: ServiceApp
    let onOpen: () -> Void

    @State private var hovering = false

    var body: some View {
        let result = store.result(for: app)
        let state = result?.state ?? .unknown
        let isDown = state == .down
        let checking = store.inFlight.contains(app.id)

        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(app.name)
                        .font(Theme.ui(14, .bold))
                        .tracking(-0.07)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Text(app.host)
                        .font(Theme.mono(11))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Spacer(minLength: 4)
                if checking {
                    ProgressView().controlSize(.small).scaleEffect(0.6)
                } else {
                    StatusBadge(state: state)
                }
            }

            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    SectionLabel(text: "VERSION")
                    Text(result?.version ?? "—")
                        .font(Theme.mono(17, .semibold))
                        .monospacedDigit()
                        .tracking(-0.17)
                        .foregroundStyle(result?.version == nil ? Theme.borderStrong : Theme.ink)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 3) {
                    SectionLabel(text: "ADAPTER")
                    Text(store.implementation(for: app).name)
                        .font(Theme.mono(10, .medium))
                        .foregroundStyle(Theme.ink3)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: 150, alignment: .trailing)
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                Rectangle().fill(Theme.hairlineSoft).frame(height: 1)
                Text(footNote(result))
                    .font(Theme.mono(10))
                    .foregroundStyle(result?.error != nil ? Theme.tone(state).fg : Theme.faint)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.top, 9)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(isDown ? Theme.downCardBorder : (hovering ? Theme.borderStrong : Theme.border), lineWidth: 1)
        )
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

    private func footNote(_ result: CheckResult?) -> String {
        if let error = result?.error, !error.isEmpty { return error }
        let every = "every \(store.settings.refresh.interval(for: app).minutes) min"
        guard let result else { return "Not checked yet · \(every)" }
        return "Checked \(Relative.ago(result.checkedAt)) · \(every)"
    }
}
