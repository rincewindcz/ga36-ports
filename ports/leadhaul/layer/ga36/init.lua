-- GA36 layer, loaded at the end of the game's main.lua. LOVE turns the LuaJIT compiler
-- off on ARM; this game runs about twice as fast with it on.

if jit then jit.on() end

local controls = require("ga36.controls")
local display = require("ga36.display")
local settings = require("ga36.settings")
local perf = require("ga36.perf")
local debug = os.getenv("GA36_DEBUG") == "1" and require("ga36.debug")

local load, update = love.load, love.update

function love.load(...)
	load(...)
	display.install()
	controls.install()
	settings.install()
	perf.install()
end

function love.update(dt)
	if debug then debug(dt) end
	controls.poll(dt)
	update(dt)
end
