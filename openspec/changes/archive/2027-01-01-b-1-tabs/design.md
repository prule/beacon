# Design

## Context

Beacon stores its entire dashboard state in `BeaconConfig` (persisted as `config.json` and exported/imported as JSON or YAML) and holds runtime state in `@MainActor final class AppStore`. Currently `BeaconConfig` has a flat `applications: [ServiceApp]` array, and `AppStore` uses that same list for the main window sidebar, content, menu bar `up/total` label, failure indicator, popover, and down notifications.

This design introduces named boards as tabs (`BoardTab`) while keeping SwiftUI views thin and placing all non-UI state transitions and filtering in a pure value type (`TabBoard`) so logic is thoroughly unit-tested under Swift Testing and clears the 80% diff-cover gate.

## Goals / Non-Goals

**Goals:**

- Organise applications into named `BoardTab`s, each with `id`, `name`, `muted`, and `applications`.
- Keep all tab CRUD, invariants (at least one tab; valid `selectedTabID`), per-tab scoping, unmuted menu-bar aggregation, and merge/replace rules in a pure `TabBoard` struct.
- Scope the main window sidebar and content strictly to the active tab.
- Exclude muted tabs from menu bar count, failure indicator, popover, and down notifications.
- Upgrade `BeaconConfig` to version 2 with `tabs` and `selectedTabID`, while seamlessly decoding v1 configs (flat `applications`, no `tabs`) into a single `Default` tab.

**Non-Goals:**

- Tab-targeted import picker and Replace/Merge confirmation flow (B-2).
- Website monitoring adapter (B-3).
- Drag-and-drop reordering of tabs or moving individual applications between tabs.

## Decisions

### 1. Type naming: `BoardTab` instead of `Tab`

SwiftUI on macOS 15+ defines `SwiftUI.Tab`, which would collide with a model type named `Tab` in every view file. Naming the model `BoardTab` avoids ambiguity everywhere.

### 2. Pure value type `TabBoard` for tab state and rules

`Sources/Beacon/Models/TabBoard.swift` owns:

- `tabs: [BoardTab]` (invariant: non-empty; initialiser guarantees a `Default` tab if given an empty list)
- `selectedTabID: UUID` (invariant: always points to a tab in `tabs`, falling back to `tabs[0].id`)
- Tab CRUD: `selectTab(id:)`, `addTab(name:)`, `renameTab(id:to:)`, `deleteTab(id:) -> [UUID]`, `toggleMuted(id:)`, `setMuted(_:for:)`
- App CRUD: `addApplication(_:)` (to active tab), `updateApplication(_:)`, `deleteApplication(id:)`, `application(id:)`, `resetImplementation(from:to:)`
- Queries: `activeTab`, `activeApplications`, `allApplications`, `unmutedApplications`, `isMuted(appID:)`, `canDeleteTab`
- Config merge: `merge(tabs:)` merges incoming tabs by case-insensitive name (appending non-duplicate applications into matching tabs, or appending new tabs preserving their `muted` flag).

`AppStore` wraps `TabBoard` as `@Published private(set) var board = TabBoard()` and exposes computed properties for the active tab (`applications`, `needsAttention`, `groupKeys`, `groupedApplications`, `scopeSummary`) and for the menu bar (`unmutedApplications`, `menuBarNeedsAttention`, `menuBarLabel`, `menuBarSummary`, `hasFailures`).

### 3. Config v2 schema and v1 backward compatibility

`BeaconConfig`:

```swift
struct BeaconConfig: Codable, Hashable {
    var version: Int = 2
    var settings: Settings = Settings()
    var tabs: [BoardTab] = [BoardTab(name: BoardTab.defaultName)]
    var selectedTabID: UUID?
    var implementations: [Implementation] = []
}
```

Decoding rules in `BeaconConfig.init(from:)`:

- If `tabs` is present: decode `tabs`; if empty, default to `[BoardTab(name: BoardTab.defaultName)]`. Decode `selectedTabID` if present.
- If `tabs` is absent (v1 config): decode `applications` (default `[]`), wrap into `[BoardTab(name: BoardTab.defaultName, applications: applications)]`, and leave `selectedTabID = nil`.
- `encode(to:)` writes `version` (2), `settings`, `tabs`, `selectedTabID` (when non-nil), and `implementations`.
- `BoardTab.init(from:)` defaults `id` to `UUID()`, `muted` to `false`, and `applications` to `[]` so hand-authored YAML/JSON configs remain concise.

### 4. Checking and notifications across tabs

- `RefreshSchedule.due` and `refreshAll()` continue to check `board.allApplications` so switching to any tab shows up-to-date statuses.
- `AppStore.check(_:)` checks `!board.isMuted(appID: app.id)` before sending a down notification.
- `MenuBarExtra` label and `MenuBarPopoverView` read `unmutedApplications`, `menuBarNeedsAttention`, `menuBarLabel`, `menuBarSummary`, and `hasFailures` so muted tabs never pollute the menu bar.

### 5. Tab bar UI

A thin `TabBarView` sits directly beneath the window header in `MainWindowView`:

- Horizontal strip of tabs showing name, muted bell-slash icon (when muted), and app count.
- Clicking a tab switches to it and resets `store.filter = .all`.
- Active tab shows an inline mute/unmute icon button (with `accessibilityLabel`) and every tab has a context menu with **Rename…**, **Mute tab / Unmute tab**, and **Delete tab** (disabled when only one tab exists).
- A trailing `+` button (and `Cmd+T` menu command) opens a standard macOS `.alert` with a `TextField` to create a named tab.
- Rename uses a standard `.alert` with a `TextField`; deleting a non-empty tab confirms via `.alert` before removing it.

## Risks / Trade-offs

- **No local macOS Swift toolchain on Linux dev host**: Swift compilation, formatting, and Swift Testing execute on the GitHub Actions `macos-26` runner via the draft PR. Mitigation: keep types strictly Swift 6 compliant, follow `.swift-format` rules carefully, and verify on CI before archiving.
- **v1 configs imported with Merge**: Because v1 configs decode into a tab named `"Default"`, merging a v1 config into a board whose tab was renamed will add a `"Default"` tab until B-2 adds explicit target-tab selection. This is documented as B-2's scope.
