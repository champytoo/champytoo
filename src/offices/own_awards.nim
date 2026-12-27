## The awards of seasons and months in a world.

import std/options
import ../mode/[award_giving, awards as awards_pages]
import ../sim/eligibility
import ../world/[bookkeeping, season_awards]
import own_people

type OwnAwards = ref object of AwardOffice
  world: World

method game(office: OwnAwards): var Game = office.world.game

method listEntrants(office: OwnAwards; division: CompetitionId): seq[ClubId] =
  office.world.campaigns[division].entrants

method isEntered(office: OwnAwards; player: PlayerId; division: CompetitionId): bool =
  office.world.playerAnnals[player].eligibilities[int(division)] != isFree

method readCareer(office: OwnAwards; player: PlayerId): Career = office.world.careerNow(player)

method store(office: OwnAwards; player: PlayerId) = discard ## Everybody is where they belong.

method store(office: OwnAwards; manager: ManagerId) = discard

method noteInCareer(office: OwnAwards; team: ClubId; note: CareerNote) =
  office.world.noteInCareer(office.world.game, team, note)

func winner(person: Player | Manager; club: ClubId): Winner =
  Winner(firstName: person.firstName, secondName: person.secondName, club: club)

template latest(office: OwnAwards): AnnualAwards = office.world.trophies.seasons[0]
  ## Those of this season, once they have begun with the best player in Europe.

method keepEuropean(office: OwnAwards; winner: PlayerId; club: ClubId) =
  let world = office.world
  let season = some(world.game.season)
  if world.trophies.seasons.len == 0 or office.latest.season != season:
    world.trophies.seasons.insert AnnualAwards(season: season)
  office.latest.european = world.game.players[winner].winner(club)

method keepHonors(office: OwnAwards; country: Country; honors: Honors) =
  template game: untyped = office.world.game
  var awards: CountryAwards
  for award, best in honors.players:
    if best.isSome:
      awards.players[award] = game.players[best.get].winner(office.findLastClub(best.get))
  for number, goals in honors.goals:
    var division: DivisionAwards
    let (scorer, manager) = (honors.topScorers[number], honors.managers[number])
    if scorer.isSome:
      division.topScorer = game.players[scorer.get].winner(office.findLastClub(scorer.get))
      division.goals = goals
    if manager.isSome:
      division.manager = game.managers[manager.get].winner(game.managers[manager.get].club.get)
    awards.divisions.add division
  if honors.fairPlay.isSome: awards.fairPlay = honors.fairPlay.get
  office.latest.countries[country] = awards

method keepMonth(office: OwnAwards; country: Country; division: int; award: MonthlyAward) =
  let world = office.world
  world.trophies.months[world.game.today.get.month][country][division] = some(award)

proc newAwards(people: OwnPeople): OwnAwards =
  OwnAwards(world: people.world, display: people.display,
            rewardsFouls: foulPlayAward in people.mistakes,
            countsRareMatches: rareEuropeanMatches in people.mistakes)

proc giveAnnualAwards*(people: OwnPeople) =
  ## Choose who gets the awards of this season.
  people.newAwards.giveAnnualAwards

proc giveMonthlyAwards*(people: OwnPeople) =
  ## Choose the managers of this month.
  people.newAwards.giveMonthlyAwards

proc showAnnualAwards*(people: OwnPeople) =
  people.display.showAnnualAwards(people.world.game, people.world.listSeasonAwards)

proc showMonthlyAwards*(people: OwnPeople) =
  people.display.showMonthlyAwards(people.world.game, people.world.trophies.months)
