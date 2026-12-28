## The pages about a competition from the port's world against those from the original's memory.
## The port's pages show both: only what they are told is compared. `tcompetitioninfo` compares the
## pages with the original's.

import std/os
import host/[computer, original_competition_archive, original_competition_office, page_display]
import mode/[competition_info, competition_office, front_office]
import offices/[doors, own_competition_archive, own_competition_office, own_front_office]
import original_saves/[addresses, original_memory]
import sim/games except Player
import ui/page
import ui/competition_info as pages
import world/game_store
import offices as office_pairs
import pairs, states, suites
import world/worlds except Player
from player import controlNumbers, doneControl, newFolder, pictureChecksum

const
  openCompetitionsAt = 0xA4495E'u32.listed
  nextControl = 1
  mostPages = 20

type Archives = tuple[hosted, own: CompetitionArchive; doors: Doors]

proc newArchives(offices: Offices): Archives =
  ## Photos and pages that belong to others come from the second computer.
  let (screen, doors) = (offices.screen, newDoors())
  let display = screen.newHostDisplay
  let elsewhere = screen.newCompetitionOffice
  doors.showPhoto = proc (files: seq[string]) = elsewhere.choosePhoto(Photo(file: files[0]))
  let office = offices.world.newCompetitionOffice(display, doors)
  let front = offices.world.newFrontOffice(newGameStore(newFolder()), display, doors)
  front.writesWrongPlaces = true # as the original does from the 111th on
  let own = offices.world.newCompetitionArchive(display, doors, office, front)
  let hosted = offices.hosted.newCompetitionArchive
  for archive in [hosted, own]: archive.forgetsDutchDraw = true
  (hosted, own, doors)

proc turnPages(pages: Pair; where: string) =
  ## Look at each page of what is open, and leave it.
  for number in 1 .. mostPages:
    if nextControl notin pages.port.controlNumbers: break
    let before = pages.port.pictureChecksum
    pages.press(nextControl, where & ", after page " & $number)
    if pages.port.pictureChecksum == before: break
  pages.press(doneControl, where & ", the end")

proc readAbout(offices: Offices; archives: Archives; id: CompetitionId; where: string):
              set[CompetitionTopic] =
  ## Look at the page of a competition and at all that it leads to.
  let (first, second) = (offices.hosted.newHostDisplay, offices.screen.newHostDisplay)
  let pages = offices.pages
  offices.doBoth(where, hosted = proc () = archives.hosted.showCompetition(first, id),
                 own = proc () = archives.own.showCompetition(second, id))
  let topics = pages.port.controlNumbers
  result = {}
  for topic in CompetitionTopic:
    if ord(topic) notin topics: continue
    result.incl topic
    let what = where & ", " & $topic
    pages.press(ord(topic), what)
    check archives.doors.openCompetitions ==
      int(offices.hosted.memory.read(openCompetitionsAt, uint8))
    if topic == playerTables:
      for table in 0 .. 1:
        pages.press(table, what & ", " & $table)
        pages.turnPages(what & ", " & $table)
      pages.press(doneControl, what & ", the end")
    elif topic in {nextFixtures, lastResults, tables}: pages.press(doneControl, what & ", the end")
    else: pages.turnPages(what)
  discard pages.press(doneControl, where & ", the end")

suite "the competition archive of a world":
  test "says all there is to know about each":
    let offices = newOffices(seasonFolder / "1998-03")
    let archives = offices.newArchives
    var seen: set[CompetitionTopic]
    for id, competition in offices.world.game.competitions:
      seen = seen + offices.readAbout(archives, id, $id & " " & competition.name)
    check seen == {CompetitionTopic.low .. CompetitionTopic.high}
    check archives.doors.openCompetitions == 0
    check offices.findDifference == ""
    offices.close

  test "says it at other times, and with three countries":
    for path in [seasonFolder / "1997-08", seasonFolder / "1998-07",
                 {france, italy, spain}.seasonsFolder / "1998-05"]:
      if not fileExists(path): continue
      let offices = newOffices(path)
      let archives = offices.newArchives
      for name in [worldCup, europeanQualifiers, uefaCup, championsLeague, faCup, englishPremier]:
        discard offices.readAbout(archives, offices.world.game.famous[name], path & " " & $name)
      check offices.findDifference == ""
      offices.close

  test "shows photos on the day of a match too":
    let offices = newOffices(matchDay.makePath)
    let archives = offices.newArchives
    for name in [faCup, uefaCup]:
      discard offices.readAbout(archives, offices.world.game.famous[name], "match day, " & $name)
    check offices.findDifference == ""
    offices.close
