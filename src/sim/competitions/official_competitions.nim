## The competitions of a new game, as they are in 1997, and how they ended before.

import std/[options, parseutils, strutils, tables]
import ../[games, random]

# --- Official competitions ---
# The competitions of a new game, as they are in 1997.

type
  OfficialCompetition = object
    ## A competition with what it takes from others, which are named by their marks.
    mark*: string ## a code that no other competition has, and that says which country it is from
    photo*: string ## the name of its picture; empty if any will do
    parts*: seq[string] ## that belong to it, such as its last stage
    pointMoney*: float ## for each point in its groups
    winnerMoney*: float
    isDivision*: bool
    competition*: Competition

  Habits = object
    ## What is the same in all competitions of a country.
    colors: Colors
    foreigners, assimilated: int
    sundays: set[CompetitionKind] ## what is played on them

const
  english = Habits(colors: Colors(text: 144, background: 157), foreigners: 4)
  scottish = Habits(colors: Colors(text: 144, background: 175), foreigners: 3)
  german = Habits(colors: Colors(text: 128, background: 129), foreigners: 3, assimilated: 2)
  french = Habits(colors: Colors(text: 129, background: 155), foreigners: 3,
                  assimilated: anyForeigners)
  italian = Habits(colors: Colors(text: 144, background: 162), foreigners: 3, sundays: {league})
  spanish = Habits(colors: Colors(text: 145, background: 135), foreigners: 4)
  dutch = Habits(colors: Colors(text: 128, background: 139), foreigners: anyForeigners,
                 assimilated: anyForeigners)
  belgian = Habits(colors: Colors(text: 144, background: 137), foreigners: anyForeigners,
                   assimilated: anyForeigners)
  portuguese = Habits(colors: Colors(text: 151, background: 134), foreigners: anyForeigners,
                      assimilated: anyForeigners, sundays: {league, domesticCup})
  italianSuperCup = Habits(colors: english.colors, foreigners: anyForeigners,
                         assimilated: anyForeigners)
  portuguesePlayoff = Habits(colors: portuguese.colors, foreigners: 3)
  continental = Habits(colors: Colors(text: 130, background: 136), foreigners: 3)
  national = Habits(colors: Colors(text: 130, background: 156), foreigners: anyForeigners,
                    assimilated: anyForeigners)

func describe(names: string; kind: CompetitionKind; habits: Habits; standard, importance: int;
              photo = ""; bench = 5): OfficialCompetition =
  ## The names are the mark, the code, the short name and the full one if it is another, divided by
  ## strokes.
  let parts = names.split('|')
  OfficialCompetition(mark: parts[0], photo: photo, competition: Competition(
    code: parts[1], shortName: parts[2], name: parts[^1], kind: kind, colors: habits.colors,
    standard: standard, importance: importance, substitutes: bench, mostSubstitutions: 3,
    foreigners: habits.foreigners, assimilated: habits.assimilated,
    playsOnSundays: kind in habits.sundays))

func inGroups(official: OfficialCompetition; groups: int; groupNames = byNumber;
              countsDifference = true): OfficialCompetition =
  result = official
  result.competition.groups = groups
  result.competition.groupNames = groupNames
  result.competition.pointsPerWin = 3
  result.competition.countsDifference = countsDifference

func with(official: OfficialCompetition; leastSquad = 0; parts: seq[string] = @[];
          pointMoney = 0.0;
          prize = 0.0; winnerMoney = 0.0): OfficialCompetition =
  result = official
  result.competition.leastSquad = leastSquad
  result.parts = parts
  result.pointMoney = pointMoney
  result.competition.prize = prize
  result.winnerMoney = winnerMoney

func cup(names: string; habits: Habits; standard, importance: int; photo = "";
         bench = 5): OfficialCompetition =
  describe(names, domesticCup, habits, standard, importance, photo, bench)

func division(names: string; habits: Habits; standard, importance, leastSquad: int;
              placeMoney = 0.0; photo = ""; bench = 5; parts: seq[string] = @[];
              countsDifference = true): OfficialCompetition =
  result = describe(names, league, habits, standard, importance, photo, bench)
    .inGroups(1, countsDifference = countsDifference).with(leastSquad, parts)
  result.isDivision = true
  result.competition.placeMoney = placeMoney
  result.competition.placePrize = placeMoney

func friendlies(names: string; kind: CompetitionKind; habits: Habits): OfficialCompetition =
  ## Where everybody may play, and be taken off again.
  result = describe(names, kind, habits, standard = 1, importance = 1)
  result.competition.mostSubstitutions = result.competition.substitutes
  result.competition.foreigners = anyForeigners
  result.competition.assimilated = anyForeigners

func lowerLeagues(names: string): OfficialCompetition =
  ## Where the clubs are that play below the divisions of the game. It has no matches.
  let parts = names.split('|')
  OfficialCompetition(mark: parts[0], competition: Competition(
    code: parts[1], shortName: parts[2], name: parts[^1]))

const
  playoffs = 20 ## how important they are
  betweenCountries = [
    describe("WCF|WCF|W/Cup|World Cup", international, national, 20, 20, "bra_94.pcx")
      .inGroups(8, byLetter).with(leastSquad = 22),
    describe("WQP|WQP|W/Cup Qlfyng Playoff|World Cup Qualifying Playoff", international, national,
             15, 20).with(leastSquad = 18),
    describe("WCQ|WCQ|W/Cup Qlfyng|World Cup Qualifying Series", international, national, 15, 20)
      .inGroups(9).with(leastSquad = 18, parts = @["WQP"]),
    describe("ECF|ECF|E/Champ Finals|European Championship Finals", international, national,
             18, 20, "int_6.pcx").inGroups(4, byLetter).with(leastSquad = 22),
    describe("ECQ|ECQ|E/Champ Qlfying|Euro Championship Qualifying Series", international, national,
             13, 20).inGroups(9).with(leastSquad = 18, parts = @["ECF"]),
    friendlies("INF|FR|Int Friendly|International Friendly", international, national)
      .with(leastSquad = 16),
    friendlies("U21|U21|Under 21 Match", international, national).with(leastSquad = 16),
    describe("EUC|EUC|Champ Lge|European Champions League", european, continental, 20, 20,
             "ec_win.pcx").inGroups(6, byLetter)
      .with(prize = 1e6, pointMoney = 2.5e5, winnerMoney = 2e6),
    describe("CWC|CWC|C/Win Cup|Cup Winners Cup", european, continental, 16, 18, "nayim.pcx")
      .with(prize = 2.5e5, winnerMoney = 1e6),
    describe("UEC|UEC|UEFA Cup", european, continental, 15, 17, "uefacup.pcx")
      .with(prize = 2.5e5, winnerMoney = 1e6),
    describe("WCC|WCC|W/Club Cup|World Club Cup", european, continental, 20, 1),
    describe("ESC|ESC|E/Super Cup|European Super Cup", european, continental, 15, 1),
    friendlies("EUF|FR|Friendly", european, continental)]
  ofCountries: array[Country, seq[OfficialCompetition]] = [
    england: @[
      cup("EFC|FA|FA Cup|FA Challenge Cup", english, 12, 15, "fa_win.pcx")
        .with(winnerMoney = 7.5e5),
      cup("ELC|LC|Lge Cup|League Cup", english, 10, 13, "lc_win.pcx", bench = 3)
        .with(winnerMoney = 5e5),
      cup("EAS|AW|W/Scr Shield|Windscreen Shield", english, 4, 2, bench = 3).inGroups(16),
      cup("ECS|CS|Charity Shield|FA Charity Shield", english, 0, 1),
      cup("EPL|PL|Playoffs", english, 0, playoffs, "playoff.pcx", bench = 3),
      division("EPR|PR|Premier Div|Premier Division", english, 16, 15, 26, 2.5e5, "title_91.pcx",
               parts = @["EPL"]),
      division("ED1|D1|Division 1", english, 11, 10, 22, 25_000, "div_1.pcx", bench = 3,
               parts = @["EPL"], countsDifference = false),
      division("ED2|D2|Division 2", english, 8, 8, 20, 10_000, "div_2.pcx", bench = 3,
               parts = @["EPL"], countsDifference = false),
      division("ED3|D3|Division 3", english, 7, 7, 18, 5000, "low_div.pcx", bench = 3,
               parts = @["EPL"], countsDifference = false),
      friendlies("EFR|FR|Dom Friendly|Domestic Friendly", domesticCup, english),
      lowerLeagues("ENL|NL|Non-League")],
    scotland: @[
      cup("SFC|FAC|Scots Cup|Scottish FA Cup", scottish, 10, 12, "killy.pcx", bench = 3),
      cup("SLC|LC|SC/Cola Cup|Scottish Coca-Cola Cup", scottish, 5, 8, bench = 3),
      cup("SCC|LCC|L/Chal Cup|League Challenge Cup", scottish, 3, 1, bench = 3),
      cup("SPL|LPL|Playoffs", scottish, 0, playoffs, bench = 3),
      division("SPR|PR|Premier Div|Premier Division", scottish, 13, 14, 26, 20_000, "gers.pcx",
               bench = 3, parts = @["SPL"]),
      division("SD1|D1|Division 1", scottish, 8, 8, 18, bench = 3, parts = @["SPL"]),
      division("SD2|D2|Division 2", scottish, 4, 6, 18, bench = 3, parts = @["SPL"]),
      division("SD3|D3|Division 3", scottish, 2, 4, 18, bench = 3, parts = @["SPL"]),
      friendlies("SFR|FR|Dom Friendly|Domestic Friendly", domesticCup, scottish),
      lowerLeagues("SNL|NL|Non-League")],
    germany: @[
      cup("GFC|GFC|DFB-Pokal|German Pokal", german, 14, 15, "gfc.pcx"),
      cup("GLC|GLC|German Liga-Cup|Liga-Cup ", german, 1, 1)
        .with(prize = 1.3e5, winnerMoney = 1.5e5),
      division("GD1|1BL|Division 1", german, 17, 10, 28, 1e5, "gd1.pcx"),
      division("GD2|2BL|Division 2", german, 11, 10, 24, 2000),
      friendlies("GFR|FR|Dom Friendly|Domestic Friendly", domesticCup, german),
      lowerLeagues("GNL|AM.|Amateure")],
    france: @[
      cup("FFC|FFC|Coupe de France", french, 14, 15, "ffc_nice.pcx"),
      cup("FLC|FLC|Coupe de la Ligue", french, 10, 13).with(winnerMoney = 5e5),
      division("FD1|FD1|Division 1", french, 14, 10, 25, 5000),
      division("FD2|FD2|Division 2", french, 9, 10, 22),
      friendlies("FFR|FR|Dom Friendly|Domestic Friendly", domesticCup, french),
      lowerLeagues("FNL|NL|Non-League")],
    italy: @[
      cup("IFC|ICP|Coppa Italia", italian, 14, 7, "ifc_vic.pcx"),
      cup("ICS|ICS|Supercoppa Italiana", italianSuperCup, 0, 1),
      cup("CPL|CPL|Champ Playoff|Championship Playoff", italian, 0, playoffs),
      cup("RPL|RPL|Rel Playoff|Relegation Playoff", italian, 0, playoffs),
      division("ISA|SrA|Serie A", italian, 17, 15, 26, 2e5, "isa_juv.pcx",
               parts = @["CPL", "RPL"]),
      division("ISB|SrB|Serie B", italian, 12, 10, 24, 2500),
      friendlies("IFR|FR|Dom Friendly|Domestic Friendly", domesticCup, italian),
      lowerLeagues("ISC|C|Serie C")],
    spain: @[
      cup("SPC|SPC|Copa del Rey", spanish, 14, 15),
      cup("SSC|SSC|Super Copa Española", spanish, 0, 1),
      division("SP1|SP1|Primera División", spanish, 17, 10, 27, 2e5),
      division("SP2|SP2|Segunda División", spanish, 11, 10, 24, 2000),
      friendlies("SPF|FR|Dom Friendly|Domestic Friendly", domesticCup, spanish),
      lowerLeagues("SPN|NL|Non-League")],
    netherlands: @[
      cup("HFC|HFC|Amstel Cup", dutch, 8, 15, "hfc_roda.pcx")
        .inGroups(14, countsDifference = false),
      cup("HSC|HSC|Johan C-s|Johan Cruijff-schaal", dutch, 0, 1, bench = 3),
      describe("HPL|HPL|Nederlandse Nacompetitie", league, dutch, 0, playoffs)
        .inGroups(2, countsDifference = false),
      division("HD1|HD1|PTT Tele|PTT Telecompetitie", dutch, 13, 10, 25),
      division("HD2|HD2|Toto Divisie", dutch, 7, 10, 20),
      friendlies("HFR|FR|Dom Friendly|Domestic Friendly", domesticCup, dutch),
      lowerLeagues("HNL|NL|Non-League")],
    belgium: @[
      cup("BFC|BFC|Beker van België", belgian, 8, 15).inGroups(0, countsDifference = false),
      cup("BSC|BSC|Super Cup van België", belgian, 0, 1),
      describe("BPL|ER|België Nacompetitie", league, belgian, 0, playoffs)
        .inGroups(1, countsDifference = false),
      division("BD1|JL|Jupiler Liga", belgian, 11, 10, 25),
      division("BD2|TK|Tweede Klasse", belgian, 6, 10, 20),
      friendlies("BFR|FR|Dom Friendly|Domestic Friendly", domesticCup, belgian),
      lowerLeagues("BNL|NL|Non-League")],
    portugal: @[
      cup("PFC|TP|Taça de Portugal", portuguese, 11, 15, "por_cp.pcx"),
      cup("PSC|ST|Supertaça", portuguese, 1, 1),
      division("PD1|PD1|Primeira Divisão", portuguese, 14, 10, 25, 5000, "pd1_por.pcx"),
      division("PD2|PD2|Divisão de Honra", portuguese, 8, 10, 20),
      cup("PPL|PPL|Champ Playoff|Championship Playoff", portuguesePlayoff, 0, playoffs),
      friendlies("PFR|FR|Dom Friendly|Domestic Friendly", domesticCup, portuguese),
      lowerLeagues("PNL|NL|Non-League")]]

func texts*(official: OfficialCompetition): array[4, string] =
  ## All that it is called: the code, the mark, the short name and the name.
  [official.competition.code, official.mark, official.competition.shortName,
   official.competition.name]

func linkDivisions(competitions: var seq[OfficialCompetition]; first: int) =
  ## Tell each division of a country, from the number of its first competition, what is above and
  ## below it.
  var above = none(CompetitionId)
  for number in first .. competitions.high:
    template official: untyped = competitions[number]
    if not official.isDivision: continue
    official.competition.divisionAbove = above
    above = some(CompetitionId(number))
    let isLast = number == competitions.high or not competitions[number + 1].isDivision
    official.competition.divisionBelow =
      CompetitionId(if isLast: competitions.high else: number + 1)

func find(competitions: seq[OfficialCompetition]; mark: string): CompetitionId =
  for number, official in competitions:
    if official.mark == mark: return CompetitionId(number)
  raise newException(ValueError, "there is no competition " & mark)

func officialCompetitions*(leagues: set[Country]): seq[OfficialCompetition] =
  ## Those of a game with some leagues, in the order of their numbers.
  result = @betweenCountries
  for country in leagues:
    let first = result.len
    result.add ofCountries[country]
    result.linkDivisions(first)
  for number in 0 .. result.high:
    for i, mark in result[number].parts:
      result[number].competition.otherParts[i] = some(result.find(mark))

# --- Past finals ---
# How competitions ended in the years before the game begins. `past_finals.txt` has the list.

type NamedFinal = object
  ## The end of a competition in one year, by the names of the teams.
  year*: int
  host*: string ## the country where it was held; empty if that says nothing
  winner*: Option[string]
  runnerUp*: string
  isShared*: bool ## both have won

const
  finals = staticRead("past_finals.txt")
  firstYear = 1900
  misnamed = {"Sporting Lisbon": "Sporting L", "Stuttgart Kickers": "Kickers",
    "Wolfsburg": "VfB Wolfsburg", "Marítimo": "Maritímo",
    "Vitória Guimarães": "Guimarães"}.toTable
    ## What the original looks for instead: another club has a name that begins so, or none has.

func cut(text, divider: string): (string, string) =
  ## What is before and behind a divider. Without one there is nothing behind it.
  let parts = text.split(divider, maxsplit = 1)
  (parts[0], if parts.len > 1: parts[1] else: "")

func toFinal(line: string): NamedFinal =
  ## Read a line such as `94 Brazil, Italy in USA` or `91 Arsenal = Tottenham`.
  var year: int
  let yearSize = line.parseInt(year)
  let (teams, host) = line[yearSize + 1 .. ^1].cut(" in ")
  result = NamedFinal(year: firstYear + year, host: host, isShared: " = " in teams)
  let (winner, runnerUp) = teams.cut(if result.isShared: " = " else: ", ")
  if winner != "-": result.winner = some(winner)
  result.runnerUp = runnerUp

func readPastFinals*(): Table[string, seq[NamedFinal]] =
  ## The ends of each competition by its mark, the last one first.
  var mark = ""
  result = initTable[string, seq[NamedFinal]]()
  for line in finals.splitLines:
    if line == "" or line[0] == '#': continue
    if line[0] in Digits: result[mark].add line.toFinal
    else:
      mark = line
      result[mark] = @[]

func misname*(name: string): string = misnamed.getOrDefault(name, name)
  ## How the original calls a club when it looks for it.

# --- Likely entrants ---
# Which club of a country comes into a competition if nobody plays out who has earned it.

type EntrantSearch* = object
  nation*: ClubId ## whose clubs are meant
  continent*: Option[Continent] ## instead of this, whose countries are
  below*: Option[CompetitionId] ## only among the clubs that belong there
  taken*: seq[ClubId] ## these are in a competition already that they cannot be in too
  banned*: Option[ClubId]
  luck*: int ## how much chance has to say, against how good the clubs are
  place*: Option[int] ## that the club had in its league, if the season before the game counts

func isCandidate(club: Club; id: ClubId; search: EntrantSearch): bool =
  let isFromThere = if search.continent.isSome: club.continent == search.continent
                    else: club.nation == some(search.nation)
  isFromThere and not club.isUnder21 and some(id) != search.banned and
    (search.below.isNone or club.division == search.below)

func score(club: Club; luck: int; random: var Random): int =
  let most = luck + (if random.isOneIn(3): 3 else: 2)
  random.below(most) + club.standing div 10

func findByPlace(game: Game; search: EntrantSearch): Option[ClubId] =
  ## The best club that had the place. The original has no room for how good the very best clubs
  ## are, and takes them for the worst.
  const (tooGood, room) = (128, 256)
  var best: int
  result = none(ClubId)
  for id, club in game.clubs:
    if not club.isCandidate(id, search) or id in search.taken or
        club.lastPosition != search.place.get: continue
    let score = if club.standing < tooGood: club.standing else: club.standing - room
    if result.isNone or score > best: (result, best) = (some(id), score)

func findEntrant*(game: Game; search: EntrantSearch; random: var Random): Option[ClubId] =
  ## One of the best clubs. None if all are taken.
  result = none(ClubId)
  if search.place.isSome:
    result = game.findByPlace(search)
    if result.isSome: return
  var best: int
  for id, club in game.clubs:
    if not club.isCandidate(id, search): continue
    let score = club.score(search.luck, random) # those who are taken try their luck too
    if id notin search.taken and (result.isNone or score > best):
      (result, best) = (some(id), score)
