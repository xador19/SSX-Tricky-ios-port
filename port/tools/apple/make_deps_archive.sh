#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Bundle every build dependency of make_ipa.sh into one file, so the build can run with no network: the four library
# archives in deps.lock and the Python wheels in requirements.txt (macOS on Apple silicon, Python 3.12 to 3.15).
#
#   port/tools/apple/make_deps_archive.sh [OUT]       (default dist/ssx-ios-deps.tar)
#
# Every file is checked against the same sha256 that make_ipa.sh checks. Put the result on a release of this
# repository; players drop it into the project folder and make_ipa.sh uses it instead of downloading.
# Nothing in it is ever committed to git.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
LOCK="$ROOT/port/tools/apple/deps.lock"
REQS="$ROOT/port/tools/apple/requirements.txt"
OUT="${1:-$ROOT/dist/ssx-ios-deps.tar}"
STAGE="$ROOT/build/deps-archive"
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }

rm -rf "$STAGE"; mkdir -p "$STAGE/files" "$STAGE/wheels" "$(dirname "$OUT")"
while read -r name file sha url; do
  case "$name" in ''|'#'*) continue ;; esac
  echo "$name: $file"
  curl -fsSL --retry 3 -o "$STAGE/files/$file" "$url" || fail "could not download $url"
  echo "$sha  $STAGE/files/$file" | shasum -a 256 --check --status || fail "$file did not match its checksum"
done < "$LOCK"

VENV="$STAGE/venv"
python3 -m venv "$VENV"
for v in 3.12 3.13 3.14 3.15; do
  echo "Python $v wheels"
  "$VENV/bin/python" -m pip download --disable-pip-version-check --quiet --no-deps --require-hashes \
    --only-binary :all: --platform macosx_15_0_arm64 --python-version "$v" --implementation cp \
    -r "$REQS" -d "$STAGE/wheels" || fail "the Python $v wheels could not be fetched"
done
rm -rf "$VENV"

cp "$LOCK" "$REQS" "$STAGE/"
(cd "$STAGE" && find files wheels -type f | sort | xargs shasum -a 256 > SHA256SUMS)
rm -f "$OUT"
(cd "$STAGE" && tar cf "$OUT" deps.lock requirements.txt SHA256SUMS files wheels)
echo "done: $OUT ($(du -h "$OUT" | cut -f1)); sha256 $(shasum -a 256 "$OUT" | cut -d' ' -f1)"
