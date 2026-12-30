## Days of a world that nobody plays in, done just as the original does them, with its mistakes.

import std/[algorithm, options, strformat, tables]
import io/club_layouts
import original_saves/[competition_reader, history_reader, sentences]
import play/doors
import play/days/[everybody, football_year]
import play/matches/match_host
import play/teams/team_pages
import sim/[bugs, name_book]
import sim/managers/manager_tables
import ui/display
import world/creation
import sim/matches/contests except Player
import world/worlds except Player

# --- Little room ---
# What the original has too little room for, so that ChampyToo knows better.

proc squeeze*(world: World) =
  ## Forget what the original cannot keep, before a world is compared with one of the original.
  for club in world.game.clubs.items.mitems: club.matchesToProve = wrapByte(club.matchesToProve)
  for annals in world.playerAnnals.items.mitems:
    annals.career.setLen(min(annals.career.len, mostSeasons))
  for notes in world.managerNotes.items.mitems: notes.setLen(min(notes.len, mostNotes))
  for campaign in world.campaigns.items.mitems:
    campaign.finals.setLen(min(campaign.finals.len, mostFinals))

# --- Lone days ---
# Days of a world that nobody plays in, done just as the original does them, with its mistakes.

const
  comparedAfter* = talksGoOn ## the step of a day after which all of it can be compared

func nameOf*(date: Date): string = &"{date.year}-{date.month:02}-{date.day:02}"

proc newFaithfulYear*(world: World; display: Display; doors: Doors): WorldYear =
  ## A year in which ChampyToo makes all mistakes that the original makes.
  doors.enterHallOfFame = proc (people: seq[BestManager]) = discard # nobody plays
  let host = world.newTeamPages(display, doors, allBugs).newMatchHost
  newPeople(world, display, allBugs).newWorldYear(doors, host)

proc shareNumbers(world: World) =
  ## A name that people of several countries have is in the book for each of them. Which of these a
  ## record refers to makes no difference, and the original takes any.
  var first: Table[(NameHolder, string), int]
  var numbers: seq[int]
  for number, name in world.names.names:
    numbers.add first.mgetOrPut((name.holder, name.text.toCapitals), number)
  world.renumberNames(numbers)

proc sortGuests(world: World) =
  ## The original does not know which team was filled up first.
  world.filledTeams.sort(proc (one, other: ClubId): int = cmp(int(one), int(other)))
  proc byNumber(one, other: Guest): int = cmp(int(one.id), int(other.id))
  world.guests.sort(byNumber)
  world.formerGuests.sort(byNumber)

proc putInOrder*(world: World) =
  ## Leave out what may be one way or another, before two worlds are compared, and what the original
  ## has too little room for.
  world.shareNumbers
  world.squeeze
  world.sortGuests

proc playDay*(year: WorldYear; world: World; compare: proc () {.gcsafe.} = nil) =
  ## Do all steps until the next day begins.
  let today = world.game.today
  while world.game.today == today:
    let step = year.nextStep.get
    try: year.perform(step)
    except UnfinishedStep: discard # menus and saves
    if step == comparedAfter and compare != nil: compare()
    year.goOn(step)
