## The messages about the teams that are named for a match.

import ../sim/matches/contests
import ../sim/teams/team_sheets
import ../sim/players/bans
import display, languages, names, wording
from std/sequtils import mapIt

func playersWanted(contest: Contest): string = spell(contest.lastShirt)

func competitionName(contest: Contest): string =
  contest.game.competitions[contest.match.competition.get].name

func suspensionText(contest: Contest; name: string; player: Player): string =
  let kind = contest.game.competitions[contest.match.competition.get].banKind
  let count = player.bans[kind].matches
  let matches = trCount(count, "{number} match", "{number} matches", number = count.spell)
  case kind
  of domesticBan: tr("{name} is currently suspended from domestic competition for {matches}.",
                     name = name, matches = matches)
  of europeanBan: tr("{name} is currently suspended from European competition for {matches}.",
                     name = name, matches = matches)
  of internationalBan:
    tr("{name} is currently suspended from international competition for {matches}.", name = name,
       matches = matches)

func titleObstacle(contest: Contest; player: Player; obstacle: Obstacle): string =
  template shortNameOf(club: Option[ClubId]): string = contest.game.clubs[club.get].englishShortName
  let name = player.secondName
  case obstacle
  of isLentOut: tr("{name} Out On Loan", name = name)
  of isInjured: tr("{name} Injured", name = name)
  of lacksPermit: tr("No Work Permit for {name}", name = name)
  of servesCountry: tr("{name} With {team} Squad", name = name, team = player.nation.shortNameOf)
  of staysWithClub: tr("{name} With {team} Squad", name = name, team = player.club.shortNameOf)
  of isCupTied: tr("{name} Cup Tied", name = name)
  of movedTooLate, isRefused: tr("{name} Ineligible", name = name)
  of isSuspended: tr("{name} Suspended", name = name)

func explainObstacle(contest: Contest; side: MatchSide; player: Player;
                     obstacle: Obstacle): string =
  template nameOf(club: Option[ClubId]): string = contest.game.clubs[club.get].englishLongName
  let name = player.fullName
  case obstacle
  of isLentOut:
    tr("{name} is currently on loan to {club}. You must recall him at least one day before you " &
       "require him.", name = name, club = player.loanClub.nameOf)
  of isInjured:
    tr("{name} is currently suffering from {injury} and will be out for {time}.", name = name,
       injury = player.injury.trName, time = player.daysInjured.describeAbsence)
  of lacksPermit:
    tr("{name} does not possess a Work Permit and so is ineligible to play for your team.",
       name = name)
  of servesCountry:
    tr("{name} is currently away on international duty with the {country} squad.", name = name,
       country = player.nation.nameOf)
  of staysWithClub:
    tr("{name} is currently away on duty with the {club} squad.", name = name,
       club = player.club.nameOf)
  of isCupTied: tr("{name} is cup tied for this match.", name = name)
  of movedTooLate:
    tr("{name} is ineligible for this match as he was signed after the transfer deadline was " &
       "lifted.", name = name)
  of isSuspended: contest.suspensionText(name, player)
  of isRefused:
    tr("{club} have refused you permission to play on-loan {name} in this match.", name = name,
       club = contest.team(side.other).club.nameOf)

func describeObstacle*(contest: Contest; side: MatchSide; shirt: int; obstacle: Obstacle;
                       saysTooLate = true): Message =
  ## Why the wearer of a shirt cannot play. The original says of whoever was signed too late that
  ## he is cup tied.
  template game: untyped = contest.game
  let team = contest.team(side).club.get
  let player {.cursor.} = game.players[game.clubs[team].shirts[shirt].wearer.get]
  let known = if obstacle == movedTooLate and not saysTooLate: isCupTied else: obstacle
  let text = contest.explainObstacle(side, player, known)
  let ending = if known == lacksPermit: ""
               else: " " & tr("You have selected him at No. {shirt}.", shirt = shirt)
  Message(team: team, title: contest.titleObstacle(player, known), text: text & ending)

func describeCount*(contest: Contest; side: MatchSide; count: int; saysHow = false): Message =
  ## That not every shirt has a wearer. If nobody has one, it can also say how to give them out,
  ## which the original did not.
  let team = contest.team(side).club.get
  let allowed = tr("You are allowed to select {number} players in the match day squad for " &
                   "{competition} matches.", number = contest.playersWanted,
                   competition = contest.competitionName) & " "
  if count == 0:
    Message(team: team, title: tr"No Players Selected",
            text: allowed & tr"You have not selected any." & (if saysHow: " >" & tr(
              "To select a player, choose the box in front of his name. Then he gets the " &
              "lowest free number.") else: ""))
  else:
    Message(team: team, title: tr"Too Few Players",
            text: allowed & tr("You have selected only {number}.", number = spell(count)))

func describeCancellation*(team: ClubId; count: int): Message =
  ## That a person has too few players who can play today, whoever is named.
  Message(team: team, title: tr"Too Few Players",
          text: tr("Only {number} of your players can play today, and a team needs at least " &
                   "{least}. The match cannot be played, so the game decides the result.",
                   number = spell(count), least = spell(fewestPlayers)))

func describeForeigners*(contest: Contest; side: MatchSide; count: int): Message =
  ## That there are more from outside of the EC than the competition allows.
  let allowed = contest.game.competitions[contest.match.competition.get].foreigners
  let limit = tr("A maximum of {number} non-EC players may be selected in the match day squad " &
                 "for {competition} matches.", number = spell(allowed),
                 competition = contest.competitionName)
  Message(team: contest.team(side).club.get, title: tr"Too many Ineligible Players",
          text: limit & " " & tr("You have selected {number}.", number = spell(count)))

func captainNews*(team: ClubId; captain: Player): Message =
  ## That the computer had to choose a captain.
  Message(team: team, title: tr("Captain", context = "a title"),
          text: tr("You have not selected a team captain, so {name} has been set as captain.",
                   name = captain.fullName))

func lastQuestion*(team: ClubId): Message =
  ## The last question before the match.
  Message(team: team, title: tr"Confirm Selection", text: tr"Go ahead and play match ?",
          isLine: true)

func tell(names: seq[string]; naming: Naming): string =
  ## What these players were named as.
  let all = names.joinNames
  case naming
  of asCaptain: tr("{name} was named as captain", name = all)
  of inTeam: trCount(names.len, "{names} was named in the starting eleven",
                     "{names} were named in the starting eleven", names = all)
  of asSubstitute: trCount(names.len, "{names} was named on the subs bench",
                           "{names} were named on the subs bench", names = all)

func describeGuests*(contest: Contest; side: MatchSide; guests: Guests): Message =
  ## Who of the player's own men was named by this team, and the question whether to see more.
  template game: untyped = contest.game
  var parts: seq[string]
  for naming, players in guests:
    let names = players.mapIt(game.players[it].fullName)
    if names.len > 0: parts.add names.tell(naming)
  let team = contest.team(side).club.get
  let opponent = contest.team(side.other).club.get
  let news = tr("{news} for {club}'s {round} match against {opponent} today.",
                news = parts.joinNames, club = game.clubs[team].englishLongName,
                round = game.nameRound(contest.match.competition.get, contest.match.round,
                                       fullForm), opponent = game.clubs[opponent].englishLongName)
  Message(team: team, title: tr"Team Named", text: news & " >" & tr"View the match report ?")
