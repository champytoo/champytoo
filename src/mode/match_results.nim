## What happens when a match is over: the result goes into the table, or somebody goes on in the cup
## and somebody is out; then both teams hear what it was worth.

import std/options
import ../sim/[cup_draws, cup_outcomes, match_verdicts, matches, prizes,
    results, season_outcomes, table_results, teams]
import ../ui/[board_comments, display, page, prize_news, result_news]
import arranging, competition_office, fixture_office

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
  hosts = ["Japan", "Italy", "England", "Spain", "Argentina", "Norway", "Germany", "Greece",
           "Brazil", "France", "Spain", "Portugal", "Mexico"]
    ## of the tournaments from 2002 on, one every two years
  firstVote = 1998
  yearsBetweenVotes = 2
  yearsToPrepare = 4
  placedTeams = 4 ## in the League Cup of Germany

proc pay*(office: CompetitionOffice; display: Display; team: ClubId; prize: Prize) =
  ## Give a team money that it has won.
  office.refresh(team)
  if office.game.isLedByHuman(team): display.tell(office.game.tellPrize(team, prize))
  office.game.clubs[team].take(prize)
  office.store(team)

proc tellBoard(office: CompetitionOffice; display: Display; team: ClubId; change: int;
               event: string) =
  ## Let the board of a person say what it thinks of something.
  let comment = office.game.commentOnEvent(team, change, event)
  if comment.isSome and office.game.isLedByHuman(team): display.tell(comment.get)

proc countInTable(office: CompetitionOffice; display: Display; match: Match) =
  ## Count a match of a league or of a group.
  let id = match.competition.get
  let goals = [match.teams[homeSide].goals, match.teams[awaySide].goals]
  template competition: untyped = office.game.competitions[id]
  for side, team in match.teams:
    let club = team.club.get
    let place = office.fixtures.findPlace(club, id)
    if place.isNone: raise newException(ValueError, "a team is not in the table it plays for")
    var table = office.readTable(id, place.get.group)
    table.noteResult(club, goals, side)
    office.storeTable(id, place.get.group, table)
    if competition.kind == league:
      var book = office.readSeason(club)
      book.league.noteTable(table.findLine(club).get)
      office.storeSeason(club, book)
  let money = office.readRewards(id).perPoint
  if money == 0: return
  for side, team in match.teams:
    let points = goals.pointsFor(side, competition.pointsPerWin)
    if points > 0:
      office.pay(display, team.club.get, Prize(
        reason: wonPoints, amount: float(points) * money, competition: id, points: points,
        matchRound: match.round))

proc arrangeReplay(office: CompetitionOffice; display: Display; match: Match) =
  ## Let the two play again, at the other one's ground.
  let teams = [match.teams[awaySide].club.get, match.teams[homeSide].club.get]
  office.fixtures.lookAgain
  office.fixtures.arrange(display, Arrangement(
    start: office.game.dayOfReplay(match),
    proposal: Proposal(competition: match.competition.get, round: match.round + 1, teams: teams)))

proc isLeagueCupOfGermany(office: CompetitionOffice; cup: CompetitionId): bool =
  ## Its few teams are not drawn: it goes by the places in the list of those who take part.
  office.game.leagues[germany].isPlayed and cup == office.game.famous[germanLeagueCup]

proc settleTies(office: CompetitionOffice; meeting: Meeting) =
  ## Keep the winner where the teams of the next round come from.
  var ties = office.readTies(meeting.cup)
  for tie in ties.mitems: tie.settle(meeting.winner, meeting.loser)
  office.storeTies(meeting.cup, ties)

proc noteLoser(office: CompetitionOffice; meeting: Meeting) =
  ## Those who lose early in the Champions League go on in the UEFA Cup.
  const lateEntry = 2
  let uefa = office.game.famous[uefaCup]
  if meeting.cup == office.game.famous[championsLeague] and
      office.game.competitions[uefa].currentRound == lateEntry:
    office.addEntrant(uefa, meeting.loser)
  office.noteLoser(meeting.cup, meeting.loser)

proc choosePhoto(office: CompetitionOffice; meeting: Meeting; photo: string) =
  ## Take the photo of the cup or, if there is one, of the winner.
  if photo != "": office.choosePhoto(Photo(file: photo))
  for (name, file) in clubPhotos:
    if office.findTeamNamed(name) == some(meeting.winner): office.choosePhoto(Photo(file: file))
  let leagues = office.game.leagues
  for (country, place, file) in nationPhotos:
    if leagues[country].nations[place] == meeting.winner: office.choosePhoto(Photo(file: file))
  if [meeting.winner, meeting.loser] == [leagues[germany].nations[0], leagues[england].nations[0]]:
    office.choosePhoto(Photo(file: oldRivalsPhoto))

proc payWinners(office: CompetitionOffice; display: Display; meeting: Meeting; amount: float;
                isShared: bool) =
  if amount == 0: return
  let prize = if isShared:
      Prize(reason: sharedTitle, amount: amount * 0.5, competition: meeting.cup)
    else: Prize(reason: wonTitle, amount: amount, competition: meeting.cup)
  office.pay(display, meeting.winner, prize)
  if isShared: office.pay(display, meeting.loser, prize)

proc noteEndings(office: CompetitionOffice; meeting: Meeting; isShared: bool) =
  ## Write into the books of both who has won.
  for (team, ending) in [(meeting.winner, winners),
                         (meeting.loser, if isShared: winners else: runnersUp)]:
    var book = office.readSeason(team)
    template finish: untyped = book.cups[int(meeting.cup)]
    finish = CupFinish(season: finish.season, ending: ending)
    office.storeSeason(team, book)

proc chooseHost(office: CompetitionOffice; display: Display; cup: CompetitionId) =
  ## After a tournament it is decided where the one four years later is held.
  let year = office.game.today.get.year
  let vote = (year - firstVote) div yearsBetweenVotes
  if vote > hosts.high: return
  let host = office.findCountryNamed(hosts[vote])
  office.game.competitions[cup].host = some(host)
  office.storeCompetition(cup)
  office.refresh(host)
  display.tell(office.game.tellHost(cup, year + yearsToPrepare))

proc celebrate(office: CompetitionOffice; display: Display; meeting: Meeting) =
  ## The final is over.
  let (cup, winner) = (meeting.cup, meeting.winner)
  let isShared = meeting.match.leadOf(homeSide) == 0
  let rewards = office.readRewards(cup)
  office.keepHistory(cup, winner, meeting.loser, hasFinal = true, isShared)
  office.choosePhoto(meeting, rewards.photo)
  display.tell(office.game.tellTrophy(cup, winner))
  office.noteEndings(meeting, isShared)
  office.payWinners(display, meeting, rewards.forWinner, isShared)
  var random = office.readRandom
  let outcome = office.game.winCup(winner, cup, random)
  office.store(winner)
  office.storeRandom(random)
  office.tellBoard(display, winner, outcome.confidence,
                   "winning the " & office.game.competitions[cup].name)
  office.noteInCareer(winner, wonCompetition, @[int(cup)])
  if cup in [office.game.famous[europeanChampionship], office.game.famous[worldCup]]:
    office.chooseHost(display, cup)

proc goOn(office: CompetitionOffice; display: Display; meeting: Meeting; teamsLeft: int) =
  ## The winner reaches the next round.
  let (cup, round, winner) = (meeting.cup, meeting.match.round, meeting.winner)
  let outcome = office.game.winTie(winner, cup, office.readExpectedPlace(winner, cup), teamsLeft)
  office.store(winner)
  office.tellBoard(display, winner, outcome.confidence,
                   "the " & office.game.nameStage(meeting.match) & " win")
  office.noteInCareer(winner, reachedRound, @[int(cup), round])

proc goOut(office: CompetitionOffice; display: Display; meeting: Meeting; teamsLeft: int) =
  let (cup, round, loser) = (meeting.cup, meeting.match.round, meeting.loser)
  var random = office.readRandom
  let outcome = office.game.goOut(loser, cup, office.readExpectedPlace(loser, cup), teamsLeft,
                                  random)
  office.store(loser)
  office.storeRandom(random)
  office.tellBoard(display, loser, outcome.confidence,
                   "the " & office.game.nameStage(meeting.match) & " exit")
  office.noteInCareer(loser, leftCup, @[int(cup), round])

proc settleCup(office: CompetitionOffice; display: Display; match: Match;
               consequence: Consequence) =
  ## A cup goes on after a match that may have decided something.
  let meeting = Meeting(match: match, cup: match.competition.get,
                        winner: match.teams[match.winner].club.get,
                        loser: match.teams[match.winner.other].club.get)
  let isByPlaces = office.isLeagueCupOfGermany(meeting.cup)
  if isByPlaces: office.putFirst(meeting.cup, meeting.winner, meeting.loser, placedTeams)
  if consequence == needsReplay:
    office.arrangeReplay(display, match)
    return
  if not isByPlaces: office.settleTies(meeting)
  office.noteLoser(meeting)
  if consequence == winsPlayoff: return
  let waiting = office.readContenders(meeting.cup).len
  let teamsLeft = office.game.competitions[meeting.cup].teamsLeft - waiting + waiting div 2
  if consequence == winsCup: office.celebrate(display, meeting)
  else: office.goOn(display, meeting, teamsLeft)
  office.goOut(display, meeting, teamsLeft)

proc judge(office: CompetitionOffice; display: Display; match: Match; side: MatchSide) =
  ## What a team, its board and its manager get out of the match itself.
  let id = match.teams[side].club.get
  template game: untyped = office.game
  if game.countsForCountry(match.competition.get):
    office.notePointsForCountry(id, game.pointsForCountry(match, side))
  let verdict = game.judge(match, side)
  game.noteForm(match, side)
  game.clubs[id].changeConfidence(verdict.confidence)
  office.store(id)
  if match.isWorthTelling(side) and game.isLedByHuman(id):
    let comment = game.commentOnResult(id, verdict.change, game.describeResult(match, side))
    if comment.isSome: display.tell(comment.get)
  let shock = game.findShock(match, side, verdict)
  if shock != noShock: display.tell(game.tellShock(match, side, shock))
  game.praiseManager(id, game.managerPoints(match, side))
  office.store(id)
  var book = office.readSeason(id)
  book.noteScore(game, match, side)
  office.storeSeason(id, book)

proc settle*(office: CompetitionOffice; display: Display; match: Match) =
  ## Let the result of a match count.
  office.begin
  for team in match.teams: office.refresh(team.club.get)
  if match.venue notin [match.teams[homeSide].club.get, match.teams[awaySide].club.get]:
    office.refresh(match.venue)
  let consequence = office.game.findConsequence(match)
  case consequence
  of countsInTable: office.countInTable(display, match)
  of staysOpen: discard
  of needsReplay, winsPlayoff, winsTie, winsCup: office.settleCup(display, match, consequence)
  if match.competition.get in office.game.friendlies: return
  for side in MatchSide: office.judge(display, match, side)
