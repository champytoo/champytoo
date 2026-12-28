## What a match means for those who have not played: some of them forget how it was to be a part of
## the team, others have one match less to miss.

import std/options
import ../teams
import ../players/[bans, habits, settling]
import ../teams/squads
import contests, season_counts

const usualRating = 7 ## that of a substitute who stays on the bench

func shirtOf(contest: Contest; side: MatchSide; player: PlayerId): Option[int] =
  for shirt, worn in contest.clubOf(side).shirts:
    if worn.wearer == some(player): return some(int(shirt))
  none(int)

proc isFree(contest: var Contest; side: MatchSide; id: PlayerId): bool =
  ## Could the club have let him play?
  let competition {.cursor.} = contest.game.competitions[contest.match.competition.get]
  template player: untyped = contest.game.players[id]
  player.daysInjured == 0 and
    (contest.isFriendly or
     player.bans[competition.banKind].state(contest.game.today.get) != bannedNow) and
    not contest.game.isBorrowed(contest.team(side).club.get, player) and
    not contest.stage.isWithCountry(contest, id) and
    contest.stage.findCupBar(contest, side, id).isNone

func loseTouch(contest: var Contest; id: PlayerId; habits: var Habits; isOnBench: bool) =
  ## Somebody who has not played for his club gets a middling form, and settles less.
  template player: untyped = contest.game.players[id]
  let rating = if isOnBench: usualRating
               else: usualRating + contest.random.below(3) - contest.random.below(4)
  habits.noteRating(player, forClub, rating)
  player.loseTouch

proc sitOut*(contest: var Contest; side: MatchSide; id: PlayerId; habits: var Habits) =
  ## Let the match pass for somebody of a team, whether he played or not.
  let shirt = contest.shirtOf(side, id)
  let hasPlayed = shirt.isSome and contest.team(side).appearances[shirt.get].rating > 0
  if not hasPlayed and not contest.game.isNational(contest.team(side).club.get) and
      contest.isFree(side, id):
    contest.loseTouch(id, habits, isOnBench = shirt.isSome and shirt.get > lineupSize)
  if shirt.isSome and shirt.get <= contest.lastShirt or contest.isFriendly: return
  let kind = contest.game.competitions[contest.match.competition.get].banKind
  template ban: untyped = contest.game.players[id].bans[kind]
  if ban.state(contest.game.today.get) == bannedNow: ban.serve
