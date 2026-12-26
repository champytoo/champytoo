-- run.lua -- Run the named tests under plain LuaJIT: `luajit port/test/run.lua host`.
package.path = "port/?.lua;" .. package.path
local fennel = require("lib.fennel").install({correlate = true})
fennel.path = "port/?.fnl"
for _, name in ipairs(arg) do
  local ok, message = xpcall(require("test." .. name).run, fennel.traceback)
  require("test.setup")["clean-up"]()
  print((ok and "ok: " or "FAILED: ") .. name .. (ok and "" or "\n" .. tostring(message)))
  if not ok then os.exit(1) end
end
