#!/usr/bin/env python3
"""Show the report of a problem with the names of routines in place of numbers.

    python3 tools/read_report.py REPORT PROGRAM [SAVE]

REPORT is the .zip file that a player has sent, or a report out of it. PROGRAM has to be the one with exactly the
version and the build that the report names: `docs/CONTRIBUTING.md` says how to get it out of its package. It can be one
for another system than this. `nm` lists its routines, which is there with a compiler or with `binutils`.

SAVE is a new file for the autosave that came along, as a saved game that ChampyToo can restore.
"""
import re, subprocess, sys, zipfile
from bisect import bisect_right
from pathlib import Path

# In the program, or in a library with this name. Windows has numbers for the kinds of exceptions too.
PLACE = re.compile(r'(?<!exception) (\S+\+)?0x([0-9A-F]+)')


def read_reports(path):
    if path.suffix != '.zip': return [path.read_text()]
    with zipfile.ZipFile(path) as pack:
        return [pack.read(name).decode() for name in sorted(pack.namelist()) if name.endswith('.txt')]


def find_start(content, symbols):
    """Where the program begins in memory if the system does not move it. Other systems than these begin at 0."""
    if content[:2] == b'MZ':   # for Windows: the place of its header, and in that the address of the program
        header = int.from_bytes(content[0x3C:0x40], 'little')
        return int.from_bytes(content[header + 0x30:header + 0x38], 'little')
    return next((place for place, _, name in symbols if name == '__mh_execute_header'), 0)


def write_save(pack, path):
    """An autosave is a saved game, with a few things about its day in front. The game offers one only to somebody who
    has the player's own save too."""
    with zipfile.ZipFile(pack) as files: autosave = files.read('autosave')
    Path(path).write_bytes(autosave[autosave.index(b'ChampyToo saved game'):])


def list_routines(program, processor):
    """The places of all routines, in order, and their names. A program for Macs has them for both processors."""
    content = program.read_bytes()
    is_universal = content[:4] == bytes.fromhex('cafebabe')
    options = ['-arch', {'amd64': 'x86_64'}.get(processor, processor)] if is_universal else []
    lines = subprocess.run(['nm', *options, program], check=True, capture_output=True, text=True).stdout.splitlines()
    symbols = [(int(parts[0], 16), parts[1], parts[2]) for line in lines if len(parts := line.split()) == 3]
    start = find_start(content, symbols)
    routines = sorted((place - start, name) for place, kind, name in symbols if kind in 'tTwW')
    if not routines: sys.exit(f'{program} has no names of routines')
    return [place for place, _ in routines], [name for _, name in routines]


def readable(name):
    """Nim calls `playDay` in `play/matches/match_day.nim` `playDay_u0__playZmatchesZmatch95day`."""
    found = re.fullmatch(r'_?(\w+?)_*_u\d+__(\w+)(\..*)?', name)  # compilers add something like ".cold"
    if not found: return name
    return f"{found[1]} ({found[2].removeprefix('OOZsrcZ').replace('Z', '/').replace('95', '_')})"


def main():
    if len(sys.argv) not in (3, 4): sys.exit(__doc__)
    program = Path(sys.argv[2])
    for report in read_reports(Path(sys.argv[1])):
        processor = re.search(r'^System: .*, (\w+)$', report, re.M)[1]
        places, names = list_routines(program, processor)

        def name(found):
            # A caller goes on behind its call, and that can be where the next routine begins.
            is_here = report[:found.start()].endswith(' at')
            number = bisect_right(places, int(found[2], 16) - (0 if is_here else 1)) - 1
            return f'\n   {found[0]}' + (f' {readable(names[number])}' if number >= 0 and not found[1] else '')
        print(PLACE.sub(name, report))
    if len(sys.argv) == 4: write_save(sys.argv[1], sys.argv[3])


if __name__ == '__main__': main()
