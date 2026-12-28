# AGENTS.md

ChampyToo is a port of Championship Manager 97/98, written in Nim. This page only has what an agent needs beyond what
every contributor does. Read these first:

1. `docs/PLAN.md` has the approach, the milestones and the next step.
2. `docs/CONTRIBUTING.md` has where things are, the guidelines for the code and the tests, how to fix a bug of the
   original, how to write a commit message, and the commands. Follow every rule there, also where no check looks.
3. `docs/DECISIONS.md` has the reasons. Read it before you propose another language, library or approach, and change its
   entry when the user decides something else.
4. `docs/ORIGINAL.md` has the rules and commands for all work that looks into the original, compares with it, or touches
   `src/io/`, `src/original_saves/` or `tests/host/`. Follow every rule there too.

## Every pass

A pass is one coherent piece of work, small enough to describe in one commit.

1. Start from `docs/PLAN.md`'s next step, unless the user asks for something else.
2. Finish with the game still playable and the checks passing.
3. Update the next step in `docs/PLAN.md`. Update `docs/FIXES.md` and `docs/PLAYING.md` where `docs/CONTRIBUTING.md`
   asks for it.
4. Commit to `main` and push. Do not leave finished work uncommitted, and do not start the next pass first.

- Work on what a player can reach. Reading, writing and comparing a feature are one pass, not three.
- `main` only gets what has passed every check. On a branch that is merged later, run the tests of what changed, and
  `tests/trecordings.nim` if a rule did: then one full check covers all branches that are merged together.
- If a pass has to stop early, commit the part that works and passes, and say in the body what is left.
- Never force-push or rewrite pushed commits. If the push is rejected, fetch and look before merging.

## Never change, never commit

- `cm9798-official/` is the original, v2.93, that everything is built on and tested with. Never modify or commit it.
- Look at `git status` before committing: no game files, saves, memory snapshots or screenshots.

## Communication

This is for documents, comments, commit messages and what you tell the user.

- In prose, keep things readable by not relying too much on dependent clauses, and not eliding verbs too often.
- Avoid over-compressed, inanimate-subject syntax (such as "A button held while the page opens does not click there").
  Use "when", "if" or other more common ways of communicating such things.

## Documents

- Do not add ledgers, journals or status files.
- All Markdown files are in `docs/`, except `README.md`, `LICENSE-EXCEPTION.md` and this one. What a human contributor
  needs too goes there, not here.
