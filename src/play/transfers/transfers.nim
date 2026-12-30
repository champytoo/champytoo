## Let the player look at the lists of transfers.

import std/[options, sequtils]
import ../../sim/games
import ../../sim/transfers/transfers
import ../../ui/[display, languages, page, page_parts, transfers, wording]

const
  stepButtonWidth = 70
  directionButtonWidth = 101

proc browse(display: Display; game: Game; view: TransferView): Option[int] =
  ## Turn the pages of a list until the player leaves it, or presses one of the buttons above it,
  ## whose number is returned.
  result = none(int)
  var shown = 1
  while true:
    display.show(transferListPage(display.lettering, game, view, shown))
    while true: # until a button leads somewhere
      let number = display.ask
      if number == doneTarget: return
      if number < view.buttons.len: return some(number)
      if number notin [view.previousTarget, view.nextTarget]: break
      let step = if number == view.nextTarget: 1 else: -1
      let next = display.turnPage(shown, view.pageCount, step)
      if next != shown:
        shown = next
        break

proc showLatestTransfers*(display: Display; game: Game; transfers: sink seq[Transfer]) =
  ## Show the transfers since the player last went on. The pages that this one leads to can add
  ## some, so it has a copy of the list (`sink`).
  discard display.browse(game, TransferView(title: tr"Transfers", colors: titleColors,
                                            subtitle: tr"Most Recent",
                                            transfers: game.listLatest(transfers)))

proc showMonths*(display: Display; game: Game; transfers: sink seq[PastTransfer];
                 page: TransferPage; keepsWrongYear: bool) =
  ## Show one of the monthly lists month by month, beginning with this one. There are buttons for
  ## whole years too, once the game has lasted longer than one.
  let list = MonthlyList(page)
  let months = transfers.findMonths(game.today.get)
  let isLong = months.hasMoreThanAYear and not keepsWrongYear
  let steps = if isLong: @[-12, -1, 1, 12] else: @[-1, 1]
  var month = monthOf(months.last)
  while true:
    let button = display.browse(game, TransferView(
      title: page.name, colors: titleColors, subtitle: month.describe,
      buttonsWidth: steps.len * stepButtonWidth + 1,
      buttons: if isLong: @[tr"<< Year", tr"<< Month", tr"Month >>", tr"Year >>"]
               else: @[tr"<< Month", tr"Month >>"],
      transfers: game.listMonth(transfers, list, month, ofAnyYear = keepsWrongYear)))
    if button.isNone: return
    let step = steps[button.get]
    month = if keepsWrongYear: turnMonthWrongly(monthOf(months.last), month, step)
            else: monthOf(months.turn(count(month), step))

proc showTeamTransfers*(display: Display; game: Game; transfers: sink seq[PastTransfer];
                        team: ClubId; isBySeason: bool) =
  ## Show who came to a team, and at a click who left it, in each season. The original only has the
  ## last twelve months, which it calls this season. The pages that this one leads to can add
  ## transfers and change the club, so it has a copy (`sink`) of the list and of the name.
  let ours = transfers.filterIt(team in [it.transfer.oldClub, it.transfer.newClub])
  let seasons = if isBySeason: ours.findSeasons(game.today.get)
                else: Span(first: game.season, last: game.season)
  var direction = playersIn
  var season = seasons.last
  while true:
    let other = if direction == playersIn: playersOut else: playersIn
    let name = describeSeason(season)
    var view = TransferView(
      title: game.clubs[team].englishLongName, colors: game.clubs[team].homeColors,
      subtitle: if direction == playersIn: tr("Players In {season}", season = name)
                else: tr("Players Out {season}", season = name),
      buttons: @[if other == playersIn: tr"Players In" else: tr"Players Out"],
      transfers: ours.listTeam(team, direction).filterIt(
        not isBySeason or it.transfer.date.seasonOf == season),
      clubs: if direction == playersIn: onlyOldClub else: onlyNewClub)
    if seasons.first < seasons.last: view.buttons.add [tr"<< Season", tr"Season >>"]
    view.buttonsWidth = directionButtonWidth * view.buttons.len
    let button = display.browse(game, view)
    if button.isNone: return
    case button.get
    of 0: direction = other
    of 1: season = seasons.turn(season, -1)
    else: season = seasons.turn(season, 1)
