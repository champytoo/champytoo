## Finding the way on the pages of the calendar, for the tests that compare them.

import std/options
import host/[computer, fixture_pages_bridge, live_game, processor]
import original_saves/[addresses, original_memory]
import sim/games
import pairs, player

const
  anything* = -1
  (nextDayPage*, previousDayPage*) = (1, 0)
  arsenal* = "Arsenal"
  humanCountAt = 0xA4495A'u32.listed
  todayAt = 0xA4496C'u32.listed ## the day, and then the month and the year

func dayArguments(date: Date; team = anything): seq[(Register, int)] =
  @[(eax, date.day), (edx, date.month), (ebx, date.year - 1900), (ecx, team)]

proc open*(pair: Pair; listing: Address; registers: seq[(Register, int)]; stack: seq[int];
          where: string): bool =
  ## Call a page in both that also takes arguments on the stack. True if it waits for the player.
  proc begin(player: player.Player) =
    let answer = new Option[int32]
    player.answer = answer
    player.perform(proc () =
      player.computer.call(listing, registers, stack)
      answer[] = some(0'i32))
  pair.act(where, begin).isNone

proc openDay*(pair: Pair; date: Date; team = anything; competition = anything;
             canChangeDate = false): bool =
  pair.open(dayPageAt, dayArguments(date, team), @[competition, ord(canChangeDate)],
            $date & " " & $team & " " & $competition)

proc finish*(pair: Pair; where: string) =
  ## Go through all messages.
  while pair.press(doneControl, where).isNone: discard

func findTeam*(game: Game; name: string): ClubId =
  for id, club in game.clubs:
    if club.englishShortName == name: return id
  raise newException(KeyError, "there is no such team")

func pickControls*(pair: Pair; first: int; count = 20): seq[int] =
  ## Those with these numbers.
  result = @[]
  for number in pair.original.controlNumbers:
    if number in first ..< first + count: result.add number

proc readReports*(pair: Pair; first: int; where: string) =
  ## Look at all matches on the page that are over.
  for number in pair.pickControls(first):
    pair.press(number, where & " report " & $number)
    pair.press(doneControl, where & " after report " & $number)

proc goTo*(memory: OriginalMemory; day, month: int) =
  ## Make it another day of the season.
  memory.write(todayAt, uint8(day))
  memory.write(todayAt + 2, uint8(month))
  memory.write(todayAt + 3, uint8(if month > 6: 97 else: 98))

proc employ*(memory: OriginalMemory; clubs: varargs[string]) =
  ## Let people play as the managers of these clubs.
  let game = memory.readGame
  for i, club in clubs:
    let id = game.clubs[game.findTeam(club)].manager.get
    var manager = game.managers[id]
    manager.human = some(HumanId(i))
    memory.writeManager(id, manager)
    if i >= game.humans.len: # there were not so many before
      memory.writeHuman(HumanId(i), Human(manager: id))
      memory.write(humanCountAt, uint8(i + 1))
