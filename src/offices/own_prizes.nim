## The money that teams of a world get for how they do.

import ../mode/[competition_office, match_results]
import ../sim/[games, prizes]
import ../ui/display
import doors

proc connectPrizes*(doors: Doors; display: Display; competitions: CompetitionOffice) =
  ## Let whoever finds out that a team has earned some have it paid.
  doors.payPrize = proc (team: ClubId; competition: CompetitionId; round: int) =
    let amount = competitions.game.competitions[competition].prize
    competitions.pay(display, team, Prize(reason: reachedRound, amount: amount,
                                          competition: competition, round: round))
  doors.payForPlace = proc (team: ClubId; amount: float; competition: CompetitionId; place: int) =
    competitions.pay(display, team, Prize(reason: finishedAt, amount: amount,
                                          competition: competition, place: place))
