#!/usr/bin/env python3
# Copyright (c) 2026 S. B. Mahafuj Bondhon
# SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
"""sv2v (0.0.13) cannot parse `bind`. For the sv2v frontend only, this applies the binds in
fv_binds.sv textually: for every `bind <module> <instance>;` it writes a copy of the source
file that defines <module> into OUTDIR, with <instance>; placed just before that module's
`endmodule`. The original RTL is never written.

Usage: sv2v_expand_binds.py BINDS_SV OUTDIR SRC.sv...
Prints the source list to give sv2v: each bind target replaced by its expanded copy.
"""
import os
import re
import sys


def strip_comments(text):
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    return re.sub(r"//[^\n]*", "", text)


def main():
    binds_sv, outdir, srcs = sys.argv[1], sys.argv[2], sys.argv[3:]
    binds = {}
    for target, inst in re.findall(r"\bbind\s+(\w+)\s+(.*?;)", strip_comments(open(binds_sv).read()), re.S):
        binds.setdefault(target, []).append(inst)

    os.makedirs(outdir, exist_ok=True)
    out = []
    for src in srcs:
        text = open(src).read()
        hits = [t for t in binds if re.search(r"^\s*module\s+%s\b" % t, text, re.M)]
        for target in hits:
            start = re.search(r"^\s*module\s+%s\b" % target, text, re.M).start()
            end = re.compile(r"^\s*endmodule\b", re.M).search(text, start)
            if end is None:
                sys.exit("no endmodule for %s in %s" % (target, src))
            insert = "\n  // ---- inserted from %s ----\n  %s\n" % (
                os.path.basename(binds_sv), "\n  ".join(binds.pop(target)))
            text = text[:end.start()] + insert + text[end.start():]
        if hits:
            src = os.path.join(outdir, os.path.basename(src))
            open(src, "w").write(text)
        out.append(src)
    if binds:
        sys.exit("bind target(s) not found in sources: %s" % ", ".join(binds))
    print(" ".join(out))


if __name__ == "__main__":
    main()
