## Why

Beacon can only be exercised against real services today, so there is no way to try the app, demo it, or verify probe/notification behaviour without network access to internal systems. A local mock fixture set makes every implementation type (actuator, plain text, generic JSON, custom mapping) reproducible on a laptop, and lets us deliberately break a service to see the down state and the "service went down" notification.

## Why now

The probing, config import/export, and notification features are all in place but untested end-to-end against a controlled target.

## What Changes

- Add a `mocks/` folder of static payload files covering the built-in implementations:
  - Spring Boot Actuator `/actuator/health` and `/actuator/info` responses (UP and DEGRADED variants).
  - A plain-text `/version` payload and an empty-body `/health`.
  - A generic JSON `/info` + `/health` pair matching `$.build.version` / `$.status`.
  - A custom-shaped payload matching the `custom.ledger` mapping (`$.release.tag` / `$.state.overall`).
- Add `scripts/mock-server.sh` to serve `mocks/` over HTTP on a configurable port (default 8099), foreground with logging, with a `--stop` mode.
- Add `examples/local-mock-config.yaml`: a Beacon config whose applications all point at `http://127.0.0.1:8099/...` and cover all four implementation kinds, importable via Import/export config → Choose file.
- Add `scripts/mock-toggle.sh <service> down|up|status` which simulates outages by renaming the served files (e.g. `health.json` ↔ `health.json.disabled`) so the endpoint 404s, plus an `--all status` listing.

## Capabilities

### New Capabilities
- `local-mock-endpoints`: A local fixture set, static file server, ready-made Beacon config, and an up/down toggle so all Beacon implementations and the down/unreachable state can be exercised offline.

### Modified Capabilities

(none — this adds developer tooling and fixtures; no existing Beacon behaviour changes.)

## Impact

- New: `mocks/` (payload fixtures), `scripts/mock-server.sh`, `scripts/mock-toggle.sh`, `examples/local-mock-config.yaml`.
- No changes to `Sources/Beacon`, `Package.swift`, or the build script.
- Dependencies: Python 3 (bundled with macOS developer tooling) for the static file server; no new package dependencies.
- Docs: `README.md` gains a short "Try it locally" section pointing at the scripts.
