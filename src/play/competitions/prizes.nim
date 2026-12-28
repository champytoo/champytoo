## The money that teams of a world get for how they do.

import ../../sim/games
import ../../sim/competitions/prizes
import ../../ui/display
import ../doors
import match_results, organizer

proc connectPrizes*(doors: Doors; display: Display; organizer: Organizer) =
  ## Let whoever finds out that a team has earned some have it paid.
  doors.payPrize = proc (team: ClubId; competition: CompetitionId; round: int) =
    let amount = organizer.game.competitions[competition].prize
    organizer.pay(display, team, Prize(reason: reachedRound, amount: amount,
                                       competition: competition, round: round))
  doors.payForPlace = proc (team: ClubId; amount: float; competition: CompetitionId; place: int) =
    organizer.pay(display, team, Prize(reason: finishedAt, amount: amount,
                                       competition: competition, place: place))
