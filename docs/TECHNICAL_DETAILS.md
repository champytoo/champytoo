# Technical details

## How it was made

We began with the original's program and [Ghidra](https://ghidra-sre.org/), which turns machine code back into C. That
shows what each routine does, but not what it is for, as there are no names and no comments. We had to find that out
before we could write our own version.

Nothing would have worked until most of the routines were rewritten. So at first, the original itself ran inside of
ChampyToo, in [Unicorn](https://www.unicorn-engine.org/). This library emulates a processor and nothing else. We wrote
the rest of the PC that the game needs: DOS, the graphics card, the keyboard, the mouse and the clock. In this way, the
whole game could be played from the start.

Then we replaced the original piece by piece. Unicorn can stop a program at any address. Whenever the original was about
to run a routine that we had rewritten, we stopped it there and ran our own code on its memory. After that, the original
went on behind the routine, as if it had done the work itself. We began with pages, and went on with rules and the
course of the days. When nothing was left for the original to do, we took Unicorn out of the game.

Today only the tests use it. They start the original and ChampyToo from the same state, and compare the results, the
memory and every random number. So a mistake shows up as a difference, and nobody has to notice that something feels
wrong.

## Code organization

The game itself is in `src/`. Each part of it knows only some things, so you can understand it without the others:

| Folder | What it has | What it does not know |
|---|---|---|
| `src/sim/` | the rules: who is banned, what a player is worth, how a match goes | pages, windows, files |
| `src/ui/` | what is on each page, as a list of texts, boxes and buttons | where it is drawn, and by what |
| `src/world/` | the whole state of a game, and saving it | the course of the days |
| `src/play/` | what happens in a game, day after day and page after page; it connects the three above | the window |
| `src/app/` | the window, mouse, keyboard, controller and sound; only this folder calls SDL | the state of the game |
| `src/io/`, `src/original_saves/` | the files of the original, and its saved games | |

A rule never draws, and a page never decides. In more detail:

**Rules only compute.** A rule is a `func`: it gets what it needs, random numbers too, and changes nothing else. So it
can be tested alone, and a match ends the same whether somebody watches it or not. Nobody has to understand drawing to
change a rule.

**One place owns the game.** All clubs, players and competitions are in one `World`. Everything reads and changes that
directly, so there are no copies to keep in step.

**A page is a list of things to draw and to click.** `src/ui/` makes such a list and draws nothing. The window, the
tests and the comparison with the original each do with it what they need.

**A page changes nothing.** It gives the same answer however often somebody looks.

The rules are in folders by what they are about:

| Folder in `src/sim/` | |
|---|---|
| none | what all rules share: a game, its clubs and players, dates, names, random numbers, the bugs that can be kept |
| `matches/` | how a match goes, minute by minute, and what it leaves behind |
| `teams/` | who can play, and who is chosen for which place |
| `competitions/` | leagues and cups: their matches, tables, draws and prizes |
| `countries/` | national teams and their tournaments |
| `transfers/` | what players are worth and earn, and how they change clubs |
| `players/` | how players get better, tired, hurt, banned and unhappy, and who comes after them |
| `clubs/` | the money, the grounds and the records of clubs |
| `managers/` | boards, jobs and careers |
| `start/` | how a new game is made from the database |

All other folders:

| Folder | |
|---|---|
| `assets/` | the fonts, the icon, and a photo and comments for when others are missing; see [ASSETS.md](ASSETS.md) |
| `tests/alone/` | tests that need nothing of the original |
| `tests/beside/` | tests that compare ChampyToo with the original; they need a copy of it |
| `tests/record/` | no tests, but programs that make what the tests need, such as recordings of the original |
| `tests/recordings/`, `tests/saves/` | what they made: seasons of the original, and saved games of earlier versions |
| `tests/helpers/` | what the tests share |
| `tests/host/`, `tests/invented/` | what runs the original, and what writes an invented game |
| `tools/` | the setup, `pictures.nim`, which saves pictures of pages, and `check.sh`, which runs every check |
| `tools/checks/` | most of these checks |
| `tools/original/` | what looks into the program of the original |
| `tools/assets/` | what makes the fonts, the icon, the photo and the programs for the graphics card |
| `tools/packages/` | what makes the packages for players; see [RELEASING.md](RELEASING.md) |
| `.github/` | what GitHub does for a change and for a release, and the forms for issues |
| `work/` | all that is built or downloaded; it can be made again and is never committed |

## How a game runs

**A day has steps.** `DayStep` in `src/sim/football_year.nim` lists them: draws are made, clubs look for players, the
main menu opens, matches are played. `playSteps` in `src/play/whole_game.nim` does one after the other until the player
quits, and `perform` in `src/play/days/football_year.nim` says who does each of them.

**A page is a loop.** A routine shows the page, waits for a click, does what was clicked, and shows the page again. When
the player clicks `Done`, the routine returns to whoever has called it. While a page is open, its step is not over, and
the day waits. So the code reads in the order in which things happen, and it needs no states or callbacks.

**One part reaches another through a door.** From a team you get to its competition, and from there to other teams. If
their pages knew each other, none could be understood alone. So `Doors` in `src/play/doors.nim` has a routine for each
thing that other parts may want, such as `openSquad` or `payPrize`. `whole_game.nim` connects them when the game begins.

As an example, you click `General Info` on the page of Arsenal's squad. `showSquad` in `src/play/teams/squad.nim` waits
for that, and calls `follow`, which has a line for each button. This one is `doors.openClubInfo(team)`. Behind that door
is `showClubInfo`, which shows its own page until you click `Done`. Then `showSquad` shows the squad again.

**Matches and transfers borrow the game.** Their rules need all clubs and players inside of their own `Contest` or
`Market`, and to copy them would take long. So `withContest`, `withMarket` and `onMarket` move the game there, and move
it back when their block ends. Meanwhile `world.game` is empty. If something in the middle needs the world, such as a
page, `share` or `offMarket` give the game back for as long as that takes. All rules could share the game by reference
instead, but then a rule could change what nobody has handed to it.

**The game has three threads.** One plays the game, and one has the window, so that the pointer moves while the game
computes. They only share what is in `src/app/exchange.nim`. The third packs and writes saved games.

## Why Nim, and which libraries

[Why Nim?](WHY_NIM.md) has the reasons for the language.

**Checks for ranges and overflow stay on**, also in the finished game. They turn a silent wrong number into an error
that says where it happened.

**There are few libraries.** `tools/setup.sh` fetches one exact version of each. A library is only used if its task has
nothing to do with football and it does it clearly better:

- **SDL 3** has the window, the input, the sound and the drawing. It knows nearly every controller, supports phones and
  computers, and draws only when something has changed. raylib is simpler, but it is made to draw all the time and does
  not list iOS support. Only `src/app/` uses SDL, so it can be replaced.
- **zippy** packs saved games, and unpacks ZIP files.
- **Ogg and Vorbis** pack the voices of the spoken commentary into an eighth of their size.

## How it looks

**It is always 4:3, with fonts of fixed pixels.** Our pages have the same layout as the original's, for 640x480, and
the fonts are a large part of how the game feels. The window can have any size. Lines and boxes are drawn sharp at its
resolution, and letters keep their pixels.

**It looks even at every size.** On a Steam Deck there are only 5 pixels for 3 of the original's. If each letter had to
fit whole pixels there, some would be wider than others. So the page is painted at the next whole size, 6 for 3, and a
program for the graphics card makes it smaller. It mixes the numbers that colors are stored as. If it mixed them as
light, thin letters would be a little brighter, but their edges would look softer.

**The fonts are free ones**, chosen and redrawn to be close to the original's, which we may not pass on. They also have
letters for Polish, Greek and Russian. [ASSETS.md](ASSETS.md) says where each is from.

**We maintain our own CRT shader** (`src/app/shaders/monitor.hlsl`). dosbox-staging was the model. These are its most
important choices:

- One line shows about two rows of the picture. A real monitor had a line for each, but those are too fine to be seen
  today.
- It counts light. What lines and dots take away comes back as a glow, so the picture does not get darker.
- White has no lines and stays as bright as it can be, because star player names in the game are white in a list and
  others are gray.
- Dark tones get darker and colors stronger, as on a CRT. Lines and dots are weaker there, or photos look grainy.
- It adds no curved screen and no dark corners, as they make text harder to read.

The programs for the graphics card are written once, in HLSL. `tools/assets/compile_shaders.sh` turns them into Metal,
SPIR-V and DXIL. The results are in the repository, so nobody needs a compiler for them.

## Saved games and data

**A saved game is the whole `World`, with the names of its fields.** Later versions find the values by these names, so a
game can still be opened after fields were added, renamed or removed. We could not use the original's format, because of
[its limits](ORIGINAL_GAME.md#saved-games).

**A saved game is checked before it is played,** because people share them, and a file may be damaged or made up. It is
refused if it unpacks to more than 512 MB, has a number that its field cannot have, or leads to something that is not
there.

**Saved games of the original can be imported,** also those of CM2 95/96 and 96/97. These are first turned into the form
of 97/98, one version after the other, so that only one reader knows the rest. If a cup has begun, it goes on by the
plan that it had.

**Databases are copied into ChampyToo.** Several can stand side by side, and each new game asks for one. If a database
has mistakes that the rules cannot live with, they are mended in the copy.

**Settings are in one file,** also the place of the window. A new setting only needs a field in `Settings`. [Add a key
or an option](CONTRIBUTING.md#add-a-key-or-an-option) says how the player gets to change it.

## Speed and memory

**Hidden copies are the trap.** In Nim, data belongs to whoever holds it. That prevents many mistakes, but a routine
inside another one can take a copy of the whole game along. `tools/checks/copies.py` and `tools/checks/lent.py` find
such places.

**What a world has thousands of is kept as bytes.** After ten seasons with all leagues, the reports of old matches once
took most of 2.1 GB. Now they stay in the form in which they are saved, which is a sixth as large, and the game needs a
quarter of a GB. Players and clubs are plain objects, as the rules look at them all the time.

**The autosave does not stop the game.** Every five minutes the game makes a copy of itself in memory, which took 45 ms
in the largest game that we measured. The third thread then packs and writes this copy.

## When it fails

**The player gets a report, and nothing is sent.** It is a short text that the player can read before they share it,
together with the last autosave. A service that collects crashes would need a server, an account and everybody's trust.

- After a crash the system still ends the program in its own way, so its own tools work as before.
- The game tells of the report at the next start. No code can be relied on at the moment of a crash.
- The report has numbers of places in the program instead of names. `tools/read_report.py` finds the names.

## Packages

**Each package is one program with everything in it.** SDL is built from its source and is a part of the program, so
nothing can be missing or have the wrong version. Everything but the package for Macs is built in Docker, on any
computer.

- **Linux:** an AppImage, built on Debian 11, because its C library is old enough for nearly all distributions.
- **Windows:** `llvm-mingw` compiles it on Linux, so nobody has to keep a computer with Windows for that.
- **Android:** Google's compilers and packers are called directly, without Gradle or Android Studio, as there is only
  one Java file of our own.

**Every system has the same rules.** Compilers may round differently when they join a multiplication and an addition, so
`config.nims` forbids that.
