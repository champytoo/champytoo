## What the rounds of competitions are called.

import ../sim/games

type NameForm* = enum
  ## How a round is named, such as the replay of a cup's first round.
  shortForm ## `FA Cup 1st Rnd Rep`
  fullForm ## `FA Challenge Cup First Round Replay`
  shortStageForm ## without the replay or the leg
  fullStageForm

const
  names: array[RoundStage, string] = [
    "", "Preliminary Round", "First Round", "Second Round", "Third Round", "Fourth Round",
    "Fifth Round", "Sixth Round", "Quarter Final", "Semi Final", "Final", "Champions League",
    "Group Stage", "Opening Match", "First Phase", "Second Phase", "Third/Fourth Playoff",
    "Unused", "Domestic Semi Final", "Domestic Final", "Area Quarter Final", "Area Semi Final",
    "Area Final", ""]
  shortNames: array[RoundStage, string] = [
    "", "Prl Rnd", "1st Rnd", "2nd Rnd", "3rd Rnd", "4th Rnd", "5th Rnd", "6th Rnd", "Q/Final",
    "Semi", "Final", "Ch/League", "Groups", "Opener", "1st Phase", "2nd Phase", "3rd/4th Pl",
    "Unused", "Dom Semi", "Dom Final", "Area Q/Final", "Area Semi", "Area Final", ""]
  legNames: array[Leg, string] = ["", " Replay", " First Leg", " Second Leg"]
  shortLegNames: array[Leg, string] = ["", " Rep", ", L1", ", L2"]

func name*(stage: RoundStage): string = names[stage]

func name*(round: CompetitionRound; form: NameForm): string =
  ## The name of a round without its competition; empty for one of a league.
  case form
  of shortForm: shortNames[round.stage] & shortLegNames[round.leg]
  of fullForm: names[round.stage] & legNames[round.leg]
  of shortStageForm: shortNames[round.baseStage]
  of fullStageForm: names[round.baseStage]

func nameGroup*(names: GroupNames; number: int): string =
  ## The name of a group, by its number from 0.
  func letter(number: int): string = $char(ord('A') + number)
  case names
  of byNumber: $(number + 1)
  of byLetter: letter(number)
  of byLetterAndNumber: letter(number div 2) & $(number mod 2 + 1)

func nameRound*(game: Game; id: CompetitionId; round: int; form: NameForm): string =
  ## The name of a competition and of one of its rounds.
  template competition: untyped = game.competitions[id]
  result = case form
    of shortForm, shortStageForm: competition.shortName
    of fullForm, fullStageForm: competition.name
  let stage = game.round(id, round).name(form)
  if stage != "": result.add " " & stage
