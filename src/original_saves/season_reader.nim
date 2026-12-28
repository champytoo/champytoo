## What matches leave in the original's memory: the seasons of clubs, and where players may play.

import ../io/[club_record_layouts, meanings, records]
import ../sim/clubs/season_books
import ../sim/competitions/eligibility
import ../sim/matches/contests
import addresses, game_reader, original_memory

const
  pastSeasonCount* = 14
  eligibilitiesAt = 0x8D'u32 ## in a player's record, a byte for each competition
  expectedPlacesAt* = 0xA6'u32 ## in a club's, the same

func openBook*(memory: OriginalMemory; club: ClubId; isWriting: bool;
               start = thisSeasonAt): Record =
  openRecord(memory.place(club.placeOf.address + uint32(start), seasonBookSize), seasonBookSize,
             isWriting)

func readSeason*(memory: OriginalMemory; club: ClubId): SeasonBook =
  ## All that a club has to show for this season so far.
  memory.openBook(club, isWriting = false).exchange(result)

func readBest*(memory: OriginalMemory; club: ClubId): SeasonBook =
  ## The same for all seasons.
  memory.openBook(club, isWriting = false, allSeasonsAt).exchange(result)

func placeOfEligibility*(player: PlayerId; competition: CompetitionId): Address =
  player.placeOf.address + eligibilitiesAt + uint32(competition)

func readEligibility*(memory: OriginalMemory; player: PlayerId;
                      competition: CompetitionId): Eligibility =
  ## Whether a player may play in a competition.
  memory.read(player.placeOfEligibility(competition), uint8).meaning(Eligibility)

func readExpectedPlace*(memory: OriginalMemory; club: ClubId; competition: CompetitionId): int =
  ## The place that the board of a club expects in a competition, from 1.
  int(memory.read(club.placeOf.address + expectedPlacesAt + uint32(competition), int8))
