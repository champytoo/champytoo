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
done. This is left:

**Before the release:** a saved game of 0.9 for the tests, as [RELEASING.md](RELEASING.md) says.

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
- Nobody can begin as the manager of a country, unless they give the exact name of the one that it has.
- Two tables have the photos of Juventus and Dortmund the other way round.

Most limits of its memory are gone. These are left:

- **How hard a ball was to win** (`closeness` in `deliveries.nim`) is the last number that wraps around in a match. It
  is at most 100 for whoever wins the ball, so it only matters when a player was fouled before he had won it: for four
  of ten penalties. The wrapped number is as good as chance there. With the right one, hardly any penalty after a ball
  that was out of reach would be scored, and only 67 of 100 penalties altogether, instead of 76. It stays as it is.
- **How many managers come into a new game** with up to three leagues: 380 of the 944 in the database. With more leagues
  more come. More of them in every game would change how the game plays, as would more than five bids for a player, or
  more than five deals of a club at the same time: a question for the user. All players can come, as an option.
- **A shortlist has sixteen players.** It is no mere list: a player whom a club wants gets restless and does not retire.
  A longer one would be an advantage, and one where only some players count would be confusing. The user wants it to
  stay.

`swap_sorting` stays: comparing with the original rests on which of two equals comes first, and a player gains nothing.

**Memory grows a little with each season**, by what the pages about the past show. With one league the game takes 97 MB
after the first season and 122 after sixteen, and with all leagues and players 156 after the first and 209 after five
(on a Mac, without the window). It grows less each year, as players and managers retire. The past of the clubs takes
0.4 MB more for each season in the largest game, and the transfers take 0.2 MB.

Fifteen seasons in three worlds were played without a manager (2026-12-28). Nothing runs away: abilities, the wages in
England and the dearest transfers stay as they begin, few clubs have debts for long, and different clubs win. Goals per
match go from 2.6 to 2.4. The wages in Italy and Spain sink by about a third, as fewer players there are famous.

## Other systems

`tools/packages/` makes packages for Macs, Windows, Linux and Android, and `docs/RELEASING.md` says how to release them.
Still open:

- The user has played on a Steam Deck, and on a Retroid Pocket Nova with its own Android 13 and with Pocknix, which is a
  Linux. Nobody has played on a PC with Windows or Linux, or on a Mac with an Intel processor. The packages for PCs were
  only started with Wine and in containers, where no sound can be heard and no controller is connected.
- Releases for Android need a key that the user keeps. `docs/RELEASING.md` says how to make it. The workflow for
  releases makes that package as soon as it has the key. Then `README.md` has to say how to install it, and
  `docs/CHANGES.md` no longer that there is none.
- The workflow for releases has never run on GitHub.
- Nobody has seen a report of a crash from a real PC with Windows, or from an Android device. The program was only
  made to crash in every way on a Mac and in containers with Linux.
- The user decides when the repository becomes public, and about a tap for Homebrew.
- Parked by the user until the project has more players: Flathub, and everything that needs an account with Apple.
  `docs/RELEASING.md` keeps what was found out.
