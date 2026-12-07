# 0001. Native SwiftUI app, built with SwiftPM only

Date: 2026-12-08
Status: Accepted

## Context

Beacon is a macOS service dashboard. Its core requirements are a menu-bar status item with a popover, a main window, and system notifications when a service goes down. It also makes HTTP calls to arbitrary internal hosts, which a browser would block on CORS. That is the "genuine desktop needs — OS integration, a system tray" case in `docs/constitution/technologies/packaging.md`. The app was built natively from the start; this ADR records that decision after the fact.

Options considered:

- **PWA**: rejected. A web app has no menu-bar item or native notification flow, and CORS blocks it from probing other people's services.
- **Tauri**: rejected. It would bring in a Rust toolchain and a web frontend to wrap what is a small, macOS-only tool. The constitution's "Deviate when" clause covers an app that needs deep platform APIs throughout.
- **Native SwiftUI + AppKit, Swift Package Manager, no Xcode project**: chosen. No dependencies, and it builds and tests with only the Command Line Tools.

## Decision

We will build Beacon as a native SwiftUI/AppKit app (macOS 14+), with an SwiftPM executable target and a Swift Testing target. There will be no `.xcodeproj` and no `xcodebuild`. `scripts/build-app.sh` assembles and ad-hoc signs `build/Beacon.app` around the executable. There are no third-party dependencies.

## Consequences

- Easier: menu-bar, notification and window APIs are available directly. The app is small and quick to start, and needs no toolchain beyond the Command Line Tools.
- Harder: macOS only. The constitution's TypeScript, React, oxlint, Vitest and Playwright defaults don't apply, so Swift equivalents are used instead (swift-format, Swift Testing). The local SonarQube Community server has no Swift analyser.
- Accepted: the compliance audit's frontend criteria (PWA, pnpm, TypeScript, Serenity/JS e2e) don't apply.
- Revisit if Beacon ever needs to run on Windows, Linux or the web.
