# Beacon

A native macOS dashboard that shows the health and version of configured services. Each application is paired with an implementation (Actuator, plain text, JSON + JSONPath, or a custom one defined in-app) that reads those values. The product description and domain model are in `openspec/config.yaml`.

## Commands

```bash
./run setup      # once per clone: registers .githooks (pre-commit formats, pre-push verifies)
./run verify     # lint, build, test (the done-check)
./run test       # swift test (Swift Testing; no network, HTTP is stubbed)
./run format     # swift format in place
./run app --run  # build build/Beacon.app and launch it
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

Read the four index files at the start of a task. Open individual files when a decision depends on them. Say so before deviating.

`docs/constitution/` is vendored from github.com/prule/principles. **Never edit it here.** Change it upstream, then pull with `git subtree pull --prefix docs/constitution constitution main --squash`.

`openspec/` holds the specs and change proposals. Behaviour is specified before it's implemented. Git: never commit to `main`. Use a `<type>/<slug>` branch, Conventional Commits, a PR and a squash-merge. Exception: merge a PR that adds or pulls `docs/constitution/` with a merge commit, because a squash removes the `git-subtree-split` line that `git subtree pull` needs.

## Boundaries

- SwiftPM only. Never add an `.xcodeproj` and never use `xcodebuild`. Keep it free of third-party dependencies unless a proposal makes the case.
- New adapter: add an `AdapterEngine` case and a branch in `Prober.readHealth` / `readVersion`, plus tests in `Tests/BeaconTests/ProberTests.swift`.
- `configurable-macos-service-dashboard/` is the original design hand-off. It's reference only, so don't edit it.

## Deviations from the constitution

- Native SwiftUI app via SwiftPM, not a React PWA: `docs/adr/0001-native-swiftui-app.md`
- No GitHub Actions. The pre-push `./run verify` is the gate: `docs/adr/0002-local-verification-instead-of-ci.md`
- swift-format instead of Prettier/oxlint, Swift Testing instead of Vitest, and no e2e suite (all follow from 0001)
- No SonarQube, because the local Community server has no Swift analyser
- Swift 5 language mode until a strict-concurrency migration is done

These are also recorded in `openspec/config.yaml`.
