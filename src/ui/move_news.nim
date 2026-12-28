## What people are told when a player has changed clubs.

import std/strutils
import ../sim/[games, teams]
import ../sim/transfers/moves
import display, money, names

const
  star = " Under 21 star "
  international = " International "

func isWithCountry(player: Player): bool = player.callUp != notCalledUp

func describeFame(game: Game; player: Player): string =
  ## Such as `current England International `, if he plays for his country or did.
  const veteran = 32
  let playsNow = player.nationalSeason.games != 0
  if player.caps == 0 and not player.isWithCountry:
    # A player with matches this season but none before is only `current `, as in the original.
    return if playsNow: "current " else: ""
  let time = if player.caps != 0 and not playsNow and player.callUp != inNationalTeam and
                 player.age(game.today.get) > veteran: "former "
             elif playsNow or player.isWithCountry: "current "
             else: ""
  time & game.clubs[player.nation.get].nationality &
    (if player.callUp == inUnder21Team: star else: international)

func describeRecord(broken: BrokenRecord): string =
  case broken
  of noRecord: ""
  of clubRecord: "club record "
  of nationalRecord: "national record "
  of worldRecord: "world record "

func describeExchanged(game: Game; news: MoveNews): string =
  if news.move.exchanged.len == 0: return
  var names: seq[string]
  for player in news.move.exchanged: names.add game.players[player].fullName
  " " & names.joinNames & (if names.len == 1: " has" else: " have") & " gone to " &
    game.clubs[news.oldClub].englishLongName & " as part of the deal."

func describeRejected(news: MoveNews; player: Player): string =
  ## Which other clubs he could have gone to.
  let clubs = news.move.rejected
  if clubs != "":
    " " & player.secondName & " rejected the move" &
      (if " and " in clubs: "s" else: "") & " to " & clubs & "."
  else: ""

func describeSigning(game: Game; news: MoveNews; player: Player): string =
  let (move, oldClub) = (news.move, game.clubs[news.oldClub].englishLongName)
  let newClub = game.clubs[move.newClub].englishLongName
  let fame = game.describeFame(player)
  if move.fee != 0 or move.exchanges > 0:
    return newClub & " have signed " & fame & player.fullName & " for a " &
      news.broken.describeRecord & "fee of " & describeAmount(move.fee) & " from " &
      (if some(news.oldClub) == game.minorTeam: "a local team" else: oldClub) & "." &
      game.describeExchanged(news) & news.describeRejected(player)
  fame.capitalizeAscii & player.fullName & " has " &
    (if game.isReal(news.oldClub): "left " & oldClub & " and " else: "") & "signed for " & newClub &
    (if move.becomesManager: " as Player-Manager" else: " on a free transfer") & "." &
    news.describeRejected(player)

func describeMove*(game: Game; news: MoveNews): Message =
  ## The page about it for the new club. The game needs its names.
  let player = game.players[news.move.player]
  let club = news.move.newClub
  case news.kind
  of waitsForSeason:
    Message(team: club, title: player.secondName, text: "Please note that " & player.fullName &
      " will not be available to play for " & game.clubs[club].englishLongName &
      " until next season.")
  of cannotPlayInCup:
    let time = if news.eligibility == waitsForQuarterFinal: "until the Quarter Final stage."
               else: "this season."
    Message(team: club, title: player.secondName & " ineligible",
            text: "Due to UEFA registration rules, " & player.fullName &
              " is ineligible to play in the " & game.competitions[news.cup].name & " " & time)
  of hasSigned:
    Message(team: club, title: player.fullName & " Signs",
            text: game.describeSigning(news, player))
