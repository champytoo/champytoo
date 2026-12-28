#!/usr/bin/env python3
"""Format Nim files as Nim's own formatter does, except where people do it better.

    python3 tools/format.py              # all files in src/ and tests/ that git has or would add
    python3 tools/format.py FILE ...     # only these
    python3 tools/format.py --check      # change nothing, but say what is not formatted, and fail

`nimpretty` moves the comments at the ends of lines into columns, so that changing one line changes its
neighbours too, and it indents what is inside of parentheses like a new block. Both stay as they were written.
A few files it cannot do: it notices that what it wrote is not Nim any more. They stay as they are.
"""
import difflib, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OWN = ROOT / 'work/nim/bin/nimpretty'
FORMATTER = OWN if OWN.exists() else shutil.which('nimpretty')   # as tools/bin/nim does with the compiler
SPACE_BEFORE_COMMENT = re.compile(r'(?<=\S) +(?=##?(?: |$))')


def words(line):
    """A line without what is up to its author."""
    return SPACE_BEFORE_COMMENT.sub(' ', line.strip())


def merge(written, formatted):
    """The formatted lines, but those as written that only differ in what is up to their author."""
    matcher = difflib.SequenceMatcher(None, [words(l) for l in written], [words(l) for l in formatted], False)
    result = []
    for tag, start, end, other_start, other_end in matcher.get_opcodes():
        result += written[start:end] if tag == 'equal' else \
            [SPACE_BEFORE_COMMENT.sub(' ', line) for line in formatted[other_start:other_end]]
    return result


def format(path):
    written = path.read_text()
    with tempfile.TemporaryDirectory() as folder:
        copy = Path(folder) / path.name
        copy.write_text(written)
        run = subprocess.run([FORMATTER, '--indent:2', '--maxLineLen:100', copy], capture_output=True)
        formatted = copy.read_text()
    if run.returncode != 0: return written, written
    return written, '\n'.join(merge(written.split('\n'), formatted.split('\n')))


def list_files():
    command = ['git', 'ls-files', '--cached', '--others', '--exclude-standard', 'src/*.nim', 'tests/*.nim']
    names = subprocess.run(command, cwd=ROOT, check=True, capture_output=True, text=True).stdout.split('\n')
    return [ROOT / name for name in names if name and (ROOT / name).exists()]


def main():
    if not FORMATTER: sys.exit('nimpretty is missing: it comes with Nim')
    only_checks = '--check' in sys.argv
    paths = [Path(name) for name in sys.argv[1:] if name != '--check'] or list_files()
    failed = False
    with ThreadPoolExecutor(8) as pool:
        for path, (written, formatted) in zip(paths, pool.map(format, paths)):
            if written == formatted: continue
            failed = True
            if only_checks:
                sys.stdout.writelines(line + '\n' for line in difflib.unified_diff(
                    written.split('\n'), formatted.split('\n'), str(path), 'formatted', lineterm='', n=0))
            else:
                path.write_text(formatted)
                print('formatted', path)
    if only_checks: print('python3 tools/format.py does it.' if failed else 'All files are formatted.')
    sys.exit(only_checks and failed)


main()
