## Two matches between countries that were second in their groups, for the last places in the World
## Cup.

import std/[options, sequtils]
import ../sim/[cup_draws, random, season_days, tournaments]
import ../ui/display
import competition_office, cups, endings, season_outcomes

const
  swaps = 8
  places = 14 ## Who was expected to be among so many is no surprise.

proc prepare(office: CompetitionOffice; plan: PlayoffsPlan) =
  let (cup, finals) = (office.game.famous[plan.cup], office.game.famous[plan.finals])
  office.startSeason(cup, @[])
  office.game.competitions[cup].host = office.game.competitions[finals].host
  office.planRounds(cup, playoffRounds(office.game.season))

proc findSeconds(office: CompetitionOffice; plan: PlayoffsPlan): seq[Spot] =
  ## Where those are who have another chance.
  const second = 1
  let id = office.game.famous[plan.qualifiers]
  result = @[]
  for group in 0 ..< office.game.competitions[id].groups:
    result.add Spot(competition: id, group: group, line: second)

proc drawPlayoffs(office: CompetitionOffice; display: Display; plan: PlayoffsPlan) =
  ## Chance decides who meets whom.
  let cup = office.game.famous[plan.cup]
  var teams: seq[ClubId]
  for spot in office.findSeconds(plan):
    let line = office.readTable(spot.competition, spot.group).lines[spot.line]
    if line.fate == inPlayoffs: teams.add line.club
  for team in teams: office.addEntrant(cup, team)
  var random = office.readRandom
  for _ in 1 .. swaps:
    let first = random.below(teams.len)
    swap(teams[first], teams[random.below(teams.len)])
  office.enterDraw(cup, teams)
  let ties = office.readContenders(cup).pairInOrder(random)
  office.storeRandom(random)
  office.storeTies(cup, ties)
  for tie in ties: office.arrangeTie(display, cup, 0, tie)

proc sendWinners(office: CompetitionOffice; display: Display; plan: PlayoffsPlan) =
  ## The winners come to the finals.
  let contenders = office.readContenders(office.game.famous[plan.cup])
  let winners = contenders[0 ..< contenders.len div 2].mapIt(it.team)
  for spot in office.findSeconds(plan):
    let line = office.readTable(spot.competition, spot.group).lines[spot.line]
    if some(line.club) in winners: office.comeThrough(display, spot, line.fate, places)

proc holdNationalPlayoffs*(office: CompetitionOffice; display: Display; plan: PlayoffsPlan) =
  ## What these playoffs do every day.
  if office.game.season.inFourYears != plan.season: return
  if office.game.today.get.isOn(seasonStart): office.prepare(plan)
  if office.findEnding(office.game.famous[plan.qualifiers]) == justEnded:
    office.drawPlayoffs(display, plan)
  elif office.findEnding(office.game.famous[plan.cup]) == justEnded:
    office.sendWinners(display, plan)
