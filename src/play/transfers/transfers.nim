## Let the player look at the lists of transfers.

import std/options
import ../../sim/games
import ../../sim/transfers/transfers
import ../../ui/[bars, display, months, page, transfers]

const
  monthButtons = @["<< Month", "Month >>"]
  monthButtonsWidth = 141
  directionButtonWidth = 101
  directionNames: array[Direction, string] = ["Players In", "Players Out"]

proc browse(display: Display; game: Game; view: TransferView): Option[int] =
  ## Turn the pages of a list until the player leaves it, or presses one of the buttons above it,
  ## whose number is returned.
  var shown = 1
  while true:
    display.show(transferListPage(display.lettering, game, view, shown))
    var number = display.ask
    while number == view.previousTarget and shown == 1 or
        number == view.nextTarget and shown >= view.pageCount:
      number = display.ask
    if number == doneTarget: break
    if number < view.buttons.len: return some(number)
    if number == view.previousTarget: dec shown
    elif number == view.nextTarget: inc shown
  none(int)

proc showLatestTransfers*(display: Display; game: Game; transfers: sink seq[Transfer]) =
  ## Show the transfers since the player last went on. The pages that this one leads to can add
  ## some, so it has a copy of the list (`sink`).
  discard display.browse(game, TransferView(title: "Transfers", colors: titleColors,
                                            subtitle: "Most Recent",
                                            transfers: game.listLatest(transfers)))

proc showMonths*(display: Display; game: Game; transfers: sink seq[Transfer];
                 page: TransferPage; keepsWrongYear: bool) =
  ## Show one of the monthly lists month by month, beginning with this one.
  let list = MonthlyList(page)
  let today = CalendarMonth(year: game.today.get.year, month: game.today.get.month)
  var month = today
  while true:
    let button = display.browse(game, TransferView(
      title: page.name, colors: titleColors, subtitle: month.describe, buttons: monthButtons,
      buttonsWidth: monthButtonsWidth,
      transfers: game.listMonth(transfers, list, month.month)))
    if button.isNone: return
    month = turnMonth(today, month, if button.get == 0: -1 else: 1, keepsWrongYear)

proc showTeamTransfers*(display: Display; game: Game; transfers: sink seq[Transfer];
                        team: ClubId) =
  ## Show who came to a team, and at a click who left it. The pages that this one leads to can add
  ## transfers and change the club, so it has a copy (`sink`) of the list and of the name.
  var direction = playersIn
  while true:
    let other = if direction == playersIn: playersOut else: playersIn
    let view = TransferView(
      title: game.clubs[team].englishLongName, colors: game.clubs[team].homeColors,
      subtitle: directionNames[direction] & " " & describeSeason(game.season),
      buttons: @[directionNames[other]], buttonsWidth: directionButtonWidth,
      transfers: transfers.listTeam(team, direction),
      clubs: if direction == playersIn: onlyOldClub else: onlyNewClub)
    if display.browse(game, view).isNone: return
    direction = other
