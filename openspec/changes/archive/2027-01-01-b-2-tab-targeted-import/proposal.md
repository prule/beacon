# Proposal

## Why

Delivers **B-2**: import a configuration into a chosen tab (existing or new), choosing to replace or merge for that tab.

Today importing a configuration either replaces the entire multi-tab workspace or merges by tab name, so importing a portfolio file or local-mock file cannot safely drop into a chosen tab (or create a dedicated new tab) without risking overwriting other tabs.

## What Changes

- The Import/export sheet requires choosing a target tab — either any existing tab or a new tab by name — and explicitly choosing **Replace** or **Merge** for that tab.
- Choosing **Replace** on a non-empty existing tab asks for confirmation before replacing only that tab's applications, leaving all other tabs untouched.
- Choosing **Merge** appends non-duplicate applications into the chosen tab, skips duplicates, merges any referenced custom implementations, and reports how many applications were added and skipped.
- Importing into a new tab creates that tab, switches to it, and populates it with the imported applications.
- Newly imported applications are checked automatically after import.

Out of scope: exporting a single tab independently, or generating configs from external repositories.

## Capabilities

### New Capabilities

- `tab-targeted-import`: importing a configuration from file or clipboard into a chosen existing or new tab with explicit Replace or Merge semantics, confirmation on non-empty replace, referenced custom implementation merging, summary reporting, and automatic checking of imported applications.

### Modified Capabilities

None. Existing specs (`tabs`, `refresh-intervals`, `local-mock-endpoints`) do not change their requirements.

## Impact

- `Sources/Beacon/Models/TabBoard.swift`: add `ImportTarget`, `ImportMode`, `TabImportResult`, `importApplications(_:into:mode:)`, `requiresReplaceConfirmation(target:mode:)`, and `referencedImplementations(for:from:existing:)`.
- `Sources/Beacon/Models/AppStore.swift`: replace whole-config `importConfig(_:merge:)` with tab-targeted `importConfig(_:into:mode:autoCheck:)`, pruning removed results/history, merging referenced custom implementations, and automatically checking newly imported applications.
- `Sources/Beacon/UI/ImportExportSheet.swift`: add target-tab picker (existing tabs or new tab with name), explicit Merge/Replace selector, Replace confirmation alert for non-empty tabs, and added/skipped status summary.
- `Tests/BeaconTests/TabBoardTests.swift`: add unit tests covering replace, merge, new-tab creation, confirmation rules, referenced custom implementation merging, isolation of other tabs, and automatic refresh triggering.
- `README.md`: document tab-targeted import.
