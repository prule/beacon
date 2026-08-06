## Context

`scripts/mock-server.sh` currently loops over `mocks/*/` and prints one line per service — name
and base URL — before `exec`ing `python3 -m http.server`. The information a person actually
needs to fill in **Add application** (implementation, version path, health path, and for the
JSON engines the JSONPaths and UP value list) exists today only in
`examples/local-mock-config.yaml` and in the fixture files themselves.

The script discovers services by listing directories, which is what lets `mock-toggle.sh` and
the "add another mock service" workflow stay zero-config. Whatever carries the new per-service
detail should preserve that: a service that nobody has described must still work.

## Goals / Non-Goals

**Goals:**
- Someone who runs the server can add every mock service to Beacon by hand, without opening
  another file.
- The details live next to the fixtures conceptually, but are declared once rather than
  duplicated in shell.
- A new mock service can describe itself in one line.
- The banner stays scannable and does not bury the request log.

**Non-Goals:**
- Generating the banner *from* `examples/local-mock-config.yaml` (see below).
- Teaching the script anything about Beacon's config format or validating what it prints.
- Changing what is served, or how `mock-toggle.sh` works.

## Decisions

### A manifest file, not hardcoded strings and not the example config

Per-service details go in a plain, line-oriented manifest that the script reads and formats.

Alternatives considered:

- **Hardcode a `case` per service in the script.** Fewest files, but the script stops being
  generic: adding a mock means editing shell, and the banner silently rots when a fixture path
  changes.
- **Parse `examples/local-mock-config.yaml`.** Tempting — it is the same data, already correct —
  but it means a YAML parser in bash (or a Python one-liner reaching into a file the script has
  no other reason to know about), and it inverts the dependency: the example config is one
  possible config, not the definition of what the mocks are. It also breaks the moment someone
  edits the config for a different port or trims an application.
- **A manifest file.** One line per service, read with plain `while IFS='|' read`. The script
  stays a formatter.

### The manifest lives outside `mocks/`

It goes next to the scripts that consume it, **not** under `mocks/`. Two concrete reasons:
anything inside `mocks/` is served over HTTP (a stray `/checkout/beacon-hints` endpoint), and
`mock-toggle.sh` renames *every* file under a service directory, so a manifest there would be
disabled along with the fixtures and would skew its `(N served, M disabled)` counts.

Format: `#`-comment lines and blank lines ignored, then pipe-separated fields —

```
service|implementation|versionPath|healthPath|versionJSONPath|healthJSONPath|upValues
```

Pipe rather than tab (survives copy-paste and editors that eat tabs) and rather than whitespace
(the UP value list contains spaces). Trailing fields may be empty: Actuator and plain-text
services leave the last three blank, and the script omits the corresponding lines.

### The banner prints a block per service, with the base URL first

Each service gets its URL line followed by indented `label  value` lines for only the fields it
actually has. The empty-field rule is what makes the Actuator entry read as "no JSONPath needed"
without saying so — it simply has no JSONPath lines, mirroring how the app's own form adapts to
the chosen implementation.

Four services × up to six lines is a taller banner than today's four lines. That is acceptable
for a command run once per session, but the script gains `--quiet` to print just the base URLs
for anyone who wants the old brevity or is restarting the server repeatedly.

### Undescribed services degrade, they do not fail

A directory under `mocks/` with no manifest line still prints its name and base URL, followed by
a short note that it has no entry and where to add one. A manifest line naming a service that
does not exist is ignored. The script must never exit non-zero because of the manifest — its job
is to serve files.

## Risks / Trade-offs

- **The manifest drifts from the fixtures and the example config** → it is one line per service
  in a file whose only purpose is this banner, and `docs/local-testing.md` folds "add your line"
  into the add-a-service steps. Drift stays possible; nothing verifies the printed paths resolve.
  Accepted as the cost of not parsing the config.
- **A taller banner scrolls the first requests off a short terminal** → `--quiet` exists, and the
  block is printed before `exec`, so nothing interleaves with the log.
- **Pipe-separated parsing is brittle if a value ever contains `|`** → no current field does; the
  format is documented in the manifest's own header comment.

## Migration Plan

Additive. The script's existing behaviour is a subset of the new output (`--quiet`), so nothing
that depends on it breaks.
