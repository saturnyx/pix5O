#!/usr/bin/env bash
# Build PIX5O for the web: plain cargo wasm + miniquad's gl.js loader.
# No wasm-bindgen is involved (macroquad does not need it).
#
# Usage: ./build-web.sh [--release] [--serve [PORT]]
#
# Serving is part of the script because browsers refuse to fetch wasm
# modules from file:// pages; dist/ must be opened over http. web/serve.py
# answers page URLs like /snake with index.html so the app loads and can
# read the script name from the URL.
set -euo pipefail
cd "$(dirname "$0")"

flags=()
serve=false
port=8000
while [[ $# -gt 0 ]]; do
    case "$1" in
        --release) flags+=(--release) ;;
        --serve)
            serve=true
            if [[ $# -gt 1 && "$2" != --* ]]; then port=$2; shift; fi
            ;;
        *)
            echo "unknown option: $1" >&2
            exit 1
            ;;
    esac
    shift
done

cargo build --target wasm32-unknown-unknown "${flags[@]}"

profile=debug
if [[ ${flags[*]:-} == *--release* ]]; then profile=release; fi
wasm="target/wasm32-unknown-unknown/$profile/pix5O.wasm"
rm -rf dist
mkdir dist
cp web/index.html dist/index.html
# Unknown paths on Codeberg Pages are answered with 404.html; the copy
# of index.html there is what makes /<script-name> URLs boot the app.
cp web/index.html dist/404.html
cp web/main.js web/gl.js dist/
cp "$wasm" dist/pix5O.wasm
echo "built dist/ ($(du -h dist/pix5O.wasm | cut -f1) wasm)"

if $serve; then
    echo "serving dist/ on http://localhost:$port"
    python3 web/serve.py dist "$port"
fi
