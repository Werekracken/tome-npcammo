-- Runs the tests: luajit tests/run.lua [unit|integration] [LuaUnit options]
-- With no suite named, runs both. Run it from the repo root. See TESTING.md.

package.path = "./tests/?.lua;"..package.path
local lu = require "vendor.luaunit"
local gamecode = require "support.gamecode"
local worlds = require "support.worlds"

local function realWorld()
	gamecode.need("orcs")
	return worlds.real(gamecode)
end

-- quiver_behavior runs in both suites: on an imitation of ToME's code, and on ToME's own.
local quiver_behavior = require "cases.quiver_behavior"
local suites = {
	unit = {quiver_behavior = quiver_behavior(worlds.simple)},
	integration = {
		quiver_behavior = quiver_behavior(realWorld),
		game_assumptions = require "cases.game_assumptions",
	},
}

-- LuaUnit reads its own options from arg, so take the suite name out of it.
local names = {"unit", "integration"}
if suites[arg[1]] then names = {table.remove(arg, 1)} end

for _, suite in ipairs(names) do
	for name, tests in pairs(suites[suite]) do
		_G["Test_"..suite.."_"..name] = tests -- LuaUnit finds tests as globals named Test...
	end
end

os.exit(lu.LuaUnit.run())
