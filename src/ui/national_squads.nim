## What is said about national squads: for which matches they are, and who has to go to them.

import std/[options, sequtils]
import ../sim/games
import ../sim/countries/[gatherings, national_squads]
import ../sim/matches/matches
import display, languages, names, round_names, wording

type SquadProblem* = enum
  ## What is wrong with the squad that a person has named.
  nobodyNamed, tooFew, tooMany

const tournaments = [worldCup, europeanChampionship]

func listOpponents*(gathering: Gathering; team: ClubId): seq[ClubId] =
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
