# Design

## Context

Adapters are data: an `AdapterEngine` case, a branch in `Prober.readHealth` and `readVersion`, and an `Implementation` in `builtIns`. The forms and sheets pick up a new one by themselves. Every view shows `CheckResult.version` as one string, or `—` when it is nil.

## Goals / Non-Goals

**Goals:** one more built-in on the existing path, with no new fields on the application or the check result.

**Non-Goals:** configurable JSON keys (JSON + JSONPath covers other shapes), and generating `/version.json`.

## Decisions

- **A new engine, not a preset of `json`.** The `json` engine reads one JSONPath for the version, so it cannot join two values or fall back to either. Extending `ValueMapping` with a commit path would add a field to the persisted config and the custom-implementation form that nobody asked for.
- **The keys are `version` and `commit`.** That is what `write-version.sh` in the engineering rules writes. It writes an empty string for a value it cannot find, so an empty value counts as absent.
- **The commit is shown as served.** `write-version.sh` already shortens it, and may add `-dirty`.
- **A non-2xx `/version.json` is ignored**, even when its body is JSON, so an API-style error page is never read as a version. An SPA that answers 200 with its HTML shell fails to parse as JSON and gives no version.
- **Health shares the plain-text branch**, because the rule is the same.
- **The mock website's health path is `/index.html`.** Python's file server answers `/` with a 200 directory listing once `index.html` is renamed, so `mock-toggle.sh` could not take `/` down.

## Risks / Trade-offs

- A long version plus commit can be cut short on a narrow card → the detail view scales the text, and the raw response is there too.
