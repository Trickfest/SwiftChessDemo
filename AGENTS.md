# Repository Guidelines

## Project Structure & Module Organization
- `SwiftChessDemo/`: SwiftUI app entry point, views, and view models.
- `../SwiftChessTools/`: sibling Swift package dependency that provides
  `ChessCore`, `ChessUI`, and `ChessUCI` command/parser helpers.
- `../StockfishEmbedded/`: sibling Swift package dependency that provides
  `SFEngine`; its ignored NNUE file is copied into the built app bundle.
- `ArasanEmbedded`: remote Swift package dependency that provides
  `ArasanEngine`.
- `MaiaEmbedded`: exact public Swift package dependency providing
  `MaiaEmbedded` and `MaiaUCI`. Its manifest declares the NuGet-derived ONNX
  Runtime XCFramework and verification checksum.
- `Packages/DemoOtter`: app-local manifest for the pinned public
  OtterEmbedded library and bundled FP16 model. Build the verified, unchanged
  sources against MaiaEmbedded's existing ONNX Runtime, not a second binary.
- `SwiftChessDemo.xcodeproj/`: Xcode project; assets live in `SwiftChessDemo/Assets.xcassets`.

Public and local development both expect `SwiftChessDemo`, `SwiftChessTools`,
and `StockfishEmbedded` to be sibling checkouts under any parent directory. The
parent folder can be any local directory. SwiftPM resolves `ArasanEmbedded`
and `MaiaEmbedded` from their public GitHub releases. Maia model weights are
provisioned separately with `Scripts/download-maia-model.sh` and bundled from
ignored `Resources/Models`.

The validated development host is an Apple-silicon Mac with Xcode 27.3. The app
uses Swift 6 language mode and targets iOS 26. Arasan's current source snapshot
is arm64-only, so do not treat
an x86_64 simulator build failure as an app regression.

## Setup & Required Assets
Stockfish NNUE weights are required to run the engine. Initialize the sibling
`StockfishEmbedded` checkout after clone:
```sh
(cd ../StockfishEmbedded && Scripts/download-nnue.sh)
```
Keep downloaded NNUE files out of commits.
`SwiftChessDemo.xcodeproj` references the current file in that sibling checkout,
copies it into the app bundle, and passes the resulting local URL to `SFEngine`.
Update the project file reference whenever vendored Stockfish changes its
required filename.

Run both commands from the Demo checkout before opening Xcode or building.

```sh
Scripts/download-maia-model.sh
Scripts/prepare-otter.sh
```

The Otter helper checks out the pinned public tag in ignored
`Packages/DemoOtter/Upstream`, verifies the revision and model and refuses to
overwrite a modified tree. Keep that checkout untracked. See [Docs/OTTER.md](Docs/OTTER.md).

SwiftPM downloads the declared ONNX Runtime framework and verifies its
checksum while resolving MaiaEmbedded.

Stockfish and Arasan temporarily own process-wide C++ standard streams, so
their active lifetimes must remain serialized. Engine-vs-engine switching
suspends and resumes the existing Stockfish provider after completed searches
to preserve its loaded NNUE state; providers without a resumable wrapper use
terminal stop and recreation.

The tracked Xcode project is intentionally independent of any Apple Developer
Team. Physical-device builders should copy
`Configurations/Signing.local.xcconfig.example` to the ignored
`Configurations/Signing.local.xcconfig` and set their own `DEVELOPMENT_TEAM`
and `SWIFT_CHESS_DEMO_BUNDLE_ID_PREFIX` there. Do not commit a Team ID, replace
the variable-backed bundle identifiers, or reintroduce target-level signing
settings in `project.pbxproj`; editing the Team or Bundle Identifier fields in
Xcode's Signing & Capabilities pane may create such an override. Simulator and
unsigned generic-device builds do not require the local signing file.

If an unpublished Arasan or Maia update requires a temporary local override,
restore the remote requirement and resolve the published release before
publication. Use the sibling paths for Stockfish and SwiftChessTools.

## Build, Test, and Development Commands
- Xcode: open `SwiftChessDemo.xcodeproj` and run the `SwiftChessDemo` app target.
- CLI build: `xcodebuild -project SwiftChessDemo.xcodeproj -scheme SwiftChessDemo -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17' build`
- Comprehensive local validation: `Scripts/validate.sh`
- Targeted CLI tests: `xcodebuild -project SwiftChessDemo.xcodeproj -scheme SwiftChessDemo -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath .build/xcode-swiftchessdemo -clonedSourcePackagesDirPath .build/xcode-swiftchessdemo/SourcePackages test`
- Hosted headless checks: `Scripts/github-ci.sh`
- Optional manual GitHub Actions run: `Scripts/run-github-ci.sh [branch-or-tag]`

## Coding Style & Naming Conventions
- Use 4-space indentation and follow Swift API Design Guidelines.
- Prefer `Type+Feature.swift` for extensions (e.g., `SFEngine+Sendable.swift`).
- Keep the instructional comments; the project is intentionally annotated.
- Keep source file headers aligned with the MIT license for original
  SwiftChessDemo source. Do not add personal author headers.

## Licensing
SwiftChessDemo's original source code is MIT-licensed so it can be reused as
reference app code. The default app target links with `../StockfishEmbedded`,
which embeds GPL-licensed Stockfish code. Distribution of that combined
Stockfish-linked app must comply with GPLv3.

`../SwiftChessTools` and `ArasanEmbedded` remain MIT-licensed in their own
repos; using them here does not change those packages' licenses.
Dependency/license changes must preserve the distinction between MIT-licensed
demo source and GPL-covered Stockfish-linked distribution, and must update
`THIRD_PARTY.md`.

Repository releases are source-only. Do not add prebuilt app, framework,
library, or engine artifacts to a release or CI workflow; consumers build the
source dependencies locally.

## Testing Guidelines
- Treat `Scripts/validate.sh` as the expected local completion and release gate.
  It runs the app-hosted unit tests, generic iOS Release build checks, and the
  complete simulator UI-test target. Override the simulator when necessary with
  `SWIFT_CHESS_DEMO_SIMULATOR_DESTINATION`.
- GitHub Actions is optional, manual-only, and nonblocking. It does not run for
  pushes or pull requests. The workflow invokes `Scripts/github-ci.sh`, which
  deliberately skips simulator UI tests while retaining the app-hosted unit
  tests and Release build verification.
- `Scripts/run-github-ci.sh` dispatches only a branch or tag already published
  to GitHub. It does not commit or push. A missing or failed hosted run,
  including one GitHub cannot start because Actions credits are unavailable,
  is not evidence that the code failed local validation.
- Run the SwiftChessDemo tests after changing setup-screen, game-screen,
  scenario loading, scenario index validation, move-provider behavior, in-game
  piece-set selection, in-game board-theme selection, player-side setup, or
  move-flow behavior.
- The shared scheme includes app-hosted unit tests and UI tests. The unit tests
  cover scenario loading, scenario-index validation failures, deterministic
  move-provider behavior, game-view-model policy, and embedded-engine session
  ordering.
- The move-flow UI tests cover four full moves from both white and black
  perspectives. They launch named scenarios in `testDrivesWhite` or
  `testDrivesBlack` mode so engine-side moves are deterministic and not coupled
  to live engine startup time or best-move changes.
- Matching real-provider tests validate legal moves and terminal-position
  recovery for all four engines. Live UI checks include a human facing Otter,
  Otter versus Maia, and both Stockfish/Arasan color assignments at 250 ms with Fast pacing.
  Keep these separate from the deterministic scenario tests; do not assert
  identical engine moves, scores, or strength.
- `SWIFT_CHESS_DEMO_UI_TEST_ENGINE_MOVE_TIME_MS=250` keeps UI-test searches fast.
  `SWIFT_CHESS_DEMO_UI_TEST_ENGINE_REPLY_DELAY=1.0` can reduce the visible
  thinking pause for tests that still exercise live engine replies. Normal app
  launches should not set these flags and should default to Stockfish unless
  the player selects another engine during setup or play.
- Scenario launches use `SWIFT_CHESS_DEMO_SCENARIO=<scenario-id>` and optional
  `SWIFT_CHESS_DEMO_SCENARIO_REPLAY_DELAY=<seconds>`. Scenario-index validation
  uses `SWIFT_CHESS_DEMO_VALIDATE_SCENARIO_INDEX=1`.
- If you change shared chess logic/UI, run `swift test` from `../SwiftChessTools`.
- If you change engine integration, build `../StockfishEmbedded` smoke targets.
  For Arasan-specific integration changes, run the package gate in the
  `../ArasanEmbedded` checkout if present.

## Commit & Pull Request Guidelines
- Use short, imperative commit summaries (e.g., "Document NNUE download steps", "Migrate to SwiftChessTools").
- PRs should describe behavior changes and list manual verification steps; include screenshots/GIFs for UI changes.
- Dependency changes must also update `THIRD_PARTY.md`.

## Maia and Otter integration

The app uses MaiaEmbedded and MaiaUCI for comparison and play through one
game-scoped native session. Retain the public package references for Maia and
Arasan and the sibling paths for Stockfish and SwiftChessTools. Keep copied
dependencies, runtime binaries, and model weights out of commits. See Docs/MAIA.md.

Otter uses the direct prediction API for play, suggestions and comparison.
Retain independent settings per side. Treat clock values as prediction inputs,
not time controls, and separate Stockfish scores from model probabilities.

The user requested avoiding unattended UI tests and postponing physical-device
access to the final stage. Use Scripts/validate.sh --headless for non-UI tests
and unsigned Release checks; report UI and physical checks separately. Do not
represent skipped UI checks as passed. Stockfish/Arasan require serialized
process-stream ownership. Maia cleanup must finish before replacement loads.
