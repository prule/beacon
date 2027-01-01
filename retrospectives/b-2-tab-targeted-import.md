# Retrospective — B-2 (Tab-targeted import)

## Caught by review

- **Swift format line length**: Caught an alert message string in `ImportExportSheet.swift` exceeding the 140-character `.swift-format` limit before committing and shortened it via local interpolation bindings.
- **Validation before confirmation**: Ensured `ImportExportSheet` parses the incoming JSON/YAML via `ConfigCodec.import` before prompting for Replace confirmation so invalid payloads fail immediately with an error rather than asking to confirm.
- **Clean first-pass CI**: Applying both lessons from B-1 (running pinned `mdformat` before pushing and avoiding `mutating` calls inside `#expect(...)`) resulted in a first-try green `CI/verify` run.

## Surprises

None.

## Spec drift

None.

## Shortcuts taken

None.

## Lessons

- Keeping all import rules (`ImportTarget`, `ImportMode`, `TabImportResult`, `requiresReplaceConfirmation`, `importApplications`, `referencedImplementations`) as pure value-type helpers on `TabBoard` made the UI sheet thin and kept diff coverage well above 80%.
- As with B-1, live macOS UI inspection (`./run dev` / `./run install-macos`) remains for the user since development ran on Linux.
