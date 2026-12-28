## A match of the port while it is played: the page about it, and what the world knows about those
## who play.
##
## The match has the game of the world for itself. Whatever looks at the world or changes it, such
## as the pages, gets the game back for as long as that takes.

import std/options
import ../mode/match_show
import ../sim/[availability, contests, habits, injuring, profiles]
import ../ui/comments
import ../world/[guests, match_in_progress, player_facts, worlds]

type OwnStage* = ref object of Stage
  world: World
  show: MatchShow

func newStage*(world: World; show: MatchShow): OwnStage = OwnStage(world: world, show: show)

template share(stage: OwnStage; contest: var Contest; work: untyped) =
  ## Do something with the match as it stands now, and go on as that has left it. If the player
  ## leaves meanwhile, the world keeps its game.
  stage.world.takeBack(contest)
  work
  stage.world.lend(contest)

# What is shown:

proc reportBetweenMatches(stage: OwnStage; contest: var Contest; event: Event) =
  ## The same with the luck of the match, and others can be played while something is said.
  if event.isByNobody: return
  var luck = contest.random
  stage.show.beginReport(event)
  let taker = contest.nameTaker(event)
  stage.share(contest): stage.show.say(contest.match, taker, luck)
  let comment = contest.commentOn(event, luck)
  stage.share(contest): stage.show.say(contest.match, comment, luck)
  stage.show.endReport(event)
  contest.random = luck

method report*(stage: OwnStage; contest: var Contest; event: Event) =
  var luck = contest.random # the comments have their own, so that the match stays as it is
  if stage.show.changesMatch: stage.reportBetweenMatches(contest, event)
  else: stage.show.report(contest, event, luck)

method beginPart*(stage: OwnStage; contest: var Contest) =
  stage.share(contest): stage.show.beginPart(contest)

method beginPlay*(stage: OwnStage; contest: var Contest) = stage.show.beginPlay(contest.match)

method beginPassage*(stage: OwnStage; contest: var Contest; isSetPiece: bool) =
  stage.show.beginPassage(isSetPiece)

method notePressure*(stage: OwnStage; contest: var Contest; side: MatchSide) =
  stage.show.notePressure(contest.match, side)

method beginMinute*(stage: OwnStage; contest: var Contest) = stage.show.beginMinute(contest.match)

method noteIncident*(stage: OwnStage; contest: var Contest) =
  stage.share(contest): stage.show.noteIncident

method wait*(stage: OwnStage; contest: var Contest; passage: int) =
  stage.share(contest): stage.show.wait(contest.match, passage)

method takeBreak*(stage: OwnStage; contest: var Contest) =
  stage.share(contest): stage.show.takeBreak(contest.match)

method askForChange*(stage: OwnStage; contest: var Contest; side: MatchSide) =
  stage.share(contest): stage.show.askForChange(side)

method askForPenaltyTakers*(stage: OwnStage; contest: var Contest; side: MatchSide) =
  stage.share(contest): stage.show.askForPenaltyTakers(contest.match, side)

method beginShootout*(stage: OwnStage; contest: var Contest) =
  stage.share(contest): stage.show.beginShootout

# What the world knows:

method isWithCountry*(stage: OwnStage; contest: Contest; player: PlayerId): bool =
  stage.world.isAwayWithCountry(contest.game, player)

method findCupBar*(stage: OwnStage; contest: Contest; side: MatchSide;
                   player: PlayerId): Option[Notice] =
  stage.world.findCupBar(contest.game, player, contest.team(side).club.get,
                         contest.match.competition.get)

method notePlace*(stage: OwnStage; contest: var Contest; player: PlayerId; place: int) =
  var habits = Habits(places: contest.game.players[player].lastPlaces)
  habits.notePlace(place)
  contest.game.players[player].lastPlaces = habits.places
  if not stage.world.isGuest(player): stage.world.playerAnnals[player].habits.places = habits.places

method injure*(stage: OwnStage; contest: var Contest; player: PlayerId; isHead: bool) =
  ## Chance can make him change places with anybody in the world, who is looked for there.
  let world = stage.world
  swap(world.game, contest.game)
  let others = Others(count: world.playerAnnals.len,
                      look: proc (id: PlayerId): Profile = world.game.profile(id))
  var injured = world.game.players[player]
  let accident = Accident(area: if isHead: upperHalf else: lowerHalf, isInMatch: true)
  let exchange = world.game.injure(player, injured, accident, others, contest.random)
  world.game.players[player] = injured
  if exchange.isSome: world.game.players[exchange.get.player].ability = exchange.get.ability
  swap(world.game, contest.game)
