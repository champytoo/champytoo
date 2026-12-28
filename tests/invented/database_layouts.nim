## The fields of the three databases, in their order. The port finds a field by its name, but the
## original by its place.

const
  number* = '#' ## in front of the name of a field that is no text
  uniqueNumber* = "Unique ID" ## of a record; it is the place of the record in the file
  attributes* = [
    "#Adaptability", "#Aggression", "#Big-Occasion", "#Character", "#Consistency", "#Creativity",
    "#Determination", "#Dirtyness", "#Dribbling", "#Flair", "#Heading", "#Influence", "#Inj Prone",
    "#Marking", "#Off the ball", "#Pace", "#Passing", "#Positioning", "#Set Pieces", "#Shooting",
    "#Stamina", "#Strength", "#Tackling", "#Technique"]
  teamLayout* = @[
    "#Unique ID", "UK Long Name", "UK Short Name", "UK description", "Ita Long Name",
    "Ita Short Name", "Ita Description", "Ger Long Name", "Ger Short Name", "Ger Description",
    "Spa Long Name", "Spa Short Name", "Spa Description", "Fre Long Name", "Fre Short Name",
    "Fre Description", "Por Long Name", "Por Short Name", "Por Description", "Dut Long Name",
    "Dut Short Name", "Dut Description", "Nation", "Region", "#Developed", "#X Co-ord",
    "#Y Co-ord", "#EEC Member", "#TCoef 89-93", "City or Area", "Stadium Name", "#Capacity",
    "#Seating", "#Following", "#Reputation", "#Blend", "Formation", "Style", "Home Text Col",
    "Home Back Col", "Away Text Col", "Away Back Col", "Division", "Last Division",
    "#Last Position", "#Cash", "#League Std", "#Under 21", "#B team ?", "#Essential",
    "#Transfer Record", "#Italian Gender", "#French Gender", "#Portuguese Gend"]
  playerLayout* = @[
    "#Unique ID", "First Name", "Second Name", "Nation", "#Caps", "#Goals", "Current Club",
    "Date Joined", "Contract Ends", "Date of Birth", "#Age", "#Goalkeeper", "#Sweeper", "#Defence",
    "#Anchor", "#Midfield", "#Support", "#Attack", "#Right Sided", "#Left Sided", "#Central",
    "#Ability", "#Potential", "#Reputation"] & @attributes
  managerLayout* = @[
    "#Unique ID", "First Name", "Second Name", "Nation", "#Yrs In Game", "Favoured Club",
    "#Motivating Abil", "#Judgement", "#Reputation", "Formation", "Style", "Current Club",
    "Date Joined", "National Job", "Date Started", "#Playing ?", "#Board Conf."]
