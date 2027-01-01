# Beacon — Backlog

> Living document, outcome based. Each item is one PR. Work top to bottom.
> An item says **who** gets **what outcome** and **how we will know**. It does not say how to build it:
> the builder chooses the design, guided by the rules that [`CLAUDE.md`](CLAUDE.md) loads.
> When you start an item, set it to **In progress**; when it is finished, set it to **Done** and note the PR.
>
> Item ids (B-n) are never renumbered or reused. The order of this file, not the number, is the order
> of work.

## Status

| #   | Outcome                                                                                                  | Status      | PR  |
| --- | -------------------------------------------------------------------------------------------------------- | ----------- | --- |
| B-1 | Organise applications into separate tabs, each with its own sidebar, and mute a tab from the menu bar    | In progress | —   |
| B-2 | Import a configuration into a chosen tab (existing or new), choosing to replace or merge for that tab    | Ready       | —   |
| B-3 | Monitor websites with HTTP 2xx reachability on `/` and a consistent `/version.json` (version + git hash) | Ready       | —   |

______________________________________________________________________

## B-1 — Separate boards in tabs, with per-tab sidebar and mute

- **Outcome**: The user can organise applications into separate tabs (such as *Portfolio* and *Samples*), each with its own sidebar (`All applications`, `Needs attention`, and grouping by environment, team or group), and mute any tab so its services do not affect the menu bar count, failure dot, popover or down notifications.
- **Why now**: Keeping sample or local-mock services alongside real services in one flat list pollutes `All applications`, `Needs attention` and the menu bar whenever the mock server is offline.
- **We know it's done when**:
  - The user can create, rename, switch between and delete tabs in the main window.
  - Switching tabs updates both the main content and the sidebar (`All applications`, `Needs attention` and the environment/team/group list and counts) to show only that tab's applications.
  - The user can mute and unmute a tab; a muted tab's applications are excluded from the menu bar `up/total` count, red failure dot, menu bar popover and down notifications.
  - Tabs and their muted state persist across restarts and round-trip through config export/import.
  - Existing v1 configurations (without tabs) load cleanly into a default tab without data loss.
- **Not in this item**: Changing how import targets a tab (covered by B-2) or adding new probing adapters (covered by B-3).
- **Depends on**: None.

## B-2 — Tab-targeted import with replace or merge

- **Outcome**: When importing a configuration from a file or the clipboard, the user selects which tab to import into — either an existing tab or a new tab by name — and explicitly chooses whether to replace that tab's applications or merge into it, without affecting any other tab.
- **Why now**: Importing a portfolio config or a local mock config should drop straight into its own tab (or update it) without risking wiping other tabs.
- **We know it's done when**:
  - The import sheet requires choosing a target tab (any existing tab, or creating a new tab with a name) and explicitly choosing **Replace** or **Merge** for that tab.
  - Choosing **Replace** on a non-empty tab asks for confirmation, then replaces only that tab's applications while leaving all other tabs untouched.
  - Choosing **Merge** appends non-duplicate applications into the chosen tab, skips duplicates, merges any referenced custom implementations, and reports how many applications were added and skipped.
  - Importing into a new tab creates that tab, switches to it, and populates it with the imported applications.
  - Newly imported applications are checked automatically (or clearly queued for refresh).
- **Not in this item**: Exporting a single tab independently, or generating configs from external repositories.
- **Depends on**: B-1.

## B-3 — Consistent website monitoring with version and git hash

- **Outcome**: The user can monitor websites where HTTP 2xx on `/` means UP and a consistent `/version.json` payload (providing both a version number and a git hash) displays both on the card and detail view, while sites that do not serve `/version.json` yet still report UP with no version.
- **Why now**: Static sites and SPAs (like the portfolio web projects) need a simple, consistent contract so Beacon can show whether each site is up and which release/commit is live.
- **We know it's done when**:
  - Beacon offers a built-in website implementation (or equivalent first-class adapter) defaulting to health path `/` (2xx = UP, non-2xx or network error = DOWN) and version path `/version.json`.
  - When `/version.json` returns JSON containing a version and git commit hash, Beacon displays both (e.g. `1.2.3 (abc1234)`).
  - When `/version.json` returns only a version or only a commit hash, Beacon displays whichever is present.
  - When `/version.json` returns 404 or is not valid JSON, the service still reports UP as long as `/` returns 2xx, with version shown as `—`.
  - Unit tests cover UP, DOWN, version + commit, version-only, and missing `/version.json` responses.
- **Not in this item**: Adding `/version.json` generation to the individual web project repositories.
- **Depends on**: None.

______________________________________________________________________

## How to write an item

- **Outcome**: the change in the world, from the point of view of who gets it, such as the user.
- **Why now**: why it is at this point in the order.
- **We know it's done when**: observable checks. Each one needs a step someone can follow and see, or a test once there is a test runner.
- **Not in this item**: scope the builder must not pull in.
- **Depends on**: items that must be Done first.

## Not yet items

None yet.
