## Slips of the original that the port does not have and that no setting brings back. Without them
## the original can be compared with it as a whole.

import std/[options, sequtils, tables]
import host/[computer, live_game, live_names, processor, team_choice_bridge]
from io/history_layouts import mostSeasons
import original_saves/[addresses, club_reader, original_memory]
import sim/[games, new_managers]
from sim/name_book import familyNames

const
  familyNameAt = 4 ## in the record of a player
  isPlayingAt = 0x177'u32 ## in that of a club
  currentCompetitionAt = 0xA42B1C'u32.listed
  substitutesAt = 0x172D48'u32.listed
  competitionSize = 0x7D4'u32
  (playersAtOnce, shirtsOfSquad) = (11, 16)
  drawNumberAt = 0x1E3C8'u32
  askControlAt = 0x13CE0'u32

proc shareFamilyNames*(memory: OriginalMemory) =
  ## The original has some family names twice in its list, and takes players with the one and the
  ## other for no namesakes. The port knows better: let there be only one of each. That goes for
  ## players who are made up later too.
  var first: Table[string, Address]
  proc share(place: Address; space = 0'u32) =
    ## In the list each name has a space in front of it.
    let text = memory.read(place, Address) + space
    memory.write(place, first.mgetOrPut(memory.readText(text), text) - space)
  let count = int(memory.read(nameCount, uint32))
  let names = memory.view(nameRecords, count, NameRecord)
  for i in 0 ..< count:
    if names[i].kind == uint8(ord(familyNames)):
      share(nameRecords + Address(i * sizeof(NameRecord)), space = 1)
  for id in 0 ..< memory.countPlayers: share(PlayerId(id).placeOf.address + familyNameAt)

func countShirtsInUse(memory: OriginalMemory; club: ClubId): int =
  ## Of a team that plays now, only those for the match count.
  if memory.read(club.placeOf.address + isPlayingAt, uint8) == 0: return shirtsOfSquad
  let competition = memory.read(currentCompetitionAt, uint8)
  playersAtOnce + int(memory.read(substitutesAt + competition * competitionSize, uint8))

proc tellNamesakesApart*(hosted: Computer) =
  ## The original takes the same name for two if it has it twice, as it does for players who are
  ## made up later. And while a team is changed, it does not count whoever is about to get a shirt:
  ## it writes `Kooiman` for one who comes on, though another one plays.
  const hasNamesakeAt = 0x6786C'u32
  hosted.onReaching(hasNamesakeAt, proc (computer: Computer) =
    let memory = computer.memory
    func nameOf(id: PlayerId): string =
      memory.readText(memory.read(id.placeOf.address + familyNameAt, Address))
    let id = PlayerId(computer.processor[eax] and 0xFFFF)
    let club = ClubId(computer.processor[edx] and 0xFFFF)
    let shirts = memory.readClub(club).shirts
    let inUse = (1 .. memory.countShirtsInUse(club)).mapIt(shirts[it].wearer).filterIt(it.isSome)
    let sharers = inUse.countIt(it.get.nameOf == id.nameOf)
    let own = if some(id) in inUse: 1 else: 0
    computer.processor[eax] = uint32(sharers > own)
    computer.returnFromRoutine)

proc drawNothingForChoice*(hosted: Computer) =
  ## The original draws a number when somebody has to choose a team, and does nothing with it.
  var isChoosing = false
  hosted.onReaching(chooseTeamAt, proc (computer: Computer) = isChoosing = true)
  hosted.onReaching(drawNumberAt, proc (computer: Computer) =
    if isChoosing:
      isChoosing = false
      computer.returnFromRoutine)

proc clearDesks*(hosted: Computer) =
  ## Whoever leaves the game leaves all that was theirs to the next one who joins it, such as what
  ## they looked for in the search, and that they are on holiday. Let all begin like the last one,
  ## whose place nobody ever has.
  func placeOf(number: int): tuple[address: Address, size: int] = HumanId(number).placeOf
  var count = mostHumans
  hosted.onReaching(askControlAt, proc (computer: Computer) =
    let memory = computer.memory
    let now = memory.listHumans.len
    let (fresh, size) = placeOf(mostHumans - 1)
    for number in now ..< count:
      memory.writeBytes(placeOf(number).address, memory.readBytes(fresh, size))
    count = now)

proc endCareers*(hosted: Computer) =
  ## The original counts seasons until one has no year. A career of all the seasons that there can
  ## be has none like that, and it goes on in what lies behind it. Let it stop there.
  const (isSeasonAt, seasonsAreCountedAt) = (0x62818'u32, 0x6288E'u32)
  hosted.onReaching(isSeasonAt, proc (computer: Computer) =
    if (computer.processor[ecx] and 0xFF) == mostSeasons:
      computer.processor[eip] = seasonsAreCountedAt.listed)

proc beginLines*(hosted: Computer) =
  ## The line of a team's way through a league begins at its first match in the original. For
  ## countries, whose places after some matches are not known, it begins later, and then with a line
  ## from wherever something was drawn before, all of it in the color of that. Let it begin at the
  ## first place, in its own color.
  const
    (graphAt, linePartAt) = (0x15EDC'u32, 0x164EC'u32)
    (penColor, penX, penY) = (0xADFE5C'u32.listed, 0xADFE62'u32.listed, 0xADFE64'u32.listed)
    lineColor = 0xA9'u16
    columnAt = 0x70'u32 ## in the routine's own memory
  var isFirst = false
  hosted.onReaching(graphAt, proc (computer: Computer) = isFirst = true)
  hosted.onReaching(linePartAt, proc (computer: Computer) =
    if not isFirst: return
    isFirst = false
    let (memory, processor) = (computer.memory, computer.processor)
    memory.write(penColor, lineColor)
    memory.write(penX, memory.read(Address(processor[esp]) + columnAt, uint16))
    memory.write(penY, uint16(processor[edx] and 0xFFFF)))

proc refreshMoods*(hosted: Computer) =
  ## The page of a player shows for as long as it is open how he felt when it was opened, even after
  ## he was put on the transfer list from there. Let it show how he feels now.
  const
    skillIsShownAt = 0x5FE35'u32
    (shownMoodAt, shownPlayerAt) = (0x26'u32, 0x3A'u32) ## in the routine's own memory
    moodAt = 0xED'u32 ## in the record of a player
  hosted.onReaching(skillIsShownAt, proc (computer: Computer) =
    let (memory, own) = (computer.memory, Address(computer.processor[ebp]))
    let player = PlayerId(memory.read(own + shownPlayerAt, uint16))
    memory.write(own + shownMoodAt, memory.read(player.placeOf.address + moodAt, uint8)))

proc mendSlips*(hosted: Computer) =
  hosted.drawNothingForChoice
  hosted.tellNamesakesApart
  hosted.clearDesks
  hosted.endCareers
  hosted.beginLines
  hosted.refreshMoods
