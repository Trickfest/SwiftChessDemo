#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MAIA_URL="https://github.com/Trickfest/MaiaEmbedded.git"
MAIA_TAG="v2.0.0"
MAIA_REVISION="feb2f2fb25265d655d74e9af427bb5e48da74966"
DEPENDENCIES_DIR="$ROOT_DIR/.build/dependencies"
MAIA_CHECKOUT="$DEPENDENCIES_DIR/MaiaEmbedded"
SETUP_LOCK="$DEPENDENCIES_DIR/.maia-setup.lock"

if [[ $# -ne 0 ]]; then
  printf '%s\n' 'Usage: Scripts/provision-maia-runtime.sh' >&2
  exit 2
fi
if [[ ! "$MAIA_REVISION" =~ ^[0-9a-f]{40}$ ]]; then
  printf '%s\n' 'MaiaEmbedded setup requires a pinned release commit.' >&2
  exit 1
fi
if ! command -v python3 >/dev/null; then
  printf '%s\n' 'Python 3 is required to provision the Maia runtime.' >&2
  exit 1
fi

mkdir -p "$DEPENDENCIES_DIR"
if ! mkdir "$SETUP_LOCK" 2>/dev/null; then
  printf 'Maia setup lock exists at %s. Wait for the other setup to finish. If none is running, remove the empty lock directory and retry.\n' "$SETUP_LOCK" >&2
  exit 1
fi
staging_dir=""
cleanup() {
  if [[ -n "$staging_dir" ]]; then
    rm -rf -- "$staging_dir"
  fi
  rmdir -- "$SETUP_LOCK"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

verify_checkout() {
  local checkout="$1" revision changes
  if [[ ! -d "$checkout/.git" ]] ||
     ! revision="$(git -C "$checkout" rev-parse --verify HEAD)" ||
     [[ "$revision" != "$MAIA_REVISION" ]]; then
    printf 'Expected MaiaEmbedded %s at commit %s in %s.\n' "$MAIA_TAG" "$MAIA_REVISION" "$checkout" >&2
    return 1
  fi
  if ! changes="$(git -C "$checkout" status --porcelain --untracked-files=normal)" ||
     [[ -n "$changes" ]]; then
    printf 'MaiaEmbedded checkout contains local changes: %s\n' "$checkout" >&2
    return 1
  fi
}

if [[ -e "$MAIA_CHECKOUT" || -L "$MAIA_CHECKOUT" ]]; then
  if ! verify_checkout "$MAIA_CHECKOUT"; then
    printf '%s\n' 'Move that checkout aside before running setup again.' >&2
    exit 1
  fi
  python3 "$MAIA_CHECKOUT/Scripts/provision-onnx-runtime.py"
else
  staging_dir="$(mktemp -d "$DEPENDENCIES_DIR/.maia-checkout.XXXXXXXX")"
  staged_checkout="$staging_dir/MaiaEmbedded"
  git -c advice.detachedHead=false clone --depth 1 --branch "$MAIA_TAG" "$MAIA_URL" "$staged_checkout"
  verify_checkout "$staged_checkout"
  python3 "$staged_checkout/Scripts/provision-onnx-runtime.py"
  mv -- "$staged_checkout" "$MAIA_CHECKOUT"
fi

printf 'MaiaEmbedded %s and its NuGet runtime are ready.\n' "$MAIA_TAG"
