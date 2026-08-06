## ADDED Requirements

### Requirement: Startup banner describes how to configure each service in Beacon
On startup, `scripts/mock-server.sh` SHALL print, for every mock service, the settings needed to add that service in Beacon by hand — the implementation to select, the version and health paths, and the JSONPaths and UP value list where the implementation requires them — alongside its base URL. The details SHALL come from a declarative manifest rather than being hardcoded in the script, and the manifest SHALL live outside the served `mocks/` tree.

#### Scenario: A service whose implementation needs no JSONPath
- **WHEN** the server starts and a service is described as using the Actuator or plain-text implementation
- **THEN** the banner shows its base URL, the implementation to pick, and its version and health paths
- **AND** no JSONPath or UP-value lines are printed for it

#### Scenario: A service whose implementation needs JSONPaths
- **WHEN** the server starts and a service is described as using a JSONPath-based implementation
- **THEN** the banner additionally shows the version JSONPath, the health JSONPath, and the UP value list to enter

#### Scenario: Printed paths match the fixtures
- **WHEN** the banner shows a version or health path for a service
- **THEN** a GET of that path against the running server returns 200

#### Scenario: Service with no manifest entry
- **WHEN** a directory exists under `mocks/` that the manifest does not describe
- **THEN** the banner still shows its name and base URL, notes that it has no entry, and says where to add one
- **AND** the server starts normally

#### Scenario: Manifest entry with no directory
- **WHEN** the manifest describes a service that has no directory under `mocks/`
- **THEN** that entry is ignored and the server starts normally

#### Scenario: Missing or unreadable manifest
- **WHEN** the manifest file is absent or cannot be read
- **THEN** the script still starts the server and still prints each service's base URL

#### Scenario: Manifest is not served or toggled
- **WHEN** the server is running and the toggle script is used
- **THEN** the manifest is not reachable over HTTP as a mock endpoint
- **AND** it is not renamed by a `down` action nor counted in a service's served/disabled totals

#### Scenario: Suppressing the detail
- **WHEN** the script is invoked with its quiet flag
- **THEN** it prints only the base URL per service, and serves exactly as it otherwise would

## MODIFIED Requirements

### Requirement: Local static mock server script
The repository SHALL provide `scripts/mock-server.sh` that serves the `mocks/` directory over HTTP on the loopback interface, defaulting to port 8099 and accepting a port override. Its startup output SHALL be printed before the server begins logging requests.

#### Scenario: Serving a fixture
- **WHEN** the script is running and a GET is issued for a path that has a corresponding file under `mocks/`
- **THEN** the server responds 200 with that file's exact bytes

#### Scenario: Missing fixture
- **WHEN** a GET is issued for a path with no corresponding file under `mocks/`
- **THEN** the server responds 404

#### Scenario: Port override
- **WHEN** the script is invoked with a port argument or the port environment variable set
- **THEN** it binds that port instead of 8099
- **AND** the base URLs in the startup banner show that port

#### Scenario: Missing interpreter
- **WHEN** the script runs on a machine without `python3` available
- **THEN** it exits non-zero with a message naming the missing dependency and how to install it

#### Scenario: Not reachable off the machine
- **WHEN** the server is running
- **THEN** it is bound to the loopback address only and is not served on other network interfaces

### Requirement: Documented local workflow
`README.md` SHALL document how to run the mock server, import the mock config, and toggle a service down and back up. `docs/local-testing.md` SHALL additionally document how to describe a new mock service so that it appears in the startup banner.

#### Scenario: Following the documentation
- **WHEN** a developer follows the documented steps from a clean checkout
- **THEN** they reach a running Beacon showing the mock applications, without consulting the script sources

#### Scenario: Adding a mock service
- **WHEN** a developer follows the documented steps for adding a mock service
- **THEN** those steps include adding its manifest entry, and the new service appears in the banner with its configuration details on the next start
