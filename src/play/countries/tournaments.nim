## The World Cup and the European Championship: who comes to the country that holds them, and what
## happens from the first match to the final.

import std/[options, sequtils]
import ../../sim/[random, season_days]
import ../../sim/competitions/cup_draws
import ../../sim/countries/tournaments
import ../../sim/matches/grounds
import ../../ui/display
import ../competitions/[chosen_entrants, cups, endings, groups, league_season, organizer]
import ../matches/[arranging, match_planner]
import free_days, national_matches, seeding

proc prepare(organizer: Organizer; plan: FinalsPlan) =
  ## Keep the days free in summer. So far it is certain who holds them, and maybe the holder.
  let cup = organizer.game.famous[plan.cup]
  organizer.startSeason(cup, @[])
  organizer.prepareGroups(cup, plan.groups)
  organizer.planRounds(cup, plan.rounds)
  organizer.keepLeaguesFree(cup, 0 .. plan.rounds.high, aroundInternationals, isPause = true)
  let host = organizer.game.competitions[cup].host.get
  if plan.holderGroup.isSome:
    let holder = organizer.lastFinalOf(cup).winner
    organizer.addEntrant(cup, holder)
    if host == holder: return
  organizer.addEntrant(cup, host)

proc inviteGuests(organizer: Organizer; plan: FinalsPlan) =
  ## Add teams of the continents that do not play qualifiers.
  const luck = 2
  let cup = organizer.game.famous[plan.cup]
  let isHolderHost = plan.holderGroup.isSome and
    organizer.game.competitions[cup].host == some(organizer.lastFinalOf(cup).winner)
  for continent, guests in plan.guests:
    let certain = guests.listCertain(organizer.game.today.get.year)
    # A place is free if the host has won the last one too.
    let places = guests.places + ord(isHolderHost and continent == southAmerica)
    for i in 0 ..< places:
      let team = if i < certain.len: organizer.findCountryNamed(certain[i])
                 else: organizer.chooseEntrant(EntrantSearch(
                   continent: some(continent), luck: luck, taken: organizer.entrantsOf(cup) &
                     organizer.entrantsOf(organizer.game.famous[plan.lastBefore]))).get
      organizer.addEntrant(cup, team)

proc inviteQualified(organizer: Organizer; plan: FinalsPlan) =
  let (cup, id) = (organizer.game.famous[plan.cup], organizer.game.famous[plan.qualifiers])
  for group in 0 ..< organizer.game.competitions[id].groups:
    for line in organizer.tableOf(id, group).lines:
      if line.fate == goesUp and line.club notin organizer.entrantsOf(cup):
        organizer.addEntrant(cup, line.club)

proc moveToTop(organizer: Organizer; cup: CompetitionId; team: ClubId;
               group, groupSize: int) =
  ## Let a team change places with the first of a group. It is looked for by chance.
  let groups = organizer.game.competitions[cup].groups
  var (own, line) = (organizer.random.below(groups), organizer.random.below(groupSize))
  while organizer.tableOf(cup, own).lines[line].club != team:
    (own, line) = (organizer.random.below(groups), organizer.random.below(groupSize))
  swap(organizer.tableOf(cup, own).lines[line].club, organizer.tableOf(cup, group).lines[0].club)

proc arrangeOn(organizer: Organizer; display: Display; cup: CompetitionId; round, ground: int;
               teams: array[MatchSide, ClubId]) =
  ## Arrange a match on one of the grounds of the tournament.
  organizer.planner.arrange(display, Arrangement(
    start: organizer.game.competitions[cup].rounds[round].date.get,
    ground: some(organizer.world.hostGrounds[ground]),
    proposal: Proposal(competition: cup, round: round, teams: teams)))

proc arrangeGroupMatches(organizer: Organizer; display: Display; plan: FinalsPlan) =
  let cup = organizer.game.famous[plan.cup]
  for round, matches in plan.groupMatches:
    for match in matches:
      let lines = organizer.tableOf(cup, ord(match.group) - ord('A')).lines
      organizer.arrangeOn(display, cup, round, match.ground,
                          [lines[match.first - 1].club, lines[match.second - 1].club])

proc chooseGrounds(organizer: Organizer; cup: CompetitionId) =
  ## Decide where a tournament is played. A smaller one leaves the last grounds of the greater one
  ## before it as they are.
  template grounds: untyped = organizer.world.hostGrounds
  let chosen = organizer.game.chooseHostGrounds(cup)
  grounds = chosen & grounds[min(chosen.len, grounds.len) .. ^1]

proc drawFinals(organizer: Organizer; display: Display; plan: FinalsPlan) =
  ## Find out who comes, and draw the groups.
  let cup = organizer.game.famous[plan.cup]
  organizer.inviteQualified(plan)
  organizer.inviteGuests(plan)
  let entrants = organizer.entrantsOf(cup)
  organizer.expect(cup, entrants)
  organizer.orderByRecord(cup, first = some(entrants[0]))
  let groups = organizer.game.competitions[cup].groups
  let places = groups * plan.groups.size
  organizer.seed(display, cup, toSeq(0 ..< places).mapIt(1 + it div groups))
  # One too many can have qualified, if teams in second place cannot be told apart.
  organizer.enterDraw(cup, organizer.entrantsOf(cup)[0 ..< places])
  organizer.fillGroups(cup, plan.groups)
  let host = organizer.game.competitions[cup].host.get
  organizer.moveToTop(cup, host, plan.hostGroup, plan.groups.size)
  if plan.holderGroup.isSome:
    let holder = organizer.lastFinalOf(cup).winner
    if holder != host: organizer.moveToTop(cup, holder, plan.holderGroup.get, plan.groups.size)
  organizer.chooseGrounds(cup)
  organizer.arrangeGroupMatches(display, plan)
  organizer.tellGroups(display, cup)

proc arrangeKnockout(organizer: Organizer; display: Display; cup: CompetitionId;
                     knockout: Knockout) =
  ## Those who have won meet as they stand in the list.
  let ties = organizer.contendersOf(cup).pairInOrder
  organizer.keepTies(cup, ties)
  if knockout.thirdPlace.isSome:
    let (round, ground) = knockout.thirdPlace.get
    let losers = organizer.campaign(cup).losers
    organizer.arrangeOn(display, cup, round, ground, [losers[0], losers[1]])
  for i, match in knockout.matches:
    organizer.arrangeOn(display, cup, match.round, match.ground,
                        [ties[i].home.team.get, ties[i].away.team.get])
  if knockout.makesLosers: organizer.campaign(cup).losers.setLen(0)

proc goOn(organizer: Organizer; display: Display; plan: FinalsPlan) =
  ## Begin the next stage, or end the tournament.
  let cup = organizer.game.famous[plan.cup]
  let next = plan.findKnockout(organizer.game.competitions[cup].currentRound) + 1
  if next > plan.knockouts.high:
    organizer.endDraws(cup)
    return
  let knockout = plan.knockouts[next]
  if next == 0:
    organizer.beginKnockout(cup, knockout.firstRound, organizer.listThrough(cup, plan.order))
  else: organizer.beginRound(cup, knockout.firstRound)
  organizer.arrangeKnockout(display, cup, knockout)

proc playTournament*(organizer: Organizer; display: Display; plan: FinalsPlan) =
  ## What a tournament does every day.
  if organizer.game.season.inFourYears != plan.season: return
  let cup = organizer.game.famous[plan.cup]
  if organizer.game.today.get.isOn(seasonStart): organizer.prepare(plan)
  if organizer.findEnding(organizer.game.famous[plan.lastBefore]) == justEnded:
    organizer.drawFinals(display, plan)
  let round = organizer.game.competitions[cup].currentRound
  if organizer.game.competitions[cup].rounds[round].isInGroups:
    organizer.judgeGroups(display, cup, plan.groups)
  if organizer.findEnding(cup) == justEnded: organizer.goOn(display, plan)
