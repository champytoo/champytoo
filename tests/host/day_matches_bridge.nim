## The matches of a day one after the other, in the place of the original's routine that has them
## played.
##
## What it calls for each match is still called from the same places, with the number of the match
## in the same register. So a game that was saved during a match goes on after it, whoever saved it.

import std/options
import mode/day_matches
import original_saves/[addresses, fixture_reader, original_memory]
import sim/[games, squads, teams]
import ui/[day_notes, display]
import computer, led_teams, live_game, partial_game, processor, stand_ins

type
  HostedMatches = ref object of MatchOffice
    computer: Computer
    display: Display
  Return = object
    ## Where a routine comes back to when it is done with a match.
    place: Address
    counter: Register ## that has the number of the match

const
  begunAt = 0x53299'u32
  overAt = 0x53515'u32
  playAt = 0x537B4'u32
  playAnotherAt = 0x53520'u32
  settleAt = 0x2401C'u32
  returns: array[Stage, Return] = [
    ownMatches: Return(place: 0x53341, counter: esi),
    otherMatches: Return(place: 0x5337E, counter: esi),
    aftermath: Return(place: 0x534D2, counter: ebx)]
  matchAt = 0xA42B1C'u32.listed ## the match that is played or settled
  playedAt = 0x110810'u32.listed ## the matches of today, as they ended
  matchSize = 0x887'u32
  entrySize = 0xE ## of a match in the calendar
  saveReportAt = 0x3BE70'u32

method listMatches(office: HostedMatches): seq[Fixture] =
  let memory = office.computer.memory
  memory.readFixtures(memory.readToday.get)

method isLedByPerson(office: HostedMatches; team: ClubId): bool =
  office.computer.memory.isLedByPerson(team)

method play(office: HostedMatches; place: int; stage: Stage) =
  office.computer.beginRoutine(playAt, {eax: place, returns[stage].counter: place},
                               returns[stage].place)

method hasPlayersOfPerson(office: HostedMatches; team: ClubId): bool =
  let memory = office.computer.memory
  var player: Player
  for id in memory.readClub(team).squadPlayers:
    memory.refresh(id, player)
    if player.club.isSome and memory.isLedByPerson(player.club.get): return true
  false

method isInPlayedLeague(office: HostedMatches; team: ClubId): bool =
  let partial = office.computer.memory.newPartialGame # all of it takes too long, many times a match
  partial.refreshFacts
  partial.refresh(team)
  partial.game.isPlayed(team)

method playAtOnce(office: HostedMatches; place: int) =
  office.computer.call(playAt, {eax: place})

method settle(office: HostedMatches; place: int) =
  let memory = office.computer.memory
  memory.writeBytes(matchAt, memory.readBytes(playedAt + uint32(place) * matchSize,
                                              int(matchSize)))
  let back = returns[aftermath]
  office.computer.beginRoutine(settleAt, {eax: 0, edx: place * entrySize, back.counter: place},
                               back.place)

method announce(office: HostedMatches; match: Fixture; percent: int) =
  let (display, memory) = (office.display, office.computer.memory)
  var names: array[MatchSide, string]
  for side, team in match.teams: names[side] = memory.readClub(team).shortName
  for note in [display.lettering.showResult(names, match.goals),
               display.lettering.showProgress(match.date, percent)]:
    display.addNote(note.page, note.area)

method fileReport(office: HostedMatches; match: Fixture) =
  office.computer.call(saveReportAt, {eax: office.computer.memory.readSlot,
                                      edx: match.report.get - 1})

method finish(office: HostedMatches) = office.computer.processor[eip] = overAt.listed

proc runMatchDays*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = HostedMatches(computer: computer, display: display)
  computer.takeOverAt(begunAt, proc () = office.open)
  computer.standInFor(playAnotherAt, proc (computer: Computer; registers: Registers) =
    office.playAnother)
  proc continueAfter(stage: Stage; back: Return) =
    computer.takeOverAt(back.place, proc () =
      office.goOn(stage, int(computer.processor[back.counter] and 0xFFFF)))
  for stage, back in returns: continueAfter(stage, back)
