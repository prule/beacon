# 0003. Verify pull requests on a GitHub macOS runner

Date: 2026-12-29
Status: Accepted. Supersedes [0002](0002-local-verification-instead-of-ci.md)

## Context

ADR 0002 kept every check local to save GitHub Actions minutes. It noted that standard runners are free while the repository is public, which it still is. Local hooks do not cover pull requests made elsewhere: nothing checked Renovate's, so each one needed a checkout on a Mac, and Renovate's automerge could never run.

## Decision

`.github/workflows/ci.yml` runs `./run verify` on a standard macOS runner for every pull request. The git hooks stay as they are, for feedback before the push.

## Consequences

- Easier: every pull request is checked, whether or not the clone ran `./run setup`. Renovate merges minor and patch updates itself once the check passes.
- Harder: there is a workflow and a runner image to keep current.
- Revisit if the repository goes private, because macOS minutes are then billed.
