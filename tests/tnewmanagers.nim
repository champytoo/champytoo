## People who join a game: the port's pages and rules against the original's.

import std/[deques, options]
import app/keyboard
import host/[computer, input, live_game, live_records, menus_bridge, processor, team_choice_bridge]
import original_saves/[addresses, original_memory]
import mode/new_managers
import sim/new_managers as joining
import sim/teams
import sim/games except Player
import pairs, player, states, suites

const
  (yes, no) = (1, 0)
  isMenuOpenAt = 0xA44966'u32.listed
  settingUpAt = 0xA44965'u32.listed
  humanCountAt = 0xA4495A'u32.listed
  managerCountAt = 0xA3AF30'u32.listed
  nobody = -1'i32
  managerSize = 0x27
  beforeManagers = 0x1EFDB0'u32 - managerSize
  hugeCrowd = 99_999

type Teams = object
  ## Some of a game that differ in what happens to them.
  ordinary, withPlayer, taken, national: ClubId
  nationalManager: Manager

proc findTeams(player: Player): Teams =
  let game = player.computer.memory.readGame
  result = Teams()
  for id, club in game.clubs:
    if club.manager.isNone or not game.isReal(id): continue
    let manager = game.managers[club.manager.get]
    if game.isNational(id):
      if not club.isUnder21: (result.national, result.nationalManager) = (id, manager)
    elif club.division.isNone: continue
    elif manager.human.isSome: result.taken = id
    elif manager.player.isSome: result.withPlayer = id
    else: result.ordinary = id

let chosen = restore(mainMenu, originalOnly).findTeams

proc choose(player: Player; choices: seq[Option[ClubId]]) =
  ## Choose these teams one after the other, instead of seeing the list.
  let left = new Deque[Option[ClubId]]
  left[] = choices.toDeque
  player.computer.onReaching(chooseTeamAt, proc (computer: Computer) =
    let team = left[].popFirst
    computer.processor[eax] = cast[uint32](if team.isSome: int32(team.get) else: nobody)
    computer.returnFromRoutine)

proc openChoices(state: State; choices: seq[Option[ClubId]];
                 prepare: proc (memory: OriginalMemory) = nil): Pair =
  ## Both where people join, who choose these teams.
  result = newPair(state, proc (memory: OriginalMemory) =
    memory.write(isMenuOpenAt, 0'u8)
    if prepare != nil: prepare(memory))
  result.ignoresAnswers = true
  for player in [result.original, result.port]: player.choose(choices)

proc fillGrounds(memory: OriginalMemory) =
  ## Let two teams have had a crowd this season that nobody has noted as their biggest yet.
  for team in [chosen.ordinary, chosen.withPlayer]:
    var crowds = memory.readCrowds(team)
    crowds.biggest.crowd = hugeCrowd
    memory.writeCrowds(team, crowds)

proc listRecords(pair: Pair): seq[bool] =
  ## Whether that is noted now, for each of the two.
  result = @[]
  for team in [chosen.ordinary, chosen.withPlayer]:
    let best = pair.original.computer.memory.readBest(team)
    result.add best.records.crowds.biggest.crowd == hugeCrowd

proc enter(pair: Pair; text, where: string): Answer {.discardable.} =
  ## Type a text in both.
  pair.act(where, proc (player: Player) = player.typeText(text))

proc escape(pair: Pair; where: string): Answer {.discardable.} =
  pair.act(where, proc (player: Player) =
    player.computer.input.pressKey(uint16(escapeKey))
    player.wait)

proc join(pair: Pair; firstName, secondName: string): Answer {.discardable.} =
  ## Confirm the team, and type a name.
  pair.press(yes, "first name of " & secondName)
  pair.enter(firstName, "second name of " & secondName)
  pair.enter(secondName, "after " & secondName)

suite "new managers":
  test "join in the middle of a game":
    let pair = openChoices(mainMenu, @[some(chosen.taken), some(chosen.ordinary),
      some(chosen.ordinary), some(chosen.ordinary), some(chosen.ordinary), some(chosen.withPlayer),
      none(ClubId)], prepare = fillGrounds)
    pair.begin(addingManagersAt, noRegisters, "a team that is taken")
    pair.press(doneControl, "a team")
    pair.press(no, "the team again")
    pair.press(yes, "first name")
    pair.escape("no first name")
    pair.press(yes, "first name")
    pair.enter("Second", "second name")
    pair.escape("no second name")
    pair.join("Second", "Person")
    require pair.join("Third", "Person").isSome
    check pair.listRecords == [true, true]
    pair.compareEverything

  test "join a team that has had no manager for some days":
    # Who was there before is forgotten then, and the days are not counted any more. The original
    # also takes the job from the manager before the first one of the list, who does not exist.
    let pair = openChoices(mainMenu, @[some(chosen.ordinary), none(ClubId)],
      prepare = proc (memory: OriginalMemory) =
        var club = memory.readClub(chosen.ordinary)
        var manager = memory.readManager(club.manager.get)
        manager.club = none(ClubId)
        memory.writeManager(club.manager.get, manager)
        (club.lastManager, club.manager, club.daysVacant) = (club.manager, none(ManagerId), 3)
        memory.writeClub(chosen.ordinary, club))
    pair.begin(addingManagersAt, noRegisters, "a team")
    require pair.join("Second", "Person").isSome
    pair.compareEverything(@[(beforeManagers, managerSize)])

  test "join before a game begins":
    let pair = openChoices(unattended,
      @[none(ClubId), some(chosen.ordinary), some(chosen.withPlayer), none(ClubId)],
      prepare = proc (memory: OriginalMemory) =
        memory.write(settingUpAt, 1'u8)
        memory.fillGrounds)
    pair.begin(addingManagersAt, noRegisters, "nobody")
    pair.press(doneControl, "nobody, done")
    pair.join("First", "Person")
    require pair.join("Second", "Person").isSome
    check pair.listRecords == [false, false] # they are not looked at before a game begins
    pair.compareEverything

  test "cannot lead a country under any name but that of its manager":
    let (first, second) = (chosen.nationalManager.firstName, chosen.nationalManager.secondName)
    let choice = some(chosen.national)
    let pair = openChoices(mainMenu, @[choice, choice, choice, none(ClubId)])
    pair.begin(addingManagersAt, noRegisters, "a country")
    pair.join(first, "Person")
    pair.press(doneControl, "another first name")
    pair.join("Second", second)
    pair.press(doneControl, "another second name")
    require pair.join(first, second).isSome
    pair.compareEverything

  test "are not more than there is room for":
    for (place, count) in [(humanCountAt, mostHumans), (humanCountAt, mostHumans - 1),
                           (managerCountAt, mostWithLittleSpace),
                           (managerCountAt, mostWithLittleSpace - 1)]:
      let pair = openChoices(mainMenu, @[some(chosen.ordinary), none(ClubId)],
        prepare = proc (memory: OriginalMemory) =
          if place == humanCountAt: memory.write(place, uint8(count))
          else: memory.write(place, int16(count)))
      pair.begin(addingManagersAt, noRegisters, "too many or one less")
      if count in [mostHumans, mostWithLittleSpace]:
        require pair.press(doneControl, "too many").isSome
      else: require pair.join("Last", "Person").isSome
      pair.compareEverything
