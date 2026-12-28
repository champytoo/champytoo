# Plan: Championship Manager 97/98 in Nim

Goal: an implementation for modern computers with controller support, better performance, bug fixes and
quality-of-life features. Keep this file short; the next step is under "Status".

Why it is made this way, with the languages and libraries that were tried, is in `docs/DECISIONS.md`.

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
- Every random draw is counted with its caller, and listed when needed. Looks and rules share one stream in the
  original: 14D48 picks a random background when some screens open, and 13714 draws while something is dragged.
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
  develop, retire, train, get hurt and heal; the course of a match from kick-off to penalties with ratings, crowds and
  what it leaves in the records; who gets which award; national squads; managers' careers, jobs and boards; the start
  of a season; the calendar with days, grounds, draws and the schedules of leagues; the days of the computer's clubs
  on the transfer market; the money of clubs. `tests/tdays.nim` compares whole days of the game.

`tests/season.nim` records a season that the original plays by itself, without a human manager: a snapshot for each
month and the random draws of each day, in `work/states/nim/season/`. A month can be played again and compared.

## What is left

Every rule, news and page that was seen running is the port's now: in 882 days without people and 17 random walks
through the pages nothing else ran, before the last two groups (what follows a match, the end of a season) were done.
Only the original's routines for drawing, input and files still run. Printouts are left out.

So what is left is to put these parts together without the original, as below, and to compare whole seasons. Tests
have to begin with new games too, not only with snapshots: on 2026-12-27 every new game ended at once, and all tests
passed.

## Without the original

Pages (`src/ui/`), what runs them (`src/mode/`) and rules (`src/sim/`) know nothing of the original. They reach it
through types with methods: `Display`, `Stage`, and the offices in `src/mode/` such as `Backstage`, `MatchDay` or
`TransferOffice`. So the port stands by itself when each of them has a second version that needs no original:

1. **Display** (`src/app/window_display.nim`): done, and compared with every page and click of the tests. A game of the
   port runs in it by `startPortSession`; what it asks about the game goes through a `Desk`.
2. **World** (`src/world/`): the one place that owns the state, with the generator of random numbers. It can be
   created from the official databases, read from the original's memory, and compared field by field. The offices that
   read and write it directly are in `src/offices/`: done are saved games, the past of clubs, the front menus, the
   fixtures, transfers, the search for players, the pages of teams, players and managers, competitions with their
   draws, tables and history, and every step of a day and a season (`own_year_office.nim`; a step that is not there
   yet raises `UnfinishedStep`). Matches of a person's team are compared too (`tests/led_days.nim`), other days that
   a person plays not yet. `tests/offices.nim` runs one of them beside the hosted one. `Doors` lead from one to another;
   whoever starts the program fills them in.
3. **Saves** (`src/world/saved_games.nim`): done, one file per game, with fields by name, so that old files stay
   readable, in slots that `game_store.nim` keeps. Used by `--port` and the tests. The autosave (`own_autosave.nim`)
   is a copy of the World from between two steps of a day or from the main menu, and one more choice in "Restore
   Game". The hosted game still goes on from its own autosave by itself; that goes with the host.
4. **Import** of saved games of the original, as a `World`, without the emulator: `GameShelf` lists and imports the
   games of a folder, which it only reads, and refuses damaged ones; `soundness.nim` checks every link. It reads all
   four kinds, v2.81 and v2.93, `.s16` and `.s8`: `src/host/older_games.nim` first turns the files into those of a
   `.s16` of v2.93, and says what the older ones lack. "Import Game" on the first menu leads there
   (`src/mode/game_import.nim`), only with `--port`.
   - The readers work on a plain block of memory without a computer (`slot_storage.nim`, `history_files.nim`,
     `live_world.nim`), so they stay when the host goes, and should move to `src/original_saves/`.
   - `tests/tolder.nim` runs the original programs of each kind. For v2.81 it needs a folder with that version,
     `work/cm9798-v281` or `CM9798_V281`, and leaves it out otherwise.
5. **Start**: `--port` begins a game with nothing of the original, hidden as it is not finished (`own_game.nim`).
   Whole seasons that nobody plays have been the same as in the original alone, compared by `tests/world_beside.nim`.
   It records them, so `tests/trecordings.nim` holds the port against them in seconds, without the original. After a
   change that brings a rule closer to the original, record them again. When all is complete,
   `championship_manager` runs on these. `--original` runs the hosted game as before, until whole seasons have been
   compared and the user has played the new one.

After that the app has no emulator. The host moves to `tests/`, where the original stays the measure for every rule.

## Stricter checks (agreed with the user, 2026-12-27)

Once the branches under way are merged, in one pass that changes no behavior:

- `strictDefs`, with `ProveInit` as an error (about 620 places); `Uninit` stays off, as Nim's own library fails it.
- `strictCaseObjects` (about 160 places), and `HoleEnumConv` as an error (none today).
- Unused code: `XDeclaredButNotUsed` as an error, and a script for exported routines that nobody uses.
- The lengths of routines (40 lines) and modules (300), which nothing checks today.

Once the emulator is gone:

- `AnyEnumConv` as an error. First one helper each for the button that was clicked, the next choice of a list, and a
  choice by chance between values that are named (not `Foul(4 + random.below(2))`), with the same random draws.
- **Recordings in place of the original** wherever a test compares with it, as `tests/trecordings.nim` does. The
  emulator stays a tool for recording. What a test still reads are the game's own files: for checks on GitHub, try a
  small invented database, recorded once with the original playing it. Let a renamed kind of value fail a recording,
  which now passes over it.
- Checks on GitHub of all that needs no files of the original; a formatter; a guide for contributors with an example.

## Limits of the original to drop

Once the emulator is gone, as until then the comparison needs them. The first is a bug fix, with a setting where a
player could notice; each of the others only removes what fixed tables in memory asked for.

- **Numbers that wrap around** as in 8 and 16 bits: `wrapByte`, `wrapSmall` (the same), `wrapShort`, `seenReputation`.
  Somebody with a reputation below 0 asks for the wage of a star.
- **The end in 2026** and the 30 seasons that a career keeps.
- **Most of anything**: 400 managers, 200 deals at once, 2,300 teams. A squad of 35 and 16 shirts stay: they are how
  the game plays.
- **`swap_sorting`**, which decides who of two equals comes first: a usual sort that names its second criterion.
- **The level of prices**, by which all sums are multiplied. It is always 1: the original only sets it at the start.
- Tidying up with it: one name for each limit (32 players has several), clearer names than `whim` and `clubTune`, and
  folders within `src/sim/`, such as match, transfers and competitions, as 200 files are too many for one.

Pages of fixed pixels in 256 colors stay until fonts and translations need more, see below.

## Wanted later (the user, 2026-12-27)

Once the port runs without the original, in no fixed order. All from the port's own rules.

- **Backups** of saved games.
- **Colors for skills**, good to bad, as an option.
- **More than three leagues** at once. The calendar and the places in Europe were made for three at most.
- **Other databases**: those of Championship Manager 2 and of 96/97, and people's own.
- **The database editor** (`CM2ED.EXE`; `EDITHELP.TXT` explains it), as a part of the port. It should also check a
  database for mistakes, which importing one needs too.
- **All texts translatable.** What that asks for: whole sentences with places for names and numbers, not pieces put
  together; plurals and genders; pages with room for longer words; comments of a match from files, as `ENG_MTCH.TXT` is
  already; and a `World` that keeps what happened, not how it was said, so that a save can change its language.
- **A choice of fonts.** The game's own have the letters of Windows-1252: Western Europe with Iceland, but no Polish,
  Czech, Turkish, Greek or Russian. They stay the default; a language they cannot write needs another one. `Lettering`
  and the painter know characters of one byte today, and would have to know all of Unicode.
- **Sharper at sizes between whole steps**, such as 1067x800 on a Steam Deck. The painter paints at the next whole step
  and makes that smaller, which is right, but mixes the colors as they are stored. So light letters on a dark page lose
  about a tenth of their light, unevenly. Mixed as light, nothing is lost. That takes a small shader for the last step,
  the same way as for the look of a CRT below, so this comes first. SDL's `SDL_COLORSPACE_SRGB_LINEAR` is no way around
  it: only its renderers for Metal and Direct3D have it, and a trial with Metal gave wrong colors. Edges look a little
  softer then. So make it a number how far the colors are mixed as light, and let the user compare on the device.
- **The look of a CRT monitor**, as an option, as good as in dosbox-staging since 0.83. Its manual explains all of it
  under "Rendering". What it takes:
  - A shader for the beam and the phosphors, on the original's own pixels (`PixelCanvas`), not on what the painter draws
    in the window's resolution. The game's 640x480 is not drawn twice as 320x200 is, so the lines are fine.
  - The colors of a monitor of the time: P22 phosphors, 7800 K and its gamma for VGA.
  - Whole or half steps in height, at which the lines stay even: 2 times on a screen with 1080 lines, 3 with 1440, 4.5
    with 2160. The width may be anything. Below 3 times there is less to see, and a simpler shader is better.
  - `crt-hyllian`, `vga-1080p` and `image-adjustments` of dosbox-staging are under the MIT license; `sharp` and
    `integer-upscale` are under the GPL. SDL's own renderer can use shaders since 3.4 (`SDL_CreateGPURenderState`), but
    they have to be compiled for each kind of graphics card.

## Other systems

Not before the implementation is complete (the user, 2026-12-27). For Linux and the Steam Deck, build in Valve's
`steamrt/sniper/sdk` container; `zig cc` gave a faulty program for Intel processors.

## Open questions

- Hidden switches of `main`: `auto` and the league codes leave out the questions of a new game; what `diag` does
  besides naming another output file is not known.
- 105 jump tables are unresolved in the decompilation; the relocations should supply them.
- Unicorn is GPLv2, which matters if a hosted build is ever distributed. Game files never are.
- In friendlies between countries each opponent is asked as if it were at home when it is away, and the other way
  round: kept as in the original.
- Success gives a manager more matches before the board judges him. Beyond 127 the count turns negative in the original,
  so that he is less safe instead (`security` in `boards.nim`). This is a clear mistake. How often it matters in a
  career should be known before it is fixed with a setting.
- Two mistakes that change the balance of the game if they are fixed, so they stay until the user decides:
  - The game keeps a number for how good each player is now, by which clubs buy, players choose clubs and wages are set
    (`src/sim/impression.nim`). Stamina never counts for it, and neither do passing, tackling and creativity of pure
    midfielders: it leaves out each skill that can do as much harm as good.
  - Wages after a success were meant to rise by the third power of the standard. The original takes `standard xor 3`,
    so that the rise is always the least one (`season_outcomes.nim`, `cup_outcomes.nim`).
