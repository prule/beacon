# Proposal

## Why

Delivers **B-1**: organise applications into separate tabs, each with its own sidebar, and mute a tab from the menu bar.

Today Beacon holds every configured application in one flat list, so keeping local mock or sample services alongside real services pollutes `All applications`, `Needs attention`, the menu bar `up/total` count, the failure indicator, the popover and down notifications whenever those non-critical services are offline.

## What Changes

- Applications are organised into named tabs (`BoardTab`), with at least one tab always present.
- The main window gains a tab bar to create, rename, switch between, mute/unmute and delete tabs.
- Switching tabs scopes both the main content and the sidebar (`All applications`, `Needs attention`, and the environment/team/group list and counts) to the active tab's applications.
- Muting a tab excludes its applications from the menu bar `up/total` count, the menu bar failure indicator, the menu bar popover and down notifications, while still allowing the user to view and inspect them in the main window.
- Tabs, their muted state, and the selected tab persist on disk and round-trip through JSON and YAML export/import (`BeaconConfig` version 2).
- Existing v1 configurations (with a top-level `applications` list and no `tabs`) load cleanly into a single `Default` tab without data loss.

Out of scope: changing how import targets a specific tab with replace/merge confirmation (B-2), and adding new probing adapters (B-3).

## Capabilities

### New Capabilities

- `tabs`: organising applications into separate tabs, per-tab sidebar and content scoping, muting tabs from menu bar and notifications, persistence/export round-tripping, and v1 configuration migration.

### Modified Capabilities

None. Existing specs (`refresh-intervals`, `local-mock-endpoints`) do not change their requirements.

## Impact

- `Sources/Beacon/Models/Models.swift`: add `BoardTab`, update `BeaconConfig` to v2 with `tabs` and `selectedTabID` plus v1 backward-compatible decoding.
- `Sources/Beacon/Models/TabBoard.swift` (new): pure value-type state and operations for tabs, active-tab scoping, unmuted menu-bar aggregation, and config merge/replace.
- `Sources/Beacon/Models/AppStore.swift`: store `TabBoard`, expose per-tab sidebar/content properties alongside unmuted menu-bar properties, suppress down notifications for muted tabs, and delegate tab CRUD.
- `Sources/Beacon/UI/TabBarView.swift` (new), `MainWindowView.swift`, `MenuBarPopoverView.swift`, `ImportExportSheet.swift`, `BeaconApp.swift`: tab strip with create/rename/switch/mute/delete controls, menu-bar popover scoped to unmuted tabs, and `Cmd+T` shortcut.
- `Tests/BeaconTests/TabBoardTests.swift` (new) and `Tests/BeaconTests/ConfigCodecTests.swift`: unit tests covering all tab operations, muting, menu-bar exclusion, v2 round-trip and v1 migration.
- `openspec/config.yaml` and `README.md`: update product/domain docs for tabs.
