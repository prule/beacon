# Local Mock Endpoints

## Purpose

Provide a self-contained fixture set, static file server, ready-made Beacon config, and an
up/down toggle so every Beacon implementation — Actuator, plain text, generic JSON, and a
custom JSONPath mapping — plus the down/unreachable state can be exercised on a laptop with
no network access to real services.

## Requirements

### Requirement: Mock payload fixtures for every built-in implementation
The repository SHALL contain a `mocks/` directory of static response payloads whose file paths mirror the HTTP paths they are served at, covering the Actuator, plain-text, generic-JSON, and custom-mapping implementations.

#### Scenario: Actuator fixtures parse as Actuator responses
- **WHEN** the health fixture for the Actuator mock service is read
- **THEN** it is a JSON object with a top-level `status` of `UP` and a `components` map whose entries each have their own `status`
- **AND** the matching info fixture exposes a version at `$.build.version`

#### Scenario: Plain-text fixtures
- **WHEN** the plain-text mock service's version fixture is read
- **THEN** its entire body is the version string with no JSON wrapper

#### Scenario: Generic JSON fixtures match the documented JSONPaths
- **WHEN** the generic-JSON mock service's fixtures are read
- **THEN** `$.build.version` resolves in the info fixture and `$.status` resolves to an UP value in the health fixture

#### Scenario: Custom mapping fixture
- **WHEN** the custom mock service's status fixture is read
- **THEN** `$.release.tag` and `$.state.overall` both resolve, with `$.state.overall` set to a value the custom implementation maps to UP

### Requirement: Local static mock server script
The repository SHALL provide `scripts/mock-server.sh` that serves the `mocks/` directory over HTTP on the loopback interface, defaulting to port 8099 and accepting a port override.

#### Scenario: Serving a fixture
- **WHEN** the script is running and a GET is issued for a path that has a corresponding file under `mocks/`
- **THEN** the server responds 200 with that file's exact bytes

#### Scenario: Missing fixture
- **WHEN** a GET is issued for a path with no corresponding file under `mocks/`
- **THEN** the server responds 404

#### Scenario: Port override
- **WHEN** the script is invoked with a port argument or the port environment variable set
- **THEN** it binds that port instead of 8099

#### Scenario: Missing interpreter
- **WHEN** the script runs on a machine without `python3` available
- **THEN** it exits non-zero with a message naming the missing dependency and how to install it

#### Scenario: Not reachable off the machine
- **WHEN** the server is running
- **THEN** it is bound to the loopback address only and is not served on other network interfaces

### Requirement: Beacon config targeting the local mocks
The repository SHALL provide `examples/local-mock-config.yaml`, a Beacon configuration importable through Import/export config, whose applications all target the local mock server and which exercises each built-in implementation plus one custom implementation.

#### Scenario: Import into Beacon
- **WHEN** the file is imported through Import/export config → Choose file
- **THEN** it loads without error and produces one application per mock service

#### Scenario: All implementations represented
- **WHEN** the configured applications are inspected
- **THEN** `builtin.actuator`, `builtin.plain`, `builtin.json`, and a custom JSON implementation are each used by at least one application

#### Scenario: Probing a running mock
- **WHEN** the mock server is running and a manual refresh is triggered
- **THEN** every application reports UP and shows its version string

### Requirement: Up/down toggle script
The repository SHALL provide `scripts/mock-toggle.sh` which takes a mock service name and an action of `down`, `up`, or `status`, and simulates an outage by renaming that service's fixture files so they are no longer found.

#### Scenario: Taking a service down
- **WHEN** the script is run with a service name and `down`
- **THEN** that service's fixture files are renamed with a disabled suffix
- **AND** subsequent GETs to that service's paths return 404
- **AND** no other mock service is affected

#### Scenario: Bringing a service back up
- **WHEN** the script is run with the same service name and `up`
- **THEN** the renamed files are restored to their original names and GETs return 200 again

#### Scenario: Reporting state
- **WHEN** the script is run with `status`
- **THEN** it prints whether that service is currently up or down without changing any files

#### Scenario: Acting on every service
- **WHEN** the script is run with the all-services flag and an action
- **THEN** the action applies to every mock service

#### Scenario: Unknown service name
- **WHEN** the script is run with a name that has no directory under `mocks/`
- **THEN** it exits non-zero, names the unknown service, and lists the valid service names

#### Scenario: Repeating an action
- **WHEN** `down` is run against a service that is already down
- **THEN** the script leaves the service down and exits successfully without corrupting any fixture

### Requirement: Beacon reports a downed mock service as down
Taking a mock service down with the toggle script SHALL cause Beacon to render that application in the down state on the next manual refresh, and to raise the service-down notification when notifications are enabled.

#### Scenario: Down state after refresh
- **WHEN** a mock service is toggled down and a manual refresh runs
- **THEN** that application is shown as down and the remaining applications are unchanged

#### Scenario: Down notification
- **WHEN** notifications are enabled and a previously-up mock service is toggled down and re-probed
- **THEN** Beacon posts its service-down notification for that application

#### Scenario: Recovery
- **WHEN** the service is toggled back up and refreshed again
- **THEN** the application returns to the up state with its version displayed

### Requirement: Documented local workflow
`README.md` SHALL document how to run the mock server, import the mock config, and toggle a service down and back up.

#### Scenario: Following the documentation
- **WHEN** a developer follows the documented steps from a clean checkout
- **THEN** they reach a running Beacon showing the mock applications, without consulting the script sources
