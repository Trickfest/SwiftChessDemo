# Changelog

All notable changes to SwiftChessDemo should be documented in this file.

Entries stay under `Unreleased` until the repo is tagged or otherwise prepared
for a release. Tagged releases use dated version headings.

## 1.18.0 - 2026-12-19

- Added **Mint (Custom)** under **Preferences → Board** in both game modes.
  The palette uses separate coordinate colors for light and dark squares
  and follows the displayed position into **Compare Ratings**. Choosing a
  bundled theme restores its colors and texture.
- Use the [SwiftChessTools 1.8.0](https://github.com/Trickfest/SwiftChessTools/releases/tag/v1.8.0)
  sibling checkout for the new `ChessBoardColors` API.

## 1.17.0 - 2026-12-18

- Fixed live games that could stall while loading an engine from an app
  or folder with spaces in its name. This covers human games and matches
  between the two engines.
- Updated the public ArasanEmbedded dependency to
  [1.8.1](https://github.com/Trickfest/ArasanEmbedded/releases/tag/v1.8.1).
  Its version-11 network remains bundled with the package.
- Updated the sibling StockfishEmbedded checkout to
  [1.18.0](https://github.com/Trickfest/StockfishEmbedded/releases/tag/v1.18.0)
  and switched the app to `nn-f12a5c2e781c.nnue`. Run
  `Scripts/download-nnue.sh` in that checkout before building the Demo.

## 1.16.0 - 2026-12-15

- Added a **Material** display below the board in both game modes. It shows
  the balance from your side during play and names the leading color in an
  engine match. Captured pieces use the selected artwork and follow history.
  Hide the display independently of **Evaluation** in **Preferences**.
- The captured pieces use `ChessPieceIcon` from
  [SwiftChessTools 1.7.0](https://github.com/Trickfest/SwiftChessTools/releases/tag/v1.7.0).
  Use that sibling checkout to build this release.

## 1.15.0 - 2026-12-15

- Added **Classic Staunton**, a built-in set from
  [SwiftChessTools 1.6.0](https://github.com/Trickfest/SwiftChessTools/releases/tag/v1.6.0),
  to both game modes and the annotated game. Use the matching SwiftChessTools
  sibling checkout when building this release.
- Added **Prism (Custom)** to demonstrate a full set of twelve app-owned SVGs.
  **Custom Knights Only** uses Prism knights and falls back to Sashite Merida
  for every other piece.
- Added independent size controls for the custom selections during play.
  The chosen artwork carries through history and rating comparisons.

## 1.14.1 - 2026-12-14

- Keep Otter and Maia settings on the game screen only. Choose your opponent
  at setup as before. When you play Black, Otter opens with its default settings.

## 1.14.0 - 2026-12-13

- Add OtterEmbedded 1.0.0 as a fourth engine for human play, either side of
  engine matches, self-play and randomized matches. Choose an opponent before
  starting so it can play White's opening move.
- Configure Otter rating bands, temperature, history and simulated time pressure.
  Show ranked move likelihoods and keep optional Stockfish evaluation separate.
- Replace Compare Maia Ratings with **Compare Ratings** for both Maia and
  Otter at a live or recorded position. Highlight the recorded move.
- Release the previous engine's stream ownership on paused engine switches.
- Share one ONNX Runtime with Maia. Run `Scripts/prepare-otter.sh` before
  opening Xcode. Use the StockfishEmbedded 1.17.1 sibling tag.

## 1.13.0 - 2026-12-09

- Use StockfishEmbedded 1.17.0 with upstream Stockfish `feb944e2` and the new
  `nn-6abd563d6cfa.nnue` weights. The app copies the verified network from
  the sibling checkout.
- Resolve ArasanEmbedded 1.8.0 with upstream Arasan `0b3ed483` and the
  retrained `arasanv11-20261205.nnue` network from its SwiftPM bundle.

## 1.12.0 - 2026-11-30

- Add **Compare Maia Ratings** below the game board. Compare predicted move
  probabilities across three ratings for either the live board or a replay
  position, with the recorded choice highlighted when available.
- Share a single loaded Maia model between gameplay and comparison.
- Pin the public MaiaEmbedded 2.2.0 source release through SwiftPM and retain
  the verified ONNX Runtime 1.24.2 archive and separately provisioned model.

## 1.11.0 - 2026-11-30

- Add **Explore an Annotated Game** to setup. The bundled opening study
  demonstrates SwiftChessTools variation navigation, comments, and recorded
  annotations independently of a live engine session.

## 1.10.1 - 2026-11-30

- Resolve MaiaEmbedded 2.1.0 through SwiftPM, including the checksum-pinned
  ONNX Runtime 1.24.2 XCFramework assembled from Microsoft's NuGet package.
- Remove the app-local Maia checkout script and document package resolution,
  model setup, and upgrading from 1.10.0.

## 1.10.0 - 2026-11-29

- Use StockfishEmbedded 1.16.0 at upstream `cc5e425c` for search improvements,
  MultiPV time management, and the updated SFNNv20 weights
  `nn-684d0e60e71d.nnue`. Update the bundled resource and its test.
- Resolve ArasanEmbedded 1.7.0 at upstream `f9b4f5e` from its public SwiftPM
  release. Verify the retrained `arasanv11-20261117.nnue` resource in the Release
  app by filename, byte count, and SHA-256.
- Provision MaiaEmbedded 2.0.0 from a verified public tag and Microsoft ONNX
  Runtime 1.24.2 from NuGet before resolving packages. Use an ignored
  app-local checkout and continue provisioning the model separately.
- Set the app and test targets to version 1.10.0. Document the coordinated
  source tags, runtime and model setup, and source-only distribution.

## 1.9.0 - 2026-11-14

- Adopt StockfishEmbedded 1.15.0 at upstream `1e7e6bde`, bundling the matching
  SFNNv20 `nn-68752b755c93.nnue` network and updating the resource assertion.
- Adopt published ArasanEmbedded 1.6.0 at upstream `99adddfb` through the public
  versioned SwiftPM dependency and lockfile, with its version-11 bundled network.
- Verify Arasan's network filename, size and SHA-256 in the Release app alongside
  exact Stockfish and Maia asset checks. Preserve the SCT/Stockfish sibling paths
  and existing Maia source/model pins.
- Align app/test marketing versions and the local Release assertion at 1.9.0.

## 1.8.0 - 2026-10-27

- Enable Maia recorded history by default. Apply rating/history changes immediately
  and slider changes on release, removing the Apply button. Refresh Maia analysis
  without tearing down its loaded model or restarting independent Stockfish evaluation.
- Place Maia settings below each engine selector, disabled when another engine
  is selected. Keep Move Time visible but disabled for Maia. Give White and Black
  independent Maia ratings, sampling and history settings in engine demos.

## 1.7.0 - 2026-10-27

- Consume public MaiaEmbedded 1.0.0 through SwiftPM and provision its verified
  model in app-owned ignored storage, retaining the SCT/Stockfish sibling setup.

- Allow Maia settings changes after an engine-demo game ends and carry them into
  Play Again; cover the rematch and active-play settings guard with a regression test.
- Keep evaluation-bar geometry stable across move-engine switches. In games
  involving Maia, run separate Stockfish evaluation searches while Maia retains
  move/suggestion selection. Keep the existing uncluttered bar presentation.
- Serialize evaluation with playback and guard score ownership, stale positions,
  pause/reset, cancellation and failure recovery without applying evaluator moves.

- Add MaiaEmbedded/MaiaUCI alongside Stockfish and Arasan, retaining existing
  Stockfish/SCT paths and remote Arasan.
- Add a Maia provider, ratings/sampling/history controls, likelihood suggestions
  and model bundling; keep human probabilities separate from engine evaluations.
- Await asynchronous Maia cleanup through the shared lifecycle coordinator before
  replacing a transport, preserving other wrappers' stream-ownership ordering.
- Cover Maia legal/terminal recovery, settings/history/stale events, both player
  colors and real mixed-engine games with both color assignments in non-UI tests.
- Record AGPL notices and local integration/device validation.

## 1.6.2 - 2026-10-20

### Changed

- Adopt StockfishEmbedded 1.14.0 and published ArasanEmbedded 1.5.0,
  retaining SwiftChessTools 1.4.0 and serialized engine lifetimes.
- Bundle Stockfish's matching `nn-c9e480e92425.nnue` network for its SFNNv18
  source update. The previous network layout is incompatible.
- Align marketing version 1.6.2 (build 1) and the release-validation assertion.
  Resolve Arasan from its published GitHub release and retain the permanent
  Stockfish/SwiftChessTools sibling dependencies.

### Tests

- Exercise the same legal-move, promotion, terminal-position, and recovery
  contract through both real engine providers.
- Cover common readiness replacement, timeout, stale-output, and teardown
  behavior with both wrappers' legitimate startup sequences.
- Add live human-versus-each-engine UI checks and reverse the mixed-engine
  colors at 250 ms with Fast pacing. No provider implementation or public
  engine API changes are made.

## 1.6.1 - 2026-10-09

### Changed

- Bundle Stockfish's matching `nn-252f33942263.nnue` network for the updated
  sibling engine snapshot. The prior network layout is incompatible.
- Adopt StockfishEmbedded 1.13.0 and published ArasanEmbedded 1.4.0 together,
  with SwiftChessTools 1.4.0. Update the Arasan requirement and lockfile, retaining
  serialized engine lifetimes and Stockfish suspend/resume between turns.
- Prepare marketing version 1.6.1 (build 1) and align the release-validation
  version assertion.

### Added

- Live Stockfish-versus-Arasan UI coverage at 250 ms think time with Fast
  pacing, plus an explicit app-bundle assertion for the matching Stockfish net.

## 1.6.0 - 2026-10-08

### Added

- Shared start/previous/next/end navigation, direct move selection, selected
  scrolling, and Return to Live in both human-vs-engine and engine-vs-engine
  gameplay. Historical positions are read-only and keep their selected ply
  while new live moves arrive.
- Separate historical position status from live engine activity. Hide live
  suggestions on history, while preserving display preferences
  and existing pause/resume, completed-game, and Play Again behavior.
- Record primary exact engine evaluations by searched position and display
  matching scores while browsing, with engine/depth attribution and explicit
  Not evaluated states. Both gameplay modes retain scores for the current game;
  Play Again clears them, and navigation does not start historical analysis.
- Deterministic coverage for browsing during engine replies, returning to live,
  reset and stale-reply protection, and both gameplay modes.

### Changed

- Prepared marketing version 1.6.0 (build 1) and aligned the release-validation
  version assertion. The coordinated source dependency baseline is
  SwiftChessTools 1.4.0, StockfishEmbedded 1.12.1, and ArasanEmbedded 1.3.0 from
  the existing Package.resolved. Sibling path dependencies and the Arasan pin
  are unchanged; final candidate validation is a separate release gate.
- Consolidated documentation, retaining future demo ideas in the README rather
  than a separate workspace maintenance plan. History navigation received owner
  acceptance on Mac, physical iPhone/iPad, accessibility/layout, and docs.

- Use an authoritative live game independently of the displayed board, with
  the SwiftChessTools timeline/navigation APIs. Sibling source dependencies
  are retained.

### Fixed

- Keep long-game move numbers and their periods on one line through the shared
  SwiftChessTools move-list layout fix.
- Identify engine searches independently of their FEN/settings, preventing a
  delayed reply from an earlier search being accepted after an identical-position
  restart.

## 1.5.0 - 2026-10-03

### Added

- Added a gameplay Piece size slider (50–100%) and per-set Default reset in
  both human-vs-engine and engine-vs-engine modes, using SwiftChessTools'
  per-board rendering-scale overrides. Switching sets recalls their values
  for the current game; board geometry and engine state are preserved.

### Changed

- Adopted SwiftChessTools 1.3.0's per-set rendering-scale API while retaining
  the sibling source-package dependency.
- Aligned the built marketing version and release-validation assertion with
  1.5.0. Automated checks and physical iPhone, iPad, and Mac visual review
  passed for the piece-size feature.

## 1.4.0 - 2026-09-29

### Changed

- Replaced the sibling Stockfish Xcode-subproject/static-library link with the
  local `StockfishEmbedded` Swift package product.
- Bundle the verified sibling NNUE network with the app and provide its local
  URL through StockfishEmbedded's public initializer, so built apps no longer
  depend on an external runtime network-file setup.
- Validated the source-only release with StockfishEmbedded 1.12.0 and the
  complete local unit-test, generic iOS Release-build, and simulator UI gate.
- Use the iPhone 17 simulator as the default local and hosted validation
  destination; it remains overrideable through the documented environment
  setting.

### Fixed

- Suspend and resume the existing Stockfish instance across Arasan turns in
  engine-vs-engine play, avoiding a roughly 94 MB NNUE reparse on every switch
  while still serializing the wrappers' process-wide C++ stream ownership.

## 1.3.2 - 2026-09-28

### Changed

- Updated the shared Xcode scheme for Xcode 27 and validated the complete demo
  gate with Xcode 27.
- Validated against SwiftChessTools 1.2.1, ArasanEmbedded 1.3.0, and the
  StockfishEmbedded 1.10.0 source plus its Xcode 27 project update (`21660426`).
- Aligned the built marketing version and release-validation assertion with
  1.3.2.

## 1.3.1 - 2026-09-28

### Fixed

- Picked up SwiftChessTools 1.2.1's outside-coordinate board layout fix, which
  prevents an initial piece shift and keeps last-move highlights aligned with
  the playable squares.

### Changed

- Validated the source demo against SwiftChessTools 1.2.1, StockfishEmbedded
  1.10.0, and ArasanEmbedded 1.3.0.
- Aligned the built marketing version and release-validation assertion with
  1.3.1.

## 1.3.0 - 2026-09-20

### Added

- Added an in-game `None` / `Inside` / `Outside` coordinate-label preference
  using SwiftChessTools' external-coordinate API while preserving inside labels
  as the default.

### Changed

- Validated the demo against the `SwiftChessTools` 1.2.0,
  `StockfishEmbedded` 1.10.0, and `ArasanEmbedded` 1.3.0 source releases.
- Aligned the built marketing version and release-validation assertion with
  1.3.0.

## 1.2.4 - 2026-09-15

### Changed

- Updated the remote Arasan dependency to `ArasanEmbedded` 1.3.0, which embeds
  upstream Arasan `d507b7cc` and its fix for invalid late-move-reduction
  `std::clamp` bounds, along with the `arasanv8-20260906.nnue` network.
- Aligned the built marketing version and release-validation assertion with
  1.2.4.
- Kept the lock-protected blocking transport test fixture explicitly
  nonisolated for Xcode 27's stricter default-main-actor checking.

## 1.2.3 - 2026-09-12

### Changed

- Updated the source-level sibling integration to the `StockfishEmbedded`
  1.10.0 release, which vendors Stockfish 19 plus twelve subsequent upstream
  commits and uses the new `nn-1a298aa575a0.nnue` network.
- Kept the remote `ArasanEmbedded` dependency at the existing 1.2.0 release.
- Updated the test-only suggestion-arrow diagnostic so UI validation checks the
  board model after ChessUI intentionally hid decorative arrows from the
  VoiceOver navigation tree.
- Aligned the release-validation version assertion with 1.2.3.

## 1.2.2 - 2026-08-06

### Changed

- Made the shared Xcode project independent of any Apple Developer Team and
  added ignored local xcconfig overrides for a device builder's signing team
  and unique bundle-identifier prefix.

## 1.2.1 - 2026-08-06

### Changed

- Updated the remote Arasan dependency to `ArasanEmbedded` 1.2.0, which embeds
  upstream Arasan `95e90f5c` while preserving the physical-device-safe package
  initializer and existing public wrapper API.
- Validated the demo against the source releases of `StockfishEmbedded` 1.9.0,
  `ArasanEmbedded` 1.2.0, and `SwiftChessTools` 1.1.0.

### Fixed

- Wait for native Arasan teardown at the end of the app-hosted integration
  tests, preventing XCTest process exit from racing the engine thread's final
  NNUE evaluation and process-global C++ destruction.

## 1.2.0 - 2026-07-13

### Added

- Added deterministic provider-session tests for Stockfish and Arasan UCI
  handshake ordering, readiness barriers, and analysis replacement.
- Added a UI test that moves through ChessUI's accessible board squares so the
  board-to-view-model integration path is covered directly.
- Added a live Arasan-versus-Arasan UI regression test that follows six plies
  on a physical device, covering the startup path that previously terminated.
- Added dedicated light, dark, and tinted app-icon artwork.

### Changed

- Unified the two embedded-engine providers behind one shared lifecycle that
  preserves output ordering, waits for `uciok` and the correct `readyok`, and
  coordinates blocking native teardown away from the main actor.
- Disabled iPad multiwindow creation because each embedded engine supports one
  active instance per linked package copy.
- Improved accessibility with external-move announcements, adaptive
  accessibility-size control layouts, scrollable setup content, and UI-test
  diagnostics that no longer appear in the production VoiceOver tree.
- Hid Resign outside active human-vs-engine games and updated current project,
  source-only release, platform, dependency, and CI documentation.
- Made GitHub Actions optional and manually dispatched, moved the hosted
  headless checks into `Scripts/github-ci.sh`, and added a no-push dispatcher
  plus `Scripts/validate.sh` as the comprehensive local gate.
- Adopted Swift 6 language mode for the app target under the existing Xcode 26
  actor-isolation settings. The XCTest targets remain in Swift 5 mode because
  their main-actor test classes override nonisolated XCTestCase initializers.

### Fixed

- Retried an outstanding opponent turn when the user switches engines after an
  unrecoverable engine failure.
- Removed the obsolete ChessUI `setFEN` game-copy workaround while preserving
  full game identity, history, repetition state, and draw claims.
- Hardened extreme engine move-time, MultiPV, deterministic-suggestion, and
  test-delay inputs against overflow or invalid scheduling values.
- Updated `ArasanEmbedded` to 1.1.0, preventing physical Apple devices from
  terminating during Arasan startup while preserving upstream initialization.
- Aligned the built marketing version with 1.2.0 and stopped bundling the
  scenario authoring guide as an app resource.

## 1.1.3 - 2026-07-05

### Fixed

- Updated the Arasan engine dependency to `ArasanEmbedded` 1.0.6 so the demo
  consumes Arasan's upstream mate-distance-pruning root-cause fix for rare
  debug assertion crashes during engine-vs-engine play.

## 1.1.2 - 2026-07-02

### Changed

- Removed duplicate Engine vs Engine parameter controls from the setup screen;
  the game screen now owns White/Black engine selection, move-time budgets,
  pacing, and stress options.

## 1.1.1 - 2026-07-02

### Changed

- Changed terminal game alerts so dismissing the result keeps the final board
  and move history visible instead of returning immediately to setup.
- Changed completed Engine vs Engine games to expose a `Play Again` action that
  restarts from the initial position with the current engine-demo settings.

### Fixed

- Updated the Arasan engine dependency to `ArasanEmbedded` 1.0.5 so engine-vs-
  engine games avoid an Arasan debug assertion crash when a mate-range hash
  score is stored from a deeper ply.
- Added regression coverage for terminal scenario alerts, terminal back
  navigation, Engine vs Engine restart behavior, preserved restart settings,
  and stale-work prevention after completed engine-demo games.

## 1.1.0 - 2026-07-02

### Added

- Added an Engine vs Engine game mode that starts paused and lets the user run
  Stockfish and Arasan against each other.
- Added Engine vs Engine playback controls for Play/Pause, one-move Step, and
  post-move pacing.
- Added per-side engine and move-time configuration for Engine vs Engine games.
- Added optional Engine vs Engine stress controls that can randomize engine
  selection and/or move time before each move.

### Changed

- Kept Engine vs Engine board input read-only while applying generated moves
  through the same ChessCore-backed move path used by normal gameplay.
- Hid normal human-game engine, move-time, and suggestion controls in Engine vs
  Engine mode so demo-only controls own engine selection.
- Changed live engine searches from fixed-depth UCI requests to UCI `movetime`
  requests and derived the app-side safety timeout from the selected move time.
- Changed Engine vs Engine games to automatically claim threefold-repetition
  and 50-move draw claims while leaving human-vs-engine draw claims manual.
- Changed Engine vs Engine board updates to use instant move feedback so
  CPU-heavy searches cannot leave a temporary piece animation visible while the
  next engine thinks.
- Changed new games to start with the Sashite Merida piece set on the Classic
  Green board theme.
- Updated the Arasan engine dependency to `ArasanEmbedded` 1.0.4 so the demo
  consumes the upstreamed Apple Silicon NNUE fix from the current public
  package release.

### Fixed

- Added view-model coverage for Engine vs Engine pause, step, side-specific
  engine/move-time alternation, safety-timeout propagation, automatic draw
  claiming, and seeded stress randomization across ten ply.
- Added UI coverage that verifies Engine vs Engine starts paused with
  demo-only playback controls visible.

## 1.0.4 - 2026-06-30

### Added

- Added `ArasanEmbedded` as a second live engine option alongside Stockfish.
- Added an in-game engine picker for live games so future searches and
  suggestion analysis can use either Stockfish or Arasan.

### Changed

- Generalized live engine request handling so Stockfish and Arasan share the
  same serialized search, timeout, evaluation, and suggestion-arrow flow.
- Refreshed live evaluation and suggestion analysis when the selected engine or
  search depth changes, avoiding stale analysis after switching engines.
- Preserved the previous evaluation while selected-engine analysis refreshes so
  the evaluation bar does not snap to neutral while the replacement search is in
  flight.
- Updated the Arasan engine dependency to `ArasanEmbedded` 1.0.3 so Arasan
  evaluation output reflects material imbalances correctly on Apple Silicon and
  engine shutdown/restart is safe during active searches and engine switches.

### Fixed

- Added Demo integration coverage that verifies Arasan reports a queen-sized
  material advantage through both suggestion and evaluation-only UCI parsing
  paths.
- Added view-model coverage for stale engine and stale depth output after
  engine/depth changes.
- Added view-model regression coverage that plays ten ply while switching
  between Stockfish and Arasan after every engine reply.

## 1.0.3 - 2026-06-22

### Changed

- Delegated Stockfish NNUE setup to the sibling `StockfishEmbedded` checkout so
  SwiftChessDemo no longer duplicates the engine network filename in setup
  docs or CI.
- Updated GitHub Actions checkout usage to `actions/checkout@v7`.

## 1.0.2 - 2026-06-21

### Fixed

- Replaced the README iPhone screenshot with a normal gameplay capture that
  does not show UI-test diagnostics.

## 1.0.1 - 2026-06-21

### Added

- Added iPad and iPhone gameplay screenshots to the README so the public repo
  shows the reference app's regular-width and compact layouts.

### Fixed

- Removed an Xcode warning from scenario-index validation by making an
  immutable local value explicit.

## 1.0.0 - 2026-06-20

Initial public release.

### Added

- Added visible in-game chess piece set selectors backed by
  `ChessPieceSet.availableSets`, defaulting the demo to Art Deco Monochrome.
- Added visible in-game board theme selectors backed by
  `ChessBoardTheme.availableThemes`, defaulting the demo to Art Deco Monochrome.
- Added an in-game `Coordinates` switch for showing or hiding ChessUI rank and
  file coordinate labels.
- Added a visible in-game status display backed by `ChessGameStatusView`.
- Added a visible in-game move list backed by `ChessMoveListView` and
  `ChessMoveRecord`.
- Added optional in-game evaluation display backed by `ChessEvaluationBar` and
  parsed Stockfish `info score` output.
- Added optional in-game move suggestion arrows backed by ChessUI
  `ChessBoardArrow` rendering and Stockfish MultiPV analysis.
- Added visible in-game engine activity and brief recoverable timeout feedback
  in the existing status row.
- Added in-game display toggles for showing or hiding the status display and
  move list.
- Added an in-game display toggle for showing or hiding the evaluation bar.
- Added an in-game suggestions selector for showing zero, one, two, or three
  engine suggestion arrows.
- Added SwiftChessDemo UI tests that verify every bundled ChessUI piece set is
  selectable during a game.
- Added SwiftChessDemo UI tests that verify every bundled ChessUI board theme is
  selectable during a game.
- Added SwiftChessDemo UI coverage for the in-game coordinate-label toggle.
- Added SwiftChessDemo UI coverage for status display, move-list updates, and
  the new display toggles.
- Added SwiftChessDemo UI coverage for deterministic evaluation-bar rendering
  and toggling.
- Added SwiftChessDemo UI coverage for suggestion-arrow count selection,
  rendered arrow identifiers, and refresh after an opponent reply.
- Added PGN-backed scenario replay fixtures that can run deterministic game
  states without Stockfish.
- Added SwiftChessDemo UI coverage for scenario replay checkmate, terminal
  FEN-backed stalemate, and missing-scenario setup errors.
- Added SwiftChessDemo UI tests that exercise four full moves from both white
  and black perspectives using scenario-backed deterministic opponent replies.
- Added a broader PGN scenario corpus covering a longer opening line,
  promotion, insufficient material, castling, and en passant.
- Added a bundled scenario index and scenario-authoring guide for documenting
  deterministic replay fixtures.
- Added SwiftChessDemo UI coverage that validates the scenario index against
  bundled scenario JSON resources and PGN loading.
- Added app-hosted SwiftChessDemo unit tests for scenario loading, scenario
  index validation failures, and deterministic move-provider behavior.
- Added GitHub Actions CI that checks out the public sibling dependencies,
  downloads the required Stockfish NNUE file, and runs the app-hosted unit
  tests.

### Changed

- Changed SwiftChessDemo's original source license to MIT while documenting
  GPLv3 compliance requirements for the default app distribution that links
  Stockfish through `StockfishEmbedded`.
- Updated game-end handling to use ChessCore's `Game.status`,
  `Game.drawClaims`, and `Game.claimDraw(_:)` APIs for checkmate, stalemate,
  automatic draws, and claimable draw rules.
- Moved piece-set and board-theme selection off the launch screen and onto the
  game screen so display options can be reviewed without resigning.
- Moved the Stockfish depth control onto the game screen so the depth can be
  changed between searches during play.
- Added a visible opponent "thinking" state in the existing game-status row, so
  engine activity does not add a second status box or shift the board layout.
- Changed claimable draw handling so claim buttons surface through
  `ChessGameStatusView` instead of being claimed automatically.
- Changed the compact game layout to show the move list as a horizontal strip
  above the board, while regular-width layouts keep the side-panel move list.
- Changed engine-output handling to use SwiftChessTools' `ChessUCI` parser for
  Stockfish `info` and `bestmove` lines instead of local string splitting.
- Changed engine-input handling to use SwiftChessTools' `ChessUCI` command
  formatter for Stockfish handshake, position, and search commands instead of
  hand-built UCI strings.
- Separated opponent-move searches from suggestion-analysis searches so
  analysis output can render arrows without applying a move.
- Raised the Stockfish depth control's maximum value from 16 to 30.
- Changed the in-game suggestions selector to filter cached three-line MultiPV
  analysis instead of changing the Stockfish MultiPV count for each visible
  arrow count.
- Changed Stockfish replies to start searching immediately while preserving a
  minimum visible thinking interval before fast replies are applied.
- Reduced the normal visible engine thinking minimum from 2.5 seconds to 1.0
  second.
- Changed Stockfish timeout handling to request `bestmove` with `stop` and play
  the best move found so far when available instead of ending the game.
- Changed transient engine notices to clear automatically so the status row
  returns to the normal game status after a short interval.
- Renamed the in-game display-options section to `Preferences` and moved the
  native depth stepper to the bottom of that section.
- Clarified reference-app documentation for SwiftChessTools integration,
  scenario authoring, automated tests, and app-owned engine/scenario boundaries.
- Isolated deterministic non-Stockfish moves behind a `GameMoveProvider`
  abstraction so scenario replay and scenario-backed UI tests do not live
  directly in `GameViewModel`.
- Replaced the temporary hard-coded UI-test move path with scenario-derived
  move controls and deterministic scenario suggestions.
- Moved embedded Stockfish lifecycle, serialized UCI search requests, timeouts,
  and cancelled suggestion-output handling into `StockfishMoveProvider`.
- Clarified public setup documentation so SwiftChessDemo can be cloned with
  public sibling checkouts without requiring any parent workspace repo.
- Clarified automated-test documentation so hosted GitHub Actions runs the
  fast app-hosted unit tests while the full simulator UI suite remains the
  local release gate.

### Fixed

- Fixed GitHub Actions simulator selection by pinning CI to the macOS 26 runner
  and letting Xcode resolve the latest iPhone 17 Pro simulator instead of
  reusing a stale `simctl` UDID.
- Hardened scenario-backed UI smoke tests so Black-side startup works whether
  the opening scripted move is still pending or has already reached the board.
- Fixed suggestion-arrow engine analysis so changing suggestion counts and
  moving while analysis is active no longer starts overlapping embedded
  Stockfish instances.
- Preserved ChessCore move history and repetition state after animated board
  updates so draw status remains accurate while ChessUI renders from FEN.
- Corrected delayed engine-request cleanup so pending opponent replies are
  cancelled when the game view is dismissed or the engine is stopped.
