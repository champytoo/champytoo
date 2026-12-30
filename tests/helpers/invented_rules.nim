## Rules that everybody in the invented game is put to, after a change by chance.

import std/[options, os, sequtils]
import invented_worlds, recordings
import sim/[lists, random]
import sim/players/[health, injuries]
import sim/start/[missing_facts, profiles]
import sim/transfers/[joining, market, moves, wages, worth]
import world/[bookkeeping, jobs]
import sim/teams except Player
import sim/managers/boards except Outlook
from ../invented/made_up_names import between

# --- Invented market ---
# What the tests of single rules ask about players on the transfer market of the invented game:
# what they are worth and want for some club, and what happens when they go there.

type
  Question* = object
    ## What a club wants to know about a player.
    player*: PlayerId
    club*: ClubId
    worth*: WorthOf
    outlook*: Outlook
    isLoan*, isDesperate*, countsSettled*: bool
  Answers* = object
    worth*, wage*, wageLimit*: float
    contract*: Contract
    refusal*, reluctance*: int ## 0 for none
  MoveKind* = enum
    lent, returned, ## at once, from the club that has borrowed him
    released, sold
  PlannedMove* = object
    kind*: MoveKind
    move*: Move

const
  (noRefusal, noReluctance) = (0, 0)
  stayingPerMove = 3 ## as each move makes all clubs think again, which takes long

func pickClub(game: Game; chance: var Random): ClubId =
  ## Any that plays in a league.
  let clubs = game.clubs.ids.toSeq.filterIt(game.isReal(it) and not game.isNational(it))
  clubs[chance.below(clubs.len)]

func ask*(game: Game; id: PlayerId; chance: var Random): Question =
  Question(player: id, club: game.pickClub(chance), worth: WorthOf(chance.below(3)),
           outlook: Outlook(chance.below(2)), isLoan: chance.isOneIn(2),
           isDesperate: chance.isOneIn(3), countsSettled: chance.isOneIn(3))

func answer*(market: var Market; question: Question; random: var Random): Answers =
  ## What ChampyToo says to all of it.
  result = Answers()
  let (id, club) = (question.player, question.club)
  result.worth = market.estimateWorth(id, question.worth, some(club), random)
  result.wage = market.demandWage(id, club)
  result.wageLimit = market.limitWage(id, club, random)
  result.contract = market.demandContract(id, club, question.outlook)
  let refusal = market.findRefusal(Enquiry(player: id, buyer: club, isLoan: question.isLoan),
                                   random)
  let reluctance = market.findReluctance(Invitation(player: id, buyer: club,
    isLoan: question.isLoan, isDesperate: question.isDesperate,
    countsSettled: question.countsSettled))
  result.refusal = if refusal.isSome: ord(refusal.get) + 1 else: noRefusal
  result.reluctance = if reluctance.isSome: ord(reluctance.get) + 1 else: noReluctance

func note*(player: var Player; answers: Answers) =
  ## Write the answers where the comparison of two games looks, whatever is there otherwise.
  player.askingPrice = answers.worth
  player.refusedOffer = answers.wageLimit
  player.wage = answers.wage
  player.contractEnds = answers.contract.ends
  player.bonuses = answers.contract.bonuses
  player.clauses = answers.contract.clauses
  player.suitors = answers.refusal
  player.daysAfterLoan = answers.reluctance

func planMove*(game: Game; id: PlayerId; chance: var Random): Option[PlannedMove] =
  ## Where a player goes, if he can.
  result = none(PlannedMove)
  const (mostYears, wageStep, feeStep) = (4, 100, 10_000)
  let player {.cursor.} = game.players[id]
  let club = game.pickClub(chance)
  if chance.below(stayingPerMove + 1) != 0: return
  let kind = [lent, returned, released, sold, sold, sold][chance.below(6)]
  if player.isOnLoan or player.club.isNone or player.club == some(club): return
  if not game.isReal(player.club.get): return
  let transferKind = TransferKind(chance.below(ord(contractEnding) + 1))
  var move = Move(player: id, newClub: club)
  move.kind = if transferKind == onLoan: asPlayerManager else: transferKind
  if move.kind < onLoan: move.fee = float(feeStep * chance.below(500))
  move.isByTribunal = chance.isOneIn(5)
  let lastYear = game.today.get.year + chance.between(1, mostYears)
  move.contract = Contract(wage: float(wageStep * chance.below(300)),
                           joined: some(Date(day: 1, month: 7, year: game.today.get.year)),
                           ends: some(Date(day: 30, month: 6, year: lastYear)),
                           bonuses: {Bonus(chance.below(ord(high(Bonus)) + 1))},
                           clauses: {ReleaseClause(chance.below(ord(high(ReleaseClause)) + 1))})
  result = some(PlannedMove(kind: kind, move: move))

func carryOut*(market: var Market; plan: PlannedMove; books: Books; random: var Random) =
  let id = plan.move.player
  case plan.kind
  of lent, returned:
    market.lend(id, plan.move.newClub, books, random)
    if plan.kind == returned: market.endLoan(id, books)
  of released: market.release(id, market.game.freeTransfer.get, books)
  of sold: market.transfer(plan.move, books, random)

# --- Invented rules ---
# Rules that everybody in the invented game is put to, after a change by chance. What the original
# does then was recorded, so nothing of it is needed to compare ChampyToo with it once more.
# `rules_beside.nim` writes the recordings.

type
  InventedRule* = enum
    seemingLevels = "levels", accidents = "accidents", unknownFacts = "unknown-facts"
    answers = "answers" ## what players are worth and want, and whether they would come
    moves = "moves" ## to other clubs
    opinions = "opinions" ## of boards, and managers who come and go
  Post* = object
    ## A manager leaves a team, and begins at another one.
    leaves*: ClubId
    manager*: ManagerId
    begins*: Option[ClubId]

const
  parts* = 1 .. 6 ## of the players, each after another change
  ruleLeagues* = {england}
  ruleRecordings* = recordingFolder / "rules"
  days = [(20, 7), (15, 1), (16, 7), (3, 2), (30, 6), (1, 12)] ## with their months
  usualYear = 1997
  unknownYear = 1900 ## that somebody was born in

iterator playersIn*(game: Game; part: int): PlayerId =
  ## Every sixth one.
  for id in game.players.ids:
    if int(id) mod parts.b == part - 1: yield id

iterator playersIn*(world: World; part: int): PlayerId =
  for id in world.game.playersIn(part): yield id

iterator teamsIn*(game: Game; part: int): ClubId =
  ## Every sixth club or country with a manager.
  for id in game.clubs.ids:
    if int(id) mod parts.b == part - 1 and game.clubs[id].manager.isSome: yield id

func dayOf*(part: int): Date =
  let (day, month) = days[part - 1]
  Date(day: day, month: month, year: if month < 7: usualYear + 1 else: usualYear)

func isNewGame*(rule: InventedRule; part: int): bool = rule <= unknownFacts and part mod 2 == 1
  ## Is something made up while the game is created, and not later?

func newChance(rule: InventedRule; part: int; id = PlayerId(0)): Random =
  Random(state: uint32(1 + ord(rule) + 10 * part + 100 * int(id)))

proc beAnybody(player: var Player; today: Date; chance: var Random) =
  ## Any place and age, and anything that a player can be good at.
  if chance.isOneIn(2):
    for fit in player.positions.mitems: fit = Fit(chance.below(3))
    for fit in player.sides.mitems: fit = Fit(chance.below(3))
  if chance.isOneIn(2):
    player.born = Date(day: chance.between(1, 28), month: chance.between(1, 12),
                       year: today.year - chance.between(16, 40))
  for skill in player.attributes.mitems:
    if chance.isOneIn(4): skill = chance.between(1, 20)
  if chance.isOneIn(4): player.weakSpot = noInjury.after(chance.between(1, ord(high(Injury))))
  for season in [addr player.domesticSeason, addr player.europeanSeason]:
    season.games = chance.below(21)
    season.ratingSum = chance.between(4 * season.games, 9 * season.games)

proc forget(player: var Player; chance: var Random) =
  ## Leave a player with less than everything known.
  if chance.isOneIn(3): player.born = Date(year: unknownYear)
  if chance.isOneIn(3): player.positions.reset
  if chance.isOneIn(3): player.sides.reset
  if chance.isOneIn(3): player.ability = 0
  if chance.isOneIn(3): player.potential = [0, -1][chance.below(2)]
  let mostUnknown = chance.below(player.attributes.len + 1)
  for skill in player.attributes.mitems:
    if chance.below(player.attributes.len + 1) < mostUnknown: skill = 0

func upset(club: var Club; chance: var Random) =
  ## Any mood of the board, any time with this manager, and any money.
  club.confidence = chance.between(1, 9000)
  club.pastConfidence = if chance.isOneIn(3): chance.below(9000) else: 0
  club.trust = chance.between(5000, 9999)
  club.matchesToProve = chance.below(90)
  club.monthsInCharge = chance.below(121)
  club.cash = float(chance.below(40)) * 1.5e6 - 1e6

proc change*(world: World; rule: InventedRule; part: int) =
  ## What is different before the rule is asked about these players.
  var chance = newChance(rule, part)
  let today = dayOf(part)
  world.game.today = some(today)
  world.game.weekday = today.weekday
  world.game.isBeingSetUp = isNewGame(rule, part)
  for id in world.playersIn(part):
    world.game.players[id].beAnybody(today, chance)
    if rule == unknownFacts: world.game.players[id].forget(chance)
  if rule == opinions:
    for id in world.game.teamsIn(part): world.game.clubs[id].upset(chance)

func accidentOf*(id: PlayerId; part: int): Accident =
  ## By chance, with a certain injury, or for a certain time, after which many never recover.
  var chance = newChance(accidents, part, id)
  result = Accident(area: Area(chance.below(2)), isInMatch: chance.isOneIn(2))
  if chance.isOneIn(3): return
  result.injury = some(noInjury.after(chance.between(1, ord(high(Injury)))))
  if chance.isOneIn(2):
    result.days = some((least: chance.between(20, 250), spread: chance.between(1, 250)))
    result.isInMatch = false

func questionOf*(game: Game; id: PlayerId; part: int): Question =
  var chance = newChance(answers, part, id)
  game.ask(id, chance)

func moveOf*(game: Game; id: PlayerId; part: int): Option[PlannedMove] =
  var chance = newChance(moves, part, id)
  game.planMove(id, chance)

func note*(club: var Club; security, demands: int) =
  ## Write down what a board thinks where the comparison of two games looks.
  (club.confidence, club.trust) = (security, demands)

proc performMarket(world: World; rule: InventedRule; part: int) =
  ## Let ChampyToo ask about these players, or move them.
  let books = world.openBooks(marksExchanges = true, tell = proc (market: var Market;
    news: MoveNews; random: var Random) = discard)
  world.withMarket(market):
    market.kept = allBugs
    for id in market.game.playersIn(part):
      if rule == answers:
        let answers = market.answer(market.game.questionOf(id, part), world.random)
        market.game.players[id].note(answers)
      else:
        let plan = market.game.moveOf(id, part)
        if plan.isSome: market.carryOut(plan.get, books, world.random)

func newPosts*(game: Game; part: int): seq[Post] =
  ## The managers of these teams go. Each but the last then leads the team before his, if both are
  ## clubs or both countries.
  result = @[]
  var before = none(ClubId)
  for id in game.teamsIn(part):
    let isAlike = before.isSome and game.isNational(before.get) == game.isNational(id)
    result.add Post(leaves: id, manager: game.clubs[id].manager.get,
                    begins: if isAlike: before else: none(ClubId))
    before = some(id)

proc fill(world: World; post: Post) =
  world.dismiss(post.leaves)
  if post.begins.isSome: world.engage(post.begins.get, post.manager, allBugs)

proc exchangeManagers(world: World; part: int) =
  ## Hear all boards, and let the managers of these teams change places.
  template game: untyped = world.game
  for id in game.teamsIn(part):
    game.clubs[id].note(game.security(id, overflows = true), game.demands(id))
  for post in game.newPosts(part): world.fill(post)

proc perform*(world: World; rule: InventedRule; part: int) =
  ## Let ChampyToo do it with these players.
  case rule
  of answers, moves:
    world.performMarket(rule, part)
    return
  of opinions:
    world.exchangeManagers(part)
    return
  else: discard
  template game: untyped = world.game
  let others = Others(count: game.players.len,
                      look: proc (id: PlayerId): Profile = world.game.profile(id))
  for id in world.playersIn(part):
    case rule
    of seemingLevels:
      game.players[id].level = game.seemingLevel(game.players[id], {noPrime, skippedSkills})
    of accidents:
      var player = game.players[id]
      let exchange = game.injure(id, player, accidentOf(id, part), others, world.random)
      game.players[id] = player
      if exchange.isSome: game.players[exchange.get.player].ability = exchange.get.ability
    of unknownFacts: game.players[id] = game.complete(id, others, allBugs, world.random)
    of answers, moves, opinions: discard
