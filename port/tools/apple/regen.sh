#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
# Re-translate the game for the Apple builds: OpenTrickyNX's own pipeline,
# then the Apple pass (guaranteed tail calls: port/tools/apple/musttail_pass.py).
# Needs Homebrew's binutils and gnu-sed, and a Python with capstone, numpy and
# Pillow (PYTHON=...; make_ipa.sh makes one in build/ios-release/venv).
#   PYTHON=/path/to/python sh port/tools/apple/regen.sh
set -e
cd "$(dirname "$0")/../../.."
BREW="${BREW:-$(brew --prefix 2>/dev/null || echo /opt/homebrew)}"
PATH="$BREW/opt/binutils/bin:$BREW/opt/gnu-sed/libexec/gnubin:$PATH" \
PYTHON="${PYTHON:-python3}" bash port/tools/fork_regen.sh
rm -f port/src/recomp/gen/*.bak_*
python3 -I port/tools/apple/musttail_pass.py port/src/recomp/gen | tail -1
