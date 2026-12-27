## The days on which no league plays because of matches between countries.

import std/options
import ../sim/competition_ranks
import competition_office

proc keepLeaguesFree*(office: CompetitionOffice; cup: CompetitionId; rounds: Slice[int];
                      around = 0 .. 0; isPause = false) =
  ## Keep the days of some rounds free, and those around them if players have to travel.
  for country, division in topDivisions:
    if not office.game.leagues[country].isPlayed: continue
    for round in rounds:
      let date = office.game.competitions[cup].rounds[round].date
      if date.isNone: continue
      for days in around:
        office.reserveDay(date.get.daysLater(days), office.game.famous[division], isPause)
