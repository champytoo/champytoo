# AGENTS.md

Port of Championship Manager 97/98. Read `docs/PLAN.md` first: it has the approach, the milestones and
the next step.

The port is moving from Fennel/LÖVE (`port/`) to Nim (`src/`, `tests/`). New work is in Nim. The Fennel
version stays as it is, to play and to compare with, until the Nim version does all that it does; then
it goes.

## Every pass

A pass is one coherent piece of work, small enough to describe in one commit.

1. Start from `docs/PLAN.md`'s next step, unless the user asks for something else.
2. Finish with the game still playable and the checks passing.
3. Update the next step in `docs/PLAN.md`, and `docs/DIFFERENCES.md` if a player could notice the change.
4. Commit to `main` and push. Do not leave finished work uncommitted, and do not start the next pass first.

- The commit title says what changed for the player or the code. The body says why, what was checked,
  and what is still missing or untested.
- If a pass has to stop early, commit the part that works and passes, and say in the body what is left.
- Look at `git status` before committing: no game files, saves, memory snapshots or screenshots.
- Never force-push or rewrite pushed commits. If the push is rejected, fetch and look before merging.

## Working rules

- `cm9798-official/` is the original, v2.93, that everything is built on and tested with. Never modify or commit
  it. `work/` is regenerable output.
- Work on what a player can reach. Reading, writing and comparing a feature are one pass, not three.
- Addresses are listing addresses (Ghidra's), in hex. The host runs the image 1000000 higher.
- Record a fact once, in the module or tool that uses it. Do not add ledgers, journals or status files.
- Write a new tool only when an existing one cannot answer the question.

## Port code

- Written fresh, not translated: the original decides what happens, the port chooses its own modules,
  data and names. Plain objects with named fields, and enums instead of small numbers.
- Offsets, addresses and storage widths live only in `src/io/` and the temporary `src/host/`. An unknown
  field keeps an offset name there. SDL is called only from `src/app/`.
- Name things for what the player sees, in whole words. One job per module.
- Compare a replaced feature with the original from a snapshot: result, all memory written, and random
  draws in order. Try each comparison once with a deliberate mistake: it has to fail.
- Match the original's rules first, then add a bug fix as a named setting, on by default and off when
  comparing. Mouse and typing oddities go straight to modern behavior.
- `docs/DIFFERENCES.md` has one short entry per difference a player could notice: what they see, what
  the original did, why it changed, and the setting that restores it if there is one.

## Nim

The code should be easy to follow for somebody who knows football and a little programming.

- Follow Nim's own style guide (NEP 1): `PascalCase` types, `camelCase` for the rest, two spaces, lines of
  at most 100. `config.nims` makes the compiler refuse other spellings and unused imports.
- Every module starts with a `##` comment on its job, and every exported routine has one on what it does,
  unless its name says it all. Other comments say why, not what.
- `func` for all that only computes, `proc` for what acts. Rules in `src/sim/` are `func`s; what they
  need, random numbers too, is passed in.
- `object` for data. `ref object` only for the few things with an identity, such as the computer and its memory.
- `let` before `var`, `Option` instead of a special number for "none", `case` over an enum without `else`,
  so that the compiler finds what is missing when a value is added.
- Exceptions for what should not happen, `Option` or `bool` for what may.
- Templates only where a routine cannot do it, no macros. No pointers or `cast` outside of `src/host/`,
  `src/io/` and `src/app/`.
- Routines of at most about 40 lines, modules of at most about 300.
- Range, index and overflow checks stay on in every build.
- Tests are `tests/t*.nim`, with `std/unittest`.

## Commands

```sh
pip3 install --user unicorn && sh tools/setup.sh     # once: the emulator and the Nim compiler, to work/
brew install sdl3 pkg-config                         # once: the window, on a Mac
tools/bin/nim c -r src/championship_manager.nim      # play; --verbose prints what the original asks DOS,
                                                     # --no-resume starts afresh
tools/bin/nim c -r tests/toriginal.nim               # one test of the Nim version
sh tools/check_nim.sh                                # every check of the Nim version, a few seconds

# The Fennel version:
sh tools/build_love.sh                               # once: LÖVE 12, to work/love; the script lists what it needs
tools/bin/love port                                  # play; --verbose prints what the original asks DOS, --no-resume starts afresh
sh tools/check.sh                                    # every check of the Fennel version, about ten seconds
luajit port/test/run.lua host                        # one headless test: a module of port/test
luajit port/test/run.lua play boot slots 0 0 99      # play from a terminal; see port/test/play.fnl
luajit port/test/run.lua season                      # record a season without a player, about 15 minutes

# The original:
python3 tools/le.py cm9798-official/CM2E16.EXE --out work/og   # flat image and relocations
sh tools/decompile.sh                                # Ghidra project and work/ghidra/og/all.c, about a minute
python3 tools/fn.py 13ce0                            # a function's C, callers and callees
python3 tools/fn.py --string 'Transfer'              # who uses a text
python3 tools/db1.py cm9798-official/PLAYERS.DB1           # a database's fields; --find NAME for records
```
