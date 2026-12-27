## Whether a competition has just played its last matches so far, so that somebody has to go on.

import std/options
import ../sim/[games, season_days, tables]
import competition_office

type Ending* = enum
  stillGoing, endedBefore, justEnded

proc arePlayed(office: CompetitionOffice; id: CompetitionId): bool =
  ## Are all matches in the tables of a competition played?
  for group in 0 ..< office.game.competitions[id].groups:
    if not office.readTable(id, group).isOver: return false
  true

proc findEnding*(office: CompetitionOffice; id: CompetitionId; delay = 0): Ending =
  ## A competition has just ended on the first working day after the last match that is arranged. In
  ## those between countries, work goes on at weekends. It can wait some days longer.
  let competition = office.game.competitions[id]
  let today = office.game.today.get.daysLater(-delay)
  if competition.lastMatch.isNone or today <= competition.lastMatch.get: return stillGoing
  let isInGroups = competition.groups != 0 and competition.currentRound < competition.rounds.len and
    competition.rounds[competition.currentRound].isInGroups
  if isInGroups and not office.arePlayed(id): return stillGoing
  let workDay = if competition.kind == international: competition.lastMatch.get.dayAfter
                else: competition.lastMatch.get.nextWorkingDay
  if today == workDay: justEnded else: endedBefore
