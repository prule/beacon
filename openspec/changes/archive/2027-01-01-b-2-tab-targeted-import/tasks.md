# Tasks

## 1. Domain Logic

- [x] 1.1 Add `ImportTarget`, `ImportMode`, `TabImportResult`, `requiresReplaceConfirmation(target:mode:)`, `importApplications(_:into:mode:)`, and `referencedImplementations(for:from:existing:)` to `Sources/Beacon/Models/TabBoard.swift`

## 2. Store Integration

- [x] 2.1 Update `Sources/Beacon/Models/AppStore.swift` to expose `requiresReplaceConfirmation(target:mode:)` and `importConfig(_:into:mode:autoCheck:)`, merging referenced custom implementations, pruning replaced results/history, and automatically checking newly imported applications

## 3. UI

- [x] 3.1 Update `Sources/Beacon/UI/ImportExportSheet.swift` with target-tab picker (existing tab or new tab by name), explicit Merge/Replace selector, Replace confirmation alert for non-empty tabs, and added/skipped status feedback

## 4. Tests & Docs

- [x] 4.1 Update `Tests/BeaconTests/TabBoardTests.swift` to test replace (with other tabs untouched), merge (added/skipped counts and deduplication), new-tab import, replace confirmation rule, referenced custom implementation merging, and `AppStore` tab-targeted import + auto-check
- [x] 4.2 Update `README.md` to document tab-targeted import

## 5. Verification

- [x] 5.1 Run Verify (`./run verify`, or macOS CI equivalent when on Linux) and confirm all checks and coverage gate pass
- [x] 5.2 Confirm draft PR CI checks are green on GitHub Actions
