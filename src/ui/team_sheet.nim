## The messages about the teams that are named for a match.

import std/strutils
import ../sim/matches/[contests, obstacles]
import ../sim/players/bans
import ../sim/teams/team_sheets
import display, names, round_names, wording

const banWords: array[BanKind, string] = ["domestic", "European", "international"]

func playersWanted(contest: Contest): string = spell(contest.lastShirt)

func competitionName(contest: Contest): string =
  contest.game.competitions[contest.match.competition.get].name

func suspensionText(contest: Contest; name: string; player: Player): string =
  let kind = contest.game.competitions[contest.match.competition.get].banKind
  let count = player.bans[kind].matches
  name & " is currently suspended from " & banWords[kind] & " competition for " & spell(count) &
    " match" & (if count == 1: "" else: "es") & "."

func describeObstacle*(contest: Contest; side: MatchSide; shirt: int; obstacle: Obstacle;
                       saysTooLate = true): Message =
  ## Why the wearer of a shirt cannot play. The original says of whoever was signed too late that
  ## he is cup tied.
  template game: untyped = contest.game
  let team = contest.team(side).club.get
  let player {.cursor.} = game.players[game.clubs[team].shirts[shirt].wearer.get]
  let (name, short) = (player.fullName, player.secondName)
  template nameOf(club: Option[ClubId]): string = game.clubs[club.get].englishLongName
  template shortNameOf(club: Option[ClubId]): string = game.clubs[club.get].englishShortName
  let known = if obstacle == movedTooLate and not saysTooLate: isCupTied else: obstacle
  let (title, text) = case known
    of isLentOut:
      (short & " Out On Loan", name & " is currently on loan to " & player.loanClub.nameOf &
        ". You must recall him at least one day before you require him.")
    of isInjured:
      (short & " Injured", name & " is currently suffering from " & $player.injury &
        " and will be out for " & player.daysInjured.describeAbsence & ".")
    of lacksPermit:
      ("No Work Permit for " & short,
       name & " does not possess a Work Permit and so is ineligible to play for your team.")
    of servesCountry:
      (short & " With " & player.nation.shortNameOf & " Squad", name &
        " is currently away on international duty with the " & player.nation.nameOf & " squad.")
    of staysWithClub:
      (short & " With " & player.club.shortNameOf & " Squad", name &
        " is currently away on duty with the " & player.club.nameOf & " squad.")
    of isCupTied: (short & " Cup Tied", name & " is cup tied for this match.")
    of movedTooLate:
      (short & " Ineligible", name & " is ineligible for this match as he was signed after the " &
        "transfer deadline was lifted.")
    of isSuspended: (short & " Suspended", contest.suspensionText(name, player))
    of isRefused:
      (short & " Ineligible", contest.team(side.other).club.nameOf & " have refused you " &
        "permission to play on-loan " & name & " in this match.")
  let ending = if known == lacksPermit: "" else: " You have selected him at No. " & $shirt & "."
  Message(team: team, title: title, text: text & ending)

func describeCount*(contest: Contest; side: MatchSide; count: int): Message =
  ## That not every shirt has a wearer.
  let team = contest.team(side).club.get
  let allowed = "You are allowed to select " & contest.playersWanted &
    " players in the match day squad for " & contest.competitionName & " matches."
  if count == 0:
    Message(team: team, title: "No Players Selected",
            text: allowed & " You have not selected any.")
  else:
    Message(team: team, title: "Too Few Players",
            text: allowed & " You have selected only " & spell(count) & ".")

func describeForeigners*(contest: Contest; side: MatchSide; count: int): Message =
  ## That there are more from outside of the EC than the competition allows.
  let allowed = contest.game.competitions[contest.match.competition.get].foreigners
  Message(team: contest.team(side).club.get, title: "Too many Ineligible Players",
          text: "A maximum of " & spell(allowed) & " non-EC players may be selected in the match " &
            "day squad for " & contest.competitionName & " matches. You have selected " &
            spell(count) & ".")

func captainNews*(team: ClubId; captain: Player): Message =
  ## That the computer had to choose a captain.
  Message(team: team, title: "Captain", text: "You have not selected a team captain, so " &
    captain.fullName & " has been set as captain.")

func lastQuestion*(team: ClubId): Message =
  ## The last question before the match.
  Message(team: team, title: "Confirm Selection", text: "Go ahead and play match ?", isLine: true)

func tell(game: Game; players: seq[PlayerId]; deed: string): string =
  ## That these players did something.
  var names: seq[string]
  for id in players: names.add game.players[id].fullName
  names.joinNames & (if deed.startsWith("was"): " " elif names.len > 1: " were " else: " was ") &
    deed

func describeGuests*(contest: Contest; side: MatchSide; guests: Guests): Message =
  ## Who of the player's own men was named by this team, and the question whether to see more.
  const deeds: array[Naming, string] = [
    "was named as captain", "named in the starting eleven", "named on the subs bench"]
  template game: untyped = contest.game
  var parts: seq[string]
  for role, players in guests:
    if players.len > 0: parts.add game.tell(players, deeds[role])
  let team = contest.team(side).club.get
  let opponent = contest.team(side.other).club.get
  let occasion = game.nameRound(contest.match.competition.get, contest.match.round, fullForm)
  Message(team: team, title: "Team Named",
          text: parts.joinNames & " for " & game.clubs[team].englishLongName & "'s " & occasion &
            " match against " & game.clubs[opponent].englishLongName &
            " today. >View the match report ?")
