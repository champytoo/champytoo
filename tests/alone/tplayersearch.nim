## The search for players: what it does that is not the same in the original, or cannot be compared,
## and its presets, which the original did not have.

import std/[deques, options, sequtils, strutils, unicode]
import helpers/[displays, invented_worlds, suites]
import play/everybody
import play/transfers/search
import sim/[clubs, games, players, teams]
import sim/players/skills
import sim/transfers/deals
import ui/[display, messages, notices, page, page_parts]
import ui/menus as menu_pages
import ui/search as search_page

# --- Search ---

type Visitor = ref object of ReaderDisplay
  ## Somebody who takes a player off the shortlist while they look at the page of a club.
  world: World

const listedStep = 100 ## how far apart those on the shortlist are

func ownTeam(world: World): ClubId = world.clubsOf(englishPremier)[0]

proc newListWorld(): World =
  ## The first team has players from everywhere on its shortlist, one of them with an offer.
  result = newInventedWorld()
  let team = result.ownTeam
  result.letJoin(team)
  for i, place in result.game.clubs[team].shortlist.mpairs:
    place.player = some(PlayerId((i + 1) * listedStep))
  let bid = openBid(team, unlisted, result.game.today.get)
  result.deals.add Deal(player: PlayerId(listedStep), bids: @[bid])

proc scoutFor(display: ReaderDisplay; world: World): Scouting =
  Scouting(people: newPeople(world, display), searches: Searches(), team: world.ownTeam)

proc countListed(page: Page): int =
  page.targets.countIt(it.number in firstClubTarget ..< firstClubTarget + playersPerPage)

method ask(visitor: Visitor; ignored: Option[int]): int =
  result = visitor.answers.popFirst
  if result != firstClubTarget: return
  let scouting = visitor.scoutFor(visitor.world)
  scouting.takeOffShortlist(visitor.world.game.clubs[visitor.world.ownTeam].shortlist[0].player.get)

method askForKey(visitor: Visitor; typed: string): TypedKey = TypedKey(kind: givesUp)

proc visit(target: int): seq[Page] =
  ## The pages that somebody sees who clicks this on the shortlist, and then leaves it.
  let world = newListWorld()
  let visitor = Visitor(lettering: newReader([]).lettering, world: world,
                        answers: [target, doneTarget].toDeque)
  visitor.searchPlayers(visitor.scoutFor(world), isShortlist = true)
  visitor.seen

func texts(page: Page): seq[string] =
  page.strokes.filterIt(it.kind == textStroke).mapIt(it.text)

suite "the search for players":
  test "asks about removing after another page too":
    # The original forgets it then, and opens the player's page.
    let world = newListWorld()
    let display = newReader([removeTarget, skillsTarget, doneTarget, firstPlayerTarget, noTarget,
                             doneTarget])
    display.searchPlayers(display.scoutFor(world), isShortlist = true)
    check display.seen.anyIt(it.targets.mapIt(it.number) == @[yesTarget, noTarget])

  test "looks at the shortlist again after the page of a club":
    let counts = visit(firstClubTarget).map(countListed)
    check counts.len == 2 and counts[1] == counts[0] - 1

  test "stays as it was if the player gives up the text to look for":
    let pages = visit(firstQuestionTarget + ord(wordsQuestion))
    check pages.len == 3
    check "Text Search" in pages[1].texts
    check pages[2].texts == pages[0].texts

  test "finds the ages on the button":
    # The original's are wrong for most of them.
    let world = newListWorld()
    let scouting = newReader([]).scoutFor(world)
    scouting.look
    for (age, youngest, oldest) in [(from15To19, 15, 19), (from15To24, 15, 24),
                                    (from20To29, 20, 29), (from25To29, 25, 29)]:
      var criteria = usualCriteria(anywhere)
      criteria.age = age
      var found = Search(team: world.ownTeam, criteria: criteria).find(scouting)
      let ages = found.list(0, found.len).mapIt(world.game.players[it].age(world.game.today.get))
      check ages.allIt(it in youngest .. oldest)
      check oldest in ages and youngest + 1 in ages

# --- Presets ---

type Seeker = ref object of ReaderDisplay
  ## Somebody who also types names.
  names: Deque[string]
  offered: seq[string] ## what was there already each time that they began to type
  isTyping: bool

const
  # A click on one of these goes back by one answer.
  (positionTarget, sideTarget) = (firstQuestionTarget + ord(positionQuestion),
                                  firstQuestionTarget + ord(sideQuestion))
  savePreset = [presetsTarget, actionTarget]
  morePace = 2 + 4 * searchedSkills.find(pace) ## raises the least of it on the page of skills

method askForKey(seeker: Seeker; typed: string): TypedKey =
  ## Type the next name in place of what is there.
  if not seeker.isTyping: seeker.offered.add typed
  let name = seeker.names[0]
  seeker.isTyping = typed != name
  if typed == name:
    discard seeker.names.popFirst
    TypedKey(kind: accepts)
  elif name.startsWith(typed):
    TypedKey(kind: addsLetter, letter: $name.runeAt(typed.len))
  else: TypedKey(kind: takesLetter)

method address(seeker: Seeker; message: Message; answers: Answers): Letter =
  ## As a player sees it, with a question in one line.
  message.address(answers)

proc seek(clicks: openArray[int]; names: openArray[string] = [];
          presets: seq[SearchPreset] = @[]): tuple[seeker: Seeker; searches: Searches] =
  ## Somebody searches with these clicks, and types these names.
  let world = newListWorld()
  let seeker = Seeker(lettering: newReader([]).lettering, names: names.toDeque,
                      answers: clicks.toSeq.toDeque, settings: Settings(presets: presets))
  var scouting = seeker.scoutFor(world)
  scouting.searches.offersPresets = true
  seeker.searchPlayers(scouting, isShortlist = false)
  doAssert seeker.answers.len == 0 and seeker.names.len == 0
  (seeker, scouting.searches)

func preset(name: string; position = anyPosition): SearchPreset =
  result = SearchPreset(name: name, criteria: usualCriteria(basedAtHome))
  result.criteria.position = position

func presetNames(seeker: Seeker): seq[string] = seeker.settings.presets.mapIt(it.name)

suite "the presets of the search for players":
  test "keep what to look for, and find it again":
    let (seeker, searches) = seek(
      @[positionTarget, skillsTarget, morePace, doneTarget] & @savePreset &
      @[doneTarget, resetTarget, sideTarget, presetsTarget, firstPickTarget, doneTarget],
      ["Quick attackers"])
    let kept = seeker.settings.presets[0].criteria
    check kept.position == attackers and kept.side == anySide
    check kept.skills[pace][least] == leastSkill + 1
    check searches.last == some(kept)
    check "Attackers" in seeker.seen[^1].texts

  test "say how many players each of them finds, and how many are within the budget of a club":
    let world = newListWorld()
    let scouting = newReader([]).scoutFor(world)
    scouting.look
    let (seeker, _) = seek([presetsTarget, firstPickTarget, doneTarget],
                           presets = @[preset("Old", goalkeepers), preset("Young", attackers)])
    for position in [goalkeepers, attackers]:
      var found = Search(team: world.ownTeam, criteria: preset("", position).criteria).find(
        scouting)
      let count = found.len
      let affordable = found.list(0, count).countIt(
        scouting.estimateValue(it) <= scouting.countFunds)
      check affordable in 1 ..< count
      check $count & " players, " & $affordable & " within budget" in seeker.seen[1].texts

  test "say nothing about a budget for a country, which has none":
    let world = newListWorld()
    let seeker = Seeker(lettering: newReader([]).lettering,
                        answers: [presetsTarget, doneTarget, doneTarget].toDeque,
                        settings: Settings(presets: @[preset("All")]))
    var scouting = seeker.scoutFor(world)
    scouting.searches.offersPresets = true
    scouting.team = world.game.clubs.ids.toSeq.filterIt(world.game.isNational(it))[0]
    seeker.searchPlayers(scouting, isShortlist = false)
    check seeker.seen[1].texts.anyIt(it.endsWith(" players"))
    check not seeker.seen[1].texts.anyIt("budget" in it)

  test "offer the name of the one that was used last, until the player resets the search":
    let (seeker, _) = seek(
      @[presetsTarget, firstPickTarget] & @savePreset & @[yesTarget, doneTarget, resetTarget] &
      @savePreset & @[doneTarget, doneTarget], ["Young", "Old"], @[preset("Young", defenders)])
    check seeker.offered == ["Young", ""]
    check seeker.presetNames == ["Old", "Young"]

  test "show which one was used last, until the player resets the search":
    let (seeker, _) = seek(
      [presetsTarget, firstPickTarget, presetsTarget, doneTarget, resetTarget, doneTarget],
      presets = @[preset("Old")])
    let searches = seeker.seen.filterIt(it.targets.anyIt(it.number == presetsTarget))
    check searches.mapIt("Old" in it.texts) == [false, true, true, false]
    let lists = seeker.seen.filterIt(it.targets.anyIt(it.number == actionTarget))
    for (list, color) in zip(lists, [silver, softYellow]):
      check list.strokes.anyIt(it.kind == textStroke and it.text == " Old" and it.color == color)

  test "are only replaced if the player is sure":
    let before = @[preset("Young", defenders)]
    for (answer, position) in [(noTarget, defenders), (yesTarget, attackers)]:
      let (seeker, _) = seek(
        @[positionTarget] & @savePreset & @[answer, doneTarget, doneTarget], [" YOUNG "], before)
      check seeker.settings.presets.mapIt(it.criteria.position) == [position]

  test "are only deleted if the player is sure":
    let before = @[preset("Old"), preset("Young")]
    for (answer, left) in [(noTarget, @["Old", "Young"]), (yesTarget, @["Young"])]:
      let (seeker, _) = seek(
        [presetsTarget, firstRowButtonTarget, answer, doneTarget, doneTarget], presets = before)
      check seeker.presetNames == left

  test "do not have the words that somebody looks for":
    let (seeker, _) = seek(
      @[firstQuestionTarget + ord(wordsQuestion)] & @savePreset & @[doneTarget, doneTarget],
      ["a", "Anywhere"])
    let kept = seeker.settings.presets[0].criteria
    check not kept.hasWords and kept.place == anywhere

  test "look where a team usually looks, unless the player has chosen a place":
    var criteria = usualCriteria(basedAtHome)
    check criteria.usedFrom(homePlayers) == usualCriteria(homePlayers)
    criteria.place = basedAbroad
    check criteria.usedFrom(homePlayers).place == basedAbroad

  test "have room for the longest names in the questions about them":
    const name = "Young and quick left defenders"
    let (seeker, _) = seek(
      @savePreset & @[noTarget, firstRowButtonTarget, noTarget, doneTarget, doneTarget], [name],
      @[preset(name)])
    for question in ["Replace the preset <" & name & "> ?", "Delete the preset <" & name & "> ?"]:
      check seeker.seen.anyIt(question in it.texts)

  test "are only there where they are offered, and not for the shortlist":
    for (isShortlist, offersPresets) in [(false, false), (true, true)]:
      let world = newListWorld()
      let display = newReader([doneTarget])
      let scouting = display.scoutFor(world)
      scouting.searches.offersPresets = offersPresets
      display.searchPlayers(scouting, isShortlist)
      check display.seen[0].targets.allIt(it.number != presetsTarget)
