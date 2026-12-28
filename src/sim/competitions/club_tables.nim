## The clubs of a competition in order of their form or of their crowds.

import ../[games, swap_sorting]
import ../clubs/club_records

type
  ClubTableKind* = enum
    byForm, byCrowds
  ClubTableRow* = object
    club*: ClubId
    value*: int ## what puts it before others
  Competitor* = object
    ## A club in the competition.
    club*: ClubId
    crowds*: Crowds ## of this season

func valueOf(game: Game; kind: ClubTableKind; competitor: Competitor): int =
  ## 0 if there is nothing to go by yet.
  case kind
  of byForm:
    template club: untyped = game.clubs[competitor.club]
    if club.homeForm[0] >= 0: club.recentForm else: 0
  of byCrowds:
    if competitor.crowds.matches == 0: 0 else: competitor.crowds.sum div competitor.crowds.matches

func rankClubs*(game: Game; kind: ClubTableKind; competitors: seq[Competitor]): seq[ClubTableRow] =
  ## The best first. Those about whom nothing is known are left out.
  for competitor in competitors:
    let value = game.valueOf(kind, competitor)
    if value != 0: result.add ClubTableRow(club: competitor.club, value: value)
  result.sortBySwapping(func (one, other: ClubTableRow): bool = one.value > other.value)
