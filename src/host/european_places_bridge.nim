## Sharing the places in the UEFA Cup by the port's rules, in the place of the original's.

import ../mode/european_places
import ../ui/display
import computer, original_place_office, processor, stand_ins

const sharePlacesAt* = 0x333F4'u32

proc shareEuropeanPlaces*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = computer.newPlaceOffice
  computer.standInFor(sharePlacesAt, proc (computer: Computer; registers: Registers): int32 =
    office.sharePlaces(display))
