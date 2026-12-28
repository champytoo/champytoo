# AGENTS.md

ChampyToo is a port of Championship Manager 97/98. Read `docs/PLAN.md` first: it has the approach, the milestones and
the next step. `docs/DECISIONS.md` has the reasons: read it before you propose another language, library or
approach, and change its entry when the user decides something else.

The port is written in Nim: `src/` and `tests/`. An earlier version in Fennel, which did less, ends at the tag
`fennel-version`. Until the tag `with-original` the app could also run the original in an emulator (`--original`).

## Every pass

A pass is one coherent piece of work, small enough to describe in one commit.

1. Start from `docs/PLAN.md`'s next step, unless the user asks for something else.
2. Finish with the game still playable and the checks passing.
3. Update the next step in `docs/PLAN.md`, and `docs/DIFFERENCES.md` if a player could notice the change.
4. Commit to `main` and push. Do not leave finished work uncommitted, and do not start the next pass first.

- The commit title says what changed for the player or the code. The body says why, what was checked,
  and what is still missing or untested.
- `main` only gets what has passed every check. On a branch that is merged later, run the tests of what changed, and
  `tests/trecordings.nim` if a rule did: then one full check covers all branches that are merged together.
- If a pass has to stop early, commit the part that works and passes, and say in the body what is left.
- Look at `git status` before committing: no game files, saves, memory snapshots or screenshots.
- Never force-push or rewrite pushed commits. If the push is rejected, fetch and look before merging.

## Working rules

- `cm9798-official/` is the original, v2.93, that everything is built on and tested with. Never modify or commit
  it. `work/` is regenerable output.
- Work on what a player can reach. Reading, writing and comparing a feature are one pass, not three.
- Addresses are listing addresses (Ghidra's), in hex. The host runs the image 1000000 higher.
- In prose, keep things readable by not relying too much on dependent clauses, and not eliding verbs too often.
- Record a fact once, in the module or tool that uses it. Do not add ledgers, journals or status files.
- Write a new tool only when an existing one cannot answer the question.

## Port code

- Written fresh, not translated: the original decides what happens, the port chooses its own modules,
  data and names. Plain objects with named fields, and enums instead of small numbers.
- Offsets, addresses and storage widths live only in `src/io/`, in `src/original_saves/`, which reads saved
  games of the original, and in `tests/host/`, which runs the original in an emulator for the tests. An unknown
  field keeps an offset name there. `tests/invented/` writes the original's formats. SDL is called only from
  `src/app/`. `src/original_saves/` only reads; what changes the original's memory is in
  `tests/host/live_*.nim`.
- Name things for what the player sees, in whole words. One job per module.
- Compare a replaced feature with the original from a snapshot: result, all memory written, and random
  draws in order. Try each comparison once with a deliberate mistake: it has to fail.
- Match the original's rules first, then add a bug fix as a named setting, on by default and off when
  comparing. Fix only what is clearly a bug: what may have been meant stays, however odd. Mouse and typing
  oddities go straight to modern behavior.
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
- Do not copy the whole game: a routine within a routine that uses it takes a copy along each time. Make the inner
  one a template or give it what it needs; `tools/copies.py`, a part of the checks, names those that copy.
- In `src/sim/` and `src/world/`, do not copy a player or a club only to read it. `let player = game.players[id]` does,
  with `{.cursor.}` too, and so does `for id, player in` a plain `seq`. Write
  `template player: untyped = game.players[id]`. A copy is right where it is changed, or has to stay as it was: then
  `tools/copies.py`, which finds them, wants the reason.
- What a routine gets is only lent. If it can change the world before it ends, as a page that leads to others
  can, take texts, lists and objects as `sink`, or name them with `let` before the call. Else other text can
  stand there. `tools/lent.py`, a part of the checks, finds such calls.
- Every way through a routine sets its result: an expression with both sides, or the empty value right before
  the loop that fills it.
- `tools/unused.py`, a part of the checks, names exported routines that nobody uses, and with `--tests` those
  that only tests use.
- Exceptions for what should not happen, `Option` or `bool` for what may.
- Templates only where a routine cannot do it, no macros. No pointers or `cast` outside of `tests/host/`,
  `src/original_saves/`, `src/io/` and `src/app/`.
- Routines of at most 40 lines, modules of at most 300. `tools/lengths.py`, a part of the checks, names longer
  ones; a plain list may be an exception there, with its reason.
- No `Color(number)`, which says nothing about what happens: `after`, `turned`, `numbered` and `random.pick`,
  `clicked` for a button, `meaning` for a number in a file.
- Range, index and overflow checks stay on in every build.
- Tests are `tests/t*.nim`, with `tests/suites.nim`, which is `std/unittest` with a choice of suites. A suite's name is
  a plain text at the start of a line: `tools/check.sh` looks for it.
- A test that needs nothing of the original has the line `## Needs nothing of the original.` in its first comment
  and takes its files from `tests/invented_files.nim`. The checks run these without the game and the emulator, on
  GitHub too. Prefer this kind for what the port alone does.
- A test that holds the port against the original is a `comparedTest`. The original plays only if the port does
  something new. Such a test has to `note` what it compares by itself, without `pairs.nim` or `world_days.nim`.
- When `tests/invented/` changes, record its season again: `tests/tinventedseason.nim` tells how. The folder where
  the original's program plays it is never committed.

## Commands

```sh
pip3 install --user unicorn && sh tools/setup.sh     # once: the emulator, Nim and libraries, to work/
brew install sdl3 pkg-config                         # once: the window, on a Mac
tools/bin/nim c -r src/champytoo.nim                 # play
tools/bin/nim c -r tests/toriginal.nim               # one test
tools/bin/nim c -r tests/invent.nim work/invented    # an invented game: CM9798=work/invented plays it
sh tools/check.sh                                    # every check, one to two minutes
COMPARE_ALL=1 sh tools/check.sh                      # the original plays in every test: after a change in tests/host/
python3 tools/copies.py                              # after a check: what copies the whole game, and what to do
tools/bin/nim c -r tests/trecordings.nim             # the port alone against recorded seasons, one minute
tools/bin/nim c -r tests/world_beside.nim england 31 # record more of them, beside the original
tools/bin/nim c -r tests/season.nim                  # record a season without a player, about 15 minutes

# The original:
python3 tools/le.py cm9798-official/CM2E16.EXE --out work/og   # flat image and relocations
sh tools/decompile.sh                                # Ghidra project and work/ghidra/og/all.c, about a minute
python3 tools/fn.py 13ce0                            # a function's C, callers and callees
python3 tools/fn.py --string 'Transfer'              # who uses a text
python3 tools/db1.py cm9798-official/PLAYERS.DB1           # a database's fields; --find NAME for records
```
