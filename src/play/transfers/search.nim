## Let the player search for others, or look at the shortlist of a team, which is a search too.

import std/options
import ../../sim/games
import ../../sim/transfers/search
import ../../ui/[bars, display, languages, names, search]
import ../typing
import player_finder, scouting, skill_limits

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

const mostLetters = 30 ## of the words to look for

template game(page: SearchPage): untyped = page.scouting.game

func toView(page: SearchPage): SearchView =
  ## What is on the page, but for the players.
  SearchView(team: page.search.team, isShortlist: page.search.isShortlist,
             isRemoving: page.isRemoving, criteria: page.search.criteria, words: page.search.words,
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
  page.showAnswers(changed)
  wait

proc letTypeWords(page: var SearchPage): Step =
  ## Look for a name among all players.
  page.search.words = page.display.letType(TextRequest(title: tr"Text Search",
    prompt: tr"Please enter text to search for", mostLetters: mostLetters), page.game)
  page.search.criteria = usualCriteria(page.search.criteria.usualPlace)
  page.search.criteria.place = anywhere
  page.search.criteria.hasWords = true
  findAgain

proc choose(page: var SearchPage; question: Question): Step =
  ## Change the answer to a question. It counts from the next search on, but words do at once.
  page.search.criteria.turn(question, if page.display.wasLeftHalf: -1 else: 1)
  if question == wordsQuestion and page.search.criteria.hasWords: return page.letTypeWords
  page.showAnswers({question})
  wait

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
  if page.shown + step notin 1 .. page.pageCount: return wait
  page.shown += step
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
  of previousTarget: page.turnPage(-1)
  of nextTarget: page.turnPage(1)
  elif number in playerTargets: page.remove(number - firstPlayerTarget)
  elif number in clubTargets: (if page.search.isShortlist: findAgain else: showAgain)
  else: page.choose(Question.clicked(number, firstQuestionTarget))

proc searchPlayers*(display: Display; scouting: Scouting; isShortlist, keepsWrongAges: bool) =
  ## Show the page until the player leaves it. A search begins with what the last was for.
  let usual = usualCriteria(scouting.game.usualPlace(scouting.team, isShortlist))
  var page = SearchPage(display: display, scouting: scouting, search: Search(
    team: scouting.team, isShortlist: isShortlist, keepsWrongAges: keepsWrongAges,
    criteria: if isShortlist: usual else: scouting.last.criteria.get(usual)))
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
    scouting.last.criteria = some(if criteria.hasWords: usualCriteria(criteria.usualPlace)
                                  else: criteria)
