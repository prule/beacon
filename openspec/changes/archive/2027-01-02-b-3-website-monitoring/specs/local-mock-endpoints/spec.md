# Local Mock Endpoints

## MODIFIED Requirements

### Requirement: Mock payload fixtures for every built-in implementation

The repository SHALL contain a `mocks/` directory of static response payloads whose file paths mirror the HTTP paths they are served at, covering the Actuator, plain-text, generic-JSON, website, and custom-mapping implementations.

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

#### Scenario: Website fixtures

- **WHEN** the website mock service's fixtures are read
- **THEN** there is an HTML page, and `version.json` has a non-empty `version` and `commit`

### Requirement: Beacon config targeting the local mocks

The repository SHALL provide `examples/local-mock-config.yaml`, a Beacon configuration importable through Import/export config, whose applications all target the local mock server and which exercises each built-in implementation plus one custom implementation.

#### Scenario: Import into Beacon

- **WHEN** the file is imported through Import/export config → Choose file
- **THEN** it loads without error and produces one application per mock service

#### Scenario: All implementations represented

- **WHEN** the configured applications are inspected
- **THEN** `builtin.actuator`, `builtin.plain`, `builtin.json`, `builtin.website`, and a custom JSON implementation are each used by at least one application

#### Scenario: Probing a running mock

- **WHEN** the mock server is running and a manual refresh is triggered
- **THEN** every application reports UP and shows its version string
