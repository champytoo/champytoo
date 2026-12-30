## What can happen to a player's health.

const longInjury* = 15 ## days

type
  BodyPart* = enum
    ## Where an injury is, in the words of doctors who do not know more yet.
    wholeBody = "a virus", foot = "a foot injury", lowerLeg = "a leg injury",
    knee = "a knee injury", thigh = "a leg injury", groin = "a groin injury",
    back = "a back injury", hand = "a hand injury", arm = "an arm injury",
    shoulder = "a shoulder injury", neck = "a neck injury", head = "a head injury"
  Injury* = enum
    ## Everything that keeps a player from playing, with its name.
    noInjury = ""
    cold = "a cold", flu = "the flu", virus = "a virus", foodPoisoning = "food poisoning"
    twistedAnkle = "a twisted ankle", sprainedAnkle = "a sprained ankle",
    damagedFoot = "a damaged foot", stubbedToe = "a stubbed toe", damagedHeel = "a damaged heel",
    brokenToe = "a broken toe", strainedAnkleLigaments = "strained ankle ligaments",
    damagedAchillesTendon = "a damaged achilles tendon",
    tornAnkleLigaments = "torn ankle ligaments", brokenAnkle = "a broken ankle",
    brokenFoot = "a broken foot"
    bruisedShin = "a bruised shin", calfStrain = "a calf strain",
    tornCalfMuscle = "a torn calf muscle", gashedShin = "a gashed leg",
    shinSplints = "shin splints", brokenShin = "a broken leg"
    twistedKnee = "a twisted knee", strainedKneeLigaments = "strained knee ligaments",
    damagedKneeCap = "a damaged knee cap", damagedKneeCartilage = "damaged knee cartilage",
    tornKneeLigaments = "torn knee ligaments",
    damagedCruciateLigament = "a damaged cruciate ligament"
    pulledHamstring = "a pulled hamstring", bruisedThigh = "a bruised thigh",
    thighStrain = "a thigh strain", tornHamstring = "a torn hamstring", deadLeg = "a dead leg",
    gashedThigh = "a gashed leg", brokenThigh = "a broken leg"
    groinStrain = "a groin strain", tornGroinMuscle = "a torn groin muscle",
    hipInjury = "a hip injury", brokenPelvis = "a broken pelvis"
    bruisedRibs = "bruised ribs", chestInjury = "a chest injury", backStrain = "a back strain",
    fracturedRibs = "fractured ribs", brokenRibs = "broken ribs", slippedDisc = "a slipped disc",
    damagedSpine = "a damaged spine"
    stubbedFinger = "a stubbed finger", cutHand = "a cut hand", brokenFinger = "a broken finger",
    brokenHand = "a broken hand"
    sprainedWrist = "a sprained wrist", strainedWrist = "a strained wrist",
    damagedElbow = "a damaged elbow", fracturedWrist = "a fractured wrist",
    gashedArm = "a gashed arm", fracturedArm = "a fractured arm", brokenWrist = "a broken wrist",
    brokenArm = "a broken arm"
    damagedShoulder = "a damaged shoulder", dislocatedShoulder = "a dislocated shoulder",
    brokenShoulder = "a broken shoulder"
    strainedNeck = "a strained neck", damagedNeck = "a damaged neck",
    brokenCollarbone = "a broken collarbone"
    bruisedHead = "a bruised head", facialInjury = "a facial injury",
    gashedHead = "a gashed head", bruisedJaw = "a bruised jaw", concussion = "concussion",
    brokenNose = "a broken nose", fracturedJaw = "a fractured jaw",
    dislocatedJaw = "a dislocated jaw", fracturedCheekbone = "a fractured cheekbone",
    brokenCheekbone = "a broken cheekbone", brokenJaw = "a broken jaw",
    fracturedSkull = "a fractured skull"

  Severity* = enum
    light, medium, serious, grave
  InjuryKind = tuple
    severity: Severity
    least, spread: int ## the days that it lasts, and so many more at most, less one
    comesBack: bool ## a player can get it again and again

const injuryKinds*: array[cold .. fracturedSkull, InjuryKind] = [
    (light, 1, 3, false), (medium, 2, 5, false), (serious, 2, 5, false), (grave, 2, 5, false),
    (light, 15, 25, false), (light, 10, 20, false), (light, 10, 15, false), (light, 10, 10, false),
    (light, 5, 10, false), (medium, 10, 15, false), (medium, 15, 30, true),
    (serious, 20, 40, true), (serious, 30, 200, true), (serious, 60, 210, false),
    (serious, 60, 60, false), (light, 3, 11, false), (light, 15, 25, true), (medium, 30, 65, true),
    (medium, 5, 16, false), (serious, 25, 100, true), (serious, 90, 400, false),
    (light, 10, 15, false), (medium, 10, 20, true), (serious, 20, 40, false),
    (serious, 10, 35, true), (serious, 50, 60, true), (grave, 180, 540, true),
    (light, 15, 25, true), (light, 3, 10, false), (light, 5, 20, true), (medium, 50, 45, true),
    (medium, 3, 5, false), (medium, 5, 12, false), (serious, 90, 400, false),
    (light, 15, 25, true), (medium, 50, 45, true), (medium, 20, 100, false),
    (grave, 90, 300, false), (light, 3, 5, false), (light, 5, 20, false), (light, 10, 10, true),
    (medium, 20, 40, false), (medium, 20, 40, false), (grave, 45, 180, true),
    (grave, 45, 290, false), (light, 1, 5, false), (medium, 1, 5, false), (medium, 3, 5, false),
    (serious, 10, 10, false), (light, 3, 3, false), (light, 5, 5, false), (light, 5, 10, false),
    (medium, 20, 15, false), (serious, 3, 5, false), (serious, 20, 15, false),
    (serious, 20, 30, false), (serious, 20, 30, false), (light, 5, 25, false),
    (serious, 5, 10, true), (serious, 20, 45, false), (medium, 5, 10, false),
    (medium, 10, 25, false), (grave, 30, 45, false), (light, 5, 5, false), (light, 3, 10, false),
    (medium, 3, 10, false), (medium, 3, 10, false), (medium, 3, 6, false), (medium, 3, 6, false),
    (serious, 20, 20, false), (serious, 20, 20, false), (serious, 20, 20, false),
    (serious, 20, 60, false), (serious, 20, 60, false), (grave, 60, 180, false)]

func bodyPart*(injury: range[cold .. fracturedSkull]): BodyPart =
  case injury
  of cold .. foodPoisoning: wholeBody
  of twistedAnkle .. brokenFoot: foot
  of bruisedShin .. brokenShin: lowerLeg
  of twistedKnee .. damagedCruciateLigament: knee
  of pulledHamstring .. brokenThigh: thigh
  of groinStrain .. brokenPelvis: groin
  of bruisedRibs .. damagedSpine: back
  of stubbedFinger .. brokenHand: hand
  of sprainedWrist .. brokenArm: arm
  of damagedShoulder .. brokenShoulder: shoulder
  of strainedNeck .. brokenCollarbone: neck
  of bruisedHead .. fracturedSkull: head
