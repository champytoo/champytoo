## Everybody in the game, for rules about players that change them one after the other.

import ../sim/[market, random]
export market, random

type People* = ref object of RootObj
  market*: Market
  random*: Random
