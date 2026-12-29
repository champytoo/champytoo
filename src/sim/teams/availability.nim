## What keeps a player from the next match, or may take him from his club.

import ../[games, teams]
import squads

# --- Foreigners ---
# Which players count as foreigners, for competitions that limit them.

func isOneOf(game: Game; nation: Option[ClubId]; nations: openArray[SpecialNation]): bool =
  for special in nations:
    if nation == game.specialNations[special]: return true
  false

func isForeigner*(game: Game; player: Player; team: ClubId): bool =
  ## Does the player count as a foreigner in this team? Never if he is from the European Union.
  let home = game.clubs[team].nation
  let nation = player.nation
  if game.isNational(team) or game.clubs[nation.get].isInEuropeanUnion: false
  elif game.isOneOf(home, [thePortuguese]):
    not game.isOneOf(nation, [theAngolans, theBrazilians, theMozambicans])
  elif game.isOneOf(home, [theEnglish, theScots]): not game.isOneOf(nation, [theJamaicans])
  else: home.isSome and game.clubs[home.get].isInEuropeanUnion

# --- Availability ---
# What keeps a player from the next match, or may take him from his club.

type
  Notice* = enum
    ## The things worth knowing about a player before the next match.
    noWorkPermit, injury, suspension, awayWithCountry, neededByClub
    cupTied ## he has played in this cup for another club
    justMoved ## too late to play in this competition
    foreigner ## one of those whose number is limited
    bidMade, wanted, listed, askedToLeave, offeredForLoan, contractEnding, unhappy
  PlayerNews* = object
    ## What the rules here cannot tell of a player themselves yet.
    isAwayWithCountry*: bool
    isSuspended*: bool ## from the next match
    cupBar*: Option[Notice] ## why the next match's competition does not admit him
    hasBid*: bool
    isWanted*: bool ## by another club

  TransferNews* = object
    ## The same about whether a player may change clubs.
    value*: float ## in pounds
    bidders*, suitors*: string ## the clubs that made an offer, and those that only think of it
    complaint*: string ## why he wants to leave, or "" if he does not

const
  contractWarning = 4 ## months before it ends

func isPermitted*(game: Game; team: ClubId; player: Player): bool =
  ## May he work in the country of this team?
  player.hasWorkPermit or game.isNational(team)

func checkMatch(game: Game; team: ClubId; player: Player; competition: CompetitionId;
                news: PlayerNews): Option[Notice] =
  ## Why the rules of a competition keep a player of this team out of the next match.
  let isClub = not game.isNational(team)
  if isClub and news.cupBar.isSome: news.cupBar
  elif news.isSuspended: some(suspension)
  elif isClub and game.competitions[competition].foreigners < anyForeigners and
      game.isForeigner(player, team): some(foreigner)
  else: none(Notice)

func transferNotice(status: TransferStatus): Option[Notice] =
  case status
  of forSale: some(listed)
  of wantsToGo: some(askedToLeave)
  of forLoan: some(offeredForLoan)
  of undecided, released, keptByClub: none(Notice)

func checkFuture(game: Game; member: SquadMember; news: PlayerNews): Option[Notice] =
  ## Whether a player may leave his club soon.
  template player: untyped = member.player
  let isEnding = not member.player.isMadeUp and (player.contractEnds.isNone or
    game.today.get.monthsUntil(player.contractEnds.get) < contractWarning)
  let status = player.transferStatus.transferNotice
  if news.hasBid: some(bidMade)
  elif news.isWanted and player.transferStatus != keptByClub: some(wanted)
  elif status.isSome: status
  elif player.isContractOver or isEnding: some(contractEnding)
  else: none(Notice)

func findNotice*(game: Game; team: ClubId; member: SquadMember; competition: Option[CompetitionId];
                 isCountryPlayingSoon: bool; news: PlayerNews): Option[Notice] =
  ## The first thing to know about a player of a team before its next match, which is in this
  ## `competition`. Only whether he is unhappy is not known here.
  let isNational = game.isNational(team)
  if not game.isPermitted(team, member.player): return some(noWorkPermit)
  if member.player.daysInjured != 0: return some(injury)
  if not isNational and news.isAwayWithCountry: return some(awayWithCountry)
  if isNational and not news.isAwayWithCountry and not member.player.isMadeUp:
    return if isCountryPlayingSoon: some(neededByClub) else: none(Notice)
  if competition.isSome:
    result = game.checkMatch(team, member.player, competition.get, news)
  if result.isNone and not isNational and not game.isBorrowed(team, member.player):
    result = game.checkFuture(member, news)
