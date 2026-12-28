## The names of clubs and people who are new in the running original.

import std/options
import original_saves/[addresses, game_reader, original_memory, stored_name_book]
import sim/[games, name_book]
export stored_name_book

proc writeNames*(memory: OriginalMemory; live: StoredBook; id: ClubId; team: Club) =
  ## Let the record of a team have its names.
  let (start, _) = id.placeOf
  let holder = if team.continent.isSome: nations else: clubs
  let texts = [live.find(team.shortName, holder), live.find(team.longName, holder),
               live.find(team.englishShortName, holder), live.find(team.englishLongName, holder),
               live.find(team.nationality, places), live.find(team.town, places),
               live.find(team.ground, places)]
  for i, text in texts: memory.write(start + Address(4 * i), text)

proc writeNames*[Id: PlayerId | ManagerId](memory: OriginalMemory; live: StoredBook; id: Id;
                                          person: Player | Manager) =
  let (start, _) = id.placeOf
  let nation = int(person.nation.get)
  memory.write(start, live.find(person.firstName, firstNames, nation))
  memory.write(start + 4, live.find(person.secondName, familyNames, nation))
