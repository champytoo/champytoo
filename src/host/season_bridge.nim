## The end of a season for the players, by the port's rules in the place of the first part of the
## original's routine: who gets better or worse, who retires, and the young player who comes for
## him.

import std/options
import ../sim/[contract_days, development, market, newcomers, season_review, shortlists]
import ../ui/season_news
import beginnings_bridge, completion_bridge, computer, guest_memory, layout, live_game, live_moves,
    live_people, naming, page_display, partial_game, processor, stand_ins

const
  begunAt = 0x46F44'u32
  firstPlayerAt = 0x47244'u32 ## in a loop over all ranks, before it looks for the player
  shareOutAt = 0x47B84'u32 ## before all abilities are shared out again
  playersDoneAt = 0x47E55'u32 ## where it goes on with the managers
  showProgressAt = 0x184E4'u32
  stepsShown = (most: 0xA06EE8'u32.listed, count: 0xA06D50'u32.listed) ## of the bar on the page
  steps = 55'i32
  usualRatingAt = 0xA3AF78'u32.listed
  saveCareerAt = 0x3C6E8'u32
  (careerAt, careerSize) = (0x19DB78'u32.listed, 0x2D0) ## of the player whom it is about now
  rankAt = 0x484'u32 ## from `esp`
  countsAt = 0x458'u32 ## the same, of the players in each group before
  levelsAt = 0x567DA0'u32.listed ## of each of them: the ability and the consistency
  groupSize = 40000'u32
  isUsedUp = -1'i16
  retiringAt = pausePlace + 0x800
    ## The number after that of the player whose page is open, or 0: if the game is saved then, it
    ## goes on with him.
  (cupBarsAt, cupCount) = (0x8D, 50) ## of a player: whether each competition lets him play

type
  Sharing = enum
    ## What is shared out, in the order that it is kept in.
    abilities, consistencies
  SeasonEnd = ref object
    people: LivePeople
    live: LiveMarket ## for those who lose their clubs
    names: NameTable
    partial: PartialGame ## for those who come
    forgetsPrime: bool ## when it is judged how good somebody is

template memory(ending: SeasonEnd): GuestMemory = ending.people.memory

template game(ending: SeasonEnd): untyped = ending.people.market.game

proc showWork(ending: SeasonEnd; work: string) =
  ending.people.computer.showBusy(describeSeasonEnd(ending.game.season, work))

func recordOf(id: PlayerId): Address =
  playerTable.start.listed + Address(int(id) * playerTable.size)

proc clearCareer(ending: SeasonEnd; id: PlayerId) =
  ## Nothing is known of a newcomer from before.
  let memory = ending.memory
  zeroMem(memory.place(id.recordOf + Address(cupBarsAt), cupCount), cupCount)
  zeroMem(memory.place(careerAt, careerSize), careerSize)
  ending.people.computer.call(saveCareerAt, {eax: memory.readSlot, edx: int(id)})

proc replace(ending: SeasonEnd; id: PlayerId) =
  ## Let a young player come for one who has retired.
  let (people, computer) = (ending.people, ending.people.computer)
  template player: untyped = ending.game.players[id]
  people.giveName(ending.names, player.nation.get, id.recordOf)
  let (club, manager) = (player.club.get, player.manager)
  ending.game.leaveTeams(id)
  player.born = ending.game.drawBirth(id, ending.memory.countPlayers, people.random)
  ending.game.joinFirstClub(id, people.random)
  ending.game.forgetPast(player)
  people.store(id)
  for team in [club, player.club.get, player.nation.get]: people.store(team)
  if manager.isSome: people.store(manager.get)
  ending.clearCareer(id)
  people.storeRandom
  computer.memory.complete(ending.partial, id)
  ending.live.beginPlayer(ending.partial, id, isNewcomer = true, ending.forgetsPrime)
  people.refresh
  if ending.game.hasContract(player.club.get):
    people.market.signFirstContract(id, people.random)
    people.store(id)

proc forget(ending: SeasonEnd; id: PlayerId) =
  ## No club wants a player any more who has retired, and he is in no list of transfers.
  for club in ending.game.clubs.ids:
    if not ending.game.isOnShortlist(id, club): continue
    ending.game.dropFromShortlist(club, id)
    ending.people.store(club)
  ending.memory.forgetTransfers(id)

proc retire(ending: SeasonEnd; id: PlayerId) =
  ## Tell the person whom it concerns about a player who stops, and put another one in his place.
  let (people, memory) = (ending.people, ending.memory)
  let team = ending.game.teamToTell(id)
  if team.isSome:
    people.storeRandom
    people.readNames(id)
    memory.write(retiringAt, uint16(int(id) + 1))
    people.computer.showMessage(describeRetirement(ending.game.players[id], team.get,
                                                   people.market.today))
    memory.write(retiringAt, 0'u16)
    people.refresh
  ending.forget(id)
  ending.replace(id)

proc develop(ending: SeasonEnd; id: PlayerId; rank: int) =
  ## All that the end of a season does to a player.
  let people = ending.people
  var player = ending.game.players[id]
  let age = player.age(people.market.today)
  let development = player.develop(age, rank, ending.memory.countPlayers, people.random)
  let reason = ending.game.decideRetirement(player, development, people.random)
  player.isMarked = true
  ending.game.players[id] = player
  people.store(id)
  if reason != staysInGame: ending.retire(id)
  elif ending.game.isGivenUp(player, development):
    people.storeRandom
    ending.live.release(id)
    people.refresh

proc rankTheRest(ending: SeasonEnd): seq[PlayerId] =
  ## All players for whom the season has not ended yet, from the best.
  for id in ending.game.players.rankBySeason(ending.game.usualRating):
    if not ending.game.players[id].isMarked: result.add id

proc developAll(ending: SeasonEnd) =
  ## Go through all players, or through those who are left if the game was saved meanwhile.
  let (computer, memory) = (ending.people.computer, ending.memory)
  ending.people.refresh
  ending.names = memory.readNameTable
  let count = memory.countPlayers
  let place = computer.processor[esp] + rankAt
  var rank = int(memory.read(place, int16))
  proc goOn() =
    computer.call(showProgressAt, {eax: rank, edx: count})
    inc rank
    memory.write(place, int16(rank))
  let retiring = int(memory.read(retiringAt, uint16))
  let ranking = ending.rankTheRest
  if retiring > 0:
    ending.retire(PlayerId(retiring - 1))
    goOn()
  for id in ranking:
    ending.develop(id, rank)
    goOn()
  ending.people.storeRandom

func levelPlace(group: TalentGroup; sharing: Sharing; number: int): Address =
  levelsAt + groupSize * uint32(ord(group)) + uint32(4 * number + 2 * ord(sharing))

proc noteLevels(ending: SeasonEnd) =
  ## Write down what the players of each group can do, for `shareOutAll`.
  let (computer, memory) = (ending.people.computer, ending.memory)
  var counts: array[TalentGroup, int]
  for id, player in ending.game.players:
    let group = ending.game.talentGroup(player)
    memory.write(levelPlace(group, abilities, counts[group]), int16(player.ability))
    memory.write(levelPlace(group, consistencies, counts[group]),
                 int16(player.attributes[consistency]))
    inc counts[group]
    computer.call(showProgressAt, {eax: int(id), edx: ending.game.players.len})
  for group, count in counts:
    memory.write(computer.processor[esp] + countsAt + 2 * uint32(ord(group)), int16(count))

proc review(ending: SeasonEnd) =
  ## See how the season was, before anybody changes.
  let (people, memory) = (ending.people, ending.memory)
  people.refresh
  ending.showWork("Reset Shortlists")
  memory.write(stepsShown.most, steps)
  memory.write(stepsShown.count, 0'i32)
  ending.game.forgetWishes
  for id in ending.game.clubs.ids: people.store(id)
  ending.showWork("Assessing Players")
  ending.noteLevels
  for player in ending.game.players.items.mitems: player.isMarked = false
  for id in ending.game.players.ids: people.store(id)
  memory.write(usualRatingAt, int16(ending.game.players.averageRating))
  ending.showWork("Retiring/Updating Players")
  memory.write(people.computer.processor[esp] + rankAt, 0'i16)

proc takeLevels(memory: GuestMemory; group: TalentGroup; sharing: Sharing; count: int): seq[int] =
  ## What the players of a group could do before the end of the season. It is there only once.
  for number in 0 ..< count:
    let start = levelPlace(group, sharing, number)
    result.add int(memory.read(start, int16))
    memory.write(start, isUsedUp)

func listLevels(game: Game; group: TalentGroup; sharing: Sharing): seq[Rated] =
  for id, player in game.players:
    if game.talentGroup(player) == group:
      result.add (id, case sharing
                      of abilities: player.ability
                      of consistencies: player.attributes[consistency])

proc shareOutAll(ending: SeasonEnd) =
  ending.people.refresh
  ending.showWork("Sorting Players")
  let (computer, memory) = (ending.people.computer, ending.memory)
  let stack = computer.processor[esp]
  var game = memory.readGame
  for player in game.players.items.mitems: player.isMarked = false
  for sharing in Sharing:
    for group in TalentGroup:
      let count = int(memory.read(stack + countsAt + 2 * uint32(ord(group)), int16))
      let before = memory.takeLevels(group, sharing, count)
      for number, (id, level) in game.listLevels(group, sharing).shareOut(before):
        case sharing
        of abilities: game.players[id].ability = level
        of consistencies: game.players[id].attributes[consistency] = level
        game.players[id].isMarked = true
        computer.call(showProgressAt, {eax: number, edx: count})
  for id, player in game.players.items.mpairs:
    player.updateUsualLevel
    memory.writePlayer(PlayerId(id), player)

proc endSeasons*(live: LiveMarket; forgetsPrime: bool) =
  ## Take over from now on.
  let computer = live.computer
  let ending = SeasonEnd(people: computer.newLivePeople, live: live,
                         partial: computer.memory.newPartialGame,
                         forgetsPrime: forgetsPrime)
  computer.standInForPart(shareOutAt, playersDoneAt, proc (computer: Computer) = ending.shareOutAll)
  computer.standInForPart(begunAt, firstPlayerAt, proc (computer: Computer) = ending.review)
  computer.standInForPart(firstPlayerAt, shareOutAt, proc (computer: Computer) = ending.developAll)
