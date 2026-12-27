## Show the tables of a competition, and of the divisions above and below it.

import std/options
import ../sim/table_parts
import ../ui/[bars, competition_table, display, progress]
import competition_office

func findPart(office: CompetitionOffice; parts: seq[TablePart]; competition: CompetitionId;
              club: Option[ClubId]): int =
  ## The part with a club, or the first of the competition.
  for number, part in parts:
    if part.competition != competition: continue
    if club.isNone: return number
    {.cast(noSideEffect).}: # it only reads
      let table = office.readTable(competition, part.group)
    for line in part.first ..< part.first + part.count:
      if table.lines[line].club == club.get: return number
  if club.isSome: result = office.findPart(parts, competition, none(ClubId))

proc turn(office: CompetitionOffice; parts: seq[TablePart]; number, shown: int): Option[int] =
  ## The part that a button leads to, if there is one.
  case number
  of previousTableTarget: parts.previousTable(shown)
  of nextTableTarget: parts.nextTable(shown)
  of otherPartTarget: parts.otherPart(shown)
  else: some(shown)

proc showProgress(display: Display; game: Game; competition: CompetitionId; table: LeagueTable;
                  line: int) =
  display.show(progressPage(display.lettering, game, competition, table, table.lines[line]))
  while display.ask != doneTarget: discard

proc showTables*(office: CompetitionOffice; display: Display; competition: CompetitionId;
                 club: Option[ClubId]) =
  ## Show them from the one with a club on, until the player leaves them.
  let game = office.readGame
  let parts = game.listTableParts(competition, proc (id: CompetitionId; group: int): int =
    {.cast(noSideEffect).}: office.readTable(id, group).lines.len)
  var shown = office.findPart(parts, competition, club)
  var record = overall
  while true:
    let part = parts[shown]
    let table = office.readTable(part.competition, part.group)
    display.show(tablePage(display.lettering, game, parts, shown, table, record))
    var number = display.ask
    while number == printTarget or office.turn(parts, number, shown).isNone:
      if number == printTarget: office.printTable(part.competition, part.group)
      number = display.ask
    shown = office.turn(parts, number, shown).get
    if number == doneTarget: return
    elif number == recordTarget: record = record.next
    elif number in firstPlaceTarget ..< firstPlaceTarget + part.count:
      display.showProgress(game, part.competition, table, part.first + number - firstPlaceTarget)
