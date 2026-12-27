# Development

| Path | Content |
|---|---|
| `Packages/OtsukareCore/` | Pure Swift rules (Foundation only): accounts, credits, German public holidays, quick vacation planner, location days, myTime import, CSV, backup |
| `Otsukare/` | SwiftUI + SwiftData app, PDF export, string catalogs (source language German) |
| `OtsukareUITests/` | End-to-end tests in the simulator |
| `docs/` | Feature and format notes (ArbZG mode, calculation, myTime backup format) |
| `tools/make-icon.swift` | Renders the app icon |

## Build and test

Requires a current Xcode (iOS 17 deployment target). The project uses folder-synchronised
groups, so new files are picked up without editing the project file.

```bash
cd Packages/OtsukareCore && swift test          # rules, runs on macOS (and Linux)

tools/ui-test.sh                             # UI tests in the simulator, prepared
```

UI tests launch the app with `-uiTesting` (Debug only): an empty in-memory store.
`tools/ui-test.sh` picks an iPhone simulator (or `OTSUKARE_SIM=<id>`), grants Otsukare
location access, sets a simulated location far from the test office and runs the
suite serially (`-scheme Otsukare -parallel-testing-enabled NO`). Without that
preparation the location tests (OfficeSetup, StaleStay) fail although the app is
fine. Extra arguments go to `xcodebuild`, e.g.
`tools/ui-test.sh -only-testing:OtsukareUITests/StaleStayUITests`. The geofence
test moves the location from outside and runs only with
`TEST_RUNNER_OTSUKARE_GEOFENCE_TEST=1` (see `OtsukareUITests/GeofenceUITests.swift`).

Restoring a backup through the real document picker: put a backup named
`Otsukare-Test-Sicherung.json` into the simulator's "On My iPhone" (the `File Provider Storage` folder of
the `com.apple.DocumentsApp` LocalStorage group container) and run with
`TEST_RUNNER_OTSUKARE_RESTORE_TEST=1` (see `OtsukareUITests/RestoreBackupUITests.swift`).

To build for your own device, change the bundle identifier and the development
team in the project settings.

