## The days on which no league plays because of matches between countries.

import std/options
import ../../sim/competitions/competition_ranks
import ../competitions/organizer

proc keepLeaguesFree*(organizer: Organizer; cup: CompetitionId; rounds: Slice[int];
                      around = 0 .. 0; isPause = false) =
  ## Keep the days of some rounds free, and those around them if players have to travel.
  for country, division in topDivisions:
    if not organizer.game.leagues[country].isPlayed: continue
    for round in rounds:
      let date = organizer.game.competitions[cup].rounds[round].date
      if date.isNone: continue
      for days in around:
        organizer.reserveDay(date.get.daysLater(days), organizer.game.famous[division], isPause)
