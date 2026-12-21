-- Keeps the settings sliders between runs.

local FILE = "ga36-settings.txt"

local function install()
	local saved = {}
	for line in (love.filesystem.read(FILE) or ""):gmatch("[^\n]+") do
		local label, value = line:match("^(.-)=([%d%.]+)$")
		if label then saved[label] = tonumber(value) end
	end

	local sliders = {}
	for _, e in pairs(menu_settings.elements) do
		for _, s in ipairs(MenuSlider.list) do
			if s == e then sliders[#sliders + 1] = s end
		end
	end

	local function write()
		local out = {}
		for _, s in ipairs(sliders) do out[#out + 1] = s.label .. "=" .. s.value end
		love.filesystem.write(FILE, table.concat(out, "\n") .. "\n")
	end

	for _, s in ipairs(sliders) do
		local apply = s.func
		if saved[s.label] then
			s.value = math.max(0, math.min(1, saved[s.label]))
			apply(s.value)
		end
		local last = s.value
		s.func = function(value)
			apply(value)
			if value ~= last then
				last = value
				write()
			end
		end
	end
end

return { install = install }
