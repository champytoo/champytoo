## The end of a season in the original's memory.

import std/options
import mode/[season_end_clubs, season_end_managers]
import original_saves/[addresses, original_memory]
import ui/season_news
import beginnings_bridge, board_comments_bridge, boards_bridge, careers_bridge, completion_bridge,
    computer, live_game, live_moves, live_people, live_records, naming, page_display, partial_game,
    processor

export live_moves.LiveMarket, season_end_clubs, season_end_managers

type
  HostedSeasonEnd* = ref object of SeasonEnd
    live: LiveMarket ## for those who lose their clubs
    names: Option[NameTable] ## once somebody needs it
    partial: PartialGame ## for those who come
    forgetsPrime: bool ## when it is judged how good somebody is
    givesOwnSkills: bool ## to a player who becomes a manager

const
  showProgressAt = 0x184E4'u32
  usualRatingAt = 0xA3AF78'u32.listed
  # Where the original has the career that it looked at last, and how it saves one:
  (playerCareerAt, playerCareerSize) = (0x19DB78'u32.listed, 0x2D0)
  (managerCareerAt, managerCareerSize) = (0x9FAD40'u32.listed, 0xA9EC)
  (savePlayerCareerAt, saveManagerCareerAt) = (0x3C6E8'u32, 0x3C880'u32)
  cupBars = (start: 0x8D, count: 50) ## of a player: whether each competition lets him play
  countsAt = 0x458'u32 ## from `esp`: how many players were in each group before
  levelsAt = 0x567DA0'u32.listed ## what each of them can do: the ability and the consistency
  groupSize = 40000'u32
  isUsedUp = -1'i16

proc newSeasonEnd*(live: LiveMarket; forgetsPrime, givesOwnSkills: bool): HostedSeasonEnd =
  HostedSeasonEnd(people: live.computer.newLivePeople, live: live,
                  partial: live.computer.memory.newPartialGame, forgetsPrime: forgetsPrime,
                  givesOwnSkills: givesOwnSkills)

template own(ending: HostedSeasonEnd): LivePeople = LivePeople(ending.people)

template computer(ending: HostedSeasonEnd): Computer = ending.own.computer

template memory(ending: HostedSeasonEnd): OriginalMemory = ending.own.memory

method lookAgain(ending: HostedSeasonEnd) = ending.own.refresh

method showWork(ending: HostedSeasonEnd; work: string) =
  ending.computer.showBusy(describeSeasonEnd(ending.game.season, work))

method showProgress(ending: HostedSeasonEnd; done, count: int) =
  ending.computer.call(showProgressAt, {eax: done, edx: count})

method store(ending: HostedSeasonEnd; player: PlayerId) = ending.own.store(player)

method store(ending: HostedSeasonEnd; club: ClubId) = ending.own.store(club)

method store(ending: HostedSeasonEnd; manager: ManagerId) = ending.own.store(manager)

method storeUsualRating(ending: HostedSeasonEnd; rating: int) =
  ending.memory.write(usualRatingAt, int16(rating))

method storeRandom(ending: HostedSeasonEnd) = ending.own.storeRandom

func levelPlace(group: TalentGroup; skill: SharedSkill; number: int): Address =
  levelsAt + groupSize * uint32(ord(group)) + uint32(4 * number + 2 * ord(skill))

func countPlace(ending: HostedSeasonEnd; group: TalentGroup): Address =
  ending.computer.processor[esp] + countsAt + 2 * uint32(ord(group))

method keepLevels(ending: HostedSeasonEnd; levels: Levels) =
  for skill, groups in levels:
    for group, players in groups:
      for number, level in players:
        ending.memory.write(levelPlace(group, skill, number), int16(level))
      ending.memory.write(ending.countPlace(group), int16(players.len))

method takeLevels(ending: HostedSeasonEnd): Levels =
  result = default(Levels)
  for skill, groups in result.mpairs:
    for group, players in groups.mpairs:
      for number in 0 ..< int(ending.memory.read(ending.countPlace(group), int16)):
        let place = levelPlace(group, skill, number)
        players.add int(ending.memory.read(place, int16))
        ending.memory.write(place, isUsedUp)

method readNames(ending: HostedSeasonEnd; player: PlayerId) = ending.own.readNames(player)

method tell(ending: HostedSeasonEnd; player: PlayerId; page: Message) =
  ending.storeRandom
  ending.computer.showMessage(page)
  ending.lookAgain

proc forgetNames*(ending: HostedSeasonEnd) = ending.names = none(NameTable)
  ## People may have got names since the last season.

proc giveName(ending: HostedSeasonEnd; nation: ClubId; record: Address) =
  if ending.names.isNone: ending.names = some(ending.memory.readNameTable)
  ending.own.giveName(ending.names.get, nation, record)

method giveName(ending: HostedSeasonEnd; player: PlayerId) =
  ending.giveName(ending.game.players[player].nation.get, player.placeOf.address)

method forgetTransfers(ending: HostedSeasonEnd; player: PlayerId) =
  ending.memory.forgetTransfers(player)

proc clearCareer(ending: HostedSeasonEnd; start: Address; size: int; save: Address; number: int) =
  let memory = ending.memory
  zeroMem(memory.place(start, size), size)
  ending.computer.call(save, {eax: memory.readSlot, edx: number})

method clearPast(ending: HostedSeasonEnd; player: PlayerId) =
  zeroMem(ending.memory.place(player.placeOf.address + Address(cupBars.start), cupBars.count),
          cupBars.count)
  ending.clearCareer(playerCareerAt, playerCareerSize, savePlayerCareerAt, int(player))

method begin(ending: HostedSeasonEnd; player: PlayerId) =
  ending.storeRandom
  ending.memory.complete(ending.partial, player)
  ending.live.beginPlayer(ending.partial, player, isNewcomer = true, ending.forgetsPrime)
  ending.lookAgain

method release(ending: HostedSeasonEnd; player: PlayerId) =
  ending.storeRandom
  ending.live.release(player)
  ending.lookAgain

# Managers

method partWithManager(ending: HostedSeasonEnd; club: ClubId) =
  ending.storeRandom
  for routine in [retirementAt, dismissAt]: ending.computer.call(routine, {eax: int(club)})
  ending.lookAgain

method giveName(ending: HostedSeasonEnd; manager: ManagerId) =
  ending.giveName(ending.game.managers[manager].nation.get, manager.placeOf.address)

method takeName(ending: HostedSeasonEnd; manager: ManagerId; player: PlayerId) =
  const size = 8
  ending.memory.writeBytes(manager.placeOf.address,
                           ending.memory.readBytes(player.placeOf.address, size))

method clearPast(ending: HostedSeasonEnd; manager: ManagerId) =
  ending.clearCareer(managerCareerAt, managerCareerSize, saveManagerCareerAt, int(manager))

method readCareer(ending: HostedSeasonEnd; player: PlayerId): Career =
  ending.computer.readCareer(player)

method findSkills(ending: HostedSeasonEnd; player: PlayerId): Player =
  ## The original takes them from the record behind that of the last player, where mostly nobody is.
  if ending.givesOwnSkills: ending.game.players[player]
  else: ending.memory.readPlayer(PlayerId(ending.memory.countPlayers))

# Clubs

method readCrowds(ending: HostedSeasonEnd; club: ClubId): Crowds =
  ending.memory.readBook(club).crowds

method tell(ending: HostedSeasonEnd; club: ClubId; page: Message) =
  ending.storeRandom
  ending.computer.showMessage(page)
  ending.lookAgain
