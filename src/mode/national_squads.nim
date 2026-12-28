## National squads: whom the managers of countries call up, and what the people who play have to do
## about theirs.

import std/[options, sequtils]
import ../sim/[fixtures, gatherings, games, national_squads, random, squads, teams]
import ../ui/[display, national_squads as squad_words]
export display, gatherings, games, national_squads, random

type
  Associations* = ref object of RootObj
    ## The associations of all countries.
    display*: Display
    keepsWrongDay*: bool
      ## After the first club, the original looks for the matches of others from the wrong day on.
  WriteCallUp = proc (game: Game; team: ClubId; players: seq[PlayerId]; squad: string): Message
      {.nimcall, noSideEffect, gcsafe.} ## which players are called up, and for what

proc fail() {.noreturn.} = raise newException(CatchableError, "there are no associations")

method game*(associations: Associations): var Game {.base, gcsafe.} = fail()

method random*(associations: Associations): var Random {.base, gcsafe.} = fail()

method fixturesOn*(associations: Associations): FixturesOn {.base, gcsafe.} =
  ## The matches of each day.
  fail()

method listPlayers*(associations: Associations; country: ClubId): seq[PlayerId] {.base, gcsafe.} =
  ## Everybody from a country, as they are now.
  fail()

method look*(associations: Associations; players: seq[PlayerId]) {.base, gcsafe.} =
  ## Get to know how some players are now.
  fail()

method store*(associations: Associations; players: seq[PlayerId]; teams: seq[ClubId])
    {.base, gcsafe.} =
  ## Keep what has changed in them.
  fail()

method readNames*(associations: Associations; team: ClubId; players: seq[PlayerId])
    {.base, gcsafe.} =
  ## Find out how they are called.
  fail()

method describe*(associations: Associations; gathering: Gathering; team: ClubId): string
    {.base, gcsafe.} =
  ## What the squad is for, in words.
  fail()

method lookAt*(associations: Associations; club: ClubId) {.base, gcsafe.} =
  ## Get to know how a club and its manager are now.
  fail()

method openRandom*(associations: Associations) {.base, gcsafe.} = discard
  ## Somebody else may have used the random numbers.

method closeRandom*(associations: Associations) {.base, gcsafe.} = discard
  ## Let others go on with them.

proc tell(associations: Associations; message: Message) =
  ## The page can need some luck too, for its photo.
  associations.closeRandom
  associations.display.tell(message)
  associations.openRandom

func findYoungTeam*(game: Game; country: ClubId): Option[ClubId] =
  ## The team of the players under 21.
  for id, club in game.clubs:
    if club.isUnder21 and club.nation == some(country): return some(id)
  none(ClubId)

proc tellPeople(associations: Associations; team: ClubId; players: seq[PlayerId];
                squad: string; write: WriteCallUp) =
  ## Tell the people who play which of their players have to go. Without words for the squad, nobody
  ## hears of it.
  let own = players.filterIt(associations.game.isLedByHuman(associations.game.players[it].club.get))
  if own.len == 0 or squad == "": return
  associations.readNames(team, own)
  associations.tell(write(associations.game, team, own, squad))

proc callUpTeam(associations: Associations; matches: Matches; members: seq[PlayerId];
                clubsFrom: Date; squad: string) =
  ## Name a squad. Clubs whose next match is soon after a day keep their young players.
  var start = clubsFrom
  let fixturesOn = associations.fixturesOn
  proc isBusy(club: ClubId): bool =
    let match = associations.game.findClubMatch(club, start, fixturesOn)
    if associations.keepsWrongDay: start = match.date
    match.isSoon
  let players = associations.game.callUp(matches, members, isBusy, associations.random)
  associations.store(players, @[matches.team])
  associations.tellPeople(matches.team, players, squad, tellCalledUp)

proc callUp*(associations: Associations; matches: Matches; squad: string) =
  ## Let the computer call up new squads for a country: the first one, unless a person does that,
  ## and that of the players under 21 if they have a match soon.
  let country = matches.country
  let members = associations.listPlayers(country)
  associations.game.sendHome(country, members)
  associations.store(members, @[])
  let today = associations.game.today.get
  if not associations.game.isLedByHuman(country):
    associations.callUpTeam(matches, members, today, squad)
  let team = associations.game.findYoungTeam(country)
  if team.isNone: return
  let match = associations.game.findUnder21Match(team.get, associations.fixturesOn)
  if not match.isDue: return
  var next = matches
  next.team = team.get
  associations.callUpTeam(next, members, match.date, squad)

proc replaceMissing*(associations: Associations; matches: Matches; squad: string) =
  ## Call up others for those who have withdrawn, and then for those whom the first team has taken
  ## from the one below.
  let members = associations.listPlayers(matches.country)
  let isFirstTeam = matches.team == matches.country
  let youngTeam = if isFirstTeam: associations.game.findYoungTeam(matches.country)
                  else: none(ClubId)
  let replacements = associations.game.replaceMissing(matches, members, youngTeam,
                                                      associations.random)
  associations.store(members, @[matches.team, youngTeam.get(matches.team)])
  associations.tellPeople(matches.team, replacements.players, squad, tellAdded)
  if youngTeam.isSome and
      (replacements.tookYoungster or associations.game.isLedByHuman(matches.team)):
    var next = matches
    next.team = youngTeam.get
    associations.replaceMissing(next, squad = "")

proc askForSquad(associations: Associations; team: ClubId; gathering: Gathering) =
  ## Remind a person that it is time to name a squad.
  associations.tell(askForSquad(team, associations.describe(gathering, team),
                                        gathering.leastSquad))
  associations.game.clubs[team].missing = 0
  associations.store(@[], @[team])

proc checkSquad(associations: Associations; team: ClubId; gathering: Gathering): bool =
  ## Has a person named a squad as they should? Then its players are glad.
  template club: untyped = associations.game.clubs[team]
  let problem = findProblem(club.squadSize, gathering.leastSquad)
  if problem.isSome:
    associations.tell(complain(team, associations.describe(gathering, team), problem.get,
                                       club.squadSize, gathering.leastSquad))
    return false
  let players = toSeq(club.squadPlayers)
  associations.look(players)
  for id in players: associations.game.please(id, usualPleasure, associations.random)
  associations.store(players, @[])
  true

proc changeSquads(associations: Associations; team: ClubId; gathering: Gathering) =
  ## Do what is to be done today about the squads of a country.
  func isMissing(id: ClubId): bool = associations.game.clubs[id].missing != 0
  var matches = Matches(team: team, country: team, count: gathering.fixtures.len,
                        days: gathering.days)
  case gathering.task
  of leaveSquad, waitForMatches, noMatches: discard
  of nameSquad: associations.callUp(matches, associations.describe(gathering, team))
  of SquadTask.replaceMissing:
    if not isMissing(team):
      let youngTeam = associations.game.findYoungTeam(team)
      if youngTeam.isNone or not isMissing(youngTeam.get): return
      matches.team = youngTeam.get
    associations.replaceMissing(matches, associations.describe(gathering, team))

proc visitCountries*(associations: Associations; onlyChecks: bool): bool =
  ## Go through all countries, or only see if somebody forgot a squad. Returns whether everybody has
  ## named theirs.
  result = true
  for number in 0 ..< associations.game.clubs.len:
    let team = ClubId(number)
    if not associations.game.isNational(team) or associations.game.clubs[team].isUnder21: continue
    let gathering = associations.game.findGathering(team, associations.fixturesOn)
    if gathering.task == nameSquad and associations.game.isLedByHuman(team):
      if not onlyChecks: associations.askForSquad(team, gathering)
      elif not associations.checkSquad(team, gathering): result = false
    if not onlyChecks: associations.changeSquads(team, gathering)
