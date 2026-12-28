#!/usr/bin/env python3
"""Find routines of the port that copy the whole game, or rules that copy a player or a club.

    python3 tools/copies.py [PROGRAM]     # one that was compiled before; all_tests if none is named

Nim does so without a word where a routine within a routine uses the game: it takes a copy along each
time that the outer one runs. It shows in the C code that the compiler makes, and nowhere else. So
does `let player = game.players[id]`, which copies 1.5 kilobytes. On a page that happens once a click,
but the rules and the world ask about thousands of players each day.
"""
import json, re, sys
from collections import defaultdict
from pathlib import Path

CACHE = Path(__file__).resolve().parent.parent / 'work/nimcache'
BIG = {'Game', 'Market', 'World'}
ALLOWED = {
    # They read a game to keep it.
    'src/offices/own_club_archive.nim: readGame',
    'src/offices/own_front_office.nim: readGame', 'src/offices/own_transfer_office.nim: readGame',
    'src/offices/own_backstage.nim: readGame', 'src/offices/own_competition_office.nim: readGame',
    'src/offices/own_competition_archive.nim: readGame',
    'src/offices/own_place_office.nim: readGame', 'src/offices/own_match_day.nim: readGame',
    'src/offices/own_scouting.nim: readGame',
    # Once, when a person retires.
    'src/offices/own_front_office.nim: storeRetirement',
    # Once for a page that a click has opened.
    'src/mode/own_player.nim: decideAboutPlayer',
}
ADVICE = """
Such a copy takes long. If a routine within the one named here uses the game, make it a template, or a
routine of its own that the game is given to. If it is `let game = ...`, write `template game: untyped`.
If the copy is needed, and is not made again and again, add the routine to ALLOWED in tools/copies.py.
"""

RULES = ('src/sim/', 'src/world/')
KEPT = {
    # The copy is changed, and then takes the place of the player.
    'src/sim/health_days.nim: injure', 'src/sim/unseen_matches.nim: takePart',
    'src/world/first_days.nim: beginPlayer',
    # Somebody who is made up begins as a copy of a real player.
    'src/sim/squad_filling.nim: addNewPlayer', 'src/world/guests.nim: fillUpTeam',
    # The team as it was, while it changes.
    'src/sim/match_plans.nim: follow', 'src/sim/team_sheets.nim: prepare',
}
KEEPING_ADVICE = """
If it is only read, write `template player: untyped = game.players[id]` in place of `let`, also with
`{.cursor.}`, and `for player in` in place of `for id, player in` if that goes through a plain seq. A
template looks again each time. So if the copy is changed, or has to stay as it was, leave it and add the
routine to KEPT in tools/copies.py.
"""

COPIER = re.compile(r'\b(eq(?:copy|dup)_\w+)\(')
DEFINITION = re.compile(r'^(?:static )?N_\w+.*?\b(\w+)\)\((.*)\) \{')
# A local variable, but not one that only the compiler has a name for.
HOLDER = re.compile(r'^\s+tyObject_(?:Player|Club)__\w+ (?!T\d|colontmp|blitTmp)\w+;')
OBJECT = re.compile(r'tyObject_([A-Za-z]+?)__')


def readable(name):
    """`isAway_u0__OOZsrcZsimZlong95name` is `src/sim/long_name.nim: isAway`."""
    routine, _, module = name.partition('__OOZ')
    path = module.replace('Z', '/').replace('95', '_')
    return f"{path}.nim: {re.sub(r'_u[0-9]*$', '', routine)}"


def read_sources(program):
    """The C code of each module of a program."""
    build = json.loads((CACHE / program / f'{program}.json').read_text())
    # Not all in the folder: old files stay there.
    return [Path(item).with_suffix('').read_text(errors='replace') for item in build['link']]


def read_calls(program):
    """Who calls which routines that copy, what those copy, and who holds a player or a club."""
    calls, copied, holders = defaultdict(set), {}, set()
    for source in read_sources(program):
        routine = None
        for line in source.splitlines():
            if found := DEFINITION.match(line):
                routine = found[1]
                if routine.startswith(('eqcopy_', 'eqdup_')):
                    kind = OBJECT.search(found[2])
                    copied[routine] = kind[1] if kind else ''
            elif routine:
                calls[routine].update(COPIER.findall(line))
                if HOLDER.match(line): holders.add(routine)
    return calls, copied, holders


def report(found, allowed, name, fault, advice, is_all):
    """Print what is wrong, and return whether anything is."""
    for routine in sorted(allowed - found) if is_all else []:
        print(f'{routine} no longer {fault}: take it out of {name} in tools/copies.py')
    for routine in sorted(found - allowed):
        print(f'{routine} {fault}')
    if found - allowed: print(advice)
    return found != allowed if is_all else bool(found - allowed)


def main():
    program = sys.argv[1] if len(sys.argv) > 1 else 'all_tests'
    calls, copied, holders = read_calls(program)
    big = {copier for copier, kind in copied.items() if kind in BIG}
    if not big:
        sys.exit(f'{program} has nothing that copies a game: does this script still know the C code?')
    while more := {copier for copier in copied if calls[copier] & big} - big:
        big |= more   # what has a game in it
    found = {readable(routine) for routine, used in calls.items()
             if used & big and routine not in copied}
    found = {routine for routine in found if routine.startswith('src/')}
    if not found:
        sys.exit(f'{program} has no routine of src/: is it compiled from a folder beside that?')
    held = {readable(routine) for routine in holders}
    held = {routine for routine in held if routine.startswith(RULES)}
    is_all = program == 'all_tests'
    faults = [report(found, ALLOWED, 'ALLOWED', 'copies the whole game', ADVICE, is_all),
              report(held, KEPT, 'KEPT', 'copies a player or a club', KEEPING_ADVICE, is_all)]
    sys.exit(any(faults))


if __name__ == '__main__': main()
