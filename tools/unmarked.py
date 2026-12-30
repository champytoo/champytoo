#!/usr/bin/env python3
"""Find texts that a player reads and that nobody can translate, as they are not marked with `tr`.

    python3 tools/unmarked.py [FILE ...]     # all of FOLDERS and FILES if none is named

It looks for words in quotes outside of `tr`, `trCount` and `english`. What nobody has to translate, such as
the names of files, is in ALLOWED.
"""
import re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FOLDERS = ('src/ui', 'src/play')
FILES = ('src/world/game_store.nim', 'src/original_saves/original_folder.nim')
ALLOWED = {
    # This is what marks texts.
    ('src/ui/languages.nim', None),
    # The beginnings of the names of photos.
    *(('src/ui/competition_menus.nim', name) for name in (
        'INT_', 'EUR_', 'ENG_', 'SCO_', 'ITA_', 'GER_', 'FRE_', 'SPA_', 'HOL_', 'BEL_', 'POR_')),
    ('src/ui/pictures.nim', None),
    # These tell screens apart, and nobody reads them.
    ('src/ui/competition_tables.nim', 'Tables'),
    ('src/ui/fixtures.nim', 'Days'),
    # The name of the game.
    ('src/ui/notices.nim', 'Championship Manager 97-98'),
    ('src/ui/notices.nim', 'https://github.com/champytoo/champytoo/issues'),
    # A number that stands for no round.
    ('src/ui/names.nim', 'Unused'),
    # What is in files.
    *(('src/world/game_store.nim', f'ChampyToo {name}\\n') for name in (
        'settings', 'game options', 'preferences', 'match speed', 'look of a CRT', 'hall of fame')),
    ('src/world/game_store.nim', 'ChampyToo saved game\\n'),
    ('src/play/matches/match_show.nim', 'Goal for'),
    ('src/play/menus/game_shelf.nim', 'ChampyToo game in progress\\n'),
    ('src/play/menus/database_editor.nim', 'UK Long Name'),
    ('src/play/menus/database_editor.nim', 'Second Name'),
    ('src/ui/lettering.nim', None),
    # What 95/96 and 96/97 called some countries, which only finds them.
    *(('src/original_saves/original_folder.nim', name) for name in (
        'Netherlands', 'Holland', 'FYR Macedonia', 'Macedonia', 'Gambia', 'The Gambia',
        'Bosnia-Herzegovina', 'Bosnia')),
    # The codes of two competitions of 95/96.
    ('src/original_saves/original_folder.nim', 'AIC'),
    ('src/original_saves/original_folder.nim', 'EQP'),
    # The names of people and clubs.
    ('src/ui/researchers.nim', None),
    *((f'src/play/competitions/{name}.nim', club) for name in ('match_results', 'season_outcomes')
      for club in ('Juventus', 'Dortmund', 'Borussia MGB')),
    # The versions of the original and of the port, a page on the web, and marks that tell a screen from others.
    ('src/ui/menus.nim', '9798 v2.93 GBR'),
    ('src/ui/menus.nim', 'ChampyToo '),
    ('src/ui/credits.nim', 'https://github.com/champytoo/champytoo'),
    ('src/ui/credits.nim', 'Credits'),
    ('src/ui/menus.nim', '/no database'),
    # The original's title that lacks a space, which only tests show.
    ('src/ui/menus.nim', 'Game'),
    # What only programmers read, if a part of the program is missing or wrong.
    ('src/play/doors.nim', None),
    ('src/play/competitions/entrants.nim', 'there are too few clubs in Europe'),
    ('src/play/competitions/match_results.nim', 'a team is not in the table it plays for'),
    ('src/play/days/football_year.nim', 'nobody is there to do this'),
    ('src/play/matches/arranging.nim', 'there is no day for a match'),
    ('src/play/whole_game.nim', 'the player quits'),
}
STRING = r'"(?:[^"\\\n]|\\.)*"'
# The values of enums get their translation from `trName`. This cannot see where that is missing.
ENUM = re.compile(r'= enum\b[^\n]*\n(?:(?: {4,}[^\n]*)?\n)+')
MARKED = re.compile(r'\b(?:tr|english|trCount)\b')
SAID = re.compile(r'\w*"""|\w*' + STRING)
WORD = re.compile(r'[A-Za-z]{2}')


def skip_call(code, place):
    """Where a call ends whose name ends at `place`."""
    if code[place] == '"': return re.compile(STRING).match(code, place).end()
    if code[place] != '(': return place
    depth = 0
    while True:
        if code[place] == '"':
            place = re.compile(STRING).match(code, place).end()
            continue
        depth += {'(': 1, ')': -1}.get(code[place], 0)
        place += 1
        if depth == 0: return place


def marked_strings(code):
    """The places of the texts in calls that mark them. What is given for a name in braces is not a part of that."""
    places = set()
    for call in MARKED.finditer(code):
        end = skip_call(code, call.end())
        depth, part = 0, call.end()
        while part < end:
            string = re.compile(STRING).match(code, part)
            if string:
                before = code[call.end():part]
                if not re.search(r'\w+ = [^,]*$', before) or re.search(r'context = $', before):
                    places.add(part)
                part = string.end()
            else: part += 1
    return places


def find(path):
    code = path.read_text()
    code = re.sub(r'##?(?: [^\n]*)?$', lambda c: ' ' * len(c[0]), code, flags=re.M)
    code = ENUM.sub(lambda e: re.sub(r'[^\n]', ' ', e[0]), code)
    marked = marked_strings(code)
    for string in SAID.finditer(code):
        start = string.end() - len(re.search(STRING + '$', string[0])[0]) if string[0][-3:] != '"""' else string.start()
        text = code[start + 1:string.end() - 1]
        line = code.count('\n', 0, start) + 1
        source = code.split('\n')[line - 1].strip()
        if start in marked or not WORD.search(re.sub(r'\{\w+\}', '', text)): continue
        if text.endswith('.pcx'): continue
        if source.startswith(('import', 'from', 'raise')): continue
        yield line, text


def main():
    paths = [ROOT / name for name in sys.argv[1:]] or \
        [path for folder in FOLDERS for path in sorted((ROOT / folder).rglob('*.nim'))] + \
        [ROOT / name for name in FILES]
    count = 0
    for path in paths:
        name = str(path.relative_to(ROOT))
        for line, text in find(path):
            if (name, text) in ALLOWED or (name, None) in ALLOWED: continue
            if name in FILES and re.fullmatch(r'[a-z0-9.-]+', text): continue  # the name of a file
            count += 1
            print(f'{name}:{line}: {text}')
    print(f'{count} texts are not marked.' if count else 'Every text is marked.')
    sys.exit(count > 0)


main()
