## The draws of cups while the original runs. `competition_reader.nim` has what a saved game shows
## of them.

import std/options
import original_saves/[competition_reader, game_reader, original_memory]
import sim/games
import sim/competitions/[cup_draws, standings]

export competition_reader

const
  (lastWinnerAt, lastSecondAt) = (0x5D7'u32, 0x5D9'u32)
  nothing = -1'i16

func isInRound*(memory: OriginalMemory; team: ClubId; cup: CompetitionId): bool =
  ## Is a team in the current round of a cup?
  var competition: Competition
  memory.refresh(cup, competition)
  memory.readDraw(cup).hasInRound(competition, team)

proc storeTies*(memory: OriginalMemory; cup: CompetitionId; ties: seq[Tie]) =
  ## Keep who meets whom. The mark of a match that is arranged stays where it is.
  for line, tie in ties:
    let teams: array[DrawColumn, Option[ClubId]] =
      [tie.home.team, tie.home.other, tie.away.team, tie.away.other]
    for column, team in teams:
      let place = cup.cell(column, line)
      if tie.isArranged and memory.read(place, int16) == arranged: continue
      memory.write(place, if team.isSome: int16(team.get) else: nothing)

func readLastFinal*(memory: OriginalMemory; competition: CompetitionId): (ClubId, ClubId) =
  ## The newest line of the history: who was first and second.
  let start = competition.placeOf.address
  (ClubId(memory.read(start + lastWinnerAt, int16)),
   ClubId(memory.read(start + lastSecondAt, int16)))
