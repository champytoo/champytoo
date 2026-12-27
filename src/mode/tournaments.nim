## The World Cup and the European Championship: who comes to the country that holds them, and what
## happens from the first match to the final.

import std/[options, sequtils]
import ../sim/[cup_draws, random, season_days, tournaments]
import ../ui/display
import arranging, chosen_entrants, competition_office, cups, endings, fixture_office, free_days,
    groups, league_season, national_matches, seeding

proc prepare(office: CompetitionOffice; plan: FinalsPlan) =
  ## Keep the days free in summer. So far it is certain who holds them, and maybe the holder.
  let cup = office.game.famous[plan.cup]
  office.startSeason(cup, @[])
  office.prepareGroups(cup, plan.groups)
  office.planRounds(cup, plan.rounds)
  office.keepLeaguesFree(cup, 0 .. plan.rounds.high, aroundInternationals, isPause = true)
  let host = office.game.competitions[cup].host.get
  if plan.holderGroup.isSome:
    let holder = office.readLastFinal(cup).winner
    office.addEntrant(cup, holder)
    if host == holder: return
  office.addEntrant(cup, host)

proc inviteGuests(office: CompetitionOffice; plan: FinalsPlan) =
  ## Add teams of the continents that do not play qualifiers.
  const luck = 2
  let cup = office.game.famous[plan.cup]
  let isHolderHost = plan.holderGroup.isSome and
    office.game.competitions[cup].host == some(office.readLastFinal(cup).winner)
  for continent, guests in plan.guests:
    let certain = guests.listCertain(office.game.today.get.year)
    # A place is free if the host has won the last one too.
    let places = guests.places + ord(isHolderHost and continent == southAmerica)
    for i in 0 ..< places:
      let team = if i < certain.len: office.findCountryNamed(certain[i])
                 else: office.chooseEntrant(EntrantSearch(
                   continent: some(continent), luck: luck, taken: office.readEntrants(cup) &
                     office.readEntrants(office.game.famous[plan.lastBefore]))).get
      office.addEntrant(cup, team)

proc inviteQualified(office: CompetitionOffice; plan: FinalsPlan) =
  let (cup, id) = (office.game.famous[plan.cup], office.game.famous[plan.qualifiers])
  for group in 0 ..< office.game.competitions[id].groups:
    for line in office.readTable(id, group).lines:
      if line.fate == goesUp and line.club notin office.readEntrants(cup):
        office.addEntrant(cup, line.club)

proc put(office: CompetitionOffice; cup: CompetitionId; group, line: int; team: ClubId) =
  var table = office.readTable(cup, group)
  table.lines[line].club = team
  office.storeTable(cup, group, table)

proc moveToTop(office: CompetitionOffice; cup: CompetitionId; team: ClubId;
               group, groupSize: int) =
  ## Let a team change places with the first of a group. It is looked for by chance.
  let groups = office.game.competitions[cup].groups
  var random = office.readRandom
  var (own, line) = (random.below(groups), random.below(groupSize))
  while office.readTable(cup, own).lines[line].club != team:
    (own, line) = (random.below(groups), random.below(groupSize))
  office.storeRandom(random)
  let first = office.readTable(cup, group).lines[0].club
  office.put(cup, own, line, first)
  office.put(cup, group, 0, team)

proc arrangeOn(office: CompetitionOffice; display: Display; cup: CompetitionId; round, ground: int;
               teams: array[MatchSide, ClubId]) =
  ## Arrange a match on one of the grounds of the tournament.
  office.fixtures.arrange(display, Arrangement(
    start: office.game.competitions[cup].rounds[round].date.get,
    ground: some(office.readHostGrounds[ground]),
    proposal: Proposal(competition: cup, round: round, teams: teams)))

proc arrangeGroupMatches(office: CompetitionOffice; display: Display; plan: FinalsPlan) =
  let cup = office.game.famous[plan.cup]
  for round, matches in plan.groupMatches:
    for match in matches:
      let lines = office.readTable(cup, ord(match.group) - ord('A')).lines
      office.arrangeOn(display, cup, round, match.ground,
                       [lines[match.first - 1].club, lines[match.second - 1].club])

proc drawFinals(office: CompetitionOffice; display: Display; plan: FinalsPlan) =
  ## Find out who comes, and draw the groups.
  let cup = office.game.famous[plan.cup]
  office.inviteQualified(plan)
  office.refreshClubs
  office.inviteGuests(plan)
  let entrants = office.readEntrants(cup)
  office.expect(cup, entrants)
  office.orderByRecord(cup, first = some(entrants[0]))
  let groups = office.game.competitions[cup].groups
  let places = groups * plan.groups.size
  office.seed(display, cup, toSeq(0 ..< places).mapIt(1 + it div groups))
  # One too many can have qualified, if teams in second place cannot be told apart.
  office.enterDraw(cup, office.readEntrants(cup)[0 ..< places])
  office.fillGroups(cup, plan.groups)
  let host = office.game.competitions[cup].host.get
  office.moveToTop(cup, host, plan.hostGroup, plan.groups.size)
  if plan.holderGroup.isSome:
    let holder = office.readLastFinal(cup).winner
    if holder != host: office.moveToTop(cup, holder, plan.holderGroup.get, plan.groups.size)
  office.chooseHostGrounds(cup)
  office.arrangeGroupMatches(display, plan)
  office.tellGroups(display, cup)

proc arrangeKnockout(office: CompetitionOffice; display: Display; cup: CompetitionId;
                     knockout: Knockout) =
  ## Those who have won meet as they stand in the list.
  let ties = office.readContenders(cup).pairInOrder
  office.storeTies(cup, ties)
  if knockout.thirdPlace.isSome:
    let (round, ground) = knockout.thirdPlace.get
    office.arrangeOn(display, cup, round, ground, office.readLosers(cup))
  for i, match in knockout.matches:
    office.arrangeOn(display, cup, match.round, match.ground,
                     [ties[i].home.team.get, ties[i].away.team.get])
  if knockout.makesLosers: office.forgetLosers(cup)

proc goOn(office: CompetitionOffice; display: Display; plan: FinalsPlan) =
  ## Begin the next stage, or end the tournament.
  let cup = office.game.famous[plan.cup]
  let next = plan.findKnockout(office.game.competitions[cup].currentRound) + 1
  if next > plan.knockouts.high:
    office.endDraws(cup)
    return
  let knockout = plan.knockouts[next]
  if next == 0: office.beginKnockout(cup, knockout.firstRound, office.listThrough(cup, plan.order))
  else: office.beginRound(cup, knockout.firstRound)
  office.arrangeKnockout(display, cup, knockout)

proc playTournament*(office: CompetitionOffice; display: Display; plan: FinalsPlan) =
  ## What a tournament does every day.
  if office.game.season.inFourYears != plan.season: return
  let cup = office.game.famous[plan.cup]
  if office.game.today.get.isOn(seasonStart): office.prepare(plan)
  if office.findEnding(office.game.famous[plan.lastBefore]) == justEnded:
    office.drawFinals(display, plan)
  let round = office.game.competitions[cup].currentRound
  if office.game.competitions[cup].rounds[round].isInGroups:
    office.judgeGroups(display, cup, plan.groups)
  if office.findEnding(cup) == justEnded: office.goOn(display, plan)
