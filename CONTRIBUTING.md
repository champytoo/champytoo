# Contributing

You should be able to follow this code if you know football and have programmed a little. If a part is hard to follow,
that is worth an issue of its own.

## Where things are

| Folder | |
|---|---|
| `src/sim/` | the rules: who is banned, what a player is worth, how a match goes |
| `src/ui/` | what is on each page, as a list of texts, boxes and buttons |
| `src/mode/` | what happens page after page, and day after day |
| `src/world/` | the whole state of a game, and saving it |
| `src/offices/` | connects those: gives rules and pages what they need of the world |
| `src/app/` | the window, mouse, keyboard and controller |
| `src/io/`, `src/original_saves/` | the files of the original |
| `assets/` | fonts, a photo and comments, for when the original's are missing; see `docs/ASSETS.md` |
| `tests/` | tests; `tests/host/` runs the original beside the port, `tests/invented/` writes an invented game |

A rule never draws, and a page never decides. Rules are `func`s: they cannot change anything but what they are given,
and random numbers are given to them too. So a match ends the same whether somebody watches it or not.

## One rule, from the card to the page

A player gets his 21st disciplinary point in November. He misses three matches, but not at once: the ban begins two
weeks later. Where is that?

1. **How many matches?** `missedForPoints` in `src/sim/season_counts.nim`:

   ```nim
   if reaches(21): (if isBefore(12, season): 3 elif isBefore(3): 2 elif isBefore(5): 1 else: 0)
   ```

   Three before December, then fewer, the later in the season.
2. **From when?** `ban` in `src/sim/bans.nim` adds the matches, and lets a ban at home begin after `daysOfGrace`, 14
   days. The same module says whether somebody is banned today: `notBanned`, `bannedLater` or `bannedNow`.
3. **Who asks?** `obstacles.nim` when a team is picked, `fouls.nim` when a player thinks of his next tackle, and
   others: search for `.state(`.
4. **What does his manager hear?** `src/sim/ban_reports.nim` decides that there is news, and on which day.
   `src/ui/report_texts.nim` has the words.
5. **What is on his page?** `describeBan` in `src/ui/player_facts.nim`: "Suspended for three matches starting ...".
6. **What tests it?** `tests/tbans.nim` tests this rule alone.

Try it. Let a ban begin after seven days, in `bans.nim`, and run two tests:

```sh
tools/bin/nim c -r tests/tbans.nim
tools/bin/nim c -r tests/tinventedseason.nim
```

The first one fails at the line about two weeks. The second plays a whole season and compares each day with what the
original did. It names the day and the value:

```
1997-08-09: 1 kinds of values differ: .game.players.items[].bans.domesticBan.start.day
```

So you can change code without fear: if a rule is no longer the original's, you hear of it.

## What is welcome

- **A rule that differs from the original** is a bug of the port. Say what you did and what happened; a saved game
  helps.
- **A bug of the original** is fixed if it is clearly one. What may have been meant stays, however odd. The old way
  stays available as a setting (`src/sim/bugs.nim`), since the comparison with the original needs it, and
  `docs/DIFFERENCES.md` gets an entry.
- **Something new** is best discussed first. `docs/PLAN.md` lists what is wanted.

Nothing in this repository may come from the game's own files: no databases, pictures, fonts or saved games. The same
goes for the work of other people, such as community patches, unless they contribute it themselves.

What you contribute stays yours, and comes under the license of the project: the GNU General Public License, version 3
or any later version, with the permission in `LICENSE-EXCEPTION.md`.

## Before you send it

```sh
sh tools/check.sh
```

Without a copy of the game it runs the tests that need none, in about a minute, and GitHub does the same for each pull
request. With a copy it runs them all.

It also looks at style: names, unused code, lines over 100 letters, routines over 40 lines. `AGENTS.md` has all the
conventions, for people and for programs that write code. The most important ones:

- Name things in whole words, for what a player sees.
- Each module begins with a comment on its one job, and comments say why, not what.
- The commit's title says what changed for the player or the code; its body says why, and what was checked.
