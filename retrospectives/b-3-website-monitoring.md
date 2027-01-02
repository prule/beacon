# Retrospective — B-3 (Website monitoring)

The three reviews were done inline by one agent, not by separate sub-agents, because the source change is about 40 lines.

## Caught by review

- **Uncovered scenario**: nothing tested that the Website form asks for no JSONPath. Added to the defaults test.
- **Not fixed**: **Test connection** puts a `v` before any version, so a site with only a commit reads `vabc1234` there. The prefix predates this item (a version such as `v7` already reads `vv7`), and the card and the detail view are right.

## Surprises

- The mock server answers `/` with a 200 directory listing when `index.html` is gone, so `mock-toggle.sh` could not take a website down at `/`. The mock uses `/index.html` instead.
- The first CI run failed the coverage gate at 64%: the text that describes the implementation in the sheets had no test. Added one.
- The engineering rules already define `/version.json` (`version`, `commit`, `builtAt`), in a newer version than the one vendored here. Beacon reads that shape.

## Spec drift

None.

## Shortcuts taken

None.

## Lessons

- A new built-in adds descriptive lines in `Models.swift` that count towards the coverage gate, so test them with the adapter.
- `Prober`, `JSONPath` and `Models` compile on Linux with a few shims, so the prober tests ran in the `swift:6.2` Docker image before CI, and `swift format` runs there as is. Everything that imports SwiftUI still needs macOS.
- The project's own git hooks were not registered in this clone, and they cannot pass on Linux without a Swift toolchain. CI on macOS is the check.
