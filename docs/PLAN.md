# Plan

ChampyToo is Championship Manager 97/98 for the computers of today, with a controller, faster, and without the bugs of
the original. Keep this file short: it says what comes next, what is wanted, and what was left as it is.
[DECISIONS.md](DECISIONS.md) says why things are made the way they are.

## Where it stands

The game is complete. Every rule, page and piece of news of the original is there, except for printing. It plays without
the original's program, and also without its files, then with another database. Saved games of the original can be
imported. Recorded seasons of the original show that the port still does the same (`tests/trecordings.nim`).

The tag `with-original` is the last version that could still run the original's own program in the window, and
`fennel-version` is the last one in Fennel.

## Next: a review of the code (the user, 2026-12-29)

The code should be better structured, easier to read and more robust.

1. **Fewer and larger modules**: done for `src/`. There were 574 modules with 70 lines in the middle, and now there are
   281 with 157.
2. **Read all of `src/`**: done. Rules that existed twice are there once, and about 20 mistakes are fixed. Most of them
   ended the program when a file was damaged or a database had gaps.
3. **The same for `tests/`**: the modules are joined, 132 instead of 265, and what tests share is in `tests/helpers/`.
   What is left is to read them, and to say once what several of them say. This is the next step.

## Wanted later (the user, 2026-12-27)

There is no fixed order. All of it comes from the port's own rules.

- **A choice of languages**, once there is a first translation. All texts can be translated by now, see
  [CONTRIBUTING.md](CONTRIBUTING.md#translations). A `World` has to keep what happened then, and not how it was said, so
  that a saved game can change its language.
- **An option to end the game in 2026**, as the original does, if people ask for it.
- **More from other databases.** Some things are asked for by name, and are left out if they are missing: rivals,
  photos, and who was hurt or had won something in 1997 (`missing_facts.nim`, `beginnings.nim`, `european_cups.nim`).
- **More in the database editor**: sorting, and changing many records at once, as the original's could.

Nobody has tried these yet:

- **A whole match with sound.** The recordings were only measured. 14 of the 142 kinds of comments have none.
- **The look of a CRT on a Steam Deck**, on Windows, or with a graphics card other than a Mac's. The user also wants to
  compare on a Steam Deck how sharp the picture should be at sizes between whole steps (`--light-mixing=0` to `1`).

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

Nobody has looked up yet whether the original does the following too. When a club that goes down lets a player go, the
one who comes for him gets the limit for wages of that club (`replace` in `season_outcomes.nim`). And `forgetMonth` in
`bookkeeping.nim` can forget the wrong transfer.

Most limits of its memory are gone. These are left:

- **How hard a ball was to win** (`closeness` in `deliveries.nim`) is the last number that wraps around in a match. It
  is at most 100 for whoever wins the ball, so it only matters when a player was fouled before he had won it: for four
  of ten penalties. The wrapped number is as good as chance there. With the right one, hardly any penalty after a ball
  that was out of reach would be scored, and only 67 of 100 penalties altogether, instead of 76. It stays as it is.
- **How many come into a new game** with up to three leagues: 9,900 of the 19,505 players in the database, and 380 of
  the 1,950 managers. With more leagues more come. More of them in every game would change how the game
  plays, as would more than five bids for a player, or more than five deals of a club at the same time: a question for
  the user.

`swap_sorting` stays: comparing with the original rests on which of two equals comes first, and a player gains nothing.

Fifteen seasons in three worlds were played without a manager (2026-12-28). Nothing runs away: abilities, the wages in
England and the dearest transfers stay as they begin, few clubs have debts for long, and different clubs win. Goals per
match go from 2.6 to 2.4. The wages in Italy and Spain sink by about a third, as fewer players there are famous.

## Other systems

`tools/packages/` makes packages for Macs, Windows and Linux, and `docs/RELEASING.md` says how to release them. Still
open:

- Nobody has played on a real computer with Windows or Linux, or on a Steam Deck. The packages were only started with
  Wine and in containers, where no sound can be heard and no controller is connected.
- The workflow for releases has never run on GitHub.
- The user decides when the repository becomes public, and about a tap for Homebrew.
- Parked by the user until the project has more players: Flathub, and everything that needs an account with Apple.
  `docs/RELEASING.md` keeps what was found out.
