## Rules that everybody in the invented game is put to, after a change by chance. What the original
## does then was recorded, so nothing of it is needed to compare the port with it once more.
## `rules_beside.nim` writes the recordings.

import std/[options, os]
import sim/[named_values, random]
import sim/matches/injuring
import sim/players/injuries
import sim/start/[completion, profiles]
import sim/transfers/impression
import invented_worlds, recordings
from invented/made_up_names import between

type InventedRule* = enum
  seemingLevels = "levels", accidents = "accidents", unknownFacts = "unknown-facts"

const
  parts* = 1 .. 6 ## of the players, each after another change
  ruleLeagues* = {england}
  ruleRecordings* = recordingFolder / "rules"
  days = [(20, 7), (15, 1), (16, 7), (3, 2), (30, 6), (1, 12)] ## with their months
  usualYear = 1997
  unknownYear = 1900 ## that somebody was born in

iterator playersIn*(world: World; part: int): PlayerId =
  ## Every sixth one.
  for id in world.game.players.ids:
    if int(id) mod parts.b == part - 1: yield id

func dayOf*(part: int): Date =
  let (day, month) = days[part - 1]
  Date(day: day, month: month, year: if month < 7: usualYear + 1 else: usualYear)

func isNewGame*(part: int): bool = part mod 2 == 1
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

proc change*(world: World; rule: InventedRule; part: int) =
  ## What is different before the rule is asked about these players.
  var chance = newChance(rule, part)
  let today = dayOf(part)
  world.game.today = some(today)
  world.game.weekday = today.weekday
  world.game.isBeingSetUp = isNewGame(part)
  for id in world.playersIn(part):
    world.game.players[id].beAnybody(today, chance)
    if rule == unknownFacts: world.game.players[id].forget(chance)

func accidentOf*(id: PlayerId; part: int): Accident =
  ## By chance, with a certain injury, or for a certain time, after which many never recover.
  var chance = newChance(accidents, part, id)
  result = Accident(area: Area(chance.below(2)), isInMatch: chance.isOneIn(2))
  if chance.isOneIn(3): return
  result.injury = some(noInjury.after(chance.between(1, ord(high(Injury)))))
  if chance.isOneIn(2):
    result.days = some((least: chance.between(20, 250), spread: chance.between(1, 250)))
    result.isInMatch = false

proc perform*(world: World; rule: InventedRule; part: int) =
  ## Let the port do it with these players.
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
    of unknownFacts: game.players[id] = game.complete(id, others, pageBugs, world.random)
