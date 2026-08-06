## 1. Manifest

- [x] 1.1 Create `scripts/mock-services.conf` with a header comment naming the fields and the `|` separator
- [x] 1.2 Add one line per existing mock service — `checkout` (Spring Boot Actuator), `storefront` (Plain text), `search` (JSON + JSONPath), `ledger` (custom mapping) — with the paths, JSONPaths and UP values matching `examples/local-mock-config.yaml`
- [x] 1.3 Leave the JSONPath and UP-value fields empty for the Actuator and plain-text entries

## 2. Banner

- [x] 2.1 Read the manifest in `scripts/mock-server.sh` with `while IFS='|' read`, skipping `#` comments and blank lines; tolerate the file being absent or unreadable
- [x] 2.2 For each directory under `mocks/`, print the base URL, then indented `label  value` lines for the implementation, version path and health path
- [x] 2.3 Print the version JSONPath, health JSONPath and UP value lines only when those fields are non-empty
- [x] 2.4 For a directory with no manifest entry, print name and base URL plus a note saying to add a line to `scripts/mock-services.conf`; ignore manifest entries with no matching directory
- [x] 2.5 Add `--quiet` to print only the base URLs, and cover it in the script's usage text
- [x] 2.6 Keep the whole banner before the `exec`, and keep the existing `mock-toggle.sh` pointer at the end

## 3. Verify

- [x] 3.1 Start the server and confirm each service shows its implementation and paths, that `checkout` and `storefront` show no JSONPath lines, and that `search` and `ledger` do
- [x] 3.2 `curl` every version and health path printed in the banner and confirm each returns 200
- [x] 3.3 Confirm `--port 9000` is reflected in the printed base URLs, and that `--quiet` prints URLs only
- [x] 3.4 Add a throwaway `mocks/undescribed/` directory, confirm the fallback line appears and the server still starts, then remove it
- [x] 3.5 Temporarily move `scripts/mock-services.conf` aside, confirm the server still starts and still prints base URLs, then restore it
- [x] 3.6 Confirm the manifest is not reachable over HTTP under any service path, and that `scripts/mock-toggle.sh --all down` leaves it untouched and does not change the served/disabled counts

## 4. Docs

- [x] 4.1 Update the "Adding another mock service" steps in `docs/local-testing.md` to include the manifest line, with the field order shown
- [x] 4.2 Note in `docs/local-testing.md` that the banner is where the per-service settings come from, and mention `--quiet`
- [x] 4.3 Check the README's "Try it locally" section still reads correctly against the new output
