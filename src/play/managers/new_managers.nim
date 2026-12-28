## Let people join the game: each chooses a team and gives a name.

import std/[options, strutils]
import ../../sim/teams
import ../../sim/managers/new_managers
import ../../ui/[display, notices, number_words]
import ../../world/[jobs, news, worlds]
import ../menus/menus
import ../teams/team_choice
import ../typing

const
  noParticipants = Message(heading: gameName, title: "No Participants",
                           text: "At least one person must select a club to manage.")
  mostWithLittleSpace* = 399 ## managers in the original, with those who have retired
  noSpace = Message(heading: gameName, title: "No More Space",
                    text: "There is no space to add any more managers.")
  tooManyPeople = Message(heading: gameName, title: "Maximum Participants",
                          text: "A maximum of " & numberWords[mostHumans] &
                            " people are allowed to participate in one game.")

proc askForName(display: Display; game: Game; number: int): Option[array[2, string]] =
  ## The first and the second name of a new person.
  var names: array[2, string]
  for i, which in ["first", "second"]:
    let name = display.askForText(TextRequest(title: "Player #" & $number & " Name",
                                              prompt: "Please enter your " & which & " name",
                                              mostLetters: mostNameLetters), game)
    if name.isNone: return
    names[i] = name.get
  some(names)

proc join(menus: Menus; team: ClubId; manager: Manager) =
  ## Let a new person lead a team, and tell what this means for its manager so far.
  let news = News()
  menus.world.join(team, manager, news)
  news.show(menus.display)

proc letJoin(menus: Menus; team: ClubId) =
  ## Let the next person lead a team, if they are sure and may.
  template game: untyped = menus.game
  let number = game.humans.len + 1
  let teamName = game.clubs[team].englishLongName
  if not menus.display.confirm(Message(team: team, title: "Add Manager", isLine: true,
                                       text: "Player #$1 to manage $2 ?" % [$number, teamName])):
    return
  let names = menus.display.askForName(game, number)
  if names.isNone: return
  let manager = game.newManager(team, names.get[0], names.get[1])
  if game.mayLead(team, manager.firstName, manager.secondName):
    menus.join(team, manager)
  else:
    menus.display.tell(Message(team: team, title: "International Manager",
      text: "You are not allowed to choose to be manager of " & teamName & ". If you gain a good " &
        "reputation at club level, you may then be offered the job."))

proc addManagers*(menus: Menus) =
  ## Let people join until nobody wants to any more. There has to be at least one.
  while true:
    template game: untyped = menus.game
    let request = game.requestVacantTeam(number = game.humans.len + 1,
                                         if menus.lacksSpace: mostHumans else: int.high)
    let team = menus.display.chooseTeam(game, request).team
    if team.isNone:
      if game.humans.len > 0: return
      menus.display.tell(noParticipants)
    elif menus.lacksSpace and game.humans.len >= mostHumans:
      menus.display.tell(tooManyPeople)
      menus.display.waitForRelease
    elif menus.lacksSpace and game.managers.len >= mostWithLittleSpace:
      menus.display.tell(noSpace)
      return
    elif game.isLedByHuman(team.get):
      menus.display.tell(Message(team: team.get, text: "Team already chosen", isLine: true))
    else: menus.letJoin(team.get)
