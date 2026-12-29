## What happens when a match is over: in its table or cup, and with the money.

import std/[options, sequtils]
import ../../sim/[games, teams]
import ../../sim/competitions/[cup_draws, outcomes, standings]
import ../../sim/countries/tournaments
import ../../sim/matches/[match_verdicts, matches]
import ../../ui/[board_news, competition_news, display, languages, match_news]
import ../../world/record_books
import ../doors
import ../matches/arranging
import organizer

# --- Match results ---
# What happens when a match is over: the result goes into the table, or somebody goes on in the cup
# and somebody is out; then both teams hear what it was worth.

type Meeting = object
  ## A match by who has won it.
  match: Match
  cup: CompetitionId
  winner, loser: ClubId

const
  clubPhotos = [("Juventus", "gen_3.pcx"), ("Dortmund", "gen_2.pcx"),
                ("Borussia MGB", "ger_1.pcx")]
  nationPhotos = [(scotland, 0, "gen_4.pcx"), (england, 0, "int_10.pcx"),
                  (england, 2, "gen_5.pcx"), (italy, 0, "int_2.pcx"),
                  (netherlands, 0, "gen_8.pcx"), (germany, 0, "int_16.pcx")]
    ## by the place of the team among those of its country
  oldRivalsPhoto = "int_11.pcx" ## when Germany beats England
  yearsToPrepare = 4 ## for the host of a tournament
  placedTeams = 4 ## in the League Cup of Germany

proc pay*(organizer: Organizer; display: Display; team: ClubId; prize: Prize) =
  ## Give a team money that it has won.
  if organizer.game.isLedByHuman(team): display.tell(organizer.game.tellPrize(team, prize))
  organizer.game.clubs[team].take(prize)

proc tellBoard(organizer: Organizer; display: Display; team: ClubId; change: int;
               event: string) =
  ## Let the board of a person say what it thinks of something.
  let comment = organizer.game.commentOnEvent(team, change, event)
  if comment.isSome and organizer.game.isLedByHuman(team): display.tell(comment.get)

proc countInTable(organizer: Organizer; display: Display; match: Match) =
  ## Count a match of a league or of a group.
  let id = match.competition.get
  let goals = [match.teams[homeSide].goals, match.teams[awaySide].goals]
  template competition: untyped = organizer.game.competitions[id]
  for side, team in match.teams:
    let club = team.club.get
    let place = organizer.planner.findPlace(club, id)
    if place.isNone: raise newException(ValueError, "a team is not in the table it plays for")
    template table: untyped = organizer.tableOf(id, place.get.group)
    table.noteResult(club, goals, side)
    if competition.kind == league:
      var book = organizer.world.readSeason(club)
      book.league.noteTable(table.findLine(club).get)
      organizer.world.storeSeason(club, book)
  let money = organizer.campaign(id).pointMoney
  if money == 0: return
  for side, team in match.teams:
    let points = goals.pointsFor(side, competition.pointsPerWin)
    if points > 0:
      organizer.pay(display, team.club.get, Prize(
        reason: wonPoints, amount: float(points) * money, competition: id, points: points,
        matchRound: match.round))

proc arrangeReplay(organizer: Organizer; display: Display; match: Match) =
  ## Let the two play again, at the other one's ground.
  let teams = [match.teams[awaySide].club.get, match.teams[homeSide].club.get]
  organizer.planner.arrange(display, Arrangement(
    start: organizer.game.dayOfReplay(match),
    proposal: Proposal(competition: match.competition.get, round: match.round + 1, teams: teams)))

proc isLeagueCupOfGermany(organizer: Organizer; cup: CompetitionId): bool =
  ## Its few teams are not drawn: it goes by the places in the list of those who take part.
  organizer.game.leagues[germany].isPlayed and cup == organizer.game.famous[germanLeagueCup]

proc settleTies(organizer: Organizer; meeting: Meeting) =
  ## Keep the winner where the teams of the next round come from.
  var ties = organizer.tiesOf(meeting.cup)
  for tie in ties.mitems: tie.settle(meeting.winner, meeting.loser)
  organizer.keepTies(meeting.cup, ties)

proc noteLoser(organizer: Organizer; meeting: Meeting) =
  ## Those who lose early in the Champions League go on in the UEFA Cup.
  const lateEntry = 2
  let uefa = organizer.game.famous[uefaCup]
  if meeting.cup == organizer.game.famous[championsLeague] and
      organizer.game.competitions[uefa].currentRound == lateEntry:
    organizer.addEntrant(uefa, meeting.loser)
  organizer.noteLoser(meeting.cup, meeting.loser)

proc choosePhoto(organizer: Organizer; meeting: Meeting; photo: string) =
  ## Take the photo of the cup or, if there is one, of the winner.
  if photo != "": organizer.choosePhoto(photo)
  for (name, file) in clubPhotos:
    if organizer.findTeamNamed(name) == some(meeting.winner): organizer.choosePhoto(file)
  let leagues = organizer.game.leagues
  for (country, place, file) in nationPhotos:
    if leagues[country].nations[place] == meeting.winner: organizer.choosePhoto(file)
  if [meeting.winner, meeting.loser] == [leagues[germany].nations[0], leagues[england].nations[0]]:
    organizer.choosePhoto(oldRivalsPhoto)

proc payWinners(organizer: Organizer; display: Display; meeting: Meeting; amount: float;
                isShared: bool) =
  if amount == 0: return
  let prize = if isShared:
      Prize(reason: sharedTitle, amount: amount * 0.5, competition: meeting.cup)
    else: Prize(reason: wonTitle, amount: amount, competition: meeting.cup)
  organizer.pay(display, meeting.winner, prize)
  if isShared: organizer.pay(display, meeting.loser, prize)

proc noteEndings(organizer: Organizer; meeting: Meeting; isShared: bool) =
  ## Write into the books of both who has won.
  for (team, ending) in [(meeting.winner, winners),
                         (meeting.loser, if isShared: winners else: runnersUp)]:
    var book = organizer.world.readSeason(team)
    template finish: untyped = book.cups[int(meeting.cup)]
    finish = CupFinish(season: finish.season, ending: ending)
    organizer.world.storeSeason(team, book)

proc listPlannedHosts(organizer: Organizer; isWorldCup: bool): seq[ClubId] =
  listPlannedHosts(isWorldCup).mapIt(organizer.findCountryNamed(it))

proc chooseHost(organizer: Organizer; display: Display; cup: CompetitionId) =
  ## After a tournament it is decided where the one four years later is held.
  let year = organizer.game.today.get.year + yearsToPrepare
  let isWorldCup = cup == organizer.game.famous[worldCup]
  let planned = findPlannedHost(year, isWorldCup)
  let host =
    if planned.isSome: organizer.findCountryNamed(planned.get)
    else: organizer.game.drawHost(isWorldCup, organizer.listPlannedHosts(isWorldCup),
                                  organizer.campaign(cup).finals.filterIt(it.host.isSome)
                                    .mapIt(it.host.get), organizer.random)
  organizer.game.competitions[cup].host = some(host)
  display.tell(organizer.game.tellHost(cup, year))

proc celebrate(organizer: Organizer; display: Display; meeting: Meeting) =
  ## The final is over.
  let (cup, winner) = (meeting.cup, meeting.winner)
  let photo = organizer.campaign(cup).photo
  let isShared = meeting.match.leadOf(homeSide) == 0
  organizer.keepHistory(cup, winner, meeting.loser, hasFinal = true, isShared)
  organizer.choosePhoto(meeting, photo)
  display.tell(organizer.game.tellTrophy(cup, winner))
  organizer.noteEndings(meeting, isShared)
  organizer.payWinners(display, meeting, organizer.campaign(cup).winnerMoney, isShared)
  let outcome = organizer.game.winCup(winner, cup, organizer.random)
  organizer.tellBoard(display, winner, outcome.confidence,
                      tr("winning the {competition}", context = "We are delighted at ...",
                         competition = organizer.game.competitions[cup].name))
  organizer.noteInCareer(winner, wonCompetition, @[int(cup)])
  if cup in [organizer.game.famous[europeanChampionship], organizer.game.famous[worldCup]]:
    organizer.chooseHost(display, cup)

proc goOn(organizer: Organizer; display: Display; meeting: Meeting; teamsLeft: int) =
  ## The winner reaches the next round.
  let (cup, round, winner) = (meeting.cup, meeting.match.round, meeting.winner)
  let outcome = organizer.game.winTie(winner, cup, organizer.expectedPlaceOf(winner, cup),
                                      teamsLeft)
  organizer.tellBoard(display, winner, outcome.confidence,
                      tr("the {round} win", context = "We are pleased at ...",
                         round = organizer.game.nameStage(meeting.match)))
  organizer.noteInCareer(winner, reachedRound, @[int(cup), round])

proc goOut(organizer: Organizer; display: Display; meeting: Meeting; teamsLeft: int) =
  let (cup, round, loser) = (meeting.cup, meeting.match.round, meeting.loser)
  let outcome = organizer.game.goOut(loser, cup, organizer.expectedPlaceOf(loser, cup), teamsLeft,
                                     organizer.random)
  organizer.tellBoard(display, loser, outcome.confidence,
                      tr("the {round} exit", context = "We are disappointed at ...",
                         round = organizer.game.nameStage(meeting.match)))
  organizer.noteInCareer(loser, leftCup, @[int(cup), round])

proc settleCup(organizer: Organizer; display: Display; match: Match;
               consequence: Consequence) =
  ## A cup goes on after a match that may have decided something.
  let meeting = Meeting(match: match, cup: match.competition.get,
                        winner: match.teams[match.winner].club.get,
                        loser: match.teams[match.winner.other].club.get)
  let isByPlaces = organizer.isLeagueCupOfGermany(meeting.cup)
  if isByPlaces: organizer.putFirst(meeting.cup, meeting.winner, meeting.loser, placedTeams)
  if consequence == needsReplay:
    organizer.arrangeReplay(display, match)
    return
  if not isByPlaces: organizer.settleTies(meeting)
  organizer.noteLoser(meeting)
  if consequence == winsPlayoff: return
  let waiting = organizer.contendersOf(meeting.cup).len
  let teamsLeft = organizer.game.competitions[meeting.cup].teamsLeft - waiting + waiting div 2
  if consequence == winsCup: organizer.celebrate(display, meeting)
  else: organizer.goOn(display, meeting, teamsLeft)
  organizer.goOut(display, meeting, teamsLeft)

proc judge(organizer: Organizer; display: Display; match: Match; side: MatchSide) =
  ## What a team, its board and its manager get out of the match itself.
  let id = match.teams[side].club.get
  template game: untyped = organizer.game
  if game.countsForCountry(match.competition.get):
    template season: untyped = organizer.world.clubAnnals[id].europeanSeasons[0]
    inc season.matches
    season.points += game.pointsForCountry(match, side)
  let verdict = game.judge(match, side)
  game.noteForm(match, side)
  game.clubs[id].changeConfidence(verdict.confidence)
  if match.isWorthTelling(side) and game.isLedByHuman(id):
    let comment = game.commentOnResult(id, verdict.change, game.describeResult(match, side))
    if comment.isSome: display.tell(comment.get)
  let shock = game.findShock(match, side, verdict)
  if shock != noShock: display.tell(game.tellShock(match, side, shock))
  game.praiseManager(id, game.managerPoints(match, side))
  var book = organizer.world.readSeason(id)
  book.noteScore(game, match, side)
  organizer.world.storeSeason(id, book)

proc settle*(organizer: Organizer; display: Display; match: Match) =
  ## Let the result of a match count.
  let consequence = organizer.game.findConsequence(match)
  case consequence
  of countsInTable: organizer.countInTable(display, match)
  of staysOpen: discard
  of needsReplay, winsPlayoff, winsTie, winsCup: organizer.settleCup(display, match, consequence)
  if match.competition.get in organizer.game.friendlies: return
  for side in MatchSide: organizer.judge(display, match, side)

# --- Prizes ---
# The money that teams of a world get for how they do.

proc connectPrizes*(doors: Doors; display: Display; organizer: Organizer) =
  ## Let whoever finds out that a team has earned some have it paid.
  doors.payPrize = proc (team: ClubId; competition: CompetitionId; round: int) =
    let amount = organizer.game.competitions[competition].prize
    organizer.pay(display, team, Prize(reason: reachedRound, amount: amount,
                                       competition: competition, round: round))
  doors.payForPlace = proc (team: ClubId; amount: float; competition: CompetitionId; place: int) =
    organizer.pay(display, team, Prize(reason: finishedAt, amount: amount,
                                       competition: competition, place: place))
