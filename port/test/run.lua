-- run.lua -- Run a module of this folder under plain LuaJIT: `luajit port/test/run.lua host`.
package.path = "port/?.lua;" .. package.path
require("speed")
local fennel = require("lib.fennel").install({correlate = true})
fennel.path = "port/?.fnl"
local name = arg[1]
local ok, message = xpcall(require("test." .. name).run, fennel.traceback, unpack(arg, 2))
require("test.setup")["clean-up"]()
print((ok and "ok: " or "FAILED: ") .. name .. (ok and "" or "\n" .. tostring(message)))
os.exit(ok and 0 or 1)
