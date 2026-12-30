## Days of matches that a person sees something of, and the slips of the original that they leave
## out.

import std/[options, sequtils, strutils, tables]
import known_runs, match_days, states, walks, world_days
import ../host/[addresses, computer, devices, live_game, processor]
import io/texts
import original_saves/[competition_reader, fixture_reader, game_reader, original_memory]
import sim/games
import sim/managers/manager_years
import sim/matches/matches
import sim/teams/squads
from io/club_layouts import mostSeasons
from sim/name_book import familyNames, toCapitals

# --- Mended slips ---
# Slips of the original that ChampyToo does not have and that no setting brings back. Without them
# the original can be compared with it as a whole.

const
  familyNameAt = 4 ## in the record of a player
  isPlayingAt = 0x177'u32 ## in that of a club
  currentCompetitionAt = 0xA42B1C'u32.listed
  substitutesAt = 0x172D48'u32.listed
  competitionSize = 0x7D4'u32
  (playersAtOnce, shirtsOfSquad) = (11, 16)

proc shareFamilyNames*(memory: OriginalMemory) =
  ## The original has some family names twice in its list, and takes players with the one and the
  ## other for no namesakes. ChampyToo knows better: let there be only one of each. That goes for
  ## players who are made up later too. It also writes a name in club records as whoever had it
  ## first, such as `de Sousa` for `De Sousa`, so there is one for all of these too.
  var first: Table[string, Address]
  proc share(place: Address; space = 0'u32) =
    ## In the list each name has a space in front of it.
    let text = memory.read(place, Address) + space
    let name = memory.readText(text)
    memory.write(place, first.mgetOrPut(name.toCapitals, text) - space)
  # By number, as in ChampyToo: the table itself is in the order of the alphabet.
  for number in 0 ..< int(memory.read(nameCount, uint32)):
    let place = memory.placeOfName(number)
    if memory.view(place, 1, NameRecord)[0].kind == uint8(ord(familyNames)): share(place, space = 1)
  for id in 0 ..< memory.countPlayers: share(PlayerId(id).placeOf.address + familyNameAt)

func countShirtsInUse(memory: OriginalMemory; club: ClubId): int =
  ## Of a team that plays now, only those for the match count.
  if memory.read(club.placeOf.address + isPlayingAt, uint8) == 0: return shirtsOfSquad
  let competition = memory.read(currentCompetitionAt, uint8)
  playersAtOnce + int(memory.read(substitutesAt + competition * competitionSize, uint8))

func listAppearing(memory: OriginalMemory; club: ClubId): seq[Option[PlayerId]] =
  ## Those whom the match knows of a team, whatever becomes of its shirts meanwhile.
  result = @[]
  for team in memory.readMatch.teams:
    if team.club == some(club):
      result = team.appearances[1 .. memory.countShirtsInUse(club)].mapIt(it.wearer)

proc tellNamesakesApart*(hosted: Computer) =
  ## The original takes the same name for two if it has it twice, as it does for players who are
  ## made up later. And while a team is changed, it does not count whoever is about to get a shirt:
  ## it writes `Kooiman` for one who comes on, though another one plays, or comes on too. Then its
  ## shirts are in disorder, but the record of the match is not.
  const hasNamesakeAt = 0x6786C'u32
  hosted.onReaching(hasNamesakeAt, proc (computer: Computer) =
    let memory = computer.memory
    func nameOf(id: PlayerId): string =
      memory.readText(memory.read(id.placeOf.address + familyNameAt, Address))
    let id = PlayerId(computer.processor[eax] and 0xFFFF)
    let club = ClubId(computer.processor[edx] and 0xFFFF)
    let shirts = memory.readClub(club).shirts
    var inUse = (1 .. memory.countShirtsInUse(club)).mapIt(shirts[it].wearer).filterIt(it.isSome)
    if memory.read(club.placeOf.address + isPlayingAt, uint8) != 0:
      let withoutShirt = memory.listAppearing(club).filterIt(it.isSome and it notin inUse)
      inUse.add withoutShirt # but whoever has two shirts for a while counts twice, as in ChampyToo
    let sharers = inUse.countIt(it.get.nameOf == id.nameOf)
    let own = if some(id) in inUse: 1 else: 0
    computer.processor[eax] = uint32(sharers > own)
    computer.returnFromRoutine)

proc drawNothingForChoice*(hosted: Computer) =
  ## The original draws a number when somebody has to choose a team, and does nothing with it.
  var isChoosing = false
  hosted.onReaching(chooseTeamAt, proc (computer: Computer) = isChoosing = true)
  hosted.onReaching(drawNumberAt, proc (computer: Computer) =
    if isChoosing:
      isChoosing = false
      computer.returnFromRoutine)

proc clearDesks*(hosted: Computer) =
  ## Whoever leaves the game leaves all that was theirs to the next one who joins it, such as what
  ## they looked for in the search, and that they are on holiday. Let all begin like the last place
  ## was before anybody had it.
  func placeOf(number: int): tuple[address: Address; size: int] = HumanId(number).placeOf
  let (lastPlace, size) = placeOf(mostHumans - 1)
  var
    count = mostHumans
    fresh: string
    wasFull = false
  hosted.onReaching(askControlAt, proc (computer: Computer) =
    let memory = computer.memory
    let now = memory.listHumans.len
    wasFull = wasFull or now == mostHumans
    if not wasFull or fresh.len == 0: fresh = memory.readBytes(lastPlace, size)
    for number in now ..< count: memory.writeBytes(placeOf(number).address, fresh)
    count = now)

proc endCareers*(hosted: Computer) =
  ## The original counts seasons until one has no year. A career of all the seasons that there can
  ## be has none like that, and it goes on in what lies behind it. Let it stop there.
  const (isSeasonAt, seasonsAreCountedAt) = (0x62818'u32, 0x6288E'u32)
  hosted.onReaching(isSeasonAt, proc (computer: Computer) =
    if (computer.processor[ecx] and 0xFF) == mostSeasons:
      computer.processor[eip] = seasonsAreCountedAt.listed)

proc beginLines*(hosted: Computer) =
  ## The line of a team's way through a league begins at its first match in the original. For
  ## countries, whose places after some matches are not known, it begins later, and then with a line
  ## from wherever something was drawn before, all of it in the color of that. Let it begin at the
  ## first place, in its own color.
  const
    (graphAt, linePartAt) = (0x15EDC'u32, 0x164EC'u32)
    lineColor = 0xA9'u16
    columnAt = 0x70'u32 ## in the routine's own memory
  var isFirst = false
  hosted.onReaching(graphAt, proc (computer: Computer) = isFirst = true)
  hosted.onReaching(linePartAt, proc (computer: Computer) =
    if not isFirst: return
    isFirst = false
    let (memory, processor) = (computer.memory, computer.processor)
    memory.write(colorAt, lineColor)
    memory.write(penXAt, memory.read(Address(processor[esp]) + columnAt, uint16))
    memory.write(penYAt, uint16(processor[edx] and 0xFFFF)))

proc refreshMoods*(hosted: Computer) =
  ## The page of a player shows for as long as it is open how he felt when it was opened, even after
  ## he was put on the transfer list from there. Let it show how he feels now.
  const
    skillIsShownAt = 0x5FE35'u32
    (shownMoodAt, shownPlayerAt) = (0x26'u32, 0x3A'u32) ## in the routine's own memory
    moodAt = 0xED'u32 ## in the record of a player
  hosted.onReaching(skillIsShownAt, proc (computer: Computer) =
    let (memory, own) = (computer.memory, Address(computer.processor[ebp]))
    let player = PlayerId(memory.read(own + shownPlayerAt, uint16))
    memory.write(own + shownMoodAt, memory.read(player.placeOf.address + moodAt, uint8)))

proc keepCareers*(hosted: Computer) =
  ## The page of a player's career reads it once, but other pages that are opened from there read
  ## those of other players to the same place. Coming back, it shows whichever was read last. Let
  ## it show the one it is about.
  const
    (careerIsReadAt, careerIsShownAt) = (0x62801'u32, 0x61425'u32)
    careerSize = 30 * 24
    shownPlayerAt = 0x3A'u32 ## in the routine's own memory
  var careers: Table[uint16, string]
  func shownPlayer(computer: Computer): uint16 =
    computer.memory.read(Address(computer.processor[ebp]) + shownPlayerAt, uint16)
  hosted.onReaching(careerIsReadAt, proc (computer: Computer) =
    careers[computer.shownPlayer] = computer.memory.readBytes(careerAt, careerSize))
  hosted.onReaching(careerIsShownAt, proc (computer: Computer) =
    if computer.shownPlayer in careers:
      computer.memory.writeBytes(careerAt, careers[computer.shownPlayer]))

proc knowAllAbsences*(hosted: Computer) =
  ## The original has no words for exactly 285 days, and says whatever it said last. Let it take
  ## them for one day less.
  const lostAbsence = 285'u32
  hosted.onReaching(describeAbsenceAt, proc (computer: Computer) =
    if (computer.processor[eax] and 0xFFFF) == lostAbsence:
      computer.processor[eax] = lostAbsence - 1)

proc takeOneCountryForOne*(hosted: Computer) =
  ## A squad is for one match or for several, and the original takes any text with an `and` for
  ## several opponents, even `Trinidad and Tobago`.
  const (severalAreFoundAt, opponentsAt) = (0x4DCBD'u32, 0x190'u32) # in the routine's own memory
  var names: seq[string] # once, as this is reached for each country
  hosted.onReaching(severalAreFoundAt, proc (computer: Computer) =
    if names.len == 0: names = computer.memory.readGame.clubs.items.mapIt(it.englishLongName)
    let opponents = computer.memory.readText(Address(computer.processor[esp]) + opponentsAt)
    if opponents in names: computer.processor[eax] = 0)

proc listOneCountryAsOne*(hosted: Computer) =
  ## Whoever is added to a list comes behind an `and`, and the one before that becomes a comma, even
  ## the one in a name: `Trinidad, Tobago and Bulgaria`.
  const
    addToListAt = 0x1DCA0'u32
    (link, linkOfName) = (" and ", "\1")
  var names: seq[string]
  hosted.onReaching(addToListAt, proc (computer: Computer) =
    let (memory, processor) = (computer.memory, computer.processor)
    if names.len == 0:
      names = memory.readGame.clubs.items.mapIt(it.englishLongName).filterIt(link in it)
    let list = Address(processor[eax])
    var text = memory.readText(list)
    if names.allIt(it notin text): return
    for name in names: text = text.replace(name, name.replace(link, linkOfName))
    let last = text.find(link)
    if last >= 0: text[last ..< last + link.len] = ", "
    let longer = text & link & memory.readText(Address(processor[edx]))
    memory.writeBytes(list, longer.replace(linkOfName, link).encode & '\0')
    computer.returnFromRoutine)

proc nameSquadWithoutMatches*(hosted: Computer) =
  ## If no match of a country is near, the original has no words for what its squad is for, but asks
  ## whether somebody is to be withdrawn from whatever its memory held there.
  const (findGatheringAt, callUpPageSize) = (0x4D798'u32, 1885'u32)
  hosted.onReaching(findGatheringAt, proc (computer: Computer) =
    let caller = computer.memory.read(Address(computer.processor[esp]), Address)
    if caller - callUpPageAt.listed < callUpPageSize:
      computer.memory.writeBytes(Address(computer.processor[edx]), "squad\0"))

proc findCupPhotos*(hosted: Computer) =
  ## The name of a photo of a cup that fills all its room, such as that of the Coupe de France, goes
  ## on in what is behind it, so that the original finds no such file. Let the name end there.
  const
    longestPhoto = 12
    belowStack = 0x800'u32 ## where nothing is yet
  var photos: seq[string]
  hosted.onReaching(openPageAt, proc (computer: Computer) =
    let (memory, place) = (computer.memory, Address(computer.processor[eax]))
    if photos.len == 0:
      for id in memory.readGame.competitions.ids:
        let photo = memory.readRewards(id).photo
        if photo.len > longestPhoto: photos.add photo[0 ..< longestPhoto]
    let name = memory.readText(place)
    if name.len <= longestPhoto or name[0 ..< longestPhoto] notin photos: return
    let copy = if place == currentPhotoAt: place else: Address(computer.processor[esp]) - belowStack
    memory.writeBytes(copy, name[0 ..< longestPhoto] & "\0")
    computer.processor[eax] = copy)

proc nameWithoutFirstName*(hosted: Computer) =
  ## Where the original puts one letter of the first name before the second one, nothing is left of
  ## the name of somebody without a first name. Let it write the second one alone.
  const
    formIsChosenAt = [0x6760A'u32, 0x67769'u32] ## for players, and for names in a report
    (initialed, secondOnly) = (1'u32, 3'u32)
    firstNameAt = 0x2E'u32 ## in the routine's own memory
  for place in formIsChosenAt:
    hosted.onReaching(place, proc (computer: Computer) =
      let first = computer.memory.read(Address(computer.processor[ebp]) + firstNameAt, uint8)
      if (computer.processor[ebx] and 0xFF) == initialed and first == 0:
        computer.processor[ebx] = secondOnly)

proc findCornerTaker*(hosted: Computer) =
  ## Until a person names somebody, shirt 0 takes the corners of a team in a new game. The original
  ## finds that one on the pitch if the home team's No. 16 has come on, whose record is before
  ## those of the away team. Nobody takes the corner then, again and again.
  const isOnPitchAt = 0x72A0C'u32
  hosted.onReaching(isOnPitchAt, proc (computer: Computer) =
    if (computer.processor[ebx] and 0xFF) == 0:
      computer.processor[eax] = 0
      computer.returnFromRoutine)

proc mendSlips*(hosted: Computer) =
  hosted.drawNothingForChoice
  hosted.tellNamesakesApart
  hosted.clearDesks
  hosted.endCareers
  hosted.beginLines
  hosted.keepCareers
  hosted.knowAllAbsences
  hosted.findCornerTaker
  hosted.takeOneCountryForOne
  hosted.listOneCountryAsOne
  hosted.nameSquadWithoutMatches
  hosted.findCupPhotos
  hosted.nameWithoutFirstName
  hosted.refreshMoods

# --- Watched days ---
# Days of matches that a person sees something of, in a world and in the original alone.

proc showOn*(days: WorldDays; watch: Watch) =
  ## Let something else see all pages of the world from now on.
  days.screen.watch = watch
  days.display = days.screen.newLuckyDisplay(days.world)

proc newWatchedDays*(path: string; prepare: proc (memory: OriginalMemory) = nil;
                     watch: Watch = nil): WorldDays =
  ## Both in the state of a snapshot, which `prepare` may change. A `watch` sees all pages of the
  ## world.
  result = newWorldDays(path, proc (memory: OriginalMemory) =
    memory.lengthenDash
    memory.shareFamilyNames
    memory.write(isMenuOpenAt, 1'u8)
    if prepare != nil: prepare(memory))
  if not isAlone(): result.hosted.tellNamesakesApart
  for computer in [result.hosted, result.screen]: computer.clock.setStep(matchStep)
  if watch != nil: result.showOn(watch)

proc healArsenal*(memory: OriginalMemory) =
  ## Let everybody be able to play.
  for id in memory.readClub(arsenal).squadPlayers:
    var player = memory.readPlayer(id)
    player.daysInjured = 0
    memory.writePlayer(id, player)
