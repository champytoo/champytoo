## Two matches between countries that were second in their groups, for the last places in the World
## Cup.

import std/[options, sequtils]
import ../../sim/[random, season_days]
import ../../sim/competitions/cup_draws
import ../../sim/countries/tournaments
import ../../ui/display
import ../competitions/[cups, endings, organizer, season_outcomes]

const
  swaps = 8
  places = 14 ## Who was expected to be among so many is no surprise.

proc prepare(organizer: Organizer; plan: PlayoffsPlan) =
  let (cup, finals) = (organizer.game.famous[plan.cup], organizer.game.famous[plan.finals])
  organizer.startSeason(cup, @[])
  organizer.game.competitions[cup].host = organizer.game.competitions[finals].host
  organizer.planRounds(cup, playoffRounds(organizer.game.season))

proc findSeconds(organizer: Organizer; plan: PlayoffsPlan): seq[Spot] =
  ## Where those are who have another chance.
  const second = 1
  let id = organizer.game.famous[plan.qualifiers]
  result = @[]
  for group in 0 ..< organizer.game.competitions[id].groups:
    result.add Spot(competition: id, group: group, line: second)

proc drawPlayoffs(organizer: Organizer; display: Display; plan: PlayoffsPlan) =
  ## Chance decides who meets whom.
  let cup = organizer.game.famous[plan.cup]
  var teams: seq[ClubId]
  for spot in organizer.findSeconds(plan):
    let line = organizer.lineOf(spot)
    if line.fate == inPlayoffs: teams.add line.club
  for team in teams: organizer.addEntrant(cup, team)
  for _ in 1 .. swaps:
    let first = organizer.random.below(teams.len)
    swap(teams[first], teams[organizer.random.below(teams.len)])
  organizer.enterDraw(cup, teams)
  let ties = organizer.contendersOf(cup).pairInOrder(organizer.random)
  organizer.keepTies(cup, ties)
  for tie in ties: organizer.arrangeTie(display, cup, 0, tie)

proc sendWinners(organizer: Organizer; display: Display; plan: PlayoffsPlan) =
  ## The winners come to the finals.
  let contenders = organizer.contendersOf(organizer.game.famous[plan.cup])
  let winners = contenders[0 ..< contenders.len div 2].mapIt(it.team)
  for spot in organizer.findSeconds(plan):
    let line = organizer.lineOf(spot)
    if some(line.club) in winners: organizer.comeThrough(display, spot, line.fate, places)

proc holdNationalPlayoffs*(organizer: Organizer; display: Display; plan: PlayoffsPlan) =
  ## What these playoffs do every day.
  if organizer.game.season.inFourYears != plan.season: return
  if organizer.game.today.get.isOn(seasonStart): organizer.prepare(plan)
  if organizer.findEnding(organizer.game.famous[plan.qualifiers]) == justEnded:
    organizer.drawPlayoffs(display, plan)
  elif organizer.findEnding(organizer.game.famous[plan.cup]) == justEnded:
    organizer.sendWinners(display, plan)
