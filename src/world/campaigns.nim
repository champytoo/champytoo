## How a competition stands: who takes part, the tables or the draw, and who has won it before.

import ../sim/[competition_past, cup_draws, entered_competitions, games, tables]
export competition_past, cup_draws, tables

type
  Campaign* = object
    entrants*: seq[ClubId]
    tables*: seq[LeagueTable] ## one for each group
    draw*: seq[Tie] ## of this round; the first ones become those of the next
    waiting*: int ## how many teams are in the draw
    entered*: int ## how many of the entrants have come into the draw so far
    seeds*: seq[Seed]
    finals*: seq[PastFinal] ## the latest first
    photo*: string ## the name of its file; empty if any will do
    pointMoney*, winnerMoney*: float ## for each point, and for the winner

func ties*(campaign: Campaign): seq[Tie] =
  ## Who plays whom in this round.
  campaign.draw[0 ..< campaign.waiting div 2]

func contenders*(campaign: Campaign): seq[Contender] =
  ## Who waits to be drawn. Each is where the tie was that it comes from.
  for tie in campaign.draw[0 ..< campaign.waiting]: result.add tie.keepDrawn

func hasInRound*(campaign: Campaign; club: ClubId; competition: Competition): bool =
  ## Is a club in the current round of a cup?
  campaign.draw[0 ..< campaign.waiting].hasInRound(competition, club)

func findPlace*(campaign: Campaign; team: ClubId): Option[tuple[group, place: int]] =
  ## Where a team is in the tables, both from 0.
  for group, table in campaign.tables:
    for place, line in table.lines:
      if line.club == team: return some((group, place))
