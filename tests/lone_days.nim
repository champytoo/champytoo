## Days of a world that nobody plays in, done just as the original does them, with its mistakes.

import std/[algorithm, options, strformat, tables]
import mode/football_year
import offices/[doors, own_backstage, own_match_day, own_people, own_year_office]
import original_saves/sentences
import sim/contests except Player
import sim/manager_tables
import sim/name_book
import ui/display
import world/creation
import world/worlds except Player
import little_room

const
  comparedAfter* = talksGoOn ## the step of a day after which all of it can be compared
  allMistakes* = {low(CreationMistake) .. high(CreationMistake)} ## of the original in a new game

func nameOf*(date: Date): string = &"{date.year}-{date.month:02}-{date.day:02}"

proc newOldOffice*(world: World; display: Display; doors: Doors): OwnYearOffice =
  ## Who does what a day brings.
  doors.enterHallOfFame = proc (people: seq[BestManager]) = discard # nobody plays
  let backstage = world.newBackstage(display, doors)
  backstage.mistakes = {low(OldMistake) .. high(OldMistake)}
  backstage.overflowsDemands = true
  let day = world.newMatchDay(display, backstage, doors, mistakes = backstage.mistakes,
                              callsLateCupTied = true)
  let people = newPeople(world, display, {low(YearMistake) .. high(YearMistake)})
  people.newYearOffice(doors, day)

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

proc playDay*(office: OwnYearOffice; world: World; compare: proc () {.gcsafe.}) =
  ## Do all steps until the next day begins.
  let today = world.game.today
  while world.game.today == today:
    let step = office.nextStep.get
    try: office.perform(step)
    except UnfinishedStep: discard # menus and saves
    if step == comparedAfter: compare()
    office.goOn(step)
