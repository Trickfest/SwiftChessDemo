#!/usr/bin/env bash
# Licensed under the MIT License. See LICENSE and THIRD_PARTY.md.
set -euo pipefail

cd "$(dirname "$0")/../Packages/DemoOtter"
version=1.0.0
revision=fe922c6404aff1ee8f505866527f2899e0273e56
repo=https://github.com/Trickfest/OtterEmbedded.git

# SwiftPM cannot resolve two targets named onnxruntime. DemoOtter uses only
# the library sources and resources from this exact tag, with no edits.
verify() {
    local changes
    [[ -d "$1/.git" && ! -L "$1" ]] || return 1
    [[ "$(git -C "$1" rev-parse HEAD)" == "$revision" ]] || return 1
    changes="$(git -C "$1" status --porcelain --untracked-files=all)" || return 1
    [[ -z "$changes" ]] || return 1
    [[ "$(shasum -a 256 "$1/Resources/Models/model_fp16.onnx" | awk '{print $1}')" == \
        d9067fafb23f13f12eb92683ca412eda6e6b8ea3b09f3fb9b504404871014536 ]]
}

if [[ -e Upstream || -L Upstream ]]; then
    if ! verify Upstream; then
        printf '%s\n' 'Unexpected or modified Packages/DemoOtter/Upstream. Move it aside and retry.' >&2
        exit 1
    fi
else
    checkout="$(mktemp -d .checkout.XXXXXXXX)"
    git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$version" "$repo" "$checkout"
    if ! verify "$checkout"; then
        printf 'Could not verify OtterEmbedded %s in %s.\n' "$version" "$checkout" >&2
        exit 1
    fi
    mv "$checkout" Upstream
fi
printf 'Verified OtterEmbedded %s and its bundled FP16 model.\n' "$version"
