## The competitions: their tables, who takes part in them, and their draws.

import ../sim/[bugs, career_notes, competition_past, competition_ranks, cup_draws, games,
               season_books, tables]
import ../ui/display
import ../world/[bookkeeping, worlds]
import doors, fixture_office
export bugs, career_notes.CareerEvent, competition_past, doors, games, season_books, tables

type
  CompetitionOffice* = ref object
    world*: World
    display*: Display
    doors*: Doors
    fixtures*: FixtureOffice ## where the matches are arranged
    clubNames, countryNames: Option[NameIndex]
      ## made when somebody is looked for, as that takes long
    letsBannedHolderPlay*: bool ## as the original did, see `dropBanned`
    kept*: set[Bug] ## of the original that stay
  LastFinal* = object
    winner*, second*: ClubId
  Spot* = object
    ## A line in one of the tables of a competition, all counted from 0.
    competition*: CompetitionId
    group*, line*: int

const
  mostLosers = 2 ## that a cup remembers
  tournaments = {worldCup, europeanChampionship} ## with a match for the third place
  nobody = ClubId(-1)

proc newCompetitionOffice*(world: World; display: Display; doors: Doors;
                           kept: set[Bug] = {}): CompetitionOffice =
  CompetitionOffice(world: world, display: display, doors: doors, kept: kept,
                    fixtures: world.newFixtureOffice(display, doors))

template game*(office: CompetitionOffice): untyped = office.world.game

template random*(office: CompetitionOffice): untyped = office.world.random

template campaign*(office: CompetitionOffice; competition: CompetitionId): Campaign =
  office.world.campaigns[competition]

template tableOf*(office: CompetitionOffice; competition: CompetitionId; group = 0): LeagueTable =
  office.world.campaigns[competition].tables[group]

template tableOf*(office: CompetitionOffice; spot: Spot): LeagueTable =
  office.world.campaigns[spot.competition].tables[spot.group]

template lineOf*(office: CompetitionOffice; spot: Spot): Standing =
  office.world.campaigns[spot.competition].tables[spot.group].lines[spot.line]

template expectedPlaceOf*(office: CompetitionOffice; team: ClubId;
                          competition: CompetitionId): int =
  ## What place a team should reach, or 0.
  office.world.clubAnnals[team].expectedPlaces[int(competition)]

# Who takes part, and the draws

proc noteTeamsLeft(office: CompetitionOffice; competition: CompetitionId) =
  ## The rules find it in the game. So this follows on each change of who takes part or is drawn.
  office.game.competitions[competition].teamsLeft = office.campaign(competition).countTeamsLeft

proc startSeason*(office: CompetitionOffice; competition: CompetitionId; entrants: seq[ClubId]) =
  ## Clear a competition with its tables, and note who takes part.
  template campaign: untyped = office.campaign(competition)
  template facts: untyped = office.game.competitions[competition]
  campaign.entrants = entrants
  campaign.entered = 0
  campaign.draw.setLen(0)
  office.noteTeamsLeft(competition)
  campaign.seeds.setLen(0)
  facts.currentRound = 0
  facts.lastMatch = none(Date)
  for table in campaign.tables.mitems:
    for line in table.lines.mitems: line = Standing()
    table.news = nothingNew

func entrantsOf*(office: CompetitionOffice; competition: CompetitionId): seq[ClubId] =
  ## Who takes part in a competition.
  office.campaign(competition).entrants

proc addEntrant*(office: CompetitionOffice; competition: CompetitionId; team: ClubId) =
  ## Note one more who takes part.
  office.campaign(competition).entrants.add team
  office.noteTeamsLeft(competition)

proc replaceEntrants*(office: CompetitionOffice; cup: CompetitionId; teams: seq[ClubId]) =
  ## Put those who take part in another order.
  office.campaign(cup).entrants = teams
  office.noteTeamsLeft(cup)

proc addToDraw(campaign: var Campaign; teams: seq[ClubId]) =
  for team in teams: campaign.draw.add Tie(home: Contender(team: some(team)))

proc enterDraw*(office: CompetitionOffice; competition: CompetitionId; teams: seq[ClubId]) =
  ## Let teams wait to be drawn, behind those that do already.
  office.campaign(competition).addToDraw(teams)
  office.campaign(competition).entered += teams.len
  office.noteTeamsLeft(competition)

proc beginRound*(office: CompetitionOffice; cup: CompetitionId; round: int) =
  ## Go to another round with half of the teams.
  template draw: untyped = office.campaign(cup).draw
  draw.setLen(draw.len div 2)
  office.noteTeamsLeft(cup)
  office.game.competitions[cup].currentRound = round

proc beginKnockout*(office: CompetitionOffice; cup: CompetitionId; round: int;
                    teams: seq[ClubId]) =
  ## Go on after the groups with those who have come through.
  office.campaign(cup).draw.setLen(0)
  office.campaign(cup).addToDraw(teams)
  office.noteTeamsLeft(cup)
  office.game.competitions[cup].currentRound = round

proc endDraws*(office: CompetitionOffice; cup: CompetitionId) =
  ## After the final nobody is left to be drawn.
  office.campaign(cup).draw.setLen(0)
  office.noteTeamsLeft(cup)

func contendersOf*(office: CompetitionOffice; cup: CompetitionId): seq[Contender] =
  ## Who waits to be drawn.
  office.campaign(cup).contenders

func tiesOf*(office: CompetitionOffice; cup: CompetitionId): seq[Tie] =
  ## Who was drawn against whom in this round.
  office.campaign(cup).ties

proc keepTies*(office: CompetitionOffice; cup: CompetitionId; ties: seq[Tie]) =
  for line, tie in ties: office.campaign(cup).draw[line] = tie

proc putFirst*(office: CompetitionOffice; cup: CompetitionId; winner, loser: ClubId; count: int) =
  ## Let the winner have the better one of their two places among so many teams that wait to play.
  ## One who is not among them counts as the very first.
  template draw: untyped = office.campaign(cup).draw
  var places: array[MatchSide, int]
  for (side, team) in [(homeSide, winner), (awaySide, loser)]:
    for line in 0 ..< min(count, draw.len):
      if draw[line].home.team == some(team): places[side] = line
  if places[homeSide] <= places[awaySide]: return
  draw[places[awaySide]].home.team = some(winner)
  draw[places[homeSide]].home.team = some(loser)

proc noteLoser*(office: CompetitionOffice; cup: CompetitionId; team: ClubId) =
  ## Remember who has lost, for the match between the two that lose the semi-finals. Nobody asks for
  ## those of other cups.
  template losers: untyped = office.campaign(cup).losers
  if office.game.isOneOf(cup, tournaments) and losers.len < mostLosers: losers.add team

# Days

proc isOpen*(office: CompetitionOffice; date: Date; division: CompetitionId): bool =
  ## Can a division play on a day?
  office.world.calendar.useOf(date, division) == freeDay

proc reserveDay*(office: CompetitionOffice; date: Date; division: CompetitionId; isPause: bool) =
  ## Keep a division from playing on a day: because of another match, or a pause in which its clubs
  ## have no other matches either.
  office.world.calendar.setUse(date, division, if isPause: restDay else: takenDay)

# The past

func lastFinalOf*(office: CompetitionOffice; competition: CompetitionId): LastFinal =
  ## Who was first and second when a competition was last over.
  template finals: untyped = office.campaign(competition).finals
  if finals.len == 0: LastFinal(winner: nobody, second: nobody)
  else: LastFinal(winner: finals[0].winner.get(nobody), second: finals[0].runnerUp.get(nobody))

proc keepHistory*(office: CompetitionOffice; competition: CompetitionId; winner, second: ClubId;
                  hasFinal = false; isShared = false) =
  ## Write the winner of the season into the history of a competition, or both teams of a final that
  ## nobody has won.
  let host = if hasFinal: office.game.competitions[competition].host else: none(ClubId)
  office.campaign(competition).finals.insert PastFinal(
    year: office.game.today.get.year, host: host, winner: some(winner), runnerUp: some(second),
    isShared: isShared)

func toNote(event: CareerEvent; facts: seq[int]): CareerNote =
  ## What is kept of the numbers about something that has happened.
  result = CareerNote(event: event)
  if event in {reachedRound .. wasRelegated}: result.competition = some(CompetitionId(facts[0]))
  if event in {reachedRound, leftCup, finishedLeague}: result.number = facts[1]

proc noteInCareer*(office: CompetitionOffice; team: ClubId; event: CareerEvent; facts: seq[int]) =
  ## Write something down about the manager of a team, if it has one, with numbers about it.
  office.world.noteInCareer(office.game, team, event.toNote(facts))

# Names and photos

proc choosePhoto*(office: CompetitionOffice; file: string) =
  ## Take a photo for the pages from now on, if there is one of this name.
  office.doors.showPhoto(@[file])

func findNamed(index: var Option[NameIndex]; world: World; holder: NameHolder;
               name: string): Option[ClubId] =
  if index.isNone: index = some(world.names.index(holder))
  index.get.findTeam(name)

proc findTeamNamed*(office: CompetitionOffice; name: string): Option[ClubId] =
  ## A club, if this game has it.
  office.clubNames.findNamed(office.world, clubs, name)

proc findCountryNamed*(office: CompetitionOffice; name: string): ClubId =
  ## Its national team.
  office.countryNames.findNamed(office.world, nations, name).get(nobody)
