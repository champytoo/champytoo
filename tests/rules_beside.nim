## Lets the original do in the invented game what `invented_rules.nim` asks for, and records it for
## `tinventedrules.nim` once the port does the same.
##
##     CM9798=work/invented tools/bin/nim c -r tests/rules_beside.nim [RULE ...]
##
## The folder needs the invented game and the original's program: see `tinventedseason.nim`.

import std/[options, os, strutils]
import host/[computer, fraction_calls, layout, live_game, processor]
import invented_market, invented_rules, new_worlds, recordings, world_days
import io/[player_layouts, records]
import original_saves/[addresses, original_memory]
import sim/matches/injuring
import world/worlds except Player
from folders import gameFolder
from invented/invented_game import isInvented

const
  (findLevelAt, injureAt, completeAt) = (0x8A9A0'u32, 0x65420'u32, 0x49138'u32)
  (worthAt, wageAt, wageLimitAt) = (0x8B8D8'u32, 0x8C1A8'u32, 0x8C6B4'u32)
  (refusalAt, reluctanceAt, demandContractAt) = (0x80344'u32, 0x80EB0'u32, 0x8CD74'u32)
  (transferAt, releaseAt, lendAt, endLoanAt) = (0x86FE0'u32, 0x88528'u32, 0x8827C'u32, 0x88454'u32)
  (securityAt, demandsAt) = (0x52A64'u32, 0x52B54'u32)
  (engageAt, dismissAt) = (0x52CB8'u32, 0x52F30'u32)
  settingUpAt = 0xA44965'u32.listed
  withoutPagesAt = 0xA4495F'u32.listed ## whether nobody reads messages
  demandAt = 0xA41EA0'u32.listed ## the contract that was worked out last
  signedAt = 0xA3BCB8'u32.listed ## and the one that is signed next
  contractSize = 0x1B
  chance = -1 ## instead of the number of an injury
  nobody = 0

proc injure(computer: Computer; id: PlayerId; accident: Accident) =
  let injury = if accident.injury.isSome: ord(accident.injury.get) else: chance
  let (area, more) = if accident.days.isSome: accident.days.get
                     else: (least: ord(accident.area), spread: ord(accident.isInMatch))
  computer.call(injureAt, {eax: int(id), edx: area, ebx: injury, ecx: more})

proc ask(computer: Computer; question: Question): Answers =
  ## What the original says, in the order in which the port is asked.
  let (id, club) = (int(question.player), int(question.club))
  result = Answers()
  result.worth = computer.callForFraction(worthAt, {eax: id, edx: ord(question.worth), ebx: club})
  result.wage = computer.callForFraction(wageAt, {eax: id, edx: club})
  result.wageLimit = computer.callForFraction(wageLimitAt, {eax: club, edx: id})
  computer.call(demandContractAt, {eax: id, edx: club, ebx: ord(question.outlook) + 1, ecx: 0})
  openRecord(computer.memory.place(demandAt, contractSize), contractSize, isWriting = false)
    .exchange(result.contract)
  let owner = int(computer.memory.readPlayer(question.player).club.get)
  let refusal = computer.call(refusalAt, {eax: owner, edx: id, ebx: club,
                                          ecx: ord(question.isLoan)}, 0, 0) and 0xFF
  result.refusal = max(0, int(refusal) - 1) # it begins with 2
  result.reluctance = int(computer.call(reluctanceAt, {
    eax: id, edx: club, ebx: 0, ecx: ord(question.isLoan)}, ord(question.isDesperate),
    ord(question.countsSettled)) and 0xFF)

proc carryOut(computer: Computer; plan: PlannedMove; freeTransfer: ClubId) =
  let (move, memory) = (plan.move, computer.memory)
  let (id, club) = (int(move.player), int(move.newClub))
  case plan.kind
  of lent, returned:
    computer.call(lendAt, {eax: id, edx: club})
    if plan.kind == returned: computer.call(endLoanAt, {eax: id})
  of released: computer.call(releaseAt, {eax: id, edx: int(freeTransfer)})
  of sold:
    var contract = move.contract
    openRecord(memory.place(signedAt, contractSize), contractSize, isWriting = true)
      .exchange(contract)
    memory.writeBytes(messagePlace, "\0") # no club that he did not want
    let fee = move.fee.halves
    computer.call(transferAt, {eax: id, edx: club, ebx: ord(move.kind)}, fee[0], fee[1],
                  ord(move.isByTribunal), 0, nobody, nobody, int(messagePlace))

proc hearBoard(computer: Computer; team: ClubId) =
  ## Write down what a board thinks of its manager and wants from him.
  let security = cast[int16](computer.call(securityAt, {eax: int(team)}) and 0xFFFF)
  let demands = cast[int16](computer.call(demandsAt, {eax: int(team)}) and 0xFFFF)
  var club = computer.memory.readClub(team)
  club.note(int(security), int(demands))
  computer.memory.writeClub(team, club)

proc performWithTeams(computer: Computer; rule: InventedRule; part: int) =
  ## Let the original do what is about clubs too.
  let memory = computer.memory
  memory.write(withoutPagesAt, 1'u8)
  var before = memory.readGame
  if rule == opinions:
    for team in before.teamsIn(part): computer.hearBoard(team)
    for post in before.newPosts(part):
      computer.call(dismissAt, {eax: int(post.leaves)})
      if post.begins.isSome:
        computer.call(engageAt, {eax: int(post.begins.get), edx: int(post.manager)})
    return
  for id in before.playersIn(part):
    if rule == answers:
      let answers = computer.ask(before.questionOf(id, part))
      var player = memory.readPlayer(id)
      player.note(answers)
      memory.writePlayer(id, player)
    else:
      before.players[id] = memory.readPlayer(id) # another move can have changed him
      let plan = before.moveOf(id, part)
      if plan.isSome: computer.carryOut(plan.get, before.freeTransfer.get)

proc perform(computer: Computer; world: World; rule: InventedRule; part: int) =
  ## Let the original do it.
  if rule in answers .. opinions:
    computer.performWithTeams(rule, part)
    return
  for id in world.playersIn(part):
    case rule
    of seemingLevels:
      var player = computer.memory.readPlayer(id)
      player.level = int(computer.call(findLevelAt, {eax: int(id)}) and 0xFFFF)
      computer.memory.writePlayer(id, player)
    of accidents: computer.injure(id, accidentOf(id, part))
    of unknownFacts: computer.call(completeAt, {eax: int(id)})
    of answers, moves, opinions: discard

proc begin(days: WorldDays; rule: InventedRule; part: int) =
  ## Change the same in both.
  let world = days.world
  days.goTo(dayOf(part))
  world.change(rule, part)
  let memory = days.hosted.memory
  memory.write(settingUpAt, uint8(isNewGame(rule, part)))
  for id in world.playersIn(part): memory.writePlayer(id, world.game.players[id])
  if rule == opinions:
    for id in world.game.teamsIn(part): memory.writeClub(id, world.game.clubs[id])

proc record(rule: InventedRule) =
  let days = newWorldDays(NewGame(leagues: ruleLeagues, luck: usualLuck))
  var recording = newRecording(ruleLeagues, usualLuck, gameFolder)
  for part in parts:
    days.begin(rule, part)
    days.hosted.perform(days.world, rule, part)
    days.world.perform(rule, part)
    days.compareWorlds("$1, part $2".format(rule, part))
    recording.add(days.world)
  days.close
  createDir(ruleRecordings)
  recording.write(ruleRecordings / $rule)

doAssert gameFolder.isInvented, "only what the original does in an invented game is recorded"
let wanted = commandLineParams()
for rule in InventedRule:
  if wanted.len > 0 and $rule notin wanted: continue
  record(rule)
  echo rule
