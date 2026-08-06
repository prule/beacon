## Context

Beacon probes each application over HTTP: it GETs `baseURL + versionPath` and `baseURL + healthPath` in parallel and interprets the bodies according to the selected implementation (`builtin.actuator`, `builtin.plain`, `builtin.json`, or a custom JSON mapping). `Prober` parses bodies as JSON purely from the response text — it does not inspect `Content-Type` — and treats a transport failure on the health call as `.down`, while a non-2xx status is `.down` for plain-text and generic-JSON engines (Actuator deliberately still parses a 503 body).

That means a plain static file server is a sufficient mock backend: the only thing an endpoint needs is to return the right bytes at the right path, and to 404 (or vanish) when we want the service to look down. No stub framework or process-level HTTP logic is required.

## Goals / Non-Goals

**Goals:**
- One command to bring up realistic endpoints for every built-in implementation plus a custom mapping.
- A drop-in Beacon config pointing at those endpoints, importable from the Import/export sheet.
- A deterministic way to flip a single service between up and down to exercise the down state and the "service went down" notification.
- Zero new build/runtime dependencies for the app itself.

**Non-Goals:**
- Simulating latency, flapping, partial degradation over time, or auth.
- Serving dynamic responses or honouring HTTP methods other than GET.
- Any change to `Sources/Beacon` — this is fixtures and developer scripts only.

## Decisions

### Static files served by `python3 -m http.server`, not a custom HTTP stub

The URL path maps 1:1 onto a file path under `mocks/`, so `http://127.0.0.1:8099/checkout/actuator/health` is served from `mocks/checkout/actuator/health`. Files are stored **without extensions** so the served URL matches the real service path exactly and no rewriting layer is needed.

Alternatives considered: a small Swift/Node stub server (more code to maintain, needs a build step); `npx serve` (adds a Node dependency); nginx/Caddy (installation burden). `python3` ships with the macOS command line tools already required to build the app, and `http.server` gives directory-relative static serving plus a 404 for missing files — exactly the two behaviours we need.

`Content-Type` for extension-less files will be `application/octet-stream`. This is fine: `Prober` parses bodies as text/JSON regardless of the header.

### Directory layout: one folder per mock service

```
mocks/
  checkout/actuator/health        # actuator UP, with components
  checkout/actuator/info          # $.build.version
  storefront/version              # plain text "4.12.0"
  storefront/health               # empty 200 body
  search/info                     # $.build.version
  search/health                   # $.status = "UP"
  ledger/status                   # $.release.tag + $.state.overall = "green"
```

Service folder name = the first path segment of `baseURL`, so a service is trivially identified by name in the toggle script and additions are self-contained. A `degraded` variant is kept alongside as `checkout/actuator/health.degraded` so a reviewer can swap in a non-UP body by hand.

### Down simulation by renaming to a `.disabled` suffix

`scripts/mock-toggle.sh <service> down` renames every served file under `mocks/<service>/` to `<file>.disabled`; `up` renames them back. A missing file makes `http.server` return 404, which `Prober` reads as `.down` for plain-text and JSON engines, and — because a 404 body is not Actuator JSON — as `.down` for the Actuator engine too (`exchange.isFailure` branch). No server restart is needed since files are resolved per request.

Alternatives considered: stopping the server (kills *all* services, and produces a connection-refused rather than a per-service outage); moving files to a sibling `mocks/.disabled/` tree (equivalent, but the suffix keeps the file adjacent and obvious in `git status`). The suffix is chosen so `mocks/**/*.disabled` can be gitignored or simply never committed in the down state.

`status` prints per-service up/down by testing for the presence of the `.disabled` files, and `--all status` prints the table for every service.

### Config lives in `examples/local-mock-config.yaml`

It mirrors the structure of the existing `examples/sample-config.yaml` (same `version: 1`, `settings`, `implementations`, `applications` keys and the `custom.ledger` implementation) with `baseURL` values rewritten to `http://127.0.0.1:8099/<service>`. Keeping the sample config untouched preserves it as the documentation-facing example while the mock config stays purely functional.

Port 8099 is the default and is overridable (`--port`, or `BEACON_MOCK_PORT`); the config hardcodes 8099 since the config file cannot interpolate. Bind address is `127.0.0.1` so the fixtures are never exposed on the LAN.

### App Transport Security

The mock server is plain HTTP on localhost. macOS ATS permits `http://127.0.0.1` for local connections in most configurations, but if the built app refuses the request, the fallback documented in the README is to add `NSAllowsLocalNetworking` to `Resources/Info.plist`. This is verified during implementation rather than assumed.

## Risks / Trade-offs

- **`python3` not present on a clean machine** → the server script checks for `python3` up front and exits with an actionable message (`xcode-select --install`); the fixtures themselves are server-agnostic and can be served by any static file server.
- **ATS blocks cleartext localhost requests from the packaged app** → verified as an implementation task; mitigation is a documented `NSAllowsLocalNetworking` Info.plist entry, applied only if the check fails.
- **Toggle leaves files renamed after an interrupted session** → `mock-toggle.sh --all up` restores everything, and `status` makes the current state visible; the down state is also plainly visible in `git status`.
- **Extension-less files serve as `application/octet-stream`** → acceptable because `Prober` ignores `Content-Type`, but it means the fixtures are not a faithful test of content-negotiation behaviour. Noted, not solved.
- **Port 8099 already in use** → the server script reports the bind failure and the `--port` flag is available; the checked-in config must then be edited to match.

## Migration Plan

Purely additive: new files only. Rollback is deleting `mocks/`, the two scripts, and the example config.
