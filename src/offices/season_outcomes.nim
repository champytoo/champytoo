## What happens when a place in a table is certain: the news, what it brings the club, and what the
## board says.

import std/options
import ../sim/[competition_ranks, finances, season_outcomes, teams, wage_limits]
import ../ui/[display, names, table_news]
import ../world/[bookkeeping, jobs, news]
import chosen_entrants, competition_office

const
  settledAbove = {champion, goesUp}
  promotionPhotos = [("Juventus", "gen_2.pcx"), ("Dortmund", "gen_3.pcx"),
                     ("Borussia MGB", "ger_1.pcx")]
  managerSacked = "Sacked"

template clubAt*(office: CompetitionOffice; spot: Spot): ClubId =
  office.lineOf(spot).club

proc announce(office: CompetitionOffice; display: Display; event: TableEvent; club: ClubId;
              competition: CompetitionId; isForAll = false) =
  ## Tell the player what is certain, if it is about a team of a person.
  if isForAll or office.game.concernsPlayers(club):
    display.tell(Message(competition: some(competition), title: office.game.titleOfSeason,
                         text: office.game.describe(event, club, competition), isLine: true))

proc tellBoard(office: CompetitionOffice; display: Display; club: ClubId; change: int;
               reason: string) =
  ## Let the board say what it thinks to a person.
  let verdict = change.describeVerdict(reason)
  if verdict.isSome and office.game.isLedByHuman(club):
    display.tell(Message(team: club, title: office.game.titleOfVerdict(club), text: verdict.get))

proc choosePhoto(office: CompetitionOffice; club: ClubId) =
  ## Three clubs have photos of their own.
  for (name, file) in promotionPhotos:
    if office.findTeamNamed(name) == some(club): office.choosePhoto(file)

proc disappointOthers(office: CompetitionOffice; spot: Spot) =
  ## The others in a division have not won it.
  for i, line in office.tableOf(spot).lines:
    if i == 0: continue
    office.game.disappoint(line.club, spot.competition, office.random)

proc succeed(office: CompetitionOffice; club: ClubId; spot: Spot; success: Success): Outcome =
  ## Give a club and its people what a success brings.
  result = office.game.succeed(club, spot.competition, success, office.random)
  if success == title: office.disappointOthers(spot)

proc payForPromotion(office: CompetitionOffice; club: ClubId; spot: Spot) =
  ## What a club gets for the division into which it goes up.
  let above = office.game.competitions[spot.competition].divisionAbove.get
  let money = office.game.moneyFor(above, office.kept)
  if money > 0: office.doors.payForPlace(club, money, spot.competition, spot.line + 1)

proc winLeague*(office: CompetitionOffice; display: Display; spot: Spot; fate: Fate) =
  ## A club has won its division, and may have been promoted before. With `unpaidChampions` it only
  ## gets money if it has, and its manager is only praised if it has not.
  if fate == champion: return
  let club = office.clubAt(spot)
  let above = office.game.competitions[spot.competition].divisionAbove
  office.announce(display, titleWon, club, spot.competition, isForAll = above.isNone)
  if above.isNone:
    let outcome = office.succeed(club, spot, title)
    office.tellBoard(display, club, outcome.confidence, "winning the title")
    office.noteInCareer(club, wonCompetition, @[int(spot.competition)])
  elif fate != goesUp:
    let outcome = office.succeed(club, spot, divisionTitle)
    if unpaidChampions notin office.kept: office.payForPromotion(club, spot)
    office.choosePhoto(club)
    office.tellBoard(display, club, outcome.confidence, "winning the division")
    office.noteInCareer(club, wasPromoted, @[int(above.get)])
  elif unpaidChampions notin office.kept: office.game.praiseDivisionTitle(club, spot.competition)
  office.lineOf(spot).fate = champion

proc winPromotion*(office: CompetitionOffice; display: Display; spot: Spot; fate: Fate) =
  if fate in settledAbove: return
  let club = office.clubAt(spot)
  office.announce(display, promotionWon, club, spot.competition)
  let above = office.game.competitions[spot.competition].divisionAbove.get
  let outcome = office.succeed(club, spot, promotion)
  office.payForPromotion(club, spot)
  office.lineOf(spot).fate = goesUp
  office.choosePhoto(club)
  office.tellBoard(display, club, outcome.confidence, "winning promotion")
  office.noteInCareer(club, wasPromoted, @[int(above)])

proc missPromotion*(office: CompetitionOffice; spot: Spot; fate: Fate) =
  if fate != undecidedYet: return
  let club = office.clubAt(spot)
  office.game.missPromotion(club)
  office.lineOf(spot).fate = cannotGoUp

proc losePlayoffs*(office: CompetitionOffice; spot: Spot) =
  ## A club has played for promotion and not won it. With `forgottenClauses` its players may not
  ## leave for that.
  let fate = office.lineOf(spot).fate
  if fate != inPlayoffs: office.missPromotion(spot, fate)
  elif forgottenClauses notin office.kept: office.game.missPromotion(office.clubAt(spot))

proc reachPlayoffs*(office: CompetitionOffice; display: Display; spot: Spot; fate: Fate) =
  if fate in settledAbove + {inPlayoffs}: return
  let club = office.clubAt(spot)
  office.announce(display, playoffPlaceWon, club, spot.competition)
  office.lineOf(spot).fate = inPlayoffs

proc keepForPlayoffs*(office: CompetitionOffice; spot: Spot; fate: Fate; spared: set[Fate]) =
  ## The same for others than those who want to go up: nobody is told.
  if fate notin spared: office.lineOf(spot).fate = inPlayoffs

proc dismiss(office: CompetitionOffice; display: Display; club: ClubId) =
  ## The manager of a club that has gone down too far has to go.
  let manager = office.game.clubs[club].manager
  if manager.isNone: return
  let name = office.game.managers[manager.get].fullName
  display.tell(Message(team: club, title: name & " " & managerSacked,
                       text: office.game.describeDismissal(club, name)))
  office.noteInCareer(club, dismissed, @[int(club)])
  let news = News()
  office.world.letManagerGo(club, news)
  news.show(display)

proc replace(office: CompetitionOffice; club: ClubId; division: CompetitionId) =
  ## Let another club come into the lowest division in the place of one that went down.
  let below = office.game.competitions[division].divisionBelow
  let other = office.chooseFromBelow(office.game.clubs[club].nation.get, below, division)
  office.game.clubs[other].welcome(division)
  office.game.clubs[other].wageLimit =
    office.game.affordableWage(club, office.world.findStanding(club), office.kept)

proc relegate*(office: CompetitionOffice; display: Display; spot: Spot; fate: Fate) =
  if fate == goesDown: return
  let club = office.clubAt(spot)
  office.announce(display, relegated, club, spot.competition)
  let below = office.game.competitions[spot.competition].divisionBelow
  let outcome = office.game.relegate(club, spot.competition, office.random)
  office.tellBoard(display, club, outcome.confidence, "our relegation")
  office.noteInCareer(club, wasRelegated, @[int(below)])
  if not office.game.isDivisionPlayed(below):
    office.dismiss(display, club)
    office.replace(club, spot.competition)
  office.lineOf(spot).fate = goesDown

func describeStage(game: Game; competition: CompetitionId): string =
  ## What teams come to that survive a group.
  let finalStage = game.finalStageOf(competition)
  if finalStage.isSome: game.competitions[finalStage.get].name
  else: "next stage of the " & game.competitions[competition].name

proc comeThrough*(office: CompetitionOffice; display: Display; spot: Spot; fate: Fate;
                  places: int) =
  ## A team has survived its group, where so many places were enough.
  if fate in settledAbove: return
  let (club, id) = (office.clubAt(spot), spot.competition)
  office.announce(display, nextStageReached, club, id)
  let expected = office.expectedPlaceOf(club, id)
  let outcome = office.game.comeThrough(club, id, expected, places)
  office.tellBoard(display, club, outcome.confidence,
                   "qualifying for the " & office.game.describeStage(id))
  office.noteInCareer(club, reachedRound, @[int(id), office.game.competitions[id].currentRound])
  office.lineOf(spot).fate = goesUp

proc goOut*(office: CompetitionOffice; display: Display; spot: Spot; fate: Fate; places: int) =
  ## A team has not.
  if fate != undecidedYet: return
  let (club, id) = (office.clubAt(spot), spot.competition)
  office.announce(display, nextStageMissed, club, id)
  let expected = office.expectedPlaceOf(club, id)
  let outcome = office.game.goOut(club, id, expected, places, office.random)
  office.tellBoard(display, club, outcome.confidence,
                   "failing to qualify for the " & office.game.describeStage(id))
  office.noteInCareer(club, leftCup, @[int(id), office.game.competitions[id].currentRound])
  office.lineOf(spot).fate = cannotGoUp
