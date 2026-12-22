-- What the addon takes for granted about ToME and quiver_behavior.lua doesn't cover. Runs in the
-- integration suite only, and fails where the game isn't installed. Run it after every ToME update.

local lu = require "vendor.luaunit"
local gamecode = require "support.gamecode"

local tests = {}

function tests.test_the_checks_the_addon_wraps_take_the_same_arguments()
	gamecode.need()
	local _, params = gamecode.source(gamecode.tome("mod/class/interface/Combat.lua"), "hasAlchemistWeapon")
	lu.assertEquals(params, "")
	local archery = gamecode.tome("mod/class/interface/Archery.lua")
	_, params = gamecode.source(archery, "hasArcheryWeapon")
	lu.assertEquals(params, "type, quickset")
	-- The addon leaves the second weapon set alone, which it tells by the quickset argument.
	gamecode.assertHas(gamecode.source(archery, "hasArcheryWeaponQS"), "self:hasArcheryWeapon(type, true)", "hasArcheryWeaponQS")
end

function tests.test_actor_still_gets_the_checks_from_the_classes_it_inherits()
	gamecode.need()
	local actor = gamecode.tome("mod/class/Actor.lua")
	local parents = assert(actor:match("class%.inherit(%b())"), "Actor.lua no longer uses class.inherit")
	gamecode.assertHas(parents, "mod.class.interface.Combat", "Actor.lua's class.inherit")
	gamecode.assertHas(parents, "mod.class.interface.Archery", "Actor.lua's class.inherit")
end

function tests.test_the_inventory_slots_the_addon_names_exist()
	gamecode.need()
	local load = gamecode.tome("mod/load.lua")
	for _, slot in ipairs{"MAINHAND", "OFFHAND", "PSIONIC_FOCUS", "QUIVER"} do
		gamecode.assertHas(load, 'defineInventory("'..slot..'"', "load.lua")
	end
end

function tests.test_dying_enemies_still_keep_no_drop_items()
	gamecode.need()
	gamecode.assertHas(gamecode.source(gamecode.tome("mod/class/Actor.lua"), "die"), "if not o.no_drop then", "die in Actor.lua")
end

return tests
