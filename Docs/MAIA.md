# Maia integration

SwiftChessDemo links MaiaEmbedded for direct prediction and MaiaUCI for play.
SwiftPM downloads the NuGet-derived ONNX Runtime 1.24.2 XCFramework and checks
its SHA-256 against the value in MaiaEmbedded's manifest.

## Setup and source organization

Run the following command from the Demo repository to prepare the model.

```sh
Scripts/download-maia-model.sh
```

Open `SwiftChessDemo.xcodeproj` and allow Xcode to resolve the packages. To
resolve them from the command line, run the following command.

```sh
xcodebuild -resolvePackageDependencies -project SwiftChessDemo.xcodeproj -scheme SwiftChessDemo
```

If the artifact fails to download or fails verification, follow the package's
recovery steps.
[MaiaEmbedded troubleshooting guide](https://github.com/Trickfest/MaiaEmbedded/blob/v2.2.0/Docs/Troubleshooting.md)

When upgrading to SwiftChessDemo 1.12.0, open the updated project and resolve
packages again. Xcode fetches MaiaEmbedded 2.2.0, which provides the rating
comparison API and the shared session for MaiaUCI. An existing verified model
can be reused. Projects upgrading from SwiftChessDemo 1.10.0 also move from a
script-provisioned Maia checkout to the public SwiftPM dependency.

The project copies its pinned, ignored `Resources/Models/maia3-79m.onnx` into
the app bundle. `MaiaMoveProvider`
adapts MaiaUCI to EmbeddedEngineProviderSession, following the other provider
facades. MaiaSettings owns the gameplay controls. The provider shares a single
game-scoped MaiaSession between the UCI adapter and the comparison panel. The
session loads on first use and stays warm for the game. When leaving the game,
the shared coordinator drains the adapter and the native session before a
new game can load its model. Stockfish and Arasan keep their serialized
process-stream ownership.

## Behavior

Select Maia for human play, either engine-demo color, or randomized stress mode.
The expandable settings control exposes self/opponent Lichess ratings, temperature,
TopP and optional recorded history. Ratings are relative to the current side to
move and its opponent. Human games have one settings group immediately below the
engine selector. Engine demos have independent White and Black settings below
their respective engine selectors; each side's opponent rating is its own model
input, not an automatic change to the other side's settings. The same loaded Maia
provider accepts each side's options before its move; a second model is unnecessary.
Settings stay visible but disabled/gray when their engine is not Maia. Move Time
also stays visible but is disabled for Maia, preserving the layout when switching.
Recorded history is enabled by default. Ratings and the history toggle apply
immediately; Temperature and Top P apply when the slider is released. Changes
cancel stale Maia analysis and refresh suggestions using the existing loaded
model. Independent Stockfish evaluation can finish without restarting.
Settings can change during an idle/player turn or a paused engine demo, including
after a completed game. Play Again uses the updated settings; settings remain
locked while an opponent move or engine-demo playback is active.

Requests carry the real game root and legal recorded moves so history mode and
draw state are reproducible. Browsing a historical board does not change the
live engine request. Candidate arrows use base human-move likelihood ranking;
the displayed percentages remain original probabilities. A sampled move can
differ from the highest-ranked candidate. Changing move time does not add Maia
search or change its strength.

Maia's UCI OutcomeScores option remains off. Stockfish supplies actual searched
evaluations for games involving Maia, using a separate 250 ms display-only search
after each engine-demo move and before Maia's player-turn suggestions. Maia
still selects its own moves and suggestions; the Stockfish evaluation bestmove
is never played. Mixed games use Stockfish scores consistently, including when
Arasan chooses a move. Searches finish before playback advances, with native
ownership serialized through the existing lifecycle coordinator.

The bar remains visible according to the user's Evaluation preference for all
move engines, retaining the last score while the next one is computed. Its space
therefore stays fixed as the engines alternate. No extra visible source label
is added; the source is available in accessibility descriptions and the existing
recorded-history metadata. Exact request/FEN/ply guards reject old scores after
moves, reset or engine switches. Hiding the bar cancels an evaluation and resumes
the appropriate game/analysis work; evaluation failure does not stall playback.
Policy text is shown for Maia suggestions, avoiding fleeting layout changes
from the move-producing policy stream.

## Compare Maia ratings

Open **Compare Maia Ratings** below the board in Human vs Engine or Engine vs
Engine with any selected engine. The panel captures the displayed position
when opened, including a position selected through the replay controls. Its
preview identifies the position and side to move while play or replay can
advance behind the panel.

Choose three mover ratings and a single opponent rating. The table updates
automatically. Maia uses the same model, position, and recorded board history
for all three columns. The percentages are the original legal-move probabilities
before Temperature and Top P are used for sampling. They describe predicted
human choices at Lichess rating levels. Stockfish evaluation remains on the
game board.

The table puts the actual recorded move first when available, then shows the
three most likely moves from each column. **Other moves** combines the remaining
probabilities. Closing the panel returns to the game with its engine settings
and replay selection intact.

## Local verification

```sh
SWIFT_CHESS_DEMO_SIMULATOR_DESTINATION='platform=iOS Simulator,name=AVAILABLE_IPHONE' Scripts/validate.sh --headless
```

The headless command resolves packages, runs app-hosted tests, and builds the
unsigned iOS Release app. It verifies the Stockfish, Arasan, and Maia model
assets in the app bundle. Run
`Scripts/validate.sh` without `--headless` to include the complete simulator UI
suite. Provision the verified Maia model before running either command.

Tests cover Maia legal/promotion/terminal recovery, ratings/history propagation,
independent White/Black settings, immediate edits without model teardown,
completed-game settings changes and their use by Play Again,
both player colors, stale probability/evaluation events, separate score/move ownership,
shared lifecycle behavior and real Maia-versus-Stockfish/Arasan games with each
color assignment. Existing Stockfish and Arasan unit/integration cases still run.
The comparison UI test opens a historical position, checks its recorded move
and the model's probabilities, changes a rating, and confirms the replay cursor
is preserved.

For a comparison smoke check, start a game, open **Compare Maia Ratings**, and
change one of the three ratings. After at least one reply has been played,
revisit the position before it and reopen the comparison. The reply appears
first with the **Played** badge.

For a live UI smoke check, start an Engine vs Engine game and select Maia for
White. Tap **Step** and confirm that the move list records one White move.

The [MaiaEmbedded testing guide](https://github.com/Trickfest/MaiaEmbedded/blob/v2.2.0/Docs/Testing.md)
covers the package's native inference and hardware validation. For a fresh
checkout with an empty SwiftPM cache, follow the
[setup instructions](../README.md#setup). SwiftPM verifies the separately hosted
runtime archive.

## Source-release packaging

SwiftChessDemo 1.13.0 pins public MaiaEmbedded 2.2.0 and ArasanEmbedded 1.8.0
in `Package.resolved`. MaiaEmbedded selects the checksum-pinned ONNX Runtime
1.24.2 archive. Use the matching SwiftChessTools 1.5.0 and StockfishEmbedded
1.17.0 sibling source tags. The model download script verifies the model
checksum before Xcode copies the file into the bundle.

Releases contain source only. Do not attach prebuilt apps, frameworks, engines,
or downloaded model weights. Personal signing stays in the ignored local
configuration. Hosted checks are optional/manual; App Store publication is a
separate action.

## Notices

Original Demo source remains MIT. The app additionally links AGPL-3.0-only
Maia code/model; see THIRD_PARTY.md and LICENSES/AGPL-3.0.txt, plus the package's
pinned provenance and retained upstream notices. Downloaded weights, build
products, personal signing data and device IDs must remain untracked.
