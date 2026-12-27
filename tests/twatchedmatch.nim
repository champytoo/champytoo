## Whole matches that somebody watches, against the original's: the same page all the time, and in
## the end the same memory. Watching does not change how a match goes.

import std/[hashes, options, os]
import host/[clock, computer, fixes, graphics_card, guest_memory, input, layout, live_game,
             live_match, original, processor]
import sim/[clubs, matches]
import ui/[match_report, tactics]
import match_days, pairs, player, states, suites

const
  mostSteps = 200
  speedStep = 5 ## when somebody presses the space bar, which lets the match go faster
  firstSubstitute = 13
  readTimeAt = 0x1E404'u32
  leaveAloneAt = 0xA44966'u32.listed ## or pages without a manager close by themselves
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

proc goOn(pair: Pair; step: int) =
  ## Leave a page, or let the match go on.
  if pair.original.has(doneControl): pair.press(doneControl, "page " & $step)
  else:
    pair.act("step " & $step, proc (player: Player) =
      if step == speedStep: player.computer.input.pressKey(uint16(' '))
      player.wait)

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

proc prepare(player: Player; day, match: int; rule: Option[AfterDraw]) =
  ## Get ready for a match of some day that is watched, with this rule for a draw if there is one.
  let memory = player.computer.memory
  if rule.isSome: memory.setRule(day, match, rule.get)
  memory.setWatched(day, match)
  memory.write(dayAt, uint8(day))
  memory.write(leaveAloneAt, 1'u8)
  player.computer.clock.setStep(matchStep)

proc prepare(pair: Pair; day, match: int; rule: Option[AfterDraw]): array[2, Film] =
  for i, player in [pair.original, pair.port]:
    player.prepare(day, match, rule)
    result[i] = player.film

proc watch(pair: Pair; match: int; where: string) =
  ## See a match to its end, and leave every page at once.
  var hasEnded = pair.begin(playMatchAt, {eax: match}, where).isSome
  var step = 0
  while not hasEnded:
    inc step
    let now = where & ", step " & $step
    hasEnded = if pair.original.has(doneControl): pair.press(doneControl, now).isSome
               else: pair.act(now, proc (player: Player) = player.wait).isSome

proc playAlone(month: string; day, match: int; rule: Option[AfterDraw]; kept: set[Bug];
               isWatched: bool): string =
  ## Play a match in the port only, and return how it went, but for whether it was watched.
  let player = restoreFrom(seasonFolder / month, OriginalOptions(keptBugs: kept))
  player.stopTime
  if isWatched: player.prepare(day, match, rule)
  let note = new Note
  player.perform(proc () = note[] = player.computer.playMatch(day, match, rule))
  while note.what == "": player.goOn
  player.original.close
  result = note.result
  result[isShownAt] = '\0'

suite "a match that somebody watches":
  test "goes as in the original, with a stop, a change of speed, an injury and all breaks":
    let pair = newPair(matchDay)
    pair.clearUnknowns
    pair.act("the kick-off", proc (player: Player) = player.kickOff)
    pair.lookAround
    pair.replaceCaptain
    for step in 1 .. mostSteps:
      pair.goOn(step)
      if pair.original.controlNumbers == mainMenuControls: break
    check pair.original.controlNumbers == mainMenuControls
    pair.compareEverything(scratch = timesOfDay)

  test "is said and shown the same all the time, in league and cup":
    for (month, day, match, rule) in watched:
      var pair = newPair(seasonFolder / month)
      pair.ignoresAnswers = true
      pair.clearUnknowns
      let films = pair.prepare(day, match, rule)
      pair.watch(match, month & ", match " & $match)
      check films[0].pages == films[1].pages
      pair.compareEverything(scratch = timesOfDay)

  test "goes the same way when nobody watches, unless that is to stay as it was":
    for (month, day, match, rule) in watched[0 .. 1]:
      let unseen = playAlone(month, day, match, rule, pageBugs - {watchedMatchesDiffer}, false)
      let seen = playAlone(month, day, match, rule, pageBugs - {watchedMatchesDiffer}, true)
      let before = playAlone(month, day, match, rule, pageBugs, true)
      check unseen.hash == seen.hash and unseen.hash != before.hash

  test "begins again if the game was saved during it":
    let path = newFolder() / "during"
    let player = restore(matchDay)
    player.kickOff
    while player.minute < 20: player.goOn
    player.save(path)
    let other = restoreFrom(path)
    other.computer.clock.setStep(matchStep)
    other.wait
    check other.minute == 1
    for step in 1 .. mostSteps:
      other.goOn
      if other.controlNumbers == mainMenuControls: break
    check other.controlNumbers == mainMenuControls
