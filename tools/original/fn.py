#!/usr/bin/env python3
"""Print a function's decompiled C, callers and callees from the Ghidra dump (work/ghidra/og).

    python3 tools/original/fn.py 12e68 [44c94 ...]     # by any address inside the function
    python3 tools/original/fn.py --string 'VESA'       # the functions that reference a string
"""
import argparse, bisect, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DUMP = ROOT / 'work/ghidra/og'


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('address', nargs='*')
    p.add_argument('--string')
    p.add_argument('--brief', action='store_true', help='no C, only the callers and callees')
    a = p.parse_args()
    rows = [l.rstrip('\n').split('\t') for l in open(DUMP / 'functions.tsv')]
    starts = [int(r[0], 16) for r in rows]
    owner = lambda x: rows[bisect.bisect_right(starts, x) - 1]
    if a.string:
        image = (ROOT / 'work/og.bin').read_bytes()
        users = {}
        for line in open(ROOT / 'work/og.relocs'):
            site, target, _ = line.split()
            users.setdefault(int(target, 16), []).append(int(site, 16))
        for m in re.finditer(re.escape(a.string.encode('latin1')), image):
            at = m.start() + 0x10000
            for start in range(at, at - 400, -1):
                if start in users:
                    text = image[start - 0x10000:].split(b'\0', 1)[0].decode('latin1')
                    print(f'{start:#x} {text[:90]!r} <-', ' '.join(sorted({owner(s)[0] for s in users[start]})))
                    break
        return
    text = (DUMP / 'all.c').read_text()
    for x in a.address:
        row = owner(int(x, 16))
        callers = [r[0] for r in rows if row[0] in r[5].split()] if len(row) > 5 else []
        print(f'// {row[0]} size {row[2]}  callers: {" ".join(callers[:30])}\n// calls: {row[5]}')
        if not a.brief:
            m = re.search(rf'^// ==== {row[0]} .*?(?=^// ==== |\Z)', text, re.M | re.S)
            print(m[0] if m else '(no C)')


main()
