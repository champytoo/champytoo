# Working with the original

The original, v2.93, decides every rule of ChampyToo. Read this page if you want to look up what it does, or compare the
port with it. You need your own copy. For most changes you do not need this page: begin with
[CONTRIBUTING.md](CONTRIBUTING.md).

## What you need

Put your copy, with the official patch v2.93, into `cm9798-official/`. The port and the tools only read it, and Git
leaves it out. Then install the emulator, which only the tests use, and run the setup again:

```sh
pip3 install --user unicorn && sh tools/setup.sh
```

To read the original's code you also need Ghidra (`brew install ghidra`).

## Looking something up

Ghidra turns the original's program into C, but this C has addresses instead of names. Begin with a text that you know
from the screen. `tools/fn.py --string` says which functions use it, and `tools/fn.py` shows them with their callers.

Addresses are listing addresses (Ghidra's), in hex. The host, which is the emulator with the original in `tests/host/`,
runs the image 1000000 higher.

## Where the original's details may stand

The rest of the port knows nothing of the original's memory.

- Write offsets, addresses and storage widths only in `src/io/`, `src/original_saves/` and `tests/host/`. If you do not
  know what a field is, give it an offset name there. `tests/invented/` writes the original's formats.
- `src/original_saves/` reads saved games of the original, and must only read. Code that changes the original's memory
  goes into `tests/host/live_*.nim`.

## Comparing

- When you replace a feature of the original, run both from the same snapshot. Compare the result, all memory that was
  written, and the random draws in order.
- Try each comparison once with a deliberate mistake. If it does not fail, it is wrong.
- Write a `comparedTest` if you hold the port against the original. The original then only plays if the port does
  something new. If the test compares something by itself, without `pairs.nim` or `world_days.nim`, it has to `note` it.
- `tests/recordings/` has whole seasons of the original, day by day. `tests/trecordings.nim` holds the port against
  them without the emulator.
- `tests/recordings/rules/` has what the original does when a single rule is asked about every player of the invented
  game. To add a rule, say in `tests/invented_rules.nim` what is changed before and what the port does, and in
  `tests/rules_beside.nim` which routine the original calls. That program only records what is the same in both.
  `tests/tinventedrules.nim` then holds the port against it, on GitHub too.

## Commands

```sh
tools/bin/nim c -r tests/toriginal.nim               # does the original run? a minute the first time
COMPARE_ALL=1 sh tools/check.sh                      # the original plays in every test: after a change in tests/host/
tools/bin/nim c -r tests/trecordings.nim             # the port alone against recorded seasons, one minute
tools/bin/nim c -r tests/world_beside.nim england 31 # record more of them, beside the original
CM9798=work/invented tools/bin/nim c -r tests/rules_beside.nim # record single rules in the invented game: see
                                                     # tests/tinventedseason.nim for how to write its folder
tools/bin/nim c -r tests/season.nim                  # record a season without a player, about 15 minutes

python3 tools/le.py cm9798-official/CM2E16.EXE --out work/og   # flat image and relocations
sh tools/decompile.sh                                # Ghidra project and work/ghidra/og/all.c, about a minute
python3 tools/fn.py 13ce0                            # a function's C, callers and callees
python3 tools/fn.py --string 'Transfer'              # who uses a text
python3 tools/db1.py cm9798-official/PLAYERS.DB1     # a database's fields; --find NAME for records
```
