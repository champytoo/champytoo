## Whom a team without a manager asks to come, and who of them would.
##
## Nobody applies but the people who play. The others are asked if they would like the job more than
## the one that they have.

import std/options
import ../[bugs, games, random, teams]
import boards

type
  JobAnswer* = enum
    ## What a person has said about the free job at a team.
    applied, refused
  Vacancy* = object
    ## A job that is free.
    team*: ClubId
    applicants*: seq[HumanId]
    refusers*: seq[HumanId] ## who do not want to be asked again
  Inquiries* = object
    ## What else has to be asked about a manager.
    wasDismissed*: proc (id: ManagerId): bool {.noSideEffect.}
      ## Did the team part with him, not long ago for one of his reputation?
    wouldPlay*: proc (player: PlayerId; liking: int): bool {.noSideEffect.}
      ## Would one who still plays also do that for the team?
  Decision* = enum
    ## What a board does about its manager.
    keepManager, considerManager, partWithManager

const
  leastMonths = 9 ## in a job before a manager is asked to leave it
  leastYears = 3 ## in the game before one is asked to lead a country
  special = 50 ## how much more, or less, a manager likes a team for one reason
  securityStep = 200
  usualSecurity = 30
  farAway = 20
  (noPlace, lowerPlace) = (30, 20) ## how much a player minds to manage a club
  wideLiking = 25
  strangerLoss = 120
  daysToLook = 3
  (vacancyRhythm, judgingRhythm) = (10, 7) ## teams do not all act on the same day
  resignsOnceIn = 4

func present(manager: Manager; isNational: bool): Option[ClubId] =
  ## The job of this kind that he has now.
  if isNational: manager.nationalTeam else: manager.club

func sharesTown(game: Game; one, other: ClubId): bool =
  game.countryOf(one) == game.countryOf(other) and game.clubs[one].town == game.clubs[other].town

func isNeighbor(game: Game; team: ClubId; former: Option[ClubId]): bool =
  ## Would he go to the other club of the town where he works or has worked?
  former.isSome and former.get != team and game.sharesTown(team, former.get)

func mayPlayAt(game: Game; team: ClubId): bool =
  ## Can its manager be one of its players? Not in Italy, and not if there is no room.
  template club: untyped = game.clubs[team]
  club.squadSize + club.borrowed != fullSquad and
    (club.nation.isNone or club.nation.get notin game.leagues[italy].nations)

func maySwitch(game: Game; vacancy: Vacancy; manager: Manager): bool =
  ## Does nothing that the rules or good manners say keep him from the job?
  let isNational = game.isNational(vacancy.team)
  if isNational:
    manager.player.isNone and manager.yearsInGame >= leastYears and
      manager.nationalTeam.isNone and manager.lastNationalTeam.isNone
  else:
    (manager.human.isSome or manager.hasRetired or manager.nationalTeam.isNone) and
      (manager.player.isNone or game.mayPlayAt(vacancy.team)) and
      not game.isNeighbor(vacancy.team, manager.club) and
      not game.isNeighbor(vacancy.team, manager.lastClub)

func canBeAsked(game: Game; vacancy: Vacancy; manager: Manager): bool =
  if manager.hasRetired: return false
  if manager.human.isSome:
    if manager.human.get in vacancy.refusers or game.humans[manager.human.get].isOnHoliday:
      return false
  let present = manager.present(game.isNational(vacancy.team))
  if present.isSome and game.clubs[present.get].monthsInCharge < leastMonths: return false
  game.maySwitch(vacancy, manager)

func regionOf(game: Game; team: Option[ClubId]): Option[int] =
  if team.isSome: some(game.clubs[team.get].region) else: none(int)

func isFarFromHome(game: Game; team: ClubId; manager: Manager): bool =
  ## Is the team in another part of the world than his country?
  game.regionOf(game.countryOf(team)) != game.regionOf(manager.nation)

func likingForPlace(game: Game; team: ClubId; manager: Manager; present: Option[ClubId];
                    random: var Random; overflows: bool): int =
  ## Because of where the team is.
  if game.isFarFromHome(team, manager): return -farAway - random.below(farAway + 11)
  if present.isSome and game.clubs[present.get].nation != manager.nation and
      game.clubs[team].nation == manager.nation:
    special - game.security(present.get, overflows) div securityStep
  else: 0

func likingOfPlayer(game: Game; id: PlayerId; present: Option[ClubId]): int =
  ## A good player would rather go on playing where he is.
  template player: untyped = game.players[id]
  if player.callUp != notCalledUp or player.nationalSeason.games != 0 or
      game.clubs[player.club.get].standing < player.reputation: -noPlace
  elif present.isSome: -lowerPlace
  else: 0

func countLiking(game: Game; team: ClubId; manager: Manager; random: var Random;
                 kept: set[Bug]): int =
  ## How much more than its standing makes a team attractive to a manager. With `reluctantManagers`
  ## somebody who has neither a job nor a favorite club seems to work for his favorite one.
  let overflows = overflowingTrust in kept
  let isNational = game.isNational(team)
  let present = manager.present(isNational)
  if not isNational and manager.favoriteClub == some(team): result += special
  if manager.favoriteClub == present and (present.isSome or reluctantManagers in kept):
    result -= special
  if isNational and (manager.nation == some(team) or manager.human.isSome): result += special
  if present.isSome:
    result -= game.security(present.get, overflows) div securityStep - usualSecurity
    if game.isNational(present.get): result -= special
  result += game.likingForPlace(team, manager, present, random, overflows)
  if manager.player.isSome: result += game.likingOfPlayer(manager.player.get, present)

func wouldCome(game: Game; vacancy: Vacancy; manager: Manager; liking: int;
               kept: set[Bug]): bool =
  ## Does he want the job? One without any does not take what is far below him, unless he likes the
  ## team. With `reluctantManagers` he would rather take it if he does not.
  if manager.human.isSome and manager.human.get in vacancy.applicants: return true
  let present = manager.present(game.isNational(vacancy.team))
  if present.isSome:
    game.wealthyStanding(present.get) < game.wealthyStanding(vacancy.team) + liking
  else:
    let excess = manager.reputation - game.clubs[vacancy.team].standing
    (if reluctantManagers in kept: excess + liking else: excess - liking) < wideLiking

func rate(game: Game; team: ClubId; manager: Manager; luck: int; random: var Random): int =
  ## How much a team wants a manager. People who play are taken as they are.
  func asStranger(rating: int): int = rating - (strangerLoss - rating div 2)
  result = manager.reputation + random.upTo(luck)
  if manager.human.isSome or manager.hasRetired: return
  if game.isFarFromHome(team, manager): result = result.asStranger
  if not game.isNational(team) and not game.isPlayed(manager.nation.get):
    result = result.asStranger
  if manager.style != game.clubs[team].style: result -= random.below(special)

func chooseManager*(game: Game; vacancy: Vacancy; inquiries: Inquiries;
                    random: var Random; kept: set[Bug]): Option[ManagerId] =
  ## The best of those who would come.
  let isNational = game.isNational(vacancy.team)
  var best, luck = 0
  result = none(ManagerId)
  for id, manager in game.managers:
    var isWilling = false
    if game.canBeAsked(vacancy, manager) and not inquiries.wasDismissed(id):
      let liking = game.countLiking(vacancy.team, manager, random, kept)
      # Those who love the club have luck, and by a slip also who comes next if he cannot be asked.
      luck = if not isNational and manager.favoriteClub == some(vacancy.team): special else: 0
      isWilling = game.wouldCome(vacancy, manager, liking - luck, kept)
      if manager.player.isSome and not inquiries.wouldPlay(manager.player.get, liking):
        isWilling = false
    let rating = game.rate(vacancy.team, manager, luck, random)
    if isWilling and (result.isNone or rating > best):
      best = rating
      result = some(id)

func looksForManager*(game: Game; team: ClubId; day: int): bool =
  ## Does a team without a manager ask somebody today?
  template club: untyped = game.clubs[team]
  club.daysVacant >= daysToLook and club.personality mod vacancyRhythm == day mod vacancyRhythm

func findPresent*(game: Game; id: ManagerId; team: ClubId): Option[ClubId] =
  ## The team that a manager leaves for a new one. Somebody who plays can lead a club and a country.
  let manager = game.managers[id]
  if not game.isNational(team): manager.club
  elif manager.nationalTeam.isSome: manager.nationalTeam
  elif manager.human.isNone and not manager.hasRetired: manager.club
  else: none(ClubId)

func wantsToResign*(game: Game; team: ClubId; random: var Random): bool =
  ## Would a manager rather go by himself, if he has to? Nobody decides that for people.
  game.findHuman(team).isNone and random.isOneIn(resignsOnceIn)

func decide*(game: Game; team: ClubId; day: int; mayJudge: bool; random: var Random): Decision =
  ## What a board does that is not content.
  if not mayJudge: keepManager
  elif random.isOneIn(judgingRhythm): partWithManager
  elif game.clubs[team].personality mod judgingRhythm == day mod judgingRhythm: considerManager
  else: keepManager

func canLeaveToManage*(player: Player): bool =
  ## Can his club not keep him from becoming a manager elsewhere?
  player.isContractOver or
    managementRelease in player.clauses and player.transferStatus != keptByClub

func mayBeDiscontent*(game: Game; team: ClubId; overflows = false): bool =
  ## Is a manager less safe than his board wants, after half a year to show what he can do?
  const leastTrial = 6
  game.clubs[team].monthsInCharge >= leastTrial and
    game.security(team, overflows) < game.demands(team)
