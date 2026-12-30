## On whose ground a match is played, if not simply at home.

import std/[options, sequtils]
import ../[games, random, teams]
import ../clubs/neighbors
import ../competitions/match_days
import matches

const
  leastNationalCapacity = 20_000 ## with less, a national team plays on the ground of a club
  mostForUnder21 = 20_000 ## people who watch young players
  peoplePerFollowing = 1500
  mostAnywhere = 200_000
  mostDifference = 150 ## in the ways of the two teams to a neutral ground
  worldCupInFrance = 1997 .. 1998 ## when it is prepared
  frenchGrounds = ["France", "Marseille", "Paris-SG", "Lyon", "Nantes", "Lens", "Bordeaux",
                   "Saint-Étienne", "Toulouse", "Montpellier"]
    ## in the order in which `worldCupPlan` counts them
  worldCupGrounds = 10
  europeanGrounds = 8
  welshClubs = ["Cardiff", "Swansea", "Wrexham"] ## where young Englishmen are not at home

func movesFromHome*(game: Game; proposal: Proposal): bool =
  ## Does a national team need another ground? Its own is only good enough if it is large.
  let home = proposal.teams[homeSide]
  proposal.competition == game.famous[under21Matches] or
    game.isNational(home) and game.clubs[home].capacity < leastNationalCapacity and
    game.round(proposal.competition, proposal.round).groundRule == onOwnGround

func moveToCountry*(competition: var Competition; round: int) =
  ## Let a round be played on any ground in the country of the host from now on. Matches of young
  ## teams are not planned: in a new game they have no round until the first one is arranged.
  while round > competition.rounds.high:
    competition.rounds.add CompetitionRound(stage: friendlyMatch)
  competition.rounds[round].groundRule = inHostCountry

func moveRound*(game: var Game; id: CompetitionId; round: int; home: ClubId) =
  ## Let a round be played in the country of a team. As in the original, a country is not in itself:
  ## then no ground is found, and the match is at home after all.
  game.competitions[id].moveToCountry(round)
  game.competitions[id].host = game.clubs[home].nation

func isHalfway(game: Game; club: ClubId; teams: array[MatchSide, ClubId]): bool =
  ## Are the ways of both teams about the same?
  template way(side: MatchSide): int =
    game.clubs[club].findDistance(game.clubs[teams[side]]).get(-1)
  abs(way(homeSide) - way(awaySide)) <= mostDifference

func isSuitable(game: Game; proposal: Proposal; club: ClubId): bool =
  ## Do the rules of the round allow a ground?
  let home = proposal.teams[homeSide]
  let isInCountry = game.countryOf(club) == game.countryOf(home)
  case game.round(proposal.competition, proposal.round).groundRule
  of onNeutralGround:
    isInCountry and (game.isNational(home) or not game.isNational(club) and
      club notin proposal.teams and game.isHalfway(club, proposal.teams))
  of inNationalStadium: isInCountry and game.isNational(club)
  of inHostCountry:
    let host = game.competitions[proposal.competition].host
    host.isSome and game.countryOf(club) == host
  of onOwnGround, onFixedGround: false

func isAbroad(game: Game; proposal: Proposal; club: ClubId): bool =
  ## Would young Englishmen play in Wales?
  template team: untyped = game.clubs[proposal.teams[homeSide]]
  team.isUnder21 and team.nation == game.specialNations[theEnglish] and
    game.clubs[club].englishShortName in welshClubs

func drawGround(game: Game; proposal: Proposal; isMoved: bool; taken: seq[ClubId];
                random: var Random): Option[ClubId] =
  ## One of the largest grounds that can be used, with some luck.
  let mostPeople =
    if not isMoved: mostAnywhere
    elif proposal.competition == game.famous[under21Matches]: mostForUnder21
    else: peoplePerFollowing * game.clubs[proposal.teams[homeSide]].following
  var best = 0
  result = none(ClubId)
  for id, club in game.clubs:
    if club.capacity == 0 or id in taken or not game.isSuitable(proposal, id) or
        game.isAbroad(proposal, id): continue
    let worth = (club.capacity + club.seats) * (95 + random.below(10)) div 100
    if (result.isNone or worth > best) and worth <= mostPeople:
      result = some(id)
      best = worth

func chooseGround*(game: Game; proposal: Proposal; isMoved: bool; taken: seq[ClubId];
                   random: var Random): ClubId =
  ## Where a match is played on a day on which some grounds are taken already. When a national team
  ## had to move from its own, no more people than would come should fit in.
  let home = proposal.teams[homeSide]
  case game.round(proposal.competition, proposal.round).groundRule
  of onOwnGround: home
  of onFixedGround: game.competitions[proposal.competition].host.get(home)
  of onNeutralGround, inNationalStadium, inHostCountry:
    game.drawGround(proposal, isMoved, taken, random).get(home)

func findHostGround*(game: Game; host: Option[ClubId]; used: seq[ClubId]): Option[ClubId] =
  ## The ground with most seats in a country, but not in a town that has another one already.
  result = none(ClubId)
  for id, club in game.clubs:
    if (some(id) == host or club.nation == host) and id notin used and not club.isUnder21 and
        not club.isReserveTeam and (result.isNone or club.seats > game.clubs[result.get].seats) and
        used.allIt(game.clubs[it].town != club.town):
      result = some(id)

func chooseHostGrounds*(game: Game; id: CompetitionId): seq[ClubId] =
  ## Where the World Cup or the European Championship is played. For the first one it is known, but
  ## a database can be without some of these clubs.
  result = @[]
  if game.today.get.year in worldCupInFrance:
    for name in frenchGrounds:
      for team, club in game.clubs:
        if club.englishShortName == name: result.add team
  let host = game.competitions[id].host
  let count = if id == game.famous[worldCup]: worldCupGrounds else: europeanGrounds
  while result.len < count:
    let ground = game.findHostGround(host, result)
    result.add ground.get(host.get)
