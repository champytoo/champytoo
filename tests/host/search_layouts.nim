## Where the port keeps what in its record of the last search for players. See `records.nim` for
## the kinds of fields.

import io/records
import sim/search_criteria

func exchange*(record: Record; criteria: var Criteria) =
  ## What a search is for, in a form of the port's own.
  record.choice 0x1, criteria.usualPlace
  record.choice 0x2, criteria.status
  record.choice 0x3, criteria.position
  record.choice 0x4, criteria.side
  record.choice 0x5, criteria.age
  record.choice 0x6, criteria.value
  record.choice 0x7, criteria.place
  record.flag 0x8, criteria.onlyAvailable
  record.flag 0x9, criteria.onlyFit
  record.choice 0xA, criteria.order
  record.flag 0xB, criteria.hasWords
  for skill, limits in criteria.skills.mpairs:
    record.number 0xC + 2 * ord(skill), uint8, limits[least]
    record.number 0xD + 2 * ord(skill), uint8, limits[most]
