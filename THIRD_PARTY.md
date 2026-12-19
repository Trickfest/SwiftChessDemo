# Third-Party Dependencies

This repo expects `SwiftChessTools` and `StockfishEmbedded` to be sibling
checkouts next to `SwiftChessDemo`. Swift Package Manager resolves
`ArasanEmbedded` and `MaiaEmbedded` from their public GitHub releases and
verifies MaiaEmbedded's separately hosted runtime archive. The preparation
script fetches an exact public OtterEmbedded revision into an ignored checkout.
The parent folder can be any local directory.

SwiftChessDemo's original source code and the twelve original
[Prism SVGs](SwiftChessDemo/Assets.xcassets/Prism) are
licensed under the MIT License in `LICENSE`. The knights-only example reuses
two of these images alongside SwiftChessTools' Sashite Merida pieces (CC0).
SwiftChessTools supplies the original Classic Staunton SVGs under its MIT License.

The default app target links with `StockfishEmbedded`, which embeds
GPL-licensed Stockfish code. Distributing that combined Stockfish-linked app
requires GPLv3 compliance. A local copy of GPLv3 is retained at
`LICENSES/GPL-3.0.txt`; the authoritative dependency license is in the sibling
`../StockfishEmbedded/LICENSE`.

- SwiftChessTools
  - Path: `../SwiftChessTools`
  - Products: `ChessCore`, `ChessUI`, `ChessUCI`
  - SwiftChessDemo 1.18.0 uses [SwiftChessTools 1.8.0](https://github.com/Trickfest/SwiftChessTools/tree/v1.8.0)
    for custom board colors, captured-piece icons, the Classic Staunton set,
    custom piece artwork, annotated studies and move navigation.
  - License: MIT License in `../SwiftChessTools/LICENSE`
  - See `../SwiftChessTools/NOTICE.md` for upstream provenance and attribution.
- StockfishEmbedded
  - Upstream: https://github.com/Trickfest/StockfishEmbedded
  - Path: `../StockfishEmbedded`
  - Product: `SFEngine` (local Swift package)
  - Coordinated source release: `1.18.0`, embedding Stockfish upstream
    `84eda064146c63fa3b75464ad423d6bffce4d659`. Requires
    `nn-f12a5c2e781c.nnue` (138,360,528 bytes, SHA-256
    `f12a5c2e781cc2a11751a2773ecf4be9eb5e83b0c6512e03df6b971bda76c982`).
  - Runtime asset: the verified sibling NNUE file is copied into the app bundle
    and supplied to the engine by local file URL.
  - License: GNU General Public License v3.0 in `../StockfishEmbedded/LICENSE`
  - Includes Stockfish, distributed under the GNU General Public License v3.0.
  - Distribution of a binary linked with this dependency should include the
    GPLv3 license text and corresponding source information required by GPLv3.
- ArasanEmbedded
  - Upstream: https://github.com/Trickfest/ArasanEmbedded
  - Minimum and resolved release: `1.8.1` at
    `e6c8b3d915a3ab51834091adb195449fe6439b74`, as recorded in `Package.resolved`.
    This embeds Arasan upstream `fd331c42be02a5b62d6c75c40a85a89abbe4e00d`
    and its bundled `arasanv11-20261205.nnue` network.
  - Product: `ArasanEmbedded`
  - License: MIT License in the package's `LICENSE`
  - Includes selected Arasan engine source, distributed under Arasan's
    permissive license terms documented by that package.

Update by committing changes in the sibling dependency repo, then rebuild this
app. Do not reintroduce vendored subtree copies here.

## MaiaEmbedded

- Upstream: https://github.com/Trickfest/MaiaEmbedded
- Exact public SwiftPM release `v2.2.0` for SwiftChessDemo 1.18.0, with its
  revision recorded in `Package.resolved`.
- Products: MaiaEmbedded and MaiaUCI, using Maia-3 79M FP32 through Microsoft ONNX
  Runtime 1.24.2 from the [NuGet package](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2).
- Package/model license: AGPL-3.0-only; retained copy in LICENSES/AGPL-3.0.txt.
- Original source/checkpoint/export identities and retained notices:
  https://github.com/Trickfest/MaiaEmbedded/blob/v2.2.0/Docs/Provenance.md and
  https://github.com/Trickfest/MaiaEmbedded/blob/v2.2.0/THIRD_PARTY_NOTICES.md.
- The ONNX Runtime XCFramework includes its MIT license and third-party
  notices. Preserve them when distributing a built app.
  [Runtime archive release](https://github.com/Trickfest/ONNXRuntimeAppleArtifacts/releases/tag/v1.24.2)
- `Scripts/download-maia-model.sh` provisions the pinned export into ignored
  `Resources/Models` for the app bundle. See Resources/Models/README.md.

## OtterEmbedded

- Source: [OtterEmbedded 1.0.0](https://github.com/Trickfest/OtterEmbedded/tree/1.0.0),
  revision `fe922c6404aff1ee8f505866527f2899e0273e56`. The original library
  code uses the [MIT license](https://github.com/Trickfest/OtterEmbedded/blob/1.0.0/LICENSE).
  `Scripts/prepare-otter.sh` verifies the checkout and bundled FP16 model.
- The [Otter model](https://huggingface.co/peargentlabs/otter-chess) and
  vocabulary ship in the app with `Notices/Otter-LICENSE.txt` from that
  checkout. The Demo repository does not redistribute the downloaded weights.
- The [local manifest](Packages/DemoOtter/Package.swift) reuses the existing
  ONNX Runtime 1.24.2 build listed above. Preserve Microsoft's license,
  third-party notices and [Eigen source information](https://github.com/Trickfest/OtterEmbedded/blob/1.0.0/Notices/Eigen-SOURCE.txt)
  as described in the package's [distribution notes](https://github.com/Trickfest/OtterEmbedded/blob/1.0.0/THIRD_PARTY.md).

Original Demo source remains MIT. Distribution of the combined app must account
for the linked AGPL Maia package/model and Stockfish's GPL license, preserving
licenses, notices and the applicable corresponding source. Repository releases
contain source only; consumers build and provision the documented dependencies.
