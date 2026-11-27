#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""iOS/macOS port: guaranteed tail calls for the translated code's jumps.

An x86 `jmp` into another routine is translated as a call followed by a
return, `sub_X(); return;`. Without a tail call each such jump keeps the
caller's frame, so a loop the game builds out of jumps grows the native stack
until it overflows: sub_001521B3 / sub_00152224 did on an iPhone, minutes into
a race. Clang's musttail turns every one into a jump that reuses the frame
(or refuses to compile), as the original jmp did. Every translated function is
void(void), so each qualifies.

    musttail_pass.py GEN_DIR     idempotent; prints the count per file
"""
import os, re, sys

PAT = re.compile(r"(?<![A-Za-z0-9_])(sub_[0-9A-F]{8})\(\); return;")

def main(gen):
    total = 0
    for f in sorted(os.listdir(gen)):
        if not (f.startswith("recomp_") and f.endswith(".c")):
            continue
        p = os.path.join(gen, f)
        s = open(p, encoding="utf-8", errors="surrogateescape").read()
        s2, n = PAT.subn(r"__attribute__((musttail)) return \1();", s)
        if n:
            open(p, "w", encoding="utf-8", errors="surrogateescape").write(s2)
        total += n
        print("%-28s %6d tail calls" % (f, n))
    print("total: %d" % total)

if __name__ == "__main__":
    main(sys.argv[1])
