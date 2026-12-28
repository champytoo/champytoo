## Show the tables of a competition, and of the divisions above and below it.

import std/options
import ../../sim/competitions/table_parts
import ../../ui/[bars, competition_table, display, progress]
import organizer

func findPart(organizer: Organizer; parts: seq[TablePart]; competition: CompetitionId;
              club: Option[ClubId]): int =
  ## The part with a club, or the first of the competition.
  for number, part in parts:
    if part.competition != competition: continue
    if club.isNone: return number
    template table: untyped = organizer.tableOf(competition, part.group)
    for line in part.first ..< part.first + part.count:
      if table.lines[line].club == club.get: return number
  if club.isSome: organizer.findPart(parts, competition, none(ClubId)) else: 0

proc turn(organizer: Organizer; parts: seq[TablePart]; number, shown: int): Option[int] =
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

proc showTables*(organizer: Organizer; display: Display; competition: CompetitionId;
                 club: Option[ClubId]) =
  ## Show them from the one with a club on, until the player leaves them.
  template game: untyped = organizer.game
  let parts = game.listTableParts(competition, proc (id: CompetitionId; group: int): int =
    organizer.tableOf(id, group).lines.len)
  var shown = organizer.findPart(parts, competition, club)
  var record = overall
  while true:
    let part = parts[shown]
    let table = organizer.tableOf(part.competition, part.group)
    display.show(tablePage(display.lettering, game, parts, shown, table, record))
    var number = display.ask
    while number == printTarget or organizer.turn(parts, number, shown).isNone:
      number = display.ask
    shown = organizer.turn(parts, number, shown).get
    if number == doneTarget: return
    elif number == recordTarget: record = record.next
    elif number in firstPlaceTarget ..< firstPlaceTarget + part.count:
      display.showProgress(game, part.competition, table, part.first + number - firstPlaceTarget)
