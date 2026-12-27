## The competitions that menus and rules know by name.

type FamousCompetition* = enum
  worldCup, worldCupQualifiers, worldCupPlayoffs, europeanChampionship, europeanQualifiers
  internationalFriendlies, foreignFriendlies, under21Matches
  championsLeague, cupWinnersCup, uefaCup, europeanSuperCup, worldClubCup
  englishPremier, englishFirst, englishSecond, englishThird
  faCup, englishLeagueCup, windscreenShield, charityShield, englishPlayoffs
  scottishPremier, scottishFirst, scottishSecond, scottishThird
  scottishCup, scottishLeagueCup, scottishChallengeCup, scottishPlayoffs
  germanFirst, germanSecond, germanCup, germanLeagueCup
  frenchFirst, frenchSecond, frenchCup, frenchLeagueCup
  italianFirst, italianSecond, italianCup, italianSuperCup
  italianChampionshipPlayoff, italianRelegationPlayoff
  spanishFirst, spanishSecond, spanishCup, spanishSuperCup
  dutchFirst, dutchSecond, dutchCup, dutchSuperCup, dutchPlayoffs
  belgianFirst, belgianSecond, belgianCup, belgianPlayoffs, belgianSuperCup
  portugueseFirst, portugueseSecond, portugueseCup, portugueseOther
  portugueseChampionshipPlayoff

const competitionMarks*: array[FamousCompetition, string] = [ ## codes that no other has
  worldCup: "WCF", worldCupQualifiers: "WCQ", worldCupPlayoffs: "WQP",
  europeanChampionship: "ECF", europeanQualifiers: "ECQ", internationalFriendlies: "INF",
  foreignFriendlies: "EUF", under21Matches: "U21",
  championsLeague: "EUC", cupWinnersCup: "CWC", uefaCup: "UEC", europeanSuperCup: "ESC",
  worldClubCup: "WCC",
  englishPremier: "EPR", englishFirst: "ED1", englishSecond: "ED2", englishThird: "ED3",
  faCup: "EFC", englishLeagueCup: "ELC", windscreenShield: "EAS", charityShield: "ECS",
  englishPlayoffs: "EPL",
  scottishPremier: "SPR", scottishFirst: "SD1", scottishSecond: "SD2", scottishThird: "SD3",
  scottishCup: "SFC", scottishLeagueCup: "SLC", scottishChallengeCup: "SCC",
  scottishPlayoffs: "SPL",
  germanFirst: "GD1", germanSecond: "GD2", germanCup: "GFC", germanLeagueCup: "GLC",
  frenchFirst: "FD1", frenchSecond: "FD2", frenchCup: "FFC", frenchLeagueCup: "FLC",
  italianFirst: "ISA", italianSecond: "ISB", italianCup: "IFC", italianSuperCup: "ICS",
  italianChampionshipPlayoff: "CPL", italianRelegationPlayoff: "RPL",
  spanishFirst: "SP1", spanishSecond: "SP2", spanishCup: "SPC", spanishSuperCup: "SSC",
  dutchFirst: "HD1", dutchSecond: "HD2", dutchCup: "HFC", dutchSuperCup: "HSC",
  dutchPlayoffs: "HPL",
  belgianFirst: "BD1", belgianSecond: "BD2", belgianCup: "BFC", belgianPlayoffs: "BPL",
  belgianSuperCup: "BSC",
  portugueseFirst: "PD1", portugueseSecond: "PD2", portugueseCup: "PFC", portugueseOther: "PSC",
  portugueseChampionshipPlayoff: "PPL"]
