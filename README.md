<p align="center">
  <img src="Resources/AppIcon-1024.png" width="128" alt="Quadriday app icon">
</p>

<h1 align="center">Quadriday</h1>

<p align="center"><strong>Four quadrants. One clear day.</strong></p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue.svg" alt="Apache License 2.0"></a>
</p>

Quadriday is a native macOS app that turns Todos extracted from daily reports into a clear four-quadrant workflow. Model suggestions remain reviewable, user decisions remain authoritative, and three layouts cover planning, focused execution, and inbox triage.

> Status: functional MVP for macOS 14+. The app is currently ad-hoc signed and not notarized; build it from source for local use.

![Quadriday matrix overview in English](docs/images/hero-matrix.en.png)

## Features

- Four-quadrant board based on importance and urgency.
- Three icon-only layouts: Matrix, Focus, and Triage.
- Versioned JSON Inbox for daily-report automation.
- Human review for low-confidence classifications.
- Drag-and-drop quadrant overrides that survive later imports.
- Duplicate-safe batch processing and source-level traceability.
- Local atomic JSON persistence with no account or cloud dependency.
- Runtime language switching between System, Simplified Chinese, and English.

## Requirements

- macOS 14 Sonoma or later
- Swift 5.9 or later
- Xcode Command Line Tools

## Quick start

Build a double-clickable app bundle:

```sh
./Scripts/package-app.sh
```

The bundle is written to `.build/Quadriday.app` and opened automatically. Load the bundled demo data:

```sh
./Scripts/enqueue.sh ./Samples/sample.todo.json
```

For a development run without assembling an app bundle:

```sh
./Scripts/run.sh
```

To keep test data isolated, set a custom storage directory:

```sh
QUADRIDAY_HOME=/absolute/path/to/test-data ./Scripts/run.sh
```

## Display modes

| Mode | Shortcut | Best for |
| --- | --- | --- |
| Matrix | `⌘1` | Seeing and adjusting all four quadrants |
| Focus | `⌘2` | Keeping Q1 and Q2 at the center of the day |
| Triage | `⌘3` | Reviewing uncertain Todos and sorting imports |

Use `⌘⇧R` to rescan the Inbox. Open **Quadriday → Settings…** (`⌘,`) to change the interface language. Imported Todo titles and source excerpts remain in their original language.

## Daily-report Todo protocol

Send a JSON file through the queue helper:

```sh
./Scripts/enqueue.sh /path/to/daily-report.todo.json
```

The helper copies through a temporary file and atomically renames it into the Inbox. A minimal v1 payload looks like this:

```json
{
  "schemaVersion": 1,
  "sourceNamespace": "daily-report",
  "batchId": "daily-2026-08-03-run-01",
  "sourceReportId": "daily-summary-2026-08-03",
  "generatedAt": "2026-08-03T18:30:00+08:00",
  "items": [
    {
      "externalId": "stable-todo-id",
      "title": "Complete the design review",
      "dueAt": "2026-08-04T15:00:00+08:00",
      "important": true,
      "urgent": true,
      "confidence": 0.93,
      "reason": "The review blocks this week's milestone",
      "sourceExcerpt": "Original sentence from the daily report"
    }
  ]
}
```

### Fields

| Scope | Field | Required | Notes |
| --- | --- | --- | --- |
| Batch | `schemaVersion` | Yes | Must be `1` |
| Batch | `sourceNamespace` | Yes | Stable identifier for the producing system |
| Batch | `batchId` | Yes | Stable identity for this generated batch |
| Batch | `sourceReportId` | No | ID of the originating report |
| Batch | `generatedAt` | Yes | ISO 8601 timestamp |
| Item | `externalId` | Yes | Stable Todo identity inside the namespace |
| Item | `title` | Yes | Non-empty Todo title |
| Item | `notes` | No | Additional source-owned content |
| Item | `dueAt` | No | ISO 8601 timestamp |
| Item | `important`, `urgent` | Yes | Determine the suggested quadrant |
| Item | `confidence` | Yes | Number from `0` through `1`; values below `0.75` require review |
| Item | `reason`, `sourceExcerpt` | No | Evidence shown during review |
| Item | `sourceUrl` | No | Original source opened in the default browser |

Identity and update rules:

- `sourceNamespace + externalId` identifies a Todo across imports.
- `sourceNamespace + batchId` identifies a batch.
- Re-delivering the same batch with identical bytes is ignored safely.
- Reusing a batch ID with different content moves the file to `Failed`.
- New imports may update source-owned facts, but never overwrite the user's quadrant, review decision, completion state, or archive state.

See [Samples/sample.todo.json](Samples/sample.todo.json) for a complete example.

## Data and privacy

By default, data is stored locally in:

```text
~/Library/Application Support/Quadriday/
  store-v1.json
  Inbox/
  Processed/
  Failed/
```

The current build has no account system, telemetry, or background network service. Todos, report excerpts, and processed source files are stored as plaintext local files. SHA-256 hashes are used for import idempotency, not encryption. Opening a `sourceUrl` hands that URL to the system default browser.

When upgrading from the previous FourQuadrantPrototype build, Quadriday verifies and copies the legacy store into the new directory, then retains the old directory as a backup. `FOURQ_PROTOTYPE_HOME` remains accepted for one compatibility cycle; new integrations should use `QUADRIDAY_HOME`.

## Project structure

```text
Package.swift
Resources/                 App metadata and icon master
Samples/                   Example Inbox payload
Scripts/                   Run, package, and enqueue helpers
Sources/FourQuadrantCore/  Models, import rules, and persistence
Sources/Quadriday/         SwiftUI app, layouts, and localization
docs/images/               GitHub screenshots
```

Useful development commands:

```sh
swift build
./Scripts/run.sh
./Scripts/package-app.sh
```

The packaged MVP uses an ad-hoc signature. A distributable binary should add a stable release identity, Developer ID signing, hardened runtime, notarization, and release checksums.

## GitHub release checklist

- Add automated tests for import rules, migrations, and UI accessibility.
- Configure Developer ID signing and Apple notarization for downloadable builds.
- Publish versioned `.app`/`.dmg` artifacts and checksums through GitHub Releases.
- Replace this checklist with real download links after the first release exists.

## License

Quadriday is licensed under the [Apache License 2.0](LICENSE).
