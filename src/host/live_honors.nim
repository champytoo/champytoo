## Keeping in the original's memory who has won the awards of a season.

import std/options
import ../io/award_layouts
import ../original_saves/[guest_memory, live_awards]
import ../sim/[games, honors]
import computer, match_names

proc writeWinner(computer: Computer; place: WinnerPlace; winner: PlayerId | ManagerId;
                 club: ClubId) =
  ## Keep who won an award this season.
  let names = computer.findNameNumbers(winner)
  computer.memory.write(thisSeasonAt + uint32(place.firstName), names.first)
  computer.memory.write(thisSeasonAt + uint32(place.secondName), names.family)
  computer.memory.write(thisSeasonAt + uint32(place.club), int32(club))

proc writeEuropean*(computer: Computer; season: int; winner: PlayerId; club: ClubId) =
  ## Keep the footballer of the year in Europe, and that this season has awards.
  computer.memory.write(thisSeasonAt + uint32(seasonPlace), uint8(season - firstYear))
  computer.writeWinner(europeanPlace, winner, club)

proc writeHonors*(computer: Computer; game: Game; country: Country; honors: Honors;
                  findClub: proc (player: PlayerId): ClubId {.gcsafe.}) =
  ## Keep who won the awards of a country. `findClub` tells the club of a player.
  let memory = computer.memory
  for award, winner in honors.players:
    if winner.isSome:
      computer.writeWinner(playerPlace(country, award), winner.get, winner.get.findClub)
  for division, scorer in honors.topScorers:
    if scorer.isSome:
      computer.writeWinner(scorerPlace(country, division), scorer.get, scorer.get.findClub)
      memory.write(thisSeasonAt + uint32(goalsPlace(country, division)),
                   int8(honors.goals[division]))
  for division, manager in honors.managers:
    if manager.isSome:
      computer.writeWinner(managerPlace(country, division), manager.get,
                           game.managers[manager.get].club.get)
  if honors.fairPlay.isSome:
    memory.write(thisSeasonAt + uint32(fairPlayPlace(country)), int16(honors.fairPlay.get))
