#!/bin/sh
# Builds the page in docs/. Needs blood 0.0.28, wasm-ld (package lld) and patch.
# docs/index.html, docs/boot.js, docs/gore/*.js, docs/icon.svg and docs/fonts/ are written by hand; this makes the rest:
#   docs/blood/surface.wasm  the game, compiled from game/, play/ and app/
#   docs/gore/gore.wasm      the show around it, compiled from gore/
#   docs/blood/*.js, ui.wgsl Blood's own web host, from the `ui` package this project locks, plus tools/host.patch
set -e
cd "$(dirname "$0")"
command -v wasm-ld >/dev/null || { echo "build.sh: wasm-ld is missing; install lld" >&2; exit 1; }
# Clang 23.1.0 to 23.1.6 can compile loops wrongly at -O3 when it vectorizes them, so it is told not to.
# Blood's warning about it stays. This only works with --lto full: with thin, the linker vectorizes them again.
cc=$(mktemp -d); trap 'rm -r "$cc"' EXIT
printf '#!/bin/sh\nexec "%s" -fno-vectorize "$@"\n' "$(command -v "${BLOOD_CC:-clang}")" > "$cc/clang"
chmod +x "$cc/clang"; export BLOOD_CC="$cc/clang"
blood check
mkdir -p docs/blood
blood build app --cdylib --lto full --target wasm32-unknown-unknown -o docs/blood/surface.wasm
blood build gore --cdylib --opt 3 --lto full --target wasm32-unknown-unknown -o docs/gore/gore.wasm
# Where Blood keeps a locked package.
kept() { blood pkg info "$1" | sed -n 's/^ *cached: //p'; }
js=$(kept ui.web)/js
for f in abi trap host window render editor; do install -m 644 "$js/$f.js" docs/blood/; done
install -m 644 "$(kept ui)/linux/shaders.wgsl.inc" docs/blood/ui.wgsl
patch --quiet --no-backup-if-mismatch -d docs/blood -p1 < tools/host.patch
