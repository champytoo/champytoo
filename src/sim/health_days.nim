## A day for the health of a player, with what it does to others and what people are told of it.

import std/options
import health, injuring, injuries, market, profiles, random, reports, squad_changes, squads

type HealthHelp* = object
  ## What the rules here have to ask others for.
  others*: Others
  countDaysToMatch*: proc (team: ClubId): Option[int] {.noSideEffect, gcsafe.}
  countDaysToSeason*: proc (club: ClubId): Option[int] {.noSideEffect, gcsafe.}
  isAwayWithCountry*: proc (player: PlayerId): bool {.noSideEffect, gcsafe.}
  findDuty*: proc (nation: ClubId): Option[Duty] {.noSideEffect, gcsafe.}
    ## none if his country has no match soon enough

const
  preseasonStart = (month: 7, day: 16)
  famous = 160 ## so well known that everybody hears of a long injury
  longInjury = 7 ## days, for a national team

func injure(market: var Market; id: PlayerId; injury: Option[Injury]; others: Others;
            random: var Random): seq[PlayerId] =
  ## Let something happen to a player outside of a match. Returns who changes with him.
  let area = if random.isOneIn(2): lowerHalf else: upperHalf
  var player = market.player(id)
  let accident = Accident(area: area, injury: injury)
  let exchange = market.game.injure(id, player, accident, others, random)
  market.game.players[id] = player
  if exchange.isNone: return
  market.game.players[exchange.get.player].ability = exchange.get.ability
  result.add exchange.get.player

func spreadIllness(market: var Market; id: PlayerId; help: HealthHelp;
                   random: var Random): seq[PlayerId] =
  ## Let those catch it who are with a player now.
  template sick: untyped = market.game.players[id]
  let team = if help.isAwayWithCountry(id): sick.nation.get else: sick.playsFor
  result = @[]
  for other in market.club(team).squadPlayers:
    if market.player(other).catches(sick, random):
      result.add other
      result.add market.injure(other, some(sick.injury), help.others, random)

func readPlans(market: Market; id: PlayerId; help: HealthHelp): Plans =
  ## The search for a match takes long, so it is only for the teams that matter.
  template player: untyped = market.game.players[id]
  let (team, nation) = (player.playsFor, player.nation.get)
  result = Plans()
  if market[team].isPlayed: result.clubMatch = help.countDaysToMatch(team)
  if player.isWithCountry(market.club(nation), id):
    result.countryMatch = help.countDaysToMatch(nation)

func playerToTell(market: Market; id: PlayerId): Option[ClubId] =
  ## The team of a person who wants to know how a player is. His country comes first.
  template player: untyped = market.game.players[id]
  let nation = player.nation.get
  if market[nation].isLedByHuman and player.isWithCountry(market.club(nation), id): some(nation)
  else: market.clubToTell(player)

func isGreatLoss(market: Market; player: Player): bool =
  ## Do people hear of an injury though they have nothing to do with the player?
  const mostFame = 200
  let shortfall = mostFame - player.reputation
  player.reputation >= famous and market[player.club.get].isPlayed and
    player.daysInjured > max(100, shortfall * shortfall div 6)

func leaveCountry(market: var Market; id: PlayerId; report: var Report; isTold: bool;
                  help: HealthHelp) =
  ## Settle what an injury means for the national team that he is in. A person decides about it, but
  ## the computer sends him home, and `report` says so.
  template player: untyped = market.game.players[id]
  let nation = player.nation.get
  if not market.club(nation).isInSquad(id): return
  let duty = help.findDuty(nation)
  if duty.isNone: return
  let isDecidedByPerson = isTold and report.team == nation and market[nation].isLedByHuman
  if not isDecidedByPerson:
    if player.daysInjured <= longInjury: return
    report.isWithdrawn = true
    if duty.get.canReplace:
      market.game.clubs[nation].withdraw(id, takesShirt = isTold and
                                                         market[report.team].isLedByHuman)
      market.game.players[id].callUp = sentHomeInjured
  report.duty = duty

func tellAboutInjury(market: var Market; id: PlayerId; help: HealthHelp): Outcome =
  ## The doctors have found out what he has.
  template player: untyped = market.game.players[id]
  let (club, nation) = (player.club.get, player.nation.get)
  var told = market.playerToTell(id)
  if (told.isNone or told != some(nation) and not market[club].isLedByHuman) and
      market.isGreatLoss(player): told = some(club)
  var report = Report(kind: injured, player: id, team: told.get(club))
  market.leaveCountry(id, report, told.isSome, help)
  if report.isWithdrawn: result.nation = some(nation)
  player.isInjuryKnown = true
  if not market[club].isLedByHuman and player.transferStatus == forLoan and not player.isOnLoan:
    player.transferStatus = undecided
  if told.isNone: return
  let isMissed = player.callUp == inNationalTeam or player.nationalSeason.games != 0
  if not market[report.team].isLedByHuman and market[nation].isPlayed and isMissed:
    report.team = nation
  result.report = some(report)

func getBetter(market: var Market; id: PlayerId; isTraining: bool; help: HealthHelp;
               random: var Random): Outcome =
  template player: untyped = market.game.players[id]
  player.heal(random)
  result = Outcome()
  if player.daysInjured == 0:
    let told = market.playerToTell(id)
    if told.isSome: return recovered.reports(id, told.get)
  elif player.isInfectious and isTraining:
    result.affected = market.spreadIllness(id, help, random)

func passHealthDay*(market: var Market; id: PlayerId; help: HealthHelp;
                    random: var Random): Outcome =
  ## Let him train, rest or heal, and perhaps hurt himself.
  template player: untyped = market.game.players[id]
  let isTraining = market.game.isTraining(player, market.readPlans(id, help))
  var affected: seq[PlayerId]
  if isTraining and player.daysInjured == 0 and player.hurtsHimself(random):
    affected = market.injure(id, none(Injury), help.others, random)
  result = Outcome()
  if player.daysInjured != 0 and not player.isInjuryKnown:
    result = market.tellAboutInjury(id, help)
    result.affected = affected
    return
  if player.isHealing(random): return market.getBetter(id, isTraining, help, random)
  let today = market.today
  if (today.month, today.day) == preseasonStart:
    player.startPreseason(help.countDaysToSeason(player.club.get))
  elif isTraining: player.train(random)
  else: player.rest(random)
