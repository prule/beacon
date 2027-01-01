# Tasks

## 1. Domain Model & Config Migration

- [x] 1.1 Add `BoardTab` and update `BeaconConfig` (v2 with `tabs` and `selectedTabID`, plus v1 decoding fallback from flat `applications`) in `Sources/Beacon/Models/Models.swift`
- [x] 1.2 Create `Sources/Beacon/Models/TabBoard.swift` with pure value-type tab CRUD, invariants, active-tab scoping, unmuted menu-bar filtering, and tab-aware config merge

## 2. Store Integration

- [x] 2.1 Update `Sources/Beacon/Models/AppStore.swift` to store `TabBoard`, scope sidebar/content properties to `activeTab`, expose unmuted menu-bar properties, suppress down notifications for muted tabs, and delegate tab CRUD

## 3. UI

- [x] 3.1 Create `Sources/Beacon/UI/TabBarView.swift` with tab switching, create/rename/delete alerts, inline active-tab mute toggle, context menu, and `accessibilityLabel` on icon-only controls
- [x] 3.2 Wire `TabBarView` into `Sources/Beacon/UI/MainWindowView.swift`, add `New Tab` (`Cmd+T`) to `Sources/Beacon/BeaconApp.swift`, update `Sources/Beacon/UI/MenuBarPopoverView.swift` to use unmuted menu-bar properties, and update `Sources/Beacon/UI/ImportExportSheet.swift` refresh-group discovery to span all tabs

## 4. Tests & Docs

- [x] 4.1 Create `Tests/BeaconTests/TabBoardTests.swift` covering create, rename (including blank rejection), switch, delete (including last-tab guard and adjacent selection), per-tab scoping, mute/unmute menu-bar exclusion, and tab merge
- [x] 4.2 Update `Tests/BeaconTests/ConfigCodecTests.swift` for v2 `tabs` + `muted` + `selectedTabID` JSON/YAML round-tripping and v1 flat-`applications` migration without data loss
- [x] 4.3 Update `openspec/config.yaml` and `README.md` to document tabs and muting

## 5. Verification

- [ ] 5.1 Run Verify (`./run verify`, or macOS CI equivalent when on Linux) and confirm all checks and coverage gate pass
- [ ] 5.2 Confirm draft PR CI checks are green on GitHub Actions
