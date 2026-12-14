# Otter in SwiftChessDemo

Choose **Human vs Engine → Opponent → Otter** to play either color. Tap
**Start Game**, then expand **Otter settings** on the game screen. If you
play Black, Otter opens with its default settings. You can change settings
on your turn, just as you can with Maia.

In **Engine vs Engine**, choose Otter for White, Black or both on the game
screen. Each color keeps its own settings for this game, including across
engine changes and **Play Again**. Randomized engine selection includes Otter.

## What the controls mean

| Control | Default | Effect |
| --- | --- | --- |
| Side to move / White / Black | 1600–1699 | Predicted player's rating band, from <1100 through 2000+. |
| Opponent | 1600–1699 | Other player's band for this prediction. Does not edit the other side. |
| Temperature | 1.0 | Sample from the model. Lower values favor popular moves, higher values add variety. Zero takes the highest-ranked legal move. |
| Use recorded game history | On | Condition predictions on up to 20 preceding half-moves. |
| Simulated clock | 10 minutes | Select a time-control band: 30 seconds, 1, 3, 10 or 30 minutes with no increment. |
| Time remaining | 50% | Simulate how much of that time the player has left. |

These are prediction inputs, not guaranteed Elo strengths or a running clock.
The two sliders apply on release; the other controls apply immediately. A
change refreshes suggestions without reloading the game’s model. The Demo
disables **Move Time** for Otter. Top P is a Maia control, not an Otter input.

Suggestions show ranked legal moves with their original probabilities, even
when temperature changes the sampled reply. The optional evaluation bar uses
a separate Stockfish search, never Otter probabilities. In **Compare Ratings**,
switch models without changing the game. Otter compares three bands with the
same opponent, history on and a simulated 10-minute game at 50% time. It uses
the position shown when the sheet opened, including the replay cursor.

## Build and verify

Follow the [checkout instructions](../README.md#setup). Before opening Xcode,
run this in the Demo checkout:

```sh
Scripts/prepare-otter.sh
```

The script fetches [OtterEmbedded 1.0.0](https://github.com/Trickfest/OtterEmbedded/tree/1.0.0)
into ignored `Packages/DemoOtter/Upstream`. It checks the exact Git revision,
clean checkout and FP16 model SHA-256. Repeat runs verify the existing copy
offline. If verification fails, inspect the checkout and move it aside before
trying again. No sibling Otter checkout, model conversion or in-app download
is needed.

Xcode 27.2 may warn that the local SwiftChessTools checkout and MaiaEmbedded's
remote SwiftChessTools dependency have the same identity. This also occurs on
Demo 1.13.0. Verify that Xcode resolves SwiftChessTools to the local sibling;
the project uses one ChessCore for the app and both models.

OtterEmbedded and MaiaEmbedded both declare a target named `onnxruntime`.
SwiftPM rejects the duplicate targets even though their archives and checksums
match. The [Demo-only package](../Packages/DemoOtter/Package.swift) builds
Otter's unchanged C and Swift library sources against the same ONNX Runtime
1.24.2 supplied by MaiaEmbedded. It uses the sibling ChessCore and bundles
the FP16 network, policy vocabulary and [notice](../THIRD_PARTY.md#otterembedded).
Otter does not call Maia for predictions. When updating either package,
recheck the runtime version and checksum, library targets and resource list.

[OtterMoveProvider](../SwiftChessDemo/OtterMoveProvider.swift) calls the
Swift prediction API. One actor serves both sides, suggestions and rating
comparisons. Requests retain the game root and complete legal move prefix for
replay even when history conditioning is off. Only responses matching the
active request can affect play. Leaving the game unloads the model.

Run `Scripts/validate.sh --headless` for app-hosted tests and the unsigned
iOS Release bundle checks. These include real Otter predictions, both human
colors, every engine pairing with Otter, settings, cancellation, terminal
positions and comparison of a recorded move. For a manual check, play Black
against Otter, turn on suggestions, then revisit the opening and compare the
recorded move with **Compare Ratings**. In an engine match, try different
temperatures for White and Black and step several moves.
