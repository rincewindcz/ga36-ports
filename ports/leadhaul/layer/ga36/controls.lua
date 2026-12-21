-- Gamepad controls: analog movement and look in game, focus navigation in menus.
-- Every connected pad is read, so a second (virtual) pad works next to the built-in one.

local DEAD = 0.18
local TURN, PITCH = 3.2, 2.0      -- rad/s at full deflection and sensitivity 1
local BOOST, BOOST_TIME = 1.6, 0.35 -- turn rate multiplier after holding the stick at the edge
local REPEAT_DELAY, REPEAT_RATE = 0.35, 0.09

local GAME_KEYS = {
	a = "e",
	b = "space",
	x = "[",
	y = "]",
	leftshoulder = "q",
	triggerleft = "q",
	rightshoulder = "m1",
	triggerright = "m1",
	start = "escape",
}

local held = {}       -- virtual keys held now ("m1" is the left mouse button)
local latched = {}    -- pad buttons pressed since the last poll
local suppressed = {} -- pad buttons held across a state change, ignored until released
local lastState
local boost = 0

local padList = {}

local function pads()
	return padList
end

local function refreshPads()
	padList = {}
	for _, js in ipairs(love.joystick.getJoysticks()) do
		if js:isGamepad() then padList[#padList + 1] = js end
	end
end

love.joystickadded = refreshPads
love.joystickremoved = refreshPads

local function axis(name)
	local v = 0
	for _, js in ipairs(pads()) do v = v + js:getGamepadAxis(name) end
	return math.max(-1, math.min(1, v))
end

local function stick(xName, yName)
	local x, y = axis(xName), axis(yName)
	local m = math.sqrt(x * x + y * y)
	if m < DEAD then return 0, 0, 0 end
	local scaled = math.min(1, (m - DEAD) / (1 - DEAD))
	return x / m * scaled, y / m * scaled, scaled
end

local function buttonDown(name)
	if name == "triggerleft" or name == "triggerright" then
		return axis(name) > 0.5
	end
	if latched[name] then return true end
	for _, js in ipairs(pads()) do
		if js:isGamepadDown(name) then return true end
	end
	return false
end

local function active(name)
	return buttonDown(name) and not suppressed[name]
end

local logPad = os.getenv("GA36_DEBUG") == "1"

function love.gamepadpressed(js, button)
	latched[button] = true
	if logPad then print("pad " .. js:getID() .. " " .. button .. " in " .. tostring(Game and Game.state)) end
end

-- [[ held keys reach the game through love.keyboard.isDown and love.mouse.isDown ]]

local realKeyDown, realMouseDown = love.keyboard.isDown, love.mouse.isDown

love.keyboard.isDown = function(...)
	for i = 1, select("#", ...) do
		if held[(select(i, ...))] then return true end
	end
	return realKeyDown(...)
end

love.mouse.isDown = function(...)
	for i = 1, select("#", ...) do
		if held["m" .. (select(i, ...))] then return true end
	end
	return realMouseDown(...)
end

local function setHeld(want)
	for key in pairs(want) do
		if not held[key] then
			held[key] = true
			if key == "m1" then love.mousepressed(0, 0, 1, false) else love.keypressed(key, key, false) end
		end
	end
	for key in pairs(held) do
		if not want[key] then
			held[key] = nil
			if key == "m1" then love.mousereleased(0, 0, 1) else love.keyreleased(key) end
		end
	end
end

-- [[ menus ]]

local focus = {}   -- menu -> focused element
local nav = { dir = nil, timer = 0 }

local function activeMenu()
	for _, m in ipairs(Menu.list) do
		if m.state == Game.state then return m end
	end
end

local function isButton(e)
	for _, b in ipairs(MenuButton.list) do if b == e then return true end end
end

local function isSlider(e)
	for _, s in ipairs(MenuSlider.list) do if s == e then return true end end
end

local function focusables(menu)
	local list = {}
	for _, e in pairs(menu.elements) do
		if isButton(e) or isSlider(e) then list[#list + 1] = e end
	end
	table.sort(list, function(a, b)
		if a.y ~= b.y then return a.y < b.y end
		return a.x < b.x
	end)
	return list
end

local function center(e)
	return e.x + e.w * 0.5, e.y + e.h * 0.5
end

local function currentFocus(menu)
	local list = focusables(menu)
	local f = focus[menu]
	for _, e in ipairs(list) do
		if e == f then return f, list end
	end
	focus[menu] = list[1]
	return list[1], list
end

local function moveFocus(menu, dx, dy)
	local f, list = currentFocus(menu)
	if not f then return end
	local fx, fy = center(f)
	local best, bestScore
	for _, e in ipairs(list) do
		if e ~= f then
			local ex, ey = center(e)
			local along = (ex - fx) * dx + (ey - fy) * dy
			local across = math.abs((ex - fx) * dy) + math.abs((ey - fy) * dx)
			if along > 0 then
				local score = along + across * 2
				if not bestScore or score < bestScore then best, bestScore = e, score end
			end
		end
	end
	if best then focus[menu] = best end
end

local function stepSlider(s, dir)
	local v = math.floor(s.value / s.steps + 0.5) * s.steps + dir * s.steps
	s.value = math.max(0, math.min(1, v))
	s.func(s.value)
end

local function findButton(menu, labels)
	for _, e in ipairs(focusables(menu)) do
		if isButton(e) then
			for _, l in ipairs(labels) do
				if e.label == l then return e end
			end
		end
	end
end

local function menuDirection()
	local x, y = stick("leftx", "lefty")
	local dx, dy = 0, 0
	if buttonDown("dpleft") or x < -0.5 then dx = -1 elseif buttonDown("dpright") or x > 0.5 then dx = 1 end
	if buttonDown("dpup") or y < -0.5 then dy = -1 elseif buttonDown("dpdown") or y > 0.5 then dy = 1 end
	if dy ~= 0 then return 0, dy end
	return dx, 0
end

local function updateMenu(menu, dt, want)
	local f = currentFocus(menu)
	local dx, dy = menuDirection()
	local dir = (dx ~= 0 or dy ~= 0) and (dx .. "," .. dy) or nil
	local step = false
	if dir ~= nav.dir then
		nav.dir, nav.timer, step = dir, REPEAT_DELAY, dir ~= nil
	elseif dir then
		nav.timer = nav.timer - dt
		if nav.timer <= 0 then nav.timer, step = REPEAT_RATE, true end
	end
	if step then
		if f and dx ~= 0 and isSlider(f) then stepSlider(f, dx) else moveFocus(menu, dx, dy) end
	end

	f = currentFocus(menu)
	if f and isButton(f) and active("a") then want.m1 = true end
	if latched.b and not suppressed.b then
		local back = findButton(menu, { "Back", "Resume" })
		if back then back.func() end
	end
	if latched.start and not suppressed.start and Game.state == "paused" then
		Game.state = "playing"
	end
end

-- [[ per frame ]]

local polledMenu

local function dropClicks(list)
	for i = #list, 1, -1 do
		if list[i].key == "m1" then table.remove(list, i) end
	end
end

local function poll(dt)
	if lastState ~= Game.state then
		lastState = Game.state
		-- a click is seen for two frames; do not let it reach the next menu as well
		dropClicks(presses)
		dropClicks(releases)
		for _, name in ipairs({ "a", "b", "x", "y", "leftshoulder", "rightshoulder", "triggerleft", "triggerright", "start", "back" }) do
			if buttonDown(name) then suppressed[name] = true end
		end
	end
	for name in pairs(suppressed) do
		if not buttonDown(name) then suppressed[name] = nil end
	end

	local want = {}
	if Game.state == "playing" then
		for button, key in pairs(GAME_KEYS) do
			if active(button) then want[key] = true end
		end
	else
		local menu = activeMenu()
		if menu then updateMenu(menu, dt, want) end
	end
	polledMenu = activeMenu()
	setHeld(want)
	latched = {}
end

local function install()
	refreshPads()
	local moveDir = Controller.getMoveDir
	Controller.getMoveDir = function(self)
		local x, y, m = stick("leftx", "lefty")
		if m > 0 then return math.atan2(y, x) end
		local dx, dz = 0, 0
		if buttonDown("dpup") then dz = dz - 1 end
		if buttonDown("dpdown") then dz = dz + 1 end
		if buttonDown("dpleft") then dx = dx - 1 end
		if buttonDown("dpright") then dx = dx + 1 end
		if dx ~= 0 or dz ~= 0 then return math.atan2(dz, dx) end
		return moveDir(self)
	end

	local cameraDelta = Controller.getCameraDirDelta
	Controller.getCameraDirDelta = function(self)
		local mdx, mdy = cameraDelta(self)
		local x, y, m = stick("rightx", "righty")
		if m > 0.95 and math.abs(x) > math.abs(y) then
			boost = math.min(1, boost + hdt / BOOST_TIME)
		else
			boost = 0
		end
		local curve = m ^ 1.6 / math.max(m, 1e-6)
		local s = self.mouse.sensitivity * hdt
		local turn = TURN * (1 + (BOOST - 1) * boost)
		return mdx + x * curve * turn * s, mdy + y * curve * PITCH * s
	end

	local cursorPos = Controller.getCursorPos
	Controller.getCursorPos = function(self)
		local menu = activeMenu()
		if menu and #pads() > 0 then
			-- a menu opened during this frame has nothing under the cursor yet
			if menu ~= polledMenu then return -1000, -1000 end
			local f = currentFocus(menu)
			if f then return center(f) end
		end
		return cursorPos(self)
	end

	local weapons = { weapon_pistol, weapon_shotgun, weapon_machinegun, weapon_chargerifle, weapon_rocketlauncher }
	local swapped = Controller.getSwappedWeapon
	Controller.getSwappedWeapon = function(self, index)
		if index then return swapped(self, index) end
		local dir = Input:isPressed(self.binds.nextWeapon) and 1 or Input:isPressed(self.binds.previousWeapon) and -1
		if not dir then return swapped(self) end
		local current = 1
		for i, w in ipairs(weapons) do
			if w.name == Player.weapon.name then current = i end
		end
		for k = 1, #weapons - 1 do
			local w = weapons[(current - 1 + dir * k) % #weapons + 1]
			if contains(Player.weapons, w.name) then return w end
		end
		return false
	end

	for _, m in ipairs(Menu.list) do
		local drawCursor = m.drawCursor
		m.drawCursor = function(self)
			if #pads() == 0 then drawCursor(self) end
		end
	end
end

return {
	install = install,
	poll = function(dt) poll(math.min(dt, 1 / 15)) end,
}
