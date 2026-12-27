## The whole game, kept up to date at little cost, for rules that look at everybody many times a
## day: only the records that the original has changed are read again.

import ../io/[layouts, records]
import ../sim/games
import guest_memory, layout, live_game

type
  Followed[Id, T] = object
    ## The records of a kind as they were when last read, byte by byte.
    bytes: seq[byte]
  FollowedGame* = ref object
    memory: GuestMemory
    clubs: Followed[ClubId, Club]
    players: Followed[PlayerId, Player]
    managers: Followed[ManagerId, Manager]
    humans: Followed[HumanId, Human]
    competitions: Followed[CompetitionId, Competition]

proc followGame*(memory: GuestMemory): FollowedGame = FollowedGame(memory: memory)
  ## Nothing was read yet.

proc refresh[Id, T](followed: var Followed[Id, T]; memory: GuestMemory; table: RecordTable;
                    readItem: proc (memory: GuestMemory; id: Id): T {.nimcall, noSideEffect.};
                    list: var List[Id, T]) =
  let count = memory.count(table)
  let isNew = list.len < count # it may have some more, who are made up for a while
  list.items.setLen(count)
  followed.bytes.setLen(count * table.size)
  for number in 0 ..< count:
    let place = memory.place(table.start.listed + Address(number * table.size), table.size)
    let seen = addr followed.bytes[number * table.size]
    if not isNew and equalMem(place, seen, table.size): continue
    copyMem(seen, place, table.size)
    list[Id(number)] = readItem(memory, Id(number))

proc refresh*(followed: FollowedGame; game: var Game) =
  ## Bring a game up to date, which has to be the same one each time.
  let memory = followed.memory
  followed.clubs.refresh(memory, clubTable, readClub, game.clubs)
  followed.players.refresh(memory, playerTable, readPlayer, game.players)
  followed.managers.refresh(memory, managerTable, readManager, game.managers)
  followed.humans.refresh(memory, humanTable, readHuman, game.humans)
  followed.competitions.refresh(memory, competitionTable, readCompetition, game.competitions)
  # The name of a person can be another one at the same place.
  for human in game.humans.items: game.managers[human.manager] = memory.readManager(human.manager)
  if game.clubsByName.len == 0: game.clubsByName = memory.readClubsByName
  memory.readFacts(game)

proc storeWishes*(followed: FollowedGame; game: var Game; id: PlayerId) =
  ## Store what the clubs think of a player now, and he of them.
  let seen = addr followed.players.bytes[int(id) * playerTable.size]
  followed.memory.open(playerTable, int(id), isWriting = true).exchangeWishes(game.players[id])
  openRecord(seen, playerTable.size, isWriting = true).exchangeWishes(game.players[id])

proc storeWishes*(followed: FollowedGame; game: var Game) =
  ## The same for everybody, and whom each club may want.
  for id, club in game.clubs.items.mpairs:
    let seen = addr followed.clubs.bytes[id * clubTable.size]
    followed.memory.open(clubTable, id, isWriting = true).exchangeShortlist(club)
    openRecord(seen, clubTable.size, isWriting = true).exchangeShortlist(club)
  for id, player in game.players.items.mpairs:
    let seen = addr followed.players.bytes[id * playerTable.size]
    followed.memory.open(playerTable, id, isWriting = true).exchangeWishes(player)
    openRecord(seen, playerTable.size, isWriting = true).exchangeWishes(player)

proc storeClub*(followed: FollowedGame; game: Game; id: ClubId) =
  ## Store a club that the port has changed. The same for the others below.
  let memory = followed.memory
  let (start, size) = (int(id) * clubTable.size, clubTable.size)
  memory.writeClub(id, game.clubs[id])
  copyMem(addr followed.clubs.bytes[start],
          memory.place(clubTable.start.listed + Address(start), size), size)

proc storePlayer*(followed: FollowedGame; game: Game; id: PlayerId) =
  let memory = followed.memory
  let (start, size) = (int(id) * playerTable.size, playerTable.size)
  memory.writePlayer(id, game.players[id])
  copyMem(addr followed.players.bytes[start],
          memory.place(playerTable.start.listed + Address(start), size), size)

proc storeManager*(followed: FollowedGame; game: Game; id: ManagerId) =
  var manager = game.managers[id]
  followed.memory.open(managerTable, int(id), isWriting = true).exchange(manager)
  for id in game.players.ids: followed.storeWishes(game, id)
