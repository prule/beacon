# Beacon

A configurable macOS service dashboard. Each application on the board is paired with an
**implementation** that knows how to read a version string and a health state out of that
service's responses. Beacon checks each service on its own, every 15 minutes by default, and
Refresh all checks every service at once.

Built as a native SwiftUI app with no external dependencies, from the design bundle in
`configurable-macos-service-dashboard/`.

## Build and run

```bash
./run build                     # release build → build/Beacon.app
./run install-macos             # pull, build, then install into ~/Applications (quit Beacon first)
./run dev                       # faster debug build/Beacon.app, then launch
swift build && swift run        # runs without a bundle (no menu-bar item, no notifications)
```

Only the Command Line Tools are required to build; there is no Xcode project. The checks also need `uv` and `pnpm`.

## Development

```bash
./run setup      # once per clone: enables the git hooks
./run dev        # build a debug Beacon.app and launch it
./run test       # format, lint, tests
./run verify     # lint, build, tests with the coverage gate
```

CI runs `./run verify` on every pull request ([ADR 0003](docs/adr/0003-verify-pull-requests-on-macos.md)).
The pre-commit hook formats staged Swift files, and the pre-push hook runs `./run verify`.
Run `./run` with no arguments to see every task.

## Try it locally

`mocks/` holds static payloads for five fake services — one per implementation — so the whole
board can be exercised with no network access.

```bash
scripts/mock-server.sh                    # serves mocks/ on http://127.0.0.1:8099
scripts/build-app.sh --run                # in another shell
```

Then **Import / export config → Choose file…** and pick `examples/local-mock-config.yaml`.
Press `⌘R` and all five applications report UP with a version. To add them by hand instead, the
server prints the implementation and paths each one needs on startup.

Each URL path maps straight onto a file: `http://127.0.0.1:8099/checkout/actuator/health` is
`mocks/checkout/actuator/health`. Use `--port` (or `BEACON_MOCK_PORT`) to move the server, and
edit the `baseURL`s in the config to match.

To simulate an outage, rename a service's fixtures away so the endpoints 404:

```bash
scripts/mock-toggle.sh checkout down      # ⌘R → Checkout API shows DOWN · HTTP 404
scripts/mock-toggle.sh checkout up        # ⌘R → back to UP with its version
scripts/mock-toggle.sh --all status       # what is currently up or down
```

No server restart is needed — files are resolved per request. `mocks/checkout/actuator/health.degraded`
is an `OUT_OF_SERVICE` body you can copy over `health` to see the DEGRADED state.

See [`docs/local-testing.md`](docs/local-testing.md) for how the fixtures are laid out, which
states each scenario exercises, and how to add a mock service of your own.

## What's in the window

- **Tabs** — organise applications into separate boards (such as *Portfolio* and *Samples*), each
  with its own sidebar. Create, rename, mute, or delete tabs from the tab bar. Muting a tab hides
  its services from the menu bar count, failure indicator, popover, and down notifications.
- **Grid / Table** — the same data as a dense card grid or a compact table, switched from the
  toolbar or the Dashboard menu.
- **Grouping** — by environment, team, or a custom group you assign per application. `SWITCH`
  in the sidebar cycles between them.
- **Views** — all applications, or just the ones needing attention.
- **Detail sheet** — click any card or row for stats, 24h uptime, check history, the resolved
  configuration, Actuator health components, and the raw health/version responses.
- **Menu bar** — a status item showing `up/total` with a red dot when anything is failing, and
  a popover listing what needs attention.
- **Notifications** — one notification when a service transitions into DOWN.
- **Import / export** — export the whole configuration as JSON or YAML, and import into any
  existing tab or a new tab (choosing **Merge** or **Replace** for that tab without affecting
  other tabs).
- **About and Send Feedback** — in the Beacon menu and as ⓘ and speech-bubble buttons in the
  popover. Feedback goes to a Google Form with the app version; the email field is optional.

Keyboard: `⌘R` refresh all, `⌘N` add application, `⌘T` new tab, `⇧⌘I` import/export.

## Implementations

| Implementation           | Health                                                                                                                                                                        | Version                                                                                          |
| ------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| **Spring Boot Actuator** | `$.status` from `/actuator/health`, including the `components` roll-up. `OUT_OF_SERVICE` renders as DEGRADED. A 503 body is still parsed, which is how Actuator reports DOWN. | `$.build.version`, falling back to `$.git.tags[0]` and `$.version`                               |
| **Plain text**           | any 2xx is UP                                                                                                                                                                 | the response body, trimmed                                                                       |
| **Website**              | any 2xx from `/` is UP                                                                                                                                                        | `version` and `commit` from `/version.json`, shown as `1.2.3 (abc1234)`, or whichever is present |
| **JSON + JSONPath**      | a JSONPath you supply per application, matched against your UP value list                                                                                                     | a JSONPath you supply per application                                                            |
| **Custom**               | defined in-app: name, default paths, JSONPaths, and the UP / DEGRADED / DOWN value lists                                                                                      | same                                                                                             |

Values that match none of the configured lists fall back to a well-known vocabulary
(`up/ok/healthy/green`, `degraded/warn/amber/partial`, `down/red/halted`).

### Adding a new implementation in code

Adapters are data, not classes. To add a new engine:

1. Add a case to `AdapterEngine` in `Sources/Beacon/Models/Models.swift`.
1. Add the branch to `readHealth` and `readVersion` in `Sources/Beacon/Probing/Prober.swift`.
1. Add a static `Implementation` for it and list it in `Implementation.builtIns`.

The add-application form, the implementations sheet and the config format pick it up with no
further changes — the form's endpoint fields come from `Implementation.formFields`.

Users can also define a custom implementation entirely in the app (Implementations → New
implementation), which is stored with the config and needs no code.

### JSONPath support

A deliberate subset: `$`, `.key`, `['key with spaces']`, `[0]`, and chains of those —
`$.build.version`, `$.git.tags[0]`. Wildcards, filters, slices and recursive descent are not
supported.

## Configuration on disk

`~/Library/Application Support/Beacon/`

- `config.json` — applications, custom implementations, view settings
- `history.json` — the last 200 check results per application
- `last-results.json` — the most recent result per application, so the board is populated at launch

`examples/sample-config.yaml` is a commented starting point; load it from the import sheet.
`examples/local-mock-config.yaml` does the same for the local mock server (see **Try it locally**).

## Layout

```
Sources/Beacon/
  BeaconApp.swift          # scenes: main window + MenuBarExtra, menu commands
  Models/Models.swift      # applications, implementations, results, settings
  Models/AppStore.swift    # state, grouping/filtering, checking, persistence
  Probing/Prober.swift     # HTTP + per-engine interpretation
  Probing/JSONPath.swift   # the JSONPath subset
  Config/ConfigCodec.swift # JSON + YAML import/export
  Notifications/           # down notifications
  UI/                      # window, grid, table, and the four sheets
```

## Notes

- Notifications and a stable app identity need the bundle, so use `scripts/build-app.sh`
  rather than `swift run` when testing them. The build script ad-hoc signs the bundle.
- The bundle allows plain HTTP, since internal health endpoints frequently are not HTTPS.
- Refresh intervals resolve from a hierarchy; the most specific wins: the service's own interval
  (Add/Edit application → Refresh), then its group's, team's and environment's override, then the
  global interval (Import/export config → REFRESH; default 15 minutes). Beacon looks for due services
  every 30 seconds while it runs.
