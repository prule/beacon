## 1. Fixtures

- [x] 1.1 Create `mocks/` with one folder per mock service: `checkout/`, `storefront/`, `search/`, `ledger/`
- [x] 1.2 Add `mocks/checkout/actuator/health` — Actuator JSON, `status: UP`, with a `components` map (db, diskSpace, ping) each carrying `status` and `details`
- [x] 1.3 Add `mocks/checkout/actuator/health.degraded` — same shape with `status: OUT_OF_SERVICE` and one non-UP component, for manual swap-in
- [x] 1.4 Add `mocks/checkout/actuator/info` — `$.build.version`, plus `git` and `build` metadata
- [x] 1.5 Add `mocks/storefront/version` (plain text version string, no JSON) and `mocks/storefront/health` (empty 200 body)
- [x] 1.6 Add `mocks/search/info` (`$.build.version`) and `mocks/search/health` (`$.status` = `UP`)
- [x] 1.7 Add `mocks/ledger/status` — `$.release.tag` and `$.state.overall` = `green`, matching the `custom.ledger` mapping
- [x] 1.8 Verify each JSON fixture parses (`python3 -m json.tool`) and that the documented JSONPaths resolve to the expected values

## 2. Mock server script

- [x] 2.1 Create `scripts/mock-server.sh`, executable, `set -euo pipefail`, `cd` to repo root like `scripts/build-app.sh` does
- [x] 2.2 Parse `--port <n>` (default from `BEACON_MOCK_PORT`, else 8099) and `--help`; reject unknown options with exit 2
- [x] 2.3 Check for `python3` up front; on absence exit non-zero naming the dependency and `xcode-select --install`
- [x] 2.4 Serve `mocks/` via `python3 -m http.server <port> --bind 127.0.0.1 --directory mocks`, in the foreground with request logging
- [x] 2.5 Print the base URLs for each mock service on startup so they can be pasted into Beacon
- [x] 2.6 Verify: start the server, `curl` each fixture path for 200 and correct body, `curl` a bogus path for 404, and confirm the port is not bound on a non-loopback interface

## 3. Beacon config for the mocks

- [x] 3.1 Create `examples/local-mock-config.yaml` following the structure of `examples/sample-config.yaml` (`version: 1`, `settings`, `implementations`, `applications`)
- [x] 3.2 Carry over the `custom.ledger` implementation definition (`$.release.tag` / `$.state.overall`, up values `green`/`live`)
- [x] 3.3 Add four applications on `http://127.0.0.1:8099/<service>` using `builtin.actuator`, `builtin.plain`, `builtin.json` and `custom.ledger`, with environment/team/group values set so grouping can be demonstrated
- [x] 3.4 Verify: import the file through Import/export config → Choose file, refresh with the server running, and confirm all four report UP with a version

## 4. Toggle script

- [x] 4.1 Create `scripts/mock-toggle.sh`, executable, usage `mock-toggle.sh <service|--all> <down|up|status>`
- [x] 4.2 Validate the service name against the directories under `mocks/`; on an unknown name exit non-zero listing valid names
- [x] 4.3 Implement `down`: rename every non-`.disabled` file under `mocks/<service>/` to `<name>.disabled`; no-op cleanly if already down
- [x] 4.4 Implement `up`: strip the `.disabled` suffix from every such file; no-op cleanly if already up
- [x] 4.5 Implement `status`: print up/down per service without mutating files; support `--all` for every action
- [x] 4.6 Verify: toggle one service down, `curl` it for 404 while the others still return 200, toggle back up and re-`curl` for 200; run each action twice to confirm idempotence

## 5. End-to-end and docs

- [x] 5.1 With the app running against the mock config, toggle a service down, refresh, and confirm it renders in the down state while others are unchanged
- [ ] 5.2 With notifications enabled, confirm the service-down notification fires on the transition, and that toggling up restores the up state and version
      - Recovery verified (down → up restores state + version). Notification delivery NOT verified: the ad-hoc-signed bundle is never registered with the notification centre, which `Notifications/Notifier.swift` already documents as a known limitation. The trigger (`AppStore.check`, notifyOnDown + state==.down + previous != .down) is on the path that ran.
- [x] 5.3 Confirm the packaged app can reach `http://127.0.0.1`; only if ATS blocks it, add `NSAllowsLocalNetworking` to `Resources/Info.plist` and note it in the README
- [x] 5.4 Add a "Try it locally" section to `README.md` covering run server → import config → toggle down/up
- [x] 5.5 Add `mocks/**/*.disabled` to `.gitignore` so a checkout is never committed in the down state
