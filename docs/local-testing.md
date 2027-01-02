# Testing Beacon against local mock endpoints

Beacon talks to services over HTTP, which normally means you need network access to something
real before you can see the board do anything. `mocks/` removes that: it is a set of static
payload files, one per implementation, served over localhost. You can bring services up and
down at will and watch the app react.

Everything here runs offline and touches nothing outside the repo (plus Beacon's own config in
`~/Library/Application Support/Beacon/`).

## Quick start

```bash
scripts/mock-server.sh          # terminal 1 — serves mocks/ on http://127.0.0.1:8099
scripts/build-app.sh --run      # terminal 2 — builds and launches Beacon.app
```

In the app: **Import / export config → Choose file…** → `examples/local-mock-config.yaml`,
then `⌘R`. Five applications appear, all UP, each with a version:

To add them by hand instead, the server's startup banner prints exactly what each service needs
in **Add application** — implementation, version and health paths, and the JSONPaths and UP
values where the implementation asks for them. Pass `--quiet` for just the base URLs.

| Application     | Implementation           | Version shown     |
| --------------- | ------------------------ | ----------------- |
| Checkout API    | Spring Boot Actuator     | `3.7.1`           |
| Web Storefront  | Plain text               | `4.12.0`          |
| Portfolio Site  | Website                  | `1.2.3 (abc1234)` |
| Search Indexer  | JSON + JSONPath          | `2.4.9`           |
| Payments Ledger | Custom (`custom.ledger`) | `ledger-v2.18.3`  |

Three are in Production and two in Staging, so the grouping controls have something to do.

## How the mock server works

There is no stub framework — `scripts/mock-server.sh` is a thin wrapper around
`python3 -m http.server`, bound to `127.0.0.1` so nothing is exposed on your network. **The URL
path is the file path:**

```
http://127.0.0.1:8099/checkout/actuator/health   →   mocks/checkout/actuator/health
```

Fixture files have an extension **only when the real path does**, so the served path matches the real
service path exactly with no rewriting. Without one, `Content-Type` comes back as
`application/octet-stream`, which is fine: `Prober` parses response bodies as text/JSON and
never looks at the header.

A path with no file behind it returns **404** — which is the whole basis of the down/up toggle.
A directory is the exception: without an `index.html` it returns a 200 listing, so the mock website's
health path is `/index.html`, not the `/` a real site uses.

Move the server with `--port 9000` or `BEACON_MOCK_PORT=9000`. The config file can't
interpolate, so if you change the port you must also edit the `baseURL`s in
`examples/local-mock-config.yaml`.

## Simulating an outage

`scripts/mock-toggle.sh` renames a service's fixtures to `<file>.disabled`, so the server has
nothing to serve:

```bash
scripts/mock-toggle.sh checkout down      # ⌘R → Checkout API is DOWN · HTTP 404
scripts/mock-toggle.sh checkout up        # ⌘R → back to UP with its version
scripts/mock-toggle.sh --all status       # what is up or down right now
scripts/mock-toggle.sh --all up           # put everything back
```

No server restart is needed — files are resolved per request, so the next `⌘R` sees the change.
Every action is idempotent; running `down` twice leaves the service down rather than mangling
anything. `mocks/**/*.disabled` is gitignored, so a half-toggled checkout never lands in a
commit — though `git status` will show the originals as deleted until you toggle back up.

`status` reports `partial` if only some of a service's files are disabled, which usually means
a previous run was interrupted. `--all up` fixes it.

## What each state exercises

- **DOWN via 404** — the toggle. Every engine treats a 404 as down: plain-text, website and generic
  JSON on the status code, Actuator because a 404 body is not Actuator JSON.
- **DOWN via unreachable** — stop the mock server entirely (Ctrl-C) and refresh. Beacon reports
  a connection error rather than an HTTP status, which is a different code path from the 404.
- **DEGRADED** — copy the supplied `OUT_OF_SERVICE` body over the healthy one:
  ```bash
  cp mocks/checkout/actuator/health.degraded mocks/checkout/actuator/health
  ```
  Restore it with `git checkout mocks/checkout/actuator/health`.
- **Version parsing** — edit any fixture and refresh; the new value shows on the card.
- **Detail sheet** — click a card to see the Actuator components roll-up and the raw
  health/version responses exactly as served.

## Adding another mock service

1. Create `mocks/<service>/` and put the payload files at the paths your endpoints use.

1. Add an application to `examples/local-mock-config.yaml` with
   `baseURL: "http://127.0.0.1:8099/<service>"`.

1. Describe it in `scripts/mock-services.conf` so the startup banner can tell people how to
   configure it — one `|`-separated line:

   ```
   service|implementation|versionPath|healthPath|versionJSONPath|healthJSONPath|upValues
   ```

   Leave the last three fields empty for implementations that need no JSONPath (Actuator, plain
   text); the banner then simply omits those lines.

1. Refresh. `mock-toggle.sh` picks the new service up automatically — it discovers services by
   listing the directories under `mocks/`.

The service folder name is just the first path segment of the base URL, so each mock is
self-contained. A service with no manifest line still works — it just prints its base URL and a
note that nobody has described it. The manifest deliberately lives in `scripts/`, not `mocks/`:
anything under `mocks/` is served over HTTP and gets renamed by `mock-toggle.sh down`.

## Known limits

- **Notifications don't fire on ad-hoc builds.** The down transition triggers
  `Notifier.serviceWentDown`, but delivery needs a properly signed bundle; the ad-hoc signature
  from `scripts/build-app.sh` never registers with the macOS notification centre. The rest of
  the down behaviour (card state, `Needs attention`, menu-bar count) works fine.
- **Static responses only.** No latency simulation, flapping, auth, or non-GET methods. A
  service is either fully up or fully 404.
- **`python3` is required** for the server. It comes with the Command Line Tools the build
  already needs; the fixtures themselves are server-agnostic if you'd rather serve them
  another way.
- **Plain HTTP** to `127.0.0.1` works because the bundle sets `NSAllowsArbitraryLoads` in
  `Resources/Info.plist` — the same reason Beacon can reach internal HTTP health endpoints.
