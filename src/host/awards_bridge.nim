## The awards of seasons and months, in the place of the original's.

import std/options
import ../mode/[award_giving, awards as awards_mode]
import ../original_saves/[live_awards, live_game, live_records, live_tables]
import ../ui/display
import careers_bridge, computer, fixes, live_honors, manager_careers, processor, stand_ins

type HostedAwards = ref object of AwardOffice
  computer: Computer
  current: Game

const
  annualAwardsAt* = 0x26558'u32
  monthlyAwardsAt* = 0x291BC'u32
  giveAnnualAwardsAt* = 0x280AC'u32
  giveMonthlyAwardsAt* = 0x29CC0'u32

method game(office: HostedAwards): var Game = office.current

method listEntrants(office: HostedAwards; division: CompetitionId): seq[ClubId] =
  office.computer.memory.readEntrants(division)

method isEntered(office: HostedAwards; player: PlayerId; division: CompetitionId): bool =
  office.computer.memory.isEntered(player, division)

method readCareer(office: HostedAwards; player: PlayerId): Career =
  office.computer.readCareer(player)

method store(office: HostedAwards; player: PlayerId) =
  office.computer.memory.writePlayer(player, office.current.players[player])

method store(office: HostedAwards; manager: ManagerId) =
  office.computer.memory.writeManager(manager, office.current.managers[manager])

method noteInCareer(office: HostedAwards; team: ClubId; note: CareerNote) =
  let number = if note.competition.isSome: int(note.competition.get) else: note.number
  office.computer.noteInCareer(team, note.event, float(number))

method keepEuropean(office: HostedAwards; winner: PlayerId; club: ClubId) =
  office.computer.writeEuropean(office.current.season, winner, club)

method keepHonors(office: HostedAwards; country: Country; honors: Honors) =
  office.computer.writeHonors(office.current, country, honors,
                              proc (player: PlayerId): ClubId = office.findLastClub(player))

method keepMonth(office: HostedAwards; country: Country; division: int; award: MonthlyAward) =
  office.computer.memory.writeMonthlyAward(office.current.today.get.month, country, division,
                                           award)

proc showAwards*(computer: Computer; display: Display) =
  ## Take over the two pages with awards.
  computer.standInFor(annualAwardsAt, proc (computer: Computer; registers: Registers): int32 =
    let game = computer.memory.readGame
    display.showAnnualAwards(game, computer.memory.readAnnualAwards(game)))
  computer.standInFor(monthlyAwardsAt, proc (computer: Computer; registers: Registers): int32 =
    let game = computer.memory.readGame
    display.showMonthlyAwards(game, computer.memory.readMonthlyAwards(game)))

proc giveAwards*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over who gets the awards at the end of a season and of a month.
  proc openOffice(): AwardOffice =
    HostedAwards(computer: computer, current: computer.memory.readGame, display: display,
                 rewardsFouls: foulPlayAward in keptBugs,
                 countsRareMatches: rareEuropeanMatches in keptBugs)
  computer.standInFor(giveAnnualAwardsAt, proc (computer: Computer; registers: Registers): int32 =
    openOffice().giveAnnualAwards)
  computer.standInFor(giveMonthlyAwardsAt, proc (computer: Computer; registers: Registers): int32 =
    openOffice().giveMonthlyAwards)
