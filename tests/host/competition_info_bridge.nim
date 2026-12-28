## The pages about a competition, in the place of the original's, and the names of rounds.

import io/[meanings, texts]
import mode/competition_info
import original_saves/[addresses, game_reader, original_memory]
import sim/[bugs, games]
import ui/[display, round_names]
import computer, original_competition_archive, processor, stand_ins

const
  competitionPageAt* = 0x2FC94'u32
  drawPageAt* = 0x30418'u32
  seedsPageAt* = 0x30C4C'u32
  europeanPlacesPageAt* = 0x3124C'u32
  qualifiersAt* = 0x3177C'u32
  finalsPageAt* = 0x31850'u32
  nameRoundAt* = 0x43FF4'u32
  nextTextPlace* = 0x1BE94'u32 ## where a text can be put for a while

func readCompetition(registers: Registers): CompetitionId =
  CompetitionId(registers.readByte(eax))

proc nameRound(computer: Computer; registers: Registers): int32 =
  ## The original takes the name from where it was put.
  var game: Game
  computer.memory.readFacts(game)
  let id = registers.readCompetition
  game.competitions.items.setLen(int(id) + 1)
  game.competitions[id] = computer.memory.readCompetition(id)
  let name = game.nameRound(id, registers.readByte(edx), registers.readByte(ebx).meaning(NameForm))
  result = computer.call(nextTextPlace, noRegisters)
  computer.memory.writeBytes(cast[Address](result), name.encode & "\0")

proc showCompetitions*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over from now on.
  let archive = computer.newCompetitionArchive
  archive.forgetsDutchDraw = noDutchDraw in keptBugs
  template takeOver(listing: Address; action: untyped) =
    computer.standInFor(listing, proc (computer: Computer; registers {.inject.}: Registers): int32 =
      action
      0)
  takeOver(competitionPageAt): archive.showCompetition(display, registers.readCompetition)
  takeOver(drawPageAt): archive.showDraw(display, registers.readCompetition)
  takeOver(seedsPageAt): archive.showSeeds(display, registers.readCompetition)
  takeOver(europeanPlacesPageAt): archive.showEuropeanPlaces(display)
  takeOver(qualifiersAt): archive.tellQualifiers(display, registers.readCompetition)
  takeOver(finalsPageAt): archive.showFinals(display, registers.readCompetition)
  computer.standInFor(nameRoundAt, nameRound)
