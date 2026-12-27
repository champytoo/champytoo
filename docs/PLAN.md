# Plan: Championship Manager 97/98 in Nim

Goal: an implementation for modern computers with controller support, better performance, bug fixes and
quality-of-life features. Status and next step are at the end; keep this file short.

## From Fennel to Nim (user decision, 2026-12-27)

The port began in Fennel on LÖVE (`port/`) and is moving to Nim (`src/`), for code that is short and easy
to read, strict about mistakes, and fast enough for several leagues on a small computer. Choosing one team
takes 17 to 30 µs in Nim, 140 to 250 in Fennel and about 1,000 in the hosted original.

- The approach below stays the same: Nim hosts the original first, then takes over what the Fennel version
  has taken over, feature by feature. What Fennel modules know about the original is carried over; their
  code is not translated line by line.
- The Fennel version stays playable and unchanged until the Nim version does all that it does. Then
  `port/` goes, with LÖVE and its tools.
- Window, sound and controllers come from SDL 3. The Mac comes first. The other systems wait until the
  game is complete (user decision). It was tried beforehand that a small Nim program with SDL 3 runs on
  Windows, on Linux with both kinds of processor, and in the Steam Deck's runtime. For Linux, build in
  Valve's `steamrt/sniper/sdk` container; `zig cc` gave a faulty program for Intel processors.
- iOS allows no emulator that writes code while it runs, so it needs a port without the host.

Done in Nim:
1. The host (`src/host/`): the original starts, opens New Game and draws the same pictures as before, and a
   snapshot goes on as it would have without. That takes 0.2 s, against 1.2 s with Fennel around it.

2. The window (`src/app/`), with SDL 3: the original's own pixels, always 4:3, mouse and keyboard, F11 or
   Alt+Enter for the whole screen, F12 for a picture. The original rests when it only waits. It keeps its
   saves in a folder of its own, apart from the Fennel version's.

3. The shortcuts through the original's slow loops (`src/host/*_shortcuts.nim`), compared in all memory with
   the loops themselves, and the fix for lost names. A new game takes about 20 s to the choice of a club and
   9 s from there to the main menu, about as long as with Fennel: what is left is the original's own work.
   So speed now comes from moving that work into the port.

4. Autosave (`src/app/autosave.nim`), with the rules of the Fennel version and the same commands.

5. The controller (`src/app/controller.nim`), with the same buttons as in the Fennel version.

6. The game as named types (`src/sim/games.nim` and its neighbours), read from the original's memory by
   `src/host/live_game.nim` with the fields of `src/io/layouts.nim`: 7 ms for all of it. On it stands the
   first page of the port, the choice of a team. `src/ui/` says what a page shows, `src/mode/` runs it,
   and a `*_bridge.nim` in `src/host/` puts it in the place of the original's routine. `tests/pairs.nim`
   gives the original and the port the same clicks and compares pixels, controls, answers, random draws
   and in the end all memory.

**Next in Nim:** the other pages and rules of the Fennel version (squad, tactics, transfers, search, the
computer's choice of a team), the painted picture (`port/app/painter.fnl`), the saved game and databases
(`port/io/`), and a new recording of the season with snapshots for the tests.
After that comes what "Next" at the end of the status says.

## What we have (measured 2026-12-26)

- `CM2E16.EXE` (v2.93) is 32-bit flat Watcom C++ under DOS/4GW, not packed. Code is 823 KB at 10000,
  data at E0000, and 10.6 MB of static arrays hold the whole game state. 35,367 relocations mark
  every absolute address in the image.
- Ghidra decompiles 1,195 of 1,206 functions in about a minute. 858 are the game's own
  (700 KB, median 318 bytes); the rest is the C runtime.
- The original boots without a window in Unicorn in 0.25 s, with DOS answered in Fennel (`port/host`).
  It is deterministic, can be snapshotted, and is driven by script. No DOSBox.
- Unicorn also runs through LuaJIT's FFI inside LÖVE 12 (400M simple guest instructions in
  0.4 s), with guest memory visible to Lua as one shared buffer.
- `.DB1` files name their own fields (`tools/db1.py`), and `EDITHELP.TXT` documents them.
- Every clickable area goes through one table (A0606C, 150 entries of 22 bytes) polled by 13CE0.
  Only the UI module 13714-14D48 and one screen, 76154, touch it.
- Randomness: `random(n)` at 1E3C8 is `rand() % n` over Watcom's generator at BE27E.
- Video is 640x480 in 256 colours. Fonts are Windows `.FNT`, pictures are `.PCX`.

## What ../decomp taught

| There | Here |
|---|---|
| The port became playable only after the 27 Oct reorientation, 1,870 commits in. In the next week port code went from 14k to 31k lines. | Playable first: the app hosts the original from the first milestone. |
| 93k lines of tools and 9 MB of docs for 40k lines of port. Its own note of 26 Dec: "the new tools outgrew the port code". | One host, one plan, facts next to the code. No ledgers, gates or per-screen witness tools. |
| Emulator work (DOSBox-X forks, Spice86) went on for weeks. | Solved by `port/host`. |
| Roughly 150 commit titles correct or retract earlier readings, many from 16-bit segments and misprinted far calls. | Flat addresses and full relocations remove that class. |
| Offline calls of original routines were the correctness anchor. | Keep this: it is the main test method. |
| Green-field modules, domain names, bytes only in `io/`, bug switches in one list. | Keep these. |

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

## Milestones

1. **Host.** The app shows the original with mouse, keyboard and 4:3 scaling: front menu, new game,
   a match, save and restore. Then the recorded season.
2. **Speed, then controller and autosave.** Name lookup (a linear search that upper-cases with a
   `strlen` per character, 1C0A8 and 1BCF4), byte-by-byte record swaps (1338C), and reopening `PLHIST`
   for every player. The controller moves between entries of the hotspot table; text entry (1482C) and
   dragging (probably 17A50) need their own handling.
3. **Drawing and text** at the window's resolution, then **the database and save files** as named
   records. The save code is read early: it lists what the game remembers.
4. **Screens**, one at a time: squad, tactics, transfers, competitions, news.
5. **Simulation:** fixtures, finances, transfers, computer managers, and the match engine last.
6. **Remove the host.** The port gets its own versioned save format, with the random state in it.

## Status of the Fennel version (2026-12-26)

Milestone 1 is done: loader, decompilation, and the host in Fennel, with snapshots. In the app's
window a new English game has been created with typed names, Arsenal taken over, the game saved, quit
and restored, and a first match picked by dragging and played to full time. The same runs without a
window as tests.
Not yet seen running: other leagues, a whole season with a human
manager.

Creating a game took 5 min 23 s of emulation. Now it takes about 15 s of processor time to the choice of
a club and 7 s from there to the main menu, a little more in the app. What
helped: telling Unicorn which pages hold no code, having no hook for bad memory access (each makes
writes six times faster), and shortcuts through the table of names, the two sorts of all players, and
the search for players of past seasons (`port/host/*-shortcuts.fnl`). A quarter of the
rest is the original filling in each player's attributes (49138), which belongs to the simulation.

On ordinary days the original spent up to half its time listing names for new players (66AB4), which has
a shortcut now, and a tenth on a check of the stack at the start of 164 routines, which is left out. June
1998 took 36 s of processor time and takes about 17. Compare the best of several short runs: the same
run can take half as long again when the computer is busy.

The app runs on LÖVE 12, built from the same commit of LÖVE's main branch as in `../decomp` (user
decision, 2026-12-26). LuaJIT's compiler is on there, and a new game takes about a fifth less processor
time with it than without. (On 11.5 the compiler was off, and slowed the app down when turned on.)

Bugs of the original that are fixed while it still runs are in `port/host/fixes.fnl`.

The original plays a season without a human manager by itself (`port/test/season.fnl`): it leaves every
page after 2.5 s when there is none (13CE0), and a league's code such as `eng` as its argument skips
the questions about one. The record has a snapshot for each month, and for each day the number of
random draws and a checksum of who drew them; a day has 19,000 to 2.8 million. Any month can be played
again and compared, and any day's draws listed. Playing it takes about 15 minutes.

The record is complete: 381 days from 16 July 1997 to 31 July 1998, with 148 million draws, made with
the official files. Every month was played again and came out the same, in all memory.

A controller works every screen, by the table of controls (A0606C) and the one routine that takes text
(1482C). The user has played with a real one (2026-12-26) and it works well.

The autosave (`port/app/autosave.fnl`) is a snapshot of the host with the current slot's files. It needs
another form when the host goes; raise the version in `port/host/snapshot.fnl` if older ones stop working.
The original itself changes the match facts and the history of managers and players while it plays, so a
save that is restored after quitting without saving has a later history than it should.

Milestone 2 is done.

Milestone 3 has begun. The original draws everything with six routines on a hidden page of 640x480 and
copies parts of it to the screen. `port/host/drawing.fnl` reports them as commands: fill, shade, line, text,
keep a part, put it back. The test `drawing` carries the commands out in plain memory and gets the
original's pixels, so nothing is drawn in any other way. All text goes through one of them (1A68C), in seven
fonts; the pointer and the frame around something dragged are drawn on the screen itself.

The window paints the commands itself (`port/app/painter.fnl`): boxes and lines at its own resolution,
pictures smoothed, texts in the game's own pixel fonts (user decision, 2026-12-26: outline fonts looked too
different; commit 069fc13 has them if they are wanted one day). Colors are those of the page being drawn; the original's fades between pages are left out. After an
autosave the first page is made of the original's pixels until another one opens.

`port/io/saved-game.fnl` reads a slot's nine files as one table and writes them back byte for byte, and
`port/io/database.fnl` reads the `.DB1` files. Players, clubs, managers and names have named fields
(`port/io/layouts.fnl`), found by following what the original loads from which field of its database. The
rest is kept as bytes, and gets its names when a screen or rule needs them: competitions, fixtures,
transfers, awards. The original never loads the database's `Marking`. The app does not use these modules yet.

Milestone 3 is done.

Milestone 4 has begun: the choice of a team (753A0) is the port's first page of its own. `port/ui/` says what
the page shows, `port/sim/teams.fnl` holds its rules, `port/host/live-game.fnl` reads the original's memory
with the layouts of the saved game, and `port/host/own-pages.fnl` lists the routines that the port stands in
for. Such a page is drawn through the original's own routines (`port/host/page-display.fnl`), so the window
and the next page need to know nothing of it. The option `original-pages?` leaves the page to the original,
which is how the test `team-choice` compares the two: pixels, answers, controls, and all memory written.

**The original is v2.93 as Sports Interactive released it** (user decision, 2026-12-26), in `cm9798-official/`:
the files of the CD (v2.81) with the official patch of March 1998 over them. The patch is `cm98_upd.zip`
(MD5 43f68f8f...), found on the cover discs SSERVCD 57A and Score 53 at discmaster.textfiles.com. Its
`PATCHZIP.EXE` unpacks the program in DOSBox-X, and wants a drive with a `setup.cfg` on it.

The squad page (76154) is the port's second page: `port/mode/squad.fnl` runs it, `port/ui/squad.fnl` says
what it shows, and `port/sim/squad.fnl` and `availability.fnl` hold its rules. What belongs to the simulation
it still asks the original (`port/host/squad-rules.fnl`): matches, bans, bids, a player's value. A test of a
page starts from `port/test/pages.fnl`, which gives two machines the same clicks and compares everything.
`run.lua squad pages season/1998-03` and `squad teams season/1998-03` try it with a month of the recorded
season; `tools/check.sh` only uses the first days. Opening another team takes about 110 ms against 45,
as the names of the game are read again; one page takes the same time as the original's.

The tactics page (6CBDC) is the third: `port/mode/tactics.fnl` and `port/ui/tactics.fnl`, with its rules in
`port/sim/lineup.fnl`, `formations.fnl` and `substitution.fnl`. A match in progress is read and written by
`port/host/live-match.fnl`. The test state `in-match` stops Arsenal's first match after the kick-off. The
page before a shootout is compared, but no shootout has been played up to it.

The transfer menu (12194), its lists by month (8EA00), the latest transfers (8F570) and a team's ins and outs
(8FC54) are `port/mode/transfers.fnl`, with `port/ui/transfers.fnl` and `port/sim/transfers.fnl`.
`port/ui/menu.fnl` draws any page with a few large buttons, which is how the original's 141F0 makes the main
menu and ten others. The test plays with the bugs of the port's own pages kept (`port/host/fixes.fnl`).

The search for players and the shortlist (903C0), with the page for the limits of skills (92898), are
`port/mode/search.fnl` and `skills.fnl`, with the filters and the order in `port/sim/search.fnl`. A player's
value, his interest and a scout's opinion are still the original's (`port/host/search-bridge.fnl`). A search
of the whole world takes about 110 ms against 60. Half of that is for asking the value of each player, a
quarter is filtering and sorting, and the rest is reading the original's memory.

**Speed is a goal of its own** (user decision, 2026-12-26): with several leagues at once, at least 90% of the
changes of screen have to load in less than 2 seconds. So the hardest part of the simulation went first, to
see: the computer's choice of a team (704A0), which made 63% of all ratings of players on a busy day.

It is `port/sim/selection.fnl`, with `suitability.fnl` (742B8, how well a player suits a place),
`set-pieces.fnl` and `foreigners.fnl`, connected by `port/host/selection-bridge.fnl`. One choice takes 2.1 ms
in the original and 0.5 ms in the port, or 0.2 ms once LuaJIT has compiled it. What helped: working out once
per choice what does not depend on the place, no functions made in inner loops, and more room for the
compiler (`port/speed.lua`; with its usual limits it compiled the same code again and again). A record's
fields are read when they are asked for, which every page gains from too. 742B8 itself still serves the
other callers in the original.

**Next: more of the simulated day**, by what it costs. Before the season it is not matches but the transfer
market. With England, Scotland and Spain (9,900 players) the first eight days of August take 1.1 to 1.5 s
each, and the port's choice of teams saves nothing there; 9 August, with many matches, takes 4.4 to 5.5 s
against 4.9 to 6.5. (The same run takes 1.4 times as long when the computer slows down on battery.) The time
goes to the clubs' search for players (7E574, 7EE18, 7F6F0), players' values (8B8D8, which the search page wants too) and looking up
matches (40CC4). On days with many matches it is 66390, which makes up a player by looking through all others
up to three times, with a rating for each; the matches themselves (5422C, 537B4); 72834 and 5635C. The
leagues are controls 0 to 8 of the second page of a new game.

After that the main menu (106F4), which is a page of `port/ui/menu.fnl`, and the pages of news
and of competitions that it leads to.

## Open questions

- Hidden switches of `main`: `auto` and the league codes leave out the questions of a new game, see the
  next step; what `diag` does besides naming another output file is not known.
- 105 jump tables are unresolved in the decompilation; the relocations should supply them.
- Unicorn is GPLv2, which matters if a hosted build is ever distributed. Game files never are.
