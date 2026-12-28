#!/usr/bin/env python3
"""Find calls that lend a text or a list of the world to a routine that may change the world meanwhile.

    python3 tools/lent.py [PROGRAM]     # one that was compiled before; all_tests if none is named

Nim does not copy what it hands to a routine: `display.browse(View(title: club.name))` lends the name, and
`showTransfers(world.transfers)` the list. If the club or the list changes before the routine has ended, as on
a page that leads to others, what was lent is gone, and any other text may stand in its place. A `func` cannot
change the world, so this names only calls of a `proc` or a `method` of the port. It reads the C code that the
compiler makes, where a copy shows.

It does not see what a routine lends to itself, such as `for item in world.items` with a loop that changes the
items. This finds each use of what is gone, however it was lent, but only where a test comes by; it takes eight
times as long:

    tools/bin/nim c -d:useMalloc --passC:-fsanitize=address --passL:-fsanitize=address \\
        --nimcache:work/nimcache/freed -r tests/tpersonrecordings.nim
"""
import re, sys
from collections import defaultdict
from functools import cache
from pathlib import Path

from copies import readable, read_sources

LENDERS = ('src/mode/', 'src/offices/', 'src/world/')   # rules get all they need, and the app only draws
ALLOWED = {
    # It is stored, and that is all.
    'src/mode/squad.nim: prepare -> src/mode/backstage.nim: storeClub (Club)',
    'src/mode/squad.nim: waitForClick -> src/mode/backstage.nim: storeClub (Club)',
    'src/offices/own_autosave.nim: write -> src/io/sealed_files.nim: replaceFile (string)',
    'src/offices/own_game.nim: start -> src/offices/own_shelf.nim: newShelf (seq)',
    'src/offices/own_game.nim: start -> src/offices/own_shelf.nim: newShelf (string)',
    'src/offices/own_shelf.nim: beginLoading -> src/io/official_files.nim: openOfficial (string)',
    'src/offices/own_shelf.nim: importGame -> src/io/official_files.nim: openOfficial (string)',
    'src/offices/own_shelf.nim: readShared -> src/io/official_files.nim: openOfficial (string)',
    # The page of a report takes a copy of the match before it shows anything.
    'src/offices/own_fixture_office.nim: showReport -> openReport (seq_)',
    'src/offices/team_pages.nim: openReport -> src/offices/team_pages.nim: showReport (MatchReport)',
    # The matches of a day stay as they are until all of them are settled.
    'src/offices/own_matches.nim: settle -> src/mode/match_results.nim: settle (Match)',
    # A rule, to which the market and its luck are given to be changed.
    'src/offices/own_transfer_office.nim: consult -> rule_p1 (Market)',
    'src/offices/own_transfer_office.nim: consult -> rule_p1 (seq_)',
    # It only asks whether a player is injured.
    'src/world/guests.nim: colonanonymous_ -> canPlay_1 (seq_)',
}
ADVICE = """
If the routine called keeps a page open, or leads to anything else that changes the world, let it take a copy:
write `sink` before the type of the parameter, or give the text or the object a name with `let` before the call.
If it is over before anything can change, add the line to ALLOWED in tools/lent.py, below its reason.
"""

DEFINITION = re.compile(r'^(?:static )?(?:N_LIB_PRIVATE )?N_\w+\([^;]*?, (\w+)\)\((.*)\)( \{|;)$')
STRUCT = re.compile(r'^struct (ty\w+) \{\n(.*?)^\};', re.S | re.M)
FIELD = re.compile(r'^\s*(\w+(?: ?\*+)?) [\w\[\]]+;', re.M)
LOCAL = re.compile(r'^\s+(\w+\**) (\w+)(?:\[\d+\])?;$')
ASSIGNMENT = re.compile(r'^\s+(T\d+_|colontmp\w*)((?:\.\w+|\[[^\]]*\])*) = (.*);$')
ITEM = re.compile(r'X5BX5D_\w+\((.*)\)$')   # of a `List`, which lends it
CALL = re.compile(r'\b(\w+__OOZsrc\w+|\w+\.ClP_0)\(')
WHOLE = re.compile(r'tyObject_(?:Game|World)__')   # they stay where they are, whatever becomes of them


def split(text):
    """The arguments of a call or the parameters of a routine, up to the bracket that ends them."""
    parts, depth, start = [], 0, 0
    for i, sign in enumerate(text + ')'):
        if depth == 0 and sign in ',)':
            parts.append(text[start:i].strip())
            start = i + 1
            if sign == ')': break
        depth += (sign in '([{') - (sign in ')]}')
    return [part for part in parts if part]


class Program:
    """What the C code of a program says of its types and routines."""

    def __init__(self, sources):
        self.fields = {found[1]: found[2] for text in sources for found in STRUCT.finditer(text)}
        self.parameters = {}
        for text in sources:
            for line in text.splitlines():
                if found := DEFINITION.match(line):
                    self.parameters[found[1]] = [re.sub(r'\s*\b\w+$', '', part) for part in split(found[2])]

    @cache
    def can_be_freed(self, kind):
        """Has it a text or a list? What only refers to something is not freed with it."""
        if kind.startswith(('NimStringV2', 'tySequence_')): return True
        return any(self.can_be_freed(part) for part in FIELD.findall(self.fields.get(kind, ''))
                   if '*' not in part)

    def is_at_risk(self, parameter):
        kind = parameter.replace('*', '').strip()
        return (parameter.count('*') < 2 and 'colonObjectType_' not in parameter and
                not WHOLE.match(kind) and self.can_be_freed(kind))


@cache
def read_signatures(path):
    """Which parameters of the routines of a module that can change something are its own to change."""
    text = Path(path).read_text() if Path(path).exists() else ''
    signatures = defaultdict(list)
    for found in re.finditer(r'^\s*(?:proc|method) (\w+)\*?(?:\[[^\]]*\])?(\()?', text, re.M):
        parts, is_own = split(text[found.end():].replace(';', ',')) if found[2] else [], []
        kind = ''
        for part in reversed(parts):   # in `a, b: var int` the last one says it for all
            if ':' in part or '=' in part: kind = part.partition(':')[2].strip()
            is_own.insert(0, kind.startswith('var '))
        signatures[found[1]].append(is_own)
    return signatures


def lends(called, number):
    """Does a routine of the port that can change the world only borrow this argument?"""
    path, _, name = called.partition(': ')
    return any(number >= len(is_own) or not is_own[number] for is_own in read_signatures(path)[name])


class Routine:
    """What is lent to it, or by it, as far as the lines read so far say."""

    def __init__(self, parameters):
        self.kinds = dict(re.match(r'(.*?)\s*(\w+)$', part).groups()[::-1] for part in split(parameters))
        self.lent = {}   # what the compiler keeps for a moment

    def is_shared(self, value):
        """Is it read from the world, or from anything else that others can change?"""
        value = value.strip('(&) ')
        if re.fullmatch(r'\*?\w+', value): return value.strip('*') in self.lent
        if re.match(r'\w+\(', value): return False
        roots = re.findall(r'\*(\w+)', value)
        return '*(*' in value or any(root in self.lent or 'colonObjectType_' in self.kinds.get(root, '') or
                                     WHOLE.match(self.kinds.get(root, '')) for root in roots)

    def read(self, line):
        if found := LOCAL.match(line): self.kinds[found[2]] = found[1]
        if not (found := ASSIGNMENT.match(line)): return
        name, value = found[1], found[3]
        if item := ITEM.match(value): value = split(item[1])[0]
        if self.is_shared(value): self.lent[name] = value


def name_kind(kind):
    return re.sub(r'^ty(?:Object_|)|__\w*|\W', '', kind).replace('NimStringV2', 'string').replace(
        'Sequence', 'seq')


def find_loans(program, sources):
    """`module: routine -> module: routine (type)` for each kind of thing that is lent."""
    loans, lender, routine = set(), '', Routine('')
    for line in (line for text in sources for line in text.splitlines()):
        if found := DEFINITION.match(line):
            if found[3] == ' {': lender, routine = readable(found[1]), Routine(found[2])
        elif line.startswith('\t'):
            routine.read(line)
            for call in CALL.finditer(line):
                name, arguments = call[1], split(line[call.end():])
                if name.endswith('ClP_0'):   # a routine that is kept in a field; its types are not known here
                    called = name.removesuffix('.ClP_0')
                    kinds = ['tySequence_' if '&' in part else routine.kinds.get(part, '')
                             for part in arguments]
                else:
                    called = readable(name)
                    kinds = [kind if lends(called, number) else ''
                             for number, kind in enumerate(program.parameters.get(name, []))]
                loans |= {f'{lender} -> {called} ({name_kind(kind)})' for kind, part in zip(kinds, arguments)
                          if program.is_at_risk(kind) and routine.is_shared(part)}
    return {loan for loan in loans if loan.startswith(LENDERS)}


def main():
    program = sys.argv[1] if len(sys.argv) > 1 else 'all_tests'
    sources = read_sources(program)
    loans = find_loans(Program(sources), sources)
    if not loans: sys.exit(f'{program} lends nothing: does this script still know the C code?')
    for loan in sorted(loans - ALLOWED): print(loan)
    if loans - ALLOWED: print(ADVICE)
    gone = ALLOWED - loans if program == 'all_tests' else set()
    for loan in sorted(gone): print(f'{loan}: no longer there, take it out of ALLOWED in tools/lent.py')
    sys.exit(loans != ALLOWED if program == 'all_tests' else bool(loans - ALLOWED))


main()
