# Differences from the original

What a player of the original could notice, one entry each: what happens now, what the original did,
why it changed, and the setting that restores it if there is one.

## Controller

- **The game can be played with a game controller.** The original only knew mouse and keyboard. The
  directions jump from button to button on the screen and the left stick moves the pointer. A and X are
  the left and right mouse buttons; hold A while moving to drag. B and Start press the screen's Done, or
  leave a page without buttons, such as the logos.
  While typing, up and down change the letter, right adds one, left deletes one, A accepts and B cancels.
- **What the controller has selected glows.** The pointer is small, and hard to find when it jumps. The
  glow begins when the controller is used, and ends when the mouse is moved. With the directions, something
  is selected on every page. The pointer does not jump for players who move it with the stick.
  `--no-glow` leaves the glow out.

## Mouse

- **The `-` and `+` buttons count again and again while they are held.** They change prices, wages, contracts
  and the skills in a search. The original wanted a click for each step. A controller's A button does the same.

## Keys

- **`*` ends the game, and the last quiet moment is kept.** The original ended at once without saving, even
  while typing a name. Now `*` is a letter there, and so is `&`, which wrote a file into the game's folder.

- **`Print` does nothing.** On league tables and some other pages the original printed on a printer.
  There is none now, and like the original without one, the game just goes on.

## Squad

- **A player who loses his shirt number shows `---` like the others without one.** The original wrote a
  shorter `--` until the page was opened again.

## Players

- **The worst form and morale have their names.** A player's own page shows `Very Poor` and `Very Low`, as
  the page of his team does. The original wrote `-` there, as if nobody knew.
  `--keep-bug=nameless-mood` restores it.

- **Juninho has a past.** The original did not find the careers of players with a single name, such as
  his or Paulinho Santos's, although it has them. It takes a new game to see them.
  `--keep-bug=lost-careers` restores it.

- **Three more players have a past.** The game's file has a wrong year for the last season of Giovanni
  Stroppa, Alex Visentin and Simon Stewart. For the original the years of a career end where one is
  missing, so that it showed nothing of what the first two did, and Stewart's season was in 2098. Now it
  is the one after the season before it. It takes a new game to see them, or one that is imported.
  `--keep-bug=wrong-career-years` restores it.

- **There are words for every length of an injury.** For somebody who was out for exactly 285 days, the
  original said whatever it had said last, such as `will be out for Sharpe`. Now it is `about nine months`.

- **A player's career stays his own.** Whoever opened other players from the page of his options, and came
  back to his career, saw that of the last one in the original.

- **The career has no empty last page.** In the original one came after each career that fills its pages,
  such as one of twelve seasons, with nothing but the total.
  After one of thirty seasons there were several: the original counted on in whatever lay behind it.
  `--keep-bug=empty-career-page` restores it.

- **A career keeps all its seasons.** The original had room for thirty, and forgot the first ones of
  whoever played for longer, such as Ray Wilkins, who begins with thirty. Then the total was less too.

- **The page of a player shows at once how he takes the news.** If he was put on the transfer list from
  there, the original showed his morale from before until the page was opened again.

- **Players between 27 and 30 are judged by what they show.** How good a player seems to other clubs
  includes how much better known he is about to be. For these ages the original forgot to say how much,
  and took whatever number was left in its memory: mostly none, but for some the most there is, and
  not the same every day. Now it is none for all of them.

- **All skills count for how good a player seems.** The game keeps a number for that. Prices, wages and the
  clubs that want a player depend on it. The original skipped each skill that can lower the number as much
  as raise it. So stamina never counted, and pace counted for few. Passing, tackling, creativity and
  positioning did not count for midfielders. Now David Beckham seems better than before, and Claudio Reyna
  seems worse. `--keep-bug=ignored-skills` restores it.

- **An old player who becomes a manager is as good as he was a player.** When a manager retires, a
  former player may come for him. The original took how well he judges and motivates from the record
  behind that of the last player, where nobody is, so that only luck decided.
  `--keep-bug=strangers-skills` restores it.

## Tactics

- **A button held while the page opens does not click there.** The original took it for a second click.

## Transfers

- **`Month >>` shows the right year.** The lists hold the last twelve months, so after this month come
  those of last year. The original wrote this year behind them, as if they were still to come.
  `--keep-bug=wrong-transfer-year` restores it.

- **The search finds the ages on its button.** In the original `Age 15-19 yrs` found players up to 21,
  `15-24` those from 19 to 25, `20-29` up to 30 and `25-29` up to 32.
  `--keep-bug=wrong-search-ages` restores it.

- **A player who was a part of the price for another one has no `T` in his career.** The original
  wrote it behind what he was worth, as if a tribunal had set the fee. `--keep-bug=exchange-by-tribunal`
  restores it for the transfers from then on.

- **`Cancel` leaves an offer as it was.** Whoever adjusted a bid and then cancelled had changed it all
  the same in the original: the money and the exchange players, without the other club being asked.
  `--keep-bug=kept-cancelled-offers` restores it.

- **The list of players whom a club would exchange names that club.** The original wrote the name of
  one's own club there, as if it had to give the players away.
  `--keep-bug=wrong-exchange-club` restores it.

- **The news of a free transfer by the Bosman rules says who moves, and where to.** The original left
  that sentence out, and began with the rules.
  `--keep-bug=cut-bosman-news` restores it.

- **Managers hear in May when clubs may change players again.** The original has this news too, but
  shows it only in Spain at New Year: on May 21st, when the ban ends everywhere, it took the day before
  for a day without a ban already. `--keep-bug=silent-reopening` restores it.

- **While `Remove` is on, a click on a name in the shortlist only asks about removing him.** If another
  page had been open in between, the original showed the player's own page first.

- **Nobody without a name asks for the wage of a star.** A player without a club is forgotten a little
  more each week. When nothing was left of his reputation, the original could not count further down, and
  took him for one of the best in the world: he asked for a fortune, and hardly a club would have him. In the
  same way some young players with no future asked for a long contract, although such players want a
  short one. `--keep-bug=overflowing-demands` restores both.

- **Clubs know what a player of 27 to 30 is worth to them.** A club that looks for players adds something
  for a young one and takes something off for an old one. For the years between (to 32 for goalkeepers)
  the original forgot to set the number, and used whatever was left in memory. Now it falls evenly from
  one to the other. `--keep-bug=forgotten-prime` leaves the age of these players out.

## New games

- **`No` to losing the game in a slot just leads back to the leagues.** The original then said that the
  hard disk was full. `--keep-bug=wrong-space-message` restores it.

- **The title above the slots is `English Game`.** The original forgot the space: `EnglishGame`.
  `--keep-bug=joined-game-title` restores it.

- **`Shortlisting` names only some of the clubs.** While the clubs plan a season, the page showed each of
  them. Showing them now takes far longer than their planning, so every twentieth is shown. A new game
  that is made without the original needs a moment for all of it, and shows none.

- **Sporting Lisbon has won its cups.** Among the past winners of a competition the original named Sporting
  Lamego, a small club, in the place of Sporting Lisbon, Emden in the place of the
  Stuttgart Kickers, and `Minor Team` for Wolfsburg, Marítimo and once Vitória Guimarães. Lamego was
  also the great rival of Benfica and Porto. It takes a new game to see them; the rivals are right
  after restoring too. `--keep-bug=mixed-up-clubs` restores it.

## Balance

- **Pay rises after a success can be as large as they were meant.** Some contracts promise a rise for a trophy
  or a promotion. It was meant to follow the standard of the competition, up to £8,000 a week for the Champions
  League. A slip in the original made it £100 every time, and the balance of the game rests on that. So this
  stays by default. `Game Options` in the first menu lets a new game begin with full rises.

## Managers

- **A manager who came this summer gets time.** The original means to give one 40 matches before the
  board judges him, but looked for the day when he took over a country's team. So a new game treated
  all managers of clubs as if they had been there for long. `--keep-bug=mixed-up-start-dates`
  restores it.

- **Much success does not cost a manager the job.** Each success makes a board more patient. When there
  was a lot of it, the original could not count that far. The board of a club was then less content with
  the manager than before, and that of a country could be furious and part with the one who had won most.
  `--keep-bug=overflowing-trust` restores both.

- **Place 111 in a table is the `111th`.** The original wrote `111st`, `112nd` and `113rd`.
  `--keep-bug=wrong-place-endings` restores it.

- **`Yes` keeps a player whom another club wants as its player-manager.** The question is `Refuse the
  approach ?`, but the original took `Yes` for letting him go and `No` for refusing. If the player had a
  clause that lets him leave to become a manager, and the club had insisted on keeping him, it asked the
  same and gave no choice: he always went. `--keep-bug=wrong-approach` restores it.

- **The manager of a country is appointed by its Football Association.** The original had that news, but
  always showed the one for clubs: `The England directors have appointed`.
  `--keep-bug=directors-of-country` restores it.

- **Any number of people can join over the years.** The original had room for 400 managers and begins with
  380 of its own. Whoever has retired keeps a place, so after 19 people it said `There is no space to add
  any more managers`. No more than sixteen can still play at the same time.
  `--keep-bug=no-space-for-managers` restores it.

- **Nobody loses the job because somebody else retires.** The database has two managers for some clubs, such as
  Neville Southall and Chris Kamara at Stoke City. Only the first one leads the team. When the other one
  retired, the original took the job from whoever led it by then, and wrote that they had retired from
  football. It could be a person who plays. `--keep-bug=mistaken-retirement` restores it.

- **A manager's career keeps all its events.** The original had room for 500, and forgot the first ones.

- **Somebody who joins the game begins afresh.** After somebody else had left it, the original gave the
  next one who joined their place in the list with all that was in it: what they had looked for in the
  search, and, if they had been on holiday, that too, so that the computer led the new team.

## National squads

- **A club keeps its young players if it has a match within two days of the one of the under 21 team.**
  The original looked for the match of each club from where its search for the last club had ended, so
  that later and later days counted, and players came whose clubs needed them.
  `--keep-bug=wrong-day-for-under-21` restores it.

- **A match against Trinidad and Tobago is one match.** The original took the name for those of two
  opponents: `squad to play Trinidad and Tobago`, without the name of the competition.

## Awards and records

- **The Fair Play Award goes to a fair club.** The original gave it to the club whose players had the
  most disciplinary points. `--keep-bug=foul-play-award` restores it.

- **One good evening does not make a European Footballer Of The Year.** Who has played fewer than eight
  matches in Europe or for his country should get only a part of his average rating there. The original
  counted it in full, and his matches in the league not at all. `--keep-bug=rare-european-matches`
  restores it.

- **A record that a country sets in July has the right year.** A World Cup goes on into the July after
  the season began, and the page about a country put its biggest win, its biggest defeat and the most
  goals in a match a year too early then. `--keep-bug=forgotten-july` restores it.

## Competitions

- **Anderlecht do not play in Europe in 1998.** They are banned, and the game says so. Yet if they had
  just won the Cup Winners' Cup or the UEFA Cup, the original let them defend it, and left out another
  club instead. If they had won the Champions League, it looked for that other club forever, and the
  game stood still. `--keep-bug=banned-holder-plays` restores the first of these.

- **A draw is not said to be for a round that it has nothing to do with.** When the groups of the
  European Championship qualifiers are drawn, their rounds have no names yet. The original then spoke of
  the "Euro Championship Qualifying Series Area Final, L2 draw".

- **The way of a country through its qualifiers begins at its first place.** The places after matches
  before the game began are not known. The original drew a line to the first known one from wherever it
  had drawn last, such as from the edge of the page, and gave the way the color of that.

- **The history of a competition keeps all its years.** The original had room for the last twenty winners.

- **The button of a competition on the page of a squad always works.** In the original it did not when
  two pages of competitions were open already, one behind the other.
  `--keep-bug=dead-competition-button` restores it.

- **The game goes on after 2026.** The original ended with that season: `Championship Manager 97-98 has been
  running for around 30 seasons`. It also chose no hosts for the tournaments after it. The countries that held
  them from 2002 on do so again, in the same order.

- **The Dutch Cup has a `Draw` button too.** The main cup of each other country had one in the original.
  `--keep-bug=no-dutch-draw` restores it.

- **The page of friendly matches is headed `Fixtures` or `Results`.** The original wrote
  `Area Final, L2 Results` above those of clubs, which it had from another list, as they have no rounds.

- **Friendly matches between countries are played where they should be.** A country looks at many others,
  and works out for each who would be at home. The original then took what it had worked out for the last
  one it looked at, not for the one it had chosen. It also asked each country whether it wants to play as if
  the match were on the other's ground. So those that would have to travel agreed too easily, and those at
  home not easily enough. `--keep-bug=mixed-up-hosts` restores both.

## Files

- **The game's own folder is never changed.** Saves and everything else that is written go to the
  app's save folder. The original wrote next to its own files.

- **There is an autosave.** The original lost everything since the last save. Now the game in progress is
  also kept every five minutes, after each save and when the program ends, apart from the player's own
  saves. "Restore Game" offers it beside them, with the day it is from. It goes on from the last main menu
  or the last step of a day, so that a match that was not over is played again. It is not offered when
  something else has been saved in its place since.

- **Games of the original can be imported.** `Import Game` on the first menu looks in the app's own
  folder and in your copy of the game, or in any other folder, which is only read. It takes games of
  versions 2.81 and 2.93, of both programs, puts them in a slot and goes on with them. Version 2.81 did
  not know the most that each club pays a player, so that begins anew. Each program of the original only
  opened its own games.

- **Restoring a save keeps everyone's name, however many there are.** The original loses the names past
  number 32767: a manager or player with one comes back without it. The official game has some 31,300
  names, so it takes a bigger database to see this.

- **The dearest transfer of the world is remembered in a saved game.** The original saved it, but after
  restoring it was always Alan Shearer's again, so that the news called a transfer a world record that
  was not. `--keep-bug=forgotten-record-transfer` restores it.

## Window

- **Photos are smoothed.** The original drew 640x480 pixels. The window draws the same page at its own
  resolution: photos are smoothed, slanted lines are straight, and text keeps the game's own pixel
  fonts. Pages no longer fade in and out. F9 changes between this and the original's own pixels.
- **The picture is scaled to the window, always 4:3.** F11 or Alt+Enter fills the screen, and F12
  saves a picture. On a Mac, sizes between whole steps keep the light of thin letters;
  `--light-mixing=0` to `1` says how far.
- **A page appears when it is finished.** The original drew straight onto the screen, so that its
  drawing could be seen. When it computes for longer than a tenth of a second, what it has drawn so far
  is shown.
- **A busy pointer appears while the original computes.** It used to leave its arrow standing still.

## Matches

- **A foul counts for the player who committed it.** The original added the tackle to the player with
  the same number on the other side. And in matches that nobody watches, no player was more careful
  because he already had a ban coming. `--keep-bug=wrong-fouler` restores both.

- **A crowd too big for its ground is loud.** If more home fans wanted to come than the ground holds,
  as at a European final, the original's count went below zero, and the visitors played better than
  at home. `--keep-bug=hushed-crowd` restores it.

- **A match goes the same way whether somebody watches it or not.** In the original each comment that
  is shown changes the luck of the match, and while it stays on the page another match of the day is
  played: so the space bar, which hurries the comments, decided over goals. Players who went off kept
  the rating of the moment when somebody looked. Now the comments have a luck of their own, the other
  matches come afterwards, and everybody is rated anew each time. `--keep-bug=watched-matches-differ`
  restores all that.

- **A player who was signed too late is said to be so.** Whoever joined his club after the deadline of a
  competition cannot play in it. The original has a message for that, but told the manager who named
  him that he is cup tied. `--keep-bug=late-signings-cup-tied` restores it.

- **Somebody always takes a corner.** In a new game a person may not have named anybody for it. The original
  could then take nobody, for an away team once the No. 16 of the home team had come on, and the same
  corner was taken over and over again.

- **A comment goes without a trace.** After a long one the original left a thin black line at the right
  edge. `--keep-bug=comment-traces` restores it.

- **Namesakes in a team can always be told apart.** Where two wear a shirt the page of tactics and the
  comments give the whole names. The original has some family names twice in its list, took the two for
  different ones, and showed `Hughes` for both.
  It also left out the first names of some whom a manager brought on or took off, since it looked for
  namesakes while it was still changing the team.

- **A player without a first name keeps his name beside a namesake.** Pages about a match put one letter
  of the first name before the second one if two in a team have the same. Without a first name the
  original left the whole name empty.

- **A report tells all of a match with a long shoot-out.** The original has room for 40 incidents, and
  then writes over the first ones, so that goals of the match were missing. With 6 goals, 35 penalties
  in the shoot-out were too many.

## Without the original

The port runs without the original, and these come with that. They have no setting.

- **A report spells each name as its owner does.** The original keeps a name once for all who have it,
  whatever the capitals. So in the reports of matches `de Souza` became `De Souza` if somebody else had
  been written like that before.

- **The Coupe de France has its photo.** The page about its winner is meant to have one behind it. Its
  name fills all the room that the original has for it, so that the original never finds the file.

- **The report of another team's match shows its ground.** When a team has named players of yours, you
  can read the report of its match. The original left any photo behind it that was there before.

- **No bar shows how far the end of a season is.** The original had to work so long for it that it
  showed one. It takes about half a second now.

- **A report never leads to a namesake.** When a player leaves the game somebody else gets his number.
  If that one happens to have the same name too, the original opened his page from the old reports.
