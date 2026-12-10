## 1. Model and resolution

- [x] 1.1 `Models.swift`: `RefreshSettings` (D2) with `interval(for:)` returning minutes and source
  (D1); `Settings.refresh`; `ServiceApp.refreshMinutes`; `init(from:)` with `decodeIfPresent` for
  `Settings` and `RefreshSettings`.
- [x] 1.2 Tests in `Tests/BeaconTests/RefreshIntervalTests.swift`: one per scenario of "The most
  specific refresh interval wins".

## 2. Scheduling

- [x] 2.1 `Sources/Beacon/Models/RefreshSchedule.swift`: `due(apps:results:inFlight:refresh:now:)` (D3).
- [x] 2.2 Tests in `RefreshIntervalTests.swift`: one per scenario of "Beacon checks each service on
  its own at its refresh interval".
- [x] 2.3 `AppStore.swift`: `startAutoRefresh()` and `checkDue(now:)`, started in `init` when loading
  from disk (D3).

## 3. Config

- [x] 3.1 `ConfigCodec.swift`: quote YAML keys with `needsQuoting` (D5).
- [x] 3.2 Tests in `ConfigCodecTests.swift`: "a config without refresh settings loads with the
  defaults"; round-trip with refresh settings and an `Ops: EU` key in both formats.

## 4. UI

- [x] 4.1 `ImportExportSheet.swift`: REFRESH section (D4).
- [x] 4.2 `AddApplicationSheet.swift`: Refresh picker with the inherited label (D4).
- [x] 4.3 `DetailSheet.swift`: interval and source after the last-checked time (D4).
- [x] 4.4 `GridContent.swift`: `every N min` in the card's footnote; `TableContent.swift`: an EVERY
  column with the source as its tooltip (D4).

## 5. Docs

- [x] 5.1 `README.md` and `openspec/config.yaml`: Beacon checks on its own; the hierarchy.
  `examples/sample-config.yaml`: a `settings.refresh` block.

## 6. Verify

- [x] 6.1 On a Mac: `./run verify` passes (the VM has no Swift toolchain).
