#!/usr/bin/env python3
"""Find exported routines that nobody uses: the compiler only tells of those that are not exported.

    python3 tools/checks/unused.py [--tests]     # after the app and work/all_tests.nim were compiled
                                          # --tests: also list what only tests use

What the compiler has left out of the C code nobody calls. That also tells routines with the same name
apart. Templates, iterators, generic routines, and what is only needed while compiling are never in it, so
for them it counts whether their name is anywhere else.
"""
import json, re, sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CACHE = ROOT / 'work/nimcache'

ROUTINE = re.compile(r'^(func|proc|method|iterator|template|converter) (\w+)(\*?)')
COMPILED = re.compile(r'\b(\w+?)_u(\d+)__(\w+)\b')
WORD = re.compile(r'\w+')
IMPORT = re.compile(r'^(import|from|export)\b(.*(?:\n +.*)*)', re.M)
# A string can use names in braces, and a comment none.
TEXT = re.compile(r'"""(?:.*?)"""|"(?:\\.|[^"\\\n])*"|#\[.*?\]#|#[^\n]*', re.S)


def code_only(source):
    """The source without its texts and comments, on the same lines."""
    def clean(found):
        text = found[0]
        names = ' '.join(re.findall(r'\{([^{}]*)\}', text)) if text.startswith('"') else ''
        return names.replace('\n', ' ') + '\n' * text.count('\n')
    return TEXT.sub(clean, source)


def head_of(lines):
    """The first of these lines up to where the body of a routine begins, without what is in brackets."""
    head, depth = '', 0
    for line in lines:
        for character in line:
            depth -= character in ')]}'
            if depth == 0: head += character
            depth += character in '([{'
        if depth == 0 and not head.endswith(':'): return head
    return head


def read_sources():
    """The exported routines, by module and name, who mentions which name, and who imports whom. Of each
    routine it says in which line it is, its kind, and whether the C code has it if somebody calls it."""
    routines, mentions, importers = defaultdict(list), defaultdict(Counter), defaultdict(set)
    for path in sorted([*ROOT.glob('src/**/*.nim'), *ROOT.glob('tests/**/*.nim')]):
        module = str(path.relative_to(ROOT))
        code = code_only(path.read_text())
        for kind, names in IMPORT.findall(code):
            for name in WORD.findall(names):
                importers[name].add(path.stem if kind == 'export' else module)
        lines = code.splitlines()
        for number, line in enumerate(lines, 1):
            for word in WORD.findall(line): mentions[word][module] += 1
            if found := ROUTINE.match(line):
                kind, name, star = found.groups()
                mentions[name][module] -= 1
                head = head_of(lines[number - 1:])
                if star and '=' in head:   # else its body comes later
                    is_seen = kind not in ('template', 'iterator') and '[' not in head.split('=')[0]
                    routines[module, name].append((number, kind, is_seen))
    return routines, mentions, importers


def users_of(module, name, kind, mentions, importers):
    """The modules that can mean this routine where they mention its name."""
    if kind == 'method':   # is called by the name of the one that it takes the place of
        return {user for user, count in mentions[name].items() if count > 0}
    near, waiting = {module}, [Path(module).stem]
    while waiting:
        for user in importers[waiting.pop()] - near:
            near.add(user)
            if not user.endswith('.nim'): waiting.append(user)   # who exports it again
    return {user for user, count in mentions[name].items() if count > 0 and user in near}


def read_compiled(program, folder):
    """How many routines of each module and name are in a program that was compiled in a folder."""
    build = json.loads((CACHE / program / f'{program}.json').read_text())
    compiled = defaultdict(set)
    for item in build['link']:   # not all in the cache: old files stay there
        if not item.endswith('.nim.c.o'): continue   # of a library in C
        for routine, number, module in COMPILED.findall(
                Path(item).with_suffix('').read_text(errors='replace')):
            # `OOZsrcZsimZlong95name` is `../src/sim/long_name`, from the folder of the program.
            path = module.replace('Z', '/').replace('95', '_')
            path = path.removeprefix('OO/') if path.startswith('OO/') else f'{folder}/{path}'
            compiled[f'{path}.nim', routine.replace('95', '_')].add(number)
    return compiled


def main():
    routines, mentions, importers = read_sources()
    app = read_compiled('champytoo', 'src')
    tests = read_compiled('all_tests', 'work')
    if not app or not tests: sys.exit('No routines: does this script still know the C code?')
    unused, for_tests = [], []
    for (module, name), found in routines.items():
        lines = [line for line, _, _ in found]
        users = users_of(module, name, found[0][1], mentions, importers)
        in_app, in_tests = (len(of[module, name]) for of in (app, tests))
        place = f'{module}:{", ".join(map(str, lines))}: {name}'
        if not users:
            unused.append(place)
        elif 0 < max(in_app, in_tests) < sum(is_seen for _, _, is_seen in found):
            unused.append(f'{place}, only {max(in_app, in_tests)} of them called')
        elif module.startswith('src/') and (in_app < in_tests or
                                            not any(user.startswith('src/') for user in users)):
            for_tests.append(place)
    if '--tests' in sys.argv:
        print('Only tests use these:', *for_tests, sep='\n  ')
    if unused: print('Nobody uses these:', *unused, sep='\n  ')
    sys.exit(bool(unused))


main()
