## The presets of a team's tactics, which the original did not have.

import std/[deques, options, sequtils, strutils]
import helpers/[displays, invented_worlds, suites]
import play/doors
import play/matches/tactics
import play/teams/team_pages
import sim/[clubs, games, players]
import sim/matches/matches
import sim/teams/[lineups, squads]
import ui/[areas, display, messages, page, page_parts, preferences]
import ui/menus as menu_pages
import ui/tactics as tactics_page
import world/worlds

const
  (number, narrowPlace) = (7, 22) ## who is moved, and where to: nobody else is there
  moveHim = [playerTarget + number - 1, placeTarget + narrowPlace]
  savePreset = [presetsTarget, actionTarget]

proc newTacticsWorld(): World =
  ## The first team is led by somebody, and has a goalkeeper and ten others in the usual formation.
  result = newInventedWorld()
  let team = result.clubsOf(englishPremier)[0]
  result.letJoin(team)
  let players = toSeq(result.game.clubs[team].squadPlayers)
  let keepers = players.filterIt(result.game.players[it].canKeepGoal)
  let others = players.filterIt(not result.game.players[it].canKeepGoal)
  template club: untyped = result.game.clubs[team]
  club.emptyShirts
  club.takeFormation(usualFormation)
  club.currentStyle = usualStyle
  for i, player in concat(keepers[0 .. 0], others[0 .. 9]): club.shirts[i + 1].wearer = some(player)

proc ownTeam(world: World): ClubId = world.clubsOf(englishPremier)[0]

proc visit(clicks: openArray[int]; names: openArray[string] = [];
           presets: seq[TacticsPreset] = @[];
           offersPresets = true): tuple[display: NamingReader; club: Club] =
  ## Somebody opens the page of their tactics, clicks on these, and types these names.
  let world = newTacticsWorld()
  let display = NamingReader(lettering: newReader([]).lettering, names: names.toDeque,
                             answers: clicks.toSeq.toDeque, settings: Settings(tactics: presets))
  let pages = world.newTeamPages(display, newDoors())
  pages.offersPresets = offersPresets
  pages.showTactics(TacticsRequest(team: world.ownTeam))
  doAssert display.answers.len == 0 and display.names.len == 0
  (display, world.game.clubs[world.ownTeam])

func toLineup(club: Club): Lineup = Lineup(club: club, shirtsInUse: shirtCount)

func preset(name: string; formation: FormationName; style = directStyle): TacticsPreset =
  TacticsPreset(name: name, places: allFormations[ord(formation)].places,
                runs: allFormations[ord(formation)].runs, style: style)

func formations(display: NamingReader): seq[string] =
  ## What the button for the formation says each time that the page is shown, in one line.
  result = @[]
  for page in display.seen:
    for target in page.targets:
      if target.number != formationTarget: continue
      let words = page.strokes.filterIt(
        it.kind == textStroke and target.area.covers(it.textX, it.textY))
      result.add words.mapIt(it.text).deduplicate.join(" ") # Each is there twice, for its shadow.

suite "the presets of the tactics":
  test "keep the places, the runs and the style, and bring them back":
    let (display, club) = visit(
      @moveHim & @[styleTarget] & @savePreset & @[doneTarget, formationTarget, styleTarget,
        presetsTarget, firstPickTarget, doneTarget], ["Narrow"])
    let kept = display.settings.tactics[0]
    check kept.name == "Narrow" and kept.places[number] == narrowPlace
    check kept.style != usualStyle
    check club.toLineup.toPreset("Narrow") == kept

  test "give their names to the button for the formation while everybody is at his place":
    let (display, _) = visit(
      @[presetsTarget, firstPickTarget, styleTarget] & @moveHim & @[doneTarget],
      presets = @[preset("Mine", christmasTree)])
    check display.formations == ["4-4-2 Formation", "Mine", "Mine", "Custom Formation"]

  test "are known again when the page is opened, until another formation is chosen":
    let (display, _) = visit([formationTarget, undoTarget, doneTarget],
                             presets = @[preset("Mine", formationWith442)])
    check display.formations == ["Mine", "3-1-3-3 Formation", "Mine"]

  test "offer the name of the one that was used last":
    let (display, _) = visit(
      @[presetsTarget, firstPickTarget] & @moveHim & @savePreset & @[yesTarget, doneTarget,
        doneTarget], ["Mine"], @[preset("Mine", christmasTree)])
    check display.offered == ["Mine"]
    check display.settings.tactics.mapIt(it.places[number]) == [narrowPlace]

  test "are only deleted if the player is sure":
    for (answer, left) in [(noTarget, 1), (yesTarget, 0)]:
      let (display, _) = visit(
        [presetsTarget, firstRowButtonTarget, answer, doneTarget, doneTarget],
        presets = @[preset("Mine", christmasTree)])
      check display.settings.tactics.len == left

  test "tell their formation and style in the list":
    let (display, _) = visit([presetsTarget, doneTarget, doneTarget],
                             presets = @[preset("Mine", christmasTree, longBallStyle)])
    check "4-1-3-1-1, Long Ball Style" in display.seen[1].texts

  test "are only there where they are offered":
    let (display, _) = visit([doneTarget], presets = @[preset("Mine", formationWith442)],
                             offersPresets = false)
    check display.seen[0].targets.allIt(it.number != presetsTarget)
    check display.formations == ["4-4-2 Formation"]

suite "the numbers of a formation":
  func describe(places: openArray[int]): string =
    ## Of ten players at these places, and the goalkeeper.
    var all = default(array[1 .. shirtCount, int])
    for i, place in places: all[i + 2] = place
    all.countLines.join("-")

  test "are those in its name":
    for formation in allFormations:
      let name = formation.name
      if name in {formationWith532 .. formationWith442, formationWith433, attackingWith424}:
        check ($name).startsWith(formation.places.countLines.join("-") & " ")

  test "tell wingers from attackers only if somebody plays between them":
    const (defense, midfield) = ([10, 6, 9, 7], [19, 17])
    check describe(@defense & @midfield & @[25, 23, 21, 28]) == "4-2-3-1"
    check describe(@defense & @midfield & @[18, 25, 21, 28]) == "4-3-3"
    check describe(@defense & @midfield & @[18, 24, 22, 28]) == "4-3-2-1"

  test "count those at the sides in front of four defenders as midfielders":
    check describe([10, 6, 9, 7, 15, 11, 19, 17, 29, 27]) == "4-2-2-2"
    check describe([9, 3, 7, 15, 11, 18, 19, 17, 29, 27]) == "5-3-2"

suite "the presets of the tactics during a match":
  proc inMatch(world: World): Lineup =
    ## The first eleven play, and one more sits on the bench.
    result = world.game.clubs[world.ownTeam].toLineup
    let club = result.club
    let bench = toSeq(club.squadPlayers).filterIt(club.findShirt(it).isNone)
    result.club.shirts[lineupSize + 1].wearer = some(bench[^1])
    var appearances = default(array[1 .. shirtCount, Appearance])
    for shirt in 1 .. lineupSize: appearances[shirt].status = playing
    result.appearances = some(appearances)

  func exchange(lineup: var Lineup; coming, leaving: int) =
    lineup.appearances.get[coming].status = cameOn
    lineup.appearances.get[leaving].status = replaced
    lineup.club.swapPlaces(coming, leaving)

  test "are kept for the first eleven, though somebody else has come on":
    var lineup = newTacticsWorld().inMatch
    let before = lineup.toPreset("Mine")
    lineup.exchange(lineupSize + 1, number)
    check lineup.toPreset("Mine") == before
    check lineup.isPlacedAs(before)

  test "give the places to those who play":
    let world = newTacticsWorld()
    var lineup = world.inMatch
    lineup.exchange(lineupSize + 1, number)
    let mine = preset("Mine", christmasTree)
    lineup.usePreset(mine, world.game.players)
    check lineup.club.shirts[lineupSize + 1].place == mine.places[number]
    check lineup.isPlacedAs(mine) and lineup.club.currentStyle == mine.style
