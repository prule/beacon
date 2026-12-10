## Context

`ServiceApp` has three flat, independent groupings: `environment` (defaults to `Production`), `team`
and `group` (both optional, empty for none). Every service has all three at once; `GroupBy` only
picks which one the sidebar shows. `AppStore` is `@MainActor`; `check(_:)` probes one service and
records the result, and `refreshAll()` checks every service at once. `Settings` and `ServiceApp` use
synthesized `Codable`, so a new non-optional key would make every existing config and export fail to
load. `examples/*.yaml` are imported by a test, which guards that.

## Goals / Non-Goals

**Goals:** a per-service interval from a fixed precedence; automatic checks at that interval; set it
in the app; see it per service; keep it in the config and its exports; old configs keep loading.

**Non-Goals:** disabling automatic checks, sub-minute intervals, backoff, background checks while
asleep.

## Decisions

### D1. Precedence: service, group, team, environment, global

The three groupings aren't nested, so "most specific" needs a fixed order; the user chose group over
team over environment (a group is user-defined and narrowest). Resolution takes the first that sets
an interval: `ServiceApp.refreshMinutes`, `refresh.groups[app.group]`, `refresh.teams[app.team]`,
`refresh.environments[app.environment]`, `refresh.minutes`. An empty team or group is no grouping,
so an override keyed by `""` never applies. Names match exactly, as `groupKey` does for the sidebar.
`RefreshSettings.interval(for:)` returns the minutes and the source (`service`, `group(name)`,
`team(name)`, `environment(name)`, `global`), so the UI can say where it came from.

Alternatives: shortest interval wins; follow the current `GroupBy`. Rejected by the user, and
`GroupBy` would change checking when the view changes.

### D2. Storage

`Settings.refresh: RefreshSettings` with `minutes` (default 15) and `environments`, `teams`, `groups`
as `[String: Int]`. `ServiceApp.refreshMinutes: Int?`, nil for inherit (an optional, so synthesized
decoding already allows it to be missing). `Settings` and `RefreshSettings` get an `init(from:)` that
uses `decodeIfPresent` with each field's default, so a config written before this change, or a
hand-edited one, loads. Any interval below 1 minute is treated as 1 (`max(1, value)`), so a hand-
edited 0 or negative value can't make Beacon check in a tight loop.

### D3. Scheduling

`RefreshSchedule.due(apps:results:inFlight:refresh:now:)` is pure: a service is due when it has no
result yet, or its last `checkedAt` plus its interval is at or before `now`; a service being checked
is never due. `AppStore.startAutoRefresh()` runs a main-actor `Task` that sleeps 30 s, then checks the
due services together (as `refreshAll` does) unless Refresh all is running, and repeats. It starts in
`init` only when loading from disk, so tests that build an `AppStore(loadFromDisk: false)` get no
loop. A service is checked up to 30 s after it falls due; at a 1-minute minimum that is acceptable.
The loop lives as long as the app (the store is the app's single instance). A manual check resets
the clock, since it records a new `checkedAt`.

### D4. UI

Choices are `1, 5, 10, 15, 30, 60` minutes; a stored value outside them (hand-edited) is shown as an
extra choice so it isn't lost. Settings: a REFRESH section with `Check every` (global) and one row
per environment, team and group name in use, each `Inherit` or a choice; setting `Inherit` removes
the key. Add/Edit application: `Refresh` with `Inherit (N min · from X)` or a choice. Grid card: `Checked … · every N min`. Table: an EVERY column (`15m`, source in the tooltip). Detail sheet:
`Last checked … · every N min (from X)`.

### D5. YAML keys

Group, team and environment names become map keys in the YAML export. The emitter wrote keys
unquoted, so a name such as `Ops: EU` or `yes` wouldn't round-trip. Keys now use the same
`needsQuoting` rule as values; the parser already unquotes keys. Existing keys need no quoting, so
existing exports are unchanged.

## Risks / Trade-offs

- Written and committed on the Linux VM with no Swift toolchain: not compiled or tested here. The
  developer runs `./run verify` on a Mac before merging (task 6.1).
- More network traffic from the Mac: at the 15-minute default, one probe pair per service per quarter
  hour.
