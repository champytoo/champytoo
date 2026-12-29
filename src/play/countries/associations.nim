## The associations of all countries: whom their managers call up, and the page for persons.

import std/[options, sequtils]
import ../../sim/[football_year, teams]
import ../../sim/competitions/fixtures
import ../../sim/countries/national_squads
import ../../sim/teams/squads
import ../../sim/transfers/shortlists
import ../../ui/[display, national_squads, page_parts]
import ../../world/bookkeeping
import ../days/everybody
import ../../ui/national_squads as squad_words

# --- Associations ---
# The associations of all countries: whom their managers call up, and what the people who play have
# to do about their own squads.

type WriteCallUp = proc (game: Game; team: ClubId; players: seq[PlayerId]; squad: string): Message
  {.nimcall, noSideEffect, gcsafe.} ## which players are called up, and for what

template game(people: People): untyped = people.world.game

iterator countries(game: Game): ClubId =
  ## The first team of each country.
  for id in game.clubs.ids:
    if game.isNational(id) and not game.clubs[id].isUnder21: yield id

func listPlayers(game: Game; country: ClubId): seq[PlayerId] =
  result = @[]
  for id in game.players.ids:
    if game.players[id].nation == some(country): result.add id

proc tellPeople(people: People; team: ClubId; players: seq[PlayerId]; squad: string;
                write: WriteCallUp) =
  ## Tell the people who play which of their players have to go. Without words for the squad, nobody
  ## hears of it.
  let own = players.filterIt(people.game.isLedByHuman(people.game.players[it].club.get))
  if own.len > 0 and squad != "": people.display.tell(write(people.game, team, own, squad))

proc callUpTeam(people: People; matches: Matches; members: seq[PlayerId]; clubsFrom: Date;
                squad: string) =
  ## Name a squad. Clubs whose next match is soon after a day keep their young players. After the
  ## first club, the original looks for the matches of others from the wrong day on.
  let world = people.world
  var start = clubsFrom
  proc isBusy(club: ClubId): bool =
    let match = world.game.findClubMatch(club, start, world.fixturesOn)
    if wrongDayForUnder21 in people.kept: start = match.date
    match.isSoon
  let players = world.game.callUp(matches, members, isBusy, world.random)
  people.tellPeople(matches.team, players, squad, tellCalledUp)

proc callUp(people: People; matches: Matches; squad: string) =
  ## Let the computer call up new squads for a country: the first one, unless a person does that,
  ## and that of the players under 21 if they have a match soon.
  let (world, country) = (people.world, matches.country)
  let members = world.game.listPlayers(country)
  world.game.sendHome(country, members)
  if not world.game.isLedByHuman(country):
    people.callUpTeam(matches, members, world.game.today.get, squad)
  let team = world.game.findYoungTeam(country)
  if team.isNone: return
  let match = world.game.findUnder21Match(team.get, world.fixturesOn)
  if not match.isDue: return
  var next = matches
  next.team = team.get
  people.callUpTeam(next, members, match.date, squad)

proc replaceMissing(people: People; matches: Matches; squad: string) =
  ## Call up others for those who have withdrawn, and then for those whom the first team has taken
  ## from the one below.
  let world = people.world
  let youngTeam = if matches.team == matches.country: world.game.findYoungTeam(matches.country)
                  else: none(ClubId)
  let replacements = world.game.replaceMissing(matches, world.game.listPlayers(matches.country),
                                               youngTeam, people.kept, world.random)
  people.tellPeople(matches.team, replacements.players, squad, tellAdded)
  if youngTeam.isSome and
      (replacements.tookYoungster or world.game.isLedByHuman(matches.team)):
    var next = matches
    next.team = youngTeam.get
    people.replaceMissing(next, squad = "")

proc changeSquads(people: People; team: ClubId; gathering: Gathering) =
  ## Do what is to be done today about the squads of a country.
  template isMissing(id: ClubId): bool = people.game.clubs[id].missing != 0
  template squad: string = people.game.describe(gathering, team)
  var matches = Matches(team: team, country: team, count: gathering.fixtures.len,
                        days: gathering.days)
  case gathering.task
  of leaveSquad, waitForMatches, noMatches: discard
  of nameSquad: people.callUp(matches, squad)
  of SquadTask.replaceMissing:
    if not isMissing(team):
      let youngTeam = people.game.findYoungTeam(team)
      if youngTeam.isNone or not isMissing(youngTeam.get): return
      matches.team = youngTeam.get
    people.replaceMissing(matches, squad)

proc letCountriesNameSquads*(people: People) =
  ## Let the managers of all countries call up whom they need. People are told to do it themselves.
  template game: untyped = people.world.game
  for team in game.countries:
    let gathering = game.findGathering(team, people.world.fixturesOn)
    if gathering.task == nameSquad and game.isLedByHuman(team):
      people.display.tell(askForSquad(team, game.describe(gathering, team), gathering.leastSquad))
      game.clubs[team].missing = 0
    people.changeSquads(team, gathering)

proc checkSquad(people: People; team: ClubId; gathering: Gathering): bool =
  ## Has a person named a squad as they should? Then its players are glad. If not, they hear of it.
  template game: untyped = people.world.game
  let count = game.clubs[team].squadSize
  let problem = findProblem(count, gathering.leastSquad)
  if problem.isNone:
    for id in toSeq(game.clubs[team].squadPlayers):
      game.please(id, usualPleasure, people.world.random)
    return true
  people.display.tell(complain(team, game.describe(gathering, team), problem.get, count,
                               gathering.leastSquad))
  false

proc haveAllNamedSquads*(people: People): bool =
  ## Do all persons have the squads that they need by now?
  template game: untyped = people.world.game
  result = true
  for team in game.countries:
    if not game.isLedByHuman(team): continue
    let gathering = game.findGathering(team, people.world.fixturesOn)
    if gathering.task == nameSquad and not people.checkSquad(team, gathering): result = false

proc nameFirstSquads*(people: People) =
  ## Let countries that need no person for it call up a squad before the season. Nobody is told.
  const daysToFirstMatch = 10 ## as they see it
  for id in people.game.clubs.ids:
    if people.game.callsUpAtOnce(id):
      people.callUp(Matches(team: id, country: id, count: 1, days: daysToFirstMatch), squad = "")

# --- Call up ---
# The page on which a person calls up a player for the country that they lead, or puts him on its
# short list.

type CallUpPage = object
  people: People
  player: PlayerId
  subject: Subject
  task: SquadTask ## what the squad is for, when the page was opened

template game(page: CallUpPage): untyped = page.people.world.game

template display(page: CallUpPage): untyped = page.people.display

template team(page: CallUpPage): ClubId = page.subject.team

proc callUp(page: CallUpPage) =
  template club: untyped = page.game.clubs[page.team]
  case club.answerCallUp(page.task)
  of isTooLate: page.display.tell(page.subject.tellItIsTooLate)
  of squadIsFull:
    page.display.tell(page.subject.tellSquadIsFull(club.squadSize, page.task.mostPlayers))
  of canCallUp:
    if not page.display.confirm(page.subject.askWhetherToCallUp): return
    page.display.tell(page.subject.tellCalledUp)
    page.game.callUpByHand(page.player, page.task, page.game.findYoungTeam(page.team),
                           page.people.world.random)

proc withdraw(page: CallUpPage) =
  if not page.display.confirm(page.subject.askWhetherToWithdraw): return
  page.display.tell(page.subject.tellWithdrawn)
  page.game.withdraw(page.player, page.task)

proc putOnShortlist(page: CallUpPage) =
  const importance = 1
  let place = page.game.clubs[page.team].findFreePlace
  if place.isNone:
    page.display.tell(page.subject.tellShortlistIsFull)
    return
  page.display.tell(page.subject.tellShortlisted)
  page.game.putOnShortlist(page.team, place.get,
                           ShortlistPlace(player: some(page.player), importance: importance),
                           page.people.world.random)

proc takeOffShortlist(page: CallUpPage) =
  if not page.display.confirm(page.subject.askWhetherToForget): return
  page.display.tell(page.subject.tellForgotten)
  page.game.dropFromShortlist(page.team, page.player)

proc openPage(people: People; id: PlayerId): CallUpPage =
  ## What the page is about, with the next matches of his country as they are now.
  template game: untyped = people.world.game
  let team = game.players[id].nation.get
  let gathering = game.findGathering(team, people.world.fixturesOn)
  CallUpPage(people: people, player: id, task: gathering.task,
             subject: Subject(team: team, squad: game.describe(gathering, team)))

proc letPersonCallUp*(people: People; player: PlayerId) =
  ## Let the person who leads the country of a player call him up, or put him on its short list,
  ## until they leave the page.
  var page = people.openPage(player)
  while true:
    page.subject.player = page.game.players[player]
    page.display.show(callUpPage(page.display.lettering, page.game, page.subject,
                                 page.game.clubs[page.team].isInSquad(player),
                                 page.game.isOnShortlist(player, page.team)))
    let number = page.display.ask
    if number == doneTarget: return
    case CallUpAction.clicked(number)
    of callUpNow: page.callUp
    of withdrawFromSquad: page.withdraw
    of addToShortlist: page.putOnShortlist
    of takeOffShortlist: page.takeOffShortlist
