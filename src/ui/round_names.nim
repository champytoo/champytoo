## What the rounds of competitions are called.

import ../sim/games
import languages

type NameForm* = enum
  ## How a round is named, such as the replay of a cup's first round.
  shortForm ## `FA Cup 1st Rnd Rep`
  fullForm ## `FA Challenge Cup First Round Replay`
  shortStageForm ## without the replay or the leg
  fullStageForm

const shortNames: array[RoundStage, Text] = [
  Text"", english"Prl Rnd", english"1st Rnd", english"2nd Rnd", english"3rd Rnd", english"4th Rnd",
  english"5th Rnd", english"6th Rnd", english"Q/Final", english"Semi", english"Final",
  english"Ch/League", english"Groups", english"Opener", english"1st Phase", english"2nd Phase",
  english"3rd/4th Pl", Text"Unused", english"Dom Semi", english"Dom Final", english"Area Q/Final",
  english"Area Semi", english"Area Final", Text""]

func name(stage: RoundStage; count: int): string =
  ## In full. The stages from the quarter finals on are called after their matches, of which there
  ## can be several.
  case stage
  of noStage, friendlyMatch: ""
  of preliminaryRound: tr"Preliminary Round"
  of firstRound: tr"First Round"
  of secondRound: tr"Second Round"
  of thirdRound: tr"Third Round"
  of fourthRound: tr"Fourth Round"
  of fifthRound: tr"Fifth Round"
  of sixthRound: tr"Sixth Round"
  of quarterFinal: trCount(count, "Quarter Final", "Quarter Finals")
  of semiFinal: trCount(count, "Semi Final", "Semi Finals")
  of final: trCount(count, "Final", "Finals", context = "in full")
  of championsLeagueStage: tr"Champions League"
  of groupStage: tr"Group Stage"
  of openingMatch: tr"Opening Match"
  of firstPhase: tr"First Phase"
  of secondPhase: tr"Second Phase"
  of thirdPlacePlayoff: trCount(count, "Third/Fourth Playoff", "Third/Fourth Playoffs")
  of unusedStage: "Unused"
  of domesticSemiFinal: trCount(count, "Domestic Semi Final", "Domestic Semi Finals")
  of domesticFinal: trCount(count, "Domestic Final", "Domestic Finals")
  of areaQuarterFinal: trCount(count, "Area Quarter Final", "Area Quarter Finals")
  of areaSemiFinal: trCount(count, "Area Semi Final", "Area Semi Finals")
  of areaFinal: trCount(count, "Area Final", "Area Finals", context = "in full")

func nameInFull(round: CompetitionRound; count: int): string =
  case round.leg
  of singleMatch: round.stage.name(count)
  of replayedMatch: trCount(count, "{round} Replay", "{round} Replays", round = round.stage.name(1))
  of firstLeg:
    trCount(count, "{round} First Leg", "{round} First Legs", round = round.stage.name(1))
  of secondLeg:
    trCount(count, "{round} Second Leg", "{round} Second Legs", round = round.stage.name(1))

func nameInShort(round: CompetitionRound): string =
  let stage = shortNames[round.stage].tr
  case round.leg
  of singleMatch: stage
  of replayedMatch: tr("{round} Rep", round = stage)
  of firstLeg: tr("{round}, L1", round = stage)
  of secondLeg: tr("{round}, L2", round = stage)

func name*(round: CompetitionRound; form: NameForm; count = 1): string =
  ## The name of a round without its competition; empty for one of a league. In full it can be that
  ## of several matches, such as `Semi Finals`.
  case form
  of shortForm: round.nameInShort
  of fullForm: round.nameInFull(count)
  of shortStageForm: shortNames[round.baseStage].tr
  of fullStageForm: round.baseStage.name(1)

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
  let name = case form
    of shortForm, shortStageForm: competition.shortName
    of fullForm, fullStageForm: competition.name
  let stage = game.round(id, round).name(form)
  if stage == "": name else: tr("{competition} {round}", competition = name, round = stage)
