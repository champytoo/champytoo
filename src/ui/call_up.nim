## The page on which a person calls up a player for a country, and all that is said there.

import std/strutils
import ../sim/games
import display, menu, names, page, wording

type
  CallUpAction* = enum
    ## The buttons of the page.
    callUpNow, withdrawFromSquad, addToShortlist, takeOffShortlist
  Subject* = object
    ## Whom it is about.
    player*: Player
    team*: ClubId ## the country that he plays for
    squad*: string ## which squad that is, in words

const
  actionTexts: array[CallUpAction, string] = [
    "International Call Up", "Withdraw From Squad", "Add To Shortlist", "Take Off Shortlist"]

func callUpPage*(lettering: Lettering; game: Game; subject: Subject;
                 isInSquad, isOnShortlist: bool): Page =
  let nation = game.clubs[subject.team]
  let actions = [if isInSquad: withdrawFromSquad else: callUpNow,
                 if isOnShortlist: takeOffShortlist else: addToShortlist]
  var menu = Menu(title: nation.englishLongName, colors: nation.homeColors,
                  subtitle: subject.player.fullName)
  for action in actions: menu.items.add MenuItem(text: actionTexts[action], number: ord(action))
  menuPage(lettering, game, menu)

func say(subject: Subject; title, text: string): Message =
  ## A message in which `$1` is the second name of the player or his full one, and `$2` the squad.
  Message(team: subject.team, title: title % subject.player.secondName,
          text: text % [subject.player.fullName, subject.squad])

func askWhetherToCallUp*(subject: Subject): Message =
  subject.say("Call up $1", "Call up $1 to the $2 ?")

func tellCalledUp*(subject: Subject): Message =
  subject.say("$1 Called Up", "$1 has now been called up to the $2.")

func tellSquadIsFull*(subject: Subject; count, most: int): Message =
  let isAbove = if count == most: "" else: "more than "
  subject.say("Maximum Squad Size", "You have already named " & isAbove & "the maximum of " &
    spell(most) & " players in your $2.")

func tellItIsTooLate*(subject: Subject): Message =
  subject.say("Squad Named",
              "The $2 has already been named. It is too late to name any more players.")

func askWhetherToWithdraw*(subject: Subject): Message =
  let what = if subject.player.daysInjured != 0: "Withdraw the injured" else: "Withdraw"
  subject.say("Withdraw $1", what & " $1 from the $2 ?")

func tellWithdrawn*(subject: Subject): Message =
  subject.say("$1 Withdrawn", "$1 has now been withdrawn from the $2.")

func tellShortlisted*(subject: Subject): Message =
  subject.say("$1 Shortlisted", "$1 has now been added to your shortlist.")

func tellShortlistIsFull*(subject: Subject): Message =
  subject.say("Shortlist Full", "You already have the maximum of " & spell(shortlistSize) &
    " players on your shortlist.")

func askWhetherToForget*(subject: Subject): Message =
  subject.say("Remove From Shortlist", "Remove $1 from your shortlist ?")

func tellForgotten*(subject: Subject): Message =
  subject.say("$1 Removed From Shortlist", "$1 has now been removed from your shortlist.")
