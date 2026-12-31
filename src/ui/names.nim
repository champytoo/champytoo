## What people, countries, positions and rounds are called, and words for how somebody plays.

import std/[options, sequtils, strutils, unicode]
import ../sim/[games, players]
import ../sim/competitions/awards
import ../sim/managers/career_notes
import ../sim/matches/matches
import ../sim/teams/[formations, squads]
import ../sim/transfers/transfers
import languages

# --- Names ---
# How the names of people are written where there is little room.

func shortenSeason*(name: string): string =
  ## `96/97` for `1996-97`, whatever stands beside it, and all other names as they are. The folders
  ## of databases and photos cannot be called so.
  var words = name.split(' ')
  for word in words.mitems:
    if word.len == 7 and word[4] == '-' and allCharsInSet(word[0 .. 3] & word[5 .. 6], Digits):
      word = word[2 .. 3] & "/" & word[5 .. 6]
  words.join(" ")

type Named* = Player | Manager | ReportedName | Winner | Deal | PastTransfer

func fullName*(person: Named): string =
  if person.firstName == "": person.secondName else: person.firstName & " " & person.secondName

func initial(person: Named): string = $person.firstName.runeAt(0)

func shortName*(person: Named): string =
  ## The second name, and one letter of the first.
  if person.firstName == "": person.secondName else: person.secondName & " " & person.initial

func initialedName(person: Named): string =
  ## The second name behind one letter of the first.
  if person.firstName == "": person.secondName else: person.initial & "." & person.secondName

func describeWearer*(club: Club; players: List[PlayerId, Player];
                     number, shirtsInUse: int): string =
  ## The second name of whoever wears a shirt, or the whole one if somebody else with one of the
  ## first `shirtsInUse` shirts has the same.
  let name = players[club.shirts[number].wearer.get].secondName
  var count = 0
  for other in 1 .. shirtsInUse:
    let wearer = club.shirts[other].wearer
    if wearer.isSome and players[wearer.get].secondName == name: inc count
  if count > 1: players[club.shirts[number].wearer.get].fullName else: name

func nameWearer*(report: MatchReport; side: MatchSide; shirt: int): string =
  ## The same as a report has it: with one letter of the first name if somebody else in the team has
  ## the second name too.
  let person = report.names[side][shirt]
  var count = 0
  for other, appearance in report.match.teams[side].appearances:
    if appearance.wearer.isSome and report.names[side][other].secondName == person.secondName:
      inc count
  if count > 1: person.initialedName else: person.secondName

func joinNames*(names: seq[string]): string =
  ## Several names as `A, B and C`.
  if names.len < 2: names.join
  else: tr("{names} and {last}", names = names[0 .. ^2].join(", "), last = names[^1])

func startsLike*(text, start: string): bool =
  ## Does a text begin like this? Capitals do not matter.
  text.toUpper.startsWith(start.toUpper)

func waysToWrite*(person: Named): seq[string] =
  ## The ways to write a name.
  result = @[person.secondName, person.fullName, person.shortName,
             person.secondName & "," & person.firstName]
  if person.firstName != "": result.add person.initialedName

func countryCode*(game: Game; team: ClubId): string =
  ## Three letters for the country of a club, such as `(Eng)`; nothing for a team without one.
  let nation = game.clubs[team].nation
  if nation.isNone: return ""
  let letters = game.clubs[nation.get].englishShortName.toRunes
  "(" & $letters[0 ..< min(3, letters.len)] & ")"

# --- Position names ---
# What a player is called for the places on the pitch that suit him.

func mark(role: PlayingRole): string =
  case role
  of asSweeper: tr("SW", context = "a sweeper")
  of asDefender: tr("D", context = "a defender")
  of asDefensiveMidfielder: tr("DM", context = "a defensive midfielder")
  of asAttackingMidfielder: tr("AM", context = "an attacking midfielder")
  of asMidfielder: tr("M", context = "a midfielder")
  of asStriker: tr("S", context = "a striker")
  of asForward: tr("F", context = "a forward")

func mark(side: Side): string =
  case side
  of rightSide: tr("R", context = "the right side")
  of leftSide: tr("L", context = "the left side")
  of center: tr("C", context = "the centre")

func name(role: PlayingRole): string =
  case role
  of asSweeper: tr"Sweeper"
  of asDefender: tr"Defender"
  of asDefensiveMidfielder: tr"Defensive Midfielder"
  of asAttackingMidfielder: tr"Attacking Midfielder"
  of asMidfielder: tr"Midfielder"
  of asStriker: tr"Striker"
  of asForward: tr"Forward"

func name(side: Side): string =
  case side
  of rightSide: tr("Right", context = "a side of the pitch")
  of leftSide: tr("Left", context = "a side of the pitch")
  of center: tr("Centre", context = "a side of the pitch")

func describePositions*(player: Player): string =
  ## All in a few letters, such as `GK`, `D/DM C` or `S C`.
  if player.isGoalkeeper: tr("GK", context = "a goalkeeper")
  else: player.listRoles.mapIt(it.mark).join("/") & " " & player.listSides.mapIt(it.mark).join

func spellPositions*(player: Player): string =
  ## The same in words, such as `Defender/Midfielder (Right/Centre)`.
  if player.isGoalkeeper: tr"Goalkeeper"
  else: player.listRoles.mapIt(it.name).join("/") & " (" &
    player.listSides.mapIt(it.name).join("/") & ")"

# --- Round names ---
# What the rounds of competitions are called.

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

# --- Form ---
# How a player feels, and how well he plays.

func describeMorale*(level: range[0 .. highestLevel]): string =
  case level
  of 0: tr("Very Low", context = "how a player feels")
  of 1: tr("Low", context = "how a player feels")
  of 2: tr("Ok", context = "how a player feels")
  of 3: tr("Good", context = "how a player feels")
  of 4: tr("Very Good", context = "how a player feels")
  of 5: tr("Superb", context = "how a player feels")

func describeForm*(level: range[0 .. highestLevel]): string =
  case level
  of 0: tr("Very Poor", context = "how a player plays now")
  of 1: tr("Poor", context = "how a player plays now")
  of 2: tr("Average", context = "how a player plays now")
  of 3: tr("Good", context = "how a player plays now")
  of 4: tr("Very Good", context = "how a player plays now")
  of 5: tr("Superb", context = "how a player plays now")

func describeRating*(hundredths: int): string =
  ## How well somebody played, as a mark out of ten, such as `7.25`.
  $(hundredths div 100) & "." & align($(hundredths mod 100), 2, '0')
