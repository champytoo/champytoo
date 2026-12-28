## Where the original keeps what in the record of a match. See `records.nim` for the kinds of
## fields.

import ../sim/matches/[matches, pitch]
import records

func exchange*(record: Record; appearance: var Appearance) =
  ## What the wearer of a shirt did in a match, but for how well he plays now.
  record.link 0x0, appearance.wearer
  record.choice 0xA, appearance.status
  record.number 0xB, uint8, appearance.minuteOn
  record.number 0xC, uint8, appearance.minuteOff
  record.number 0xD, int8, appearance.foulsSinceCard
  record.number 0xE, uint8, appearance.yellowCards
  record.number 0xF, uint8, appearance.redCard
  record.number 0x10, int8, appearance.disciplinePoints
  record.number 0x11, int8, appearance.fouledBy
  for deed, tally in appearance.tallies.mpairs:
    let start = if deed == otherWork: 0x29 else: 0x12 + 2 * ord(deed)
    record.number start, int8, tally.tried
    record.number start + 1, int8, tally.done
  record.number 0x26, uint8, appearance.goals
  record.number 0x27, int8, appearance.assists
  record.number 0x28, int8, appearance.dribbles
  record.number 0x2B, int8, appearance.fitness
  record.number 0x2C, int16, appearance.condition
  record.number 0x2E, int32, appearance.ratingPoints
  record.number 0x32, uint8, appearance.rating

func exchange(record: Record; offset: int; score: var Score) =
  for i, goals in [addr score.halfTime, addr score.fullTime, addr score.extraTime,
                   addr score.shootout]:
    record.number offset + 2 * i, int8, goals[]

func exchange(record: Record; i: int; team: var MatchTeam) =
  ## A side of the match, 0 or 1.
  record.link 0x2 + 2 * i, team.club
  record.number 0x8 + i, int8, team.goals
  record.flag 0xB + i, team.hasGoalkeeper
  for third, strength in team.lineStrengths.mpairs:
    record.number 0xD + 4 * ord(third) + 2 * i, int16, strength
  record.number 0x19 + 2 * i, int16, team.standing
  record.number 0x1D + 2 * i, int16, team.effort
  record.number 0x23 + i, int8, team.importance
  record.number 0x25 + i, int8, team.firstLegGoals
  record.exchange 0x27 + i, team.score
  record.colors 0x2F + 4 * i, team.colors
  record.number 0x37 + i, int8, team.shotsOnTarget
  record.number 0x39 + i, int8, team.shotsOffTarget
  record.number 0x3B + i, int8, team.freeKicks
  record.number 0x3D + i, int8, team.corners
  record.number 0x6A1 + i, int8, team.substitutions
  record.number 0x6A3 + i, int8, team.replacedCount
  record.number 0x6A5 + i, int8, team.sentOffCount
  record.number 0x69F + i, uint8, team.shownCaptain
  for zone in low(Zone) .. high(Zone):
    let start = 0x74F + 150 * i + 2 * zone
    record.number start, int16, team.zonesTried[zone]
    record.number start + 50, int16, team.zonesWon[zone]
    record.number start + 100, int16, team.zonesDefended[zone]
  record.number 0x87B + 4 * i, int32, team.fans

func exchangeIncidents(record: Record; incidents: var seq[Incident]) =
  ## The record has no room for more than 40, which only a very long shootout needs.
  const room = 40
  var count = min(incidents.len, room)
  record.number 0x747, uint8, count
  incidents.setLen(count)
  for i, incident in incidents.mpairs:
    let start = 0x6A7 + 4 * i
    record.choice start, incident.side
    record.number start + 1, uint8, incident.shirt
    record.number start + 2, uint8, incident.minute
    record.choice start + 3, incident.kind

func exchange*(record: Record; match: var Match) =
  ## The match that is played, but for the clock and the appearances.
  record.shortLink 0x0, match.competition
  record.number 0x1, int8, match.round
  record.link 0x6, match.venue
  record.number 0xA, int8, match.pressure
  record.choice 0x21, match.decision
  record.choice 0x22, match.showing
  for side, team in match.teams.mpairs: record.exchange ord(side), team
  record.exchangeIncidents match.incidents
  record.number 0x748, int8, match.bestShirt
  record.link 0x74D, match.bestTeam
  record.number 0x883, int32, match.attendance
