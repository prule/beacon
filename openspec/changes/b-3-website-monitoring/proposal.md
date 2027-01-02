# Proposal

## Why

Delivers **B-3**: monitor websites where HTTP 2xx on `/` means UP and a consistent `/version.json` shows which release and commit is live.

Static sites and SPAs have no health endpoint. Today they need the Plain text implementation with hand-edited paths, which shows the whole `/version.json` body as the version, or a JSONPath mapping, which can show the version or the commit but not both.

## What Changes

- A built-in **Website** implementation: health path `/` (2xx is UP, anything else or a network error is DOWN) and version path `/version.json`.
- The version is shown as `1.2.3 (abc1234)` from the `version` and `commit` keys, or as whichever one is present.
- A site whose `/version.json` is missing or is not JSON still reports UP, with no version.
- The local mocks gain a website, because they must exercise every built-in implementation.

Out of scope: adding `/version.json` to the websites themselves.

## Capabilities

### New Capabilities

- `website-monitoring`: the built-in Website implementation, its health rule and how it reads `/version.json`.

### Modified Capabilities

- `local-mock-endpoints`: the fixtures and the mock configuration also cover the Website implementation.

## Impact

- `Sources/Beacon/Models/Models.swift`, `Sources/Beacon/Probing/Prober.swift`, `Tests/BeaconTests/ProberTests.swift`.
- `mocks/`, `scripts/mock-services.conf`, `examples/`, `README.md`, `docs/local-testing.md`, `openspec/config.yaml`.
- No change to the config format: an application refers to the implementation by its id, `builtin.website`.
