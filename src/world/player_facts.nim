## What a world knows about a player besides his record: who wants him, whether he can play, what he
## is worth and what he did for one of his clubs.

import std/[options, sequtils, strutils]
import ../sim/[availability, bans, complaints, games, market, permits, shortlists, squads,
    teams, worth]
import ../ui/report_texts
import bookkeeping, guests, worlds

func nameAll(game: Game; clubs: seq[ClubId]): string =
  clubs.mapIt(game.clubs[it].englishShortName).join("/")

func readPlayer*(world: World; id: PlayerId): Player =
  ## Also if he is made up.
  if world.isGuest(id): world.findGuest(id).player else: world.game.players[id]

func isAwayWithCountry*(world: World; game: Game; id: PlayerId): bool =
  ## Is he with his national team now? The game is that of the world, or of a match that has it.
  if world.isGuest(id): return false
  template player: untyped = game.players[id]
  let under21 = if player.callUp == inUnder21Team: game.findUnder21(player.nation.get)
                else: none(ClubId)
  game.isAwayWithCountry(id, under21, world.fixturesOn)

func findCupBar*(world: World; game: Game; id: PlayerId; team: ClubId;
                 competition: CompetitionId): Option[Notice] =
  ## Why a player of a team is not allowed in a competition.
  if world.isGuest(id): return
  let club = game.players[id].club
  game.findCupBar(
    id, team, competition, world.playerAnnals[id].eligibilities[int(competition)],
    isOwnClubEntered = club.isSome and club.get in world.campaigns[competition].entrants)

func isSuspended*(world: World; id: PlayerId; competition: CompetitionId): bool =
  ## Is he banned from the next match in it? Whoever is made up has the bans of his model.
  world.game.banIn(world.readPlayer(id), some(competition)) == bannedNow

func readNews*(world: World; team: ClubId; id: PlayerId; nextMatch: Option[Fixture]): PlayerNews =
  ## What is going on around a player of a team.
  result.isAwayWithCountry = world.isAwayWithCountry(world.game, id)
  if nextMatch.isSome:
    let competition = nextMatch.get.competition
    result.cupBar = world.findCupBar(world.game, id, team, competition)
    result.isSuspended = world.isSuspended(id, competition)
  result.hasBid = world.deals.listBidders(id).len > 0
  result.isWanted = world.game.listSuitors(id).len > 0

func findComplaint*(world: World; id: PlayerId; overflowsDemands: bool): Option[Complaint] =
  ## What he complains about. The question can make him unhappier. Those who are made up never do.
  ## For `overflowsDemands` see `wages`.
  if world.isGuest(id): return
  world.withMarket(market):
    if overflowsDemands: market.kept.incl overflowingDemands
    result = market.findComplaint(id, world.random)

func findGrief(world: World; id: PlayerId; overflowsDemands: bool): Option[Complaint] =
  ## The same, with what he does not say.
  if world.isGuest(id): return
  world.withMarket(market):
    if overflowsDemands: market.kept.incl overflowingDemands
    result = market.findGrief(id, world.random)

func estimateValue*(world: World; id: PlayerId): float =
  ## What a player is worth, in pounds.
  let count = world.game.players.len
  if world.isGuest(id): world.game.seat(world.findGuest(id))
  world.withMarket(market):
    result = market.estimateWorth(id, asked, none(ClubId), world.random)
  world.game.players.items.setLen(count)

func readTransferNews*(world: World; id: PlayerId; overflowsDemands: bool): TransferNews =
  ## Who wants a player, and whether he wants to stay.
  result = TransferNews(value: world.estimateValue(id),
                        bidders: world.game.nameAll(world.deals.listBidders(id)),
                        suitors: world.game.nameAll(world.game.listSuitors(id)))
  let complaint = world.findGrief(id, overflowsDemands)
  if complaint.isSome:
    result.complaint = world.game.players[id].summarizeComplaint(complaint.get)

func readCareer*(world: World; id: PlayerId): Career =
  ## What a player did in each season, with this one so far.
  if world.isGuest(id): result.noteSeason(world.game, world.findGuest(id).player)
  else: result = world.careerNow(id)

func readMember*(world: World; team: ClubId; id: PlayerId; topic: SquadTopic): SquadMember =
  ## A player as a member of a team. While he is lent out, his season is what he did for his club,
  ## and not for the one where he plays now.
  result = SquadMember(id: id, player: world.readPlayer(id))
  if topic == estimatedValue: result.value = world.estimateValue(id)
  if world.game.isLentOut(team, result.player):
    result.player.season = world.readCareer(id).sumSeason(world.game.season,
                                                          [result.player.club.get])
