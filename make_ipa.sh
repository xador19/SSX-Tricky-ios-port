#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# SSX Tricky for iPhone: turns YOUR OWN Xbox disc image into an app (.ipa) you can sideload.
#
#   ./make_ipa.sh <SSX Tricky (USA).iso> [options]
#
# options:
#   --name NAME        name under the icon (default "SSX Tricky")
#   --bundle-id ID     app identifier (default com.example.ssxtricky; sideloading tools usually replace it)
#   --deps FILE        the deps archive (default: ssx-ios-deps.tar in this folder, if it is there)
#   --clean            start over (deletes build/ios-release and the translated code)
#
# Needs a Mac with Apple silicon, Xcode (from the App Store, opened once) and Homebrew:
#   brew install cmake ninja python binutils gnu-sed
# The first run downloads and builds everything it needs (10-30 minutes); later runs reuse it.
# Nothing from the game is downloaded or stored anywhere but this folder. The .ipa holds code translated from YOUR
# disc, so it is yours alone: do not share it.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

# --- what this accepts and downloads ---------------------------------------------------------------------------------
REDUMP_MD5=5efaec168cac00ffcde46fc911b2a5e0   # SSX Tricky (USA), Redump full dump
XISO_MD5=86c8ca507e4f8a2c0f4f74280bf21b59     # the same disc made into an xiso by extract-xiso
XBE_SHA256=0128bbf6f86cc27307156f9206245115a9950541317d05b7037cab6ef063c84a   # its default.xbe (any dump format)
# Downloads: the four library archives in port/tools/apple/deps.lock and the Python wheels in requirements.txt beside
# it, each checked by sha256. They come from the deps archive (ssx-ios-deps.tar in this folder, or --deps FILE) when
# there is one, with no network at all, else from the official URLs in deps.lock.
LOCK="$ROOT/port/tools/apple/deps.lock"
PY_REQS="$ROOT/port/tools/apple/requirements.txt"   # the translator's Python packages: exact versions + sha256
IOS_MIN=16.0

usage() { sed -n '3,17p' "$0" | sed 's/^# \{0,1\}//'; }
[ $# -ge 1 ] || { usage; exit 2; }
case "$1" in -h|--help) usage; exit 0 ;; esac
iso="$1"; shift
name="SSX Tricky"; bundle_id="com.example.ssxtricky"; clean=0; deps_archive="$ROOT/ssx-ios-deps.tar"
while [ $# -gt 0 ]; do
  case "$1" in
    --name) name="$2"; shift ;;
    --bundle-id) bundle_id="$2"; shift ;;
    --deps) deps_archive="$2"; shift ;;
    --clean) clean=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option $1 (see ./make_ipa.sh --help)" >&2; exit 2 ;;
  esac
  shift
done

WORK="$ROOT/build/ios-release"
DEPS="$WORK/deps"          # what gets linked into the app (include/, lib/)
SRC="$WORK/src"            # downloaded sources
LOG="$WORK/logs"
GEN="$ROOT/port/src/recomp/gen"
step() { printf '\n== %s\n' "$*"; }
fail() { printf '\nerror: %s\n' "$*" >&2; exit 1; }
# runs a long step quietly into a log file; on failure shows its end
quiet() { local log="$LOG/$1.log"; shift; if ! "$@" > "$log" 2>&1; then tail -30 "$log" >&2; fail "see $log"; fi; }
# fetch NAME: the file deps.lock names, into $SRC, checked by its sha256; prints its path.
# From the deps archive when there is one, else downloaded from deps.lock's URL.
fetch() {
  local want="$1" name file sha url
  while read -r name file sha url; do
    [ "$name" = "$want" ] || continue
    if [ ! -f "$SRC/$file" ] || ! echo "$sha  $SRC/$file" | shasum -a 256 --check --status; then
      if [ -n "$OFFLINE" ]; then
        [ -f "$OFFLINE/files/$file" ] || fail "the deps archive has no $file"
        cp "$OFFLINE/files/$file" "$SRC/$file"
      else
        curl -fsSL --retry 3 -o "$SRC/$file.part" "$url" >&2 || fail "could not download $url"
        mv "$SRC/$file.part" "$SRC/$file"
      fi
    fi
    echo "$sha  $SRC/$file" | shasum -a 256 --check --status || fail "$file did not match its checksum"
    echo "$SRC/$file"
    return 0
  done < "$LOCK"
  fail "deps.lock has no $want"
}
# unpack ARCHIVE into $SRC and print the folder it made
unpack() {
  local top
  top="$(tar tf "$1" | sed -n 1p | cut -d/ -f1)"
  [ -n "$top" ] || fail "could not read $(basename "$1")"
  rm -rf "${SRC:?}/$top"
  tar xf "$1" -C "$SRC" || fail "could not unpack $(basename "$1")"
  echo "$SRC/$top"
}
JOBS="$(sysctl -n hw.ncpu)"

# --- 1. this Mac ------------------------------------------------------------------------------------------------------
step "1/7 checking this Mac"
[[ "$ROOT" != *" "* ]] || fail "move this folder somewhere without spaces in its path (now: $ROOT)"
[ "$(uname -m)" = arm64 ] || fail "this needs a Mac with Apple silicon"
if ! xcrun --sdk iphoneos --show-sdk-path > /dev/null 2>&1; then
  [ -d /Applications/Xcode.app ] || fail "install Xcode from the App Store and open it once"
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  xcrun --sdk iphoneos --show-sdk-path > /dev/null 2>&1 || fail "Xcode has no iOS SDK: open Xcode > Settings > Components"
fi
command -v brew > /dev/null || fail "install Homebrew first (https://brew.sh)"
BREW="$(brew --prefix)"
missing=()
for tool in cmake ninja python3 curl; do command -v "$tool" > /dev/null || missing+=("$tool"); done
[ -x "$BREW/opt/binutils/bin/objdump" ] || missing+=(binutils)
[ -x "$BREW/opt/gnu-sed/libexec/gnubin/sed" ] || missing+=(gnu-sed)
[ ${#missing[@]} -eq 0 ] || fail "missing tools: ${missing[*]} (brew install ${missing[*]/python3/python})"
python3 -c 'import sys; sys.exit(not ((3, 12) <= sys.version_info[:2] <= (3, 15)))' \
  || fail "python3 is $(python3 -V 2>&1 | cut -d' ' -f2); this needs Python 3.12 to 3.15 (brew install python)"
[ -f "$iso" ] || fail "no such disc image: $iso"
if [ "$clean" = 1 ]; then rm -rf "$WORK"; find "$GEN" -name '*.c' -delete 2>/dev/null || true; rm -f "$GEN/recomp_funcs.h"; fi
mkdir -p "$WORK" "$DEPS" "$SRC" "$LOG"
OFFLINE=""
if [ -f "$deps_archive" ]; then
  OFFLINE="$WORK/deps-archive"
  rm -rf "$OFFLINE"; mkdir -p "$OFFLINE"
  tar xf "$deps_archive" -C "$OFFLINE" || fail "could not read the deps archive $deps_archive"
  cmp -s "$OFFLINE/deps.lock" "$LOCK" && cmp -s "$OFFLINE/requirements.txt" "$ROOT/port/tools/apple/requirements.txt" \
    || fail "the deps archive $deps_archive is for another version of this project; get the one from the same release"
  echo "using the deps archive $(basename "$deps_archive"): nothing will be downloaded"
elif [ "$deps_archive" != "$ROOT/ssx-ios-deps.tar" ]; then
  fail "no such deps archive: $deps_archive"
fi
echo "Xcode $(xcodebuild -version | head -1 | cut -d' ' -f2), $(cmake --version | head -1)"

# --- 2. the disc ------------------------------------------------------------------------------------------------------
step "2/7 checking your disc"
echo "reading $(basename "$iso") (a minute)"
md5=$(md5 -q "$iso")
case "$md5" in
  "$REDUMP_MD5") echo "SSX Tricky (USA), Redump dump" ;;
  "$XISO_MD5") echo "SSX Tricky (USA), xiso" ;;
  *) echo "not a dump this was tested with ($md5); checking the game's program inside it" ;;
esac
# Only the game's program (default.xbe) is copied out, into game_files/ (ignored by git).
quiet extract python3 -I port/tools/extract_iso.py "$iso" game_files
xbe_sha=$(shasum -a 256 game_files/default.xbe | cut -d' ' -f1)
[ "$xbe_sha" = "$XBE_SHA256" ] || fail "this is not SSX Tricky (USA) for the original Xbox, or a modified copy of it
       (default.xbe sha256 $xbe_sha, expected $XBE_SHA256)"
echo "default.xbe matches SSX Tricky (USA)"

# --- 3. the game's code, translated from your disc --------------------------------------------------------------------
step "3/7 translating the game from your disc (5-10 minutes the first time)"
VENV="$WORK/venv"
reqs_sha=$(shasum -a 256 "$PY_REQS" | cut -d' ' -f1)
if [ ! -f "$VENV/.reqs.$reqs_sha" ]; then
  echo "Python packages: capstone, numpy, pillow (exact versions, checked by sha256)"
  rm -rf "$VENV"
  quiet venv python3 -m venv "$VENV"
  # wheels only (nothing is built or run from a source package), each checked against its hash
  pip_from=()
  [ -z "$OFFLINE" ] || pip_from=(--no-index --find-links "$OFFLINE/wheels")
  quiet pip "$VENV/bin/python" -m pip install --disable-pip-version-check --no-deps --require-hashes \
    --only-binary :all: "${pip_from[@]+"${pip_from[@]}"}" -r "$PY_REQS"
  touch "$VENV/.reqs.$reqs_sha"
fi
if [ ! -f "$WORK/translated.$XBE_SHA256" ] || [ ! -f "$GEN/recomp_funcs.h" ]; then
  find "$GEN" -name '*.c' -delete 2>/dev/null || true
  quiet translate env BREW="$BREW" PYTHON="$VENV/bin/python" sh port/tools/apple/regen.sh
  [ -f "$GEN/recomp_funcs.h" ] || fail "the translation did not finish (see $LOG/translate.log)"
  touch "$WORK/translated.$XBE_SHA256"
else
  echo "already done for this disc"
fi

# --- 4. libraries for iOS ---------------------------------------------------------------------------------------------
step "4/7 libraries for iOS (first time only, 5-10 minutes)"
IOS_CMAKE=(-G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=iphoneos
           -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=$IOS_MIN)
if [ ! -f "$DEPS/lib/libSDL2.a" ]; then
  echo "SDL2 2.32.10 (with the iOS scene patch: port/ios/patches)"
  f="$(fetch sdl2)"
  sdl2_src="$(unpack "$f")"
  (cd "$sdl2_src" && patch -p1 -s < "$ROOT/port/ios/patches/sdl2-ios-scene.patch") || fail "the SDL2 patch did not apply"
  quiet sdl2-configure cmake -S "$sdl2_src" -B "$WORK/sdl2-build" "${IOS_CMAKE[@]}" -DCMAKE_INSTALL_PREFIX="$DEPS" \
    -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST=OFF
  quiet sdl2-build cmake --build "$WORK/sdl2-build" --target install -j "$JOBS"
fi
if [ ! -f "$DEPS/lib/libMoltenVK.a" ]; then
  echo "MoltenVK 1.4.1 (Vulkan on Metal)"
  f="$(fetch moltenvk)"
  mvk_src="$(unpack "$f")"
  mkdir -p "$DEPS/lib"
  cp "$mvk_src/MoltenVK/static/MoltenVK.xcframework/ios-arm64/libMoltenVK.a" "$DEPS/lib/"
fi
if [ ! -f "$DEPS/include/vulkan/vulkan.h" ]; then
  echo "Vulkan headers 1.4.363"
  f="$(fetch vkheaders)"
  vkh_src="$(unpack "$f")"
  mkdir -p "$DEPS/include"
  cp -R "$vkh_src/include/vulkan" "$vkh_src/include/vk_video" "$DEPS/include/"
fi
if [ ! -f "$DEPS/lib/libglslang.a" ]; then
  echo "glslang 15.1.0 (the renderer compiles its shaders on the phone)"
  f="$(fetch glslang)"
  glslang_src="$(unpack "$f")"
  quiet glslang-configure cmake -S "$glslang_src" -B "$WORK/glslang-build" "${IOS_CMAKE[@]}" -DCMAKE_INSTALL_PREFIX="$DEPS" \
    -DBUILD_SHARED_LIBS=OFF -DENABLE_OPT=OFF -DGLSLANG_TESTS=OFF -DENABLE_GLSLANG_BINARIES=OFF \
    -DENABLE_SPVREMAPPER=OFF -DENABLE_HLSL=OFF -DGLSLANG_ENABLE_INSTALL=ON
  quiet glslang-build cmake --build "$WORK/glslang-build" --target install -j "$JOBS"
fi
echo "ready"

# --- 5. the app's settings --------------------------------------------------------------------------------------------
step "5/7 configuring the app"
APP_BUILD="$WORK/app"
quiet app-configure cmake -S "$ROOT/port" -B "$APP_BUILD" "${IOS_CMAKE[@]}" \
  -DCMAKE_PREFIX_PATH="$DEPS" -DCMAKE_FIND_ROOT_PATH="$DEPS" \
  -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=BOTH -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=BOTH -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=BOTH \
  -DXBOX_VULKAN=ON -DSDL2_DIR="$DEPS/lib/cmake/SDL2" -DGLSLANG_DIR="$DEPS" \
  -DVulkan_INCLUDE_DIR="$DEPS/include" -DVulkan_LIBRARY="$DEPS/lib/libMoltenVK.a" \
  -DPython3_EXECUTABLE="$VENV/bin/python" -DOT_IOS_BUNDLE_ID="$bundle_id"
echo "ready"

# --- 6. the app -------------------------------------------------------------------------------------------------------
step "6/7 building the app (5-15 minutes the first time)"
quiet app-build cmake --build "$APP_BUILD" -j "$JOBS"
app="$APP_BUILD/ssx_tricky.app"
[ -x "$app/ssx_tricky" ] || fail "the app was not built (see $LOG/app-build.log)"
[ -f "$app/romfs/res/HDTEX_INDEX" ] || fail "the app's resources are missing (see $LOG/app-build.log)"

# --- 7. the .ipa ------------------------------------------------------------------------------------------------------
step "7/7 packing the .ipa"
plutil -replace CFBundleDisplayName -string "$name" "$app/Info.plist"
mkdir -p dist
rm -rf "$WORK/ipa"; mkdir -p "$WORK/ipa/Payload"
cp -R "$app" "$WORK/ipa/Payload/"
out="dist/$name.ipa"
rm -f "$out"
(cd "$WORK/ipa" && zip -qry "$ROOT/$out" Payload)
cat <<EOF

Done: $out ($(du -h "$out" | cut -f1))

Next (BUILDING.md has the details):
  1. Install it with Sideloadly or AltStore (they sign it with your Apple ID).
  2. Copy the same disc image onto the phone: Finder > your iPhone > Files > $name
       $(basename "$iso")
  3. Optional HD textures: copy the pack's SLUS-20326 folder into a folder named hdpack there.
This .ipa contains code translated from your disc. Keep it to yourself.
EOF
