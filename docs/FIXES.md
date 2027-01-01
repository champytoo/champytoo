# Fixes

We follow the rules of the original game in all aspects, except for the fixes listed in this document. We keep the old
logic around -- disabled by default -- so we can keep testing our implementation against the original. You can bring
most of them back like so:

```sh
work/bin/champytoo --keep-bug=wrong-fouler --keep-bug=lost-careers
```

## What we haven't fixed

Some things are odd, but we leave them as they are:

- **You can begin as the manager of a country if you know the name of the one that it has.** Choose the team of England
  for a new manager and give the name Glenn Hoddle, and you lead England. With any other name you have to become known
  at a club first.

  *Why it stays:* The original compares the names on purpose, so the makers wanted this. Many players know the trick,
  and whoever does not want it can use another name.

- **The `Long Ball Style` doesn't favor long balls.** A slip in the original makes it an even mix of short and long
  passes.

  *Why it stays:* We tried the fix. Then 90% of the balls go high, and the style is worse than the others for every team
  that we tried, also for tall players. Nobody would have a reason to choose it. To make it worth playing, we would have
  to invent new rules for matches.

- **A player's `Character` attribute has no effect.** It is in the database, but no rule asks for it. You only see it in
  the database editor.

  *Why it stays:* The help for the original's database editor says that players with a high number react badly when they
  are provoked, dropped or fined. But the game has no rule for it. We would have to make one up, and that would be a new
  feature and not a fix.

- **Some skills do not count for how good a player seems to clubs.** They look at a list of skills for each position.
  Technique, strength, set pieces and playing off the ball are not on it. So prices and wages leave them out, although
  they matter in a match.

  *Why it stays:* Nothing shows that the makers forgot these four. If they counted, nearly all prices and wages would
  change, and the game is balanced around the current ones.

## What has been fixed

**96 issues of the original are fixed so far.**

The dots show how much a mistake of the original mattered. In each section, the worst ones come first:

- ●●● It could cost you a match, a player, a lot of money or your job, stop the game, or distort the whole game world.
- ●●○ It gave some clubs, players or managers a noticeable advantage or disadvantage, or often misled you.
- ●○○ It was rare, or only a wrong or missing text.

### Players

- ●●● **All skills count for how good a player seems.** The game sums up each player in one number. Prices,
  wages and the interest of clubs depend on it. A high skill raises the number, and a low one can reduce it. By
  mistake, the original ignored a skill if it could reduce the number by exactly as much as it could raise it.
  So stamina never counted, and pace hardly ever did. For midfielders, passing, tackling, creativity and
  positioning did not count either. Now David Beckham seems better than before, and Claudio Reyna seems worse.
  `--keep-bug=ignored-skills` restores it.

- ●●○ **Clubs take age into account for players between 27 and 30.** When clubs judge how good a player is, a
  young one gets something extra, because his reputation is likely to grow. An old one loses something. For the
  ages between (up to 32 for goalkeepers) the original forgot to set a number, and used whatever was left in its
  memory. That was mostly zero, but some players got as much as a youngster, and it could change from one day to
  the next. Now the number falls evenly with age. `--keep-bug=forgotten-prime` leaves out the age of these
  players.

- ●●○ **Players on your shortlist retire too.** In the original, nobody retired as long as he was on a person's
  shortlist. So you could keep old stars in the game for ever. Now they stop like all others, and you hear of it.
  `--keep-bug=endless-careers` restores it.

- ●●○ **When a player becomes a manager, his own qualities count.** When a manager retires, the game puts a new
  one in his place. Sometimes that is an older player from the same country. How well he judges and motivates
  players should depend partly on what he was like as a player. The original read an empty entry instead of his,
  so only luck decided, and he was a worse manager than he should be. `--keep-bug=strangers-skills` restores it.

- ●○○ **Juninho has a past.** At the start of a new game, `Career History` lists the seasons that a player has
  already had. For players with a single name, such as Juninho or Paulinho Santos, the original showed none,
  although its files have them. You only see the difference in a new game. `--keep-bug=lost-careers` restores
  it.

- ●○○ **Three more players have a past.** The game's file has a wrong year for the last season of Giovanni
  Stroppa, Alex Visentin and Simon Stewart. The original stops reading a career when a year is missing. So it
  showed nothing of what the first two did, and Stewart's season was in 2098. Now the last season follows the
  one before it. You only see this in a new game, or in one that you import. `--keep-bug=wrong-career-years`
  restores it.

- ●○○ **A career keeps all its seasons.** The original had room for thirty. When somebody played for longer, it
  forgot his first ones, and his total was too low. Ray Wilkins already begins with thirty.

- ●○○ **Nobody gets unhappier because you look at him.** A player can find his price too high and keep quiet about
  it, because he plays in nearly every match. In the original this made him unhappier each time when somebody
  asked how he feels. The page of his team asked, his own page did, and so did every club that was interested in
  him. Now it only happens once a day, by about as much as in the original when nobody looks. A few other things
  also changed when you opened a page. The matches of a day were played in another order after you had looked at
  them, and players without a known club had another value each time. Now pages change nothing.
  `--keep-bug=changed-by-looking` restores all of it.

- ●○○ **When you click a player in an old report, you never get a namesake.** The game knows each player by an
  internal ID, which you never see. After a player has left the game, a new one gets his ID. If both had the
  same name, the original opened the page of the new one.

### Transfers

- ●●● **`Cancel` leaves an offer as it was.** When you adjusted a bid and then cancelled, the original changed
  the money and the exchange players all the same, and did not ask the other club.
  `--keep-bug=kept-cancelled-offers` restores it.

- ●●● **Enter does not sell a player.** You can let the days go by when you press Enter again and again. If another
  club made an offer for one of your players meanwhile, the next press accepted it in the original, without another
  question. It also ended questions that ask for `Yes` or `No`. Now Enter does nothing where you have to decide, and
  the same goes for Y on a controller.

- ●●● **Nobody can empty a club for somebody else.** When you listed players for transfer or for loan and left the club,
  they stayed on the list until it had a new manager. So a second person could take over a rich club, list its stars and
  retire, and you could buy them. You could also do that alone before you moved to another club. Now all of them go off
  the lists when a person leaves, and any price that the person has set is reset to what the player is worth.
  `--keep-bug=leavers-lists` restores it.

- ●●● **Reserves keep the players whom the club would lend.** When a club of the computer wants to lend somebody
  and has a reserve team, he goes there. But reserves lend nobody, and in the original they let him go on a free
  transfer on the same day. So clubs with reserves lost their talents for nothing. Now he stays, and is not
  listed any more. `--keep-bug=released-reserves` restores it.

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

- ●●○ **When nobody knows a player any more, he does not ask for the wage of a star.** A player without a club
  is forgotten a little more each week. When nothing was left of his reputation, the original could not count
  further down, and took him for one of the best in the world: he asked for a fortune, and hardly a club would
  have him. In the same way some young players with no future asked for a long contract, although such players
  want a short one. `--keep-bug=overflowing-demands` restores both.

- ●●○ **When a club misses promotion, players may leave as their contracts say.** Some contracts have a
  `Non-Promotion Release Clause`. The original forgot it when a club lost the playoffs, and always in Spain. Now
  the clause counts there too. `--keep-bug=forgotten-clauses` restores it.

- ●●○ **A `Big-Club Release Clause` also counts when the player is listed for loan.** In the original, clubs of the
  computer only asked to borrow a player who was on that list. So nobody could take your best player away if you put him
  there. Now a big club can buy him if his clause lets him go. `--keep-bug=loan-blocks-clause` restores it.

- ●●○ **A price that you have set does not stay for ever.** You can choose the asking price of a player
  yourself, or let it follow what he is worth. When you went back to `Automatic`, the original said that the
  price would change again, but it stayed as it was. It also stayed fixed at his next club. Now it follows his
  worth in both cases. `--keep-bug=stuck-price` restores it.

- ●●○ **Clubs count right when they think about their squads.** A club keeps a number of players. When the
  original released one who was worth nothing, it still counted him, so a squad could become too small. If a
  foreigner was sure to leave, it took him from the players of the club's own country. After a release it also
  looked for somebody to replace the one who had gone, and forgot its last player instead.
  `--keep-bug=miscounted-squads` restores all three.

- ●●○ **You can call a player back from a loan after the transfer deadline.** The makers wrote about their last patch
  that this is possible now. But the button was still missing until clubs could change players again.
  `--keep-bug=no-late-recall` restores it.

- ●●○ **A bid ends when the player retires.** When a player retires at the end of a season, a young one gets his place
  in the game. In the original all bids for the old player then counted for the young one, whom you may never have
  heard of. Now such bids end, and you hear that the player has retired. The same goes for bids in which he was a part
  of the price. `--keep-bug=inherited-bids` restores it.

- ●○○ **A club can borrow five players in a season, and no more.** The original only asked whether a club had
  exactly five. If it had two talks at the same time, it could come to six, and then there was no limit any
  more. `--keep-bug=skipped-loan-limit` restores it.

- ●○○ **Clubs offer enough to keep a player.** Some contracts let a player leave for nothing when they end. To keep
  him, his club offers the wage that he asks for, but only if he is worth more than the whole new contract would cost.
  When the original counted the days of that contract, it mixed up the day of the month and the day of the week. On
  Friday 31 October it began to count on 6 October, because Friday is the sixth day of its week. So the contract seemed
  to cost more than it really did, and the club sometimes offered too little. `--keep-bug=wrong-day-of-offer` restores
  it.

### New games

- ●●○ **Weak players get their share of technique.** When the database does not know what a player can do, the
  game makes it up. If the result is too poor, it raises all his skills. The original forgot the last one on its
  list, technique. So the technique of these players stayed very low. You only see this in a new game, and in
  new players. `--keep-bug=low-technique` restores it.

- ●○○ **Sporting Lisbon has won its cups.** The original mixed up some past winners of competitions. It named
  Sporting Lamego, a small club, instead of Sporting Lisbon, and Emden instead of the Stuttgart Kickers. It
  wrote `Minor Team` for Wolfsburg, Marítimo and once Vitória Guimarães. Lamego was also the great rival of
  Benfica and Porto. You only see the right winners in a new game, but the rivals are also right in an old one.
  `--keep-bug=mixed-up-clubs` restores it.

### Balance

- ●●● **Pay rises after a success can be as large as intended.** Some contracts promise a rise for a trophy or a
  promotion. It was meant to depend on the standard of the competition, up to £8,000 a week for the Champions League.
  Because of a slip in the original it was £100 every time, except for domestic cups, which raise a wage by up to half.
  The game is balanced for that, so it stays by default. If you want full rises in a new game, choose them in `Game
  Options` on the first menu.

- ●●○ **Old players tire faster, and young ones slower.** How much stamina a player can have depends on his age. The
  original used the limit for things that come with experience. So a teenager got tired soon, and a man of 38
  lasted as long as ever. Now players of 34 or older end a match with about 75% of their condition, not 78%.
  `--keep-bug=stamina-by-experience` restores it.

- ●●○ **A leader steadies the whole team.** When a player has much influence, the others are less likely to have a bad
  day. In the original he only helped the players with a higher shirt number than his own. So a leader with number 9 did
  nothing for the defenders and the goalkeeper. Now his number does not matter. `--keep-bug=leader-by-number` restores
  it.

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

- ●●○ **A goalkeeper gets a fair rating when he has little to do.** In the original a goalkeeper needed many shots to
  save for a good rating. If no shot came on target he got about 5.5, and after eight of them about 8.4. So the
  goalkeeper of a top team looked poor although he did nothing wrong. He also improved less than others from year to
  year, because that depends on the ratings. Now he gets about 6.7 in a quiet match, and about 7.7 after eight shots.
  We balanced this so that goalkeepers as a whole stay as good as they were. `--keep-bug=idle-keepers` restores it.

- ●●○ **A free kick near the goal is a chance to shoot from both sides.** In the original it was only one from the left.
  Now a match has about 0.8 such free kicks, not 0.5. `--keep-bug=one-sided-free-kicks` restores it.

- ●●○ **A player who likes his club waits longer until he asks to play more.** How patient he is depends on how much he
  likes the club, and on how many others want him. The original turned that round. So those who liked their club
  complained first, and those whom many clubs wanted kept quiet. About as many players complain as before, but
  they are others. `--keep-bug=reversed-patience` restores it.

- ●●○ **Players feel at home in the team of their country.** When somebody plays far from home, the spirit of the team
  suffers. For the first teams of countries the original looked up the home in the wrong place, and always found
  Asia. So everybody but the Asians was a stranger in his own team. `--keep-bug=strangers-at-home` restores it.

- ●●○ **Friendly matches do not keep a club from building.** At the end of a season a club looks at its crowds, and adds
  seats if the ground was mostly full. The original counted friendly matches too, to which few people come. So your club
  could miss a larger ground because you had arranged some. They do not count for the average crowd of a club and its
  records any more either, as they never did for its other records. `--keep-bug=friendly-crowds` restores it.

- ●○○ **A penalty is as hard as it looks.** In the original it also mattered how hard the ball had been to win before
  the foul. The harder that was, the harder was the kick, but beyond a limit the number overflowed and the kick got
  easier again. That happened with four of ten penalties. Now only the shooter and the goalkeeper count, as in a
  shoot-out. About 77 of 100 penalties go in, and 76 did before. `--keep-bug=penalties-by-duel` restores it.

- ●○○ **Very rich clubs do not like a player more because he costs more.** A price counts less for a club that has more
  money. When a club had more than about £22 million, the original went too far, and a high price became an
  advantage. This is rare, and we saw no effect on the transfers of four seasons.
  `--keep-bug=tempting-prices` restores it.

### Managers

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

- ●●● **Nobody loses the job because somebody else goes.** The database has two managers for some clubs, such as
  Neville Southall and Chris Kamara at Stoke City. Only the first one leads the team. When the other one retired
  or got a job elsewhere, the original took the job from whoever led the team by then. If he retired, it wrote
  that they had retired from football. That could even happen to you. `--keep-bug=mistaken-retirement` restores
  it.

- ●●○ **New managers get time in a new game.** The board should only judge a manager after his first 40 matches. When a
  new game began, the original looked up when a manager had begun to lead a country, and not when he came to his club.
  So it treated managers who had only just come as if they had been there for a long time.
  `--keep-bug=mixed-up-start-dates` restores it.

- ●●○ **Managers without a job take teams that they like.** In the original they were less willing the more they liked
  a team. So hardly anybody without a job came to lead his own country. Clubs also find a new manager sooner now.
  `--keep-bug=reluctant-managers` restores it.

- ●●○ **Managers abroad are not forgotten.** A manager becomes known by the points that he earns in matches, and the
  game only plays the leagues that you chose. In the original the managers of all other clubs earned next to nothing,
  and lost a sixth of their reputation every year. After eight years hardly anybody abroad was a famous manager.
  Now they keep their reputation. `--keep-bug=forgotten-managers` restores it.

- ●●○ **Any number of people can play, and join over the years.** In the original no more than sixteen people
  could play at the same time. It also had room for only 400 managers, and begins with 380 of its own. Managers
  who retired still counted, so after 19 people it said `There is no space to add any more managers`.
  `--keep-bug=no-space-for-managers` restores both limits.

- ●●○ **A new person does not take over the settings of somebody who has left.** The game remembers some things
  for each person who plays, such as the last search for players and whether they are on holiday. If one person
  left the game and another joined, the original gave the new one what it had remembered about the other. The
  search was already filled in. If the other person had been on holiday, the computer led the new person's team.

- ●○○ **A manager's career keeps all its events.** The original had room for 500, and forgot the first ones.

### National squads

- ●●○ **The under 21 team doesn't take players whose clubs need them.** If a club has a match on the day of the
  under 21 match or up to two days later, its players stay at home. The original only checked this correctly for the
  first club. For every other club, it began to look at the date of the last match that it had found, instead of the
  date of the under 21 match. So it looked too far ahead and missed matches. `--keep-bug=wrong-day-for-under-21`
  restores it.

- ●○○ **The under 21 team gets one new player for each that it loses.** When the first team of a country needs
  somebody, it can take him from the under 21 team, which then calls up another one. After the first of them the
  original also called up one for everybody else who came to the first team, wherever they came from.
  `--keep-bug=extra-youngsters` restores it.

- ●○○ **Players stay on the lists of their clubs when their country gets a new manager.** A club can list a player for
  transfer or for loan, and a player can ask to go. When his country had called him up and then got a new manager, the
  original forgot all that. `--keep-bug=unlisted-internationals` restores it.

- ●○○ **Players don't get restless because their country has them on its shortlist.** When a club has a player on its
  shortlist, his morale goes up and down more, and he complains sooner when he doesn't play. The original also did this
  when the manager of his country put him on the shortlist, although a country can't buy anybody.
  `--keep-bug=unsettling-countries` restores it.

### Awards and records

- ●●○ **One good evening does not make a European Footballer Of The Year.** If a player has fewer than eight
  matches in Europe or for his country, only a part of his average rating there should count. The original
  counted all of it, and did not count his matches in the league. `--keep-bug=rare-european-matches` restores
  it.

- ●○○ **The Fair Play Award goes to a fair club.** The original gave it to the club whose players had the most
  disciplinary points. `--keep-bug=foul-play-award` restores it.

### Competitions

- ●●● **A champion that goes up gets the money for that too.** When a club is certain of promotion, it gets
  money for the higher division, such as £5,000,000 for the Premier League. The original did not pay it if the
  title was certain first, or on the same day. If promotion was certain first, the club got the money, but the
  title did not count for its manager. Now there are both, whichever comes first. `--keep-bug=unpaid-champions`
  restores it.

- ●●○ **Anderlecht may play in Europe in 1998.** The original bans the club for a year, as UEFA had done. But
  the ban was overturned in 1998, after the game had come out, and Anderlecht played in the UEFA Cup.
  `--keep-bug=anderlecht-ban` restores the ban. Even then, one mistake of the original is gone. If Anderlecht
  had just won the Cup Winners' Cup or the UEFA Cup, it let them defend it, and left out another club instead.
  If they had won the Champions League, it looked for that other club forever, and the game stood still. If you
  add `--keep-bug=banned-holder-plays`, they may defend the first two again.

- ●●○ **The game goes on after 2026.** The original ended with that season: `Championship Manager 97-98 has been
  running for around 30 seasons`. It has a list of the countries that hold the World Cups until 2026, and the
  European Championships until 2024. For later ones the host is drawn. It can be a country from that list, or
  any other with three large grounds, but none that held one of the last three.

- ●●○ **Friendly matches between countries are played on the right ground.** When a country looks for an opponent, it
  goes through many others and works out who would be at home against each of them. The original then used the result of
  the last one that it had looked at, and not of the one that it chose. It also mixed up home and away when it asked the
  others whether they want to play. So those that had to travel agreed too easily, and those at home not easily enough.
  `--keep-bug=mixed-up-hosts` restores both.

- ●●○ **The clubs of Scotland's Premier Division get their money.** At the end of a season, each club gets £250,000 for
  having played there, and so does a club that goes up into it. The original paid this to the First Division, and the
  Premier Division got nothing. This also affects wages, because a club offers more when it expects more money from its
  league. `--keep-bug=wrong-scottish-money` restores it.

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

- ●●○ **France's second division has a break in winter.** Nobody should play there from 20 December to 8
  January. The original kept these days free for the first division twice, so the second one played on. In a
  game that you have begun already, this changes with the next season. `--keep-bug=no-french-break` restores it.

- ●○○ **The history of a competition keeps all its years.** The original only had room for the last twenty
  winners.

- ●○○ **Clubs and awards keep all their seasons.** The pages about the past of a club, and those about the
  awards of earlier seasons, had room for fifteen. When a game lasted longer, the first ones were forgotten.

- ●○○ **The managers of the month are remembered.** The original forgot them when a season ended. Now buttons on
  their page lead to those of earlier seasons.

- ●○○ **There is room for 98 saved games.** The original had room for seven. Now there are more pages of them.

- ●○○ **A club that comes into the lowest division knows what it can pay.** Each club has a limit for the wages
  of new players. For a club that came up into the lowest division, the original worked it out from the club that
  had gone down. After that it moves a little every day, so it was wrong for some months.
  `--keep-bug=limit-of-relegated` restores it.

- ●○○ **There are league matches on New Year's Day.** England and Scotland play on holidays. The original knew the
  Monday after a New Year's Day on a weekend, but it forgot the day itself. `--keep-bug=no-new-years-day` restores it.

- ●○○ **Winning the title in a play-off in Portugal counts once.** If two clubs finish level on points at the top,
  they play one more match for the title. The original also treated that match as a cup final. So the winner got a cup
  as well as the league, and the board was pleased twice. Italy has the same kind of match, and there it was right.
  `--keep-bug=portuguese-title-cup` restores it.

### Saved games

- ●○○ **When you restore a game, it still knows the dearest transfer of the world.** The original saved it, but
  after restoring it was always Alan Shearer's again. So the news called a transfer a world record when it was
  not one. `--keep-bug=forgotten-record-transfer` restores it.

### Matches

- ●●● **A foul counts for the player who committed it.** The original added the tackle to the player with the
  same number on the other side. And when players had a ban coming, they should have been more careful, but in
  matches that nobody watches they were not. `--keep-bug=wrong-fouler` restores both.

- ●●● **A match goes the same way whether somebody watches it or not.** In the original each comment on the page
  changed the luck of the match, and the game played another match of the day while you read it. So you could
  change who scored when you hurried the comments with the space bar. When a team has too few players, the game
  makes some up. The original could lose them while you read, probably because of that other match, and then it
  crashed. When somebody looked at the ratings, players who had gone off kept theirs from that moment. Now the
  comments have a luck of their own, the other matches come afterwards, and everybody is rated anew each time.
  `--keep-bug=watched-matches-differ` restores all that, but not the crash.

- ●●● **A match does not wait for ever for a team that is too small.** A team needs at least eight players. If you had
  fewer who could play, because the others were injured or with their countries, the original asked you for a team again
  and again. This happened when your squad was full, as then nobody is made up for the match. Now the game tells you and
  decides the result, as it does for teams of the computer.

- ●●● **Somebody always takes a corner.** In a new game you may not have chosen anybody for corners. If you
  played away and the No. 16 of the home team had come on, the original could then find nobody, and the same
  corner was taken over and over again.

- ●●○ **The left side of a team is like the right one.** The original has numbers for how often a player is in
  each part of the pitch. It looked beside the list for the part around the own goal. So the left-back was there
  far more often than anybody but the goalkeeper, and took about a quarter of the goal kicks. When somebody ran
  to another place during a match, that also cost more strength at the left than at the right. Now both sides
  are the same. `--keep-bug=leaning-left` restores both.

- ●○○ **A big home crowd always makes the visitors play worse.** The more home fans there are, the more the visiting
  players suffer from the pressure. But when far more home fans wanted to come than the ground holds, as at a European
  final, a number in the original went below zero. Then the visitors played better than they do at home.
  `--keep-bug=hushed-crowd` restores it.

- ●○○ **A team can score more than 15 goals.** When a team scored 16 goals, the original's list of results had
  -16. If that was the first of two legs, the team began the second one 16 goals behind.

- ●○○ **When a shoot-out is long, the report still has the whole match.** The original has room for 40
  incidents. When there were more, it wrote over the first ones, so goals of the match were missing. This
  happened with 6 goals and 35 penalties in the shoot-out, for example.

### Display

These mistakes did not change the game, but a page or the news said something wrong or lacked something.

- ●●○ **When a club offers its players in exchange for yours, the page names that club.** The original wrote the
  name of your club above the list, such as `Arsenal will exchange any of the following`. So it looked as if you
  were offering these players. `--keep-bug=wrong-exchange-club` restores it.

- ●●○ **The game says correctly when the clause for big clubs applies.** With a `Big-Club Release Clause` a player may
  go to a much bigger club, and he may do so from the day when he signs. The original explained that the clause does not
  apply during the first year of the contract. But it always did, and the makers wrote with their last patch that they
  want it so. `--keep-bug=wrong-clause-warning` restores the explanation.

- ●○○ **When a player moves for free by the Bosman rules, the news says who he is and where he goes.** The
  original left that sentence out, and began with the rules. `--keep-bug=cut-bosman-news` restores it.

- ●○○ **The game tells you when clubs may sign players again.** After the transfer deadline, clubs have to wait
  until 21 May. The original has a message for that day, but a mistake kept it from ever appearing. In Spain,
  clubs may also sign players again on 1 January, and that was the only time when the message appeared. Now you
  get it on both occasions. `--keep-bug=silent-reopening` restores it.

- ●○○ **The monthly lists of transfers show the right year.** These lists go back twelve months. If you press
  `Month >>` in March 1998, you come to April 1997, the oldest month in the list. The original showed the same
  transfers, but called the month April 1998. `--keep-bug=wrong-transfer-year` restores it.

- ●○○ **A `T` behind a fee always means that a tribunal has set it.** You see these fees in a player's `Career
  History`. The original also wrote the `T` when a player had moved as part of the price for another one,
  although no tribunal was involved. `--keep-bug=exchange-by-tribunal` restores it for the transfers from then
  on.

- ●○○ **A player's career stays his own.** If you opened other players from the page of his options and came
  back to his career, the original showed you the career of the last one.

- ●○○ **There are words for every length of an injury.** When somebody was out for exactly 285 days, the
  original said whatever it had said last, such as `will be out for Sharpe`. Now it is `about nine months`.

- ●○○ **When you signed a player too late for a competition, the game says so.** If he joined after its
  deadline, he cannot play in it. The original has a message for that, but when you named him, it said that he
  was cup tied. `--keep-bug=late-signings-cup-tied` restores it.

- ●○○ **When a country gets a manager, its Football Association appoints him.** The original had that news, but
  always showed the news for clubs: `The England directors have appointed`. `--keep-bug=directors-of-country`
  restores it.

- ●○○ **When a country sets a record in July, you see the right year.** A World Cup goes on into the July after
  the season began. If a country had its biggest win, its biggest defeat or the most goals in a match then, its
  page showed a year that was one too early. `--keep-bug=forgotten-july` restores it.

- ●○○ **The news about a draw does not name a round that does not exist.** When countries are drawn into groups
  for the European Championship, the original called this the `Euro Championship Qualifying Series Area Final,
  L2 draw`. Now it is just the `Euro Championship Qualifying Series draw`.

- ●○○ **Above friendly matches you read `Fixtures` or `Results`.** Friendly matches have no rounds. But the
  original took a name from another list, and wrote `Area Final, L2 Results` above those of clubs.

- ●○○ **Juventus and Dortmund have their own fans.** When one of them won its league, you saw a photo with the fans of
  the other. `--keep-bug=mixed-up-photos` restores it.

- ●○○ **The Dutch Cup has a `Draw` button.** Other cups have one too, but the original forgot it here.
  `--keep-bug=no-dutch-draw` restores it.

- ●○○ **A competition's button on the page of a squad always works.** In the original it did nothing when two
  competitions were open. `--keep-bug=dead-competition-button` restores it.

- ●○○ **A player's own page has words for the worst form and morale.** It says `Very Poor` and `Very Low`. The original
  showed `-`, as if nobody knew. `--keep-bug=nameless-mood` restores it.
