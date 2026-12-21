-- Renders the 3D view at the panel's size instead of 1920x1080 and drops the
-- fullscreen toggle, which kmsdrm does not need.

local function install()
	local w, h = love.graphics.getDimensions()

	Screen.setResolutionScale = function(self, scale)
		self.width = math.floor(w * scale + 0.5)
		self.height = math.floor(h * scale + 0.5)
		self.canvas = love.graphics.newCanvas(self.width, self.height)
	end
	Screen:setResolutionScale(1)

	g3d.camera.aspectRatio = w / h
	g3d.camera.updateProjectionMatrix()

	for key, e in pairs(menu_settings.elements) do
		if e.label == "Fullscreen" then menu_settings.elements[key] = nil end
	end
	Controller.toggleFullscreen = function() end
end

return { install = install }
