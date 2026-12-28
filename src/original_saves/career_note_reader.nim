## What the original has noted about a manager. Names in a note are numbers in its book of names.
##
## Each manager has room for the same number of notes, the latest first. A note is about a team, and
## what its numbers mean depends on its kind.

import std/options
import ../io/[bytes, meanings, texts]
import ../sim/[calendar, lists]
import ../sim/managers/career_notes
import ../sim/players/careers
import ../sim/transfers/transfers
import name_table, original_memory

const
  mostNotes* = 500
  noteSize* = 0x57
  careerSize* = mostNotes * noteSize
  # Where things are in a note: when it was made, and then its numbers.
  (kindAt*, seasonAt*, dayAt*, monthAt*, yearAt*, numbersAt*) = (2, 3, 4, 5, 6, 7)
  numberSize* = 8
  numberCounts*: array[CareerEvent, int] = [2, 1, 1, 2, 2, 1, 9, 1, 1, 7, 7, 7, 7, 1, 1, 1, 1]
  firstYear* = 1900

func optional[Id: AnyId](number: int; T: typedesc[Id]): Option[Id] =
  if number >= 0: some(Id(number)) else: none(Id)

func readDeal(memory: OriginalMemory; numbers: seq[float]): Deal =
  ## The names of the player are kept by their numbers.
  func name(number: float): string = memory.readText(memory.readNameText(int(number))).decode
  Deal(firstName: numbers[0].name, secondName: numbers[1].name, club: ClubId(int(numbers[2])),
       arrival: Arrival(kind: int(numbers[3]).meaning(TransferKind), fee: numbers[4],
                        isByTribunal: numbers[5] != 0, exchanges: int(numbers[6])))

func readNote(memory: OriginalMemory; note: string): CareerNote =
  template part(place: int): int = int(note.read(place, uint8))
  result = CareerNote(team: optional(int(note.read(0, int16)), ClubId), season: part(seasonAt),
                      date: Date(day: part(dayAt), month: part(monthAt),
                                 year: firstYear + part(yearAt)),
                      event: part(kindAt).meaning(CareerEvent))
  var numbers: seq[float]
  for i in 0 ..< numberCounts[result.event]:
    numbers.add note.read(numbersAt + i * numberSize, float64)
  case result.event
  of tookOver: result.competition = optional(int(numbers[1]), CompetitionId)
  of reachedRound, leftCup, finishedLeague:
    result.competition = some(CompetitionId(int(numbers[0])))
    result.number = int(numbers[1])
  of wonCompetition, wasPromoted, wasRelegated, managerOfTheMonth, managerOfTheYear:
    result.competition = some(CompetitionId(int(numbers[0])))
  of soldPlayer, signedPlayer: result.deal = memory.readDeal(numbers)
  of earnedPoints: result.number = int(numbers[0])
  of resigned, dismissed, unusedEvent, secondUnusedEvent, thirdUnusedEvent: discard

func readNotes*(memory: OriginalMemory; career: string): seq[CareerNote] =
  ## All that is known about a manager, the latest first.
  result = @[]
  for start in countup(0, careerSize - noteSize, noteSize):
    if career.read(start + seasonAt, uint8) != 0:
      result.add memory.readNote(career[start ..< start + noteSize])
