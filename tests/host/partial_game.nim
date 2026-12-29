## The game for rules that are asked thousands of times a day, when reading all of it would take far
## too long.

import std/[options, sets]
import live_game
import io/[layouts, records]
import original_saves/original_memory
import sim/games

# --- Partial game ---
# The game for rules that are asked thousands of times a day, when reading all of it would take far
# too long: of its lists, only what was asked for is there, and up to date.
#
# The rules do not know of it, they get an ordinary `Game`. So a bridge has to refresh all that its
# rule looks at, before each time that the original asks for the rule.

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

proc refreshWithNames*(partial: PartialGame; id: ManagerId) =
  partial.refresh(id)
  partial.game.managers[id] = partial.memory.readManager(id)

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

# --- Followed game ---
# The whole game, kept up to date at little cost, for rules that look at everybody many times a
# day: only the records that the original has changed are read again.

type
  Followed[Id, T] = object
    ## The records of a kind as they were when last read, byte by byte.
    bytes: seq[byte]
  Wishes = object
    ## What the clubs that buy and sell think of a player, and he of that.
    isMarked: bool
    askingPrice, refusedOffer: float
    transferStatus: TransferStatus
    suitors, morale: int
  FollowedGame* = ref object
    memory: OriginalMemory
    clubs: Followed[ClubId, Club]
    players: Followed[PlayerId, Player]
    managers: Followed[ManagerId, Manager]
    humans: Followed[HumanId, Human]
    competitions: Followed[CompetitionId, Competition]
    wishes: seq[Wishes] ## as they were when last read or stored, for each player
    shortlists: seq[typeof(Club.shortlist)] ## the same for each club

proc followGame*(memory: OriginalMemory): FollowedGame = FollowedGame(memory: memory)
  ## Nothing was read yet.

proc refresh[Id, T](followed: var Followed[Id, T]; memory: OriginalMemory; table: RecordTable;
                    readItem: proc (memory: OriginalMemory; id: Id): T {.nimcall, noSideEffect.};
                    list: var List[Id, T]): seq[Id] {.discardable.} =
  ## Returns whose records were read again.
  let count = memory.count(table)
  let isNew = list.len < count # it may have some more, who are made up for a while
  list.items.setLen(count)
  followed.bytes.setLen(count * table.size)
  result = @[]
  for number in 0 ..< count:
    let place = memory.place(table.start.listed + Address(number * table.size), table.size)
    let seen = addr followed.bytes[number * table.size]
    if not isNew and equalMem(place, seen, table.size): continue
    copyMem(seen, place, table.size)
    list[Id(number)] = readItem(memory, Id(number))
    result.add Id(number)

func wishes(player: Player): Wishes =
  Wishes(isMarked: player.isMarked, askingPrice: player.askingPrice,
         refusedOffer: player.refusedOffer, transferStatus: player.transferStatus,
         suitors: player.suitors, morale: player.morale)

proc refresh*(followed: FollowedGame; game: var Game) =
  ## Bring a game up to date, which has to be the same one each time.
  let memory = followed.memory
  let clubs = followed.clubs.refresh(memory, clubTable, readClub, game.clubs)
  followed.shortlists.setLen(game.clubs.len)
  for id in clubs: followed.shortlists[int(id)] = game.clubs[id].shortlist
  let players = followed.players.refresh(memory, playerTable, readPlayer, game.players)
  followed.wishes.setLen(game.players.len)
  for id in players: followed.wishes[int(id)] = game.players[id].wishes
  followed.managers.refresh(memory, managerTable, readManager, game.managers)
  followed.humans.refresh(memory, humanTable, readHuman, game.humans)
  followed.competitions.refresh(memory, competitionTable, readCompetition, game.competitions)
  # The name of a person can be another one at the same place.
  for human in game.humans.items: game.managers[human.manager] = memory.readManager(human.manager)
  if game.clubsByName.len == 0: game.clubsByName = memory.readClubsByName
  memory.readFacts(game)

proc storeWishes*(followed: FollowedGame; game: var Game; id: PlayerId) =
  ## Store what the clubs think of a player now, and he of them.
  let now = game.players[id].wishes
  if followed.wishes[int(id)] == now: return
  followed.wishes[int(id)] = now
  let seen = addr followed.players.bytes[int(id) * playerTable.size]
  followed.memory.open(playerTable, int(id), isWriting = true).exchangeWishes(game.players[id])
  openRecord(seen, playerTable.size, isWriting = true).exchangeWishes(game.players[id])

proc storeWishes*(followed: FollowedGame; game: var Game; id: ClubId) =
  ## Store whom a club may want.
  template club: untyped = game.clubs[id]
  if followed.shortlists[int(id)] == club.shortlist: return
  followed.shortlists[int(id)] = club.shortlist
  let seen = addr followed.clubs.bytes[int(id) * clubTable.size]
  followed.memory.open(clubTable, int(id), isWriting = true).exchangeShortlist(club)
  openRecord(seen, clubTable.size, isWriting = true).exchangeShortlist(club)

proc storeWishes*(followed: FollowedGame; game: var Game) =
  ## Both for everybody.
  for id in game.clubs.ids: followed.storeWishes(game, id)
  for id in game.players.ids: followed.storeWishes(game, id)
