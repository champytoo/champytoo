## The words in which a person is told about players.

import std/[options, strutils]
import ../sim/[games, teams]
import ../sim/players/[complaints, injuries, reports]
import ../sim/teams/squads
import display, names, wording

const
  banNames: array[BanKind, string] = ["domestic", "European", "international"]
  mustReplace = "but it is too late to replace him with another player"
  canReplace = "and replace him with another player"
  freeToGo = "Unless he signs a new contract, he is free to join any club that makes an approach."

func describeComplaint(player: Player; complaint: Complaint; isListed: bool): string =
  ## What a player minds, as a sentence without its full stop. Who is on the transfer list is less
  ## settled.
  const (seldom, often) = (50, 75)
  let settled = player.settled - (if isListed: 10 else: 0)
  case complaint
  of wantsOtherClub: "He wants to move to another club"
  of wantsBiggerClub: "He wants to move to a bigger club"
  of wantsToPlay:
    if settled < seldom: "He wants regular first team football"
    elif settled < often: "He is unhappy at being left out of the side"
    else: "He is angry at being left out of the side"
  of wantsContract: "He is unhappy at no contract being agreed"
  of dislikesPrice: "He is unhappy that his asking price is too high"

func summarizeComplaint*(player: Player; complaint: Complaint): string =
  ## The same in short, for a page that is about him anyway.
  const (he, heIs) = ("He ", "He is ")
  if complaint == dislikesPrice: return "Feels his asking price is too high"
  let sentence = player.describeComplaint(complaint, player.transferStatus == wantsToGo)
  let start = if sentence.startsWith(heIs): heIs.len else: he.len
  sentence[start .. ^1].capitalizeAscii

func count(matches: int): string =
  matches.spell & (if matches > 1: " matches" else: " match")

func describeInjury(game: Game; player: Player; report: Report): string =
  let country = game.clubs[player.nation.get].englishLongName
  let isSudden = player.injury.bodyPart != wholeBody and player.injury != shinSplints
  result = player.fullName & " will be out for " & player.daysInjured.describeAbsence & " with " &
           $player.injury
  if isSudden:
    result.add " sustained during " &
      (if player.isHurtInMatch: "today's match" else: "training today")
  result.add "."
  if report.duty.isNone: return
  let duty = report.duty.get
  let matches = "the " & country & " " & duty.matches
  result.add if report.isWithdrawn: " He has been withdrawn from " & matches & "."
             else: " You may withdraw him from " & matches & ", " &
                   (if duty.canReplace: canReplace else: mustReplace) & "."

func describeReasons(ban: Ban; kind: BanKind; points: int): string =
  ## Why a player is banned.
  result = ""
  if ban.isForRedCard: result = "his sending off"
  if ban.isForRedCard and ban.isForPoints: result.add " and "
  if ban.isForPoints:
    result.add if kind == domesticBan: "reaching " & $points & " disciplinary points"
               else: "receiving two yellow cards in the competition"

func describeBan(player: Player; kind: BanKind; isLonger: bool): string =
  let ban = player.bans[kind]
  let start = if kind != domesticBan: "takes effect immediately"
              else: (if isLonger: "now " else: "") & "takes effect on the " &
                    ban.start.get.describeLongDay
  let reasons = ban.describeReasons(kind, player.domesticSeason.discipline)
  result = player.fullName & " will be suspended from " & banNames[kind] & " competition for " &
           (if isLonger: "a further " else: "") & ban.latest.count & " after " & reasons &
           ". The ban " &
           (if isLonger: "(now " & ban.matches.spell & " matches) " else: "") & start & "."

func describeContractEnd(player: Player; clause: Option[ReleaseClause]): string =
  result = player.fullName & "'s contract has now expired."
  if clause.isSome:
    result.add " This is due to the clause in his contract releasing him if the club " &
      (if clause.get == relegationRelease: "are relegated." else: "fail to win promotion.")
  result.add " " & freeToGo

func describeMove(game: Game; player: Player; report: Report): string =
  ## What is new about a player who wants to leave, or is lent out.
  let name = player.fullName
  let club = game.clubs[player.club.get]
  case range[asksToLeave .. loanOver](report.kind)
  of asksToLeave, hasToBeListed:
    # Why he has asked. If he has to be listed that is done by now, but he was not on the list then.
    let reason = player.describeComplaint(report.complaint, isListed = false)
    name & " has requested a transfer. " & reason & "." &
      (if report.kind == asksToLeave: " >Place him on the transfer list ?"
       else: " He is out of contract, so you cannot prevent him being placed on the transfer list.")
  of isToldToStay: name & " has been told to stay at " & club.englishShortName & "."
  of isListed: name & " has now been transfer listed."
  of wantsToStay: name & " has requested to stay at the club. He no longer wants to leave."
  of isRecalled:
    club.englishLongName & " have requested that " & name &
      " returns from loan. He will return tomorrow."
  of loanOver:
    name & "'s loan period at " & game.clubs[player.loanClub.get].englishLongName &
      " has now ended. He returns to " & club.englishLongName & "."

func describe(game: Game; report: Report): string =
  let player = game.players[report.player]
  let name = player.fullName
  case report.kind
  of injured: game.describeInjury(player, report)
  of recovered:
    name & " has recovered from " & $player.injury & ". His physical condition is currently at " &
      $player.physicalCondition & "%."
  of suspended: player.describeBan(report.ban, isLonger = false)
  of suspendedLonger: player.describeBan(report.ban, isLonger = true)
  of suspensionBegun:
    name & "'s " & player.bans[report.ban].matches.spell & " match suspension from " &
      banNames[report.ban] & " competition has now started."
  of suspensionOver:
    name & " has returned from his suspension from " & banNames[report.ban] & " competition."
  of permitExpired:
    name & "'s work permit has now expired, and the Department of Employment are refusing to " &
      "grant him a new one. This makes him ineligible for all future games for the club."
  of permitRenewed:
    name & "'s work permit has been renewed by the Department of Employment. The new one " &
      "expires a year from today."
  of contractOver: player.describeContractEnd(report.clause)
  of contractSigned:
    name & " has signed the new contract. He is now contracted to the club until " &
      player.contractEnds.get.describeMonth & "."
  of contractRejected: name & " has rejected the new contract. " & freeToGo
  of leavesForNothing:
    name & "'s contract has now expired. He wants to leave the club, and under the terms of his " &
      "contract he is released on a free transfer."
  of leavesByRuling:
    name & " has rejected the new contract. Under the terms of the Bosman ruling, he is released " &
      "on a free transfer."
  of asksToLeave .. loanOver: game.describeMove(player, report)

func entitle(game: Game; report: Report): string =
  let player = game.players[report.player]
  let name = player.secondName
  case report.kind
  of injured: name & " Injured"
  of recovered, suspensionOver: name & " Returns"
  of suspended, suspendedLonger, suspensionBegun: name & " Suspended"
  of permitExpired: name & "'s Work Permit Expires"
  of permitRenewed: name & "'s Work Permit Renewed"
  of contractOver, leavesForNothing: name & "'s Contract Expires"
  of contractSigned: name & " Accepts Contract"
  of contractRejected, leavesByRuling: name & " Rejects Contract"
  of asksToLeave, hasToBeListed: name & " Requests Move"
  of isToldToStay: name & " Told To Stay"
  of isListed: name & " Transfer Listed"
  of wantsToStay: name & " Requests To Stay"
  of isRecalled: game.clubs[player.club.get].englishShortName & " Recall " & name
  of loanOver: name & " Loan Ends"

func tellsOfLoan(game: Game; report: Report): bool =
  ## Does it have to be said that the player is away on loan? That is for his own club.
  let player = game.players[report.player]
  report.kind in {injured .. suspensionOver} and player.isOnLoan and
    (report.isForCountry or
     player.loanClub != some(report.team) and not game.isNational(report.team))

func write*(game: Game; report: Report): Message =
  ## The page for something that has happened. The players and clubs in it need their names.
  result = Message(team: report.team, title: game.entitle(report), text: game.describe(report))
  if game.tellsOfLoan(report):
    let loanClub = game.players[report.player].loanClub.get
    result.text.add " He is currently on loan to " & game.clubs[loanClub].englishLongName & "."
