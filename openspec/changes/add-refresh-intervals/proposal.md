## Why

Beacon only checks services when the developer opens the window or presses Refresh all. Nobody is
told when a service goes down while Beacon sits in the menu bar, and the 24-hour uptime figure is
built from however many refreshes happened to be pressed. Services differ in how closely they need
watching: production every few minutes, a sandbox far less often.

## What Changes

- **BREAKING (product brief):** Beacon checks services on its own. The brief said "Checks are manual
  only; Beacon never polls"; this replaces it. Refresh all stays.
- A refresh interval, in whole minutes, resolved from a hierarchy where the most specific setting
  wins: the service's own interval, then its group's, then its team's, then its environment's, then
  the global interval. The global interval defaults to 15 minutes.
- Settings (Import/export sheet) gains a REFRESH section: the global interval and an override for
  each environment, team and group in use, each override `Inherit` by default.
- The Add/Edit application sheet gains a Refresh picker: `Inherit` (showing what it inherits and from
  where) or an interval.
- The detail sheet shows the interval a service is checked at and where it comes from, in place of
  "manual refresh only".
- The config file and its JSON and YAML exports carry the intervals; configs without them still
  load, with the defaults.

Out of scope: turning automatic checks off; intervals under a minute; checking while the Mac sleeps;
backoff after failures.

## Capabilities

### New Capabilities

- `refresh-intervals`: automatic checks at an interval resolved per service from a hierarchy, how it
  is set, shown, stored and exported.

### Modified Capabilities

None (Beacon has no spec for checking yet; `openspec/config.yaml` and the README describe it and are
updated).

## Impact

- `Sources/Beacon/Models/Models.swift`: `RefreshSettings`, `Settings.refresh`, `ServiceApp.refreshMinutes`,
  `Settings` decodes a config without the new keys.
- `Sources/Beacon/Models/RefreshSchedule.swift` (new): which services are due.
- `Sources/Beacon/Models/AppStore.swift`: the automatic check loop.
- `Sources/Beacon/Config/ConfigCodec.swift`: YAML keys are quoted when needed (group names become keys).
- UI: `ImportExportSheet.swift`, `AddApplicationSheet.swift`, `DetailSheet.swift`.
- Tests: `Tests/BeaconTests/RefreshIntervalTests.swift` (new), `ConfigCodecTests.swift`.
- Docs: `README.md`, `openspec/config.yaml`, `examples/sample-config.yaml`.
