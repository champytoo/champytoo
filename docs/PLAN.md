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

Pages (`src/ui/`), what runs them (`src/mode/`) and rules (`src/sim/`) know nothing of the original. They reach it
through types with methods: `Display`, `Stage`, and the offices in `src/mode/` such as `Backstage`, `MatchDay` or
`TransferOffice`. Offices without such a second version are in `src/offices/`, such as `CompetitionOffice`. So the port
stands by itself when each of them has a version that needs no original:

1. **Display** (`src/app/window_display.nim`): done, and compared with every page and click of the tests. A game of the
   port runs in it by `startSession`; what it asks about the game goes through a `Desk`.
2. **World** (`src/world/`): the one place that owns the state, with the generator of random numbers. It can be
   created from the official databases, read from the original's memory, and compared field by field. The offices that
   read and write it directly are in `src/offices/`: done are saved games, the past of clubs, the front menus, the
   fixtures, transfers, the search for players, the pages of teams, players and managers, competitions with their
   draws, tables and history, and every step of a day and a season (`own_year_office.nim`; a step that is not there
   yet raises `UnfinishedStep`). Matches of a person's team are compared too (`tests/led_days.nim`), other days that
   a person plays not yet. `tests/offices.nim` runs one of them beside the hosted one. `Doors` lead from one to another;
   whoever starts the program fills them in.
3. **Saves** (`src/world/saved_games.nim`): done, one file per game, with fields by name, so that old files stay
   readable, in slots that `game_store.nim` keeps. The autosave (`own_autosave.nim`) is a copy of the World from
   between two steps of a day or from the main menu, and one more choice in "Restore Game".
4. **Import** of saved games of the original, as a `World`, without the emulator: `GameShelf` lists and imports the
   games of a folder, which it only reads, and refuses damaged ones; `soundness.nim` checks every link. It reads all
   four kinds, v2.81 and v2.93, `.s16` and `.s8`: `older_games.nim` first turns the files into those of a
   `.s16` of v2.93, and says what the older ones lack. "Import Game" on the first menu leads there
   (`src/offices/game_import.nim`).
   - The readers are in `src/original_saves/`. They put the files into a plain block of memory, as the original has it,
     and read a `World` out of that (`world_reader.nim`). They need nothing of `tests/host/`, which uses them for
     the memory of the running original.
   - `tests/tolder.nim` runs the original programs of each kind. For v2.81 it needs a folder with that version,
     `work/cm9798-v281` or `CM9798_V281`, and leaves it out otherwise.
5. **Start** (`own_game.nim`): done. The user did not want this to wait until they had played a whole season
   (2026-12-28). The tag `with-original` is the last version with `--original`, which ran the hosted game.
   Whole seasons that nobody plays have been the same as in the original alone, compared by `tests/world_beside.nim`.
   It records them, so `tests/trecordings.nim` holds the port against them in seconds, without the original. After a
   change that brings a rule closer to the original, record them again.

## Stricter checks (agreed with the user, 2026-12-27)

- **Recordings in place of the original** wherever a test compares with it, as `tests/trecordings.nim` does. The
  emulator stays a tool for recording. In a `comparedTest` (`tests/known_runs.nim`) the original plays only if the
  port does something that was not held against it before; what was is noted in `work/compared/`. The slowest tests
  are such ones; the others still play the original each time. `COMPARE_ALL=1` compares all again.
- **One version of each office.** Many offices in `src/mode/` still have a second version in `tests/host/`, and
  methods that do nothing in the app. Only matches still do, with their reports and tactics (`MatchDay` in
  `src/mode/match_day.nim`, and `Backstage`). Write that office directly on the world too, such as
  `transfer_office.nim`: put about ten mistakes into it and the rules behind it, one at a time, and write a test of
  the world for those that nothing finds any more. Then remove the bridges. When that is done, give what is left in
  `src/offices/` names for what it does. "Office" and `own_` say nothing to a newcomer.
- **Tests with the invented game** (`tests/invented/`, written by `tests/invent.nim`), which has nothing of the
  original: those with the line `## Needs nothing of the original.` run without a copy of it. Move over what only
  reads the game's files. The original can play the invented game too: `tests/world_beside.nim` compares and records
  it, and `tests/tinventedseason.nim` replays that. When the generator changes, its files do, and that test asks for
  a new recording.
- A formatter. `docs/CONTRIBUTING.md` is the guide for contributors. `.github/workflows/check.yml` checks what needs no
  original, for pull requests and when somebody starts it.

## Limits of the original to drop

What fixed tables in memory asked for. Where a comparison needs the old way, tests put it back.

- **How hard a ball was to win** (`closeness` in `deliveries.nim`) is the last number that wraps around in a match. It
  is at most 100 for whoever wins the ball, so it only matters when a player was fouled before he had won it: for four
  of ten penalties. The wrapped number is as good as chance there. With the right one, hardly any penalty after a ball
  that was out of reach would be scored, and only 67 of 100 penalties altogether, instead of 76. It stays as it is.
- **How many come into a new game**: 9,900 of the 19,505 players in the database, and 380 of the 1,950 managers. More
  of them would change how the game plays, as would more than five bids for a player, or more than five deals of a
  club at the same time: a question for the user. The room for 2,300 teams is enough for the official database, but
  has to go when others can be used.
- Tidying up with it: folders within `src/sim/`, such as match, transfers and competitions, as 200 files are too many
  for one.

`swap_sorting` stays: comparing with the original rests on which of two equals comes first, and a player gains nothing.

Pages of fixed pixels in 256 colors stay until fonts and translations need more, see below.

## Review of the rules (agreed with the user, 2026-12-28)

Next, as soon as each office has one version. The comparisons show that the port does what the original does, mistakes
included. Most mistakes in `docs/FIXES.md` were found by chance on the way. So:

1. Read all rules in `src/sim/` and `src/world/`, one area at a time, and ask whether they make sense: matches,
   transfers, wages and money, boards and jobs, competitions, training and aging. Look for values that nothing uses,
   sides that are swapped, missing cases, wrong units, and numbers that do not fit where they are kept.
2. Let 10 to 20 seasons pass without a manager, and look at goals, wages, the money of clubs, ages, skills and who wins.
   That shows what no single line does, such as money or talent that slowly runs out.
3. Sort what turns up. A clear mistake is fixed, with an entry in `docs/FIXES.md`. What may have been meant stays, and
   is listed here. What changes the balance is a question for the user, with numbers from before and after.

Step 1 is done (2026-12-28). All of these are the original's own mistakes. The effects are worked out from the code and
have not been measured. Clear mistakes, to be fixed one after another:

- **Money for the wrong Scottish division** (`promotionPrizes` in `season_outcomes.nim`, `televisionMoney` in
  `wage_limits.nim`): the First Division gets £250,000 a club, and the Premier Division nothing.
- **A champion without the promotion money** (`winLeague` in `src/offices/season_outcomes.nim`): if the title is certain
  first or on the same day, the prize for promotion is never paid. In Spain's second division that is every year.
- **A shared title** (`payForPlaces` in `league_days.nim`): before a playoff for the title one club is paid twice, and
  the other nothing.
- **The Czech Republic has 7 points for a win and a draw** (`qualifiers_1997.nim`). It should have 4.
- **France's second division has no winter break** (`league_plans.nim`): its pause names the first division.
- **Clauses for missed promotion** (`missPromotion`): they do not count for clubs that lose the playoffs, nor in Spain.
- **Reserves release talent** (`leaveReserves` in `loan_days.nim`): a player who is listed for loan and then joins the
  reserves gets a free transfer.
- **Released players are still counted** (`decide` in `offers.nim`), so a squad can become too small. In `takeStock` a
  foreigner who leaves is taken off the players from the club's own country.
- **A price that a person has fixed** (`isPriceFixed`) stays at the next club, and after the choice of `automatic`.
- **The release clause for big clubs** (`isReleasedFor` in `market.nim`) counts in the first year of a contract too,
  although the game says that it does not.
- **The trust of a board wraps around** (`countLostConfidence` in `contracts.nim`) after a very large loss.
- **The limit of five loans** (`findLoanHindrance` in `hindrances.nim`) only holds at exactly five.
- **Technique is left out** (`missing_attributes.nim`) when all other attributes of a weak player are raised.
- **Too many replacements for an under 21 team** (`replaceMissing` in `national_squads.nim`).
- **Small ones**: `planSquad` forgets the last player and not the released one; `payOffer` takes the day of the week for
  the day of the month; the left-back takes goal kicks, and runs from the left tire more (`pitch.nim`).

Clear mistakes too, but they change the balance of every game. For the user, with numbers from before and after:

- **The style `Long Ball`** (`chooseDelivery` in `ideas.nim`): the last test, for mostly long balls, asks for the
  passing style (1), where 3 was surely meant. So a third of the balls are long for `Long Ball`, and with the fix it is
  90%. `Passing` then has 8% of them and not 23%. `Direct` stays at 46%. Style 0, with 90% short passes, is one that no
  team can choose (`purePassing` in `team_intake.nim`).
- **Stamina of old and very young players** (`tire` in `duels.nim`) has the limit for experience, not that for the body.
- **Goalkeepers** are not marked down for goals (`shots.nim`, `match_ratings.nim`).
- **Free kicks near the goal** (`findRestart` in `fouls.nim`) give a shot on one side only.
- **Patience** (`isLeftOut` in `complaints.nim`) lets a player who is content expect to play more, not less.
- **Managers of countries** (`wouldCome` in `job_market.nim`): the more somebody without a job likes a team, the less he
  wants it. This counts for each appointment of a country by the computer.
- **Countries see all but Asians as foreigners** (`isFromElsewhere` in `teams.nim`), which costs them team spirit.
- **Very rich clubs like a high price** (`rateCost` in `reinforcements.nim`): above £22 million it is an advantage.

Perhaps meant so, and left as they are:

- Character does nothing. Technique, strength, set pieces and playing off the ball do not count for a player's value.
  Skills do not improve by training.
- Boards never dismiss a famous manager for results (reputation 160 or more). A manager leads one country in a life.
- One club goes down from the second divisions of Germany and Spain, where it is about four in reality.
- New Year's Day is no holiday for fixtures. Portugal's playoff for the title counts as a cup match.
- Heading only helps those who have a run (`findPresence` in `duels.nim`). A leader only steadies higher shirt numbers.
- `dismiss` in `src/offices/season_outcomes.nim` shows news that is always empty; that can go. The list of teams for a
  new manager has those that people lead already.

## Wanted later (the user, 2026-12-27)

After the review and the tidying above. The user agreed on the first ones, in this order (2026-12-28): colors
for skills, other databases, and the editor, which builds on those. The rest has no fixed order. All from the
port's own rules.

- **Colors for skills**, good to bad, as an option that is off by default.
- **An option to end the game in 2026**, as the original does, if people ask for it.
- **More than three leagues** at once. The calendar and the places in Europe were made for three at most.
- **Other databases**: those of Championship Manager 2 and of 96/97, and people's own. `Change Directory` on the first
  menu chooses the folder. It needs only `TMDATA.DB1`, `PLAYERS.DB1` and `MGDATA.DB1`: the program has fonts, a photo
  and comments of its own for what is missing (`src/io/official_files.nim`). `tests/invented/` shows what one has to
  have. Still asked for by name, and left out if missing: rivals, photos, who was hurt or won something in 1997
  (`past_finals.txt`, `beginnings.nim`, `european_cups.nim`). Countries that are missing end the game with an error,
  and so does the first European final if Europe has no ground for 60,000.
- **The database editor** (`CM2ED.EXE`; `EDITHELP.TXT` explains it), as a part of the port. It should also check a
  database for mistakes, which importing one needs too.
- **All texts translatable.** What that asks for: whole sentences with places for names and numbers, not pieces put
  together; plurals and genders; pages with room for longer words; comments of a match from files, as `ENG_MTCH.TXT` is
  already; and a `World` that keeps what happened, not how it was said, so that a save can change its language.
- **Letters of other languages.** The game writes in the letters of Windows-1252: Western Europe with Iceland, but no
  Polish, Czech, Turkish, Greek or Russian. The fonts in `assets/fonts/` already have those and more, up to
  Vietnamese; see `docs/ASSETS.md`. `Lettering`, `readBdf` and the painter know characters of one byte today, and
  would have to know all of Unicode. The letters that some fonts lack are in files of their own, as `large-more.bdf`,
  which the program does not read yet.
- **Sharper at sizes between whole steps**, such as 1067x800 on a Steam Deck: `src/app/shrinking.nim` mixes colors as
  light, on Macs. For Linux and the Steam Deck its program has to be compiled for Vulkan (SPIR-V), which belongs to the
  other systems below; until then colors are mixed by their numbers there. The user wants to compare on the device
  how far they should be mixed as light (`--light-mixing=0` to `1`): with less, edges are a little sharper.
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
