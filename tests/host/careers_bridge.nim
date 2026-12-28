## The careers of players: where the original has one in memory, and how it is kept up to date.

import std/[options, sequtils]
import io/[history_layouts, meanings, records]
import io/layouts
import original_saves/[addresses, original_memory]
import sim/games
import sim/players/careers
import sim/transfers/transfers
import computer, live_game, processor, stand_ins

const
  loadHistory = 0x3C65C'u32 ## of a player, for the current slot
  noteSeasonAt = 0x659AC'u32
  careerAt = 0x19DB78'u32.listed ## of the player whose history was loaded last
  seasonSize = 24
  seasonAt = 0xA44975'u32.listed
  firstYear = 1900

func open(memory: OriginalMemory; number: int; isWriting: bool): Record =
  let start = careerAt + uint32(number * seasonSize)
  openRecord(memory.place(start, seasonSize), seasonSize, isWriting)

func readSeasonYear(memory: OriginalMemory): int = firstYear + int(memory.read(seasonAt, uint8))

func readCareer(memory: OriginalMemory): Career =
  ## The career in memory. Behind its end all is 0, but a season can be without a year.
  result = @[]
  for number in 0 ..< mostSeasons:
    let season = memory.readBytes(careerAt + uint32(number * seasonSize), seasonSize)
    if season.allIt(it == '\0'): return
    result.add CareerSeason()
    memory.open(number, isWriting = false).exchange(result[^1])

proc writeCareer(memory: OriginalMemory; career: Career) =
  for number, season in career:
    var fields = season
    memory.open(number, isWriting = true).exchange(fields)

proc noteSeason*(computer: Computer; id: PlayerId; arrival = none(Arrival)) =
  ## Write down what a player has done this season so far, in the career that is in memory. With
  ## `arrival` it goes on at another club.
  let memory = computer.memory
  var game: Game
  memory.readFacts(game)
  var player: Player
  memory.refresh(id, player)
  let team = if player.isOnLoan: player.loanClub else: player.club
  var club: Club
  memory.refresh(team.get, club)
  if team.get in game.standIns or club.continent == some(defunct): return
  var career = memory.readCareer
  career.noteSeason(player, memory.readSeasonYear, arrival)
  career.setLen(min(career.len, mostSeasons))
  memory.writeCareer(career)

proc countSeason*(memory: OriginalMemory; id: PlayerId; team: ClubId) =
  ## Let the season of a player be that for one club, by the career that is in memory.
  var player: Player
  memory.refresh(id, player)
  player.season = memory.readCareer.sumSeason(memory.readSeasonYear, [team])
  memory.writePlayer(id, player)

proc openCareer*(computer: Computer; player: PlayerId) =
  ## Get the career of a player into memory, with this season so far.
  computer.call(loadHistory, {eax: computer.memory.readSlot, edx: int(player)})
  computer.noteSeason(player)

proc readCareer*(computer: Computer; player: PlayerId): Career =
  ## The career of a player, with this season so far.
  computer.openCareer(player)
  computer.memory.readCareer

func readArrival(computer: Computer; registers: Registers): Option[Arrival] =
  ## How the player came to his club, if that is what is new: `edx` tells whether it is, and `ebx`
  ## the kind; the fee and two flags are on the stack.
  if uint8(registers[edx] and 0xFF) == 0: return
  let stack = computer.processor[esp]
  var arrival = Arrival(kind: registers.readByte(ebx).meaning(TransferKind),
                        fee: computer.memory.read(stack + 4, float64),
                        exchanges: int(computer.memory.read(stack + 16, int8)))
  openRecord(computer.memory.place(stack + 12, 1), 1, isWriting = false)
    .exchangeFeeOrigin(0, arrival)
  some(arrival)

proc noteSeasons*(computer: Computer) =
  ## Take over how a season is written down.
  computer.standInFor(noteSeasonAt, stackArguments = 4,
                      standIn = proc (computer: Computer; registers: Registers) =
    computer.noteSeason(PlayerId(registers.readShort(eax)), computer.readArrival(registers)))
