## What a person is told about players when a day goes by, and what follows from it.
##
## The day of a player goes in steps, in this order. Each brings one report at most, which the
## person reads before anything else happens.

import complaints, market

type
  DayStep* = enum
    healthStep, conditionStep
    domesticBanStep, domesticBanStartStep, domesticReturnStep
    europeanBanStep, europeanBanStartStep, europeanReturnStep
    internationalBanStep, internationalBanStartStep, internationalReturnStep
    workPermitStep, contractEndStep, offerStep, answerStep, waitingStep
    toReservesStep, fromReservesStep, fameStep
    wishStep, loanStep, moodStep
  Duty* = object
    ## The next matches of a national team, when a player of it is hurt.
    matches*: string ## in the original's words, such as `for the game against Italy`
    canReplace*: bool ## there is still time to call up somebody else
  ReportKind* = enum
    injured, recovered
    suspended, suspendedLonger, suspensionBegun, suspensionOver
    permitExpired, permitRenewed
    contractOver, contractSigned, contractRejected
    leavesForNothing ## as his contract says so
    leavesByRuling ## of the court that gave this right to all players
    asksToLeave ## a question: is he put on the list?
    hasToBeListed, isToldToStay, isListed, wantsToStay
    isRecalled, loanOver
  Report* = object
    kind*: ReportKind
    player*: PlayerId
    team*: ClubId ## whose manager is told
    ban*: BanKind ## if it is about one
    duty*: Option[Duty] ## what an injury means for his country
    isWithdrawn*: bool ## and that it did not wait for its manager
    clause*: Option[ReleaseClause] ## that has ended his contract
    complaint*: Complaint ## why he asks to leave
  Aftermath* = enum
    ## What happens when the report has been read.
    nothingFollows
    isReleased ## he is without a club
    joinsReserves ## of his club, who lends him to nobody
    returnsFromLoan
    accepts, refuses ## to stay at his club, or to put him on the list
  Outcome* = object
    ## What a step of the day leads to.
    report*: Option[Report]
    aftermath*: Aftermath
    affected*: seq[PlayerId] ## who is not as before, besides him
    manager*: Option[ManagerId] ## the same for one
    nation*: Option[ClubId] ## and for a national team

func banKind*(step: range[domesticBanStep .. internationalReturnStep]): BanKind =
  ## Which ban a step is about.
  case step
  of domesticBanStep .. domesticReturnStep: domesticBan
  of europeanBanStep .. europeanReturnStep: europeanBan
  of internationalBanStep .. internationalReturnStep: internationalBan

func reports*(kind: ReportKind; player: PlayerId; team: ClubId): Outcome =
  ## An outcome that is only something to tell.
  Outcome(report: some(Report(kind: kind, player: player, team: team)))

func clubToTell*(market: Market; player: Player): Option[ClubId] =
  ## The club of a person that has to know about a player: his own, or that where he is on loan.
  if market[player.club.get].isLedByHuman: player.club
  elif player.isOnLoan and market[player.loanClub.get].isLedByHuman: player.loanClub
  else: none(ClubId)
