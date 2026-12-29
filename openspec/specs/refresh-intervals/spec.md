# refresh-intervals Specification

## Purpose

How often Beacon checks each service on its own, how that interval resolves from a hierarchy (service, group, team, environment, global), and how it is set, shown, stored and exported.

## Requirements

### Requirement: Beacon checks each service on its own at its refresh interval

While Beacon is running, it SHALL check each service again once its refresh interval has passed since
its last check, within 30 seconds, and SHALL check a service that has never been checked within 30
seconds of launch. A service already being checked SHALL not be checked again until that check ends.
Refresh all SHALL still check every service at once.

#### Scenario: A service falls due

- **WHEN** a service's interval is 15 minutes and it was last checked 15 minutes ago
- **THEN** it is due and Beacon checks it

#### Scenario: A service not yet due is left alone

- **WHEN** a service's interval is 15 minutes and it was last checked 14 minutes ago
- **THEN** it is not due

#### Scenario: A service never checked is due

- **WHEN** a service has no check result
- **THEN** it is due

#### Scenario: A service being checked is not due

- **WHEN** a service's check is in flight and its interval has passed
- **THEN** it is not due

### Requirement: The most specific refresh interval wins

A service's refresh interval SHALL be, in order, the first that is set: the service's own interval;
its group's override; its team's override; its environment's override; the global interval. The
global interval SHALL default to 15 minutes. An empty team or group SHALL be no grouping, and names
SHALL match exactly. An interval below 1 minute SHALL be treated as 1 minute.

#### Scenario: The default is 15 minutes

- **WHEN** nothing sets an interval
- **THEN** the service's interval is 15 minutes, from the global setting

#### Scenario: The service's own interval beats every override

- **WHEN** the service sets 2 minutes, its group 5, its team 10 and its environment 30
- **THEN** its interval is 2 minutes, from the service

#### Scenario: A group override beats team and environment

- **WHEN** the service sets none, group `Tier 1` sets 5, team `Payments` 10 and environment `Production` 30
- **THEN** its interval is 5 minutes, from group `Tier 1`

#### Scenario: A team override beats the environment

- **WHEN** only team `Payments` sets 10 and environment `Production` sets 30
- **THEN** its interval is 10 minutes, from team `Payments`

#### Scenario: An environment override beats the global interval

- **WHEN** only environment `Production` sets 30 and the global interval is 15
- **THEN** its interval is 30 minutes, from environment `Production`

#### Scenario: An override for another name does not apply

- **WHEN** environment `Staging` sets 60 and the service is in `Production`
- **THEN** its interval is the global interval

#### Scenario: An empty group is no grouping

- **WHEN** the service has no group and an override is keyed by the empty name
- **THEN** that override does not apply

#### Scenario: Zero is treated as one minute

- **WHEN** a hand-edited config sets the global interval to 0
- **THEN** the service's interval is 1 minute

### Requirement: Refresh intervals are set in the app

The settings sheet SHALL offer the global interval and, for each environment, team and group name in
use, an override that is `Inherit` or an interval. The application sheet SHALL offer the service's
own interval, `Inherit` or an interval, with `Inherit` naming the interval it inherits and where from.
The choices SHALL be 1, 5, 10, 15, 30 and 60 minutes, plus any other value already stored.

#### Scenario: Inherit shows what is inherited

- **WHEN** the developer edits a service in team `Payments`, which overrides with 10 minutes
- **THEN** the Refresh picker's `Inherit` choice reads `Inherit (10 min · team Payments)`

### Requirement: Each entry shows its interval, and the detail view its source

Each grid card and table row SHALL show the interval its service is checked at. The detail sheet, and
the table row's tooltip, SHALL also show where it comes from.

#### Scenario: Grid card shows the interval

- **WHEN** a service checked 3 minutes ago resolves to 15 minutes
- **THEN** its card reads `Checked 3m ago · every 15 min`

#### Scenario: Table row shows the interval

- **WHEN** a service resolves to 5 minutes from team `Payments`
- **THEN** its row's EVERY column reads `5m`, with the tooltip `Checked every 5 min · team Payments`

#### Scenario: Detail shows the source

- **WHEN** a service inherits 30 minutes from environment `Production`
- **THEN** its detail sheet reads `every 30 min · environment Production` after its last-checked time

### Requirement: Refresh intervals are kept in the config and its exports

The global interval and overrides SHALL be saved under `settings.refresh`, and a service's own
interval as its `refreshMinutes`, in the config file and in JSON and YAML exports. A config without
them SHALL load, with the global interval 15 minutes and no overrides. Group, team and environment
names SHALL round-trip through YAML whatever they contain.

#### Scenario: A config without refresh settings loads with the defaults

- **WHEN** a config written before refresh intervals existed is imported
- **THEN** it loads, the global interval is 15 minutes and there are no overrides

#### Scenario: Intervals round-trip through JSON and YAML

- **WHEN** a config with a global interval, overrides for `Production`, `Payments` and `Ops: EU`, and a service interval is exported and imported again in each format
- **THEN** the imported config equals the original
