# Fixes

**101 issues of the original are fixed so far.**

ChampyToo plays by the rules of the original. This is the list of what it does differently on purpose. Each entry is a
mistake or a limit of the original: in the rules, in the balance, in the course of a game, or in what a page shows. It
says what happens now and what the original did. Many have a setting that brings the mistake back:

```sh
work/bin/champytoo --keep-bug=wrong-fouler --keep-bug=lost-careers
```

The dots show how much a mistake of the original mattered:

- ●●● It could cost you a match, a player, a lot of money or your job, stop the game, or distort the whole game world.
- ●●○ It gave some clubs, players or managers a noticeable advantage or disadvantage, or often misled you.
- ●○○ It was rare, or only a wrong or missing text.

This list leaves out what is new, such as the controller and the options.

## What we do not fix

Some things are odd, but we leave them as they are:

- **You can begin as the manager of a country if you know the name of the one that it has.** Choose the team of England
  for a new manager and give the name Glenn Hoddle, and you lead England. With any other name you have to become known
  at a club first.

  *Why it stays:* The original compares the names on purpose, so the makers wanted this. Many players know the trick,
  and whoever does not want it can use another name.

- **`Long Ball` is no style of its own.** A slip in the original makes it an even mix of short and long passes.

  *Why it stays:* We tried the fix. Then 90% of the balls go high, and the style is worse than the others for every team
  that we tried, also for tall players. Nobody would have a reason to choose it. To make it worth playing, we would have
  to invent new rules for matches.

- **A player's character has no effect.** It is in the database, but no rule asks for it. You only see it in the
  database editor.

  *Why it stays:* Nothing in the original says what it was meant to do. We would have to make up a rule, and that would
  be a new feature and not a fix.

- **Some skills do not count for how good a player seems to clubs.** They look at a list of skills for each position.
  Technique, strength, set pieces and playing off the ball are not on it. So prices and wages leave them out, although
  they matter in a match.

  *Why it stays:* Nothing shows that the makers forgot these four. If they counted, the prices and wages of nearly all
  players would change, and the game is balanced for the ones that it has.

## Players

- ●○○ **Juninho has a past.** At the start of a new game, `Career History` lists the seasons that a player has
  already had. For players with a single name, such as Juninho or Paulinho Santos, the original showed none,
  although its files have them. You only see the difference in a new game. `--keep-bug=lost-careers` restores
  it.

- ●○○ **Three more players have a past.** The game's file has a wrong year for the last season of Giovanni
  Stroppa, Alex Visentin and Simon Stewart. The original stops reading a career when a year is missing. So it
  showed nothing of what the first two did, and Stewart's season was in 2098. Now the last season follows the
  one before it. You only see this in a new game, or in one that you import. `--keep-bug=wrong-career-years`
  restores it.

- ●○○ **There are words for every length of an injury.** When somebody was out for exactly 285 days, the
  original said whatever it had said last, such as `will be out for Sharpe`. Now it is `about nine months`.

- ●○○ **A player's career stays his own.** If you opened other players from the page of his options and came
  back to his career, the original showed you the career of the last one.

- ●○○ **A career keeps all its seasons.** The original had room for thirty. When somebody played for longer, it
  forgot his first ones, and his total was too low. Ray Wilkins already begins with thirty.

- ●○○ **Nobody gets unhappier because you look at him.** A player can find his price too high and keep quiet about
  it, because he plays in nearly every match. In the original this made him unhappier each time when somebody
  asked how he feels. The page of his team asked, his own page did, and so did every club that was interested in
  him. Now it only happens once a day, by about as much as in the original when nobody looks. A few other things
  also changed when you opened a page. The matches of a day were played in another order after you had looked at
  them, and players without a known club had another value each time. Now pages change nothing.
  `--keep-bug=changed-by-looking` restores all of it.

- ●●○ **Clubs take age into account for players between 27 and 30.** When clubs judge how good a player is, a
  young one gets something extra, because his reputation is likely to grow. An old one loses something. For the
  ages between (up to 32 for goalkeepers) the original forgot to set a number, and used whatever was left in its
  memory. That was mostly zero, but some players got as much as a youngster, and it could change from one day to
  the next. Now the number falls evenly with age. `--keep-bug=forgotten-prime` leaves out the age of these
  players.

- ●●● **All skills count for how good a player seems.** The game sums up each player in one number. Prices,
  wages and the interest of clubs depend on it. A high skill raises the number, and a low one can reduce it. By
  mistake, the original ignored a skill if it could reduce the number by exactly as much as it could raise it.
  So stamina never counted, and pace hardly ever did. For midfielders, passing, tackling, creativity and
  positioning did not count either. Now David Beckham seems better than before, and Claudio Reyna seems worse.
  `--keep-bug=ignored-skills` restores it.

- ●●○ **A player retires also when he is on your shortlist.** In the original nobody retired as long as a person had him
  there. So you could keep old stars in the game for ever. Now they stop like all others, and you hear of it.
  `--keep-bug=endless-careers` restores it.

- ●●○ **When a player becomes a manager, his own qualities count.** When a manager retires, the game puts a new
  one in his place. Sometimes that is an older player from the same country. How well he judges and motivates
  players should depend partly on what he was like as a player. The original read an empty entry instead of his,
  so only luck decided, and he was a worse manager than he should be. `--keep-bug=strangers-skills` restores it.

## Transfers

- ●○○ **The monthly lists of transfers show the right year.** These lists go back twelve months. If you press
  `Month >>` in March 1998, you come to April 1997, the oldest month in the list. The original showed the same
  transfers, but called the month April 1998. `--keep-bug=wrong-transfer-year` restores it.

- ●●○ **The game remembers all transfers.** You can look at every month and every season since the game began, also
  at the transfers of players who have retired. The original only kept those of the last twelve months, and lost
  some of these too. When a month began, the transfers of the same month a year ago went off the lists, and the
  last ones on the list took their places. The original did not look whether those were a year old too. So from
  the third season on, some old transfers stayed in June, and as many of the last months were lost instead: 44 in
  one season that we played. `--keep-bug=lost-transfers` restores both.

- ●●○ **The search for players finds the ages that you choose.** The original used wrong limits for four of its
  five age groups. `--keep-bug=wrong-search-ages` restores them:

  | Button | Ages that the original found |
  |---|---|
  | `Age 15-19 yrs` | 15 to 21 |
  | `Age 15-24 yrs` | 19 to 25 |
  | `Age 20-29 yrs` | 20 to 30 |
  | `Age 25-29 yrs` | 25 to 32 |

- ●○○ **A `T` behind a fee always means that a tribunal has set it.** You see these fees in a player's `Career
  History`. The original also wrote the `T` when a player had moved as part of the price for another one,
  although no tribunal was involved. `--keep-bug=exchange-by-tribunal` restores it for the transfers from then
  on.

- ●●● **`Cancel` leaves an offer as it was.** When you adjusted a bid and then cancelled, the original changed
  the money and the exchange players all the same, and did not ask the other club.
  `--keep-bug=kept-cancelled-offers` restores it.

- ●●● **Enter does not sell a player.** You can let the days go by when you press Enter again and again. If another
  club made an offer for one of your players meanwhile, the next press accepted it in the original, without another
  question. It also ended questions that ask for `Yes` or `No`. Now Enter does nothing where you have to decide, and
  the same goes for Y on a controller.

- ●●○ **When a club offers its players in exchange for yours, the page names that club.** The original wrote the
  name of your club above the list, such as `Arsenal will exchange any of the following`. So it looked as if you
  were offering these players. `--keep-bug=wrong-exchange-club` restores it.

- ●○○ **When a player moves for free by the Bosman rules, the news says who he is and where he goes.** The
  original left that sentence out, and began with the rules. `--keep-bug=cut-bosman-news` restores it.

- ●○○ **The game tells you when clubs may sign players again.** After the transfer deadline, clubs have to wait
  until 21 May. The original has a message for that day, but a mistake kept it from ever appearing. In Spain,
  clubs may also sign players again on 1 January, and that was the only time when the message appeared. Now you
  get it on both occasions. `--keep-bug=silent-reopening` restores it.

- ●●○ **When nobody knows a player any more, he does not ask for the wage of a star.** A player without a club
  is forgotten a little more each week. When nothing was left of his reputation, the original could not count
  further down, and took him for one of the best in the world: he asked for a fortune, and hardly a club would
  have him. In the same way some young players with no future asked for a long contract, although such players
  want a short one. `--keep-bug=overflowing-demands` restores both.

- ●●○ **When a club misses promotion, players may leave as their contracts say.** Some contracts have a
  `Non-Promotion Release Clause`. The original forgot it when a club lost the playoffs, and always in Spain. Now
  the clause counts there too. `--keep-bug=forgotten-clauses` restores it.

- ●●○ **The game says correctly when the clause for big clubs applies.** With a `Big-Club Release Clause` a player may
  go to a much bigger club, and he may do so from the day when he signs. The original explained that the clause does not
  apply during the first year of the contract. But it always did, and the makers wrote with their last patch that they
  want it so. `--keep-bug=wrong-clause-warning` restores the explanation.

- ●●○ **A big club can use his clause also when a player is listed for loan.** Then the clubs of the computer only asked
  in the original whether they could borrow him. So nobody could take your best player away if you put him on the list
  for loans. Now a club buys him if his `Big-Club Release Clause` lets him go there. `--keep-bug=loan-blocks-clause`
  restores it.

- ●●● **Nobody can empty a club for somebody else.** When you listed players for transfer or for loan and left the club,
  they stayed on the list until it had a new manager. So a second person could take over a rich club, list its stars and
  retire, and you could buy them. You could also do that alone before you moved to another club. Now all of them go off
  the lists when a person leaves, and prices that the person has set follow what the players are worth again.
  `--keep-bug=leavers-lists` restores it.

- ●●○ **A price that you have set does not stay for ever.** You can choose the asking price of a player
  yourself, or let it follow what he is worth. When you went back to `Automatic`, the original said that the
  price would change again, but it stayed as it was. It also stayed fixed at his next club. Now it follows his
  worth in both cases. `--keep-bug=stuck-price` restores it.

- ●●● **Reserves keep the players whom the club would lend.** When a club of the computer wants to lend somebody
  and has a reserve team, he goes there. But reserves lend nobody, and in the original they let him go on a free
  transfer on the same day. So clubs with reserves lost their talents for nothing. Now he stays, and is not
  listed any more. `--keep-bug=released-reserves` restores it.

- ●●○ **Clubs count right when they think about their squads.** A club keeps a number of players. When the
  original released one who was worth nothing, it still counted him, so a squad could become too small. If a
  foreigner was sure to leave, it took him from the players of the club's own country. After a release it also
  looked for somebody to replace the one who had gone, and forgot its last player instead.
  `--keep-bug=miscounted-squads` restores all three.

- ●●○ **You can call a player back from a loan after the transfer deadline.** The makers wrote about their last patch
  that this is possible now. But the button was still missing until clubs could change players again.
  `--keep-bug=no-late-recall` restores it.

- ●○○ **A club can borrow five players in a season, and no more.** The original only asked whether a club had
  exactly five. If it had two talks at the same time, it could come to six, and then there was no limit any
  more. `--keep-bug=skipped-loan-limit` restores it.

- ●○○ **Clubs know what day it is when they want to keep somebody.** Some players may leave for nothing when
  their contract is over. Their club offers such a player what he wants, if he is worth more than all that he
  would earn. When the original reckoned that, it took the day of the week for the day of the month, so late in
  a month the wages seemed too high. `--keep-bug=wrong-day-of-offer` restores it.

- ●●○ **A bid ends when the player retires.** When a player retires at the end of a season, a young one gets his place
  in the game. In the original all bids for the old player then counted for the young one, whom you may never have
  heard of. Now such bids end, and you hear that the player has retired. The same goes for bids in which he was a part
  of the price. `--keep-bug=inherited-bids` restores it.

## New games

- ●○○ **Sporting Lisbon has won its cups.** The original mixed up some past winners of competitions. It named
  Sporting Lamego, a small club, instead of Sporting Lisbon, and Emden instead of the Stuttgart Kickers. It
  wrote `Minor Team` for Wolfsburg, Marítimo and once Vitória Guimarães. Lamego was also the great rival of
  Benfica and Porto. You only see the right winners in a new game, but the rivals are also right in an old one.
  `--keep-bug=mixed-up-clubs` restores it.

- ●●○ **Weak players get their share of technique.** When the database does not know what a player can do, the
  game makes it up. If the result is too poor, it raises all his skills. The original forgot the last one on its
  list, technique. So the technique of these players stayed very low. You only see this in a new game, and in
  new players. `--keep-bug=low-technique` restores it.

- ●○○ **You stay on the choice of leagues when you have not chosen any.** The game says that it needs at least one, and
  then shows the leagues again. The original went back to the first menu, so you had to begin anew.
  `--keep-bug=forgotten-leagues` restores it.

- ●○○ **Every manager and every game has a name.** The original also took an empty text for it, so there was a blank
  where the name should be. Now `Done` is gray until you have typed something. One of the two names is enough for a
  manager. This has no setting.

## Balance

- ●●● **You can have pay rises after a success that are as large as they were meant.** Some contracts promise a
  rise for a trophy or a promotion. It was meant to depend on the standard of the competition, up to £8,000 a
  week for the Champions League. Because of a slip in the original it was £100 every time. The game is balanced
  for that, so it stays by default. If you want full rises in a new game, choose them in `Game Options` on the
  first menu.

- ●●○ **Old players tire faster, and young ones slower.** How much stamina a player can have depends on his age. The
  original used the limit for things that come with experience. So a teenager got tired soon, and a man of 38
  lasted as long as ever. Now players of 34 or older end a match with about 75% of their condition, not 78%.
  `--keep-bug=stamina-by-experience` restores it.

- ●●○ **A leader steadies the whole team.** When a player has much influence, the others are less likely to have a bad
  day. The original went through the team from number 1 on, and only knew of him when it came to him. So a leader with
  number 9 did nothing for the defenders and the goalkeeper. Now it does not matter which number he has.
  `--keep-bug=leader-by-number` restores it.

- ●●○ **Good headers win high balls wherever they play.** Heading helps a player to get to a ball in the air. In the
  original it only did so for players with an arrow on the tactics page that sends them to another part of the pitch.
  `--keep-bug=headers-on-the-run` restores it.

- ●●○ **You cannot play without a goalkeeper.** The original has rules for an empty goal: every shot on target goes in,
  and opponents shoot from far away. But a goalkeeper on the bench counted as if he were in goal, so these rules never
  worked. The left-back saved the shots, and you had one more player on the pitch. Such a team even got a few more
  points than a normal one. Now it loses nearly always, and the game warns you when nobody is in goal.
  `--keep-bug=unnoticed-empty-goal` restores it.

- ●●○ **Goalkeepers are marked down when a weak shot goes in.** That was the plan in the original too, but it compared
  the shot with a number that was ten times too large. So no shot was ever weak. A goalkeeper even got better
  ratings the more goals he let in, because he also had more shots to save.
  `--keep-bug=blameless-keepers` restores it.

- ●●○ **A free kick near the goal is a chance to shoot from both sides.** In the original it only was from the left.
  Now a match has about 0.8 such free kicks, not 0.5. `--keep-bug=one-sided-free-kicks` restores it.

- ●○○ **A penalty is as hard as it looks.** In the original it also mattered how hard the ball had been to win before
  the foul. The harder that was, the harder was the kick, but beyond a limit the number overflowed and the kick got
  easier again. That happened with four of ten penalties. Now only the shooter and the goalkeeper count, as in a
  shoot-out. About 77 of 100 penalties go in, and 76 did before. `--keep-bug=penalties-by-duel` restores it.

- ●●○ **A player who likes his club waits longer until he asks to play more.** How patient he is depends on how much he
  likes the club, and on how many others want him. The original turned that round. So those who liked their club
  complained first, and those whom many clubs wanted kept quiet. About as many players complain as before, but
  they are others. `--keep-bug=reversed-patience` restores it.

- ●●○ **Players feel at home in the team of their country.** When somebody plays far from home, the spirit of the team
  suffers. For the first teams of countries the original looked up the home in the wrong place, and always found
  Asia. So everybody but the Asians was a stranger in his own team. `--keep-bug=strangers-at-home` restores it.

- ●○○ **Very rich clubs do not like a player more because he costs more.** A price counts less for a club that has more
  money. When a club had more than about £22 million, the original went too far, and a high price became an
  advantage. This is rare, and we saw no effect on the transfers of four seasons.
  `--keep-bug=tempting-prices` restores it.

- ●●○ **Friendly matches do not keep a club from building.** At the end of a season a club looks at its crowds, and adds
  seats if the ground was mostly full. The original counted friendly matches too, to which few people come. So your club
  could miss a larger ground because you had arranged some. They do not count for the average crowd of a club and its
  records any more either, as they never did for its other records. `--keep-bug=friendly-crowds` restores it.

## Managers

- ●●○ **When a manager came this summer, he gets time.** He should have 40 matches before the board judges him.
  But the original looked for the day when he took over a country's team. So a new game treated all managers of
  clubs as if they had been there for a long time. `--keep-bug=mixed-up-start-dates` restores it.

- ●●● **Managers do not lose the job because they win too much.** Each success makes a board more patient. The
  original could only count this patience up to a limit. Beyond that the number became negative, and great
  success looked like failure. A club's board was then less content than before. A country's association could
  even become furious, and dismiss its most successful manager. Something similar happened when a club lost an
  enormous sum on a player: the board could mind that less than a smaller loss. `--keep-bug=overflowing-trust`
  restores all three.

- ●●● **When another club wants your player as its player-manager, you keep him with `Yes`.** The question is
  `Refuse the approach ?`, but in the original he went if you said `Yes`, and stayed if you said `No`. Some
  players have a clause that lets them leave to become a manager. If the club had insisted on keeping such a
  player, the original asked the same question, but he always went. `--keep-bug=wrong-approach` restores it.

- ●●○ **Managers without a job take teams that they like.** In the original they were less willing the more they liked
  a team. So hardly anybody without a job came to lead his own country. Clubs also find a new manager sooner now.
  `--keep-bug=reluctant-managers` restores it.

- ●●○ **Managers abroad are not forgotten.** A manager becomes known by the points that he earns in matches, and the
  game only plays the leagues that you chose. In the original the managers of all other clubs earned next to nothing,
  and lost a sixth of their reputation every year. After eight years hardly anybody abroad was a famous manager.
  Now they keep their reputation. `--keep-bug=forgotten-managers` restores it.

- ●○○ **When a country gets a manager, its Football Association appoints him.** The original had that news, but
  always showed the news for clubs: `The England directors have appointed`. `--keep-bug=directors-of-country`
  restores it.

- ●●○ **Any number of people can play, and join over the years.** In the original no more than sixteen people
  could play at the same time. It also had room for only 400 managers, and begins with 380 of its own. Managers
  who retired still counted, so after 19 people it said `There is no space to add any more managers`.
  `--keep-bug=no-space-for-managers` restores both limits.

- ●●● **Nobody loses the job because somebody else goes.** The database has two managers for some clubs, such as
  Neville Southall and Chris Kamara at Stoke City. Only the first one leads the team. When the other one retired
  or got a job elsewhere, the original took the job from whoever led the team by then. If he retired, it wrote
  that they had retired from football. That could even happen to you. `--keep-bug=mistaken-retirement` restores
  it.

- ●○○ **A manager's career keeps all its events.** The original had room for 500, and forgot the first ones.

- ●●○ **A new person does not take over the settings of somebody who has left.** The game remembers some things
  for each person who plays, such as the last search for players and whether they are on holiday. If one person
  left the game and another joined, the original gave the new one what it had remembered about the other. The
  search was already filled in. If the other person had been on holiday, the computer led the new person's team.

## National squads

- ●●○ **A club keeps its young players if it has a match within two days of the one of the under 21 team.** When
  the original looked for the match of a club, it began where its search for the last club had ended. So it
  looked at later and later days, and called up players whose clubs needed them.
  `--keep-bug=wrong-day-for-under-21` restores it.

- ●○○ **The under 21 team gets one new player for each that it loses.** When the first team of a country needs
  somebody, it can take him from the under 21 team, which then calls up another one. After the first of them the
  original also called up one for everybody else who came to the first team, wherever they came from.
  `--keep-bug=extra-youngsters` restores it.

- ●○○ **Players stay on the lists of their clubs when their country gets a new manager.** A club can list a player for
  transfer or for loan, and a player can ask to go. When his country had called him up and then got a new manager, the
  original forgot all that. `--keep-bug=unlisted-internationals` restores it.

## Awards and records

- ●○○ **The Fair Play Award goes to a fair club.** The original gave it to the club whose players had the most
  disciplinary points. `--keep-bug=foul-play-award` restores it.

- ●●○ **One good evening does not make a European Footballer Of The Year.** If a player has fewer than eight
  matches in Europe or for his country, only a part of his average rating there should count. The original
  counted all of it, and did not count his matches in the league. `--keep-bug=rare-european-matches` restores
  it.

- ●○○ **When a country sets a record in July, you see the right year.** A World Cup goes on into the July after
  the season began. If a country had its biggest win, its biggest defeat or the most goals in a match then, its
  page showed a year that was one too early. `--keep-bug=forgotten-july` restores it.

## Competitions

- ●●○ **Anderlecht may play in Europe in 1998.** The original bans the club for a year, as UEFA had done. But
  the ban was overturned in 1998, after the game had come out, and Anderlecht played in the UEFA Cup.
  `--keep-bug=anderlecht-ban` restores the ban. Even then, one mistake of the original is gone. If Anderlecht
  had just won the Cup Winners' Cup or the UEFA Cup, it let them defend it, and left out another club instead.
  If they had won the Champions League, it looked for that other club forever, and the game stood still. If you
  add `--keep-bug=banned-holder-plays`, they may defend the first two again.

- ●○○ **The news about a draw does not name a round that does not exist.** When countries are drawn into groups
  for the European Championship, the original called this the `Euro Championship Qualifying Series Area Final,
  L2 draw`. Now it is just the `Euro Championship Qualifying Series draw`.

- ●○○ **The history of a competition keeps all its years.** The original only had room for the last twenty
  winners.

- ●○○ **Clubs and awards keep all their seasons.** The pages about the past of a club, and those about the
  awards of earlier seasons, had room for fifteen. When a game lasted longer, the first ones were forgotten.

- ●○○ **The managers of the month are remembered.** The original forgot them when a season ended. Now buttons on
  their page lead to those of earlier seasons.

- ●○○ **There is room for 98 saved games.** The original had seven places. Now you can turn the page when they are
  all taken.
  Now you can turn these pages.

- ●●○ **The game goes on after 2026.** The original ended with that season: `Championship Manager 97-98 has been
  running for around 30 seasons`. It has a list of the countries that hold the World Cups until 2026, and the
  European Championships until 2024. For later ones the host is drawn. It can be a country from that list, or
  any other with three large grounds, but none that held one of the last three.

- ●○○ **Above friendly matches you read `Fixtures` or `Results`.** Friendly matches have no rounds. But the
  original took a name from another list, and wrote `Area Final, L2 Results` above those of clubs.

- ●●○ **Friendly matches between countries are played where they should be.** A country looks at many others,
  and works out for each who would be at home. The original then took what it had worked out for the last one it
  looked at, not for the one it had chosen. It also asked each country whether it wants to play as if the match
  were on the other's ground. So those that would have to travel agreed too easily, and those at home not easily
  enough. `--keep-bug=mixed-up-hosts` restores both.

- ●●○ **The clubs of Scotland's Premier Division share the money of the league.** At the end of a season each
  club gets £250,000 for having played there, and a club that goes up into it gets the same. The original paid
  this to the First Division, and the Premier Division got nothing. Clubs also reckon with this money when they
  offer wages. `--keep-bug=wrong-scottish-money` restores it.

- ●●● **A champion that goes up gets the money for that too.** When a club is certain of promotion, it gets
  money for the higher division, such as £5,000,000 for the Premier League. The original did not pay it if the
  title was certain first, or on the same day. If promotion was certain first, the club got the money, but the
  title did not count for its manager. Now there are both, whichever comes first. `--keep-bug=unpaid-champions`
  restores it.

- ●○○ **A club that comes into the lowest division knows what it can pay.** Each club has a limit for the wages
  of new players. For a club that came up into the lowest division, the original worked it out from the club that
  had gone down. After that it moves a little every day, so it was wrong for some months.
  `--keep-bug=limit-of-relegated` restores it.

- ●●○ **When two clubs still play for the title, both are paid for the season.** In Italy and Portugal there is
  a match for the title if the first two have the same points. Before that match everybody gets the money for
  their place. The original gave the share of both clubs to one of them, and wrote it into the career of its
  manager twice. The other club got nothing. `--keep-bug=uneven-shared-title` restores it.

- ●●○ **The Czech Republic begins with four points.** The game starts in the middle of the qualifiers for the
  World Cup of 1998. The Czech Republic had won one match and drawn one by then, but the original gave them 7
  points. You only see this in a new game. `--keep-bug=extra-czech-points` restores it.

- ●●○ **Four clubs go down from the second divisions of Germany and Spain.** That is how it was in 1997/98. In the
  original only the last one went down, although four went down from the second divisions of France and Italy.
  `--keep-bug=few-relegated` restores it.

- ●○○ **There are league matches on New Year's Day.** England and Scotland play on holidays. The original knew the
  Monday after a New Year's Day on a weekend, but it forgot the day itself. `--keep-bug=no-new-years-day` restores it.

- ●○○ **A match for the title is no cup, also in Portugal.** When two clubs have the same number of points there, they
  play once more. The original took that for the final of a cup, so the winner had won a cup and a league at once, and
  the board was delighted twice. The same match in Italy was right. `--keep-bug=portuguese-title-cup` restores it.

- ●●○ **France's second division has a break in winter.** Nobody should play there from 20 December to 8
  January. The original kept these days free for the first division twice, so the second one played on. In a
  game that you have begun already, this changes with the next season. `--keep-bug=no-french-break` restores it.

## Saved games

- ●○○ **When you restore a game, it still knows the dearest transfer of the world.** The original saved it, but
  after restoring it was always Alan Shearer's again. So the news called a transfer a world record when it was
  not one. `--keep-bug=forgotten-record-transfer` restores it.

## Matches

- ●●● **A foul counts for the player who committed it.** The original added the tackle to the player with the
  same number on the other side. And when players had a ban coming, they should have been more careful, but in
  matches that nobody watches they were not. `--keep-bug=wrong-fouler` restores both.

- ●○○ **When more fans want to come than the ground holds, they are loud.** With too many home fans, as at a
  European final, the original's count went below zero, and the visitors played better than they do at home.
  `--keep-bug=hushed-crowd` restores it.

- ●●● **A match goes the same way whether somebody watches it or not.** In the original each comment on the page
  changed the luck of the match, and the game played another match of the day while you read it. So you could
  change who scored when you hurried the comments with the space bar. When a team has too few players, the game
  makes some up. The original could lose them while you read, probably because of that other match, and then it
  crashed. When somebody looked at the ratings, players who had gone off kept theirs from that moment. Now the
  comments have a luck of their own, the other matches come afterwards, and everybody is rated anew each time.
  `--keep-bug=watched-matches-differ` restores all that, but not the crash.

- ●○○ **When you signed a player too late for a competition, the game says so.** If he joined after its
  deadline, he cannot play in it. The original has a message for that, but when you named him, it said that he
  was cup tied. `--keep-bug=late-signings-cup-tied` restores it.

- ●●● **A match does not wait for ever for a team that is too small.** A team needs at least eight players. If you had
  fewer who could play, because the others were injured or with their countries, the original asked you for a team again
  and again. This happened when your squad was full, as then nobody is made up for the match. Now the game tells you and
  decides the result, as it does for teams of the computer.

- ●●● **Somebody always takes a corner.** In a new game you may not have chosen anybody for corners. If you
  played away and the No. 16 of the home team had come on, the original could then find nobody, and the same
  corner was taken over and over again.

- ●○○ **A team can score more than 15 goals.** When a team scored 16 goals, the original's list of results had
  -16. If that was the first of two legs, the team began the second one 16 goals behind.

- ●○○ **When a shoot-out is long, the report still has the whole match.** The original has room for 40
  incidents. When there were more, it wrote over the first ones, so goals of the match were missing. This
  happened with 6 goals and 35 penalties in the shoot-out, for example.

- ●●○ **The left side of a team is like the right one.** The original has numbers for how often a player is in
  each part of the pitch. It looked beside the list for the part around the own goal. So the left-back was there
  far more often than anybody but the goalkeeper, and took about a quarter of the goal kicks. When somebody ran
  to another place during a match, that also cost more strength at the left than at the right. Now both sides
  are the same. `--keep-bug=leaning-left` restores both.

## Display

These mistakes only changed what a page showed.

- ●○○ **Juventus and Dortmund have their own fans.** When one of them won its league, you saw a photo with the fans of
  the other. `--keep-bug=mixed-up-photos` restores it.

- ●○○ **The Dutch Cup has a `Draw` button.** Other cups have one too, but the original forgot it here.
  `--keep-bug=no-dutch-draw` restores it.

- ●○○ **A competition's button on the page of a squad always works.** In the original it did nothing when two
  competitions were open. `--keep-bug=dead-competition-button` restores it.

- ●○○ **A player's own page has words for the worst form and morale.** It says `Very Poor` and `Very Low`. The original
  showed `-`, as if nobody knew. `--keep-bug=nameless-mood` restores it.

- ●○○ **No empty page comes after a career.** When a career filled its pages exactly, the original added an empty one.
  `--keep-bug=empty-career-page` restores it.

- ●○○ **Places in a table have the right endings.** It is `111th`, `112th` and `113th` now. The original wrote `111st`,
  `112nd` and `113rd`. `--keep-bug=wrong-place-endings` restores it.

- ●○○ **Long comments on a match leave nothing behind.** In the original a thin black line stayed at the right edge
  after a long comment. `--keep-bug=comment-traces` restores it.

- ●○○ **The title above the slots of a new game has its space.** It says `English Game`. In the original it was
  `EnglishGame`. `--keep-bug=joined-game-title` restores it.

- ●○○ **The game does not say that the hard disk is full when it is not.** The original said so when you chose a slot in
  use for a new game, and answered `No` to losing the game there. `--keep-bug=wrong-space-message` restores it.

## Without the original

This is different because the port runs without the original. It has no setting.

- ●○○ **When you click a player in an old report, you never get a namesake.** The game knows each player by an
  internal ID, which you never see. After a player has left the game, a new one gets his ID. If both had the
  same name, the original opened the page of the new one.
