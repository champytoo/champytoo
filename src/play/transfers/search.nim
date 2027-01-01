## Let the player search for others, and learn what the scouts can say about them.

import std/[algorithm, options, sequtils]
from std/strutils import strip
from std/unicode import cmpRunesIgnoreCase
import ../../sim/[games, lists, teams]
import ../../sim/players/skills
import ../../sim/transfers/[bids, joining, scouts, search, shortlists, worth]
import ../../ui/[display, languages, names, page_parts]
import ../../ui/menus as menu_pages
import ../../ui/search as search_page
import ../menus/menus
import ../everybody except Standing

export games, search

# --- Scouting ---
# What a team can learn of players that it may want, and do about them.

type
  Searches* = ref object
    ## What one search for players leaves for the next. It is no part of the game.
    last*: Option[Criteria] ## what was looked for
    preset*: string ## the name of the preset that it began with, or ""
    offersPresets*: bool ## The original had none.
  Scouting* = object
    people*: People
    searches*: Searches
    team*: ClubId ## for whom all is asked and done

func game*(scouting: Scouting): lent Game = scouting.people.world.game

proc look*(scouting: Scouting) =
  ## Get to know what has changed elsewhere, as a page may have changed any club.
  scouting.people.onNewMarket: discard

proc estimateValue*(scouting: Scouting; player: PlayerId): float =
  ## What the team thinks that he is worth, in pounds; 0 if he is free.
  scouting.people.ask: market.estimateWorth(player, WorthOf.asked, some(scouting.team), random)

proc isAvailable(scouting: Scouting; player: PlayerId): bool =
  ## Can the team have him at all?
  scouting.people.ask:
    market.findRefusal(Enquiry(player: player, buyer: scouting.team), random).isNone

proc wouldCome*(scouting: Scouting; player: PlayerId): bool =
  ## Is he interested?
  scouting.people.ask:
    market.findReluctance(Invitation(player: player, buyer: scouting.team,
      isLoan: market.player(player).transferStatus == forLoan)).isNone

proc advise(scouting: Scouting; scout: int; player: PlayerId): Option[Advice] =
  ## What one of the scouts says; none if he is against the player.
  scouting.people.ask: market.askScout(scouting.team, scout, player)

proc findStanding*(scouting: Scouting; player: PlayerId): Standing =
  let hindrance = scouting.people.ask:
    market.findHindrance(Approach(player: player, buyer: scouting.team))
  hindrance.toStanding

proc countFunds*(scouting: Scouting): float = scouting.people.ask: market[scouting.team].funds
  ## How much the team can spend.

proc hireScout(scouting: Scouting; scout: int) =
  ## Put another one in the place of a scout.
  let world = scouting.people.world
  world.game.clubs[scouting.team].scouts[scout] = findScout(world.random)

proc takeOffShortlist*(scouting: Scouting; player: PlayerId) =
  scouting.people.world.game.dropFromShortlist(scouting.team, player)

# --- Skill limits ---
# Let the player choose how much of each skill a search is for.

proc chooseSkillLimits(display: Display; scouting: Scouting; limits: var SkillLimits) =
  ## Show the page until the player leaves it.
  var number = resetLimitsTarget
  while number != doneTarget:
    display.show(skillLimitsPage(display.lettering, scouting.game, scouting.team, limits))
    number = display.ask
    while number notin [doneTarget, resetLimitsTarget]:
      let change = findChange(number)
      let limit = limits[change.skill][change.limit] + change.step
      if limit in leastSkill .. mostSkill:
        limits[change.skill][change.limit] = limit
        display.change(changedLimit(display.lettering, change, limits))
      number = display.ask
    if number == resetLimitsTarget: limits = anySkills()

# --- Player finder ---
# Find the players that a search is for.

type
  Search* = object
    team*: ClubId
    isShortlist*: bool ## look only at the players on the team's shortlist
    criteria*: Criteria
    words*: string ## that were typed last
    keepsWrongAges*: bool
  Candidate = object
    id: PlayerId
    measure: float
  Found = object
    ## The players that a search has found. They are put in order only as far as they are looked at,
    ## since that takes longest when there are thousands.
    candidates: seq[Candidate]

func hasName(game: Game; player: Player; words: string): bool =
  ## Does his name, or that of his club or his country, begin with what was typed?
  template club: untyped = game.clubs[player.club.get]
  template nation: untyped = game.clubs[player.nation.get]
  var names = @[club.englishLongName, club.englishShortName]
  if player.nation.isSome: names.add [nation.englishLongName, nation.englishShortName]
  names.anyIt(it.startsLike(words)) or player.waysToWrite.anyIt(it.startsLike(words))

proc agrees(scouting: Scouting; id: PlayerId; place: WantedPlace): bool =
  ## Do those agree who have to be asked about a player from this place?
  case place
  of interestedAbroad: scouting.game.isNational(scouting.team) or scouting.wouldCome(id)
  of firstLeagueScout .. worldScout: scouting.advise(place.scout.get, id).isSome
  of basedAtHome, fromEuropeanUnion, basedAbroad, homePlayersAbroad, anywhere, homePlayers: true

proc canBeHad(scouting: Scouting; id: PlayerId): bool =
  ## Would his club let him go? After a no the original asks again, which matters with its bug.
  result = scouting.isAvailable(id)
  if not result and changedByLooking in scouting.people.kept: discard scouting.isAvailable(id)

proc fits(search: Search; scouting: Scouting; id: PlayerId): bool =
  ## Is a player what the search is for? In the original values are partly chance, so its order of
  ## the questions matters.
  template game: untyped = scouting.game
  template player: untyped = scouting.game.players[id]
  template criteria: untyped = search.criteria
  game.isWanted(player, criteria, search.keepsWrongAges) and
    scouting.estimateValue(id) <= highestValues[criteria.value] and
    game.isFrom(search.team, player, criteria.place) and
    scouting.agrees(id, criteria.place) and
    (not criteria.onlyAvailable or scouting.canBeHad(id)) and
    (not criteria.onlyFit or player.daysInjured == 0) and
    (not criteria.hasWords or game.hasName(player, search.words)) and
    player.hasSkills(player.age(game.today.get), criteria.skills)

iterator fitting(search: Search; scouting: Scouting): PlayerId =
  ## The players that a search is for. A team finds its own ones only by words, or once it has
  ## looked for some.
  for id in scouting.game.players.ids:
    template player: untyped = scouting.game.players[id]
    if player.club == some(search.team) and search.words == "": continue
    if search.isShortlist and not scouting.game.isOnShortlist(id, search.team): continue
    if search.fits(scouting, id): yield id

proc describeCount(search: Search; scouting: Scouting): string =
  ## How many players it finds. A club also learns how many of them are within its budget.
  let budget = max(0, scouting.countFunds)
  var (players, affordable) = (0, 0)
  for id in search.fitting(scouting):
    inc players
    if scouting.estimateValue(id) <= budget: inc affordable
  describeCount(players, if scouting.game.isNational(search.team): none(int) else: some(affordable))

proc find*(search: Search; scouting: Scouting): Found =
  ## The players that it finds, each with the number by which they are sorted.
  template game: untyped = scouting.game
  result = Found()
  for id in search.fitting(scouting): result.candidates.add Candidate(id: id)
  for candidate in result.candidates.mitems:
    let order = search.criteria.order
    let value = if order == byValue: scouting.estimateValue(candidate.id) else: 0.0
    candidate.measure = game.measure(game.players[candidate.id], order, value)

func len*(found: Found): int = found.candidates.len

func list*(found: var Found; first, count: int): seq[PlayerId] =
  ## Up to `count` of them from a place on, the best first.
  let next = min(first + count, found.len)
  found.candidates.sortBySwapping(
    func (one, other: Candidate): bool = one.measure > other.measure, wanted = next)
  result = @[]
  for candidate in found.candidates.toOpenArray(first, next - 1): result.add candidate.id

# --- Search ---
# Let the player search for others, or look at the shortlist of a team, which is a search too.

type
  Step = enum
    ## What has to be done after a click.
    wait, showAgain, findAgain, leave
  SearchPage = object
    ## The page as long as it is open.
    display: Display
    scouting: Scouting
    search: Search
    found: Found
    players: seq[PlayerId] ## those on the page
    shown, pageCount: int ## pages of the list; the first is 1
    isRemoving: bool ## a click takes a player off the shortlist
    preset: string ## the name of the one that was used or kept last, or ""

const mostLetters = 30 ## of the words to look for

template game(page: SearchPage): untyped = page.scouting.game

func toView(page: SearchPage): SearchView =
  ## What is on the page, but for the players.
  SearchView(team: page.search.team, isShortlist: page.search.isShortlist,
             isRemoving: page.isRemoving, offersPresets: page.scouting.searches.offersPresets,
             preset: page.preset, criteria: page.search.criteria, words: page.search.words,
             shown: page.shown, pageCount: page.pageCount)

proc describe(scouting: Scouting; id: PlayerId; scout: Option[int]): FoundPlayer =
  ## A player on the page, and what others think of him.
  let advice = if scout.isSome: scouting.advise(scout.get, id) else: none(Advice)
  FoundPlayer(id: id, isHighlyRecommended: advice == some(highlyRecommended),
              standing: scouting.findStanding(id), value: scouting.estimateValue(id))

proc show(page: var SearchPage) =
  ## Show the page.
  page.players = page.found.list((page.shown - 1) * playersPerPage, playersPerPage)
  var view = page.toView
  view.funds = page.scouting.countFunds
  for id in page.players:
    view.players.add page.scouting.describe(id, page.search.criteria.place.scout)
  page.display.show(searchPage(page.display.lettering, page.game, view))
  if page.isRemoving: page.display.letPlayersOpen(false)

proc find(page: var SearchPage) =
  ## Look for the players anew.
  page.found = page.search.find(page.scouting)
  page.pageCount = (page.found.len + playersPerPage - 1) div playersPerPage
  page.shown = 1

proc showAnswers(page: SearchPage; questions: set[Question]) =
  page.display.change(questionButtons(page.display.lettering, page.game, page.toView, questions))

proc reset(page: var SearchPage): Step =
  ## Forget the choices, and draw the buttons that this changes.
  var changed: set[Question]
  for question in Question:
    if not page.search.criteria.isUsual(question): changed.incl question
  page.search.criteria = usualCriteria(page.search.criteria.usualPlace)
  if page.preset != "": # Its name is on the page too.
    page.preset = ""
    return showAgain
  page.showAnswers(changed)
  wait

proc letTypeWords(page: var SearchPage; before: Criteria): Step =
  ## Look for a name among all players. If the player gives up, all is as before.
  let words = page.display.askForText(TextRequest(title: tr"Text Search",
    prompt: tr"Please enter text to search for", mostLetters: mostLetters), page.game)
  if words.isNone:
    page.search.criteria = before
    return showAgain
  page.search.words = words.get
  page.search.criteria = usualCriteria(page.search.criteria.usualPlace)
  page.search.criteria.place = anywhere
  page.search.criteria.hasWords = true
  page.preset = ""
  findAgain

proc choose(page: var SearchPage; question: Question): Step =
  ## Change the answer to a question. It counts from the next search on, but words do at once.
  let before = page.search.criteria
  page.search.criteria.turn(question, page.display.stepOfClick)
  if question == wordsQuestion and page.search.criteria.hasWords: return page.letTypeWords(before)
  page.showAnswers({question})
  wait

proc keepPreset(page: var SearchPage) =
  ## Keep what to look for under a name that the player types, but without the words. The name of
  ## the preset that they used last is there already, so that they can change it.
  template presets: untyped = page.display.settings.presets
  let typed = page.display.askForText(TextRequest(title: tr"Save Preset",
    prompt: tr"Please enter a name for this preset", mostLetters: mostLetters, text: page.preset,
    needsText: true, hidesKeys: true), page.game)
  if typed.isNone: return
  let name = typed.get.strip
  let before = presets.filterIt(cmpRunesIgnoreCase(it.name, name) == 0)
  if before.len > 0 and not page.display.confirm(Message(heading: presetsTitle(), isLine: true,
      text: tr("Replace the preset <{name}> ?", name = before[0].name))): return
  var criteria = page.search.criteria
  criteria.hasWords = false
  presets.keepItIf(it notin before)
  presets.add SearchPreset(name: name, criteria: criteria)
  presets.sort(func (one, other: SearchPreset): int = cmpRunesIgnoreCase(one.name, other.name))
  page.preset = name

proc deletePreset(page: var SearchPage; place: int) =
  ## If the player is sure.
  template presets: untyped = page.display.settings.presets
  let name = presets[place].name
  if not page.display.confirm(Message(heading: presetsTitle(), isLine: true,
      text: tr("Delete the preset <{name}> ?", name = name))): return
  presets.delete(place)
  if page.preset == name: page.preset = ""

func searchWith(search: Search; preset: SearchPreset): Search =
  ## The same search with what a preset looks for.
  result = search
  result.criteria = preset.criteria.usedFrom(search.criteria.usualPlace)

proc choosePreset(page: var SearchPage): Step =
  ## Let the player look for players with a preset. Before that they can keep and delete some.
  result = showAgain
  while true:
    let (presets, search, scouting) = (page.display.settings.presets, page.search, page.scouting)
    let view = presetsView(presets, page.preset)
    let picked = page.display.pickOrPress(view, proc (row: int): string =
      search.searchWith(presets[row]).describeCount(scouting))
    if picked.isNone: break
    let row = picked.get.row
    if row == actionRow: page.keepPreset
    elif picked.get.isButton: page.deletePreset(row)
    else:
      page.preset = presets[row].name
      page.search = search.searchWith(presets[row])
      return findAgain

func nameScout(place: range[firstLeagueScout .. worldScout]): string =
  case place
  of firstLeagueScout: tr("first league scout", context = "Appoint a new ... ?")
  of secondLeagueScout: tr("second league scout", context = "Appoint a new ... ?")
  of thirdLeagueScout: tr("third league scout", context = "Appoint a new ... ?")
  of europeanScout: tr("European scout", context = "Appoint a new ... ?")
  of worldScout: tr("World scout", context = "Appoint a new ... ?")

proc replaceScout(page: SearchPage; place: WantedPlace): Step =
  ## Hire another scout, if the player is sure.
  let name = nameScout(place)
  if not page.display.confirm(Message(team: page.search.team, title: tr"Re-Appoint Scout",
                                      text: tr("Appoint a new {scout} ?", scout = name))):
    return showAgain
  page.display.tell(Message(team: page.search.team, title: tr"Scout Appointed",
                            text: tr("A new {scout} has now been appointed.", scout = name)))
  page.scouting.hireScout(place.scout.get)
  findAgain

proc switchRemoving(page: var SearchPage): Step =
  ## Let clicks take players off the shortlist, or no longer.
  page.isRemoving = not page.isRemoving
  page.display.change(removeButtonAlone(page.display.lettering, page.toView))
  page.display.letPlayersOpen(not page.isRemoving)
  wait

proc remove(page: var SearchPage; place: int): Step =
  ## Take a player off the shortlist, if that is what the click was for and the player is sure.
  if not page.isRemoving: return showAgain
  page.isRemoving = false
  let id = page.players[place]
  let (name, team) = (page.game.players[id].fullName, page.search.team)
  if not page.display.confirm(Message(team: team, title: tr"Remove From Shortlist",
                                      text: tr("Remove {player} from your shortlist ?",
                                               player = name))):
    return showAgain
  page.display.tell(Message(
    team: team,
    title: tr("{player} Removed From Shortlist", player = page.game.players[id].secondName),
    text: tr("{player} has now been removed from your shortlist.", player = name)))
  page.scouting.takeOffShortlist(id)
  findAgain

proc turnPage(page: var SearchPage; step: int): Step =
  ## Go to the page before or after, if there is one.
  let next = page.display.turnPage(page.shown, page.pageCount, step)
  if next == page.shown: return wait
  page.shown = next
  showAgain

proc follow(page: var SearchPage; number: int; shownPlace: WantedPlace): Step =
  ## Do what a click asks for. `shownPlace` is where the players on the page were looked for.
  const
    playerTargets = firstPlayerTarget ..< firstPlayerTarget + playersPerPage
    clubTargets = firstClubTarget ..< firstClubTarget + playersPerPage
  case number
  of doneTarget: leave
  of resetTarget: page.reset
  of searchTarget: findAgain
  of skillsTarget:
    page.display.chooseSkillLimits(page.scouting, page.search.criteria.skills)
    showAgain
  of removeTarget: page.switchRemoving
  of appointTarget: page.replaceScout(shownPlace)
  of presetsTarget: page.choosePreset
  of previousTarget: page.turnPage(-1)
  of nextTarget: page.turnPage(1)
  elif number in playerTargets: page.remove(number - firstPlayerTarget)
  elif number in clubTargets: (if page.search.isShortlist: findAgain else: showAgain)
  else: page.choose(Question.clicked(number, firstQuestionTarget))

proc searchPlayers*(display: Display; scouting: Scouting; isShortlist: bool) =
  ## Show the page until the player leaves it. A search begins with what the last was for.
  let usual = usualCriteria(scouting.game.usualPlace(scouting.team, isShortlist))
  var page = SearchPage(display: display, scouting: scouting, search: Search(
    team: scouting.team, isShortlist: isShortlist,
    keepsWrongAges: wrongSearchAges in scouting.people.kept,
    criteria: if isShortlist: usual else: scouting.searches.last.get(usual)))
  if not isShortlist: page.preset = scouting.searches.preset
  var step = findAgain
  var shownPlace = usual.place
  while step != leave:
    if step in {showAgain, findAgain}:
      scouting.look
      if step == findAgain: page.find
      page.show
      shownPlace = page.search.criteria.place
    step = page.follow(display.ask, shownPlace)
  if not isShortlist:
    let criteria = page.search.criteria
    scouting.searches.last = some(if criteria.hasWords: usualCriteria(criteria.usualPlace)
                                  else: criteria)
    scouting.searches.preset = page.preset
