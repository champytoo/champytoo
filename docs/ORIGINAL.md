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

What is known about the program:

- `CM2E16.EXE` is a flat 32-bit program for DOS/4GW, made with Watcom C++, and it is not packed. Its code begins at
  10000 and its data at E0000. 10.6 MB of tables hold the whole state of a game.
- 858 of its 1,206 functions are the game's own. The rest came with the compiler. 105 tables of jumps are unresolved in
  Ghidra's C; the relocations should say where they lead.
- `random(n)` at 1E3C8 is `rand() % n`, with Watcom's generator at BE27E. The rules and the looks share its numbers:
  14D48 picks a random photo when some pages open, and 13714 draws while something is dragged. The comparisons do the
  same, but in the port the looks have a generator of their own.
- All that can be clicked goes through one table at A0606C, which 13CE0 looks at.
- Dozens of routines compute with the more exact numbers of the x87. Match that where it changes a result.
- When two are equal, the order after sorting depends on how the original sorts. The port sorts in the same way
  (`src/sim/lists.nim`), or the tables of leagues would differ.
- `main` has hidden switches. `auto` and the codes of leagues leave out the questions of a new game. `diag` names
  another file for output, and may do more.

## Where the original's details may stand

The rest of the port knows nothing of the original's memory.

- Write offsets, addresses and storage widths only in `src/io/`, `src/original_saves/` and `tests/host/`. If you do not
  know what a field is, give it an offset name there. `tests/invented/` writes the original's formats.
- If more than one module of the tests needs an address, it stands in `tests/host/addresses.nim`. If only one test needs
  it, that test has it as a constant with a name.
- `src/original_saves/` reads saved games of the original, and must only read. Code that changes the original's memory
  goes into `tests/host/live_*.nim`.

## Comparing

- When you replace a feature of the original, run both from the same snapshot. Compare the result, all memory that was
  written, and the random draws in order.
- Try each comparison once with a deliberate mistake. If it does not fail, it is wrong.
- Write a `comparedTest` if you hold the port against the original. The original then only plays if the port does
  something new: what it did before is noted in `work/compared/`. If the test compares something by itself, without
  `pairs.nim` or `world_days.nim`, it has to `note` it.
- `tests/recordings/` has whole seasons of the original, day by day. `tests/trecordings.nim` holds the port against
  them without the emulator.
- `tests/recordings/rules/` has what the original does when a single rule is asked about every player of the invented
  game. To add a rule, say in `tests/helpers/invented_rules.nim` what is changed before and what the port does, and in
  `tests/rules_beside.nim` which routine the original calls. That program only records what is the same in both.
  `tests/tinventedgame.nim` then holds the port against it, on GitHub too.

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
