## What clubs have done, from the port's world against the original's memory. The port's
## pages show both: only what they are told is compared. `tclubinfo` and `tclubrecords` compare the
## pages and rules with the original's.

import std/[options, os]
import host/[club_info_bridge, computer, disk, page_display]
import mode/club_info
import offices/[doors, own_club_archive]
import original_saves/[addresses, original_memory]
import ui/ground_photos
import offices as office_pairs
import fixture_walks, pairs, states, suites
import world/worlds except Player
from player import controlNumbers, doneControl, perform

const
  months = ["1997-08", "1998-05", "1998-08"]
  teams = [ClubId(592), ClubId(607), ClubId(720), ClubId(1159), ClubId(120)]
  step = 9 ## for not looking at all clubs
  seasonsBegunAt = 0xA44978'u32.listed
  currentPhoto = 0x97F400'u32.listed
  noPhoto = "none"
  arsenal = ClubId(592)

  choices = 10 .. 89

type Archives = tuple[hosted, own: ClubArchive]

proc findPhoto(computer: Computer; files: seq[string]): string =
  ## The first photo that there is.
  for file in files:
    if computer.disk.findPath(file).isSome: return file
  noPhoto

proc newArchives(offices: Offices): Archives =
  let screen = offices.screen
  let doors = newDoors()
  doors.showPhoto = proc (files: seq[string]) =
    let file = screen.findPhoto(files)
    if file != noPhoto: screen.memory.writeBytes(currentPhoto, file & "\0")
  (offices.hosted.newClubArchive, offices.world.newClubArchive(screen.newHostDisplay, doors))

proc lookAround(offices: Offices; archives: Archives; club: ClubId; where: string) =
  ## Press every button of every topic.
  let (first, second) = (offices.hosted.newHostDisplay, offices.screen.newHostDisplay)
  var answer = offices.doBoth(where,
    hosted = proc () = first.showClubInfo(archives.hosted, club, forgetsJuly = true),
    own = proc () = second.showClubInfo(archives.own, club, forgetsJuly = true))
  let pages = offices.pages
  while 0 notin pages.port.controlNumbers: # a record is told first
    answer = pages.press(doneControl, where & ", a record")
  for topic in [1, 2, 3, 4, 5, 0]:
    pages.press(topic, where & ", topic " & $topic)
    for number in pages.port.controlNumbers:
      if number in choices: pages.press(number, where & ", topic " & $topic & ", " & $number)
  if pages.press(doneControl, where & ", done").isNone:
    raise newException(Mismatch, where & ": the pages go on")

proc findOtherPhoto(offices: Offices; archives: Archives; club: ClubId): string =
  ## The original chooses a photo by looking at its files.
  let memory = offices.hosted.memory
  memory.writeBytes(currentPhoto, noPhoto & "\0")
  offices.pages.original.perform(proc () = archives.hosted.choosePhoto(club))
  let own = offices.hosted.findPhoto(@(offices.world.game.clubs[club].groundPhotos))
  let chosen = memory.readText(currentPhoto)
  if chosen != own: $club & ": " & chosen & ", not " & own else: ""

proc noteBest(offices: Offices; archives: Archives; club: ClubId): int =
  ## Look at the records of a club in both, and return how many pages told of them.
  var answer = offices.doBoth("the records of " & $club,
                              hosted = proc () = archives.hosted.noteBest(club),
                              own = proc () = archives.own.noteBest(club))
  result = 0
  while answer.isNone:
    inc result
    answer = offices.pages.press(doneControl, "record " & $result & " of " & $club)

proc letLeadLater(memory: OriginalMemory) =
  ## Let a person lead Arsenal when there have been some seasons, or nobody hears of records.
  memory.write(seasonsBegunAt, 5'u8)
  memory.employ("Arsenal")

suite "the archive of clubs in a world":
  test "shows what the original shows":
    for month in months:
      let offices = newOffices(seasonFolder / month)
      let archives = offices.newArchives
      for club in teams: offices.lookAround(archives, club, month & ", " & $club)
      check offices.findDifference == ""
      offices.close
  test "keeps what is the best ever, and tells who leads the club":
    for (month, tells) in {"1997-08": false, "1998-05": true, "1998-08": false}:
      let offices = newOffices(seasonFolder / month, letLeadLater)
      let archives = offices.newArchives
      for number in countup(0, offices.world.game.clubs.len - 1, step):
        check offices.noteBest(archives, ClubId(number)) == 0
      check (month, offices.noteBest(archives, arsenal) > 0) == (month, tells)
      check offices.findDifference == ""
      offices.close
  test "knows the photo of each ground":
    let offices = newOffices(mainMenu.makePath)
    let archives = offices.newArchives
    for club in offices.world.game.clubs.ids:
      check offices.findOtherPhoto(archives, club) == ""
    offices.close
