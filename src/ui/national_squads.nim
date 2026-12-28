## What is said about national squads: for which matches they are, and who has to go to them.

import std/[options, sequtils]
import ../sim/games
import ../sim/countries/[gatherings, national_squads]
import ../sim/matches/matches
import display, names, round_names, wording

type SquadProblem* = enum
  ## What is wrong with the squad that a person has named.
  nobodyNamed, tooFew, tooMany

const
  callUpTitles: array[bool, string] = ["International Call Up", "Under 21 Call Up"]
  tournaments = [worldCup, europeanChampionship]

func listOpponents*(gathering: Gathering; team: ClubId): seq[ClubId] =
  gathering.fixtures.mapIt(it.opponentOf(team))

func describe*(game: Game; gathering: Gathering; team: ClubId): string =
  ## A squad by its matches, such as `squad to play Italy and Malta`. The original has no words for
  ## one without matches, and shows what is left in its memory.
  for fixture in gathering.fixtures:
    for tournament in tournaments:
      if fixture.competition == game.famous[tournament]:
        return game.competitions[fixture.competition].name & " squad"
  let opponents = gathering.listOpponents(team).mapIt(game.clubs[it].englishLongName)
  case opponents.len
  of 0: "squad"
  of 1:
    let match = gathering.fixtures[0]
    "squad for the " & game.nameRound(match.competition, match.round, fullForm) &
      " match against " & opponents[0]
  else: "squad to play " & opponents.joinNames

func askForSquad*(team: ClubId; squad: string; least: int): Message =
  Message(team: team, title: "International Squad",
          text: "You must now name a minimum of " & spell(least) & " players in your " & squad &
            ".")

func findProblem*(count, least: int): Option[SquadProblem] =
  ## What is wrong with a squad of so many.
  const most = mostNamed
  if count == 0: some(nobodyNamed)
  elif count < least: some(tooFew)
  elif count > most: some(tooMany)
  else: none(SquadProblem)

func complain*(team: ClubId; squad: string; problem: SquadProblem; count, least: int): Message =
  let demand = "You must name at least " & spell(least) & " players in your " & squad & ". "
  case problem
  of nobodyNamed: Message(team: team, title: "No Players Named",
                          text: demand & "You have not named any.")
  of tooFew: Message(team: team, title: "Too Few Players",
                     text: demand & "You have named only " & spell(count) & ".")
  of tooMany: Message(team: team, title: "Too Many Players",
                      text: "You are allowed to name a maximum of " & spell(mostNamed) &
                        " players in your " & squad & ". You have named " & spell(count) & ".")

func tellWho(game: Game; team: ClubId; players: seq[PlayerId]; what, squad: string): Message =
  let names = players.mapIt(game.players[it].fullName)
  Message(team: team, title: callUpTitles[game.clubs[team].isUnder21],
          text: names.joinNames & (if names.len == 1: " has" else: " have") & " been " & what &
            " to the " & game.clubs[team].englishLongName & " " & squad & ".")

func tellCalledUp*(game: Game; team: ClubId; players: seq[PlayerId]; squad: string): Message =
  ## Who has to go to a national team. That of the players under 21 has just a squad.
  game.tellWho(team, players, "called up", if game.clubs[team].isUnder21: "squad" else: squad)

func tellAdded*(game: Game; team: ClubId; players: seq[PlayerId]; squad: string): Message =
  ## Who has to go there instead of those who have withdrawn.
  game.tellWho(team, players, "added", squad)
