## Why

`scripts/mock-server.sh` prints only a base URL per mock service. That is enough to paste into
**Add application**, but not enough to fill the form in: nothing tells you that `checkout` wants
the Spring Boot Actuator implementation while `ledger` needs a custom JSONPath mapping, so you
either guess, open `examples/local-mock-config.yaml`, or read the fixture files. Someone
exercising the app by hand — rather than importing the ready-made config — should be able to
work from the server's own output.

## What Changes

- The server startup banner gains, per mock service, the settings needed to add it in the app:
  the implementation to pick, the version and health paths, and — where the implementation asks
  for them — the JSONPaths and UP value list.
- The per-service details come from a small declarative manifest rather than being hardcoded in
  the script, so a newly added mock can describe itself and the banner stays truthful.
- A service with no manifest entry still prints its base URL, so the manifest is optional and
  the script never fails because of a missing description.
- The output stays a readable terminal banner: aligned, quiet enough to scan, and it does not
  push the server's request log off the screen.
- `docs/local-testing.md` explains how to describe a new mock service so it appears in the
  banner.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities
- `local-mock-endpoints`: the mock server script's startup output requirement changes — it must
  describe how to configure each service in Beacon, not just where it lives; and adding a mock
  service now includes describing it for the banner.

## Impact

- Changed: `scripts/mock-server.sh` (banner), `docs/local-testing.md` (how to describe a service).
- New: one manifest file holding the per-service configuration hints.
- Unaffected: the fixtures themselves, `scripts/mock-toggle.sh`, `examples/local-mock-config.yaml`,
  and everything under `Sources/Beacon`. The manifest must not sit inside the served `mocks/`
  tree, or it would be served over HTTP and swept up by the toggle script's rename.
- No new dependencies.
