# Plan

ChampyToo is Championship Manager 97/98 for the computers of today, with a controller, faster, and without the bugs of
the original. Keep this file short: it says what comes next, what is wanted, and what was left as it is.
[DECISIONS.md](DECISIONS.md) says why things are made the way they are.

## Where it stands

The game is complete. Every rule, page and piece of news of the original is there, except for printing. It plays without
the original's program, and also without its files, then with another database. Saved games of the original, and of CM2
96/97 and 95/96, can be imported. Recorded seasons of the original show that the port still does the same
(`tests/trecordings.nim`).

The tag `with-original` is the last version that could still run the original's own program in the window, and
`fennel-version` is the last one in Fennel.

## Next

The first release is 0.9. An audit on 2026-12-30 looked for what stands in its way, and the user wants all of this
done. The order is that of the list, but parts that touch different files can go on at the same time.

**Crashes.** A player gets a report they can send, whatever happens:

- also when the program dies of a wrong access to memory, of a full stack, or because it goes on computing forever
- with the exact build, the page that was open and the graphics driver, and without replacing the report before
- with a word about it at the next start, and a request for the autosave, which often leads back to the crash

**Saved games.** They have to outlive the versions of the program:

- A renamed field keeps its value: a list of former names, and a saved game from each release that a test opens.
- A file that somebody has damaged or made up is refused, and never ends the program.
- A game that only the autosave has is not replaced without a question.
- `Restore Game` shows the date of each game, and the name of the one in the autosave.

**Memory and saving.** The largest game took 2 GB, of which reports of matches were most. It should be far less than
0.6 GB, and nothing may leak. The autosave is written beside the game, and only once.

**The first hour of a new player:**

- `Game Options` gets more room, with pages for the controls, for the imported files, and for the window.
- The first menu shows the version of ChampyToo. Enter chooses what is selected on the first and the main menu.
- The page to type a text says how, and nobody can be without a name.
- An import says what is still missing, and which folders it may not read. A new game without a database leads there.
- `CM Fan Club` goes, as the club is gone.

**Rules.** To look at a page never changes the game. In the original a player who found his price too high got unhappier
each time his manager looked at the squad. A check says so when code reads the game while a match has it.

**For contributors.** Seasons of all countries that are checked without the original, a check of each push, forms for
reports, and a changelog. The workflow for releases tries what it makes.

**Last, before the repository becomes public:** the history of `main` is rewritten once, on the user's wish. Neighboring
commits about the same thing become one, and the links to sessions with Claude go. The user keeps the email address.

## Wanted later (the user, 2026-12-27)

There is no fixed order. All of it comes from the port's own rules.

- **A choice of languages**, once there is a first translation. All texts can be translated by now, see
  [CONTRIBUTING.md](CONTRIBUTING.md#translations). A `World` has to keep what happened then, and not how it was said, so
  that a saved game can change its language.
- **An option to end the game in 2026**, as the original does, if people ask for it.
- **More from other databases.** Some things are asked for by name, and are left out if they are missing: rivals,
  photos, and who was hurt or had won something in 1997 (`missing_facts.nim`, `beginnings.nim`, `european_cups.nim`).
  Games that begin in another season still have the leagues and cups of 1997/98.
- **More in the database editor**: sorting, and changing many records at once, as the original's could.

Nobody has tried these yet:

- **Saved games of CM2 96/97 with the leagues of Scotland**, or from the summer of a World Cup that 96/97 has drawn. The
  import was tried with both for 95/96, but for 96/97 only with games of the leagues of England.
- **A whole match with sound.** The recordings were only measured. 14 of the 142 kinds of comments have none.
- **The look of a CRT on Windows**, or with the graphics card of a PC. The user also wants to compare on a Steam Deck
  how sharp the picture should be at sizes between whole steps (`--light-mixing=0` to `1`).

## Left as in the original

**The style `Long Ball` is a clear mistake that stays,** as the user decided. `chooseDelivery` in `ideas.nim` should
mostly play long balls, but the last test asks for the passing style (1), where 3 was surely meant. So it plays an
even mix. With the fix 90% of the balls are high, and the style is worse than the others for every squad that was
tried. That includes tall players who pass well, against opponents who cannot head the ball: 1.43 points per match,
where `Passing` and `Direct` have 1.50, and the even mix has 1.56. To make it worth playing, the rules for matches
would have to change.

Some things look odd, but the makers may have meant them:

- Character does nothing. Technique, strength, set pieces and playing off the ball do not count for a player's value.
  Skills do not improve by training.
- Boards never dismiss a famous manager for results (reputation 160 or more). A manager leads one country in a life.
- One club goes down from the second divisions of Germany and Spain, where it is about four in reality.
- New Year's Day is no holiday for fixtures. Portugal's playoff for the title counts as a cup match.
- Heading only helps those who have a run (`findPresence` in `duels.nim`). A leader only steadies higher shirt numbers.
- The list of teams for a new manager has those that people lead already.
- Two tables have the photos of Juventus and Dortmund the other way round.

Most limits of its memory are gone. These are left:

- **How hard a ball was to win** (`closeness` in `deliveries.nim`) is the last number that wraps around in a match. It
  is at most 100 for whoever wins the ball, so it only matters when a player was fouled before he had won it: for four
  of ten penalties. The wrapped number is as good as chance there. With the right one, hardly any penalty after a ball
  that was out of reach would be scored, and only 67 of 100 penalties altogether, instead of 76. It stays as it is.
- **How many managers come into a new game** with up to three leagues: 380 of the 944 in the database. With more leagues
  more come. More of them in every game would change how the game plays, as would more than five bids for a player, or
  more than five deals of a club at the same time: a question for the user. All players can come, as an option.

`swap_sorting` stays: comparing with the original rests on which of two equals comes first, and a player gains nothing.

Fifteen seasons in three worlds were played without a manager (2026-12-28). Nothing runs away: abilities, the wages in
England and the dearest transfers stay as they begin, few clubs have debts for long, and different clubs win. Goals per
match go from 2.6 to 2.4. The wages in Italy and Spain sink by about a third, as fewer players there are famous.

## Other systems

`tools/packages/` makes packages for Macs, Windows, Linux and Android, and `docs/RELEASING.md` says how to release them.
Still open:

- The user has played on a Steam Deck, and on a Retroid Pocket Nova with Pocknix, which is a Linux. Nobody has played on
  a PC with Windows or Linux, or on a Mac with an Intel processor. The packages for PCs were only started with Wine and
  in containers, where no sound can be heard and no controller is connected.
- The package for Android has only run in an emulator with Android 13: the pages, a virtual controller, an import and
  the beginning of a game. On a real device the speed, the sound and the look have to be tried.
- Releases for Android need a key that the user keeps. `docs/RELEASING.md` says how to make it. The workflow for
  releases makes that package as soon as it has the key. Then `README.md` has to say how to install it, and
  `docs/CHANGES.md` no longer that there is none.
- The workflow for releases has never run on GitHub, nor the one that checks each push.
- The user decides when the repository becomes public, and about a tap for Homebrew.
- Parked by the user until the project has more players: Flathub, and everything that needs an account with Apple.
  `docs/RELEASING.md` keeps what was found out.
