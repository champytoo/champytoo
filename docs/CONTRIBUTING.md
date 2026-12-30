# Contributing

Welcome! You should be able to follow this code if you know football and have programmed a little. You do not have to
know Nim: it reads much like Python, and this project uses little of it. You do not have to own the original either. If
a part is hard to follow, that is worth an issue of its own.

Please be friendly and patient with each other. We talk about the game and the code, and not about what somebody is
like. If somebody insults others or does not leave them alone, the maintainers may remove what they wrote, and keep them
out.

The first half of this page leads you from a clone to a change of your own. The second half, from "Guidelines" on, is
for looking things up.

## What you need

- A Mac with one of Apple's own processors, and [Homebrew](https://brew.sh). Or Linux, with GCC and SDL 3.4 or newer:
  instead of `brew install ...` below, type `sudo apt install gcc libsdl3-dev pkg-config` on Ubuntu 26.04.
- Git and Python 3.
- You only need your own copy of the original if you want to compare something with it. [ORIGINAL.md](ORIGINAL.md) is
  about that.

## From a clone to a running game

```sh
git clone https://github.com/champytoo/champytoo.git
cd champytoo
brew install sdl3 pkg-config         # the window, and what finds it
sh tools/setup.sh                    # the Nim compiler and two libraries
```

The setup puts everything into `work/`, and nothing anywhere else. When you build something, it goes there too. The
setup may say "without unicorn: no test can run the original". That is fine.

Run a first test. It takes some seconds:

```sh
tools/bin/nim c -r tests/tbans.nim
```

It lists four things about bans, each with `[OK]`. Now make an invented game, with made-up clubs and people, and play
it. The game takes up to a minute to compile the first time:

```sh
tools/bin/nim c -r tests/invent.nim work/invented
CM9798=work/invented tools/bin/nim c -r src/champytoo.nim
```

`CM9798` names the folder of the game to play. Without it, the program looks for your copy of the original.

## Where things are

| Folder | |
|---|---|
| `src/sim/` | the rules: who is banned, what a player is worth, how a match goes |
| `src/ui/` | what is on each page, as a list of texts, boxes and buttons |
| `src/world/` | the whole state of a game, and saving it |
| `src/play/` | what happens in a game, day after day and page after page; it connects the three above |
| `src/app/` | the window, mouse, keyboard and controller; only this folder calls SDL |
| `src/io/`, `src/original_saves/` | the files of the original, and its saved games |
| `assets/` | the fonts, the icon, and a photo and comments for when others are missing; see [ASSETS.md](ASSETS.md) |
| `tests/` | tests, and in `helpers/` what they share; `host/` runs the original, `invented/` writes an invented game |
| `tests/saves/` | saved games of earlier versions, and all names that saved games have |
| `tools/` | the setup, the checks, and what looks into the original |
| `tools/packages/` | what makes the packages for players; see [RELEASING.md](RELEASING.md) |
| `.github/` | what GitHub does for a change and for a release, and the forms for issues |
| `work/` | all that is built or downloaded; it can be made again and is never committed |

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

A rule never draws, and a page never decides. Rules are `func`s: they cannot change anything but what they are given,
and random numbers are given to them too. So a match ends the same whether somebody watches it or not.

## From the screen to the code

You see something in the game and want to know where it comes from.

1. **Search for its text.** `git grep -n 'Suspended for' src` leads to `src/ui/player.nim`. Many texts are put
   together from pieces, so search for a part without names and numbers.
2. **Or look for the page by its name.** `src/ui/squad.nim` says what is on the page of a squad, and
   `src/play/teams/squad.nim` what a click there does. Many pages have such a pair.
3. **Go on to the rule.** The page gets its values from somewhere. Follow their names into `src/sim/`.
4. **Find its tests.** `git grep -l bans tests` names those that have to do with bans.

## One rule, from the card to the page

A player gets his 21st disciplinary point in November. He misses three matches, but not at once: the ban begins two
weeks later. Where is that?

1. **How many matches?** `missedForPoints` in `src/sim/matches/season_counts.nim`:

   ```nim
   if reaches(21): (if isBefore(12, season): 3 elif isBefore(3): 2 elif isBefore(5): 1 else: 0)
   ```

   He misses three matches if it happens before December. Later in the season he misses fewer.
2. **From when?** `ban` in `src/sim/players/bans.nim` adds the matches, and lets a ban at home begin after
   `daysOfGrace`, which is 14 days. The same module says whether somebody is banned today: `notBanned`, `bannedLater` or
   `bannedNow`.
3. **Who asks?** `team_sheets.nim` asks when a team is picked, and `fouls.nim` asks when a player thinks of his next
   tackle. Both use `banIn` in `src/sim/matches/permits.nim`. Search for `banIn` and `.state(` to find the others.
4. **What does his manager hear?** `src/sim/players/player_days.nim` decides that there is news, and on which day.
   `src/ui/player_news.nim` has the words.
5. **What is on his page?** `describeBan` in `src/ui/player.nim`: "Suspended for three matches starting ...".
6. **What tests it?** `tests/tbans.nim` tests this rule alone.

Try it. Let a ban begin after seven days: change `daysOfGrace` in `bans.nim`, and run two tests.

```sh
tools/bin/nim c -r tests/tbans.nim
tools/bin/nim c -r tests/tinventedseason.nim
```

The first one fails at the line about two weeks. The second plays a whole season and compares each day with what the
original did. It names the day and the value:

```
1997-08-09: 1 kinds of values differ: .game.players.items[].bans.domesticBan.start.day
```

So if a rule is no longer the original's, a test often tells you at once. It does not see everything: a season only
shows what happens in it. The tests that need a copy of the original compare much more, and
[somebody runs them](#how-a-change-gets-its-full-check) before your change comes in.

## How a game runs

The rules and the pages do nothing by themselves. `src/play/` calls them, when it is their turn:

| In `src/play/` | |
|---|---|
| `whole_game.nim` | the game from its start to its end, and what puts all parts together |
| `days/` | the days of a year, and what they bring for clubs, players and managers |
| `matches/` | the calendar, and the matches of a day with what the player sees of them |
| `competitions/`, `countries/` | leagues and cups; the teams of countries, their tournaments and squads |
| `transfers/` | bids, contracts, and the search for players |
| `teams/`, `managers/` | the pages of teams, players and clubs; managers and their jobs |
| `menus/` | the main menu and what it leads to, new games and saved ones |

**A day has steps.** `DayStep` in `src/sim/football_year.nim` lists them: draws are made, clubs look for players, the
main menu opens, matches are played. `playSteps` in `whole_game.nim` does one step after the other until the player
quits. Then all parts of the game are put together anew, and the first menu opens again. `perform` in
`days/football_year.nim` says who does each of the steps. For `matchesArePlayed` it calls `playDay` in
`matches/match_day.nim`.

**A page is a loop.** A routine shows the page, waits for a click, does what was clicked, and shows the page again. When
the player clicks "Done", the routine returns to whoever has called it. While a page is open, its step is not over, and
the day waits. A page can ask the rules anything, but only a decision of the player may change the game. A test in
`tests/tinventedgame.nim` looks at all kinds of pages, and compares the world before and after.

**One part reaches another through a door.** `Doors` in `doors.nim` has a routine for each thing that other parts may
want, such as `openSquad` or `payPrize`. The part that calls it does not know who does it.

**The rules borrow the game.** All clubs, players and competitions are in `world.game`. The rules of a match and those
of the market need them inside of their own `Contest` or `Market`, and to copy them would take long. So the world lends
its game: `withContest`, `withMarket` and `onMarket` move it there, and move it back when their block ends. Within the
block use `contest.game` or `market.game`, because `world.game` is empty. If something in the middle needs the world,
such as a page, put it into `share` or `offMarket`, which give the game back for as long as that takes. `lendGame` and
`takeBackGame` in `src/world/bookkeeping.nim` do the moving. They stop with a message if somebody borrows the game
twice. If you see `index 812 not in 0 .. -1` instead, somebody has looked into `world.game` while it was lent.

Here is one click from its beginning to its end. You are on the page of Arsenal's squad and click "General Info":

1. `showSquad` in `teams/squad.nim` has shown the page. `squadPage` in `src/ui/squad.nim` has said what is on it, also
   that there is a button with the number `generalButton`.
2. `showSquad` waits in `waitForClick`, which returns that number. It gives the button to `follow`.
3. `follow` has a line for each button. The one for yours is `doors.openClubInfo(team)`.
4. `connectClubs` in `whole_game.nim` has put a routine behind this door when the game began. It calls `showClubInfo` in
   `teams/opened_pages.nim`.
5. `showClubInfo` reads the history of the club from the world. It shows its own page, and waits for clicks on that.
6. You click "Done". `showClubInfo` returns, then `follow` returns, and `showSquad` shows the squad again.

If you want a new button on that page, you need three things: a name in `SquadButton`, a place for it in `squadPage`,
and a line in `follow`. The compiler reminds you of the last one.

**If the program fails, it leaves a report** (`src/app/problems.nim`), also when the system ends it at once
(`src/app/crashes.nim`). An exception is enough for that: do not catch one only to tell the player. If you start a new
thread, call `coverThread()` at its beginning. Otherwise there is no report when its stack is full.

## Make a change

1. Look at [what is welcome](#what-is-welcome).
2. Write the change, and a test that fails if the change is missing.
3. Run that test and `tests/tinventedseason.nim`, as above.
4. Play the part of the game that you changed.
5. Run all checks with `sh tools/check.sh`. Without a copy of the original it runs the tests that need none, and looks
   at the style. With a copy it runs them all.
6. Open a pull request. GitHub runs the tests that need no original again, on Linux and on a Mac.

The title of a commit says what changed for the player or the code. Its body says why, what was checked, and what is
still missing or untested. Make one commit for each thing that you change, with its tests and documents, and put later
repairs of your own change into the same commit.

### How a change gets its full check

About half of the files with tests compare the port with the original, or play its database. They need a copy of it, and
GitHub has none. There these tests are only compiled, and the others run.

**If you send a change,** you need no copy. Say in the pull request whether you had one. A maintainer runs the other
tests, and tells you if one fails, with what is different. If you cannot see why, ask: whoever has the original can look
up what it does there.

**If you look after the project,** read all of the change before you run it, because its code then runs on your
computer. Look most closely at `tools/`, at `config.nims`, at what is run while the compiler works (`staticExec`,
`gorge`), and at everything that is downloaded. Then get the change and run all checks, with your copy in
`cm9798-official/`:

```sh
gh pr checkout 12                    # the number of the pull request
sh tools/check.sh
```

The end of the output names what was skipped. If the change is about `src/app/`, also start the game. If it is about
`tools/packages/`, make the packages: push the change to a branch of this repository, and on GitHub choose Actions,
"Release", "Run workflow" and that branch.

## What is welcome

- **A rule that differs from the original** is a bug of the port. Say what you did and what happened; a saved game
  helps.
- **A bug of the original** is fixed if it is clearly one. If the makers may have meant something, it stays, even if it
  is odd. The next section says how to fix a bug.
- **If the mouse or typing works in an odd way,** change it to what people expect today. This needs no setting.
- **Something new** is best discussed first. [PLAN.md](PLAN.md) lists what is wanted, and [DECISIONS.md](DECISIONS.md)
  has the reasons for how things are.

The program has to start without a copy of the original. If a file may be missing, add a stand-in for it in
`src/io/game_files.nim`. `tests/tgamefiles.nim` plays without such files.

Nothing in this repository may come from the game's own files: no databases, pictures, fonts or saved games. The same
goes for the work of other people, such as community patches, unless they contribute it themselves.

What you contribute stays yours, and comes under the license of the project: the GNU General Public License, version 3
or any later version, with the [permission for app stores](../LICENSE-EXCEPTION.md).

### Add a league

A league of another country touches many places, but the compiler or a test names most of them:

1. Add the country to `Country` in `src/sim/games.nim`. Then the compiler asks for its line in every table that has one
   for each country, and in the lists that end with `.complete`.
2. Add its divisions and cups to `FamousCompetition` in `src/sim/competitions/famous_competitions.nim`. Describe them
   in `official_competitions.nim`, `competition_ranks.nim` and `src/world/landmarks.nim`.
3. Give each division a plan in `league_plans.nim`: when it begins and ends, and who goes up or down. The compiler stops
   if one is missing.
4. Plan its cups in `domestic_cups.nim`, and its places in Europe in `src/play/competitions/entrants.nim`.
5. Put its competitions into `dailyOrder` in `competition_ranks.nim`, and give `src/ui/competition_menus.nim` a button.
6. Clubs, players and the fixtures of its cups come from the database, which must have them.

The rest of the rules asks `game.leagues[country]` and needs no change. Play a season with `tests/tnolimits.nim`, which
has all leagues at once.

### Fixing a bug of the original

Match the original first, then add the fix as a setting with a name in `src/sim/bugs.nim`. The fix is on for the player.
It is off when a test compares the port with the original, because the test would find a difference otherwise.

[FIXES.md](FIXES.md) gets a short entry for every fix, also if it only changes how a page looks. The entry says what the
player sees now, what the original did, why it changed, and the setting that brings the bug back, if there is one. Dots
in front of it show how much the bug mattered. What they mean is at the top of that page, and so is the number of fixes:
raise it by one.

When you add a key or an option, describe it in [PLAYING.md](PLAYING.md). A key also belongs on the page `Controls`
(`src/ui/input_help.nim`), and an option into the lists in `src/ui/game_options.nim`. If its page has no room for it,
the page says so with an error, and then the option needs another page.

## Guidelines

The code should be easy to follow for somebody who knows football and a little programming. The rules below serve that,
or prevent mistakes that really happened. The compiler and `tools/check.sh` find many of them for you, so there is no
need to learn them by heart.

### Names and modules

- Name things for what the player sees, in whole words.
- Follow Nim's own style guide (NEP 1): `PascalCase` types, `camelCase` for the rest, two spaces, lines of at most 100.
  `config.nims` makes the compiler refuse other spellings and unused imports, and `python3 tools/format.py` formats
  what you have written.
- Each module has one job. Every module starts with a `##` comment on its job, and every exported routine has one on
  what it does, unless its name says it all. Other comments say why, not what.
- Keep together what is read together. A helper that only one module uses belongs into that module, and small rules on
  the same subject belong into one. A module with several parts has a heading for each of them, `# --- Name ---`, with
  what the part is about. Most modules have 100 to 350 lines. Make a new one for a new subject, and not only because an
  old one gets long.
- Record a fact once, in the module or tool that uses it.
- Routines have at most 40 lines, modules at most 500. `tools/lengths.py` names longer ones. A plain list may be an
  exception there, with its reason.
- `tools/unused.py` names exported routines that nobody uses, and with `--tests` those that only tests use.

### Data

- The code is written fresh, not translated. The original decides what happens; the port chooses its own modules, data
  and names.
- Use plain objects with named fields, and enums instead of small numbers.
- `object` is for data. `ref object` is only for the few things with an identity, such as the computer and its memory.
- Use `Option` instead of a special number for "none".
- If a world has thousands of something, and somebody looks at it only now and then, keep it as `Stored` or in a
  `StoredRow` (`src/io/stored_values.nim`), as the reports of matches are. These hold the bytes that a saved game has of
  it, which take a sixth of the room.
- Do not write `Color(number)`, because it says nothing about what happens. Use `after`, `turned`, `numbered` and
  `random.pick`, `clicked` for a button, and `meaning` for a number in a file.
- Range, index and overflow checks stay on in every build.

### Saved games

A saved game is the whole `World` with the names of its fields and of the values of its enums, and so are the title of a
save and the autosave (`src/io/stored_values.nim`). Every later version finds the values by these names, so whoever
changes one of them has to think of the games that players have saved. `tests/toldersaves.nim` tells you if you forget.

- **To add a field,** just add it. In older games it is as if nobody had ever set it: 0, `false` or empty. If the rules
  have to tell that from a real 0, make it an `Option`. Then write its name into `tests/saves/names.txt` with
  `tools/bin/nim c -r tests/keep_saves.nim`.
- **To rename a field or a value of an enum,** put the former and the present name into `formerNames` in
  `stored_values.nim`, and run the same command. The former names stay in both places for good.
- **To remove a field,** delete its lines in `names.txt`. The program passes over it in older games. Do not remove a
  value of an enum that a game may have: such a game could not be read any more. Let its name lead to another value.
- **If a field gets another meaning or another type,** such as a wage for a month, or `Option[int]` instead of `int`,
  give it another name too. It is a new field then, and the old one is gone. If the old value matters, keep the old
  field as well, and turn it into the new one in `readSavedGame` (`src/world/game_store.nim`).
- `src/world/soundness.nim` looks through each game that is opened. If you add a number that says where something is in
  a list, check there that it leads somewhere.

`tests/saves/` has a saved game of the invented game from each release, which the test opens and plays on.

### Routines

- Use `func` if a routine only computes, and `proc` if it does something. Rules in `src/sim/` are `func`s, and what they
  need is passed in.
- Prefer `let` to `var`.
- Write `case` over an enum without `else`. When somebody adds a value, the compiler then finds what is missing.
- Every way through a routine sets its result: an expression with both sides, or the empty value right before the loop
  that fills it.
- Raise exceptions for what should not happen. Return an `Option` or a `bool` for what may happen.
- Use templates only where a routine cannot do it, and do not use macros.
- Do not use pointers or `cast` outside of `tests/host/`, `src/original_saves/`, `src/io/` and `src/app/`.

### Copies

Nim copies data where other languages share it. That prevents many mistakes, but a copy of the whole game takes time.
`tools/copies.py` and `tools/lent.py` find the following cases. If one of them names your code, this is what to do.

- **Do not copy the whole game.** If a routine within another routine uses the game, it takes a copy along each time.
  Make the inner one a template, or give it only what it needs. If a page is about players who are made up for a match,
  use `withTeam` or `withPlayer` of `src/world/guests.nim`: they are in the list of players for that moment.
- **Do not copy a player or a club only to read it,** in `src/sim/` and `src/world/`. `let player = game.players[id]`
  makes a copy, even with `{.cursor.}`. `for id, player in` a plain `seq` makes one too. Write
  `template player: untyped = game.players[id]` instead. A copy is right if you change it, or if it has to stay as it
  was. Then `tools/copies.py` wants the reason.
- **A routine only borrows what you give it.** Some routines can change the world before they end, for example a page
  that leads to others. Then there can suddenly be other text where a name was. Let such a routine take texts, lists and
  objects as `sink`, or name them with `let` before the call.

### Texts

The code says everything in English, and marks it so that it can be translated (`src/ui/languages.nim`):

```nim
page.addDone tr"Done"
tr("{name} has been told to stay at {club}.", name = player.fullName, club = club.englishShortName)
trCount(matches, "{count} match", "{count} matches")
const title = english"Overall Performance"   # and later: title.tr
player.injury.trName                         # what a value of an enum is called
```

- Say whole sentences. Other languages have another order of words, and other endings: `"has " & verb & " as manager"`
  cannot be translated. Write a sentence for each case instead. Two whole sentences can follow each other.
- Give names to what is put in. A translator sees only the sentence, so `{club}` says more than `{other}`.
- If the same English word means two things, add a `context`: `tr("May", context = "a month")`.
- Do not take a text apart or compare it. Decide on what has happened, not on how it is said.
- What the original says stays word for word, as tests compare the pages with it. Its slips are in `docs/FIXES.md`.
- `python3 tools/unmarked.py` names texts that are not marked, and the full check runs it too. It does not see where the
  name of an enum is shown without `trName`. What is no text for players goes into its list `ALLOWED`.

### Translations

A translation is a `.po` file, for which there are programs such as [Poedit](https://poedit.net). You need no
knowledge of Nim. This writes the list of all texts, from which Poedit makes a file for your language:

```sh
tools/bin/nim c -r tools/texts.nim > work/champytoo.pot
```

Start the game with `--translation=FILE` to see your work. A text that you have not translated yet is shown in English.
`docs/ASSETS.md` says which languages the fonts can write. Many pages have little room. Where a translated text is too
long, its letters get smaller, and only if that is not enough it loses its end. So look at the pages often. To see where
longer words do not fit before there is a translation, make up a language:

```sh
tools/bin/nim c -r tools/texts.nim longer > work/longer.po
work/bin/champytoo --translation=work/longer.po
```

The comments on a match are in the list too. The original's are only in English, so a translated game says those of
`assets/match_comments.txt` instead. `{1}` and `{2}` are names, and they can change places. At `|` the comment stops for
a moment before it goes on. Keep as many parts as the English comment has, because the part with the goal blinks.

### Tests

- Tests are `tests/t*.nim`, one file for each subject. What several of them need is in `tests/helpers/`. They use
  `suites.nim` from there, which is `std/unittest` with a choice of suites. Write a suite's name as plain text at the
  start of a line, because `tools/check.sh` looks for it.
- If you test what the port alone does, prefer a test that needs nothing of the original. It has the line
  `## Needs nothing of the original.` in its first comment, which counts for the whole file. The checks run these tests
  without the game and the emulator, on GitHub too. `tests/helpers/invented_worlds.nim` has files for them, and makes a
  world to begin with: a new game, one that persons play, or one on a later day.
- When a test shows a page on which two buttons have the same number, it stops with an error, because only the last one
  could be clicked. If you want a button in two places, give each a number of its own, and do the same for both.
- When you change `tests/invented/`, you have to record again what the original does in that game, and you need the
  original for that. `tests/tinventedseason.nim` and `tests/rules_beside.nim` tell how. Never commit the folder where
  the original's program plays it.
- [ORIGINAL.md](ORIGINAL.md) is about tests that compare with the original.

### Tools

Write a new tool only when an existing one cannot answer the question.

## Commands

```sh
tools/bin/nim c -r src/champytoo.nim                 # play
tools/bin/nim c -r tests/tbans.nim                   # one test
tools/bin/nim c -r tests/invent.nim work/invented    # an invented game: CM9798=work/invented plays it
tools/bin/nim c -r tests/keep_saves.nim              # after a new or renamed field in saved games
sh tools/check.sh                                    # every check, two to three minutes with the original
python3 tools/format.py                              # format all files as the check wants them
python3 tools/lengths.py                             # routines and modules that are too long
python3 tools/copies.py                              # after a check: what copies the whole game, and what to do
python3 tools/lent.py                                # after a check: what may be gone before it is used
python3 tools/unused.py                              # after a check: what nobody uses
python3 tools/read_report.py REPORT PROGRAM          # what a player has sent, see RELEASING.md
sh tools/compile_shaders.sh                          # after a change in src/app/shaders/*.hlsl; needs Docker
```

`copies.py`, `lent.py` and `unused.py` look at what `tools/check.sh` compiled with a copy of the original. Without one,
write `python3 tools/copies.py free_tests`, and the same for `lent.py`. `unused.py` needs the original's tests.

The commands for the original are in [ORIGINAL.md](ORIGINAL.md#commands).
