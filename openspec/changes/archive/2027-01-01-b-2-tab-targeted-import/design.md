# Design

## Context

B-1 introduced `BoardTab` and `TabBoard`, but `ImportExportSheet` still used a whole-config replace or name-based merge (`importConfig(_:merge:)`). B-2 replaces that with tab-targeted import so any v1 or v2 config (such as `portfolio/beacon-portfolio.yaml` or `examples/local-mock-config.yaml`) can be dropped into a chosen existing tab or a new tab with explicit **Replace** or **Merge** semantics.

## Goals / Non-Goals

**Goals:**

- Keep all target-tab import rules, deduplication, confirmation gating, referenced implementation filtering, and summary formatting in pure value types (`TabBoard`).
- Keep `ImportExportSheet` thin: pick target tab (existing or new with name), pick **Merge** or **Replace**, validate input before prompting for confirmation on non-empty replace, and display the resulting summary.
- Automatically probe newly imported applications.

**Non-Goals:**

- Exporting a single tab independently.
- Generating configs from external repositories.
- Changing how `ConfigCodec` parses v1 or v2 configs (`config.allApplications` already flattens both).

## Decisions

### 1. Value types in `TabBoard.swift`

- `enum ImportTarget: Equatable, Sendable { case existing(UUID); case new(String) }`
- `enum ImportMode: String, CaseIterable, Equatable, Sendable { case merge; case replace }`
- `struct TabImportResult: Equatable, Sendable` carrying `targetTabID`, `targetTabName`, `mode`, `addedApps`, `skippedCount`, `removedAppIDs`, `addedImplementations`, and a user-facing `summary` string (`"Imported N apps into <Tab>"` for replace; `"Added N, skipped M in <Tab>"` for merge).

### 2. Pure operations on `TabBoard`

- `requiresReplaceConfirmation(target:mode:) -> Bool`: true iff `mode == .replace`, `target` is `.existing(id)`, and that tab currently has at least one application.
- `importApplications(_ incoming: [ServiceApp], into target: ImportTarget, mode: ImportMode) -> TabImportResult`:
  - `.existing(id)` + `.replace`: records `removedAppIDs` for the target tab, ensures incoming app IDs do not collide with apps in *other* tabs, replaces only that tab's `applications`, and selects that tab.
  - `.existing(id)` + `.merge`: deduplicates against existing apps in that tab using `name|environment|baseURL`, mints fresh UUIDs on cross-board ID collision, appends non-duplicates, counts skipped apps, and selects that tab.
  - `.new(name)`: calls `addTab(name:)` (which trims, falls back to `"Tab N"`, appends, and selects it) and populates it with incoming apps (deduplicating duplicates within the incoming payload when `mode == .merge`, and minting fresh UUIDs on cross-board ID collision).
- `static func referencedImplementations(for apps: [ServiceApp], from incoming: [Implementation], existing: [Implementation]) -> [Implementation]`: returns custom implementations from `incoming` whose `id` is referenced by `apps` and not already in `existing` (or built-ins), with `isBuiltIn = false`.

### 3. `AppStore.importConfig(_:into:mode:autoCheck:)`

- Parses the config via `ConfigCodec.import(text)`.
- Calls `board.importApplications(config.allApplications, into: target, mode: mode)`.
- Appends `TabBoard.referencedImplementations(for: outcome.addedApps, from: config.implementations, existing: customImplementations)`.
- Prunes `results` and `history` for `outcome.removedAppIDs`, resets `filter = .all`, and calls `saveNow()`.
- When `autoCheck` is `true` and `!outcome.addedApps.isEmpty`, spawns a `Task` that runs `check(app)` in parallel for each added application and persists runtime state.

### 4. `ImportExportSheet` UI

- Target picker lists every existing tab (`"<name> (<count>)"`) plus `"New tab…"`. Defaults to the currently selected tab on appear.
- When `"New tab…"` is selected, shows a `FormField` for the new tab name and disables the import buttons until a non-blank name is entered.
- Mode uses the existing `Segmented` control with `[(.merge, "Merge"), (.replace, "Replace")]`.
- When importing from file or clipboard, validates with `ConfigCodec.import` first; if `store.requiresReplaceConfirmation(target:mode:)` is true, stores a pending import and presents a standard `.alert` confirmation before calling `store.importConfig`.

## Risks / Trade-offs

- **Importing a multi-tab v2 config into one target tab**: `config.allApplications` flattens all applications from the imported document into the chosen target tab. This matches B-2's explicit requirement ("selects which tab to import into ... without affecting any other tab").
