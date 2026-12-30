# Technical details

This page says how ChampyToo was made, how it is built, and why it is built that way.
[CONTRIBUTING.md](CONTRIBUTING.md) says how to change it.

## How it was made

**The original decides every rule.** ChampyToo should play like the game that people know, so it was not written from
memory. It follows v2.93, which is the version of the CD with the official patch of March 1998. The original's program
was turned back into readable C with [Ghidra](https://ghidra-sre.org/), which shows what it does, but no names and no
reasons. From that, each rule was understood and then written anew. The code is not a translation: the original decides
what happens, and ChampyToo chooses its own modules, data and names.

**The game could be played from the first day.** The original has 858 routines of its own, and nothing would have
worked until most of them were rewritten. So at first the original's own program ran in an emulator, and ChampyToo took
over one feature after another. When the last one was done, the emulator went out of the game. Today only the tests use
it. It is [Unicorn](https://www.unicorn-engine.org/), a library that can stop at any instruction, look at the memory and
repeat a run exactly. DOSBox cannot do that.

**Both are compared, down to the random numbers.** A test starts both from the same state and compares the result,
everything that was written to memory, and each random number in its order. So a mistake shows up as a difference, and
nobody has to notice that something feels wrong. Whole seasons of the original are recorded day by day too
(`tests/recordings/`), and ChampyToo has to play them again in the same way. One of them has made-up clubs and needs no
file of the original, so GitHub plays it for each change.

**Mistakes of the original are fixed afterwards.** A rule is matched first, with its mistakes. The fix of a rule then
gets a name in `src/sim/bugs.nim`, and `--keep-bug=NAME` brings the mistake back. The tests keep all of these mistakes,
so that both sides can be compared. Only clear mistakes count: what the makers may have meant stays.
[FIXES.md](FIXES.md) lists them all.

**The repository has no file of the original.** [ASSETS.md](ASSETS.md) says where the fonts and the
photo are from.

## The original's program

This helps if you want to look something up in it.

- `CM2E16.EXE` is a flat 32-bit program for DOS/4GW, made with Watcom C++. Its code begins at 10000 and its data at
  E0000. Of its 1,206 functions, 858 are the game's own, and the rest came with the compiler.
- `random(n)` at 1E3C8 is `rand() % n`, with Watcom's generator at BE27E. The rules and the looks share its numbers:
  14D48 picks a photo when some pages open, and 13714 draws while something is dragged. The comparisons do the same, but
  in ChampyToo the looks have a generator of their own.
- All that can be clicked goes through one table at A0606C, which 13CE0 looks at.
- Dozens of routines compute with the more exact numbers of the x87. ChampyToo matches that where it changes a result.
- When two are equal, the order after sorting depends on how the original sorts. ChampyToo sorts in the same way
  (`src/sim/lists.nim`), or the tables of leagues would differ.
- A saved game is a picture of its memory, and that is why the original has so many limits.

## The parts

| Folder | What it knows | What it does not know |
|---|---|---|
| `src/sim/` | the rules | pages, windows, files |
| `src/ui/` | what is on each page | where it is drawn, and by what |
| `src/world/` | the whole state of a game | the course of the days |
| `src/play/` | what happens when; it connects the three above | the window |
| `src/app/` | the window, the devices and the sound, through SDL | the state of the game |
| `src/io/`, `src/original_saves/` | the files | |

**Rules only compute.** A rule is a `func`: it gets what it needs, random numbers too, and changes nothing else. So it
can be tested alone, and a match ends the same whether somebody watches it or not. Nobody has to understand drawing to
change a rule.

**One place owns the game.** All clubs, players and competitions are in one `World`. Everything reads and changes that
directly, so there are no copies to keep in step.

**A page is a list of things to draw and to click.** `src/ui/` makes such a list and draws nothing. The window, the
tests and the comparison with the original each do with it what they need.

**A page changes nothing.** It gives the same answer however often somebody looks. In the original, looking at a player
could make him unhappier.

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

[Why Nim?](WHY_NIM.md) has the reasons for the language. One rule, the choice of a team, was written in several of them
to compare their speed. It took 17 µs in Rust, 28 in Go, 29 in Nim, and 45 to 250 in Fennel.

**Checks for ranges and overflow stay on**, also in the finished game. Without them Nim is as fast as Rust in that test,
but they turn a silent wrong number into an error that says where it happened.

**There are few libraries**, because each is one more thing that can break. `tools/setup.sh` fetches one exact version
of each. A library is only used if its task has nothing to do with football and it does it clearly better:

- **SDL 3** has the window, the input, the sound and the drawing. It knows nearly every controller, supports phones and
  computers, and draws only when something has changed. raylib is simpler, but it is made to draw all the time and does
  not list iOS. Only `src/app/` uses SDL, so it can be replaced.
- **zippy** packs saved games. It needed half the time of our own code, and the files are a fifth smaller.
- **Ogg and Vorbis** pack the voices of the spoken commentary into an eighth of their size.

## How it looks

**It is always 4:3, with fonts of fixed pixels.** The pages were laid out by hand for 640x480, and the fonts are a large
part of how the game feels. The window can have any size. Lines and boxes are drawn sharp at its resolution, and letters
keep their pixels.

**It looks even at every size.** On a Steam Deck there are only 5 pixels for 3 of the original's. If each letter had to
fit whole pixels there, some would be wider than others. So the page is painted at the next whole size, 6 for 3, and a
program for the graphics card makes it smaller. It mixes light and not numbers of colors, so thin letters stay bright.

**The fonts are free ones**, chosen and redrawn to be close to the original's, whose fonts belong to Microsoft and
others. They also have letters for Polish, Greek and Russian. [ASSETS.md](ASSETS.md) says where each is from.

**The look of a CRT is a program of our own** (`src/app/shaders/monitor.hlsl`), made for 640x480 only. dosbox-staging
was the model. These are its most important choices:

- One line shows two rows of the picture. A real monitor had a line for each, but those are too fine to be seen today.
- It counts light. What lines and dots take away comes back as a glow, so the picture does not get darker.
- White has no lines and stays as bright as it can be, because star players are white in a list and others are gray.
- Dark tones get darker and colors stronger, as on a CRT. Lines and dots are weaker there, or photos look grainy.
- It adds no curved screen and no dark corners, as they make text harder to read.

The programs for the graphics card are written once, in HLSL. `tools/assets/compile_shaders.sh` turns them into Metal,
SPIR-V and DXIL. The results are in the repository, so nobody needs a compiler for them.

## How it is controlled

**A controller works on the original's pages.** There are no pages of its own for it. The directions jump from button to
button (`src/app/navigation.nim`), and a stick moves the pointer. Keyboard and touch become the same commands, such as
"action" or "go back", so each page only has to know what can be clicked.

**`Done` never decides anything.** Many players let the days go by with Enter or Y alone. So these only press a real
`Done`. Where the game asks a question, they do nothing.

## Saved games and data

**A saved game is the whole `World`, with the names of its fields.** Later versions find the values by these names, so a
game can still be opened after fields were added, renamed or removed. The original's format could not have been used,
because it has the original's limits.

**A saved game is checked before it is played,** because people share them, and a file may be damaged or made up. It is
refused if it unpacks to more than 256 MB, has a number that its field cannot have, or leads to something that is not
there.

**Saved games of the original can be imported,** also those of CM2 95/96 and 96/97. These are first turned into the form
of 97/98, one version after the other, so that only one reader knows the rest. If a cup has begun, it goes on by the
plan that it had.

**Databases are copied into ChampyToo.** Several can stand side by side, and each new game asks for one. If a database
has mistakes that the rules cannot live with, they are mended in the copy.

**Settings are in one file,** also the place of the window. A new setting only needs a field in `Settings`.

## Speed and memory

**At least 90% of the changes of screen should take less than 2 seconds, with several leagues,** so that the player
hardly ever waits. This is measured over recorded seasons.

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

## License

ChampyToo is under the GNU General Public License, version 3 or later, because it protects the freedom of players most:
whoever passes on a changed version has to give its source. [A permission](../LICENSE-EXCEPTION.md) allows app stores,
whose terms conflict with it otherwise. All libraries go together with it. A font is only taken if its own license says
that it may be changed and passed on. X.org's Lucida is an exception: its notice allows its use, but does not name
changes. Debian and Fedora distribute it too. If that should ever be a problem, DejaVu Sans Bold and Noto Sans Medium
can write the titles instead.
