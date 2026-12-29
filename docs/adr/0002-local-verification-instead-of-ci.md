# 0002. Local verification instead of GitHub Actions CI

Date: 2026-12-08
Status: Superseded by [0003](0003-verify-pull-requests-on-macos.md)

## Context

The constitution treats CI as the enforcement point (`technologies/quality-gates.md`), and the sibling projects run GitHub Actions. Beacon can only build on a macOS runner, because it needs AppKit and SwiftUI. Beacon is a single-developer tool, and we want to keep it from using the account's GitHub Actions minutes. (While the repository is public, GitHub's standard runners are free, so this matters most if the repository goes private or the account's billing changes.)

Options considered:

- **GitHub Actions on `macos-15`** (what `clipboard` does): rejected, to keep it from using Actions minutes.
- **Actions on Linux only**: not possible, since the app doesn't build without AppKit.
- **Local git hooks**: chosen. Every push runs the same lint, build and test steps a CI job would.

## Decision

We will not add GitHub Actions workflows. `./run verify` (lint, build, test) is the done-check, and the `pre-push` hook runs it, so nothing reaches the remote without passing. The `pre-commit` hook formats the staged Swift files. Each clone registers the hooks once with `./run setup`.

## Consequences

- Easier: no Action minutes are spent and there is no workflow to maintain. Feedback comes before the push rather than after.
- Harder: enforcement depends on each clone having run `./run setup`, and `git push --no-verify` skips it. A pull request opened from somewhere else (for example the GitHub web editor or Renovate) is not checked, so check out and verify Renovate PRs locally before merging them.
- Revisit if more people start contributing, or if macOS runner minutes stop being a concern.
