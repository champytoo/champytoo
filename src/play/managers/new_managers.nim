## Let people join the game: each chooses a team and gives a name.

import std/[options, strutils]
import ../../sim/teams
import ../../sim/managers/manager_years
import ../../ui/[display, languages, notices, wording]
import ../../world/[bookkeeping, jobs, worlds]
import ../menus/menus
import ../teams/team_pages

const mostWithLittleSpace* = 399 ## managers in the original, with those who have retired

func noParticipants(): Message =
  Message(heading: gameName, title: tr"No Participants",
          text: tr"At least one person must select a club to manage.")

func noSpace(): Message =
  Message(heading: gameName, title: tr"No More Space",
          text: tr"There is no space to add any more managers.")

func tooManyPeople(): Message =
  Message(heading: gameName, title: tr"Maximum Participants",
          text: tr("A maximum of {number} people are allowed to participate in one game.",
                   number = numberWord(mostHumans)))

proc askForName(display: Display; game: Game; number: int): Option[array[2, string]] =
  ## The first and the second name of a new person. One of them is enough.
  var names: array[2, string]
  for i, prompt in [tr"Please enter your first name", tr"Please enter your second name"]:
    let name = display.askForText(TextRequest(title: tr("Player #{number} Name", number = number),
                                              prompt: prompt, mostLetters: mostNameLetters,
                                              needsText: i == 1 and names[0].isEmptyOrWhitespace),
                                  game)
    if name.isNone: return
    names[i] = name.get
  some(names)

proc join(menus: Menus; team: ClubId; manager: Manager) =
  ## Let a new person lead a team, and tell what this means for its manager so far.
  let news = News()
  menus.world.join(team, manager, news, menus.kept)
  news.show(menus.display)

proc letJoin(menus: Menus; team: ClubId) =
  ## Let the next person lead a team, if they are sure and may.
  template game: untyped = menus.game
  let number = game.humans.len + 1
  let teamName = game.clubs[team].englishLongName
  if not menus.display.confirm(Message(team: team, title: tr"Add Manager", isLine: true,
                                       text: tr("Player #{number} to manage {team} ?",
                                                number = number, team = teamName))):
    return
  let names = menus.display.askForName(game, number)
  if names.isNone: return
  let manager = game.newManager(team, names.get[0], names.get[1])
  if game.mayLead(team, manager.firstName, manager.secondName):
    menus.join(team, manager)
  else:
    menus.display.tell(Message(team: team, title: tr"International Manager",
      text: tr("You are not allowed to choose to be manager of {team}. If you gain a good " &
               "reputation at club level, you may then be offered the job.", team = teamName)))

proc addManagers*(menus: Menus) =
  ## Let people join until nobody wants to any more. There has to be at least one, or the player
  ## goes back, for which the original has no button. It only has room for sixteen, and for no
  ## others once there have been `mostWithLittleSpace` managers in the game.
  let lacksSpace = noSpaceForManagers in menus.kept
  while true:
    template game: untyped = menus.game
    let request = game.requestVacantTeam(number = game.humans.len + 1,
                                         if lacksSpace: mostHumans else: int.high)
    let choice = menus.display.chooseTeam(game, request,
      canCancel = game.humans.len == 0 and menus.version != "")
    let team = choice.team
    if team.isNone:
      if game.humans.len > 0 or choice.isGoingBack and not game.isBeingSetUp: return
      if choice.isGoingBack: menus.quitUnsaved
      else: menus.display.tell(noParticipants())
    elif lacksSpace and game.humans.len >= mostHumans:
      menus.display.tell(tooManyPeople())
      menus.display.waitForRelease
    elif lacksSpace and game.managers.len >= mostWithLittleSpace:
      menus.display.tell(noSpace())
      return
    elif game.isLedByHuman(team.get):
      menus.display.tell(Message(team: team.get, text: tr"Team already chosen", isLine: true))
    else: menus.letJoin(team.get)
