## Listing the names that a new player of some country could get.
##
## The original goes through the whole table of names up to five times, from a random place: twice
## for the names of the country itself, then for those of countries ever less like it. The shortcut
## makes it jump to the next name that fits. The original still takes that one, and draws whether it
## may come again.

import original_saves/[addresses, original_memory]
import computer, processor

const
  lookAtName = 0x66B7A'u32 ## in its loop: look at one name
  namesDone = 0x66E0F'u32 ## in its loop: is there another name to look at?
  nameCount = 0xA06068'u32.listed
  ownerCount = 0xA3AF6A'u32.listed
  nameOrder = 0x8C18D8'u32.listed ## which record is at each place of the table
  names = 0x8F06D8'u32.listed
  nameSize = 13'u32
  kindAt = 4'u32
  ownerAt = 5'u32 ## the country a name belongs to, as a number of a club
  clubs = 0x585260'u32.listed
  clubSize = 0x5BA'u32
  regionAt = 0x1C'u32
  groupAt = 0x1E'u32

  # The original's variables, from `esp`; its marks for the names it has taken are at `esp` itself.
  lookedAt = 0xAFD4'u32
  countryAt = 0xAFE0'u32
  passAt = 0xAFE4'u32
  wantedKindAt = 0xAFEC'u32

type Choice = object
  ## What the current pass takes.
  kind, pass: uint8
  country, countries: int ## that of the player, and how many there are

func fits(memory: OriginalMemory; choice: Choice; owner: int): bool =
  ## Does this pass want the names of `owner`?
  func isAlike(offset: uint32): bool =
    memory.read(clubs + uint32(owner) * clubSize + offset, int16) ==
      memory.read(clubs + uint32(choice.country) * clubSize + offset, int16)
  if choice.pass < 3: owner == choice.country
  elif owner == choice.country: false
  elif choice.pass == 3: isAlike(groupAt)
  elif isAlike(groupAt): false
  else: isAlike(regionAt) == (choice.pass == 4)

func stopsAt(memory: OriginalMemory; choice: Choice; stack: Address; place, count: int): bool =
  ## Does the original have to look at the name at `place`? It does if the name fits, or if it is
  ## wrong in a way that the original has to report.
  let number = memory.read(nameOrder + 4 * uint32(place), int32)
  if number notin 0 ..< count: return true
  let name = names + uint32(number) * nameSize
  let owner = memory.read(name + ownerAt, int16)
  let isTaken = memory.read(stack + uint32(place), uint8) != 0
  memory.read(name + kindAt, uint8) == choice.kind and not isTaken and owner != -1 and
    (owner notin 0 ..< choice.countries or memory.fits(choice, owner))

proc skipOthers(computer: Computer) =
  ## Make the current name the next one that fits, or end the pass.
  let stack = computer.processor[esp]
  let choice = Choice(kind: 2 + computer.memory.read(stack + wantedKindAt, uint8),
                      pass: computer.memory.read(stack + passAt, uint8),
                      country: computer.memory.read(stack + countryAt, int16),
                      countries: computer.memory.read(ownerCount, int16))
  let count = int(computer.memory.read(nameCount, uint32))
  var looked = int(computer.memory.read(stack + lookedAt, uint32))
  var place = int(computer.processor[esi])
  while looked < count and not computer.memory.stopsAt(choice, stack, place mod count, count):
    inc looked
    inc place
  computer.processor[esi] = uint32(place)
  if looked < count: computer.memory.write(stack + lookedAt, uint32(looked))
  else:
    computer.processor[edx] = uint32(looked)
    computer.processor[eip] = namesDone.listed

proc takeNameChoiceShortcuts*(computer: Computer) =
  computer.onReaching(lookAtName, skipOthers)
