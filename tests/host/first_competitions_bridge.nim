## The competitions of a new game, put into the original's memory.

import std/[options, sequtils, tables]
import io/texts
import original_saves/[addresses, famous_competition_reader, original_memory, stored_name_book]
import sim/[competition_past, games, name_book, official_competitions, past_finals]
import computer, creation_bridge, live_facts, live_game, live_tables

const
  competitionCount = 0xA3AF2C'u32.listed
  textsAt = [0'u32, 4, 8, 12] ## the code, the mark, the short name and the name
  photoAt = 0x10'u32
  (pointMoneyAt, winnerMoneyAt) = (0x28'u32, 0x38'u32)
  recordSize = 0x7D4
  finalsAt = 0x5D4'u32
  finalSize = 8
  (hostAt, winnerAt, runnerUpAt, isSharedAt) = (1'u32, 3'u32, 5'u32, 7'u32)
  firstYear = 1900
  nobody = -2'i16

proc writeOfficial(memory: OriginalMemory; live: StoredBook; number: int;
                   official: OfficialCompetition) =
  let id = CompetitionId(number)
  let start = id.placeOf.address
  zeroMem(memory.place(start, recordSize), recordSize)
  # First, because the end of a long name is where the next field begins.
  memory.writeBytes(start + photoAt, official.photo.encode & "\0")
  memory.writeCompetition(id, official.competition)
  for i, text in official.texts:
    memory.write(start + textsAt[i], live.find(text, competitions))
  memory.write(start + pointMoneyAt, official.pointMoney)
  memory.write(start + winnerMoneyAt, official.winnerMoney)

proc loadCompetitions*(computer: Computer) =
  ## All of them, but without who has won them before: there are no teams yet.
  let memory = computer.memory
  let officials = officialCompetitions(memory.readPlayedLeagues)
  var live = memory.readBook
  for _ in 1 .. 2: # the original names them once more when it has the teams
    for number, official in officials:
      for text in official.texts: discard live.book.share(text, competitions, number)
  computer.memory.writeBook(live)
  var marks: seq[string]
  for number, official in officials:
    memory.writeOfficial(live, number, official)
    marks.add official.mark
  memory.shareOutTables(officials.mapIt(it.competition.groups))
  memory.write(competitionCount, int16(officials.len))
  memory.findFamous(marks)

proc writeFinal(memory: OriginalMemory; start: Address; final: NamedFinal;
                find: proc (name: string): int16 {.gcsafe.}) =
  memory.write(start, uint8(final.year - firstYear))
  memory.write(start + hostAt, if final.host == "": 0'i16 else: find(final.host))
  memory.write(start + winnerAt, if final.winner.isSome: find(final.winner.get) else: nobody)
  memory.write(start + runnerUpAt, find(final.runnerUp))
  memory.write(start + isSharedAt, uint8(final.isShared))

proc writeLastFinal*(memory: OriginalMemory; id: CompetitionId; final: PastFinal) =
  ## Let these two have won it and lost it last.
  let start = id.placeOf.address + finalsAt
  memory.write(start + winnerAt, int16(final.winner.get))
  memory.write(start + runnerUpAt, int16(final.runnerUp.get))

proc loadPastFinals*(computer: Computer; mixesUpClubs: bool) =
  ## Who has won each competition in the years before, now that there are teams.
  let memory = computer.memory
  let book = memory.readBook.book
  let (clubsByName, nationsByName) = (book.index(clubs), book.index(nations))
  let unknown = int(clubsByName.findUnknownClub)
  let finals = readPastFinals()
  for number, official in officialCompetitions(memory.readPlayedLeagues):
    let isOfNations = official.competition.kind == international
    proc find(name: string): int16 {.gcsafe.} =
      let wanted = if mixesUpClubs: name.misname else: name
      let club = if isOfNations: none(int) else: clubsByName.find(wanted)
      int16(club.get(nationsByName.find(wanted).get(unknown)))
    for i, final in finals.getOrDefault(official.mark):
      memory.writeFinal(CompetitionId(number).placeOf.address + finalsAt + uint32(i * finalSize),
                        final, find)
