#!/usr/bin/env python3
"""Find routines of more than 40 lines, tests among them, and modules of more than 300.

    python3 tools/lengths.py

A long one mostly does several things: give one of them a name of its own. What is a plain list may be
long, and is in `ALLOWED` with the reason.
"""
import re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOST_IN_ROUTINE, MOST_IN_MODULE = 40, 300

ALLOWED = {
    ('src/io/club_layouts.nim', 'exchange'): 'a list of the fields of a club, one on each line',
    ('tests/host/own_pages.nim', 'standInForAll'): 'a list of all that the port does itself',
}

ROUTINE = re.compile(r'( *)(?:(?:func|proc|method|iterator|template|macro|converter) (`[^`]+`|\w+)|test (".*"))')


def routines(lines):
    """The name, the first line and the number of lines of each routine, without empty lines behind it."""
    for start, line in enumerate(lines):
        found = ROUTINE.match(line)
        if not found: continue
        indent, last = len(found[1]), start
        for number in range(start + 1, len(lines)):
            text = lines[number]
            if not text.strip(): continue
            depth = len(text) - len(text.lstrip())
            if depth < indent or depth == indent and text.strip()[0] not in ')]}': break
            last = number
        yield found[2] or found[3], start + 1, last - start + 1


def main():
    allowed, problems = dict(ALLOWED), []
    for path in sorted([*ROOT.glob('src/**/*.nim'), *ROOT.glob('tests/**/*.nim')]):
        name = str(path.relative_to(ROOT))
        lines = path.read_text().rstrip('\n').split('\n')
        if len(lines) > MOST_IN_MODULE:
            problems.append(f'{name}: {len(lines)} lines, where a module should have {MOST_IN_MODULE} at most')
        for routine, start, length in routines(lines):
            if length > MOST_IN_ROUTINE and not allowed.pop((name, routine), None):
                problems.append(f'{name}:{start}: {routine} has {length} lines, and should have '
                                f'{MOST_IN_ROUTINE} at most')
    for name, routine in allowed:
        problems.append(f'{name}: {routine} is not long, so it needs no exception in tools/lengths.py')
    print('\n'.join(problems) or 'No routine and no module is too long.')
    return 1 if problems else 0


if __name__ == '__main__': sys.exit(main())
