## The page on which a person calls up a player for a country, and all that is said there.

import ../sim/games
import display, languages, menu, names, page, wording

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
  actionTexts: array[CallUpAction, Text] = [
    english"International Call Up", english"Withdraw From Squad", english"Add To Shortlist",
    english"Take Off Shortlist"]

func callUpPage*(lettering: Lettering; game: Game; subject: Subject;
                 isInSquad, isOnShortlist: bool): Page =
  let nation = game.clubs[subject.team]
  let actions = [if isInSquad: withdrawFromSquad else: callUpNow,
                 if isOnShortlist: takeOffShortlist else: addToShortlist]
  var menu = Menu(title: nation.englishLongName, colors: nation.homeColors,
                  subtitle: subject.player.fullName)
  for action in actions:
    menu.items.add MenuItem(text: actionTexts[action].tr, number: ord(action))
  menuPage(lettering, game, menu)

func say(subject: Subject; title, text: string): Message =
  Message(team: subject.team, title: title, text: text)

func askWhetherToCallUp*(subject: Subject): Message =
  let player = subject.player
  subject.say(tr("Call up {name}", name = player.secondName),
              tr("Call up {name} to the {squad} ?", name = player.fullName, squad = subject.squad))

func tellCalledUp*(subject: Subject): Message =
  let player = subject.player
  subject.say(tr("{name} Called Up", name = player.secondName),
              tr("{name} has now been called up to the {squad}.", name = player.fullName,
                 squad = subject.squad))

func tellSquadIsFull*(subject: Subject; count, most: int): Message =
  let (number, squad) = (spell(most), subject.squad)
  subject.say(tr"Maximum Squad Size",
              if count == most:
                tr("You have already named the maximum of {number} players in your {squad}.",
                   number = number, squad = squad)
              else:
                tr("You have already named more than the maximum of {number} players in your " &
                   "{squad}.", number = number, squad = squad))

func tellItIsTooLate*(subject: Subject): Message =
  subject.say(tr"Squad Named",
              tr("The {squad} has already been named. It is too late to name any more players.",
                 squad = subject.squad))

func askWhetherToWithdraw*(subject: Subject): Message =
  let (name, squad) = (subject.player.fullName, subject.squad)
  subject.say(tr("Withdraw {name}", name = subject.player.secondName),
              if subject.player.daysInjured != 0:
                tr("Withdraw the injured {name} from the {squad} ?", name = name, squad = squad)
              else: tr("Withdraw {name} from the {squad} ?", name = name, squad = squad))

func tellWithdrawn*(subject: Subject): Message =
  let player = subject.player
  subject.say(tr("{name} Withdrawn", name = player.secondName),
              tr("{name} has now been withdrawn from the {squad}.", name = player.fullName,
                 squad = subject.squad))

func tellShortlisted*(subject: Subject): Message =
  let player = subject.player
  subject.say(tr("{name} Shortlisted", name = player.secondName),
              tr("{name} has now been added to your shortlist.", name = player.fullName))

func tellShortlistIsFull*(subject: Subject): Message =
  subject.say(tr"Shortlist Full",
              tr("You already have the maximum of {number} players on your shortlist.",
                 number = spell(shortlistSize)))

func askWhetherToForget*(subject: Subject): Message =
  subject.say(tr"Remove From Shortlist",
              tr("Remove {name} from your shortlist ?", name = subject.player.fullName))

func tellForgotten*(subject: Subject): Message =
  let player = subject.player
  subject.say(tr("{name} Removed From Shortlist", name = player.secondName),
              tr("{name} has now been removed from your shortlist.", name = player.fullName))
