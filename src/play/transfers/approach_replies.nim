## What a manager hears who would like to have a player of another club.

import std/options
import ../../sim/games
import ../../sim/transfers/[hindrances, selling]
import ../../ui/[display, languages, names]

func describeTooMany*(names: seq[string]): string =
  ## When a club is in talks about as many players as it may.
  tr"You are allowed to have a maximum of five negotiations in progress at any one time." & " " &
    tr("You have already made approaches for {players}.", players = names.joinNames)

func tellDeadline*(game: Game; team, club: ClubId): Message =
  ## Tell a team that nobody can change clubs any more in the country of a club.
  let country = game.clubs[game.clubs[club].nation.get].englishLongName
  Message(team: team, title: tr"Transfer Deadline",
          text: tr("The deadline for transfers involving clubs in {country} has passed.",
                   country = country))

func replyTo*(game: Game; team: ClubId; id: PlayerId; hindrance: Hindrance): Option[Message] =
  ## Why the talks cannot begin, or none if there is nothing to say.
  let name = game.players[id].fullName
  func reply(title, text: string): Option[Message] =
    some(Message(team: team, title: title, text: text))
  case hindrance
  of windowClosed: some(game.tellDeadline(team, team))
  of alreadyLoaned:
    let host = game.clubs[game.players[id].loanClub.get].englishLongName
    reply(tr"Already On Loan",
          tr("{player} is currently on loan to {club}. You may try and loan him only after he " &
             "has returned.", player = name, club = host))
  of sameDivision:
    reply(tr"Same Division",
          tr"You are not allowed to loan a player to or from a club in the same division.")
  of tooManyLoans:
    reply(tr"Maximum Five Loans",
          tr"You are allowed to loan in a maximum of five players in one season.")
  of isInExchange:
    reply(tr"Already Signing",
          tr("You are already trying to sign {player} in a part exchange deal.", player = name))
  of isInOthersExchange:
    reply(tr"Already Involved",
          tr("{player} is already involved in another part exchange deal.", player = name))
  of nothingHinders, unusedHindrance, hasOwnBid, replacesSame, isExchangedForSame, hasOthersBid:
    none(Message)

func replyTo*(game: Game; team: ClubId; id: PlayerId; refusal: Refusal;
              isLoan: bool): Message =
  ## What the club of the player says.
  let name = game.players[id].fullName
  let seller = game.players[id].club.get
  let club = game.clubs[seller].englishLongName
  let rejection = tr("{club} reject your approach.", club = club)
  func reply(title, text: string): Message = Message(team: team, title: title, text: text)
  case refusal
  of isPlayerManager:
    reply(tr"Player-Manager",
          tr("{player} is currently player-manager at {club}. He is unavailable for transfer.",
             player = name, club = club))
  of wantedByRivals:
    reply(tr"Approach Rejected", rejection & " " &
      (if isLoan: tr("They are not prepared to loan {player} to a rival club.", player = name)
       else: tr("They are not prepared to sell {player} to a rival club.", player = name)))
  of isNotForSale, arrivedLately, lacksKeepers, lacksPlayers, isNotForLoan:
    reply(tr"Approach Rejected", rejection & " " &
      (if isLoan: tr("{player} is not available for loan.", player = name)
       else: tr("{player} is not for sale at any price.", player = name)))
