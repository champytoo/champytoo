#!/usr/bin/env python3
"""Run the tests that are compiled into one program, several suites at a time.

    python3 tools/checks/suites.py HOW-MANY-AT-A-TIME PROGRAM...

`free_tests` has the tests of `tests/alone/`, and gets to know no copy of the original. `all_tests` has those of
`tests/beside/` too, and runs only these. Start this in the main folder of the repository.

Each suite is a run of its own. Those that took longest the last time begin first, so that nobody waits for a
long one in the end. `work/test_times.txt` remembers how long that was.
"""
import os, re, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

FOLDERS = {'free_tests': 'tests/alone', 'all_tests': 'tests/beside'}
TIMES = Path('work/test_times.txt')
SUITE = re.compile(r'^suite "(.*)":$', re.MULTILINE)


def read_times():
    """How many seconds each suite took, such as "tests/beside/tmenus.nim the menus"."""
    lines = TIMES.read_text().splitlines() if TIMES.exists() else []
    return {name: int(seconds) for seconds, name in (line.split(' ', 1) for line in lines)}


def list_suites(program):
    return [(program, path.as_posix(), suite) for path in sorted(Path(FOLDERS[program.stem]).glob('t*.nim'))
            for suite in SUITE.findall(path.read_text(encoding='utf-8'))]


def run(program, path, suite):
    """How long it took, whether it passed, and what it said."""
    environment = dict(os.environ)
    if program.stem == 'free_tests': environment['CM9798'] = 'no-game'
    begun = time.monotonic()
    done = subprocess.run([program, suite + '::'], env=environment, stdin=subprocess.DEVNULL,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    said = done.stdout.decode('utf-8', 'replace')
    has_tests = '[OK]' in said or '[SKIPPED]' in said
    return round(time.monotonic() - begun), done.returncode == 0 and has_tests, said


def main():
    at_a_time, programs = int(sys.argv[1]), [Path(name).resolve() for name in sys.argv[2:]]
    begun = time.monotonic()
    times = read_times()
    suites = [suite for program in programs for suite in list_suites(program)]
    suites.sort(key=lambda suite: -times.get(f'{suite[1]} {suite[2]}', 9999))  # one that is not known comes first
    took, failed = {}, False
    with ThreadPoolExecutor(at_a_time) as pool:
        for (_, path, suite), (seconds, passed, said) in zip(suites, pool.map(lambda suite: run(*suite), suites)):
            took[f'{path} {suite}'] = seconds
            if not passed:
                failed = True
                print(f'FAILED: {path} "{suite}"\n{said}', flush=True)
            for line in said.splitlines():
                if '[SKIPPED]' in line: print(f'skipped, as something is missing: {Path(path).stem}:{line}')
    TIMES.parent.mkdir(exist_ok=True)
    TIMES.write_text(''.join(f'{took[name]} {name}\n' for name in sorted(took, key=lambda name: -took[name])))
    print(f'{len(suites)} suites with {sum(took.values())} seconds of tests in {time.monotonic() - begun:.0f} seconds')
    sys.exit(failed)


main()
