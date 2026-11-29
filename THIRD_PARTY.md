# Third-Party Dependencies

This repo no longer vendors chess dependencies directly. It expects
`SwiftChessTools` and `StockfishEmbedded` to be sibling checkouts next to
`SwiftChessDemo`, and resolves `ArasanEmbedded` from GitHub through Swift Package
Manager. The runtime setup script provisions the pinned MaiaEmbedded source and
runtime in the Demo's ignored build directory. The parent folder can be any
local directory.

SwiftChessDemo's original source code is licensed under the MIT License in
`LICENSE`. This keeps the demo useful as reference code for apps built with
SwiftChessTools.

The default app target links with `StockfishEmbedded`, which embeds
GPL-licensed Stockfish code. Distributing that combined Stockfish-linked app
requires GPLv3 compliance. A local copy of GPLv3 is retained at
`LICENSES/GPL-3.0.txt`; the authoritative dependency license is in the sibling
`../StockfishEmbedded/LICENSE`.

- SwiftChessTools
  - Path: `../SwiftChessTools`
  - Products: `ChessCore`, `ChessUI`, `ChessUCI`
  - Coordinated source release: `1.4.0`, required for timeline/navigation APIs.
  - License: MIT License in `../SwiftChessTools/LICENSE`
  - See `../SwiftChessTools/NOTICE.md` for upstream provenance and attribution.
- StockfishEmbedded
  - Upstream: https://github.com/Trickfest/StockfishEmbedded
  - Path: `../StockfishEmbedded`
  - Product: `SFEngine` (local Swift package)
  - Coordinated source release: `1.16.0`, embedding Stockfish upstream
    `cc5e425ce9a2ef7b19b7a57d5394b4f5779c5a72`. Requires
    `nn-684d0e60e71d.nnue`.
  - Runtime asset: the verified sibling NNUE file is copied into the app bundle
    and supplied to the engine by local file URL.
  - License: GNU General Public License v3.0 in `../StockfishEmbedded/LICENSE`
  - Includes Stockfish, distributed under the GNU General Public License v3.0.
  - Distribution of a binary linked with this dependency should include the
    GPLv3 license text and corresponding source information required by GPLv3.
- ArasanEmbedded
  - Upstream: https://github.com/Trickfest/ArasanEmbedded
  - Minimum and resolved release: `1.7.0` at
    `172a464775a59dd99d532af80c195c37757676be`, as recorded in `Package.resolved`.
    This embeds Arasan upstream `f9b4f5e5b17b7cb060387918a0946265072310fb`
    and its bundled `arasanv11-20261117.nnue` network.
  - Product: `ArasanEmbedded`
  - License: MIT License in the package's `LICENSE`
  - Includes selected Arasan engine source, distributed under Arasan's
    permissive license terms documented by that package.

Update by committing changes in the sibling dependency repo, then rebuild this
app. Do not reintroduce vendored subtree copies here.

## MaiaEmbedded

- Upstream: https://github.com/Trickfest/MaiaEmbedded
- Release: `v2.0.0`, with the exact public commit pinned in
  `Scripts/provision-maia-runtime.sh`.
- Local SwiftPM path: `.build/dependencies/MaiaEmbedded`.
- Products: MaiaEmbedded and MaiaUCI, using Maia-3 79M FP32 through Microsoft ONNX
  Runtime 1.24.2 from the [NuGet package](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2).
- Package/model license: AGPL-3.0-only; retained copy in LICENSES/AGPL-3.0.txt.
- Original source/checkpoint/export identities and retained notices:
  https://github.com/Trickfest/MaiaEmbedded/blob/v2.0.0/Docs/Provenance.md and
  https://github.com/Trickfest/MaiaEmbedded/blob/v2.0.0/THIRD_PARTY_NOTICES.md.
- ONNX Runtime uses MIT licensing. MaiaEmbedded's provisioner keeps the
  applicable license and third-party notices with the runtime. Preserve those
  notices when distributing a built app.
- `Scripts/download-maia-model.sh` provisions the pinned export into ignored
  `Resources/Models`; the app bundles it. No MaiaEmbedded sibling checkout or
  model in the source archive is needed. See Resources/Models/README.md.

Original Demo source remains MIT. Distribution of the combined app must account
for the linked AGPL Maia package/model and Stockfish's GPL license, preserving
licenses, notices and the applicable corresponding source. Repository releases
contain source only; consumers build and provision the documented dependencies.
