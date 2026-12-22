-- The few pieces of ToME that the addon's files need in order to load outside the game.
-- Keep it small: if a stub needs ToME's own rules to be useful, test against the real game code
-- instead (see gamecode.lua). A short imitation of those rules is fine when the same tests also run on
-- ToME's own code (see worlds.lua).

local M = {}

-- ToME adds these to Lua's own libraries. The real tformat also translates.
string.tformat = string.format -- luacheck: ignore 122 142 143
function table.get(t, ...) -- luacheck: ignore 122 142 143
	for _, key in ipairs{...} do
		if type(t) ~= "table" then return t end
		t = t[key]
	end
	return t
end

local util = {}
function util.bound(i, min, max) return math.min(math.max(i, min), max) end
function util.getval(value, ...)
	if type(value) == "function" then return value(...) end
	return value
end

--- An environment for addon and game files. Using a global that is neither standard Lua nor in
-- stubs is an error, so a missing stub fails loudly instead of acting as nil.
function M.env(stubs)
	stubs._t = stubs._t or function(s) return s end
	stubs.util = stubs.util or util
	stubs.print = function() end -- ToME and the addon print to the game's log
	return setmetatable(stubs, {__index = function(_, name)
		local value = _G[name]
		if value == nil then error("the tests have no stub for the global '"..tostring(name).."'", 2) end
		return value
	end})
end

--- Run one of the addon's files in env.
function M.load(path, env, ...)
	return setfenv(assert(loadfile(path)), env)(...)
end

--- A stand-in for require that only knows the given modules.
function M.requirer(modules)
	return function(name)
		return modules[name] or error("module '"..name.."' not found (no stub)", 2)
	end
end

--- Superload the addon's Actor.lua over the class base, as ToME does if init.lua asks for it.
function M.superloadActor(base, stubs)
	local init = {}
	setfenv(assert(loadfile("init.lua")), init)()
	assert(init.superload, "init.lua doesn't turn on superload, so the addon does nothing")
	stubs.loadPrevious = function() return base end
	return M.load("superload/mod/class/Actor.lua", M.env(stubs))
end

return M
