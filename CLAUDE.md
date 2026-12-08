# Beacon

A native macOS dashboard that shows the health and version of configured services. Each application is paired with an implementation (Actuator, plain text, JSON + JSONPath, or a custom one defined in-app) that reads those values. The product description and domain model are in `openspec/config.yaml`.

## Commands

```bash
./run setup      # once per clone: registers .githooks (pre-commit formats, pre-push verifies)
./run dev        # build a debug build/Beacon.app and launch it
./run build      # release build/Beacon.app
./run test       # format, lint, swift test (Swift Testing; no network, HTTP is stubbed)
./run verify     # lint, build build/Beacon.app, test (the done-check)
./run format     # swift format in place
./run mocks      # local mock services on 127.0.0.1:8099 (see docs/local-testing.md)
./run coverage   # coverage/lcov.info
```

Done means `./run verify` passes. Agents never format code by hand: the pre-commit hook does it.

## Conventions

Follow the engineering constitution in `docs/constitution/`:

- `principles/README.md`: universal, always apply
- `patterns/README.md`: conditional, so check "when not to use this"
- `technologies/README.md`: the default stack
- `documentation/README.md`: what to document, and where
- `workflow/README.md`: how every task is carried out

Read the five index files at the start of any task that changes code or design. Open individual files when a decision depends on them. Say so before deviating.

`docs/constitution/` is vendored from github.com/prule/principles. **Never edit it here.** Change it upstream, then pull with `git subtree pull --prefix docs/constitution constitution main --squash`.

**Where these docs and the code disagree, the code is the truth about what exists.** If a path, command, name or convention described here doesn't match the code, follow the code, say so, and fix the doc in the same change. Rules are different: when code breaks a rule in the constitution or under Boundaries, point it out rather than copy it.

`openspec/` holds the specs and change proposals. Behaviour is specified before it's implemented. Git: never commit to `main`. Use a `<type>/<slug>` branch, Conventional Commits, a PR and a squash-merge. Exception: merge a PR that adds or pulls `docs/constitution/` with a merge commit, because a squash removes the `git-subtree-split` line that `git subtree pull` needs.

## Boundaries

Beacon follows `technologies/macos-native.md` as written: SwiftPM only (never an `.xcodeproj` or `xcodebuild`), Swift 6 mode, no third-party dependencies unless a proposal makes the case, thin views over tested structs. What it adds here:

- New adapter: add an `AdapterEngine` case and a branch in `Prober.readHealth` / `readVersion`, plus tests in `Tests/BeaconTests/ProberTests.swift`.
- `configurable-macos-service-dashboard/` is the original design hand-off. It's reference only, so don't edit it.

## Quality gates

- Format and lint: swift-format (`.swift-format`), run by `./run lint` and the pre-commit hook
- Types: the Swift compiler
- Tests and coverage: Swift Testing; `./run coverage` writes lcov
- Enforcement: the pre-push hook runs `./run verify`, which builds the bundle and runs the tests. There is no CI build, because every check needs macOS. The only workflow is release-please, which runs on Linux (`technologies/quality-gates.md`; first decided in `docs/adr/0002-local-verification-instead-of-ci.md`)
- Static analysis: skipped, because the SonarQube server has no Swift analyser
- Dependencies: Renovate. Nothing checks its pull requests, so check one out and run `./run verify` before you merge it.

## Releasing

release-please sets the version (`documentation/commits.md`): on every push to `main` its workflow opens or updates a release PR, and merging that PR bumps `CFBundleShortVersionString` in `Resources/Info.plist` from the Conventional Commits since the last release, writes `CHANGELOG.md` and tags the release. Never bump the version by hand. `scripts/build-app.sh` sets `CFBundleVersion` to the git commit, and the About panel shows it in brackets after the version (`technologies/about.md`).

Unsigned for distribution: the bundle is ad-hoc signed, which is enough on the developer's own Mac. Before anyone else runs it, add a Developer ID signature and notarisation (`technologies/macos-native.md`).

## Deviations from the constitution

None. A native SwiftUI app with no CI and no e2e suite is the constitution's default for a macOS-only tool (`technologies/macos-native.md`). `docs/adr/0001-native-swiftui-app.md` and `docs/adr/0002-local-verification-instead-of-ci.md` record how Beacon got there, before the constitution said so.
