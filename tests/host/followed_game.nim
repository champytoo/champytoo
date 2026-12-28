## The whole game, kept up to date at little cost, for rules that look at everybody many times a
## day: only the records that the original has changed are read again.

import io/[layouts, records]
import original_saves/[addresses, original_memory]
import sim/games
import live_game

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

proc storeClub*(followed: FollowedGame; game: Game; id: ClubId) =
  ## Store a club that the port has changed. The same for the others below.
  let memory = followed.memory
  let (start, size) = (int(id) * clubTable.size, clubTable.size)
  memory.writeClub(id, game.clubs[id])
  copyMem(addr followed.clubs.bytes[start],
          memory.place(clubTable.start.listed + Address(start), size), size)
  followed.shortlists[int(id)] = game.clubs[id].shortlist

proc storePlayer*(followed: FollowedGame; game: Game; id: PlayerId) =
  let memory = followed.memory
  let (start, size) = (int(id) * playerTable.size, playerTable.size)
  memory.writePlayer(id, game.players[id])
  copyMem(addr followed.players.bytes[start],
          memory.place(playerTable.start.listed + Address(start), size), size)
  followed.wishes[int(id)] = game.players[id].wishes

proc storeManager*(followed: FollowedGame; game: Game; id: ManagerId) =
  var manager = game.managers[id]
  followed.memory.open(managerTable, int(id), isWriting = true).exchange(manager)
