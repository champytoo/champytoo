## What is said about a match while somebody watches it: the comment that fits an event.

import std/[options, sequtils]
import ../sim/matches/contests
import comment_numbers, names

type
  Comment* = object
    number*: int ## of the lines to choose from
    side*: Option[MatchSide] ## in whose colors it is
    names*: seq[string] ## to put into the line, one after the other
    isSingle*: bool ## only a line that is a single piece will do

const
  goalAgain = 4
  setPieceGivenFirst = 100
  setPieceDeniedFirst = 200
  setPieceTaken = 300
  disallowed = 650
  penaltyAgain = 651
  cardFirst = 1000
  yellowComments* = 1001 .. 1002
  redComments* = 1003 .. 1005
  injuryFirst = 1100
  halfTime = 1300
  fullTime = 1400
  normalTime = 1500
  extraHalfTime = 1600
  shootoutStarts = 1700
  winByAwayGoals = 1800
  winShootout = 1900
  winSuddenDeath = 2000

func nameOf(contest: Contest; side: MatchSide; shirt: int): string =
  describeWearer(contest.clubOf(side), contest.game.players, shirt, contest.lastShirt)

func nameOf(contest: Contest; side: MatchSide): string = contest.clubOf(side).shortName

func listPlayers(contest: Contest; side: MatchSide; shirts: seq[int]): string =
  ## Several players with the numbers of their shirts.
  shirts.mapIt($it & " " & contest.nameOf(side, it)).joinNames

func isFromFreeKick(event: Event): bool =
  event.kind == ballPlayed and event.restart in {freeKick, freeKickNearGoal, cornerKick}

func nameTaker*(contest: Contest; event: Event): Option[Comment] =
  ## Before a free kick or a corner is described it is said who takes it.
  if not event.isFromFreeKick: return
  some(Comment(number: setPieceTaken + ord(event.restart) - ord(freeKick), side: some(event.side),
               names: @[contest.wearerOf(event.side, event.shirt).fullName]))

func commentOnBall(contest: Contest; event: Event; random: var Random): Option[Comment] =
  let number = event.numberOfBall(random)
  if number.isSome:
    some(Comment(number: number.get, side: some(event.side),
                 names: @[contest.nameOf(event.side, event.shirt)],
                 isSingle: event.isFromFreeKick and event.delivery != shot))
  else: none(Comment)

func commentOnShot(contest: Contest; event: Event): Option[Comment] =
  let number = event.numberOfShot
  if number.isNone: return
  let name = if number.get == penaltyShot: contest.wearerOf(event.side, event.shirt).fullName
             else: contest.nameOf(event.side, event.shirt)
  let names = if number.get in [isThrough, shoots]: @[name, contest.nameOf(event.side.other,
                                                                          event.other)]
              else: @[name]
  some(Comment(number: number.get, side: some(event.side), names: names))

func commentOnFoul(contest: Contest; event: Event; random: var Random): Option[Comment] =
  let number = event.numberOfFoul(random)
  if number.isNone: return
  var names = @[contest.nameOf(event.side, event.shirt)]
  if event.other != 0: names.add contest.nameOf(event.side.other, event.other)
  some(Comment(number: number.get, side: some(event.side), names: names))

func commentOn*(contest: Contest; event: Event; random: var Random): Option[Comment] =
  ## What there is to say about an event. Chance decides between some that fit.
  let side = event.side
  func say(number: int; names: varargs[string]): Option[Comment] =
    some(Comment(number: number, side: some(side), names: @names))
  func announce(number: int): Option[Comment] = some(Comment(number: number))
  template name: string = contest.nameOf(side, event.shirt)
  template team: string = contest.nameOf(side)
  case event.kind
  of kickOffEvent:
    say(if event.given == kickOffAfterGoal: goalAgain else: ord(contest.match.period), team)
  of setPieceGiven: say(setPieceGivenFirst + ord(event.given) - ord(freeKick), team)
  of setPieceDenied: say(setPieceDeniedFirst + ord(event.given) - ord(freeKick), team)
  of ballPlayed: contest.commentOnBall(event, random)
  of ballStopped:
    let number = event.numberOfStop(isKeeper = contest.isInGoal(side, event.shirt))
    if number.isSome: say(number.get, name) else: none(Comment)
  of shotTaken: contest.commentOnShot(event)
  of ownGoalNear: say(event.numberOfOwnGoal, name, contest.nameOf(side, event.other))
  of goalScored: say(event.numberOfGoal(random), team, contest.nameOf(side.other, event.shirt))
  of goalDisallowed: say(if event.restart in penalties: penaltyAgain else: disallowed)
  of shotMissed: say(event.numberOfMiss(random), contest.nameOf(side.other, event.shirt))
  of shotSaved: say(event.numberOfSave(random), name)
  of foulCommitted: contest.commentOnFoul(event, random)
  of cardShown: say(cardFirst + ord(event.card), name)
  of playerInjured: say(injuryFirst + ord(event.gravity), name)
  of teamChanged:
    say(event.numberOfChange, team, contest.listPlayers(side, event.coming),
        contest.listPlayers(side, event.leaving))
  of halfEnded: announce(halfTime)
  of matchEnded: announce(fullTime)
  of normalTimeEnded: announce(normalTime)
  of extraHalfEnded: announce(extraHalfTime)
  of shootoutBegun: announce(shootoutStarts)
  of wonByAwayGoals: say(winByAwayGoals, team)
  of wonByPenalties: say(winShootout, team)
  of wonBySuddenDeath: say(winSuddenDeath, team)
