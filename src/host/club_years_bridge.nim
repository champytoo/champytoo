## What a new season brings the clubs, in the middle of the original's routine for the end of the
## last one.

import std/options
import ../sim/[club_years, games, teams]
import ../ui/[display, season_news]
import computer, day_pause, guest_memory, layout, live_people, live_records, page_display,
    processor, stand_ins

const
  (firstClubAt, clubsDoneAt) = (0x47FFD'u32, 0x484C9'u32)
  showProgressAt = 0x184E4'u32
  shownAt = pausePlace + 0x804
    ## The page that is open, or 0: if the game is saved then, it goes on with what comes after it.

type YearPage = enum
  aboutGift, aboutGround

proc tell(people: LivePeople; id: ClubId; about: YearPage; page: Message) =
  ## Show a page to the person who manages the club.
  let memory = people.memory
  people.storeRandom
  memory.notePage(page)
  memory.write(shownAt, uint16(1 + 2 * int(id) + ord(about)))
  people.computer.showMessage(page)
  memory.write(shownAt, 0'u16)
  people.refresh

proc goOn(people: LivePeople; id: ClubId) =
  people.computer.call(showProgressAt, {eax: int(id), edx: people.market.game.clubs.len})

proc build(people: LivePeople; id: ClubId) =
  ## Let a club enlarge its ground if it has to, which is the last that happens to it.
  template game: untyped = people.market.game
  if game.mayBuild(id):
    let growth = game.enlargeGround(id, people.memory.readBook(id).crowds, people.random)
    if growth.isSome:
      people.store(id)
      if game.isLedByHuman(id):
        people.tell(id, aboutGround, describeGrowth(game.clubs[id], id, growth.get))
  people.goOn(id)

proc beginYear(people: LivePeople; id: ClubId) =
  ## All that a new season does to a club.
  template game: untyped = people.market.game
  game.clubs[id].beginYear
  if not game.isNational(id):
    game.supportReserves(id)
    if game.clubs[id].reserves.isSome: people.store(game.clubs[id].reserves.get)
    let gift = game.receiveGift(id, people.random)
    people.store(id)
    if gift > 0 and game.isLedByHuman(id):
      people.tell(id, aboutGift, describeGift(game.clubs[id], id, gift))
    people.build(id)
  else:
    people.store(id)
    people.goOn(id)

proc beginYears*(computer: Computer) =
  ## Take over from now on.
  let people = computer.newLivePeople
  computer.standInForPart(firstClubAt, clubsDoneAt, proc (computer: Computer) =
    people.refresh
    let shown = int(computer.memory.read(shownAt, uint16)) - 1
    var next = 0
    if shown >= 0:
      let (id, about) = (ClubId(shown div 2), YearPage(shown mod 2))
      people.tell(id, about, computer.memory.readPage)
      case about
      of aboutGift: people.build(id)
      of aboutGround: people.goOn(id)
      next = int(id) + 1
    for number in next ..< people.market.game.clubs.len: people.beginYear(ClubId(number))
    people.storeRandom)
