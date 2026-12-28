## The best seasons of clubs, noted by the port's rules in the place of the original's.

import std/options
import ../io/texts
import ../original_saves/[guest_memory, live_facts, live_game, live_names, live_records]
import ../sim/[best_seasons, club_records, games]
import ../ui/record_news
import computer, fixture_list, led_teams, page_display, processor, stand_ins

const
  noteBestAt* = 0x2DE5C'u32
  seasonsWithoutNews = 2 ## at first almost everything is a record

func readRecordName*(memory: GuestMemory; number: int): string =
  ## One of the names of whoever holds a record.
  memory.readText(memory.readNameText(number and 0xFFFF)).decode

func readHolder(memory: GuestMemory; names: HolderNames): string =
  ## The whole name.
  let (first, second) = (memory.readRecordName(names.first), memory.readRecordName(names.second))
  if first == "": second else: first & " " & second

proc noteBest*(computer: Computer; id: ClubId) =
  ## See what a club has done better in this season than ever, and tell the person who leads it.
  let memory = computer.memory
  var club: Club
  memory.refresh(id, club)
  let facts = SeasonFacts(isOver: computer.countDaysToSeason(id, memory.readToday.get).isNone,
                          matchesPlayed: club.matchesPlayed)
  var best = memory.readBest(id)
  let news = best.note(memory.readSeason(id), facts)
  memory.writeBest(id, best)
  if news == {} or id notin memory.listLedTeams: return
  let game = memory.readGame # which takes much longer than all the rest
  if game.seasonsBegun <= seasonsWithoutNews: return
  for kind in news:
    let names = best.holderOf(kind)
    let holder = if names.isSome: memory.readHolder(names.get) else: ""
    computer.showMessage(game.tellRecord(id, best, kind, holder))

proc noteBestSeasons*(computer: Computer) =
  ## Take this over from now on.
  computer.standInFor(noteBestAt, proc (computer: Computer; registers: Registers): int32 =
    computer.noteBest(ClubId(registers.readShort(eax))))
