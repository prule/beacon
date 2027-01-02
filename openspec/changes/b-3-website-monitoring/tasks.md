# Tasks

## 1. Website implementation

- [x] 1.1 Add tests to `Tests/BeaconTests/ProberTests.swift` for the defaults, UP, DOWN (status and network error), version and commit, either one alone, and a missing, invalid or failing `/version.json`
- [x] 1.2 Add the `website` engine and the built-in `Implementation` in `Sources/Beacon/Models/Models.swift`, and its branches in `Sources/Beacon/Probing/Prober.swift`

## 2. Mocks and docs

- [x] 2.1 Add a mock website under `mocks/`, in `scripts/mock-services.conf` and in `examples/local-mock-config.yaml`; check that it is served and toggles down
- [x] 2.2 Update `README.md`, `docs/local-testing.md`, `examples/sample-config.yaml` and `openspec/config.yaml`

## 3. Verification

- [x] 3.1 Run Verify (`CLAUDE.md`), or on Linux the parts that run there, leaving the rest to CI
- [ ] 3.2 Confirm the draft PR's CI checks are green
