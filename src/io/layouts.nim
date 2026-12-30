## Where the original keeps what in its records, in a module for each kind of them. What a season
## leaves is in `season_layouts.nim`, which has to be imported by itself.
##
## Most names come from the databases, whose files name their own fields.

import club_layouts, competition_layouts, player_layouts

export club_layouts, competition_layouts, player_layouts
