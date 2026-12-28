## How competitions ended in the years before the game begins. `past_finals.txt` has the list.

import std/[options, parseutils, strutils, tables]

type NamedFinal* = object
  ## The end of a competition in one year, by the names of the teams.
  year*: int
  host*: string ## the country where it was held; empty if that says nothing
  winner*: Option[string]
  runnerUp*: string
  isShared*: bool ## both have won

const
  finals = staticRead("past_finals.txt")
  firstYear = 1900
  misnamed = {"Sporting Lisbon": "Sporting L", "Stuttgart Kickers": "Kickers",
    "Wolfsburg": "VfB Wolfsburg", "Marítimo": "Maritímo",
    "Vitória Guimarães": "Guimarães"}.toTable
    ## What the original looks for instead: another club has a name that begins so, or none has.

func cut(text, divider: string): (string, string) =
  ## What is before and behind a divider. Without one there is nothing behind it.
  let parts = text.split(divider, maxsplit = 1)
  (parts[0], if parts.len > 1: parts[1] else: "")

func toFinal(line: string): NamedFinal =
  ## Read a line such as `94 Brazil, Italy in USA` or `91 Arsenal = Tottenham`.
  var year: int
  let yearSize = line.parseInt(year)
  let (teams, host) = line[yearSize + 1 .. ^1].cut(" in ")
  result = NamedFinal(year: firstYear + year, host: host, isShared: " = " in teams)
  let (winner, runnerUp) = teams.cut(if result.isShared: " = " else: ", ")
  if winner != "-": result.winner = some(winner)
  result.runnerUp = runnerUp

func readPastFinals*(): Table[string, seq[NamedFinal]] =
  ## The ends of each competition by its mark, the last one first.
  var mark = ""
  result = initTable[string, seq[NamedFinal]]()
  for line in finals.splitLines:
    if line == "" or line[0] == '#': continue
    if line[0] in Digits: result[mark].add line.toFinal
    else:
      mark = line
      result[mark] = @[]

func misname*(name: string): string = misnamed.getOrDefault(name, name)
  ## How the original calls a club when it looks for it.
