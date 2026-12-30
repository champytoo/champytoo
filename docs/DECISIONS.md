# Decisions

Why the port is made the way it is. Each entry has the reason, what was given up for it, and what would be a
reason to think again. Change an entry when the decision changes; the history of this file has the old ones.

## The original stays the measure

**Port the official v2.93, not a rewrite from memory.** The port should play like the game that people know. So the
original decides what every rule does, and each part is compared with it: the result, everything it writes to memory,
and the random numbers it draws, in order. It is the CD's version (v2.81) with the official patch of March 1998
(`cm98_upd.zip`, MD5 43f68f8f...), because that is the last one that nobody else has changed.

- Given up: speed of work. Matching random numbers one by one takes longer than writing a similar rule.
- The gain: a mistake shows up as a difference, not as a feeling that something is off.

**Run the original first, then replace it piece by piece.** A rewrite would have been unplayable until most of its 858
routines were done. Instead the original ran in an emulator from the start, and the port took over one feature after
another. The game could be played, and compared, at every step.

- Given up: a layer that translates between the original's memory and the port's data. It cost time in every simulated
  day. Since 2026-12-28 only the tests have it (`tests/host/`).

**Unicorn as the emulator, not DOSBox.** It is a library: the port can stop at any instruction, read and write memory,
take snapshots and repeat a run exactly. DOSBox would have given a whole computer to look at from outside.

**Bugs are fixed, with a way back.** The rules are matched first. A bug fix comes after that as a setting with a name,
which is on for the player and off for comparisons. `docs/FIXES.md` lists them all. Only clear bugs count (decided
2026-12-27): what the makers may have meant stays. So a game that goes on during a holiday is saved in the player's
slot, and shows no results of that person's division.

**No `CM Fan Club`** (the user, 2026-12-30). The original had a button for it in `Save Game & Options`. The club and its
website do not exist any more, so the button and its page are left out. The tests take the button out of the original
too, and compare the rest of the menu.

## Language: Nim

Decided 2026-12-27, after the port had begun in Fennel on LÖVE (the tag `fennel-version`). The aims were code that is
short and that somebody who knows football can follow, several leagues at once with hardly any waiting on small
devices, and one program for many systems.

The same rule, choosing a team, was written in each language that was tried. All chose the same teams:

| Language | One choice | |
|---|---|---|
| Rust | 17 µs | strict, but more code and more concepts between the reader and the rules |
| Go | 28 µs | plain and widely known, but wordier, and it finds fewer forgotten cases |
| Nim | 29 µs | the shortest of these, and strict; 17 µs without the checks that we keep on |
| Fennel, written for speed | 45 µs | less pleasant to read; 1,650 µs on iOS, which allows no compiling at run time |
| Fennel, as it was | 140-250 µs | |
| The original in the emulator | 900-1,400 µs | |

Nim won for rules that read almost like sentences, a compiler that points out a forgotten case, functions that touch no
files and no global data (`func`), memory that looks after itself, and small programs without a runtime to install.

- **The price: few people know it.** That may put off contributors, so the code is kept simple enough for somebody who
  has used Python, and clever features such as macros are not used.
- **The trap: hidden copies.** Data belongs to whoever holds it, which prevents many bugs, but a routine inside another
  one takes a copy of the whole game along. `tools/copies.py` finds these.

Others were considered, but not measured. C# has the largest community of those that would suit, but is heavier on small
devices. F# is as short and strict, but brings .NET along. Odin is made for games and has no hidden copies, but memory
is managed by hand, which suits graphics better than a game of lists and texts. Jai could not be had by everybody.

Think again if Nim cannot be made to run on a system that matters. The rules know nothing of windows or files, so
they could be moved to another language one by one.

## Window, input and drawing: SDL 3

It knows the buttons of nearly every controller, officially supports phones as well as computers, draws only when
something has changed, and runs without a window for tests. raylib is simpler to begin with, but is built around drawing
all the time and does not list iOS; the port needs little of what it makes simpler. LÖVE went with Fennel, as it is
made for Lua.

The port uses `nim-lang/sdl3`, which Nim's own makers look after, with the names of SDL's own documentation.

Only `src/app/` knows SDL, so it can be replaced.

It draws with SDL's "gpu" renderer where there is one, since that takes programs for the graphics card (shaders). The
first makes a picture smaller without losing light, and the second gives it the look of a CRT. Both are used by
`src/app/monitor.nim`.

**These programs are written once, in HLSL, and compiled for all systems** with `tools/compile_shaders.sh`: Metal for
Macs, SPIR-V for Vulkan, and DXIL for Windows, where SDL prefers Direct3D 12. The results are in the repository
(`src/app/shaders/`), so nobody needs a compiler for them to build the game.

## How it looks

**Always 4:3, with fonts of fixed pixels.** The pages were laid out by hand for 640x480, and the fonts are a large part
of how the game feels. The window can have any size: lines and boxes are drawn sharp at its resolution, and the fonts
keep their pixels.

**The look of a CRT comes from a program of our own.** Those of dosbox-staging were the model. Ours is made for
640x480 only. It counts light, so that lines and phosphors do not make the picture darker. The user chose from
pictures how strong all of it is, which is the look `Classic`, and wants that by default (2026-12-29). With `Custom` a
player chooses each of six effects in three strengths, where `Classic` has the glow and the highlights at `Medium`,
and the others at `Low`. The dots were first as small as the pixels of a fine screen, and the user saw no difference
even at the highest strength. They have a fixed size now, whatever the screen. The softness of the classic look is the
least that can be seen, so nothing is between it and `Off`. That the lines and dots are weaker on dark colors is no
effect of its own, as photos would only look grainy without it.

- One line shows two rows of the picture, although a real monitor drew one for each. Those were too fine to be seen on a
  screen with 4K, also when they were strong. Players know the wider ones from older games and other emulators.
- A CRT made dark tones darker and colors stronger than screens do today, so the look does too. dosbox-staging goes
  further, but then the dark parts of photos are nearly black. The darkest tones get a part of their light back, because
  their grain stood out otherwise.
- The game darkens its photos behind lists, and there the look made them grainy. So lines and dots are weaker on dark
  colors, and a dark area gets darker as a whole, with the differences between its pixels as they are in the photo.
  Mixing the pixels was tried too, but the user did not want it, as it looks very different from the original. A curve
  with less contrast in the dark made it worse.
- White stays as bright as it can be. Star players are white in a list and the others light gray, and the user missed
  the difference in a version that dimmed white to have room for lines in it. So there are no lines in white. To make
  the difference larger, a curve darkens light gray and bright colors a little. The words on gray buttons are of the
  same gray, but the user did not want those darker. So the shader looks for black beside light gray: names have black
  shadows, and words on gray buttons do not. The pages know nothing of this, as the user wanted. A halo around white
  letters was tried too, and looked wrong.
- The effects are laid over the page as it is drawn without them, so each only adds what it is for. They first began
  with the original's own pixels, and then photos were not smoothed. The user saw that at once on a Retroid Pocket
  Nova: with any effect, bright edges in photos looked blown out.
- A Steam Deck has only 5 pixels for 3 of the original's. The page is painted with 6 there and made smaller, so
  letters have slightly soft edges, but all look even. With the effects, letters were first drawn with whole pixels of
  the screen: by the shader, and then by a part of the painter that scaled each letter as a whole. Both were sharper,
  but the user found them pixelated and unevenly placed, and the scaling without effects ideal. So now it is the same
  with them. That is softer than `Low` is on a Retroid Pocket Nova, so the classic look adds no softness on such
  screens, as the user wanted. What the screen is like is only asked at the start.
- The glow gives back about as much light. When its light was taken from the letters instead, they were dull.
- Darker corners, a curved screen, stronger dots and a bluer white were left out: they make text harder to read, or
  change the colors of the game too much.
- White is that of 6700 K, although dosbox-staging takes 7800 K. The bluer white is, the less light is left of it. It
  was 7000 K first, but on the Steam Deck the user found that too blue. Reds were too strong there too. So colors now
  lose most of their light as a whole, and get only a little purer. `High` is as far as a CRT went by these rules. The
  classic look goes a quarter of the way. It was half of it until the user chose less (2026-12-30).

**Free fonts for everybody** (the user, 2026-12-28), also for players who have those of the original. The original's
have no letters for Polish, Greek or Russian, and one set of fonts is easier to look after than two. They were chosen
by how near they are to the original's. The two that write most names and tables also got the gaps between the letters
of the original's. The user found two earlier versions worse than the original: one with the gaps of the sources, and
one in which the letters had the original's widths. Both had uneven gaps.

**The controller works on the original's pages**, instead of an interface of its own: the directions jump from button to
button, and a stick moves the pointer. So there is one set of pages to make and to compare.

## How the code is arranged

**Rules, pages, running and window are apart** (`src/sim/`, `src/ui/`, `src/play/`, `src/app/`). A rule gets what it
needs, random numbers too, and returns what happened. So it can be tested alone, a match ends the same whether it is
watched or not, and nobody has to understand drawing to change a rule.

**Modules are as large as their subject** (the user, 2026-12-29). At first each small job had a module of its own, and
half of them had 70 lines or fewer. To follow one thing, a reader had to open many files. Now small jobs on the same
subject share a module, with a heading for each.

**One place owns the game** (`src/world/`). Everything reads and changes that directly, and no copies have to be kept in
step.

**The rules of a match and of the market borrow it** (2026-12-30). They get the whole game and give it back, which costs
nothing. If all of them shared one game by reference, there would be nothing to give back, but a rule could then change
what nobody has handed to it. `world.game` could also be a routine that complains while the game is lent. That was
tried, and its name got in the way of the templates called `game` in many modules. So only the routines that lend the
game check that, and a few others that would do harm: those that save it or bring in guests.

**A page changes nothing** (the user, 2026-12-30), so a question gets the same answer however often it is asked. In the
original a player who kept quiet about his price got unhappier with each question. Now this happens on his own day, and
twice, because the original asks him twice there. The questions of other clubs came on top of that, about one or two a
day. It hardly matters for the balance, as it is one player in 2,500 at a time. We played three seasons for each of
seven games with the leagues of England, or of Italy, Spain and Germany. The average morale was 11.60 before and 11.71
now in England, and 11.23 and 11.25 in the others. The number of transfers changed by less than 1%.

**The port has a saved game of its own.** The original's format is a picture of its memory, with its limits. In the
port's, values have names, so a save can still be opened after fields were added, renamed or removed. A list has their
former names, and a test tells whoever forgets it (`docs/CONTRIBUTING.md`). The format has a version too, but only so
that a game from a later format is refused in plain words. The program does not treat any version in its own way: a
field that gets another meaning gets another name, which says more than a number.

**A saved game is checked before it is played** (2026-12-30). People share saved games, so a file may be damaged or made
up. It is refused if it nests too deep, needs more than 2 GB of memory, is larger than 256 MB unpacked, has a number
that its field cannot have, or leads to something that is not there. The largest game takes a twelfth longer to open
because of that. Somebody can still make up a game with values that make no sense for a rule, and it ends with an error
while it is played. To find all of those, each rule would have to be written down twice, and a mistake in that could
lock out honest games. zippy knows no limit, so `sealed_files.nim` includes its routine for unpacking with one. A
routine of our own would be longer.

**All settings are in one file** (2026-12-30), also the place of the window. Before the first release there was a file for
each kind, and each of them needed a constant, a field and some lines in three routines. A new setting only needs a
field in `Settings` now. The old files are still read when there is no new one.

**The game options are a menu with a page for each part of the program** (2026-12-30). They were on one page with two
columns, which was full, and the user also wanted pages about the controls and the imported data. Fewer things on a page
have room for larger letters, and those who use the directions get to each of them with a few steps.

**Saves of the original can be imported** (decided 2026-12-27), so that nobody has to leave a career behind: those of
both its programs, for computers with 16 and with 8 MB. The port only reads these formats.

Those of CM2 96/97 can be too. They are first turned into the form of 97/98, so that all that follows is the same for
both. Three cups and the World Cup have other rounds in 97/98. A cup that has begun goes on by its old plan
(`src/sim/competitions/former_cups.nim`), as its clubs, draws and days would not fit the new one.

Those of CM2 95/96 can be too (decided 2026-12-29). They are first turned into the form of 96/97, which has only a few
bytes more, and then go the same way. What 95/96 did not know gets the simplest value: a country is as developed as in a
database for 1995/96, contracts lack the clause that was new in 96/97, and competitions have no photos of their own. The
rule for foreigners is on, as in a new game of 97/98, and each competition keeps the number that it had. Two
competitions are not in 97/98 and end when the game is imported, instead of getting rules that only one season would
need.

**Checks for ranges and overflow stay on**, also in the finished game. In the test above that is 29 µs instead
of 17, and it turns a silent wrong number into an error that says where it happened.

**The compiler is as strict as helps the code.** `strictDefs` is on. `strictCaseObjects` was tried and is not: it lets
a field of one kind of object be read only within a `case` of the same routine, so each routine for one kind of drawing
or event would need a `case` whose other branch raises an error. Reading a wrong field raises one anyway, in every
build. `AnyEnumConv` is on: no number becomes a named value without a word for what happens. `src/sim/lists.nim` says
which there are.

**Reports of problems are our own, and nothing is sent.** A player gets a small file, and decides who sees it. A service
that collects crashes would need a server, an account and everybody's trust. Libraries such as Breakpad write a picture
of the memory, which can have names in it, and which only special tools can read. Our file is a text of eight lines
that a player can check. The reasons for how it is made:

- **The system still ends the program in its own way** after a crash. So a debugger, a core dump and the system's own
  report work as before.
- **The game tells of it at the next start.** At the moment of a crash no code of the game can be relied on, and the
  Steam Deck shows no message box while it is a console. If there is still a window, a box says the same at once.
- **The autosave comes along** in one `.zip` file with the report. From an address alone, few errors can be found; from
  the day before, most can be repeated. It is copied at the next start, because the game soon writes a new one.
- **Places are numbers, not names.** The names are in the program that the player has. To look them up while the game
  runs would make it slower, or need code that has to work in the middle of a crash.

## Speed

**At least 90% of the changes of screen take less than 2 seconds, with several leagues.** Otherwise the days go by too
slowly to keep the player in the game. It is measured in processor time over recorded seasons, not on a feeling.

## Memory

**What a world has thousands of is kept as bytes.** With all leagues and all players, the program once took 2.1 GB after
ten seasons, and now it takes a quarter of a GB. Most of that were the reports of matches, 13 KB for each, although
hardly anybody looks at one again. They are kept as the bytes that a saved game has of them, which are a sixth as many
(`StoredRow` in `src/io/stored_values.nim`). Players and clubs stay plain objects, as the rules look at them all the
time.

**The autosave has a copy in the form of a file**, instead of a second world. It takes 20 MB in the largest game. The
reports are not in it a second time, because nobody changes their bytes. To make the copy takes no longer than to copy
the world did: 45 ms in the largest game.

**A thread of its own packs and writes the files**, from such a copy, while the game goes on. In the largest game that
takes a fifth of a second, for which the game would stand still otherwise. There is one thread, which writes one file at
a time. So the autosave can say which saved game it belongs to, and the end of the program has only one thing to wait
for.

**Nim's own allocator stays**, although it never gives memory back to the system. The system's own (`-d:useMalloc`) took
more memory, and a third more time. So it matters how much is needed at once, and not only what is left in the end. That
is why files are packed in parts, and why a page never copies the whole game.

**It will hardly get much less.** Of the 250 MB in the largest game, the world itself has 100, and the two copies for
files have 20 each. The thread that writes needs 25 for a moment. The rest is between them, where the allocator finds no
use for it. The window comes on top of that with 90 MB, most of it for sharp pictures of the whole screen. A game with
only the leagues of England takes 120 MB after six seasons.

## Libraries

**Small code of our own, unless the task has nothing to do with football and somebody else does it clearly better.**
Every library is one more thing to install that can break. `tools/setup.sh` fetches one exact version of each, so that
nothing changes by itself. These are used:

- **SDL**, through `nim-lang/sdl3`: see above.
- **zippy** (`guzba/zippy`) packs saved games: a fifth smaller than with our own code, in half the time.
- **Ogg and Vorbis** (`xiph/ogg`, `xiph/vorbis`) pack the voices of older versions when they are imported, in an eighth
  of their size. The lowest quality is enough: the user heard no difference between six of them (2026-12-29). Our own
  code for IMA ADPCM made larger files, and added some noise. They are plain C, and `src/io/ogg_files.nim` compiles them
  into the program.

## Name and license

**ChampyToo**, in names of files and packages `champytoo` (the user, 2026-12-28). The pages of the game say what the
original's say.

**The GNU General Public License, version 3 or later** (the user, 2026-12-28), as what protects the freedom of players
most: whoever passes on a changed version has to give its source. With a permission for app stores, whose terms conflict
with it: every author has to agree to that, so it was added while there was one. SDL (zlib), zippy and Nim's `sdl3`
(both MIT), Ogg and Vorbis (BSD) go together with it. Unicorn is under the GPL too, version 2, and only used by tests,
which nobody distributes.

**Nothing of the original's files goes along with the game** (the user, 2026-12-28): whoever plays has a copy. Others
may play with another database, and then ChampyToo has a photo and comments of its own (`assets/`). The original's
fonts are no choice: they belong to Microsoft and others. A font is only taken if its own license says that it may be
changed and passed on. X.org's Lucida is the one exception, as it is nearly the font of the original's titles. Its
notice lets people "use this code in individual and commercial software" and says nothing about changing it or passing
it on, except that a changed font must not have its name. Debian and Fedora both distribute it, though some in Debian
have called it not free. The user took it because it is good enough for Debian (2026-12-28). If that should ever be a
problem, DejaVu Sans Bold and Noto Sans Medium can write the titles, as they did before.

**What the player has is copied into ChampyToo** (the user, 2026-12-29): databases, photos, the commentary text and
sounds. Before, ChampyToo remembered a folder and read the files there. Now several databases can stand side by side,
and each new game asks for one. Mistakes that the original's rules cannot live with are mended in the copy, and the
player is told which clubs have moved (`game_library.nim`, `team_intake.nim`).

## Order of work

**The Mac first, other systems when the game is complete.** Every change would otherwise have to be tried on all. Since
2026-12-28 there are packages for Windows and Linux too, and since 2026-12-29 one for Android. iOS allows no emulator
that writes code while it runs, which is one more reason for the port to stand alone.

## Packages for players

**One program with everything in it**, for each system. SDL is built from its source and becomes a part of the program,
so nothing can be missing or have the wrong version. On Linux SDL still finds the system's own libraries for windows
and sound when it starts. If the system's SDL should ever be needed, `SDL3_DYNAMIC_API` can name it.

**AppImage for Linux, built on Debian 11.** It is one file for all distributions. Valve's `steamrt/sniper/sdk` was the
plan, but that container only exists for x86-64. Debian 11 has the same C library as it, for both kinds of processor.
`zig cc` was tried earlier and gave a faulty program for Intel processors.

**The program for Windows is compiled on Linux**, by `llvm-mingw`. So each computer with Docker can make it, and nobody
has to keep one with Windows.

**Android without Gradle or Android Studio.** There is one Java file of our own beside those of SDL, so the compilers
and packers of Google's tools do everything in `android_build.sh`. It is for devices with a controller. The program asks
to see all files of the player, as the folders of the original can be anywhere and Android's own picker would need a
second way to read files. Google's store would not allow that, but the package is not made for it.

**A package is tried by starting it.** `tools/packages/try.sh` needs no option of the program for that: if it still runs
after ten seconds, has made its folder and has written no report, it could open a window and show the first menu. The
folder is made after the window is open. Nobody sees whether the page looks right, so a person still has to play.

**What is new stands in `docs/CHANGES.md` only.** The format for programs on Linux has a place for it too, but no way to
link to other documents, and few would find it there. So that file only has the address of the release.

**The same rules on each system.** Compilers may round differently when they join a multiplication and an addition, so
`config.nims` forbids that. Of the functions for broken numbers the rules only use the square root and rounding.
`tests/tinventedseason.nim` replays seasons that were recorded from the original, and has to pass on each system.