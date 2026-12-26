-- original-thread.lua -- The thread the original runs on, so that the window never waits for it.
require("love.data")
require("love.timer")
require("bootstrap")
require("app.original-loop").run(...)
