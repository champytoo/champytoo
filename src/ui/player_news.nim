## What a person is told about players: from day to day, and when one has changed clubs.

import std/[options, unicode]
import ../sim/[games, teams]
import ../sim/players/[injuries, reports]
import ../sim/teams/squads
import ../sim/transfers/moves
import display, languages, names, wording

# --- Report texts ---
# The words in which a person is told about players.

const
  freeToGo = english("Unless he signs a new contract, he is free to join any club that makes an " &
    "approach.")
  (seldom, often) = (50, 75) ## how settled a player is who plays like that

func settledFor(player: Player; isListed: bool): int =
  ## Who is on the transfer list is less settled.
  player.settled - (if isListed: 10 else: 0)

func describeComplaint(player: Player; complaint: Complaint; isListed: bool): string =
  ## What a player minds, as a sentence without its full stop.
  let settled = player.settledFor(isListed)
  case complaint
  of wantsOtherClub: tr"He wants to move to another club"
  of wantsBiggerClub: tr"He wants to move to a bigger club"
  of wantsToPlay:
    if settled < seldom: tr"He wants regular first team football"
    elif settled < often: tr"He is unhappy at being left out of the side"
    else: tr"He is angry at being left out of the side"
  of wantsContract: tr"He is unhappy at no contract being agreed"
  of dislikesPrice: tr"He is unhappy that his asking price is too high"

func summarizeComplaint*(player: Player; complaint: Complaint): string =
  ## The same in short, for a page that is about him anyway.
  let settled = player.settledFor(player.transferStatus == wantsToGo)
  case complaint
  of wantsOtherClub: tr"Wants to move to another club"
  of wantsBiggerClub: tr"Wants to move to a bigger club"
  of wantsToPlay:
    if settled < seldom: tr"Wants regular first team football"
    elif settled < often: tr"Unhappy at being left out of the side"
    else: tr"Angry at being left out of the side"
  of wantsContract: tr"Unhappy at no contract being agreed"
  of dislikesPrice: tr"Feels his asking price is too high"

func describeInjury(game: Game; player: Player; report: Report): string =
  let (name, time) = (player.fullName, player.daysInjured.describeAbsence)
  let injury = player.injury.trName
  let isSudden = player.injury.bodyPart != wholeBody and player.injury != shinSplints
  result = if not isSudden: tr("{name} will be out for {time} with {injury}.", name = name,
                               time = time, injury = injury)
           elif player.isHurtInMatch:
             tr("{name} will be out for {time} with {injury} sustained during today's match.",
                name = name, time = time, injury = injury)
           else: tr("{name} will be out for {time} with {injury} sustained during training today.",
                    name = name, time = time, injury = injury)
  if report.duty.isNone: return
  let duty = report.duty.get
  let matches = tr("{country} {matches}", matches = duty.matches,
                   country = game.clubs[player.nation.get].englishLongName)
  result.add " "
  result.add if report.isWithdrawn:
      tr("He has been withdrawn from the {matches}.", matches = matches)
    elif duty.canReplace:
      tr("You may withdraw him from the {matches}, and replace him with another player.",
         matches = matches)
    else:
      tr("You may withdraw him from the {matches}, but it is too late to replace him with " &
         "another player.", matches = matches)

func describeOffence(player: Player; ban: Ban; kind: BanKind): string =
  ## Why a player is banned, and for how many matches.
  let matches = trCount(ban.latest, "{number} match", "{number} matches", number = ban.latest.spell)
  let points = player.domesticSeason.discipline
  if ban.isForRedCard and not ban.isForPoints:
    tr("{matches} after his sending off", matches = matches)
  elif kind == domesticBan:
    if ban.isForRedCard:
      tr("{matches} after his sending off and reaching {points} disciplinary points",
         matches = matches, points = points)
    else: tr("{matches} after reaching {points} disciplinary points", matches = matches,
             points = points)
  elif ban.isForRedCard:
    tr("{matches} after his sending off and receiving two yellow cards in the competition",
       matches = matches)
  else: tr("{matches} after receiving two yellow cards in the competition", matches = matches)

func describeBan(player: Player; kind: BanKind; isLonger: bool): string =
  let ban = player.bans[kind]
  let (name, offence) = (player.fullName, player.describeOffence(ban, kind))
  let news = case kind
    of domesticBan:
      if isLonger: tr("{name} will be suspended from domestic competition for a further {offence}.",
                      name = name, offence = offence)
      else: tr("{name} will be suspended from domestic competition for {offence}.", name = name,
               offence = offence)
    of europeanBan:
      if isLonger: tr("{name} will be suspended from European competition for a further {offence}.",
                      name = name, offence = offence)
      else: tr("{name} will be suspended from European competition for {offence}.", name = name,
               offence = offence)
    of internationalBan:
      if isLonger:
        tr("{name} will be suspended from international competition for a further {offence}.",
           name = name, offence = offence)
      else: tr("{name} will be suspended from international competition for {offence}.",
               name = name, offence = offence)
  let number = ban.matches.spell
  let start = if kind != domesticBan:
    if isLonger: tr("The ban (now {number} matches) takes effect immediately.", number = number)
    else: tr"The ban takes effect immediately."
  else:
    let day = ban.start.get.describeLongDay
    if isLonger: tr("The ban (now {number} matches) now takes effect on the {day}.",
                    number = number, day = day)
    else: tr("The ban takes effect on the {day}.", day = day)
  news & " " & start

func describeContractEnd(player: Player; clause: Option[ReleaseClause]): string =
  result = tr("{name}'s contract has now expired.", name = player.fullName)
  if clause.isSome:
    result.add " "
    result.add if clause.get == relegationRelease:
        tr("This is due to the clause in his contract releasing him if the club are relegated.")
      else: tr("This is due to the clause in his contract releasing him if the club fail to win " &
               "promotion.")
  result.add " " & freeToGo.tr

func describeMove(game: Game; player: Player; report: Report): string =
  ## What is new about a player who wants to leave, or is lent out.
  let name = player.fullName
  let club = game.clubs[player.club.get]
  case range[asksToLeave .. loanOver](report.kind)
  of asksToLeave, hasToBeListed:
    # Why he has asked. If he has to be listed that is done by now, but he was not on the list then.
    let reason = player.describeComplaint(report.complaint, isListed = false)
    tr("{name} has requested a transfer.", name = name) & " " & reason & ". " &
      (if report.kind == asksToLeave: tr">Place him on the transfer list ?"
       else: tr("He is out of contract, so you cannot prevent him being placed on the transfer " &
                "list."))
  of isToldToStay:
    tr("{name} has been told to stay at {club}.", name = name, club = club.englishShortName)
  of isListed: tr("{name} has now been transfer listed.", name = name)
  of wantsToStay:
    tr("{name} has requested to stay at the club. He no longer wants to leave.", name = name)
  of isRecalled: tr("{club} have requested that {name} returns from loan. He will return tomorrow.",
                    club = club.englishLongName, name = name)
  of loanOver:
    tr("{name}'s loan period at {borrower} has now ended. He returns to {club}.", name = name,
       borrower = game.clubs[player.loanClub.get].englishLongName, club = club.englishLongName)

func describeSuspension(player: Player; report: Report): string =
  ## A ban that begins or ends.
  let name = player.fullName
  let number = player.bans[report.ban].matches.spell
  if report.kind == suspensionBegun:
    case report.ban
    of domesticBan: tr("{name}'s {number} match suspension from domestic competition has now " &
                       "started.", name = name, number = number)
    of europeanBan: tr("{name}'s {number} match suspension from European competition has now " &
                       "started.", name = name, number = number)
    of internationalBan: tr("{name}'s {number} match suspension from international competition " &
                            "has now started.", name = name, number = number)
  else:
    case report.ban
    of domesticBan: tr("{name} has returned from his suspension from domestic competition.",
                       name = name)
    of europeanBan: tr("{name} has returned from his suspension from European competition.",
                       name = name)
    of internationalBan: tr("{name} has returned from his suspension from international " &
                            "competition.", name = name)

func describe(game: Game; report: Report): string =
  let player = game.players[report.player]
  let name = player.fullName
  case report.kind
  of injured: game.describeInjury(player, report)
  of recovered:
    tr("{name} has recovered from {injury}. His physical condition is currently at {condition}%.",
       name = name, injury = player.injury.trName, condition = player.physicalCondition)
  of suspended: player.describeBan(report.ban, isLonger = false)
  of suspendedLonger: player.describeBan(report.ban, isLonger = true)
  of suspensionBegun, suspensionOver: player.describeSuspension(report)
  of permitExpired:
    tr("{name}'s work permit has now expired, and the Department of Employment are refusing to " &
       "grant him a new one. This makes him ineligible for all future games for the club.",
       name = name)
  of permitRenewed:
    tr("{name}'s work permit has been renewed by the Department of Employment. The new one " &
       "expires a year from today.", name = name)
  of contractOver: player.describeContractEnd(report.clause)
  of contractSigned:
    tr("{name} has signed the new contract. He is now contracted to the club until {month}.",
       name = name, month = player.contractEnds.get.describeMonth)
  of contractRejected:
    tr("{name} has rejected the new contract.", name = name) & " " & freeToGo.tr
  of leavesForNothing:
    tr("{name}'s contract has now expired. He wants to leave the club, and under the terms of " &
       "his contract he is released on a free transfer.", name = name)
  of leavesByRuling:
    tr("{name} has rejected the new contract. Under the terms of the Bosman ruling, he is " &
       "released on a free transfer.", name = name)
  of asksToLeave .. loanOver: game.describeMove(player, report)

func entitle(game: Game; report: Report): string =
  let player = game.players[report.player]
  let name = player.secondName
  case report.kind
  of injured: tr("{name} Injured", name = name)
  of recovered, suspensionOver: tr("{name} Returns", name = name)
  of suspended, suspendedLonger, suspensionBegun: tr("{name} Suspended", name = name)
  of permitExpired: tr("{name}'s Work Permit Expires", name = name)
  of permitRenewed: tr("{name}'s Work Permit Renewed", name = name)
  of contractOver, leavesForNothing: tr("{name}'s Contract Expires", name = name)
  of contractSigned: tr("{name} Accepts Contract", name = name)
  of contractRejected, leavesByRuling: tr("{name} Rejects Contract", name = name)
  of asksToLeave, hasToBeListed: tr("{name} Requests Move", name = name)
  of isToldToStay: tr("{name} Told To Stay", name = name)
  of isListed: tr("{name} Transfer Listed", name = name)
  of wantsToStay: tr("{name} Requests To Stay", name = name)
  of isRecalled:
    tr("{club} Recall {name}", club = game.clubs[player.club.get].englishShortName, name = name)
  of loanOver: tr("{name} Loan Ends", name = name)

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
    result.text.add " " & tr("He is currently on loan to {club}.",
                             club = game.clubs[loanClub].englishLongName)

# --- Move news ---
# What people are told when a player has changed clubs.

func isWithCountry(player: Player): bool = player.callUp != notCalledUp

func introduce(game: Game; player: Player; isFirst: bool): string =
  ## His name, behind what he is for his country, such as `current England International`. A
  ## sentence that begins with it has a capital letter.
  const veteran = 32
  let name = player.fullName
  let playsNow = player.nationalSeason.games != 0
  if player.caps == 0 and not player.isWithCountry:
    if not playsNow: return name
    # A player with matches this season but none before is only `current`, as in the original.
    result = tr("current {name}", name = name)
  else:
    let nationality = game.clubs[player.nation.get].nationality
    let isFormer = player.caps != 0 and not playsNow and player.callUp != inNationalTeam and
      player.age(game.today.get) > veteran
    let isCurrent = playsNow or player.isWithCountry
    result = if player.callUp == inUnder21Team:
               if isFormer: tr("former {nationality} Under 21 star {name}",
                               nationality = nationality, name = name)
               elif isCurrent: tr("current {nationality} Under 21 star {name}",
                                  nationality = nationality, name = name)
               else: tr("{nationality} Under 21 star {name}", nationality = nationality,
                        name = name)
             elif isFormer: tr("former {nationality} International {name}",
                               nationality = nationality, name = name)
             elif isCurrent: tr("current {nationality} International {name}",
                                nationality = nationality, name = name)
             else: tr("{nationality} International {name}", nationality = nationality, name = name)
  if isFirst: result = result.capitalize

func describeFee(news: MoveNews): string =
  let fee = describeAmount(news.move.fee)
  case news.broken
  of noRecord: tr("a fee of {fee}", fee = fee)
  of clubRecord: tr("a club record fee of {fee}", fee = fee)
  of nationalRecord: tr("a national record fee of {fee}", fee = fee)
  of worldRecord: tr("a world record fee of {fee}", fee = fee)

func describeExchanged(game: Game; news: MoveNews): string =
  if news.move.exchanged.len == 0: return
  var names: seq[string]
  for player in news.move.exchanged: names.add game.players[player].fullName
  let club = game.clubs[news.oldClub].englishLongName
  let deal = trCount(names.len, "{names} has gone to {club} as part of the deal.",
                     "{names} have gone to {club} as part of the deal.", names = names.joinNames,
                     club = club)
  " " & deal

func describeRejected(news: MoveNews; player: Player): string =
  ## Which other clubs he could have gone to.
  let rejected = news.move.rejected
  if rejected.len == 0: return
  " " & trCount(rejected.len, "{name} rejected the move to {clubs}.",
                "{name} rejected the moves to {clubs}.", name = player.secondName,
                clubs = rejected.joinNames)

func describePurchase(game: Game; news: MoveNews; player: Player): string =
  ## That a club has paid for him.
  let club = game.clubs[news.move.newClub].englishLongName
  let (name, fee) = (game.introduce(player, isFirst = false), news.describeFee)
  if some(news.oldClub) == game.minorTeam:
    tr("{club} have signed {name} for {fee} from a local team.", club = club, name = name,
       fee = fee)
  else: tr("{club} have signed {name} for {fee} from {oldClub}.", club = club, name = name,
           fee = fee, oldClub = game.clubs[news.oldClub].englishLongName)

func describeFreeMove(game: Game; news: MoveNews; player: Player): string =
  ## That he has come for nothing.
  let club = game.clubs[news.move.newClub].englishLongName
  let oldClub = game.clubs[news.oldClub].englishLongName
  let name = game.introduce(player, isFirst = true)
  if game.isReal(news.oldClub):
    if news.move.becomesManager:
      tr("{name} has left {oldClub} and signed for {club} as Player-Manager.", name = name,
         oldClub = oldClub, club = club)
    else: tr("{name} has left {oldClub} and signed for {club} on a free transfer.", name = name,
             oldClub = oldClub, club = club)
  elif news.move.becomesManager:
    tr("{name} has signed for {club} as Player-Manager.", name = name, club = club)
  else: tr("{name} has signed for {club} on a free transfer.", name = name, club = club)

func describeSigning(game: Game; news: MoveNews; player: Player): string =
  if news.move.fee != 0 or news.move.exchanges > 0:
    game.describePurchase(news, player) & game.describeExchanged(news) &
      news.describeRejected(player)
  else: game.describeFreeMove(news, player) & news.describeRejected(player)

func describeMove*(game: Game; news: MoveNews): Message =
  ## The page about it for the new club. The game needs its names.
  let player = game.players[news.move.player]
  let club = news.move.newClub
  case news.kind
  of waitsForSeason:
    Message(team: club, title: player.secondName,
            text: tr("Please note that {name} will not be available to play for {club} until " &
                     "next season.", name = player.fullName,
                     club = game.clubs[club].englishLongName))
  of cannotPlayInCup:
    let (name, cup) = (player.fullName, game.competitions[news.cup].name)
    let text = if news.eligibility == waitsForQuarterFinal:
        tr("Due to UEFA registration rules, {name} is ineligible to play in the {cup} until the " &
           "Quarter Final stage.", name = name, cup = cup)
      else: tr("Due to UEFA registration rules, {name} is ineligible to play in the {cup} this " &
               "season.", name = name, cup = cup)
    Message(team: club, title: tr("{name} ineligible", name = player.secondName), text: text)
  of hasSigned:
    Message(team: club, title: tr("{name} Signs", name = player.fullName),
            text: game.describeSigning(news, player))
