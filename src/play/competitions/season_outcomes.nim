## What happens when a place in a table is certain: the news, what it brings the club, and what the
## board says.

import std/options
import ../../sim/clubs/finances
import ../../sim/competitions/[competition_ranks, outcomes]
import ../../sim/transfers/wages
import ../../ui/[board_news, competition_news, display, languages, names]
import ../../world/[bookkeeping, jobs]
import european_places, organizer

const
  settledAbove = {champion, goesUp}
  promotionPhotos = [("Juventus", "gen_2.pcx"), ("Dortmund", "gen_3.pcx"),
                     ("Borussia MGB", "ger_1.pcx")]

proc announce(organizer: Organizer; event: TableEvent; club: ClubId;
              competition: CompetitionId; isForAll = false) =
  ## Tell the player what is certain, if it is about a team of a person.
  if isForAll or organizer.game.concernsPlayers(club):
    organizer.display.tell(Message(
      competition: some(competition), title: organizer.game.titleOfSeason, isLine: true,
      text: organizer.game.describe(event, club, competition)))

proc choosePhoto(organizer: Organizer; club: ClubId) =
  ## Three clubs have photos of their own.
  for (name, file) in promotionPhotos:
    if organizer.findTeamNamed(name) == some(club): organizer.choosePhoto(file)

proc disappointOthers(organizer: Organizer; spot: Spot) =
  ## The others in a division have not won it.
  for i, line in organizer.tableOf(spot).lines:
    if i == 0: continue
    organizer.game.disappoint(line.club, spot.competition, organizer.random)

proc succeed(organizer: Organizer; club: ClubId; spot: Spot; success: Success): Outcome =
  ## Give a club and its people what a success brings.
  result = organizer.game.succeed(club, spot.competition, success, organizer.random)
  if success == title: organizer.disappointOthers(spot)

proc payForPromotion(organizer: Organizer; club: ClubId; spot: Spot) =
  ## What a club gets for the division into which it goes up.
  let above = organizer.game.competitions[spot.competition].divisionAbove.get
  let money = organizer.game.moneyFor(above, organizer.kept)
  if money > 0: organizer.doors.payForPlace(club, money, spot.competition, spot.line + 1)

proc winLeague*(organizer: Organizer; spot: Spot) =
  ## A club has won its division, and may have been promoted before. With `unpaidChampions` it only
  ## gets money if it has, and its manager is only praised if it has not.
  let fate = organizer.lineOf(spot).fate
  if fate == champion: return
  let club = organizer.clubAt(spot)
  let above = organizer.game.competitions[spot.competition].divisionAbove
  organizer.announce(titleWon, club, spot.competition, isForAll = above.isNone)
  if above.isNone:
    let outcome = organizer.succeed(club, spot, title)
    organizer.tellBoard(club, outcome.confidence,
                        tr("winning the title", context = "We are delighted at ..."))
    organizer.noteInCareer(club, wonCompetition, spot.competition)
  elif fate != goesUp:
    let outcome = organizer.succeed(club, spot, divisionTitle)
    if unpaidChampions notin organizer.kept: organizer.payForPromotion(club, spot)
    organizer.choosePhoto(club)
    organizer.tellBoard(club, outcome.confidence,
                        tr("winning the division", context = "We are delighted at ..."))
    organizer.noteInCareer(club, wasPromoted, above.get)
  elif unpaidChampions notin organizer.kept:
    organizer.game.praiseDivisionTitle(club, spot.competition)
  organizer.lineOf(spot).fate = champion

proc winPromotion*(organizer: Organizer; spot: Spot) =
  if organizer.lineOf(spot).fate in settledAbove: return
  let club = organizer.clubAt(spot)
  organizer.announce(promotionWon, club, spot.competition)
  let above = organizer.game.competitions[spot.competition].divisionAbove.get
  let outcome = organizer.succeed(club, spot, promotion)
  organizer.payForPromotion(club, spot)
  organizer.lineOf(spot).fate = goesUp
  organizer.choosePhoto(club)
  organizer.tellBoard(club, outcome.confidence,
                      tr("winning promotion", context = "We are delighted at ..."))
  organizer.noteInCareer(club, wasPromoted, above)

proc missPromotion*(organizer: Organizer; spot: Spot) =
  if organizer.lineOf(spot).fate != undecidedYet: return
  let club = organizer.clubAt(spot)
  organizer.game.missPromotion(club)
  organizer.lineOf(spot).fate = cannotGoUp

proc losePlayoffs*(organizer: Organizer; spot: Spot) =
  ## A club has played for promotion and not won it. With `forgottenClauses` its players may not
  ## leave for that.
  if organizer.lineOf(spot).fate != inPlayoffs: organizer.missPromotion(spot)
  elif forgottenClauses notin organizer.kept: organizer.game.missPromotion(organizer.clubAt(spot))

proc reachPlayoffs*(organizer: Organizer; spot: Spot) =
  if organizer.lineOf(spot).fate in settledAbove + {inPlayoffs}: return
  let club = organizer.clubAt(spot)
  organizer.announce(playoffPlaceWon, club, spot.competition)
  organizer.lineOf(spot).fate = inPlayoffs

proc keepForPlayoffs*(organizer: Organizer; spot: Spot; spared: set[Fate]) =
  ## The same for others than those who want to go up, unless something else is certain for them
  ## already. Nobody is told.
  if organizer.lineOf(spot).fate notin spared: organizer.lineOf(spot).fate = inPlayoffs

proc dismiss(organizer: Organizer; club: ClubId) =
  ## The manager of a club that has gone down too far has to go.
  let manager = organizer.game.clubs[club].manager
  if manager.isNone: return
  let name = organizer.game.managers[manager.get].fullName
  organizer.display.tell(Message(team: club, title: tr("{manager} Sacked", manager = name),
                                 text: organizer.game.describeDismissal(club, name)))
  organizer.world.noteEnd(club, hasResigned = false)
  organizer.world.letManagerGo(club)

proc replace(organizer: Organizer; club: ClubId; division: CompetitionId) =
  ## Let another club come into the lowest division in the place of one that went down. With
  ## `limitOfRelegated` it gets the limit for wages that the other one could afford.
  let below = organizer.game.competitions[division].divisionBelow
  let other = organizer.chooseFromBelow(organizer.game.clubs[club].nation.get, below, division)
  organizer.game.clubs[other].welcome(division)
  let payer = if limitOfRelegated in organizer.kept: club else: other
  organizer.game.clubs[other].wageLimit =
    organizer.game.affordableWage(payer, organizer.world.findStanding(payer), organizer.kept)

proc relegate*(organizer: Organizer; spot: Spot) =
  if organizer.lineOf(spot).fate == goesDown: return
  let club = organizer.clubAt(spot)
  organizer.announce(relegated, club, spot.competition)
  let below = organizer.game.competitions[spot.competition].divisionBelow
  let outcome = organizer.game.relegate(club, spot.competition, organizer.random)
  organizer.tellBoard(club, outcome.confidence,
                      tr("our relegation", context = "We are disappointed at ..."))
  organizer.noteInCareer(club, wasRelegated, below)
  if not organizer.game.isDivisionPlayed(below):
    organizer.dismiss(club)
    organizer.replace(club, spot.competition)
  organizer.lineOf(spot).fate = goesDown

func describeComingThrough(game: Game; competition: CompetitionId): string =
  ## What a team has reached that survives its group.
  let finalStage = game.finalStageOf(competition)
  if finalStage.isSome:
    tr("qualifying for the {competition}", context = "We are pleased at ...",
       competition = game.competitions[finalStage.get].name)
  else: tr("qualifying for the next stage of the {competition}",
           context = "We are pleased at ...", competition = game.competitions[competition].name)

func describeGoingOut(game: Game; competition: CompetitionId): string =
  ## What it has missed otherwise.
  let finalStage = game.finalStageOf(competition)
  if finalStage.isSome:
    tr("failing to qualify for the {competition}", context = "We are disappointed at ...",
       competition = game.competitions[finalStage.get].name)
  else: tr("failing to qualify for the next stage of the {competition}",
           context = "We are disappointed at ...",
           competition = game.competitions[competition].name)

proc comeThrough*(organizer: Organizer; spot: Spot; places: int) =
  ## A team has survived its group, where so many places were enough.
  if organizer.lineOf(spot).fate in settledAbove: return
  let (club, id) = (organizer.clubAt(spot), spot.competition)
  organizer.announce(nextStageReached, club, id)
  let expected = organizer.expectedPlaceOf(club, id)
  let outcome = organizer.game.comeThrough(club, id, expected, places)
  organizer.tellBoard(club, outcome.confidence, organizer.game.describeComingThrough(id))
  organizer.noteInCareer(club, reachedRound, id, organizer.game.competitions[id].currentRound)
  organizer.lineOf(spot).fate = goesUp

proc goOut*(organizer: Organizer; spot: Spot; places: int) =
  ## A team has not.
  if organizer.lineOf(spot).fate != undecidedYet: return
  let (club, id) = (organizer.clubAt(spot), spot.competition)
  organizer.announce(nextStageMissed, club, id)
  let expected = organizer.expectedPlaceOf(club, id)
  let outcome = organizer.game.goOut(club, id, expected, places, organizer.random)
  organizer.tellBoard(club, outcome.confidence, organizer.game.describeGoingOut(id))
  organizer.noteInCareer(club, leftCup, id, organizer.game.competitions[id].currentRound)
  organizer.lineOf(spot).fate = cannotGoUp
