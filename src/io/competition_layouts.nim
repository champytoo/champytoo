## Where the original keeps each field of competitions and of matches.

import std/[math, options]
import ../sim/[games, lists]
import ../sim/competitions/tables
import ../sim/matches/[matches, pitch]
import club_layouts, records

# --- Competition layouts ---
# Where the original keeps each field of a competition, of its rounds and of its tables.

const noRound = 0xFF ## also the end of a competition's rounds

func toRound(code: int): (RoundStage, Leg) =
  ## What the number of a kind of round means. Those with two legs or a replay have several.
  case code
  of 0 .. 10: (noStage.after(code), singleMatch)
  of 11 .. 20: (noStage.after(code - 10), replayedMatch)
  of 21 .. 30: (noStage.after(code - 20), firstLeg)
  of 31 .. 40: (noStage.after(code - 30), secondLeg)
  of 41 .. 49: (championsLeagueStage.after(code - 41), singleMatch)
  of 50: (domesticFinal, firstLeg)
  of 51: (domesticFinal, secondLeg)
  of 52 .. 54: (areaQuarterFinal.after(code - 52), singleMatch)
  of noRound: (friendlyMatch, singleMatch)
  of 55: (areaFinal, firstLeg)
  of 56: (areaFinal, secondLeg)
  else: raise newException(ValueError, "there is no kind of round with the number " & $code)

func exchangeStage*(record: Record; offset: int; round: var CompetitionRound) =
  ## Only what a round is called. That of a friendly match is written like one without a name, as
  ## its own number would end the list of the rounds.
  var code: int
  if record.isWriting:
    for number in 0 .. 56:
      if (round.stage, round.leg) == number.toRound: code = number
  record.number offset, uint8, code
  (round.stage, round.leg) = code.toRound

func exchangeGround(record: Record; offset: int; round: var CompetitionRound) =
  ## A number that means nothing, as in the final of one cup, is for the home team's ground.
  var number = ord(round.groundRule)
  if record.isWriting:
    var before: CompetitionRound
    record.reading.exchangeGround offset, before
    if before.groundRule == round.groundRule: return
  record.number offset, uint8, number
  round.groundRule = GroundRule.numbered(number).get(onOwnGround)

func exchange*(record: Record; round: var CompetitionRound) =
  ## A round of a competition.
  record.exchangeStage 0, round
  record.date 1, round.date
  record.choice 4, round.afterDraw
  record.number 5, int8, round.limit
  record.exchangeGround 6, round

func exchangeHost(record: Record; competition: var Competition) =
  ## After a match between countries was moved, the original may have the place of one of them in
  ## the world here. That is no country, but it is left alone.
  const hostAt = 0x674
  let mayBeContinent = competition.kind == international
  func toCountry(number: int): Option[ClubId] =
    let isContinent = mayBeContinent and number.toContinent.isSome
    if number >= 0 and not isContinent: some(ClubId(number)) else: none(ClubId)
  var before: int
  record.reading.number hostAt, int16, before
  if not record.isWriting: competition.host = before.toCountry
  elif before.toCountry != competition.host: record.link hostAt, competition.host

func exchangeRounds(record: Record; rounds: var seq[CompetitionRound]) =
  ## One after the other, up to one with a special number.
  const (first, size, mostRounds) = (0x676, 7, 50)
  if not record.isWriting:
    var code: int
    while rounds.len < mostRounds:
      record.number first + size * rounds.len, uint8, code
      if code == noRound: break
      rounds.add CompetitionRound()
  for i, round in rounds.mpairs:
    let start = first + size * i
    record.exchangeStage start, round
    record.date start + 1, round.date
    record.choice start + 4, round.afterDraw
    record.number start + 5, int8, round.limit
    record.exchangeGround start + 6, round
  if record.isWriting and rounds.len < mostRounds:
    var code = noRound
    record.number first + size * rounds.len, uint8, code

func exchangeDivisionAbove(record: Record; competition: var Competition) =
  ## The number of the division above, or 0 if there is none.
  var number = if competition.divisionAbove.isSome: int(competition.divisionAbove.get) else: 0
  record.number 0x54, int8, number
  competition.divisionAbove = if number == 0: none(CompetitionId) else: some(CompetitionId(number))

func countTeams(record: Record; competition: var Competition) =
  ## How many teams are left in a cup: those that began, less those that are out, and those that
  ## enter later. The sum has 8 bits.
  if record.isWriting: return
  var begun, gone, later: int
  record.number 0x148, int8, begun
  record.number 0x149, int8, gone
  record.number 0x5D0, int8, later
  competition.teamsLeft = floorMod(begun - gone + later + 128, 256) - 128

func exchange*(record: Record; competition: var Competition) =
  ## All fields of a competition but its names.
  const noPart = CompetitionId(0)
  record.choice 0x1C, competition.kind
  record.number 0x1D, int8, competition.standard
  record.number 0x1E, int8, competition.importance
  record.flag 0x1F, competition.playsOnSundays
  record.amount 0x20, competition.prize
  record.amount 0x30, competition.placePrize
  record.number 0x40, uint8, competition.substitutes
  record.number 0x41, int8, competition.mostSubstitutions
  record.number 0x42, uint8, competition.foreigners
  record.number 0x43, int8, competition.assimilated
  record.number 0x44, int8, competition.leastSquad
  record.date 0x45, competition.starts
  record.date 0x48, competition.ends
  record.colors 0x4B, competition.colors
  record.number 0x4F, uint8, competition.groups
  record.choice 0x50, competition.groupNames
  record.number 0x52, int8, competition.pointsPerWin
  record.flag 0x53, competition.countsDifference
  record.exchangeDivisionAbove competition
  record.shortLink 0x55, competition.divisionBelow
  record.amount 0x30, competition.placeMoney
  record.countTeams competition
  for i, part in competition.otherParts.mpairs:
    var number = int(part.get(noPart))
    record.number 0x56 + i, uint8, number
    part = if number == int(noPart): none(CompetitionId) else: some(CompetitionId(number))
  record.number 0x5CF, int8, competition.currentRound
  record.date 0x5D1, competition.lastMatch
  record.exchangeHost competition
  if not record.isWriting: competition.rounds.setLen(0)
  record.exchangeRounds competition.rounds

func exchange*(record: Record; table: var LeagueTable) =
  ## A table without its lines.
  record.number 0x3, int8, table.matches
  record.number 0x4, int8, table.goUp
  record.number 0x5, int8, table.playToGoUp
  record.number 0x6, int8, table.playToStay
  record.number 0x7, int8, table.goDown
  record.choice 0x67A, table.news

func exchangeBalance(record: Record; start, goals: int; balance: var Balance) =
  ## How a team did, and at another place its goals.
  record.number start, int8, balance.won
  record.number start + 1, int8, balance.drawn
  record.number start + 2, int8, balance.lost
  record.number goals, uint8, balance.scored
  record.number goals + 1, uint8, balance.conceded

func exchange*(record: Record; line: var Standing) =
  record.link 0x0, line.club
  record.choice 0x2, line.fate
  record.number 0x3, int8, line.played
  record.exchangeBalance 0x4, 0x7, line.home
  record.exchangeBalance 0x9, 0xC, line.away
  record.number 0xE, uint8, line.points
  record.number 0xF, uint8, line.mutualPoints
  for matches, place in line.positions.mpairs: record.number 0x10 + matches, uint8, place

# --- Match layouts ---
# Where the original keeps what in the record of a match. See `records.nim` for the kinds of
# fields.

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
