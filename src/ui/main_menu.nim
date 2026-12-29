## The menus that everything else is reached from: the front one, and those of managers and options.

import std/options
import ../sim/games
import bars, dates, languages, menu, page

type
  MainItem* = enum
    goOnItem = "Done", competitionsItem = "Competition Info", squadsItem = "Squad Details"
    managersItem = "Manager Info", transfersItem = "Player Search & Transfers"
    boardItem = "Board & FA Confidence", optionsItem = "Save Game & Options"
  ManagersItem* = enum
    reputationsItem = "Overall Reputations", pointsItem = "Performance Points"
    jobNewsItem = "Job News", addItem = "Add More Managers", resignItem = "Resign As Manager"
    holidayItem = "Manager Holiday", retireItem = "Retire as Manager"
    hallOfFameItem = "Hall Of Fame"
  OptionsItem* = enum
    saveItem = "Save Game", creditsItem = "Credits", fanClubItem = "CM Fan Club"
    choicesItem = "Game Options"

const managersPhoto* = Photo(file: "bobby.pcx")

func listItems(Item: typedesc[enum]): seq[MenuItem] =
  ## A button for each value.
  result = @[]
  for item in Item: result.add MenuItem(text: item.trName, number: ord(item))

func describeSeason(game: Game): string =
  ## Which season of the game it is, and whether it is over.
  if game.isCloseSeason: tr("Close Season #{number}", number = game.seasonsBegun)
  else: tr("Season #{number}", number = game.seasonsBegun)

func mainMenuPage*(lettering: Lettering; game: Game): Page =
  ## The front menu, on any photo. At the bottom it has words but no button.
  let menu = Menu(photo: anyPhoto, title: describeLong(game.weekday, game.today.get),
                  subtitle: game.describeSeason, items: listItems(MainItem))
  result = menuPage(lettering, game, menu,
                    bottom = barButton(none(int), @[tr"Please Select"], large))
  result.opening.isHome = true

func managersMenu*(): Menu =
  Menu(photo: managersPhoto, title: tr"Manager Information", items: listItems(ManagersItem))

func optionsMenu*(hasChoices: bool): Menu =
  ## `hasChoices` offers what the original did not have: a look at what was decided about the game.
  result = Menu(title: tr"Save Game & Options", items: listItems(OptionsItem))
  if not hasChoices: result.items.setLen(ord(choicesItem))
