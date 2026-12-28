## Let people join the game: each chooses a team and gives a name.

import std/[options, strutils]
import ../mode/[team_choice, typing]
import ../sim/[new_managers, teams]
import ../ui/[display, notices, number_words]
import ../world/[jobs, news, worlds]
import front_office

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

proc join(office: FrontOffice; team: ClubId; manager: Manager) =
  ## Let a new person lead a team, and tell what this means for its manager so far.
  let news = News()
  office.world.join(team, manager, news)
  news.show(office.display)

proc letJoin(office: FrontOffice; team: ClubId) =
  ## Let the next person lead a team, if they are sure and may.
  template game: untyped = office.game
  let number = game.humans.len + 1
  let teamName = game.clubs[team].englishLongName
  if not office.display.confirm(Message(team: team, title: "Add Manager", isLine: true,
                                        text: "Player #$1 to manage $2 ?" % [$number, teamName])):
    return
  let names = office.display.askForName(game, number)
  if names.isNone: return
  let manager = game.newManager(team, names.get[0], names.get[1])
  if game.mayLead(team, manager.firstName, manager.secondName):
    office.join(team, manager)
  else:
    office.display.tell(Message(team: team, title: "International Manager",
      text: "You are not allowed to choose to be manager of " & teamName & ". If you gain a good " &
        "reputation at club level, you may then be offered the job."))

proc addManagers*(office: FrontOffice) =
  ## Let people join until nobody wants to any more. There has to be at least one.
  while true:
    template game: untyped = office.game
    let request = game.requestVacantTeam(number = game.humans.len + 1)
    let team = office.display.chooseTeam(game, request).team
    if team.isNone:
      if game.humans.len > 0: return
      office.display.tell(noParticipants)
    elif game.humans.len >= mostHumans:
      office.display.tell(tooManyPeople)
      office.display.waitForRelease
    elif office.lacksSpace and game.managers.len >= mostWithLittleSpace:
      office.display.tell(noSpace)
      return
    elif game.isLedByHuman(team.get):
      office.display.tell(Message(team: team.get, text: "Team already chosen", isLine: true))
    else: office.letJoin(team.get)
