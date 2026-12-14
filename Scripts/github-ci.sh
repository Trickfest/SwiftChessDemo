#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SIMULATOR_DESTINATION="${SWIFT_CHESS_DEMO_SIMULATOR_DESTINATION:-platform=iOS Simulator,name=iPhone 17}"
TEST_DERIVED_DATA="${SWIFT_CHESS_DEMO_TEST_DERIVED_DATA:-.build/xcode-swiftchessdemo}"
RELEASE_DERIVED_DATA="${SWIFT_CHESS_DEMO_RELEASE_DERIVED_DATA:-.build/xcode-swiftchessdemo-release}"
SOURCE_PACKAGES_DIR="${SWIFT_CHESS_DEMO_SOURCE_PACKAGES_DIR:-$TEST_DERIVED_DATA/SourcePackages}"
EXPECTED_MARKETING_VERSION="1.14.1"
STOCKFISH_EVALUATE_HEADER="../StockfishEmbedded/ThirdParty/Stockfish/src/evaluate.h"

cd "$ROOT_DIR"

if grep -q 'DEVELOPMENT_TEAM' SwiftChessDemo.xcodeproj/project.pbxproj ||
  grep -Eq '^[[:space:]]*DEVELOPMENT_TEAM[[:space:]]*=' \
    Configurations/Signing.xcconfig; then
  printf '%s\n' \
    'The shared Xcode project must not contain an Apple Developer Team override.' >&2
  printf '%s\n' \
    'Use the ignored Configurations/Signing.local.xcconfig file instead.' >&2
  exit 1
fi
if [[ "$(grep -Ec '^[[:space:]]*DEVELOPMENT_TEAM[[:space:]]*=' \
  Configurations/Signing.local.xcconfig.example)" -ne 1 ]] ||
  ! grep -Fxq 'DEVELOPMENT_TEAM = YOUR_TEAM_ID' \
    Configurations/Signing.local.xcconfig.example; then
  printf '%s\n' \
    'The tracked local signing example must contain exactly the Team ID placeholder.' >&2
  exit 1
fi
if [[ "$(grep -Ec '^[[:space:]]*SWIFT_CHESS_DEMO_BUNDLE_ID_PREFIX[[:space:]]*=' \
  Configurations/Signing.local.xcconfig.example)" -ne 1 ]] ||
  ! grep -Fxq \
    'SWIFT_CHESS_DEMO_BUNDLE_ID_PREFIX = YOUR_REVERSE_DNS_PREFIX' \
    Configurations/Signing.local.xcconfig.example; then
  printf '%s\n' \
    'The tracked local signing example must contain exactly the bundle ID placeholder.' >&2
  exit 1
fi
if ! grep -Fq '#include? "Signing.local.xcconfig"' \
  Configurations/Signing.xcconfig; then
  printf '%s\n' \
    'Configurations/Signing.xcconfig must retain its optional local include.' >&2
  exit 1
fi
if [[ "$(grep -c 'PRODUCT_BUNDLE_IDENTIFIER' \
  SwiftChessDemo.xcodeproj/project.pbxproj)" -ne 6 ]] ||
  grep 'PRODUCT_BUNDLE_IDENTIFIER' SwiftChessDemo.xcodeproj/project.pbxproj |
  grep -Fqv '$(SWIFT_CHESS_DEMO_BUNDLE_ID_PREFIX)'; then
  printf '%s\n' \
    'Shared bundle identifiers must use SWIFT_CHESS_DEMO_BUNDLE_ID_PREFIX.' >&2
  exit 1
fi

for dependency in ../SwiftChessTools ../StockfishEmbedded; do
  if [[ ! -d "$dependency" ]]; then
    printf 'Missing required sibling checkout: %s\n' "$dependency" >&2
    exit 1
  fi
done

stockfish_nnue_file="$(
  sed -nE 's/^#define[[:space:]]+EvalFileDefaultName[[:space:]]+"([^"]+)".*/\1/p' \
    "$STOCKFISH_EVALUATE_HEADER" | head -n 1
)"
stockfish_nnue_path="../StockfishEmbedded/Resources/NNUE/$stockfish_nnue_file"
if [[ -z "$stockfish_nnue_file" || ! -f "$stockfish_nnue_path" ]]; then
  printf '%s\n' \
    'The Stockfish NNUE network is missing. Run ../StockfishEmbedded/Scripts/download-nnue.sh.' >&2
  exit 1
fi
if ! grep -Fq "../StockfishEmbedded/Resources/NNUE/$stockfish_nnue_file" \
  SwiftChessDemo.xcodeproj/project.pbxproj; then
  printf 'The Xcode project does not bundle the current Stockfish network: %s\n' \
    "$stockfish_nnue_file" >&2
  exit 1
fi

maia_model_path="Resources/Models/maia3-79m.onnx"
if [[ ! -f "$maia_model_path" ]]; then
  printf '%s\n' 'Maia model missing. Run Scripts/download-maia-model.sh.' >&2; exit 1
fi

Scripts/prepare-otter.sh
printf 'Running app-hosted unit tests without simulator UI tests...\n'
xcodebuild \
  -project SwiftChessDemo.xcodeproj \
  -scheme SwiftChessDemo \
  -configuration Debug \
  -destination "$SIMULATOR_DESTINATION" \
  -derivedDataPath "$TEST_DERIVED_DATA" \
  -clonedSourcePackagesDirPath "$SOURCE_PACKAGES_DIR" \
  -skip-testing:SwiftChessDemoUITests \
  test

printf 'Building the generic iOS Release configuration...\n'
xcodebuild \
  -project SwiftChessDemo.xcodeproj \
  -scheme SwiftChessDemo \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$RELEASE_DERIVED_DATA" \
  -clonedSourcePackagesDirPath "$SOURCE_PACKAGES_DIR" \
  CODE_SIGNING_ALLOWED=NO \
  build

app_info="$RELEASE_DERIVED_DATA/Build/Products/Release-iphoneos/SwiftChessDemo.app/Info.plist"
app_bundle="$(dirname "$app_info")"
if [[ ! -f "$app_info" ]]; then
  printf 'Release build did not produce the expected Info.plist: %s\n' "$app_info" >&2
  exit 1
fi

if ! cmp -s SwiftChessDemo/FirstReplies.pgn "$app_bundle/FirstReplies.pgn"; then
  printf '%s\n' 'Release app is missing the bundled annotated game study.' >&2
  exit 1
fi

if ! supports_multiple_scenes="$(
  plutil -extract UIApplicationSceneManifest.UIApplicationSupportsMultipleScenes \
    raw -o - "$app_info"
)"; then
  printf 'Could not read UIApplicationSupportsMultipleScenes from %s\n' "$app_info" >&2
  exit 1
fi
if [[ "$supports_multiple_scenes" != "false" ]]; then
  printf 'Expected UIApplicationSupportsMultipleScenes=false, found %s\n' \
    "$supports_multiple_scenes" >&2
  exit 1
fi

if ! marketing_version="$(
  plutil -extract CFBundleShortVersionString raw -o - "$app_info"
)"; then
  printf 'Could not read CFBundleShortVersionString from %s\n' "$app_info" >&2
  exit 1
fi
if [[ "$marketing_version" != "$EXPECTED_MARKETING_VERSION" ]]; then
  printf 'Expected marketing version %s, found %s\n' \
    "$EXPECTED_MARKETING_VERSION" "$marketing_version" >&2
  exit 1
fi

bundled_nnue="$app_bundle/$stockfish_nnue_file"
if [[ ! -f "$bundled_nnue" ]] || ! cmp -s "$stockfish_nnue_path" "$bundled_nnue"; then
  printf 'Release app does not contain the expected Stockfish network: %s\n' \
    "$bundled_nnue" >&2
  exit 1
fi

if ! cmp -s "$maia_model_path" "$app_bundle/maia3-79m.onnx"; then
  printf '%s\n' 'Release app is missing the exact provisioned Maia model.' >&2; exit 1
fi

arasan_nnue="$app_bundle/ArasanEmbedded_ArasanEmbedded.bundle/arasanv11-20261205.nnue"
if [[ ! -f "$arasan_nnue" ]] ||
  [[ "$(wc -c < "$arasan_nnue" | tr -d ' ')" != "35217152" ]] ||
  [[ "$(shasum -a 256 "$arasan_nnue" | awk '{print $1}')" != \
    "8c0299586f84a3366cbc7e1dd302fcc4faa9f3b238cee3aa5651f6e25400c635" ]]; then
  printf '%s\n' 'Release app is missing the exact Arasan version-11 network.' >&2
  exit 1
fi
otter_bundle="$app_bundle/DemoOtter_OtterEmbedded.bundle"
otter_source="Packages/DemoOtter/Upstream"
if ! cmp -s "$otter_source/Resources/Models/model_fp16.onnx" "$otter_bundle/model_fp16.onnx" ||
  ! cmp -s "$otter_source/Sources/OtterEmbedded/Resources/Policy.txt" "$otter_bundle/Policy.txt" ||
  ! cmp -s "$otter_source/Notices/Otter-LICENSE.txt" "$otter_bundle/Otter-LICENSE.txt" ||
  [[ "$(find "$app_bundle" -name model_fp16.onnx | wc -l | tr -d ' ')" != 1 ]]; then
  printf '%s\n' 'Expected one verified Otter model with its vocabulary and license.' >&2
  exit 1
fi
printf 'SwiftChessDemo headless checks succeeded.\n'
