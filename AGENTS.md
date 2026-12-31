# Beacon

A native macOS dashboard that shows the health and version of configured services. Each application is paired with an implementation (Actuator, plain text, JSON + JSONPath, or a custom one defined in-app) that reads those values. The product description and domain model are in `openspec/config.yaml`.

## Commands

```bash
./run setup      # once per clone: registers .githooks (pre-commit formats, pre-push verifies)
./run dev        # build a debug build/Beacon.app and launch it
./run build      # release build/Beacon.app
./run install-macos  # pull, build, then install into ~/Applications
./run test       # format, lint, swift test (Swift Testing; no network, HTTP is stubbed)
./run verify     # lint, build build/Beacon.app, test with the coverage gate (the done-check)
./run format     # swift format and mdformat in place
./run mocks      # local mock services on 127.0.0.1:8099 (see docs/local-testing.md)
./run coverage   # tests, then the coverage gate; writes coverage/lcov.info
```

Done means `./run verify` passes. When only Markdown or workflow files changed since `origin/main`, `./run verify` runs just the Markdown check ("Light checks" in `docs/rules/README.md`), and CI skips a Markdown-only pull request. Agents never format code by hand: the pre-commit hook does it.

## Process

Before you start a backlog item, read [`docs/rules/process/backlog-item.md`](docs/rules/process/backlog-item.md) and follow it. The items are in [`BACKLOG.md`](BACKLOG.md). This project differs in these ways:

- **Verify**: `./run verify` only (SonarQube is skipped because it has no Swift analyser).

## Conventions

Follow the engineering rules, loaded here from `docs/rules/`. Say so before deviating.

If your tool does not expand the `@` lines below, open and read each of those files before you start.

@docs/rules/rules/core.md
@docs/rules/rules/security.md
@docs/rules/rules/testing.md
@docs/rules/rules/docs.md
@docs/rules/rules/swift.md
@docs/rules/rules/app.md

`docs/rules/` is vendored from github.com/prule/engineering-rules. **Never edit it here.** Change it upstream, then pull with `git subtree pull --prefix docs/rules https://github.com/prule/engineering-rules.git main --squash`. A PR that pulls it gets a merge commit, not a squash, so the `git-subtree-split` line survives for the next pull.

**Where these docs and the code disagree, the code is the truth about what exists.** If a path, command, name or convention described here doesn't match the code, follow the code, say so, and fix the doc in the same change. Rules are different: when code breaks a rule in `docs/rules/` or under Boundaries, point it out rather than copy it.

`openspec/` holds the specs and change proposals. Behaviour is specified before it's implemented. Git: never commit to `main`. Use a `<type>/<slug>` branch, Conventional Commits, a PR and a squash-merge. Exception: merge a PR that pulls `docs/rules/` with a merge commit, because a squash removes the `git-subtree-split` line that `git subtree pull` needs.

## Boundaries

Beacon follows `swift.md` as written: SwiftPM only (never an `.xcodeproj` or `xcodebuild`), Swift 6 mode, no third-party dependencies unless a proposal makes the case, thin views over tested structs. What it adds here:

- New adapter: add an `AdapterEngine` case and a branch in `Prober.readHealth` / `readVersion`, plus tests in `Tests/BeaconTests/ProberTests.swift`.
- `configurable-macos-service-dashboard/` is the original design hand-off. It's reference only, so don't edit it.

## Quality gates

- `./run lint`: swift-format (`.swift-format`; the pre-commit hook formats with it), shellcheck, mdformat, and jscpd for duplicated code. Needs `uv` and `pnpm`; versions are pinned in `run`
- Types: the Swift compiler, with warnings as errors
- Tests and coverage: Swift Testing. `./run verify` fails when under 80% of the lines changed since `origin/main` are covered, leaving out the SwiftUI views and `BeaconApp.swift`
- Enforcement: the pre-push hook runs `./run verify`, which builds the bundle and runs the tests. CI runs the same check on every pull request, on a macOS runner (`docs/adr/0003-verify-pull-requests-on-macos.md`)
- Static analysis: skipped, because the SonarQube server has no Swift analyser
- Dependencies: Renovate. Minor and patch updates merge themselves once CI passes; review majors.

## Releasing

release-please sets the version (`core.md`): on every push to `main` its workflow opens or updates a release PR, and merging that PR bumps `CFBundleShortVersionString` in `Resources/Info.plist` from the Conventional Commits since the last release, writes `CHANGELOG.md` and tags the release. Never bump the version by hand. `scripts/build-app.sh` sets `CFBundleVersion` to the git commit, and the About panel shows it in brackets after the version (`app.md`).

Unsigned for distribution: the bundle is ad-hoc signed, which is enough on the developer's own Mac. Before anyone else runs it, add a Developer ID signature and notarisation (`swift.md`).

## Deviations from the rules

None. A native SwiftUI app with no e2e suite is the default for a macOS-only tool (`swift.md`); `docs/adr/0001-native-swiftui-app.md` records how Beacon got there, before the rules said so.

## Not yet aligned with the rules

These predate the switch to the engineering rules. They are gaps to close, not choices; do not copy them.

- No `.editorconfig`.
