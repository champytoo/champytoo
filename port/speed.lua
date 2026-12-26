-- speed.lua -- Give LuaJIT's compiler room. With its usual limits it forgets what it has compiled
-- about as fast as it compiles it, now that so much of the game is Fennel.
jit.opt.start("maxtrace=8000", "maxmcode=8192", "sizemcode=256")
