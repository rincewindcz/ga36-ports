-- CPU and load time savings for the A23: sprites outside the view or behind walls are not drawn,
-- billboards are turned only when drawn, uniforms are sent only when they change,
-- wall separation stops once nothing touches, and an idle melee no longer runs the
-- world collision every frame.

local NEAR = 1.5     -- always draw sprites this close (cells)
local COS_VIEW = 0.2 -- cos of the widest horizontal angle still drawn (about 78 degrees)

local stats = { sprites = 0, drawn = 0 }

-- Runs before the game loads anything: music streams instead of being decoded whole
-- on every level load, and each sound file is decoded once and shared by its sources.
do
	local newSource = love.audio.newSource
	local decoded = {}
	love.audio.newSource = function(source, kind, ...)
		if type(source) == "string" and kind == "static" then
			if source:match("^assets/audio/music/") then
				return newSource(source, "stream", ...)
			end
			decoded[source] = decoded[source] or love.sound.newSoundData(source)
			return newSource(decoded[source], ...)
		end
		return newSource(source, kind, ...)
	end
end

local function camera()
	local c = g3d.camera
	local x, z = c.position[1], c.position[3]
	local lx, lz = c.target[1] - x, c.target[3] - z
	local l = math.sqrt(lx * lx + lz * lz)
	if l < 1e-6 then return x, z, nil, nil end
	return x, z, lx / l, lz / l
end

-- Grid line of sight from (x0, z0) to (x1, z1); the end cell itself does not block.
local function clear(x0, z0, x1, z1)
	local occ = World.occlusionArray
	local cx, cz = math.floor(x0), math.floor(z0)
	local ex, ez = math.floor(x1), math.floor(z1)
	local dx, dz = x1 - x0, z1 - z0
	local sx, sz = dx > 0 and 1 or -1, dz > 0 and 1 or -1
	local tdx = dx ~= 0 and math.abs(1 / dx) or math.huge
	local tdz = dz ~= 0 and math.abs(1 / dz) or math.huge
	local tx = dx ~= 0 and ((dx > 0 and (cx + 1 - x0) or (x0 - cx)) * tdx) or math.huge
	local tz = dz ~= 0 and ((dz > 0 and (cz + 1 - z0) or (z0 - cz)) * tdz) or math.huge
	for _ = 1, 256 do
		if cx == ex and cz == ez then return true end
		if tx < tz then
			cx, tx = cx + sx, tx + tdx
		else
			cz, tz = cz + sz, tz + tdz
		end
		if cx == ex and cz == ez then return true end
		local col = occ[cx]
		if col == nil or col[cz] then return false end
	end
	return true
end

local function visible(x, z, radius, camX, camZ, fx, fz)
	local dx, dz = x - camX, z - camZ
	local d = math.sqrt(dx * dx + dz * dz)
	if d < NEAR + radius or not fx then return true end
	if (dx * fx + dz * fz) / d < COS_VIEW - radius / d then return false end
	if clear(camX, camZ, x, z) then return true end
	-- sprite edges, so wide sprites do not vanish around corners
	local px, pz = -dz / d * radius, dx / d * radius
	return clear(camX, camZ, x + px, z + pz) or clear(camX, camZ, x - px, z - pz)
end

-- Same probes, order and pushes as CollisionBox.separateFromWorld, but it stops at the
-- first pass that touches no wall: later passes would not move the box either.
local probes = {}
do
	local step = math.pi * 2 / 8
	for ang = step, math.pi * 2, step do
		probes[#probes + 1] = { math.cos(ang), math.sin(ang), math.cos(ang + math.pi), math.sin(ang + math.pi) }
	end
end

local function separateFromWorld(self)
	local occ = World.occlusionArray
	local maxX, maxZ = #occ - 1, #occ[1] - 1
	local step = .005
	for _ = 1, 10 do
		local hit = false
		for k = 1, #probes do
			local p = probes[k]
			local x = math.min(math.max(0, self.x + p[1] * self.w), maxX)
			local z = math.min(math.max(0, self.z + p[2] * self.l), maxZ)
			if occ[math.floor(x)][math.floor(z)] then
				self:move(p[3] * step, 0, p[4] * step)
				hit = true
			end
		end
		if not hit then break end
	end
	return self.x, self.y, self.z
end

-- Pawn.collideWithEnvironment against cached "world" boxes, calling separate only for
-- boxes that touch: for the others it returned the box's own position, and the pawn
-- is synced to the box at the end in any case.
local boxes, boxesVersion, version = {}, -1, 0
local abs = math.abs

local function worldBoxes()
	if boxesVersion ~= version then
		boxes = {}
		for _, box in pairs(CollisionBox.list) do
			if box.collisionFilter == "world" then boxes[#boxes + 1] = box end
		end
		boxesVersion = version
	end
	return boxes
end

local function collideWithEnvironment(self)
	local own = self.collisionBox
	local list = worldBoxes()
	for i = 1, #list do
		local box = list[i]
		if box ~= own and abs(own.x - box.x) < own.w + box.w and abs(own.y - box.y) < own.h + box.h
			and abs(own.z - box.z) < own.l + box.l then
			local x, y, z = own:separate(box)
			self:setPos(x, y, z)
			own:setPos(x, y, z)
		end
	end
	local x, y, z = own:separateFromWorld()
	self:setPos(x, y, z)
end

-- Sprite matrices are rebuilt when the sprite is drawn, so moving one only stores the position.
local function spriteSetPos(self, x, y, z)
	Entity.setPos(self, x, y, z)
	local t = self.model.translation
	t[1], t[2], t[3] = self.x, self.y, self.z
end

local function install()
	-- every door spawned while a level loads rebuilt the whole level mesh; build once
	local loading, dirty = false, false
	local build, setTexture, loadLevel = World.build, World.setTexture, World.loadLevel
	World.setTexture = function(self, x, z, tx, ty)
		if not loading then return setTexture(self, x, z, tx, ty) end
		Canvas.setPixel(self.textureMap, x, z, { tx / 8, ty / 8, 0 })
		dirty = true
	end
	World.loadLevel = function(self, level)
		loading, dirty = true, false
		local ok, err = pcall(loadLevel, self, level)
		loading = false
		if dirty then build(self) end
		if not ok then error(err, 0) end
	end

	CollisionBox.separateFromWorld = separateFromWorld
	local boxDestroy = CollisionBox.destroy
	local function destroy(self)
		version = version + 1
		return boxDestroy(self)
	end
	CollisionBox.destroy = destroy
	for _, box in pairs(CollisionBox.list) do
		box.separateFromWorld = separateFromWorld
		box.destroy = destroy
	end
	local boxNew = CollisionBox.new
	CollisionBox.new = function(...)
		version = version + 1
		return boxNew(...)
	end
	local boxFilter = CollisionBox.setCollisionFilter
	CollisionBox.setCollisionFilter = function(self, filter)
		version = version + 1
		return boxFilter(self, filter)
	end

	Pawn.collideWithEnvironment = collideWithEnvironment
	Player.collideWithEnvironment = collideWithEnvironment
	for _, e in pairs(Enemy.list) do e.collideWithEnvironment = collideWithEnvironment end

	local model = getmetatable(g3d.newModel({ { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }))
	local lastCanvas, lastFill = {}, {}

	model.draw = function(self, shader)
		shader = shader or self.shader
		love.graphics.setShader(shader)
		shader:send("modelMatrix", self.matrix)
		local canvas = love.graphics.getCanvas() ~= nil
		if lastCanvas[shader] ~= canvas then
			lastCanvas[shader] = canvas
			shader:send("isCanvasEnabled", canvas)
		end
		local f, last = self.fillColor, lastFill[shader]
		if not last then
			last = {}
			lastFill[shader] = last
		end
		if last[1] ~= f[1] or last[2] ~= f[2] or last[3] ~= f[3] or last[4] ~= f[4] then
			last[1], last[2], last[3], last[4] = f[1], f[2], f[3], f[4]
			shader:send("fillColor", f)
		end
		love.graphics.draw(self.mesh)
		love.graphics.setShader()
	end

	-- Sprite.update turns every billboard to the camera each frame; do it only for drawn ones.
	local sprite = Sprite
	local setDirection = sprite.setDirection
	local quiet = function() end
	sprite.setPos = spriteSetPos
	for _, s in pairs(Sprite.list) do
		s.setDirection = quiet
		s.setPos = spriteSetPos
	end

	local spriteNew = sprite.new
	sprite.new = function(...)
		local inst = spriteNew(...)
		inst.setDirection = quiet
		inst.setPos = spriteSetPos
		return inst
	end

	-- the entity loop skips empty updates (398 sounds on level 4) and children whose
	-- parent target and own position did not change since they were last placed
	local empty = { [Sound.update] = true }
	for _, script in ipairs(fileHandler.scriptList) do
		if script.update and debug.getinfo(script.update, "S").short_src:match("Entity%.lua$") then
			script.update = function()
				for _, e in pairs(Entity.list) do
					local update = e.update
					if update and Game.state == "playing" and not empty[update] then
						e:update()
					end
					local p = e.parent
					if p then
						local o = e.parentOffset
						local tx, ty, tz = p.x + o.x, p.y + o.y, p.z + o.z
						if tx ~= e.ga36tx or ty ~= e.ga36ty or tz ~= e.ga36tz
							or e.x ~= e.ga36x or e.y ~= e.ga36y or e.z ~= e.ga36z then
							e:updateToParent()
							e.ga36tx, e.ga36ty, e.ga36tz = tx, ty, tz
							e.ga36x, e.ga36y, e.ga36z = e.x, e.y, e.z
						end
					end
				end
			end
		end
	end

	-- wind pushes only the player and enemies: keep them in a list that is rebuilt when
	-- Entity.list changes (insert grows it, Entity.destroy replaces it)
	local pawns, pawnsOf, pawnsLen = {}, nil, -1
	Wind.pushEntities = function()
		local list = Entity.list
		if list ~= pawnsOf or #list ~= pawnsLen then
			pawns = {}
			for _, e in pairs(list) do
				if e.isPlayer or e.isEnemy then pawns[#pawns + 1] = e end
			end
			pawnsOf, pawnsLen = list, #list
		end
		local map, cap, dt = Wind.map, Wind.forceCap, hdt
		for i = 1, #pawns do
			local e = pawns[i]
			local cr, cg, cb, ca = map:getPixel(e.x, e.z)
			if ca ~= 0 then
				local force = cb * cap
				e:move((cr * 2 - 1) * force * dt, 0, (cg * 2 - 1) * force * dt)
			end
		end
	end

	-- doors, fans, glass, bars, push walls and switches out of sight are not drawn
	local cull = {}
	for _, class in ipairs({ Door, Fan, Glass, Bars, PushWall, Interactable }) do
		cull[class.draw] = true
	end
	local entityScript
	for _, script in ipairs(fileHandler.scriptList) do
		if script.draw and debug.getinfo(script.draw, "S").short_src:match("Entity%.lua$") then
			entityScript = script
		end
	end
	entityScript.draw = function()
		local camX, camZ, fx, fz = camera()
		for _, e in pairs(Entity.list) do
			local draw = e.draw
			if draw then
				if cull[draw] and e.model then
					local t = e.model.translation
					if visible(t[1], t[3], 1, camX, camZ, fx, fz) then draw(e) end
				else
					draw(e)
				end
			end
		end
	end

	local scriptDraw
	for _, script in ipairs(fileHandler.scriptList) do
		if script.draw and debug.getinfo(script.draw, "S").short_src:match("Sprite%.lua$") then
			scriptDraw = script
		end
	end
	scriptDraw.draw = function()
		local camX, camZ, fx, fz = camera()
		local n, drawn = 0, 0
		for _, s in pairs(Sprite.list) do
			if not s.hidden then
				n = n + 1
				local r = 0.5 * math.max(s.scaleX or 1, s.scaleZ or 1)
				if visible(s.x, s.z, r, camX, camZ, fx, fz) then
					drawn = drawn + 1
					setDirection(s)
					s.model:draw()
				end
			end
		end
		stats.sprites, stats.drawn = n, drawn
	end

	local melee = Player.melee
	Player.melee = function(self)
		if self.meleeSpeed == 0 and not Controller:isMeleeing() and self.meleeTimer == self.meleeTimerMax then return end
		return melee(self)
	end
end

return { install = install, stats = stats }
