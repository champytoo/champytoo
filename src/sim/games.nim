## A whole game in progress: everybody and everything in it.

import std/options
import competitions/[famous_competitions, rounds]
import calendar, clubs, lists, players
export calendar, clubs, famous_competitions, lists, options, players, rounds

const anyForeigners* = 16 ## a competition that allows so many does not count them

type
  Manager* = object
    firstName*, secondName*: string
    nation*, favoriteClub*, club*, nationalTeam*: Option[ClubId]
    lastClub*, lastNationalTeam*: Option[ClubId]
    player*: Option[PlayerId] ## himself, if he still plays
    yearsInGame*: int
    human*: Option[HumanId] ## the person who plays as this manager
    personality*: int ## makes his mistakes his own
    hasRetired*: bool ## a person played as this manager, but no more
    reputation*, motivation*, judgement*: int
    grudges*: int ## how often a player wanted to leave him because he did not play, up to 25
    points*: int ## for what they have done since the game began
    monthPoints*: int ## the same since the last manager of the month was chosen
    formation*, style*: int
  Human* = object
    ## A person who plays.
    manager*: ManagerId
    isOnHoliday*: bool ## the computer leads the team meanwhile
  CompetitionKind* = enum
    ## What its matches count for. The friendly ones are of the kind that they are most like.
    league, domesticCup, european, international
  GroupNames* = enum
    ## What the groups of a competition are called, such as `Group 1`, `Group A` or `Group A1`.
    byNumber, byLetter, byLetterAndNumber
  Competition* = object
    code*, shortName*, name*: string
    kind*: CompetitionKind
    standard*: int ## how good the teams of a division are
    importance*: int
    teamsLeft*: int ## in a cup
    prize*: float ## for each match in a later round of a cup
    placePrize*: float ## in a division, for each place above the 21st
    colors*: Colors ## of its pages
    starts*, ends*: Option[Date] ## the season of a league
    substitutes*: int ## how many sit on the bench
    mostSubstitutions*: int
    foreigners*: int ## how many a team may have, or `anyForeigners`
    assimilated*: int ## how many more it may have who have been here for long
    groups*: int ## how many tables it has, 1 for a league and none for most cups
    groupNames*: GroupNames
    pointsPerWin*: int
    countsDifference*: bool ## of goals, and not only those scored, for teams with the same points
    divisionAbove*: Option[CompetitionId]
    divisionBelow*: CompetitionId ## the last one is that of the clubs below all divisions
    playsOnSundays*: bool ## a league, instead of Saturdays and holidays
    placeMoney*: float ## that a club gets at the end of a league for each one behind it
    otherParts*: array[2, Option[CompetitionId]] ## that belong to it, such as its last stage
    currentRound*: int
    lastMatch*: Option[Date] ## that is arranged so far
    host*: Option[ClubId] ## the country or the ground where it is played, if all is in one place
    rounds*: seq[CompetitionRound]
    leastSquad*: int ## how many players a club keeps if it can
  Country* = enum
    ## Those that can have leagues.
    england, scotland, germany, france, italy, spain, netherlands, belgium, portugal
  CountryOrder* = array[ord(high(Country)) + 1, Country] ## all of them, in the order of a list
  League* = object
    ## The part of a game that belongs to a country.
    isPlayed*: bool
    nations*: seq[ClubId] ## its national teams
    divisions*: seq[CompetitionId]
    lowerDivision*: CompetitionId ## where its clubs are that play below these
    friendlies*: CompetitionId ## the friendly matches between its clubs
  SpecialNation* = enum
    ## Countries that some rules name.
    theEnglish, theScots, thePortuguese, theJamaicans, theMozambicans, theAngolans, theBrazilians
  GameChoice* = enum
    ## What a person can decide before a game begins, and never after.
    fullBonuses ## a success raises wages by as much as was meant, not by the least there is
    allPlayers ## Everybody in the database comes into the game, and not only some of them.
  Game* = object
    choices*: set[GameChoice]
    clubs*: List[ClubId, Club]
    players*: List[PlayerId, Player]
    managers*: List[ManagerId, Manager]
    humans*: List[HumanId, Human]
    competitions*: List[CompetitionId, Competition]
    clubsByName*: seq[ClubId] ## in the order of the alphabet
    standIns*: seq[ClubId] ## clubs that are no real ones, such as `Free Transfer`
    unattached*: seq[ClubId] ## those of them where players are who have no club
    waysOut*: seq[ClubId] ## those of them that released players go to
    nonLeague*: Option[ClubId] ## the one of them that stands for all clubs without a division
    freeTransfer*, schoolboy*, retired*: Option[ClubId]
      ## And those for the grown-up and the young without a club, and for who plays no more.
    minorTeam*: Option[ClubId] ## and that for the local team that a player comes from
    greatRivals*: array[3, seq[ClubId]] ## clubs that hate each other though they are far apart
    leagues*: array[Country, League]
    specialNations*: array[SpecialNation, Option[ClubId]]
    friendlies*: seq[CompetitionId] ## the competitions that are only friendly matches
    dearestTransfer*: FeeRecord ## in the world, since the game began
    withoutLateRounds*: seq[CompetitionId]
      ## European competitions that are over too soon for players who come during the season
    famous*: array[FamousCompetition, CompetitionId]
    usualRating*: int ## of a player in a match, in hundredths
    offeredClub*: Option[ClubId]
      ## whose manager the player is about to become, or for whom they look for others
    daysPlayed*: int ## since the season began
    today*: Option[Date] ## none before the game has begun
    weekday*: Weekday
    lastTurn*: Option[Date] ## when the player last went on
    season*: int ## the year it began in
    firstSeason*: int ## the one that the game began with
    seasonsBegun*: int
    isCloseSeason*: bool ## between two seasons
    isBeingSetUp*: bool
    hasForeignerRule*: bool ## teams may only have so many players from outside of the EC

func complete*(order: CountryOrder): CountryOrder =
  ## The same. Of a constant the compiler finds out here whether a country is missing.
  for country in Country: doAssert country in order, $country & " is missing"
  order

func round*(game: Game; competition: CompetitionId; number: int): CompetitionRound =
  ## A round of a competition. Friendly ones have none.
  result.stage = friendlyMatch
  if number in 0 ..< game.competitions[competition].rounds.len:
    result = game.competitions[competition].rounds[number]
