## Let all deals about players go on for a day.

import ../ui/display
import club_decision, deal_day, player_decision, signing, transfer_office

proc goOn(day: var DealDay): bool =
  ## Let everybody who has thought long enough decide, which can take a deal through several stages
  ## at once. Returns whether it is still there afterwards.
  let steps = [clubDecides: letClubDecide, playerDecides: letPlayerDecide,
               playerSigns: letPlayerSign]
  for stage in DealStage:
    if day.deal.stage == stage:
      if not steps[stage](day): return false
      day.readDeal
  true

proc passDayOfDeals*(display: Display; office: TransferOffice) =
  ## The part of each day that belongs to the deals.
  if office.countDeals == 0: return
  var day = DealDay(display: display, office: office, game: office.readGame)
  while day.number < office.countDeals:
    day.readDeal
    if day.game.hasToEndToday(day.deal) and not day.deal.isUrgent:
      day.deal.isUrgent = true
      day.store
    if day.game.isResting(day.deal) or day.goOn: inc day.number
