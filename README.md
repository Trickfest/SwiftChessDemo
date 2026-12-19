# SwiftChessDemo

SwiftChessDemo is a demo app that demonstrates how to combine local chess
libraries into a realistic, shippable SwiftUI chess experience.
The code is intentionally small, readable, and heavily commented so you can
trace how each module contributes to the final behavior.
It is intended as a reference implementation for building an app with
SwiftChessTools, not as a minimal sample.

Licensing note: SwiftChessDemo's original source code is licensed under the MIT
License so it can be reused as reference app code. The default app target links
with Stockfish through `../StockfishEmbedded`; distributing that combined
Stockfish-linked app requires GPLv3 compliance. The app can also use the
permissively licensed `ArasanEmbedded` and `OtterEmbedded` packages and the
AGPL-3.0-only `MaiaEmbedded` package.
Combined app distribution must also account for Maia's package/model license.
See `LICENSE`, `LICENSES/`, and `THIRD_PARTY.md` for details.

Releases contain source only. Xcode builds the app and its source dependencies
and resolves one ONNX Runtime for both human-move models through SwiftPM.

## Explore an annotated game

On the setup screen, choose **Explore an Annotated Game**. Step to `1.e4` and
compare Black’s three replies. In the Sicilian line (`1...c5`), try `2.Nc3`
to see a nested alternative. **Return to Main Line** takes you back to the
fork after `1.e4`. The board marks, comments, and scores come from the selected
position in the bundled PGN. You can explore it offline without starting a game.

The [sample PGN](SwiftChessDemo/FirstReplies.pgn) and its
[SwiftUI destination](SwiftChessDemo/AnnotatedGameSampleView.swift) show how
to present an original study using only ChessCore and ChessUI.

## Custom board colors

In either game mode, choose **Preferences → Board → Mint (Custom)**.
With coordinates set to **Inside**, ranks and files appear in dark green
on pale squares and white on teal squares. **Outside** keeps the white
labels in the dark gutter. The palette follows you through move history
and into **Compare Ratings**.

<img src="Images/mint.png" alt="Mint board with contrasting coordinates, the e2 pawn selected and dots on e3 and e4." width="360">

[DemoBoardTheme.swift](SwiftChessDemo/DemoBoardTheme.swift) sets
`ChessBoardModel.customBoardColors` and leaves the last-move highlight
alone. Try **Warm Walnut**, then **Mint (Custom)**, then **Warm Walnut**
again. Switching back clears the custom colors and restores the wood grain.

## Custom piece artwork

Open **Preferences → Pieces** during **Human vs Engine** or **Engine vs Engine**.
You can also open the grid menu in the toolbar of **Explore an Annotated Game**.
Try switching sets while looking at a variation or reviewing a past move.
The selected position stays in place.

| Classic Staunton | Prism (Custom) | Custom Knights Only |
| --- | --- | --- |
| <img src="Images/classic-staunton.png" alt="Ivory and ebony Classic Staunton pieces." width="320"> | <img src="Images/prism.png" alt="Faceted pearl and midnight blue pieces with turquoise and amber accents." width="320"> | <img src="Images/custom-knights.png" alt="Prism knights among Sashite Merida pieces." width="320"> |
| Select the built-in `.classicStaunton` preset. ChessUI supplies every image. | The app supplies all twelve images. | The app supplies two knight images. Sashite Merida supplies the other ten. |

[DemoPieceSet.swift](SwiftChessDemo/DemoPieceSet.swift) combines ChessUI's
built-in choices with [Prism artwork from the app's asset catalog](SwiftChessDemo/Assets.xcassets/Prism).
To replace just the knights, return `nil` for all other pieces.

```swift
import ChessCore
import ChessUI
import SwiftUI

let knights = ChessPieceArtwork(renderingScale: 0.82) { piece in
    guard piece.kind == .knight else { return nil }
    return Image(piece.color == .white ? .prismWhiteKnight : .prismBlackKnight)
}

ChessBoardView(model: boardModel)
    .chessPieceArtwork(knights)
```

In a game, **Piece size** starts at 80% for both Classic Staunton and Prism.
**Knight size** starts at 82% for Custom Knights Only and leaves the other pieces at their
Sashite Merida size. Each choice remembers its own adjustment for the game.
**Default** resets only the selected choice. Drags, move animations, promotion
choices, history and the rating comparison board follow the selected artwork.
The annotated game has its own selection and uses the default sizes.
[AnnotatedGameSampleView](SwiftChessDemo/AnnotatedGameSampleView.swift) passes
the preset to `ChessAnnotatedGameView` and supplies any custom images with
`.chessPieceArtwork(_:)`. Switching pieces keeps your place in a variation.

## Play against Otter or Maia

Choose **Human vs Engine**, your side, and an **Opponent** before **Start Game**.
Configure Maia or Otter on the game screen. When you play Black, the engine
makes its first move using its default settings. Stockfish remains the default
opponent. To watch a match, choose **Engine vs Engine** and assign
either color to any of the four engines, including two copies of the same
player type. Use **Step** for a single move or **Play** for continuous play.

- **Otter** predicts human moves using two rating bands, recent game history,
  temperature and simulated time pressure. Expand **Otter settings** during
  play. Try temperature 0 for the most likely move or 0.8 for some
  variety. The simulated clock never counts down.
- **Maia** predicts human moves using two Lichess ratings, temperature, Top P
  and optional game history.
- **Stockfish** and **Arasan** search with the chosen move-time budget.
  Move Time is disabled for the two prediction models. When playing with
  either model, Stockfish supplies optional position scores separately. It
  does not choose the model's moves or suggestion arrows.

See [Otter setup and controls](Docs/OTTER.md) and [Maia integration](Docs/MAIA.md).
Both models run offline after building.

### Compare ratings

Tap **Compare Ratings** below the board, then switch between **Maia** and
**Otter**. The table compares the original move probabilities for three mover
ratings against one opponent. This works in either game mode, even when
neither prediction model is playing. Revisit a move before opening the panel
to see the recorded reply marked **Played**. The comparison uses the displayed
position without changing the game or the gameplay settings.

## Material and captured pieces

**Material** is on by default under **Preferences**. The two rows below the
board show what each player has captured. In a human game, **+1** means
you're up a pawn and **−3** means you're down three points, even when you
play Black. In an engine match, the score names the leader, such as
**Black +2**. Equal material reads **Even**.

The score counts the pieces on the displayed board. Pawns are worth 1,
knights and bishops 3, rooks 5 and queens 9. Kings add no points. A pawn
promoting to a queen adds eight points without appearing as a capture.
Step through history to see the balance and captures at each move.
**Evaluation** is separate and can be turned off without hiding material.

The [material view](SwiftChessDemo/GameMaterialView.swift) uses ChessUI's
`ChessPieceIcon` with the board's preset and custom artwork. The miniature
icons keep their own size when you change **Piece size**.

## Screenshots

The demo is designed to show the same app-owned chess experience adapting
between regular-width iPad layouts and compact iPhone layouts.
These screenshots predate the history-navigation controls described below.

<p>
  <img src="Images/swiftchessdemo-ipad-gameplay.jpg" alt="SwiftChessDemo gameplay on iPad Pro, showing the board, evaluation bar, preferences, and move list." width="640">
</p>

<p>
  <img src="Images/swiftchessdemo-iphone-gameplay.jpg" alt="SwiftChessDemo gameplay on iPhone, showing the compact move list above the board and preferences below." width="360">
</p>

## Setup

The validated development host is Xcode 27.3 on an Apple-silicon Mac. The app
uses Swift 6 language mode and targets iOS 26. Initial package resolution and
model downloads require network access. The current Arasan source snapshot
supports arm64, including on the iOS simulator.

Keep the SwiftChessTools and SwiftChessDemo sibling checkouts in sync.
The Mint palette uses `ChessBoardColors`, introduced in SwiftChessTools 1.8.0.

### Release dependency baseline

SwiftChessDemo 1.18.0 uses these coordinated source versions.

| Dependency | Version | Resolution |
| --- | --- | --- |
| SwiftChessTools | 1.8.0 | Local sibling checkout for custom board colors, piece icons, custom artwork, annotated studies and move navigation |
| StockfishEmbedded | 1.18.0 | Local sibling checkout and its verified NNUE asset |
| ArasanEmbedded | 1.8.1 | Published remote revision recorded in Package.resolved |
| MaiaEmbedded | 2.2.0 | Exact public release resolved by SwiftPM and recorded in Package.resolved |
| OtterEmbedded | 1.0.0 | Exact Git revision and model verified by `Scripts/prepare-otter.sh` |
| ONNX Runtime | 1.24.2 | NuGet-derived XCFramework resolved and verified by SwiftPM |

The Demo uses Stockfish upstream `84eda064` with SFNNv20 weights
`nn-f12a5c2e781c.nnue` and Arasan upstream `fd331c42` with its version-11
weights `arasanv11-20261205.nnue`. The Arasan requirement starts at 1.8.1 and
accepts compatible releases within major version 1. The lockfile selects 1.8.1.
SwiftPM does not pin local path dependencies. To reproduce 1.18.0, use the
listed source tags for sibling checkouts.

Both engines now support app folders with consecutive spaces. Arasan also
fixes startup when the app or any enclosing folder has a single space.
When upgrading, update the Stockfish sibling checkout and rerun its network
download script before building. Resolve the Xcode packages to get the
Arasan fix. Its bundled network is unchanged from 1.8.0.

### Checkout layout

SwiftChessDemo expects `SwiftChessTools` and `StockfishEmbedded` to be sibling
Swift package checkouts. SwiftPM fetches `ArasanEmbedded` and `MaiaEmbedded` from
GitHub. The parent folder can be any local directory.

These commands check out the matching sources for SwiftChessDemo 1.18.0.

```sh
mkdir swift-chess-demo-dev
cd swift-chess-demo-dev

git clone --branch v1.18.0 https://github.com/Trickfest/SwiftChessDemo.git
git clone --branch v1.8.0 https://github.com/Trickfest/SwiftChessTools.git
git clone --branch v1.18.0 https://github.com/Trickfest/StockfishEmbedded.git
```

The resulting layout should be:

```text
swift-chess-demo-dev/
|-- SwiftChessDemo
|-- SwiftChessTools
`-- StockfishEmbedded
```

Run these commands from the parent directory before opening the project in
Xcode or building it with `xcodebuild`:

```sh
(cd StockfishEmbedded && Scripts/download-nnue.sh)
(cd SwiftChessDemo && Scripts/download-maia-model.sh)
(cd SwiftChessDemo && Scripts/prepare-otter.sh)
```

The tagged project uses `Package.resolved` to pin MaiaEmbedded and ArasanEmbedded.
MaiaEmbedded's manifest pins the runtime archive by URL and SHA-256 checksum.
The new Otter preparation step checks out the public source and bundled model
under ignored `Packages/DemoOtter/Upstream`. Run it once before opening Xcode
even if upgrading an existing checkout. The [Demo adapter](Docs/OTTER.md)
keeps both models on the same runtime without modifying upstream code.

See [Maia integration](Docs/MAIA.md#setup-and-source-organization) for upgrade
steps and package resolution troubleshooting.

The Stockfish download script chooses and verifies the network required by its
vendored source. The Xcode project copies that sibling file into the app bundle
and the app supplies its local URL to `SFEngine`. Arasan's Swift package supplies
its network as a resource bundle. A built app contains the models for all
four engines.

See `../StockfishEmbedded/README.md` for the authoritative package quick start
and asset instructions. When StockfishEmbedded changes networks, update the
file reference in `SwiftChessDemo.xcodeproj` to the new filename.

### Physical-device signing

The public project does not select an Apple Developer Team. Simulator builds
need no signing setup. To run on an iPhone or iPad, create the ignored local
configuration and enter the Team ID for your own Apple Developer membership:

```sh
cp Configurations/Signing.local.xcconfig.example \
  Configurations/Signing.local.xcconfig
```

Then replace `YOUR_TEAM_ID` and `YOUR_REVERSE_DNS_PREFIX` in
`Signing.local.xcconfig`. The prefix must be one you control, such as
`com.example.yourname`, because Apple bundle identifiers are unique to a
developer account. Even an individual developer membership has a Team ID; the
term does not imply that multiple people work on the project. Keep this
account-specific file uncommitted. Use it instead of changing the Team or
Bundle Identifier fields in Xcode, which may write target-level overrides into
the shared project file.

In both game modes, the Preferences size slider (50–100%) uses
`ChessBoardModel.pieceRenderingScaleOverrides` for presets and
`ChessPieceArtwork(renderingScale:imageForPiece:)` for
[custom pieces](#custom-piece-artwork). A new game starts with default sizes.

### Game history navigation

The demo uses the sibling SwiftChessTools APIs
`GameTimeline`, `ChessMoveNavigationView`, selected-move scrolling, and
`ChessBoardModel.setGame(_:)`. These navigation APIs were introduced in
SwiftChessTools 1.4.0.

In both **Human vs Engine** and **Engine vs Engine**, use the four navigation
buttons to go to the initial position, previous move, next move, or current
end. Click or tap a move to see its resulting position. The move list keeps
the selected move visible, including after more live moves arrive.

Earlier positions are explicitly read-only. The history indicator shows which
position you are viewing and provides **Return to Live**. Browsing does not
pause engines, start analysis of an old position, take a move back, or replace
the game. A pending opponent reply may finish while you browse, and automatic
engine-vs-engine play continues unless you explicitly press Pause. Your selected
historical position stays put; returning to the end resumes live following.
Human moves require returning to the live end.

Historical status describes the displayed position, while engine activity and
game results remain explicitly live. With Evaluation enabled, the bar shows
the score recorded for the selected historical position, labelled with its
engine and search depth when supplied. Positions without a recorded score show
`--` and **Not evaluated**. Returning to Live restores the latest live score.
Suggestion arrows remain hidden while browsing, then return when appropriate.
Coordinates, piece size, piece set, theme, and perspective remain unchanged.
Completed games remain browsable; **Play Again** resets engine-demo history to
its initial position and retains the current display/demo preferences.

Recorded evaluations are captured during ordinary play or live analysis and
kept in memory for the current game. The app retains the latest exact score
from the primary engine line at the searched position, before its move is
applied, normalized so positive scores favor White. Engine-vs-engine history
can contain estimates from different engines and search budgets. Browsing
does not run a new search or fill missing scores; deterministic scenario replay
normally has no evaluations. Play Again clears the previous game's scores.

The app deliberately leaves the shared navigation widget's keyboard shortcuts
off so arrows remain available to the piece-size slider and other controls.

Implementation pattern for package consumers:

- Keep one authoritative `Game` for rules, engines, claims, and results.
- Keep a `GameTimeline` and selected ply for recorded-position browsing.
- Install an independent full-game copy in the board with `setGame(_:)`;
  never use the historical board's FEN to validate a live engine reply.
- Give each engine request a distinct identity, so an old reply cannot match
  a new search merely because its FEN and settings are identical.
- Capture the searched ply and cache its normalized primary score, FEN, engine,
  and depth in app-owned state. Use only a matching record for historical
  display; an absent score remains unavailable.
- Route move-list taps and navigation buttons through the same app-owned
  selection method. Neither ChessUI nor GameTimeline owns engine lifecycle.

How it all fits together:
- `ChessCore` owns board state, legal move generation, move application, PGN
  parsing, FEN serialization, SAN move records, game status, and draw claims.
- `ChessUI` renders the board and emits user move gestures. It also supplies
  the visible chessboard components used by the demo: piece sets, board
  themes, coordinate labels, `ChessGameStatusView`, `ChessMoveListView`,
  `ChessEvaluationBar`, `ChessMoveNavigationView`, and app-supplied
  `ChessBoardArrow` suggestions.
- `ChessUCI` formats UCI command strings and parses `info` and `bestmove`
  lines into typed values.
- SwiftChessDemo owns app policy: view-model state, engine timing, move-provider
  selection, user display preferences, recoverable engine status feedback,
  error handling, and when validated moves should mutate the game.
- `StockfishMoveProvider` and `ArasanMoveProvider` adapt their native wrappers
  to one shared app-local session that owns ordered output delivery, UCI
  handshake/readiness barriers, serialized searches, bounded timeouts, and
  coordinated off-main suspension or teardown.
- `OtterMoveProvider` uses Otter's Swift API directly. `MaiaMoveProvider`
  uses MaiaUCI for play. Both provide ranked human move likelihoods and
  reuse their game-scoped models in the comparison sheet.
- `ScenarioReplayMoveProvider` supplies deterministic non-live-engine moves for
  scenario replay and scenario-backed tests.
- The sibling `../StockfishEmbedded` Swift package supplies engine moves over
  the UCI protocol via `SFEngine`; SwiftChessDemo supplies the bundled NNUE URL
  when it creates the engine.
- The `ArasanEmbedded` Swift package supplies an alternative engine over the UCI
  protocol via `ArasanEngine`.

Data flow at a glance:
- User moves on the board -> `ChessUI` -> `GameViewModel.handleUserMove`.
- The move is validated/applied to the authoritative live `ChessCore.Game`
  and appended to the recorded timeline.
- At the live end the board receives the updated live game; while browsing,
  it keeps the selected reconstructed prefix. `positionFEN` describes the
  display; `livePositionFEN` describes engine authority.
- Terminal game state and claimable draws are read from ChessCore's
  `Game.status` and draw-claim APIs, then rendered with `ChessGameStatusView`.
- Legal moves are also captured as `ChessMoveRecord` values before they are
  applied, so `ChessMoveListView` can render SAN without owning the game.
- Stockfish, Arasan and Maia use UCI commands. Otter receives a typed
  request containing the starting position, recorded moves and model inputs.
  The app validates the returned move against the live game in every case.
- Opponent searches start immediately after the user's move. SwiftChessDemo
  keeps a minimum visible thinking interval before applying very fast replies,
  but it does not add that interval on top of slower real searches.
- The scoring engine streams `info` lines through its provider, where
  `ChessUCI` parses them into White-positive evaluation values for
  `ChessEvaluationBar`.
- Stockfish and Arasan searches use UCI `go movetime`, so the selected move-time value is
  the engine's intended thinking budget. SwiftChessDemo also keeps an app-side
  safety timeout slightly above that budget, asks the engine to stop if needed,
  applies the returned `bestmove` when available, and uses the existing status
  display for a brief nonfatal notice before returning to the normal game
  status.
- On the human player's turn, suggestions use up to three ranked moves from
  the selected provider: MultiPV search lines or original model probabilities.
  ChessUI renders the requested number of arrows. A sampled human-model move
  need not be the highest-probability suggestion.
- Engine-vs-engine mode starts paused with default Stockfish-vs-Arasan
  settings. The game screen is the single place to choose White and Black
  engines, move-time budgets, pacing, and stress options before pressing Play
  or Step.
- Both game modes use the same provider-specific timeouts. Search budgets
  apply only to Stockfish and Arasan, not Otter or Maia.
- Both native wrappers temporarily redirect process-wide C++ standard streams,
  so the demo never runs them concurrently. At a cross-engine boundary it
  suspends Stockfish after `bestmove`, runs Arasan, and then resumes the same
  Stockfish instance. This preserves Stockfish's parsed NNUE network instead of
  paying its load cost on every Stockfish turn; providers without a resumable
  state still use terminal teardown and fresh construction.
- Engine-vs-engine mode automatically claims ChessCore draw claims such as
  threefold repetition and the 50-move rule. Human-vs-engine games leave those
  claimable draws available to the player instead of ending automatically.
- Completed games keep the user on the game screen after the result alert is
  dismissed, so the final board and move history can still be inspected. In
  engine-vs-engine mode, the primary playback control becomes `Play Again` and
  restarts from the initial position while preserving the current demo settings.
- Engine-vs-engine stress mode can randomize the engine and/or move-time budget
  before each move within a configured range. Randomization happens before a
  search starts, never while an engine request is in flight, so the mode is
  useful for exercising engine switching and safety-timeout boundaries without
  changing the normal human-vs-engine game.
- Scenario replay uses a named JSON scenario plus a bundled PGN fixture. The
  PGN is parsed through `ChessCore.PGNSerializer`, concrete moves are held in
  memory, and the same move-application path updates the board, move list, and
  status UI without starting a live engine.

Reference-app boundaries:
- SwiftChessTools provides reusable chess building blocks; SwiftChessDemo shows
  one app-owned composition of those blocks.
- ChessUI renders app-supplied state. It does not decide legal policy, own the
  game model, run engines, choose suggestion moves, or apply moves on behalf of
  the app.
- ChessUCI formats and parses protocol text. It does not start an engine,
  serialize searches, choose move-time or MultiPV policy, or decide how
  analysis should affect UI.
- Stockfish integration lives in the default app target through
  `StockfishEmbedded`. That linked distribution must comply with GPLv3.
  `ArasanEmbedded` is also available from the same game screen as a
  permissively licensed engine option.
- The scenario system is an app-level test and demonstration harness, not a
  SwiftChessTools public API.

Key files to read:
- `SwiftChessDemo/ContentView.swift`: setup UI for choosing the game mode,
  human side and opponent.
- `SwiftChessDemo/GameView.swift`: board UI, live piece-set, board-theme,
  engine-selection, and none/inside/outside coordinate-label switching during
  play, visible ChessUI status and move-list components, status-row engine
  activity and timeout notices, optional evaluation-bar display, in-game engine
  move-time control, selectable move-suggestion arrows, engine-vs-engine
  playback controls, terminal-result handling, compact horizontal move-list
  layout on iPhone, and read-only history navigation in both gameplay modes.
- `SwiftChessDemo/GameViewModel.swift`: display state, safe move application,
  provider event handling, minimum-visible-thinking timing, recoverable timeout
  fallback, evaluation normalization, selected-engine MultiPV suggestion
  mapping, engine-vs-engine loop control, automatic draw-claim policy for
  engine-vs-engine games, engine-demo replay reset behavior, stress-mode
  randomization, live/displayed-game separation, and ChessCore game-status
  integration.
- `SwiftChessDemo/EngineDemoConfiguration.swift`: value types that describe
  engine-vs-engine mode, per-side engine/move-time settings, pacing, and
  optional deterministic stress randomization.
- `SwiftChessDemo/StockfishMoveProvider.swift`: thin Stockfish transport adapter
  and app-local facade over the shared embedded-engine session.
- `SwiftChessDemo/ArasanMoveProvider.swift`: thin Arasan transport adapter and
  app-local facade over the shared embedded-engine session.
- `SwiftChessDemo/OtterMoveProvider.swift` and `OtterSettings.swift`: direct
  prediction, cancellation, move selection and simulated game context.
- `SwiftChessDemo/RatingComparison.swift` and `RatingComparisonView.swift`:
  snapshot-based probability tables for either human-move model.
- `SwiftChessDemo/GameMaterial.swift` and `GameMaterialView.swift` calculate
  the displayed position's material balance and show captures since the
  starting position, including games that start from a FEN.
- `SwiftChessDemo/EmbeddedEngineProviderSession.swift`: shared handshake,
  readiness, search serialization, timeout, ordered-output, and asynchronous
  native teardown policy for the UCI providers.
- `SwiftChessDemo/DemoEngineProvider.swift`: app-local engine abstraction and
  shared request/event models used by live engine providers.
- `SwiftChessDemo/GameScenario.swift`: scenario-file loading and PGN validation
  for deterministic replay fixtures.
- `SwiftChessDemo/GameScenarioIndex.swift`: bundled scenario catalog loading and
  validation used to catch scenario-resource drift.
- `SwiftChessDemo/GameMoveProvider.swift`: deterministic move-provider
  abstraction used by scenario replay and scenario-backed UI tests.
- `SwiftChessDemo/Scenarios/`: checked-in scenario index, JSON definitions, and
  PGN fixtures. `Docs/SCENARIOS.md` is the authoring guide.
- `SwiftChessDemoTests/GameScenarioUnitTests.swift`: fast unit coverage for
  scenario loading, index validation, deterministic move-provider behavior,
  live-analysis refreshes, and engine-vs-engine playback/restart/stress
  behavior.
- `SwiftChessDemoUITests/SwiftChessDemoUITests.swift`: UI coverage for available
  in-game piece-set selection, board-theme selection, coordinate-label placement,
  live-engine selection, status, move-list, evaluation and material display options,
  selectable suggestion arrows, engine-vs-engine setup and game-screen controls,
  scenario replay including terminal-result dismissal, and four-full-move game
  flows from both white and black perspectives.

Automated tests:
- Run the expected comprehensive local gate from this repo root:

```sh
Scripts/validate.sh
```

- `Scripts/validate.sh` runs the app-hosted unit tests, the generic iOS Release
  build and its built-product assertions, and the complete simulator UI-test
  target. Set `SWIFT_CHESS_DEMO_SIMULATOR_DESTINATION` to use another installed
  arm64 simulator when needed.
- GitHub Actions is optional, manual-only, and does not run for pushes or pull
  requests. Dispatch it with `Scripts/run-github-ci.sh [branch-or-tag]`; the
  selected ref and workflow must already be pushed because the helper never
  commits or pushes.
- The hosted workflow checks out `SwiftChessDemo`, `SwiftChessTools`, and
  `StockfishEmbedded` as siblings at the specified release refs and downloads
  the Stockfish and Maia models. `Scripts/github-ci.sh` prepares Otter, runs the app-hosted
  unit tests with SwiftPM package resolution and verifies the generic iOS
  Release build. The simulator UI suite remains local.
- Hosted validation is supplemental and nonblocking. A missing or failed run,
  including one GitHub cannot start because Actions credits are unavailable,
  does not mean the code failed validation; `Scripts/validate.sh` is the local
  gate.
- The shared local scheme includes both fast scenario unit tests and full UI
  tests. The unit tests run inside the demo app host so `Bundle.main` loads the
  same bundled scenarios the app uses at runtime.
- All four real providers handle the same opening, Black-to-move,
  promotion, checkmate, and stalemate positions, then search again after the
  terminal positions. Assertions check legal moves and exact request identity,
  not matching engine choices or scores. Otter also plays both colors
  against every other engine and itself. Shared fake-transport tests exercise
  readiness replacement, timeouts, late output, and cross-engine teardown with
  each wrapper's actual startup sequence; Stockfish suspend/resume remains a
  separate engine-specific check.
- Scenario replay tests set `SWIFT_CHESS_DEMO_SCENARIO=<scenario-id>` and
  optionally `SWIFT_CHESS_DEMO_SCENARIO_REPLAY_DELAY=0`. Each scenario id maps
  to a JSON file in `SwiftChessDemo/Scenarios`; the JSON points at the PGN
  fixture that supplies the validated move list.
- The game-flow UI tests run named scenarios in `testDrivesWhite` or
  `testDrivesBlack` mode so one side is driven by UI-test taps while the
  scenario supplies the opposing replies. This keeps move-flow coverage
  deterministic without starting a live engine.
- The game-flow tests set `SWIFT_CHESS_DEMO_UI_TEST_ENGINE_MOVE_TIME_MS=250` to
  keep simulator runs fast. UI tests that exercise live engine replies can also
  set `SWIFT_CHESS_DEMO_UI_TEST_ENGINE_REPLY_DELAY=1.0` to reduce the visible
  thinking pause. Normal app launches do not set these flags and default to
  Stockfish unless the player chooses another engine.
- Engine-vs-engine unit tests use fake engine providers to verify that Play,
  Pause, Step, per-side engine/move-time settings, safety-timeout propagation,
  automatic draw-claim policy, and seeded stress randomization behave
  deterministically without starting live engine processes.
- Engine-vs-engine UI coverage verifies that the setup mode keeps duplicate
  engine-demo controls off the setup screen, then launches into a paused game
  with demo-only playback controls visible and the normal live-game engine
  picker hidden.
- Live UI tests cover human games against Stockfish, Arasan and Otter.
  Mixed matches include both Stockfish/Arasan color assignments and
  Otter versus Maia with Fast pacing and six recorded plies. These complement, rather than
  replace, deterministic scenario tests and owner testing on physical devices.
- History model tests verify read-only browsing, live replies while an older
  position stays selected, return-to-live play, explicit draw outcomes, reset,
  settings retention, and rejection of stale same-position engine requests.
  UI coverage exercises pending replies, direct selection and long-list
  scrolling, display preferences, completed games, and real-engine demo
  playback while browsing. Engine-specific best moves are not assumed.
- Evaluation-bar UI coverage can set `SWIFT_CHESS_DEMO_UI_TEST_EVALUATION`
  values such as `cp:85`, `mate:white:3`, or `mate:black:2` so the visual state
  is deterministic without live engine analysis.
- Suggestion-arrow UI coverage uses scenario-backed move suggestions plus
  optional `SWIFT_CHESS_DEMO_UI_TEST_SUGGESTION_ARROW_COUNT` values from `0`
  through `3` so rendered arrows are deterministic without live engine analysis.
- Scenario-index coverage sets `SWIFT_CHESS_DEMO_VALIDATE_SCENARIO_INDEX=1` so
  the app validates `Scenarios/index.json`, bundled scenario JSON files, and
  PGN loading through the same bundle path used at runtime.

Scenario files:
- `SwiftChessDemo/Scenarios/index.json` is the durable scenario catalog. It
  lists every scenario id, tags, purpose, selected metadata, and the PGN
  resource each scenario uses.
- Scenario JSON is the per-scenario test description: id, title, PGN resource,
  playback mode, optional perspective, optional stop ply, and expected-status
  notes.
- PGN remains the readable source of moves. SwiftChessDemo does not check in a
  normalized move-list artifact; it parses and validates the PGN on launch.
- Supported playback modes are:
  - `automaticReplay`: replay both sides without user input or a live engine.
  - `testDrivesWhite`: expose test-only buttons for White moves and let the
    scenario provide Black replies.
  - `testDrivesBlack`: expose test-only buttons for Black moves and let the
    scenario provide White replies.
- See `Docs/SCENARIOS.md` for scenario authoring steps,
  index-field expectations, and the manual launch environment variables.

Engine and rules dependencies:
- `../SwiftChessTools`: public sibling checkout that provides the `ChessCore`,
  `ChessUI`, and `ChessUCI` Swift package products.
- `../StockfishEmbedded`: public sibling checkout that provides the
  local `SFEngine` Swift package product. Its ignored NNUE file is copied into
  the app bundle by the Xcode project.
- `ArasanEmbedded`: public Swift package dependency resolved from GitHub that
  provides the `ArasanEmbedded` product.
- `MaiaEmbedded`: remote SwiftPM dependency supplying Maia, MaiaUCI and
  the shared ONNX Runtime.
- `OtterEmbedded`: pinned public checkout built through `Packages/DemoOtter`.
- The parent folder can be any local directory; it does not need to be a Git
  repo.
- Because the two local package dependencies are sibling source checkouts rather
  than pinned remote package references, coordinated release notes should record
  the tested SwiftChessTools and StockfishEmbedded tags. Release those siblings
  before tagging SwiftChessDemo.
- Reference details live in `THIRD_PARTY.md`.

## Future Ideas

These are candidates, not scheduled work or release requirements:

- An in-app picker for deterministic bundled scenarios.
- Independent suggestion search-time controls and configurable safety timeouts.
- More scenario coverage for unusual endgames, draw claims, promotions, and
  long games, plus short README videos.
- Additional move providers using the common search or prediction interface.
- App Store distribution, subject to separate approval and licensing review.

Reusable rules/UI stay in SwiftChessTools; engine lifecycle remains app-owned.
