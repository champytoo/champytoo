-- bootstrap.lua -- Let `require` find Fennel modules, in LÖVE's main thread and in its others.
require("speed")
local fennel = require("lib.fennel").install({correlate = true, moduleName = "lib.fennel"})
debug.traceback = fennel.traceback
table.insert(package.loaders, 2, function(name)
  local path = name:gsub("%.", "/") .. ".fnl"
  if love.filesystem.getInfo(path) then
    return function(...)
      return fennel.eval(love.filesystem.read(path), {env = _G, filename = path}, ...)
    end
  end
end)
