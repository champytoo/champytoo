## The game for rules that are asked thousands of times a day, when reading all of it would take far
## too long: of its lists, only what was asked for is there, and up to date.
##
## The rules do not know of it, they get an ordinary `Game`. So a bridge has to refresh all that its
## rule looks at, before each time that the original asks for the rule.

import std/[options, sets]
import original_saves/original_memory
import sim/games
import live_game

type PartialGame* = ref object
  memory: OriginalMemory
  game*: Game ## without any names, unless something else is said

proc newPartialGame*(memory: OriginalMemory): PartialGame = PartialGame(memory: memory)
  ## A game of which nothing was read yet.

proc refreshFacts*(partial: PartialGame) =
  ## All that is not in a list, such as the date.
  partial.memory.readFacts(partial.game)

proc refresh[Id, T](partial: PartialGame; list: var List[Id, T]; id: Id) =
  if list.len <= int(id): list.items.setLen(int(id) + 1)
  partial.memory.refresh(id, list[id])

proc refresh*(partial: PartialGame; id: ClubId) = partial.refresh(partial.game.clubs, id)

proc refresh*(partial: PartialGame; id: ManagerId) = partial.refresh(partial.game.managers, id)

proc refresh*(partial: PartialGame; id: HumanId) = partial.refresh(partial.game.humans, id)

proc refresh*(partial: PartialGame; id: PlayerId) = partial.refresh(partial.game.players, id)

proc refreshBasics*(partial: PartialGame; id: PlayerId) =
  ## Only the most important of a player, for a look at all of them.
  if partial.game.players.len <= int(id): partial.game.players.items.setLen(int(id) + 1)
  partial.memory.refreshBasics(id, partial.game.players[id])

proc refresh*(partial: PartialGame; id: CompetitionId) =
  partial.refresh(partial.game.competitions, id)

proc refreshWithNames*(partial: PartialGame; id: ClubId) =
  ## A team with all its names, which nothing else here has.
  partial.refresh(id)
  partial.game.clubs[id] = partial.memory.readClub(id)

proc refreshWithNames*(partial: PartialGame; id: PlayerId) =
  partial.refresh(id)
  partial.game.players[id] = partial.memory.readPlayer(id)

proc refreshWithNames*(partial: PartialGame; id: ManagerId) =
  partial.refresh(id)
  partial.game.managers[id] = partial.memory.readManager(id)

proc refreshWithNames*(partial: PartialGame; id: CompetitionId) =
  partial.refresh(id)
  partial.game.competitions[id] = partial.memory.readCompetition(id)

proc refreshCompetitions*(partial: PartialGame) =
  ## All competitions, with their names.
  partial.game.competitions.items.setLen(partial.memory.countCompetitions)
  for id in partial.game.competitions.ids:
    partial.game.competitions[id] = partial.memory.readCompetition(id)

proc refreshGround*(partial: PartialGame; club: ClubId) =
  ## A club and where it plays.
  partial.refresh(club)
  partial.memory.refreshGround(club, partial.game.clubs[club])

proc refreshLeader*(partial: PartialGame; club: ClubId) =
  ## The manager of a club, and the person who plays as him.
  let id = partial.game.clubs[club].manager
  if id.isNone: return
  partial.refresh(partial.game.managers, id.get)
  let human = partial.game.managers[id.get].human
  if human.isSome: partial.refresh(partial.game.humans, human.get)

proc refreshLedClub*(partial: PartialGame; club: ClubId) =
  ## A club and who leads it.
  partial.refresh(club)
  partial.refreshLeader(club)

proc refreshTeam*(partial: PartialGame; club: ClubId) =
  ## A club or a national team with its manager, its players, the countries that all of these are
  ## from, and the clubs that they belong to.
  partial.refreshLedClub(club)
  var nations, owners: HashSet[ClubId]
  proc refreshNation(id: Option[ClubId]) =
    if id.isSome and not nations.containsOrIncl(id.get): partial.refresh(id.get)
  let squad = partial.game.clubs[club].squad # a copy, as the list of clubs may move when it grows
  refreshNation(partial.game.clubs[club].nation)
  for member in squad:
    if member.isSome:
      partial.refresh(member.get)
      refreshNation(partial.game.players[member.get].nation)
      let owner = partial.game.players[member.get].club
      if owner.isSome and owner.get != club and not owners.containsOrIncl(owner.get):
        partial.refreshLedClub(owner.get)

proc refreshDivisions*(partial: PartialGame; club: ClubId) =
  ## The division of a club, and all above it.
  var division = partial.game.clubs[club].division
  while division.isSome:
    partial.refresh(division.get)
    division = partial.game.competitions[division.get].divisionAbove
