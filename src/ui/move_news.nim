## What people are told when a player has changed clubs.

import std/unicode
import ../sim/[games, teams]
import ../sim/transfers/moves
import display, languages, money, names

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
