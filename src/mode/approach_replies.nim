## What a manager hears who would like to have a player of another club.

import std/options
import ../sim/[games, other_players]
import ../ui/[display, names]

func describeTooMany*(names: seq[string]): string =
  ## When a club is in talks about as many players as it may.
  "You are allowed to have a maximum of five negotiations in progress at any one time. You have " &
    "already made approaches for " & names.joinNames & "."

func tellDeadline*(game: Game; team, club: ClubId): Message =
  ## Tell a team that nobody can change clubs any more in the country of a club.
  let country = game.clubs[game.clubs[club].nation.get].englishLongName
  Message(team: team, title: "Transfer Deadline",
          text: "The deadline for transfers involving clubs in " & country & " has passed.")

func replyTo*(game: Game; team: ClubId; id: PlayerId; hindrance: Hindrance): Option[Message] =
  ## Why the talks cannot begin, or none if there is nothing to say.
  let name = game.players[id].fullName
  func reply(title, text: string): Option[Message] =
    some(Message(team: team, title: title, text: text))
  case hindrance
  of windowClosed: some(game.tellDeadline(team, team))
  of alreadyLoaned:
    let host = game.clubs[game.players[id].loanClub.get].englishLongName
    reply("Already On Loan", name & " is currently on loan to " & host &
          ". You may try and loan him only after he has returned.")
  of sameDivision:
    reply("Same Division",
          "You are not allowed to loan a player to or from a club in the same division.")
  of tooManyLoans:
    reply("Maximum Five Loans",
          "You are allowed to loan in a maximum of five players in one season.")
  of isInExchange:
    reply("Already Signing", "You are already trying to sign " & name & " in a part exchange deal.")
  of isInOthersExchange:
    reply("Already Involved", name & " is already involved in another part exchange deal.")
  of nothingHinders, unusedHindrance, hasOwnBid, replacesSame, isExchangedForSame, hasOthersBid:
    none(Message)

func replyTo*(game: Game; team: ClubId; id: PlayerId; view: SellerView;
              isLoan: bool): Option[Message] =
  ## What the club of the player says, or none if it waits for an offer.
  let name = game.players[id].fullName
  let seller = game.players[id].club.get
  let club = game.clubs[seller].englishLongName
  func reply(title, text: string): Option[Message] =
    some(Message(team: team, title: title, text: text))
  case view
  of listens: none(Message)
  of deadlinePassed: some(game.tellDeadline(team, seller))
  of isPlayerManager:
    reply("Player-Manager", name & " is currently player-manager at " & club &
          ". He is unavailable for transfer.")
  of isRival:
    reply("Approach Rejected", club & " reject your approach. They are not prepared to " &
          (if isLoan: "loan" else: "sell") & " " & name & " to a rival club.")
  of notForSaleToday, joinedLately, isKeyPlayer, squadTooSmall, notForLoan:
    reply("Approach Rejected", club & " reject your approach. " & name & " is not " &
          (if isLoan: "available for loan" else: "for sale at any price") & ".")
  of wantsFortune:
    reply("Unwilling To Sell", club & " are not willing to sell " & name &
          ". However, they may re-consider if they receive a large enough offer.")
