## The organizer of all competitions, who keeps their tables, knows who takes part, and draws.

import ../../sim/[bugs, games, teams]
import ../../sim/clubs/club_records
import ../../sim/competitions/[competition_ranks, cup_draws, rounds, tables]
import ../../sim/managers/career_notes
import ../../ui/[board_news, display]
import ../../world/[bookkeeping, worlds]
import ../matches/arranging
import ../doors

export bugs, career_notes.CareerEvent, rounds, doors, games, club_records, tables

type
  Organizer* = ref object
    world*: World
    display*: Display
    doors*: Doors
    planner*: MatchPlanner ## where the matches are arranged
    clubNames, countryNames: Option[NameIndex]
      ## made when somebody is looked for, as that takes long
    letsBannedHolderPlay*: bool ## as the original did, see `dropBanned`
    kept*: set[Bug] ## of the original that stay
  LastFinal = object
    winner*, second*: ClubId
  Spot* = object
    ## A line in one of the tables of a competition, all counted from 0.
    competition*: CompetitionId
    group*, line*: int

const
  mostLosers = 2 ## that a cup remembers
  tournaments = {worldCup, europeanChampionship} ## with a match for the third place
  nobody = ClubId(-1)

proc newOrganizer*(world: World; display: Display; doors: Doors;
                   kept: set[Bug] = {}): Organizer =
  Organizer(world: world, display: display, doors: doors, kept: kept,
            planner: world.newMatchPlanner(display, doors, kept))

template game*(organizer: Organizer): untyped = organizer.world.game

template random*(organizer: Organizer): untyped = organizer.world.random

template campaign*(organizer: Organizer; competition: CompetitionId): Campaign =
  organizer.world.campaigns[competition]

template tableOf*(organizer: Organizer; competition: CompetitionId; group = 0): LeagueTable =
  organizer.world.campaigns[competition].tables[group]

template tableOf*(organizer: Organizer; spot: Spot): LeagueTable =
  organizer.world.campaigns[spot.competition].tables[spot.group]

template lineOf*(organizer: Organizer; spot: Spot): Standing =
  organizer.world.campaigns[spot.competition].tables[spot.group].lines[spot.line]

template clubAt*(organizer: Organizer; spot: Spot): ClubId =
  organizer.lineOf(spot).club

template expectedPlaceOf*(organizer: Organizer; team: ClubId;
                          competition: CompetitionId): int =
  ## What place a team should reach, or 0.
  organizer.world.clubAnnals[team].expectedPlaces[int(competition)]

# Who takes part, and the draws

proc noteTeamsLeft(organizer: Organizer; competition: CompetitionId) =
  ## The rules find it in the game. So this follows on each change of who takes part or is drawn.
  let teamsLeft = organizer.campaign(competition).countTeamsLeft
  organizer.game.competitions[competition].teamsLeft = teamsLeft

proc startSeason*(organizer: Organizer; competition: CompetitionId; entrants: seq[ClubId]) =
  ## Clear a competition with its tables, and note who takes part.
  template campaign: untyped = organizer.campaign(competition)
  template facts: untyped = organizer.game.competitions[competition]
  campaign.entrants = entrants
  campaign.entered = 0
  campaign.draw.setLen(0)
  organizer.noteTeamsLeft(competition)
  campaign.seeds.setLen(0)
  facts.currentRound = 0
  facts.lastMatch = none(Date)
  for table in campaign.tables.mitems:
    for line in table.lines.mitems: line = Standing()
    table.news = nothingNew

func entrantsOf*(organizer: Organizer; competition: CompetitionId): seq[ClubId] =
  ## Who takes part in a competition.
  organizer.campaign(competition).entrants

proc addEntrant*(organizer: Organizer; competition: CompetitionId; team: ClubId) =
  ## Note one more who takes part.
  organizer.campaign(competition).entrants.add team
  organizer.noteTeamsLeft(competition)

proc replaceEntrants*(organizer: Organizer; cup: CompetitionId; teams: seq[ClubId]) =
  ## Put those who take part in another order.
  organizer.campaign(cup).entrants = teams
  organizer.noteTeamsLeft(cup)

proc addToDraw(campaign: var Campaign; teams: seq[ClubId]) =
  for team in teams: campaign.draw.add Tie(home: Contender(team: some(team)))

proc enterDraw*(organizer: Organizer; competition: CompetitionId; teams: seq[ClubId]) =
  ## Let teams wait to be drawn, behind those that do already.
  organizer.campaign(competition).addToDraw(teams)
  organizer.campaign(competition).entered += teams.len
  organizer.noteTeamsLeft(competition)

proc beginRound*(organizer: Organizer; cup: CompetitionId; round: int) =
  ## Go to another round with half of the teams.
  template draw: untyped = organizer.campaign(cup).draw
  draw.setLen(draw.len div 2)
  organizer.noteTeamsLeft(cup)
  organizer.game.competitions[cup].currentRound = round

proc beginKnockout*(organizer: Organizer; cup: CompetitionId; round: int;
                    teams: seq[ClubId]) =
  ## Go on after the groups with those who have come through.
  organizer.campaign(cup).draw.setLen(0)
  organizer.campaign(cup).addToDraw(teams)
  organizer.noteTeamsLeft(cup)
  organizer.game.competitions[cup].currentRound = round

proc endDraws*(organizer: Organizer; cup: CompetitionId) =
  ## After the final nobody is left to be drawn.
  organizer.campaign(cup).draw.setLen(0)
  organizer.noteTeamsLeft(cup)

func contendersOf*(organizer: Organizer; cup: CompetitionId): seq[Contender] =
  ## Who waits to be drawn.
  organizer.campaign(cup).contenders

func tiesOf*(organizer: Organizer; cup: CompetitionId): seq[Tie] =
  ## Who was drawn against whom in this round.
  organizer.campaign(cup).ties

proc keepTies*(organizer: Organizer; cup: CompetitionId; ties: seq[Tie]) =
  for line, tie in ties: organizer.campaign(cup).draw[line] = tie

proc putFirst*(organizer: Organizer; cup: CompetitionId; winner, loser: ClubId; count: int) =
  ## Let the winner have the better one of their two places among so many teams that wait to play.
  ## One who is not among them counts as the very first.
  template draw: untyped = organizer.campaign(cup).draw
  var places: array[MatchSide, int]
  for (side, team) in [(homeSide, winner), (awaySide, loser)]:
    for line in 0 ..< min(count, draw.len):
      if draw[line].home.team == some(team): places[side] = line
  if places[homeSide] <= places[awaySide]: return
  draw[places[awaySide]].home.team = some(winner)
  draw[places[homeSide]].home.team = some(loser)

proc noteLoser*(organizer: Organizer; cup: CompetitionId; team: ClubId) =
  ## Remember who has lost, for the match between the two that lose the semi-finals. Nobody asks for
  ## those of other cups.
  template losers: untyped = organizer.campaign(cup).losers
  if organizer.game.isOneOf(cup, tournaments) and losers.len < mostLosers: losers.add team

# Days

proc isOpen*(organizer: Organizer; date: Date; division: CompetitionId): bool =
  ## Can a division play on a day?
  organizer.world.calendar.useOf(date, division) == freeDay

proc reserveDay*(organizer: Organizer; date: Date; division: CompetitionId; isPause: bool) =
  ## Keep a division from playing on a day: because of another match, or a pause in which its clubs
  ## have no other matches either.
  organizer.world.calendar.setUse(date, division, if isPause: restDay else: takenDay)

# The past

func lastFinalOf*(organizer: Organizer; competition: CompetitionId): LastFinal =
  ## Who was first and second when a competition was last over.
  template finals: untyped = organizer.campaign(competition).finals
  if finals.len == 0: LastFinal(winner: nobody, second: nobody)
  else: LastFinal(winner: finals[0].winner.get(nobody), second: finals[0].runnerUp.get(nobody))

proc keepHistory*(organizer: Organizer; competition: CompetitionId; winner, second: ClubId;
                  hasFinal = false; isShared = false) =
  ## Write the winner of the season into the history of a competition, or both teams of a final that
  ## nobody has won.
  let host = if hasFinal: organizer.game.competitions[competition].host else: none(ClubId)
  organizer.campaign(competition).finals.insert PastFinal(
    year: organizer.game.today.get.year, host: host, winner: some(winner), runnerUp: some(second),
    isShared: isShared)

proc noteInCareer*(organizer: Organizer; team: ClubId; event: CareerEvent;
                   competition: CompetitionId; number = 0) =
  ## Write something down about the manager of a team, if it has one: what happened, where, and in
  ## which round or at which place.
  organizer.world.noteInCareer(organizer.game, team, CareerNote(
    event: event, competition: some(competition), number: number))

# News, names and photos

proc tellBoard*(organizer: Organizer; team: ClubId; change: int; reason: string) =
  ## Let a board tell the person who leads its team what it thinks of something that changed its
  ## confidence so much.
  let comment = organizer.game.commentOnEvent(team, change, reason)
  if comment.isSome and organizer.game.isLedByHuman(team): organizer.display.tell(comment.get)

proc choosePhoto*(organizer: Organizer; file: string) =
  ## Take a photo for the pages from now on, if there is one of this name.
  organizer.doors.showPhoto(@[file])

func findNamed(index: var Option[NameIndex]; world: World; holder: NameHolder;
               name: string): Option[ClubId] =
  if index.isNone: index = some(world.names.index(holder))
  index.get.findTeam(name)

proc findTeamNamed*(organizer: Organizer; name: string): Option[ClubId] =
  ## A club, if this game has it.
  organizer.clubNames.findNamed(organizer.world, clubs, name)

proc choosePhotoOf*(organizer: Organizer; club: ClubId; mixesUp = false) =
  ## Three clubs have photos of their own. The original `mixesUp` two of them when a club wins its
  ## league or goes up, but not when it wins a cup.
  const (dortmund, juventus) = ("gen_2.pcx", "gen_3.pcx")
  for (name, file) in {"Dortmund": if mixesUp: juventus else: dortmund,
                       "Juventus": if mixesUp: dortmund else: juventus,
                       "Borussia MGB": "ger_1.pcx"}:
    if organizer.findTeamNamed(name) == some(club): organizer.choosePhoto(file)

proc findCountryNamed*(organizer: Organizer; name: string): ClubId =
  ## Its national team.
  organizer.countryNames.findNamed(organizer.world, nations, name).get(nobody)
