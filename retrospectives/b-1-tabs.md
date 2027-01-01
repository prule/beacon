# Retrospective — B-1 (Tabs)

## Caught by review

- **Markdown formatting (`mdformat`)**: `BACKLOG.md` status column alignment and blank lines before lists in `openspec/changes/b-1-tabs/design.md` and `specs/tabs/spec.md` needed formatting to pass `mdformat --check`. Fixed by running pinned `mdformat@1.0.0` with `mdformat-gfm==1.0.0`.
- **SwiftUI `Tab` name collision**: Avoided naming the model type `Tab` because SwiftUI on macOS 15+ defines `SwiftUI.Tab`; named it `BoardTab` instead.
- **Test coverage and isolation**: Added an optional `directory: URL?` parameter to `ConfigStore` and `AppStore` so persistence-across-restarts tests write to a temporary directory rather than `~/Library/Application Support/Beacon`.

## Surprises

- **`mdformat` failed on `openspec/changes/b-1-tabs/design.md` in first CI run**: Even after manually adding blank lines before most lists, `mdformat` expected blank lines around six additional list/block transitions in `design.md`. Running `uvx --with mdformat-gfm==1.0.0 mdformat@1.0.0` fixed it immediately.
- **Swift Testing `#expect` macro rejects inline `mutating` struct calls**: Calling `#expect(!board.renameTab(...))` and `#expect(board.selectTab(...))` failed to compile on macOS because `#expect` captures the receiver by value (`$0`). Fixed by binding the boolean return values to `let` constants before `#expect`.

## Spec drift

None.

## Shortcuts taken

None.

## Lessons

- Always run pinned `mdformat` on new/edited Markdown files (including OpenSpec change artifacts) before pushing to CI, rather than formatting by hand.
- In Swift Testing suites, never call `mutating` methods on value types directly inside `#expect(...)` — bind the result first.
- Because the Linux dev environment has no SwiftUI/AppKit toolchain, the macOS CI runner (`./run verify`) verified lint, build, unit tests, and the 80% coverage gate; visual UI verification on macOS (`./run dev` / `./run install-macos`) remains for the user before/after merge.
