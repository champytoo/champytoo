## Whole matches that somebody watches, against the original's: the same page all the time, and in
## the end the same memory. Watching does not change how a match goes.

import std/[hashes, options, os, times]
import host/[clock, computer, graphics_card, input, original, processor]
import original_saves/[addresses, game_reader, match_reader, original_memory]
import sim/[bugs, clubs, matches, rounds]
import ui/[match_report, tactics]
import match_days, pairs, player, states, suites

const
  fullTime = 90
  speedStep = 5 ## when somebody presses the space bar, which lets the match go faster
  fastSteps = 10 ## for which it does so at least
  firstSubstitute = 13
  readTimeAt = 0x1E404'u32
  isShownAt = 0x22
  otherCode = 0x10000'u32.listed .. 0x5422B'u32.listed
  beforeComment = 0x5DC6A'u32.listed
  watched = [("1997-08", 9, 4, none(AfterDraw)), ("1997-11", 4, 0, some(penaltyShootout)),
             ("1997-11", 4, 1, some(suddenDeath)), ("1998-05", 13, 0, none(AfterDraw))]

type Film = ref object
  ## Every page of a match, noted when its own code, not that of other pages, looks at the time.
  last: string
  pages: seq[Hash]

proc film(player: Player): Film =
  let film = Film()
  player.computer.onReaching(readTimeAt, proc (computer: Computer) =
    let caller = computer.memory.read(computer.processor[esp], Address)
    if caller in otherCode or caller == beforeComment: return
    if not equalMem(computer.memory.place(pageAt, sizeof(Picture)), film.last.cstring,
                    film.last.len) or film.last == "":
      film.last = computer.memory.readBytes(pageAt, sizeof(Picture))
      film.pages.add film.last.hash)
  film

proc goOn(pair: Pair; step: int): bool =
  ## Leave a page, or let the match go on. Returns whether it is over.
  if pair.original.has(doneControl): pair.press(doneControl, "page " & $step).isSome
  else:
    pair.act("step " & $step, proc (player: Player) =
      if step == speedStep: player.computer.input.pressKey(uint16(' '))
      player.wait).isSome

proc lookAround(pair: Pair) =
  ## Look at everything about the match so far, and at the tactics of the other team.
  for view in [homePlayersView, incidentsView, statisticsView, awayPlayersView]:
    pair.press(ord(view), $view)
  pair.press(tacticsTargets[awaySide], "their tactics")
  pair.press(doneControl, "back from their tactics")

proc replaceCaptain(pair: Pair) =
  ## Bring on a substitute for the captain, so that somebody else has to become it.
  let memory = pair.original.computer.memory
  let captain = memory.readClub(memory.readMatch.teams[homeSide].club.get).captain
  pair.press(tacticsTargets[homeSide], "our tactics")
  pair.act("the substitution", proc (player: Player) =
    player.drag(shirtTarget + captain - 1, shirtTarget + firstSubstitute - 1))
  for (control, where) in [(doneControl, "enough changed"), (yesControl, "yes, change him"),
                           (doneControl, "the new captain")]:
    pair.press(control, where)

proc goOn(player: Player) =
  if player.has(doneControl): player.press(doneControl) else: player.wait

proc minute(player: Player): int = player.computer.memory.readMatch.minute

proc timePlayed(player: Player): Duration = player.computer.clock.date - dateTime(1998, mJan, 1)

proc prepare(player: Player; day, match: int; rule: Option[AfterDraw]) =
  ## Get ready for a match of some day that is watched, with this rule for a draw if there is one.
  let memory = player.computer.memory
  if rule.isSome: memory.setRule(day, match, rule.get)
  memory.setWatched(day, match)
  memory.write(dayAt, uint8(day))
  memory.write(leaveAloneAt, 1'u8)
  player.computer.clock.setStep(matchStep)

proc prepare(pair: Pair; day, match: int; rule: Option[AfterDraw]): array[2, Film] =
  result = default(array[2, Film])
  for i, player in [pair.original, pair.port]:
    player.prepare(day, match, rule)
    result[i] = player.film

proc playAlone(month: string; day, match: int; rule: Option[AfterDraw]; kept: set[Bug];
               isWatched: bool): string =
  ## Play a match in the port only, and return how it went, but for whether it was watched.
  let player = restoreFrom(seasonFolder / month, OriginalOptions(keptBugs: kept))
  player.stopTime
  if isWatched: player.prepare(day, match, rule)
  let note = new Note
  player.perform(proc () = note[] = player.computer.playMatch(day, match, rule))
  while note.what == "": player.goOn
  player.close
  result = note.result
  result[isShownAt] = '\0'

proc reopen(player: Player): Player =
  ## The game of somebody who has closed it, and goes on with it.
  let path = newFolder() / "closed"
  player.save(path)
  restoreFrom(path)

proc checkGoesOn(player: Player) =
  ## The page has to be the same if the game is closed and goes on.
  let other = player.reopen
  other.wait
  check other.pictureChecksum == player.pictureChecksum
  other.close

suite "a match that somebody watches":
  test "goes as in the original, with a stop, a change of speed, an injury and all breaks":
    var pair = newPair(matchDay)
    pair.ignoresAnswers = true
    pair.goToFirstDay
    let match = pair.original.computer.memory.findArsenalsMatch
    pair.begin(playMatchAt, {eax: match.place}, "the choice of the team")
    pair.act("the kick-off", proc (player: Player) = player.kickOff)
    pair.lookAround
    pair.replaceCaptain
    var step = 1
    var fast: array[2, Duration]
    while not pair.goOn(step):
      for i, player in [pair.original, pair.port]:
        if step == speedStep: fast[i] -= player.timePlayed
        elif step == speedStep + fastSteps: fast[i] += player.timePlayed
      inc step
    check abs((fast[1] - fast[0]).inMilliseconds) < fast[0].inMilliseconds div 20
    pair.compareEverything(scratch = timesOfDay)

  test "is said and shown the same all the time, in league and cup":
    for (month, day, match, rule) in watched:
      var pair = newPair(seasonFolder / month)
      pair.ignoresAnswers = true
      pair.clearUnknowns
      let films = pair.prepare(day, match, rule)
      let where = month & ", match " & $match
      if pair.begin(playMatchAt, {eax: match}, where).isNone: pair.watchToEnd(where)
      check films[0].pages == films[1].pages
      pair.compareEverything(scratch = timesOfDay)

  test "goes the same way when nobody watches, unless that is to stay as it was":
    for (month, day, match, rule) in watched[0 .. 1]:
      let unseen = playAlone(month, day, match, rule, pageBugs - {watchedMatchesDiffer}, false)
      let seen = playAlone(month, day, match, rule, pageBugs - {watchedMatchesDiffer}, true)
      let before = playAlone(month, day, match, rule, pageBugs, true)
      check unseen.hash == seen.hash and unseen.hash != before.hash

  test "goes on where it was, or at the kick-off, after the game was closed":
    let player = restore(mainMenu)
    player.goToTeam
    player.drag(firstShirtControl, firstSubstitute)
    player.checkGoesOn
    player.kickOff
    while player.minute < 20: player.goOn
    let during = player.reopen
    during.computer.clock.setStep(matchStep)
    during.wait
    check during.minute == 1
    during.close
    while player.minute < fullTime or not player.has(doneControl): player.goOn
    player.checkGoesOn
    while player.controlNumbers != mainMenuControls: player.goOn
    player.close
