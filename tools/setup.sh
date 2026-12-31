#!/bin/sh
# Fetches what the window needs to build into .deps: Blood's UI packages and wgpu-native.
set -e
cd "$(dirname "$0")/.."
mkdir -p .deps
if [ ! -d .deps/blood ]; then
    git -c advice.detachedHead=false clone -q --depth 1 --branch v0.0.26 --filter=blob:none --sparse https://github.com/anomalyco/blood .deps/blood
    # A tag can be moved, a commit can't.
    if [ "$(git -C .deps/blood rev-parse HEAD)" != 5e39bf1df33b6f948a10ad29dc8060682bf0233d ]; then
        echo "error: Blood's tag v0.0.26 is not the expected commit" >&2
        rm -rf .deps/blood
        exit 1
    fi
    git -C .deps/blood sparse-checkout set --no-cone /LICENSE /pkg/ui/ /pkg/abi/ /pkg/color/ /pkg/gpu/ /pkg/motion/ /pkg/verify/
fi
if [ ! -d .deps/wgpu-native ]; then
    zip=wgpu-linux-x86_64-release.zip
    curl -fsSL --proto '=https' --proto-redir '=https' --retry 3 -o ".deps/$zip" "https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/$zip"
    echo "95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a  .deps/$zip" | sha256sum -c -
    unzip -q ".deps/$zip" -d .deps/wgpu-native
    rm ".deps/$zip"
fi
