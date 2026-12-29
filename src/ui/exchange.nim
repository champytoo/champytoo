## The page with the players who can be a part of the price for another one.

import std/options
import ../sim/games
import bars, dialog, languages, money, names, offer, page, position_names

type
  ExchangeSide* = enum
    ## Whose word the list is.
    sellerWants ## from the shortlist of the club that sells
    buyerOffers ## the club that buys would let them go
    playersAgree ## both clubs are led by people, so it depends on the players
  ExchangeCandidate* = object
    id*: PlayerId
    worth*: float
  ExchangeView* = object
    side*: ExchangeSide
    buyer*, seller*: ClubId
    candidates*: seq[ExchangeCandidate]
    namesWrongClub*: bool ## the bug of the original that the list says it is the seller's

const
  switchArea = area(0, 57, 101, 21)
  listDialog = Dialog(area: area(20, 120, 601, 301), rowCount: 15)
  halfWeights = [5, 2, 2, 5, 2, 2]
  halfColumns = halfWeights.len div 2
  nameStyle = style(large, silver)
  positionStyle = style(small, lightCyan)
  worthStyle = style(medium, orange)

func explain(game: Game; view: ExchangeView): string =
  case view.side
  of sellerWants: tr("{club} are interested in the following :-",
                     club = game.clubs[view.seller].englishLongName)
  of buyerOffers:
    let club = if view.namesWrongClub: view.seller else: view.buyer
    tr("{club} will exchange any of the following :-", club = game.clubs[club].englishLongName)
  of playersAgree: tr"The following players are interested :-"

func describeNobody*(game: Game; view: ExchangeView): string =
  ## What to tell if there is nobody to choose.
  case view.side
  of sellerWants: tr("{club} are not interested in anyone.",
                     club = game.clubs[view.seller].englishLongName)
  of buyerOffers: tr("{club} will not exchange anyone.",
                     club = game.clubs[view.buyer].englishLongName)
  of playersAgree: tr"No players are interested."

func leader*(view: ExchangeView): ClubId =
  ## The club whose name is above the page.
  case view.side
  of sellerWants, playersAgree: view.buyer
  of buyerOffers: view.seller

func candidateRow(place, count: int): seq[Area] =
  ## The columns for a candidate. They are in two halves, half a row below the others.
  let isRight = count > 1 and place >= count div 2
  let row = place - (if isRight: count div 2 else: 0) + 1
  var area = listDialog.row(row)
  area.y += listDialog.row(0).height div 2
  let columns = area.columns(halfWeights)
  if isRight: columns[halfColumns .. ^1] else: columns[0 ..< halfColumns]

func addCandidate(page: var Page; game: Game; view: ExchangeView; place: int) =
  template player: untyped = game.players[view.candidates[place].id]
  let columns = candidateRow(place, view.candidates.len)
  page.writeLeft(columns[0], " " & player.shortName, nameStyle)
  page.addTarget(firstExchangeTarget + place, columns[0], player = some(view.candidates[place].id))
  page.writeLeft(columns[1], " " & player.describePositions, positionStyle)
  page.writeLeft(columns[2], " " & describePrice(view.candidates[place].worth), worthStyle)

func exchangePage*(lettering: Lettering; game: Game; view: ExchangeView): Page =
  template club: untyped = game.clubs[view.leader]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(tr"Part Exchange")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  result.addSwitch(switchArea, tr"Exchange", exchangeTarget)
  discard result.addDialog(listDialog, game.explain(view), mostRows = 1)
  for place in 0 ..< view.candidates.len: result.addCandidate(game, view, place)
  result.addBar(bottomBar, [cancelButton])
  result.back = some(doneTarget)

func newChoosingPart*(lettering: Lettering; isChoosing: bool): Page =
  ## The button that lets clicks choose alone.
  result = newPage(lettering)
  result.addSwitch(switchArea, tr"Exchange", exchangeTarget, isChoosing)
