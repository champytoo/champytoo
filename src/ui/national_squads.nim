## The squads of countries: the news about them, and the page to call up a player.

import std/[options, sequtils]
import ../sim/games
import ../sim/countries/national_squads
import ../sim/matches/matches
import display, languages, names, page, page_parts, wording

# --- National squads ---
# What is said about national squads: for which matches they are, and who has to go to them.

type SquadProblem* = enum
  ## What is wrong with the squad that a person has named.
  nobodyNamed, tooFew, tooMany

const tournaments = [worldCup, europeanChampionship]

func listOpponents(gathering: Gathering; team: ClubId): seq[ClubId] =
  gathering.fixtures.mapIt(it.opponentOf(team))

func describe*(game: Game; gathering: Gathering; team: ClubId): string =
  ## A squad by its matches, such as `squad to play Italy and Malta`. The original has no words for
  ## one without matches, and shows what is left in its memory.
  for fixture in gathering.fixtures:
    for tournament in tournaments:
      if fixture.competition == game.famous[tournament]:
        return tr("{competition} squad", competition = game.competitions[fixture.competition].name)
  let opponents = gathering.listOpponents(team).mapIt(game.clubs[it].englishLongName)
  case opponents.len
  of 0: tr"squad"
  of 1:
    let match = gathering.fixtures[0]
    tr("squad for the {round} match against {opponent}", opponent = opponents[0],
       round = game.nameRound(match.competition, match.round, fullForm))
  else: tr("squad to play {opponents}", opponents = opponents.joinNames)

func askForSquad*(team: ClubId; squad: string; least: int): Message =
  Message(team: team, title: tr"International Squad",
          text: tr("You must now name a minimum of {number} players in your {squad}.",
                   number = spell(least), squad = squad))

func findProblem*(count, least: int): Option[SquadProblem] =
  ## What is wrong with a squad of so many.
  const most = mostNamed
  if count == 0: some(nobodyNamed)
  elif count < least: some(tooFew)
  elif count > most: some(tooMany)
  else: none(SquadProblem)

func complain*(team: ClubId; squad: string; problem: SquadProblem; count, least: int): Message =
  let demand = tr("You must name at least {number} players in your {squad}.",
                  number = spell(least), squad = squad) & " "
  case problem
  of nobodyNamed: Message(team: team, title: tr"No Players Named",
                          text: demand & tr"You have not named any.")
  of tooFew: Message(team: team, title: tr"Too Few Players",
                     text: demand & tr("You have named only {number}.", number = spell(count)))
  of tooMany:
    let limit = tr("You are allowed to name a maximum of {number} players in your {squad}.",
                   number = spell(mostNamed), squad = squad)
    Message(team: team, title: tr"Too Many Players",
            text: limit & " " & tr("You have named {number}.", number = spell(count)))

func write(game: Game; team: ClubId; text: string): Message =
  Message(team: team, text: text, title: if game.clubs[team].isUnder21: tr"Under 21 Call Up"
                                         else: tr"International Call Up")

func listNames(game: Game; players: seq[PlayerId]): string =
  players.mapIt(game.players[it].fullName).joinNames

func tellCalledUp*(game: Game; team: ClubId; players: seq[PlayerId]; squad: string): Message =
  ## Who has to go to a national team. That of the players under 21 has just a squad.
  game.write(team, trCount(players.len, "{names} has been called up to the {country} {squad}.",
                           "{names} have been called up to the {country} {squad}.",
                           names = game.listNames(players),
                           country = game.clubs[team].englishLongName,
                           squad = if game.clubs[team].isUnder21: tr"squad" else: squad))

func tellAdded*(game: Game; team: ClubId; players: seq[PlayerId]; squad: string): Message =
  ## Who has to go there instead of those who have withdrawn.
  game.write(team, trCount(players.len, "{names} has been added to the {country} {squad}.",
                           "{names} have been added to the {country} {squad}.",
                           names = game.listNames(players),
                           country = game.clubs[team].englishLongName, squad = squad))

# --- Call up ---
# The page on which a person calls up a player for a country, and all that is said there.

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
