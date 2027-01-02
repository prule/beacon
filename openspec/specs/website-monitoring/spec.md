# website-monitoring Specification

## Purpose

How Beacon tells whether a website is up, and which release and commit is live, from `/` and `/version.json`.

## Requirements

### Requirement: Built-in website implementation

Beacon SHALL offer a built-in **Website** implementation whose default health path is `/` and whose default version path is `/version.json`.

#### Scenario: Choosing the website implementation

- **WHEN** the user picks **Website** when adding an application
- **THEN** the health path is set to `/` and the version path to `/version.json`, and no JSONPath is asked for

### Requirement: Website health comes from the HTTP status

A website SHALL be UP when its health path answers with a 2xx status, and DOWN for any other status or a network error.

#### Scenario: Site answers 2xx

- **WHEN** `/` answers 200 with an HTML page
- **THEN** the website is UP

#### Scenario: Site answers non-2xx

- **WHEN** `/` answers 503
- **THEN** the website is DOWN with the note `HTTP 503`

#### Scenario: Site is unreachable

- **WHEN** the request for `/` fails with a network error
- **THEN** the website is DOWN with a short reason

### Requirement: Website version shows the release and the commit

Beacon SHALL read `version` and `commit` from the JSON at the version path and show both as `<version> (<commit>)`, or whichever one is present when the other is missing or empty.

#### Scenario: Version and commit

- **WHEN** `/version.json` returns `version` `1.2.3` and `commit` `abc1234`
- **THEN** the card and the detail view show `1.2.3 (abc1234)`

#### Scenario: Version only

- **WHEN** `/version.json` returns `version` `1.2.3` and a missing or empty `commit`
- **THEN** the version shown is `1.2.3`

#### Scenario: Commit only

- **WHEN** `/version.json` returns `commit` `abc1234` and a missing or empty `version`
- **THEN** the version shown is `abc1234`

### Requirement: A website without a readable version stays UP

A missing, failing or invalid `/version.json` SHALL NOT affect the website's health. The version SHALL be shown as `—`.

#### Scenario: No version file

- **WHEN** `/` answers 200 and `/version.json` answers 404
- **THEN** the website is UP and the version is shown as `—`

#### Scenario: Version file is not JSON

- **WHEN** `/` answers 200 and `/version.json` answers 200 with an HTML page
- **THEN** the website is UP and the version is shown as `—`

#### Scenario: Version request fails

- **WHEN** `/` answers 200 and the request for `/version.json` times out
- **THEN** the website is UP and the version is shown as `—`
