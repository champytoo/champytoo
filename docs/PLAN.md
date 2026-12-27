# Plan: Championship Manager 97/98 in Nim

Goal: an implementation for modern computers with controller support, better performance, bug fixes and
quality-of-life features. Keep this file short; the next step is under "Status".

## Decisions of the user

- The original is v2.93 as Sports Interactive released it, in `cm9798-official/`: the files of the CD (v2.81) with
  the official patch of March 1998 over them (`cm98_upd.zip`, MD5 43f68f8f...).
- Nim, for code that is short and easy to read, strict about mistakes, and fast enough for several leagues on a
  small computer. The Mac comes first; the other systems wait until the game is complete. It was tried that a
  small Nim program with SDL 3 runs on Windows, on Linux with both kinds of processor, and in the Steam Deck's
  runtime. For Linux, build in Valve's `steamrt/sniper/sdk` container; `zig cc` gave a faulty program for Intel
  processors. iOS allows no emulator that writes code while it runs, so it needs a port without the host.
- Always 4:3, with the game's own pixel fonts. Bugs may be fixed; `docs/DIFFERENCES.md` lists what a player notices.
- With several leagues at once, at least 90% of the changes of screen have to load in less than 2 seconds.

## What we have (measured 2026-12-26)

- `CM2E16.EXE` (v2.93) is 32-bit flat Watcom C++ under DOS/4GW, not packed. Code is 823 KB at 10000,
  data at E0000, and 10.6 MB of static arrays hold the whole game state. 35,367 relocations mark
  every absolute address in the image.
- Ghidra decompiles 1,195 of 1,206 functions in about a minute. 858 are the game's own
  (700 KB, median 318 bytes); the rest is the C runtime.
- The original boots without a window in Unicorn in 0.2 s, with DOS answered by `src/host`.
  It is deterministic, can be snapshotted, and is driven by script. No DOSBox.
- `.DB1` files name their own fields (`tools/db1.py`), and `EDITHELP.TXT` documents them.
- Every clickable area goes through one table (A0606C, 150 entries of 22 bytes) polled by 13CE0.
  Only the UI module 13714-14D48 and one screen, 76154, touch it.
- Randomness: `random(n)` at 1E3C8 is `rand() % n` over Watcom's generator at BE27E.
- Video is 640x480 in 256 colours. Fonts are Windows `.FNT`, pictures are `.PCX`.

## Approach: host the original, then replace it

A pure rewrite would again be unplayable until most of 858 functions were done. Instead:

1. The app runs the original in Unicorn, and supplies DOS, the screen, input, sound and saves. The game is
   complete and playable at once.
2. The port takes over whole features, one at a time. A temporary bridge in `host/` turns the original's
   memory into plain named tables and back; rules and screens never see it. Each piece of data has one
   owner at a time, and bytes nobody understands survive the trip.
3. When nothing calls into the original any more, the emulator, the bridge and the executable go.

Layers: `io/` files, `sim/` rules, `ui/` what a screen shows, `mode/` running it, `app/` the window. Data is
split by lifetime: the saved season, the current matchday, fixed rules. The rules report what happened
and the screens show it, so a match gives the same result watched or skipped.

## Accuracy

- The original's side is recorded once and reused, so everyday tests run only the port's side.
- The original plays one season unattended for that recording, which also supplies the mid-season, cup
  and season-end states. The port's season is compared when a feature is finished, not on every run.
- Every random draw is counted with its caller, and listed when needed. Looks and rules share one stream in the original: 14D48
  picks a random background when some screens open, and 13714 draws while something is dragged.
  Comparisons copy that; the finished port gives looks their own stream.
- Replaced sorting keeps the original's order for equals, or league tables change.
- Screens are compared by the texts, places and colours they draw, not by pixels.
- Dozens of routines use x87 floating point. Where its extra precision changes a result, match it.

## Status

Done, each part compared with the original:

- **Host** (`src/host/`): the original in an emulator, with DOS, the screen, input, saves, snapshots, shortcuts through
  its slowest loops, and what the port has taken over (`own_pages.nim`).
- **App** (`src/app/`): the window with SDL 3. It paints what the original and the port draw at its own resolution,
  from commands (`src/host/drawing.nim`); F9 shows the original's pixels. Controller, autosave.
- **Data**: the game as named types (`src/sim/games.nim`), read by `src/host/live_game.nim` with the fields of
  `src/io/layouts.nim`, 7 ms for all of it; a saved game's files and the databases (`src/io/saved_games.nim`,
  `databases.nim`), which the app does not use yet.
- **Pages**: the start with its options, leagues, slots and new managers; the main menu and those of competitions
  and managers, manager tables, hall of fame, resigning and retiring, boards, careers; typing; choice of a team,
  squad, tactics, a
  player with all his views, transfers, bids, contracts and all else that a person does on the market, search with
  shortlist and limits of skills; the matches of a day and of a team, friendlies, the rules of a match; tables,
  and all about a competition with its draws, seeds, winners and best players; the match
  itself with its comments, breaks and report; awards,
  and the records, history and tables of a club.
- **Rules**: lineups, formations, the computer's choice of a team, the names of new players, made-up players for teams
  that have too few, the search for a team's next match; what the database leaves out of a player, how players
  develop, retire, train, get hurt and heal; the course of a match from kick-off to penalties with ratings, crowds
  and what it leaves in the records; who gets which award; national squads; managers' careers, jobs and boards; the start
  of a season; the calendar with days, grounds, draws
  and the schedules of leagues; the days of the computer's clubs on the transfer market; the money of clubs.
  `tests/tdays.nim` compares whole days of the game.

`tests/season.nim` records a season that the original plays by itself, without a human manager: a snapshot for each
month and the random draws of each day, in `work/states/nim/season/`. A month can be played again and compared.

## What is left

The game has 732 routines of its own, 578 KB; this is what still runs as the original's code, by what it does.
Each part goes over whole, with its pages and its rules, in the order that suits the work.

1. **After a match**: its consequences (2401C, 253B4) and what they use in 31E48-35100.
2. **The end of a season**: the rest of 46F38, and the most that a club pays in wages (8C1A8-8CD74).
3. **Small questions** that the port still asks the original, such as who is good enough for a country (93144).

Its routines for drawing and input run too, until the port shows its pages itself.

## Without the original

Pages (`src/ui/`), what runs them (`src/mode/`) and rules (`src/sim/`) know nothing of the original. They reach it
through types with methods: `Display`, `Stage`, and the offices in `src/mode/` such as `Backstage`, `MatchDay` or
`TransferOffice`. So the port stands by itself when each of them has a second version that needs no original:

1. **Display** (`src/app/window_display.nim`): done, and compared with every page and click of the tests. A game of the
   port runs in it by `startPortSession`; what it asks about the game goes through a `Desk`. Nothing uses it yet.
2. **World** (`src/world/`): the one place that owns the state, with the generator of random numbers. It can be created
   from the official databases, read from the original's memory, and compared field by field. Next are the offices that
   read and write it directly. A match in progress and a stop in the middle of a day are not in it yet.
3. **Saves** (`src/world/saved_games.nim`): done, one file per game, with fields by name, so that old files stay
   readable. Nothing uses them yet. The autosave will be the same, made between the steps of a day.
4. **Start**: `championship_manager` runs on these three. `--original` runs the hosted game as before, until a whole
   season by both has been compared and the user has played the new one.

After that the app has no emulator. The host moves to `tests/`, where the original stays the measure for every rule.
Then come the other systems.

## Open questions

- Hidden switches of `main`: `auto` and the league codes leave out the questions of a new game; what `diag` does
  besides naming another output file is not known.
- 105 jump tables are unresolved in the decompilation; the relocations should supply them.
- Unicorn is GPLv2, which matters if a hosted build is ever distributed. Game files never are.
- In friendlies between countries the last opponent looked at decides who is at home, and each is asked as if it were
  the other way round: kept as in the original.
- Mistakes of the original that change the balance of the game, kept until the user decides: how good a player seems
  leaves out stamina, and passing, tackling and creativity of midfielders (`src/sim/impression.nim`); the rise
  of wages after a success takes `standard xor 3` for the third power, so that it is always the least one.
