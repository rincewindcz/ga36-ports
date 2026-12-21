-- GA36_DEBUG=1: frame rate, frame time and memory in run.log every 2 s.

local acc, frames, worst = 0, 0, 0

print("jit", jit and jit.version, jit and jit.status())

return function(dt)
	acc, frames, worst = acc + dt, frames + 1, math.max(worst, dt)
	if acc >= 2 then
		local sprites = require("ga36.perf").stats
		print(string.format("fps %.1f worst %.0f ms state %s lua %.0f KB tex %.1f MB sprites %d/%d",
			frames / acc, worst * 1000, Game.state, collectgarbage("count"),
			love.graphics.getStats().texturememory / 1048576, sprites.drawn, sprites.sprites))
		io.stdout:flush()
		acc, frames, worst = 0, 0, 0
	end
end
