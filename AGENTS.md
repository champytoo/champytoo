# AGENTS.md

ChampyToo is a reimplementation of Championship Manager 97/98, written in Nim. This page only has what an agent needs
beyond what every contributor does.

## What to read

Do not read all documents. `grep -n '^##' docs/*.md` lists their sections with the numbers of the lines. Read those that
your task needs, and follow every rule there, also where no check looks.

| If you | read |
|---|---|
| write code | in `docs/CONTRIBUTING.md`: "Names and modules", "Data", "Routines", "Tests" |
| look for a page or a rule | "From the screen to the code" there, "Code organization" in `docs/TECHNICAL_DETAILS.md` |
| want to see a page | the first lines of `tools/pictures.nim` |
| change a rule | "One rule, from the card to the page" and "Working with the original" |
| fix a bug of the original | "Fix a bug of the original", and what `docs/FIXES.md` already says about it |
| change a page or its clicks | "Add a button to a page" and "Texts"; "How a game runs" in `docs/TECHNICAL_DETAILS.md` |
| add a key, an option or another setting | "Add a key or an option" |
| change what a saved game has | "Saved games" |
| change a font, a photo or another asset | `docs/ASSETS.md` |
| change the window or how the game looks | "How it looks" in `docs/TECHNICAL_DETAILS.md` |
| want to know what the original does | "Working with the original", `docs/ORIGINAL_GAME.md` |
| get a complaint of `copies.py` or `lent.py` | "Copies" |
| have the report of an error from a player | "When a player reports an error" |
| commit | "Make a change" |
| release a version | `docs/RELEASING.md` |
| look for a command | "Commands" |

Where no document is named, the section is in `docs/CONTRIBUTING.md`. Before you propose another language, library or
approach, read why things are as they are in `docs/TECHNICAL_DETAILS.md`. Propose a change there when the user decides
something else.

## Every pass

A pass is one coherent piece of work that somebody would want to read about: a feature, a repaired bug, or a part of the
code made better. Its commit has all of it, with tests and documents. Work on what a player can reach: reading, writing
and comparing a feature are one pass, not three.

1. Finish with the game still playable and the checks passing.
2. Propose an entry for `docs/FIXES.md` where `docs/CONTRIBUTING.md` asks for one. Tell the user what should change in
   other documents.
3. Do not leave finished work uncommitted, and do not start the next pass first.
4. When there is something that the user can try, tell them the command that starts the game with it. This is the full
   path of `tools/play.sh` in the working copy that has the change. Put it on a line of its own, so that it is easy to
   copy.

## Few commits, and whole ones

- **Do not commit each step.** When the user is still judging something, such as the look of a letter, show them
  pictures or a build, and commit once they are content.
- **Do not commit repairs of what is not merged yet.** Amend the commit that they belong to.
- **Small things of one kind go together**, such as several letters of a font or several texts of a page.
- **A branch is put in order before it is merged:** one commit for each thing that it does, no merges of `main` in
  between, and nothing that a later commit takes back.
- No links to sessions with an agent in a message, because nobody else can open them. `Co-Authored-By` stays.

## Branches and pull requests

- **Work on a branch, and open a pull request when it is ready.** Only commit to `main` if the user says so.
- On a branch, run the tests of what changed, and `tests/beside/trecordings.nim` if a rule did. `main` only gets what
  has passed every check. If several branches are merged together, one full check covers them all.
- If a pass has to stop early, commit the part that works and passes, and say in the body what is left.
- Never force-push to `main` or rewrite commits that are on it. If a push is rejected, fetch and look before merging.

## Never change, never commit

- `cm9798/` is the original, v2.93, that everything is built on and tested with. Never modify or commit it.
- Look at `git status` before committing: no game files, saves, memory snapshots, screenshots or pictures of pages.

## Communication

This is for documents, comments, commit messages and what you tell the user.

- In prose, keep things readable by not relying too much on dependent clauses, and not eliding verbs too often.
- Avoid over-compressed, inanimate-subject syntax (such as "A button held while the page opens does not click there").
  Use "when", "if" or other more common ways of communicating such things.

## Texts in the game

- **Do not add or change a text that a player sees without the user's approval.** Show them the text before and after,
  and wait for the answer.

## Documents

- **Do not create or update any Markdown document without the user's approval.** The only exception is the notes on a
  font in `docs/ASSETS.md` when you change that font. If another rule asks you to update a document, tell the user what
  should change, and wait for the answer.
- When a player will notice what you have changed, propose a line about it for `CHANGES.md`, under "Unreleased". Ask the
  user to review and approve it before you commit it. Do the same with every change to `docs/FIXES.md`.
- Do not add ledgers, journals or status files.
- All Markdown files are in `docs/`, except `README.md`, `CHANGES.md`, `LICENSE-EXCEPTION.md` and this one. What a human
  contributor needs too goes there, not here.
