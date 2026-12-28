## What goes on behind the pages of teams and players, straight from the world. What these pages
## lead to is in `team_pages.nim`.

import std/options
import ../mode/backstage
import ../sim/[availability, careers, chosen_teams, contests, match_ratings, squads]
import ../ui/[display, ground_photos, round_names]
import ../world/[fixture_facts, guests, match_in_progress, player_facts]
import ../world/worlds except Desk
import doors

type OwnBackstage* = ref object of Backstage
  world*: World
  display*: Display
  doors*: Doors
  mistakes*: set[OldMistake] ## for a comparison with the original
  overflowsDemands*: bool ## the same: a few players ask for too much
  hasDeadButton*: bool ## the same: nothing leads to a third page of a competition behind others
  playNext*: proc () {.gcsafe.}
    ## Plays another match of today, if matches are to differ when somebody watches them.

const mostWithDeadButton = 2 ## pages of competitions that can be open at the same time

func newBackstage*(world: World; display: Display; doors: Doors): OwnBackstage =
  OwnBackstage(world: world, display: display, doors: doors)

method readGame(backstage: OwnBackstage; team: ClubId): Game =
  result = backstage.world.game
  backstage.world.seatTeam(result, team)

method readGame(backstage: OwnBackstage; player: PlayerId): Game =
  result = backstage.world.game
  backstage.world.seatPlayer(result, player)

method readCareer(backstage: OwnBackstage; player: PlayerId): Career =
  backstage.world.readCareer(player)

method readMatch(backstage: OwnBackstage): Match = backstage.world.current.match

method readReport(backstage: OwnBackstage): MatchReport =
  ## Those who have left the game since then have no page any more.
  let (world, match) = (backstage.world, backstage.world.current.match)
  result = MatchReport(match: match, names: world.current.names)
  result.occasion = world.game.nameRound(match.competition.get, match.round, shortForm)
  for side, team in match.teams:
    for shirt, appearance in team.appearances:
      result.names[side][shirt].player = none(PlayerId)
      if appearance.wearer.isNone or world.isForgotten(appearance.wearer.get): continue
      let player = world.readPlayer(appearance.wearer.get)
      if (player.firstName, player.secondName) == (result.names[side][shirt].firstName,
                                                   result.names[side][shirt].secondName):
        result.names[side][shirt].player = appearance.wearer

method settleChange(backstage: OwnBackstage; side: MatchSide): Option[Player] =
  result = none(Player)
  backstage.world.withContest(Stage(), backstage.mistakes, contest):
    let captain = contest.ensureCaptain(side)
    contest.judgeChange(side)
    if captain.isSome: result = some(contest.game.players[captain.get])

method ratePlayers(backstage: OwnBackstage) =
  backstage.world.withContest(Stage(), backstage.mistakes, contest):
    contest.rateEverybody(isFinal = false)

method playAnother(backstage: OwnBackstage; random: var Random) =
  let world = backstage.world
  world.random = random
  backstage.playNext()
  random = world.random

method storeMatch(backstage: OwnBackstage; match: Match) = backstage.world.current.match = match

method storeClub(backstage: OwnBackstage; team: ClubId; club: Club) =
  backstage.world.game.clubs[team] = club

method markPlayers(backstage: OwnBackstage; marked: seq[PlayerId]) =
  for player in backstage.world.game.players.items.mitems: player.isMarked = false
  for id in marked: backstage.world.game.players[id].isMarked = true

method choosePhoto(backstage: OwnBackstage; team: ClubId) =
  ## During a match there is one already.
  let club {.cursor.} = backstage.world.game.clubs[team]
  if club.matchPhase == noMatch: backstage.doors.showPhoto(@(club.groundPhotos))

method readMember(backstage: OwnBackstage; game: Game; team: ClubId; player: PlayerId;
                  topic: SquadTopic): SquadMember =
  backstage.world.readMember(team, player, topic)

method readNews(backstage: OwnBackstage; team: ClubId; player: PlayerId;
                nextMatch: Option[Fixture]): PlayerNews =
  backstage.world.readNews(team, player, nextMatch)

method readTransferNews(backstage: OwnBackstage; player: PlayerId): TransferNews =
  backstage.world.readTransferNews(player, backstage.overflowsDemands)

method isUnhappy(backstage: OwnBackstage; player: PlayerId): bool =
  backstage.world.findComplaint(player, backstage.overflowsDemands).isSome

method findNextMatch(backstage: OwnBackstage; team: ClubId; today: Date): Option[Fixture] =
  backstage.world.findNextMatch(team, today)

method findEarlierMatch(backstage: OwnBackstage; team: ClubId; date: Date): Option[Fixture] =
  backstage.world.findEarlierMatch(team, date)

method isCountryPlayingSoon(backstage: OwnBackstage; team: ClubId; today: Date): bool =
  backstage.world.isCountryPlayingSoon(team, today)

method listCompetitions(backstage: OwnBackstage; team: ClubId;
                        withTable: bool): seq[CompetitionId] =
  backstage.world.listCompetitions(team, withTable)

method canOpenCompetition(backstage: OwnBackstage): bool =
  not backstage.hasDeadButton or backstage.doors.openCompetitions < mostWithDeadButton

method canDeal(backstage: OwnBackstage): bool = not backstage.doors.isDealing
