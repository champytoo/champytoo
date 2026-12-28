## What differs between a world of the original and one of the port in the same state, and is meant
## to. Before the two are compared, the first gets it from the second.

import std/[options, sequtils]
import sim/name_book
import world/[guests, player_facts, worlds]

proc forgetOldContracts(hosted, own: var seq[Deal]) =
  ## The original's memory does not tell whether somebody was offered a contract yet, or whether
  ## one of an earlier deal is still there.
  for number in 0 ..< min(hosted.len, own.len):
    for place in 0 ..< min(hosted[number].bids.len, own[number].bids.len):
      template bid(deals: untyped): untyped = deals[number].bids[place]
      if own.bid.contract.isNone: hosted.bid.contract = none(Contract)
      for i in 0 ..< min(hosted.bid.exchanges.len, own.bid.exchanges.len):
        if own.bid.exchanges[i].contract.isNone: hosted.bid.exchanges[i].contract = none(Contract)

func isNamesake(world: World; name: ReportedName): bool =
  ## Is there somebody else by now with the number and the name of a player in a report, who has
  ## left? The original takes him for the same one.
  if name.player.isNone or world.isForgotten(name.player.get): return false
  let player = world.readPlayer(name.player.get)
  (player.firstName, player.secondName) == (name.firstName, name.secondName)

template isSpelledOtherwise(one, other: untyped): bool =
  ## Is it the same name but for capitals?
  (one.firstName, one.secondName) != (other.firstName, other.secondName) and
    one.firstName.toCapitals == other.firstName.toCapitals and
    one.secondName.toCapitals == other.secondName.toCapitals

proc shareSpellings(hosted, own: World) =
  ## The original writes a name into a report, or into the notes about a manager, as whoever had it
  ## first, with or without capitals. In a report it then does not know its owner again.
  for id, notes in hosted.managerNotes.items.mpairs:
    for number in 0 ..< min(notes.len, own.managerNotes.items[id].len):
      let other {.cursor.} = own.managerNotes.items[id][number].deal
      if notes[number].deal.isSpelledOtherwise(other):
        notes[number].deal.firstName = other.firstName
        notes[number].deal.secondName = other.secondName
  for number in 0 ..< min(hosted.reports.len, own.reports.len):
    for side, names in hosted.reports[number].names.mpairs:
      for shirt, name in names.mpairs:
        let other {.cursor.} = own.reports[number].names[side][shirt]
        if name.isSpelledOtherwise(other): name = other
        elif other.player.isNone and own.isNamesake(name):
          name.player = none(PlayerId)

func keepAsOriginal(incidents: seq[Incident]): seq[Incident] =
  ## The original has room for 40. After that it goes on with the second one again.
  const room = 40
  result = @[]
  for incident in incidents:
    if result.len == room: result.setLen(1)
    result.add incident

proc shareIncidents(hosted, own: World) =
  ## The port keeps all of a match with a very long shootout.
  for number in 0 ..< min(hosted.reports.len, own.reports.len):
    template incidents(world: World): untyped = world.reports[number].match.incidents
    if hosted.incidents == own.incidents.keepAsOriginal: hosted.incidents = own.incidents

proc shareUnplannedRounds(hosted, own: World) =
  ## The original alone does not note where the rounds of a new competition end, nor that young
  ## countries have one when their first match is arranged. Nobody has planned those, so they have
  ## no date.
  for id in own.game.competitions.ids:
    template rounds(world: World): untyped = world.game.competitions[id].rounds
    let common = min(hosted.rounds.len, own.rounds.len)
    let others = hosted.rounds[common .. ^1] & own.rounds[common .. ^1]
    if others.allIt(it.date.isNone):
      hosted.rounds = hosted.rounds[0 ..< common] & own.rounds[common .. ^1]

proc shareUnusedFlags(hosted, own: World) =
  ## Nothing reads these, of guests once they are gone, and the original can leave anything there.
  for id, player in hosted.game.players.items.mpairs:
    if id < own.game.players.len: player.hasExtended = own.game.players.items[id].hasExtended
  for guest in hosted.formerGuests.mitems:
    if own.isForgotten(guest.id): continue
    let same = own.findGuest(guest.id).player
    guest.player.hasExtended = same.hasExtended
    guest.player.isUnavailable = same.isUnavailable
    guest.player.matchShirt = same.matchShirt

proc shareMorePlaces(hosted, own: World) =
  ## The original has no places for so many competitions.
  for id, annals in hosted.playerAnnals.items.mpairs:
    if id >= own.playerAnnals.len: continue
    template others: untyped = own.playerAnnals.items[id].eligibilities
    for number in mostInOriginal ..< mostCompetitions: annals.eligibilities[number] = others[number]

proc shareExpected*(hosted, own: World) =
  ## All of that.
  forgetOldContracts(hosted.deals, own.deals)
  shareSpellings(hosted, own)
  shareIncidents(hosted, own)
  shareUnplannedRounds(hosted, own)
  shareUnusedFlags(hosted, own)
  shareMorePlaces(hosted, own)
