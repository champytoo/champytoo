## The end of a season for the players: who gets better or worse, and who retires, by the port's
## rules in the middle of the original's routine. The original still does what follows from it, such
## as the news about somebody who has retired and the young player who comes for him.

import std/options
import ../sim/[development, games, players]
import computer, guest_memory, layout, live_game, live_random, partial_game, processor

const
  nextPlayerAt = 0x47244'u32 ## in a loop over all ranks, before it looks for the player
  decidedAt = 0x47830'u32 ## where the original acts on the decision
  shareOutAt = 0x47B9C'u32 ## before all abilities are shared out again
  playersDoneAt = 0x47E55'u32 ## where it goes on with the managers
  showProgressAt = 0x184E4'u32
  usualRatingAt = 0xA3AF78'u32.listed
  rankAt = 0x484'u32 ## from `esp`, as the next two
  playerAt = 0x480'u32
  countsAt = 0x458'u32 ## of the players in each group before
  levelsAt = 0x567DA0'u32.listed ## of each of them: the ability and the consistency
  groupSize = 40000'u32
  isUsedUp = -1'i16

type Sharing = enum
  ## What is shared out, in the order that it is kept in.
  abilities, consistencies

proc developNext(computer: Computer; partial: PartialGame; ranking: var seq[PlayerId]) =
  ## Do all that the original does for a player up to the decision.
  let memory = computer.memory
  let stack = computer.processor[esp]
  let rank = int(memory.read(stack + rankAt, int16))
  template game: untyped = partial.game
  if rank == 0:
    let usualRating = int(memory.read(usualRatingAt, int16))
    ranking = memory.readGame.players.rankBySeason(usualRating)
  let id = ranking[rank]
  partial.refreshFacts
  partial.refresh(id)
  partial.refresh(game.players[id].nation.get)
  partial.refresh(game.players[id].club.get)
  partial.refreshLeader(game.players[id].club.get)
  var random = memory.readRandom
  var player = game.players[id]
  let development = player.develop(player.age(game.today.get), rank, ranking.len, random)
  let reason = game.decideRetirement(player, development, random)
  player.isMarked = true
  memory.writePlayer(id, player)
  memory.writeRandom(random)
  memory.write(stack + playerAt, int16(id))
  computer.processor[ebx] = uint32(ord(reason)) shl 8 or uint32(development.change and 0xFF)
  computer.processor[ecx] = uint32(development.talent and 0xFFFF)
  computer.processor[eip] = decidedAt.listed

proc takeLevels(memory: GuestMemory; group: TalentGroup; sharing: Sharing; count: int): seq[int] =
  ## What the players of a group could do before the end of the season. It is there only once.
  for number in 0 ..< count:
    let start = levelsAt + groupSize * uint32(ord(group)) + uint32(4 * number + 2 * ord(sharing))
    result.add int(memory.read(start, int16))
    memory.write(start, isUsedUp)

func listLevels(game: Game; group: TalentGroup; sharing: Sharing): seq[Rated] =
  for id, player in game.players:
    if game.talentGroup(player) == group:
      result.add (id, case sharing
                      of abilities: player.ability
                      of consistencies: player.attributes[consistency])

proc shareOutAll(computer: Computer) =
  let memory = computer.memory
  let stack = computer.processor[esp]
  var game = memory.readGame
  for player in game.players.items.mitems: player.isMarked = false
  for sharing in Sharing:
    for group in TalentGroup:
      let count = int(memory.read(stack + countsAt + 2 * uint32(ord(group)), int16))
      let before = memory.takeLevels(group, sharing, count)
      for number, (id, level) in game.listLevels(group, sharing).shareOut(before):
        case sharing
        of abilities: game.players[id].ability = level
        of consistencies: game.players[id].attributes[consistency] = level
        game.players[id].isMarked = true
        computer.call(showProgressAt, {eax: number, edx: count})
  for id, player in game.players.items.mpairs:
    player.updateUsualLevel
    memory.writePlayer(PlayerId(id), player)
  computer.processor[eip] = playersDoneAt.listed

proc developPlayers*(computer: Computer) =
  ## Take over from now on.
  let partial = computer.memory.newPartialGame
  var ranking: seq[PlayerId] # of the season that ends
  computer.onReaching(nextPlayerAt, proc (computer: Computer) =
    computer.developNext(partial, ranking))
  computer.onReaching(shareOutAt, shareOutAll)
