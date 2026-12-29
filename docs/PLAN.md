# Plan: ChampyToo, Championship Manager 97/98 in Nim

Goal: an implementation for modern computers with controller support, better performance, bug fixes and
quality-of-life features. Keep this file short; the next step is under "Status".

Why it is made this way, with the languages and libraries that were tried, is in `docs/DECISIONS.md`.

## What we have (measured 2026-12-26)

- `CM2E16.EXE` (v2.93) is 32-bit flat Watcom C++ under DOS/4GW, not packed. Code is 823 KB at 10000,
  data at E0000, and 10.6 MB of static arrays hold the whole game state. 35,367 relocations mark
  every absolute address in the image.
- Ghidra decompiles 1,195 of 1,206 functions in about a minute. 858 are the game's own
  (700 KB, median 318 bytes); the rest is the C runtime.
- The original boots without a window in Unicorn in 0.2 s, with DOS answered by `tests/host`.
  It is deterministic, can be snapshotted, and is driven by script. No DOSBox.
- `.DB1` files name their own fields (`tools/db1.py`), and `EDITHELP.TXT` documents them.
- Every clickable area goes through one table (A0606C, 150 entries of 22 bytes) polled by 13CE0.
  Only the UI module 13714-14D48 and one screen, 76154, touch it.
- Randomness: `random(n)` at 1E3C8 is `rand() % n` over Watcom's generator at BE27E.
- Video is 640x480 in 256 colours. Fonts are Windows `.FNT`, pictures are `.PCX`.

## Approach: host the original, then replace it

A pure rewrite would again be unplayable until most of 858 functions were done. Instead:

1. The app ran the original in Unicorn, and supplied DOS, the screen, input and saves. The game was complete
   and playable at once.
2. The port took over whole features, one at a time. A bridge turned the original's memory into plain named
   tables and back; rules and screens never saw it.
3. Since 2026-12-28 nothing calls into the original any more, and the app has no emulator. It serves the tests
   (`tests/host/`), where the original stays the measure for every rule.

Layers: `io/` files, `sim/` rules, `ui/` what a screen shows, `play/` running it, `app/` the window. Data is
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

- **Host** (`tests/host/`): the original in an emulator, with DOS, the screen, input, saves, snapshots, shortcuts
  through its slowest loops, and the port's pages and rules in place of its own (`own_pages.nim`).
- **App** (`src/app/`): the window with SDL 3. It paints what the port draws at its own resolution, from commands;
  F9 shows the original's pixels. Controller. The game has a thread of its own (`game_session.nim`).
- **Data**: the game as named types (`src/sim/games.nim`); saved games of the original (`src/original_saves/`); the
  databases (`src/io/official_databases.nim`).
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

Pages (`src/ui/`), what runs them (`src/play/`) and rules (`src/sim/`) know nothing of the original. They reach it
through types with methods: `Display`, `Stage`, and `FootballYear` in `src/play/days/football_year.nim`. All else in
`src/play/` has one version, which works on the world. So the port stands by itself when each of them needs no original:

1. **Display** (`src/app/window_display.nim`): done, and compared with every page and click of the tests. A game of the
   port runs in it by `startSession`; what it asks about the game goes through a `ShownGame`.
2. **World** (`src/world/`): the one place that owns the state, with the generator of random numbers. It can be
   created from the official databases, read from the original's memory, and compared field by field. What
   reads and writes it directly is in `src/play/`: done are saved games, the past of clubs, the front menus, the
   fixtures, transfers, the search for players, the pages of teams, players and managers, competitions with their
   draws, tables and history, and every step of a day and a season (`football_year.nim`; a step that is not there
   yet raises `UnfinishedStep`). Matches of a person's team are compared too (`tests/led_days.nim`), other days that
   a person plays not yet. `Doors` lead from one to another; whoever starts the program fills them in.
3. **Saves** (`src/world/game_store.nim`): done, one file per game, with fields by name, so that old files stay
   readable, in slots that `game_store.nim` keeps. The autosave (`game_shelf.nim`) is a copy of the World from
   between two steps of a day or from the main menu, and one more choice in "Restore Game".
4. **Import** of saved games of the original, as a `World`, without the emulator: `GameShelf` lists and imports the
   games of a folder, which it only reads, and refuses damaged ones; `soundness.nim` checks every link. It reads all
   four kinds, v2.81 and v2.93, `.s16` and `.s8`: `older_games.nim` first turns the files into those of a
   `.s16` of v2.93, and says what the older ones lack. "Import Saved Game" on the first menu leads there
   (`src/play/menus/folder_search.nim`).
   - The readers are in `src/original_saves/`. They put the files into a plain block of memory, as the original has it,
     and read a `World` out of that (`world_reader.nim`). They need nothing of `tests/host/`, which uses them for
     the memory of the running original.
   - `tests/tolder.nim` runs the original programs of each kind. For v2.81 it needs a folder with that version,
     `work/cm9798-v281` or `CM9798_V281`, and leaves it out otherwise.
5. **Start** (`whole_game.nim`): done. The user did not want this to wait until they had played a whole season
   (2026-12-28). The tag `with-original` is the last version with `--original`, which ran the hosted game.
   Whole seasons that nobody plays have been the same as in the original alone, compared by `tests/world_beside.nim`.
   It records them, so `tests/trecordings.nim` holds the port against them in seconds, without the original. After a
   change that brings a rule closer to the original, record them again.

## Stricter checks (agreed with the user, 2026-12-27)

- **Recordings in place of the original** wherever a test compares with it, as `tests/trecordings.nim` does. The
  emulator stays a tool for recording. In a `comparedTest` (`tests/known_runs.nim`) the original plays only if the
  port does something that was not held against it before; what was is noted in `work/compared/`. The slowest tests
  are such ones; the others still play the original each time. `COMPARE_ALL=1` compares all again.
- **One version of everything in `src/play/`**: done. Matches were the last, with their reports and tactics.
  `tests/tmatchday.nim`, `tests/twatchedmatch.nim`, `tests/tworldstage.nim` and `tests/tcourse.nim` hold them against
  the original. Only `FootballYear`, which goes from step to step, still has a second version in `tests/host/`, for
  tests that let the original's days go by. The files, folders and types have names for what they do now, and
  `docs/CONTRIBUTING.md` explains to a newcomer how a game runs.
- **Tests with the invented game** (`tests/invented/`, written by `tests/invent.nim`), which has nothing of the
  original: those with the line `## Needs nothing of the original.` run without a copy of it. Most tests that only read
  the game's files, or run the port alone, have moved over. The original can play the invented game too, and recordings
  of that replace it: a season (`tests/tinventedseason.nim`) and single rules (`tests/tinventedrules.nim`). Six are
  recorded: levels, injuries, what a player without facts gets, wages and prices with what players and clubs say to a
  move, the moves themselves, and boards with their managers. Bans and national call-ups need no recording of their
  own, as they change on many days of the season. When the generator changes, its files do, and these tests ask for new
  recordings.
- **For contributors**: `docs/CONTRIBUTING.md` is their guide, and `tools/format.py` formats their code.
  `.github/workflows/check.yml` checks what needs no original, for pull requests and when somebody starts it.

## Review of the code (the user, 2026-12-29)

The code should be better structured, easier to read and more robust.

1. **Fewer and larger modules**: done. There were 574 modules with 70 lines in the middle, and now there are 281 with
   157. What is read together is in one module, with a heading for each part.
2. **Read all of `src/`, folder by folder**, for what the many files had hidden: rules that exist twice, routines with
   too many parameters, names that say too little, and errors that nobody handles. This is the next step.
3. **The same for `tests/`**, which has 257 modules, and for these documents, where some parts describe work that is
   long done.

## Limits of the original to drop

What fixed tables in memory asked for. Where a comparison needs the old way, tests put it back.

- **How hard a ball was to win** (`closeness` in `deliveries.nim`) is the last number that wraps around in a match. It
  is at most 100 for whoever wins the ball, so it only matters when a player was fouled before he had won it: for four
  of ten penalties. The wrapped number is as good as chance there. With the right one, hardly any penalty after a ball
  that was out of reach would be scored, and only 67 of 100 penalties altogether, instead of 76. It stays as it is.
- **How many come into a new game** with up to three leagues: 9,900 of the 19,505 players in the database, and 380 of
  the 1,950 managers. With more leagues more come, see below. More of them in every game would change how the game
  plays, as would more than five bids for a player, or more than five deals of a club at the same time: a question for
  the user.

`swap_sorting` stays: comparing with the original rests on which of two equals comes first, and a player gains nothing.

Pages of fixed pixels in 256 colors stay until fonts and translations need more, see below.

## Review of the rules (agreed with the user, 2026-12-28)

All three steps are done. The comparisons show that the port does what the original does, mistakes included. Most
mistakes in `docs/FIXES.md` were found by chance on the way. So:

1. Read all rules in `src/sim/` and `src/world/`, one area at a time, and ask whether they make sense: matches,
   transfers, wages and money, boards and jobs, competitions, training and aging. Look for values that nothing uses,
   sides that are swapped, missing cases, wrong units, and numbers that do not fit where they are kept.
2. Let 10 to 20 seasons pass without a manager, and look at goals, wages, the money of clubs, ages, skills and who wins.
   That shows what no single line does, such as money or talent that slowly runs out.
3. Sort what turns up. A clear mistake is fixed, with an entry in `docs/FIXES.md`. What may have been meant stays, and
   is listed here. What changes the balance is a question for the user, with numbers from before and after.

Step 1 is done (2026-12-28), and `docs/FIXES.md` has the mistakes that are fixed. Seven of them change the balance of
every game. The user decided on them after seeing numbers from before and after.

Step 2 is done too (2026-12-28): 15 seasons in three worlds, two with the leagues of England and one with those of
England, Italy and Spain. Nothing runs away. Abilities, the wages in England and the dearest transfers stay as they
begin, few clubs have debts for long, and different clubs win. Goals per match go from 2.6 to 2.4. The wages in Italy
and Spain sink by about a third, as fewer players there are famous. Only the managers of clubs abroad lost their
reputation, as they could not earn points in leagues that are not played. The user decided to fix that. Managers of
countries lose about half of theirs in eight years too, but their matches are played: that stays.

One clear mistake stays, as the user decided. **The style `Long Ball`** (`chooseDelivery` in `ideas.nim`) should mostly
play long balls, but the last test asks for the passing style (1), where 3 was surely meant. So it plays an even mix.
With the fix 90% of the balls are high, and the style is worse than the others for every squad that was tried. That
includes tall players who pass well, against opponents who cannot head the ball: 1.43 points per match, where `Passing`
and `Direct` have 1.50, and the even mix has 1.56. To make it worth playing, the rules for matches would have to change.

Perhaps meant so, and left as they are:

- Character does nothing. Technique, strength, set pieces and playing off the ball do not count for a player's value.
  Skills do not improve by training.
- Boards never dismiss a famous manager for results (reputation 160 or more). A manager leads one country in a life.
- One club goes down from the second divisions of Germany and Spain, where it is about four in reality.
- New Year's Day is no holiday for fixtures. Portugal's playoff for the title counts as a cup match.
- Heading only helps those who have a run (`findPresence` in `duels.nim`). A leader only steadies higher shirt numbers.
- The list of teams for a new manager has those that people lead already.

## Wanted later (the user, 2026-12-27)

After the review and the tidying above. The first ones that the user agreed on are done: colors for skills, other
databases, and the editor. The rest has no fixed order. All from the port's own rules.

- **Colors for skills**: done, as an option that is off by default (`src/ui/player.nim`).
- **An option to end the game in 2026**, as the original does, if people ask for it.
- **More than three leagues** at once: done, up to all nine. With more than three, more players and managers of the
  database come into the game, so that small clubs have full squads (`player_intake.nim`, `manager_intake.nim`).
- **Other databases**: people's own work, with any number of teams, and those of the versions for 95/96 and 96/97
  (`src/io/databases.nim`). `src/sim/start/team_intake.nim` checks one before a new game.
  `tests/tdatabases.nim` and `tests/tolderdatabase.nim` play some. `Change Directory` on the first menu chooses the
  folder. Still asked for by name, and left out if missing: rivals, photos, who was hurt or won something in 1997
  (`past_finals.txt`, `beginnings.nim`, `european_cups.nim`).
- **The database editor** is there: `src/play/menus/database_editor.nim`, `src/world/database_drafts.nim` and
  `src/io/database_fields.nim`. It has no sorting and cannot change many records at once, as the original's could.
- **Sounds of matches**: done, as two options that are off by default. They come from a player's own copy of
  Championship Manager 2 (`src/io/sound_files.nim`, `src/play/matches/match_sounds.nim`, `src/app/loudspeaker.nim`).
  Nobody has listened to a whole match yet, only measured it. 14 of the 142 kinds of comments have no recording.
- **All texts translatable**: the texts of `src/ui/` and `src/play/` are done, and `docs/CONTRIBUTING.md` says
  how to translate them. Words that are a third longer fit on the pages, as letters get smaller where they have
  to. Still in English: why the data of a damaged save cannot be read. The parts of sentences that boards and
  offers put together can be translated, and tell translators where they belong. Once there is a first
  translation, the options need a choice of the language, and a `World` has to keep what happened instead of how
  it was said, so that a save can change its language.
- **Letters of other languages**: done. Everything between a text and the screen knows all of Unicode, and so does
  typing. The files of the original's databases only have the letters of Windows-1252, and the database editor says so.
  A controller types the letters of English. `docs/ASSETS.md` lists the languages that the fonts can write.
- **Sharper at sizes between whole steps**, such as 1067x800 on a Steam Deck: `src/app/monitor.nim` mixes colors as
  light. The user wants to compare on the device how far (`--light-mixing=0` to `1`): with less, edges are a little
  sharper.
- **The look of a CRT monitor**: done, as an option that is on by default (`src/app/monitor.nim`,
  `src/app/shaders/monitor.hlsl`). It was tried on a Mac, and on Linux with Vulkan but without a graphics card. Nobody
  has seen it yet on a Steam Deck, on Windows or with another graphics card. The user chose the strength of its lines,
  glow and dots from pictures, but has not played with it yet.

## Other systems

`tools/packages/` makes packages for Macs, Windows and Linux, and `docs/RELEASING.md` says how to release them. Still
open:

- Nobody has played on a real computer with Windows or Linux, or on a Steam Deck. The packages were only started with
  Wine and in containers, where no sound can be heard and no controller is connected.
- The workflow for releases has never run on GitHub.
- The user decides when the repository becomes public, and about a tap for Homebrew.
- Parked by the user until the project has more players: Flathub, and everything that needs an account with Apple.
  `docs/RELEASING.md` keeps what was found out.

## Open questions

- Hidden switches of `main`: `auto` and the league codes leave out the questions of a new game; what `diag` does
  besides naming another output file is not known.
- 105 jump tables are unresolved in the decompilation; the relocations should supply them.
- Unicorn is GPLv2, which matters if a hosted build is ever distributed. Game files never are.
