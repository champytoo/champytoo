## What can happen in a match, for whoever shows it.

import matches, match_tasks, pitch

type
  Restart* = enum
    ## How play goes on after a passage of it.
    playOn, ballLost, kickOff, kickOffAfterGoal, goalKick, freeKick, freeKickNearGoal, cornerKick,
    penaltyKick, shootoutPenalty, looseBall
  Chance* = enum
    ## What a delivery may lead to.
    noChance, goodChance, blunder ## of a defender
  Attempt* = enum
    ## How a player comes to shoot.
    dribbledThrough, passedTo, runThrough, headed, fromAfar, givenAway ## by a blunder
  Stopping* = enum
    ## How somebody stops the ball.
    byDuty ## in the task that he has against a delivery
    byMistake, onTheLine, beforeTheGoal
  Foul* = enum
    noFoul, handball, plainFoul, dissent, badFoul, violence
  Card* = enum
    noCard ## a warning
    yellowCard, secondYellowCard, redCard, redForFoul, redForHandball
  Height* = enum
    ## Where a shot goes.
    low, high, anyHeight
  Miss* = enum
    farOff, off, justOff, deflected, offTheFrame
  Save* = enum
    superbSave, easySave, plainSave, saveBehind, parry
  Finish* = enum
    ## How a goal looks.
    plainFinish, cleanFinish, touchedFinish, stunningFinish, emphaticFinish
  Gravity* = enum
    ## How bad an injury is.
    runsItOff, struggles, goesOff, carriedAway
  TeamChange* = enum
    ## How a team changes its formation.
    sameFormation, moreDefensive, moreAttacking
  EventKind* = enum
    kickOffEvent, setPieceGiven, setPieceDenied, ballPlayed, ballStopped, shotTaken, ownGoalNear,
    goalScored, goalDisallowed, shotMissed, shotSaved, foulCommitted, cardShown, playerInjured,
    teamChanged, halfEnded, normalTimeEnded, extraHalfEnded, matchEnded, shootoutBegun,
    wonByAwayGoals, wonByPenalties, wonBySuddenDeath
  Event* = object
    side*: MatchSide ## whose event it is
    shirt*: int ## of the one who does it
    other*: int ## the shirt of the other one who has to do with it
    zone*: Zone ## where the ball comes from
    restart*: Restart ## how this passage of play began
    height*: Height
    case kind*: EventKind
    of kickOffEvent, setPieceGiven, setPieceDenied: given*: Restart
    of ballPlayed:
      delivery*: Delivery
      target*: Zone
      chance*: Chance ## that it makes
    of ballStopped:
      stopping*: Stopping
      task*: Task
      endsChance*: bool
      outcome*: Restart
    of shotTaken, ownGoalNear: attempt*: Attempt
    of goalScored:
      finish*: Finish
      isOwnGoal*: bool
    of shotMissed: miss*: Miss
    of shotSaved: save*: Save
    of foulCommitted:
      foul*: Foul
      isPenalty*, isLastMan*, isInAir*: bool
    of cardShown: card*: Card
    of playerInjured: gravity*: Gravity
    of teamChanged:
      change*: TeamChange
      coming*, leaving*: seq[int] ## the numbers of the shirts
    of goalDisallowed, halfEnded, normalTimeEnded, extraHalfEnded, matchEnded, shootoutBegun,
       wonByAwayGoals, wonByPenalties, wonBySuddenDeath: discard
