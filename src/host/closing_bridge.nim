## The last day of a season for the books, by the port in the place of the original's routine.

import ../mode/[closing_books, manager_tables]
import ../sim/[games, manager_tables]
import ../ui/display
import best_managers, club_records_bridge, computer, guest_memory, layout, live_awards,
    live_european_points, live_game, live_records, processor, stand_ins

type HostedBooks = ref object of BookOffice
  computer: Computer
  display: Display

const
  begunAt = 0x48699'u32
  overAt = 0x488A0'u32
  chaptersAt: array[Chapter, Address] = [0x48708'u32, 0x487E2, 0x487FA]
    ## where a saved game goes on, with a number in `edi`
  showProgressAt = 0x184E4'u32
  stepsPerChapter = (address: 0xA06EE8'u32.listed, value: 15'i32)
  stepsShownAt = 0xA06D50'u32.listed
  loadCareerAt = 0x3C65C'u32
  saveCareerAt = 0x3C6E8'u32
  noteSeasonAt = 0x659AC'u32
  loadSeasonsAt = 0x3BF80'u32 ## of a club
  saveSeasonsAt = 0x3BFFC'u32
  saveHallOfFameAt = 0x366AC'u32
  programTitle = "Championship Manager 97-98"

method count(office: HostedBooks; chapter: Chapter): int =
  case chapter
  of ofPlayers: office.computer.memory.count(playerTable)
  of ofClubs: office.computer.memory.count(clubTable)
  of ofAll: 1

method remember(office: HostedBooks; bookmark: Bookmark) =
  office.computer.continueAt(chaptersAt[bookmark.chapter], edi, bookmark.number)

method showProgress(office: HostedBooks; done, count: int) =
  office.computer.call(showProgressAt, {eax: done, edx: count})

method closePlayer(office: HostedBooks; player: PlayerId) =
  let computer = office.computer
  let career = {eax: computer.memory.readSlot, edx: int(player)}
  computer.call(loadCareerAt, career)
  computer.call(noteSeasonAt, {eax: int(player), edx: 0, ebx: 0}, 0, 0, 0, 0)
  computer.call(saveCareerAt, career)

method closeClub(office: HostedBooks; club: ClubId) =
  let computer = office.computer
  computer.noteBest(club)
  let seasons = {eax: computer.memory.readSlot, edx: int(club)}
  computer.call(loadSeasonsAt, seasons)
  computer.memory.closeSeason(club)
  computer.call(saveSeasonsAt, seasons)

method closeAwards(office: HostedBooks) = office.computer.memory.closeAwards

method closeHallOfFame(office: HostedBooks) =
  let memory = office.computer.memory
  memory.writeBestManagers(memory.readBestManagers.rankBest(memory.readGame.listPeople))
  office.computer.call(saveHallOfFameAt, noRegisters)

method closeEurope(office: HostedBooks) =
  office.computer.memory.closeEuropeanSeason(office.computer.memory.readGame)

method countSeason(office: HostedBooks) = office.computer.memory.countSeason

proc begin(office: HostedBooks) =
  let memory = office.computer.memory
  office.display.showBusy(Message(heading: programTitle, text: "Updating (pre-season)",
                                    isLine: true))
  memory.write(stepsPerChapter.address, stepsPerChapter.value)
  memory.write(stepsShownAt, 0'i32)
  office.closeBooks

proc closeSeasons*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = HostedBooks(computer: computer, display: display)
  proc takeOver(place: Address; action: proc () {.gcsafe.}) =
    computer.takeOverAt(place, proc () =
      let before = computer.processor.readRegisters
      action()
      computer.processor.writeRegisters(before)
      computer.processor[eip] = overAt.listed)
  takeOver(begunAt, proc () = office.begin)
  proc continueFrom(chapter: Chapter; place: Address) =
    takeOver(place, proc () =
      let number = int(computer.processor[edi] and 0xFFFF)
      office.closeBooks(Bookmark(chapter: chapter, number: number)))
  for chapter, place in chaptersAt: continueFrom(chapter, place)
