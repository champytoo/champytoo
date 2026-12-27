## The awards of seasons and months, in the place of the original's.

import std/options
import ../mode/awards as awards_mode
import ../sim/[awards, career_notes, careers, games, honors, teams]
import ../ui/[award_news, display]
import careers_bridge, computer, fixes, live_awards, live_game, live_honors,
    live_records, live_tables, manager_careers, page_display, processor, stand_ins

const
  annualAwardsAt* = 0x26558'u32
  monthlyAwardsAt* = 0x291BC'u32
  giveAnnualAwardsAt* = 0x280AC'u32
  giveMonthlyAwardsAt* = 0x29CC0'u32

proc readDivisions(computer: Computer; game: var Game; country: Country): seq[DivisionSeason] =
  ## What everybody has done in each division of a country. The season of a player is counted anew.
  let memory = computer.memory
  let divisions = game.leagues[country].divisions
  for division in divisions: result.add DivisionSeason(teams: memory.readEntrants(division))
  for id in game.players.ids:
    var career: Career
    for i, division in divisions:
      if not memory.isEntered(id, division): continue
      if career.len == 0: career = computer.readCareer(id)
      result[i].players.add (id, career.sumSeason(game.season, result[i].teams))
    if career.len > 0:
      template player: untyped = game.players[id]
      player.season = career.sumSeason(game.season, [player.playsFor])
      memory.writePlayer(id, player)

proc findLastClub(computer: Computer; game: Game; id: PlayerId): ClubId =
  ## The club of a player, or the last one that he had.
  result = game.players[id].club.get
  if game.isReal(result): return
  for season in computer.readCareer(id):
    if season.club.isSome and season.club.get != result: return season.club.get

proc tell(computer: Computer; game: Game; news: Message) =
  ## Tell the person who leads the team, if there is one.
  if game.isLedByHuman(news.team): computer.showMessage(news)

proc raiseReputation(computer: Computer; game: var Game; id: PlayerId; least: int) =
  game.players[id].reputation = max(game.players[id].reputation, least)
  computer.memory.writePlayer(id, game.players[id])

proc honorPlayers(computer: Computer; game: var Game; country: Country; honors: Honors) =
  let standard = game.competitions[game.leagues[country].divisions[0]].standard
  for award, winner in honors.players:
    if winner.isNone: continue
    computer.tell(game, game.playerNews(winner.get, computer.findLastClub(game, winner.get), award))
    computer.raiseReputation(game, winner.get, award.reputationFor(standard))

proc honorManagers(computer: Computer; game: var Game; country: Country; honors: Honors;
                   divisions: seq[DivisionSeason]) =
  ## Tell of the managers of the year, and note in the career of each manager how the season was.
  for i, division in game.leagues[country].divisions:
    for manager in game.managers.items:
      if manager.club.isSome and manager.club.get in divisions[i].teams:
        computer.noteInCareer(manager.club.get, earnedPoints, float(manager.points))
    let best = honors.managers[i]
    if best.isNone: continue
    computer.tell(game, game.managerNews(best.get, division))
    template manager: untyped = game.managers[best.get]
    manager.reputation = max(manager.reputation,
                             game.competitions[division].standard.reputationFor)
    computer.memory.writeManager(best.get, manager)

proc giveAnnualAwards(computer: Computer; keptBugs: set[Bug]) =
  ## Choose who gets the awards of this season.
  var game = computer.memory.readGame
  proc findClub(player: PlayerId): ClubId {.gcsafe.} = computer.findLastClub(game, player)
  var european: Option[PlayerId]
  for country in game.listPlayed:
    let divisions = computer.readDivisions(game, country)
    let honors = game.chooseHonors(country, divisions, foulPlayAward in keptBugs)
    if european.isNone:
      european = game.findBestEuropean(rareEuropeanMatches in keptBugs)
      computer.tell(game, game.europeanNews(european.get, european.get.findClub))
      computer.raiseReputation(game, european.get, europeanReputation)
    computer.honorPlayers(game, country, honors)
    computer.honorManagers(game, country, honors, divisions)
    computer.writeEuropean(game.season, european.get, european.get.findClub)
    computer.writeHonors(game, country, honors, findClub)
    for i, division in game.leagues[country].divisions:
      if honors.managers[i].isSome:
        computer.noteInCareer(game.managers[honors.managers[i].get].club.get, managerOfTheYear,
                              float(int(division)))

proc giveMonthlyAward(computer: Computer; game: Game; country: Country; number: int) =
  ## Choose the manager of the month in a division of a country.
  let division = game.leagues[country].divisions[number]
  let best = game.findManagerOfMonth(computer.memory.readEntrants(division))
  if best.isNone: return
  let manager = game.managers[best.get]
  computer.memory.writeMonthlyAward(game.today.get.month, country, number,
                                    MonthlyAward(manager: best.get, club: manager.club.get))
  computer.noteInCareer(manager.club.get, managerOfTheMonth, float(int(division)))
  if manager.human.isSome: computer.showMessage(game.monthlyNews(best.get, division))

proc giveMonthlyAwards(computer: Computer) =
  let memory = computer.memory
  let game = memory.readGame
  for country in game.listPlayed:
    if country.hasMonthlyAwards(game.today.get.month):
      for number in 0 ..< game.leagues[country].divisions.len:
        computer.giveMonthlyAward(game, country, number)
  for id, manager in game.managers:
    var fields = manager
    fields.monthPoints = 0
    memory.writeManager(id, fields)

proc showAwards*(computer: Computer; display: Display) =
  ## Take over the two pages with awards.
  computer.standInFor(annualAwardsAt, proc (computer: Computer; registers: Registers): int32 =
    let game = computer.memory.readGame
    display.showAnnualAwards(game, computer.memory.readAnnualAwards(game)))
  computer.standInFor(monthlyAwardsAt, proc (computer: Computer; registers: Registers): int32 =
    let game = computer.memory.readGame
    display.showMonthlyAwards(game, computer.memory.readMonthlyAwards(game)))

proc giveAwards*(computer: Computer; keptBugs: set[Bug]) =
  ## Take over who gets the awards at the end of a season and of a month.
  computer.standInFor(giveAnnualAwardsAt, proc (computer: Computer; registers: Registers): int32 =
    computer.giveAnnualAwards(keptBugs))
  computer.standInFor(giveMonthlyAwardsAt, proc (computer: Computer; registers: Registers): int32 =
    computer.giveMonthlyAwards)
