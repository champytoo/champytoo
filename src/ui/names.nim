## How the names of people are written where there is little room.

import std/[strutils, unicode]
import ../sim/games
import ../sim/competitions/awards
import ../sim/managers/career_notes
import ../sim/matches/matches
import languages

type Named* = Player | Manager | ReportedName | Winner | Deal

func fullName*(person: Named): string =
  if person.firstName == "": person.secondName else: person.firstName & " " & person.secondName

func initial(person: Named): string = $person.firstName.runeAt(0)

func shortName*(person: Named): string =
  ## The second name, and one letter of the first.
  if person.firstName == "": person.secondName else: person.secondName & " " & person.initial

func initialedName*(person: Named): string =
  ## The second name behind one letter of the first.
  if person.firstName == "": person.secondName else: person.initial & "." & person.secondName

func describeWearer*(club: Club; players: List[PlayerId, Player];
                     number, shirtsInUse: int): string =
  ## The second name of whoever wears a shirt, or the whole one if somebody else with one of the
  ## first `shirtsInUse` shirts has the same.
  let name = players[club.shirts[number].wearer.get].secondName
  var count = 0
  for other in 1 .. shirtsInUse:
    let wearer = club.shirts[other].wearer
    if wearer.isSome and players[wearer.get].secondName == name: inc count
  if count > 1: players[club.shirts[number].wearer.get].fullName else: name

func nameWearer*(report: MatchReport; side: MatchSide; shirt: int): string =
  ## The same as a report has it: with one letter of the first name if somebody else in the team has
  ## the second name too.
  let person = report.names[side][shirt]
  var count = 0
  for other, appearance in report.match.teams[side].appearances:
    if appearance.wearer.isSome and report.names[side][other].secondName == person.secondName:
      inc count
  if count > 1: person.initialedName else: person.secondName

func joinNames*(names: seq[string]): string =
  ## Several names as `A, B and C`.
  if names.len < 2: names.join
  else: tr("{names} and {last}", names = names[0 .. ^2].join(", "), last = names[^1])

func startsLike*(text, start: string): bool =
  ## Does a text begin like this? Capitals do not matter.
  text.toUpper.startsWith(start.toUpper)

func waysToWrite*(person: Named): seq[string] =
  ## The ways to write a name.
  result = @[person.secondName, person.fullName, person.shortName,
             person.secondName & "," & person.firstName]
  if person.firstName != "": result.add person.initial & "." & person.secondName
