# tabs Specification

## Purpose

TBD - created by archiving change b-1-tabs. Update Purpose after archive.

## Requirements

### Requirement: Manage tabs in the main window

The user SHALL be able to create, rename, switch between, and delete tabs in the main window. At least one tab SHALL always exist.

#### Scenario: Create a new tab

- **WHEN** the user creates a tab named "Portfolio"
- **THEN** a tab named "Portfolio" is added with no applications, `muted` set to `false`, and it becomes the active tab

#### Scenario: Rename an existing tab

- **WHEN** the user renames a tab from "Default" to "Samples"
- **THEN** the tab's name becomes "Samples" while its id, applications, and muted state are preserved

#### Scenario: Reject blank rename

- **WHEN** the user attempts to rename a tab to an empty or whitespace-only string
- **THEN** the tab's existing name is left unchanged

#### Scenario: Switch between tabs

- **WHEN** the user selects another tab
- **THEN** that tab becomes the active tab and the sidebar filter resets to `All applications`

#### Scenario: Delete a non-final tab

- **WHEN** more than one tab exists and the user deletes the active tab
- **THEN** the tab and its applications are removed and an adjacent remaining tab becomes active

#### Scenario: Preserve the last remaining tab

- **WHEN** only one tab exists and a delete is attempted
- **THEN** the tab is not deleted

### Requirement: Per-tab sidebar and main content scoping

Switching tabs SHALL update both the main content and the sidebar (`All applications`, `Needs attention`, and the environment/team/group list and counts) to reflect only the active tab's applications.

#### Scenario: Sidebar counts and groups reflect only the active tab

- **WHEN** tab "Portfolio" contains two Production apps (one UP, one DOWN) and tab "Samples" contains one Local app (DOWN)
- **AND** the user selects "Portfolio"
- **THEN** the sidebar shows `All applications` count 2, `Needs attention` count 1, and only the "Production" group
- **AND** the main content displays only "Portfolio"'s applications

#### Scenario: Adding an application places it in the active tab

- **WHEN** the user adds an application while tab "Samples" is active
- **THEN** the application is added to "Samples" and does not appear in other tabs

### Requirement: Mute a tab from the menu bar and notifications

The user SHALL be able to mute and unmute any tab. A muted tab's applications SHALL be excluded from the menu bar `up/total` count, failure indicator, menu bar popover, and down notifications.

#### Scenario: Muted tab excluded from menu bar count and failure indicator

- **WHEN** tab "Portfolio" has 2 UP apps and tab "Samples" (muted) has 1 DOWN app
- **THEN** the menu bar label shows `2/2`, the menu bar failure indicator is hidden, and the menu bar popover lists no failing applications

#### Scenario: Unmuting a tab restores its applications to the menu bar

- **WHEN** the user unmutes tab "Samples" (which has 1 DOWN app) while "Portfolio" has 2 UP apps
- **THEN** the menu bar label shows `2/3`, the menu bar failure indicator is shown, and the menu bar popover lists the failing app from "Samples"

#### Scenario: Muted tab suppresses down notifications

- **WHEN** an application in a muted tab transitions to DOWN
- **THEN** no down notification is sent for that application

#### Scenario: Muted tab remains inspectable in the main window

- **WHEN** a tab is muted and selected in the main window
- **THEN** its applications and their health states are still displayed in the sidebar and main content

### Requirement: Persist and round-trip tabs in configuration

Tabs, their muted state, and the active tab selection SHALL persist across restarts and round-trip through JSON and YAML config export and import.

#### Scenario: Round-trip tabs and muted state through JSON and YAML

- **WHEN** a configuration with multiple tabs (including a muted tab and a selected tab) is exported to JSON or YAML and imported back
- **THEN** all tabs, their names, ids, muted flags, applications, and selected tab id are identical to the original

#### Scenario: Persist tabs across restarts

- **WHEN** tabs are created, renamed, muted, or populated and saved to disk
- **THEN** loading the saved configuration restores all tabs, their applications, their muted states, and the selected tab

### Requirement: Migrate existing v1 configurations cleanly

Existing v1 configurations (which have a top-level `applications` list and no `tabs` key) SHALL load cleanly into a single default tab without data loss.

#### Scenario: Load a v1 JSON or YAML configuration

- **WHEN** a v1 configuration containing applications and no `tabs` field is imported or loaded from disk
- **THEN** all applications are placed in a single unmuted tab named "Default", preserving every application field, setting, and custom implementation
