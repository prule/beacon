# tab-targeted-import Specification

## Purpose

TBD - created by archiving change b-2-tab-targeted-import. Update Purpose after archive.

## Requirements

### Requirement: Choose target tab and import mode

When importing a configuration from a file or the clipboard, the import sheet SHALL require selecting a target tab — either any existing tab or a new tab by name — and explicitly choosing **Replace** or **Merge** for that tab.

#### Scenario: Target an existing tab or a new tab by name

- **WHEN** the user opens the Import/export sheet
- **THEN** the import controls let the user pick any existing tab or "New tab" (requiring a non-empty tab name) and explicitly pick **Merge** or **Replace**

### Requirement: Replace a single tab with confirmation

Choosing **Replace** on a non-empty existing tab SHALL ask for confirmation before replacing only that tab's applications while leaving all other tabs untouched.

#### Scenario: Confirmation required when replacing a non-empty tab

- **WHEN** the user chooses **Replace** targeting an existing tab that already contains applications
- **THEN** Beacon asks for confirmation before mutating the tab

#### Scenario: Confirmation skipped for empty tab or new tab

- **WHEN** the user chooses **Replace** targeting an empty existing tab or a new tab
- **THEN** Beacon imports without a replace-confirmation prompt

#### Scenario: Replace modifies only the chosen tab

- **WHEN** the user confirms **Replace** on tab "Portfolio" while tab "Samples" has its own applications
- **THEN** "Portfolio"'s applications are replaced by the imported applications, "Portfolio"'s old check results and history are pruned, and "Samples" is left untouched

### Requirement: Merge into a chosen tab without duplicates

Choosing **Merge** SHALL append non-duplicate applications into the chosen tab, skip duplicates, merge any referenced custom implementations, and report how many applications were added and skipped.

#### Scenario: Merge appends new apps, skips duplicates, and reports counts

- **WHEN** tab "Portfolio" already contains application A and the user merges a config containing A and B into "Portfolio"
- **THEN** B is appended to "Portfolio", A is skipped, other tabs are untouched, and the result reports 1 added and 1 skipped

#### Scenario: Merge imports referenced custom implementations only

- **WHEN** an imported config defines custom implementations X (referenced by an imported app) and Y (not referenced by any imported app)
- **THEN** X is added to Beacon's custom implementations (if not already present) and Y is not added

### Requirement: Import into a new tab

Importing into a new tab SHALL create that tab, switch to it, and populate it with the imported applications without affecting existing tabs.

#### Scenario: Create and switch to a new tab on import

- **WHEN** the user imports a configuration into a new tab named "Portfolio"
- **THEN** a new unmuted tab named "Portfolio" is created, becomes the active tab, and contains the imported applications while existing tabs remain untouched

### Requirement: Automatically check newly imported applications

After a tab-targeted import adds applications, Beacon SHALL automatically check those newly imported applications.

#### Scenario: Newly imported applications are queued for check

- **WHEN** a tab-targeted import adds one or more applications
- **THEN** Beacon automatically initiates checks for the newly added applications
