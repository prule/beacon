import SwiftUI

/// Horizontal tab strip for switching between boards and creating, renaming, muting or deleting tabs.
struct TabBarView: View {
    @EnvironmentObject private var store: AppStore

    @State private var showingNewTab = false
    @State private var newTabName = ""
    @State private var renamingTab: BoardTab?
    @State private var renameText = ""
    @State private var deletingTab: BoardTab?

    var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    ForEach(store.tabs) { tab in
                        tabItem(tab)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
            }
            .scrollIndicators(.never)

            Divider().overlay(Theme.border).padding(.vertical, 6)

            Button {
                newTabName = ""
                showingNewTab = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ink3)
                    .frame(width: 28, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 8)
            .help("New tab")
            .accessibilityLabel("New tab")
        }
        .frame(height: 36)
        .background(Theme.chrome)
        .onReceive(NotificationCenter.default.publisher(for: .beaconNewTab)) { _ in
            newTabName = ""
            showingNewTab = true
        }
        .alert("New tab", isPresented: $showingNewTab) {
            TextField("Tab name", text: $newTabName)
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                store.addTab(name: newTabName)
            }
        } message: {
            Text("Create a separate board with its own sidebar and mute setting.")
        }
        .alert(
            "Rename tab",
            isPresented: Binding(
                get: { renamingTab != nil },
                set: { if !$0 { renamingTab = nil } })
        ) {
            TextField("Tab name", text: $renameText)
            Button("Cancel", role: .cancel) { renamingTab = nil }
            Button("Rename") {
                if let tab = renamingTab {
                    store.renameTab(tab.id, to: renameText)
                }
                renamingTab = nil
            }
        }
        .alert(
            "Delete \"\(deletingTab?.name ?? "")\"?",
            isPresented: Binding(
                get: { deletingTab != nil },
                set: { if !$0 { deletingTab = nil } })
        ) {
            Button("Cancel", role: .cancel) { deletingTab = nil }
            Button("Delete", role: .destructive) {
                if let tab = deletingTab {
                    store.deleteTab(tab.id)
                }
                deletingTab = nil
            }
        } message: {
            if let tab = deletingTab {
                let count = tab.applications.count
                let noun = count == 1 ? "application" : "applications"
                Text("This removes \(count) \(noun) in this tab.")
            }
        }
    }

    private func tabItem(_ tab: BoardTab) -> some View {
        let active = tab.id == store.selectedTabID
        return HStack(spacing: 6) {
            Button {
                store.selectTab(tab.id)
            } label: {
                HStack(spacing: 6) {
                    Text(tab.name)
                        .font(Theme.ui(12, active ? .semibold : .medium))
                        .foregroundStyle(active ? Theme.ink : Theme.ink3)
                        .lineLimit(1)
                    if tab.muted && !active {
                        Image(systemName: "bell.slash.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.faint)
                            .accessibilityLabel("Muted")
                    }
                    Text("\(tab.applications.count)")
                        .font(Theme.mono(10, .medium))
                        .monospacedDigit()
                        .foregroundStyle(Theme.faint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if active {
                Button {
                    store.toggleMuted(tab.id)
                } label: {
                    Image(systemName: tab.muted ? "bell.slash.fill" : "bell")
                        .font(.system(size: 10))
                        .foregroundStyle(tab.muted ? Theme.accentDeep : Theme.faint)
                }
                .buttonStyle(.plain)
                .help(
                    tab.muted
                        ? "Muted — excluded from menu bar and notifications. Click to unmute."
                        : "Mute tab (exclude from menu bar and notifications)"
                )
                .accessibilityLabel(tab.muted ? "Unmute \(tab.name)" : "Mute \(tab.name)")
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(active ? Theme.panel : .clear)
                .shadow(color: active ? Color.black.opacity(0.08) : .clear, radius: 1, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(active ? Theme.border : .clear, lineWidth: 1)
        )
        .contextMenu {
            Button("Rename…") {
                renameText = tab.name
                renamingTab = tab
            }
            Button(tab.muted ? "Unmute tab" : "Mute tab") {
                store.toggleMuted(tab.id)
            }
            Divider()
            Button("Delete tab", role: .destructive) {
                requestDelete(tab)
            }
            .disabled(!store.canDeleteTab)
        }
    }

    private func requestDelete(_ tab: BoardTab) {
        guard store.canDeleteTab else { return }
        if tab.applications.isEmpty {
            store.deleteTab(tab.id)
        } else {
            deletingTab = tab
        }
    }
}
