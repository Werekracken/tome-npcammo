-- What the addon should and shouldn't put in a quiver. Runs in both suites: on an imitation of ToME's
-- code (unit) and on ToME's own (integration). See support/worlds.lua.

local lu = require "vendor.luaunit"

-- LuaUnit's own versions print whole objects when they fail, which takes minutes for a stack of gems.
local function describe(o) return type(o) == "table" and tostring(o.name) or tostring(o) end
local function assertSame(actual, expected, message)
	if actual == expected then return end
	lu.fail((message and message..": " or "").."expected "..describe(expected)..", got "..describe(actual))
end
local function assertNone(actual, message) assertSame(actual, nil, message) end
local function assertSome(actual, message)
	if actual == nil then lu.fail((message and message..": " or "").."expected an object, got nil") end
end
-- A check found nothing, for the given reason. Call as assertFails(reason, actor:check()).
local function assertFails(expected, found, reason)
	assertNone(found)
	lu.assertEquals(describe(reason), expected)
end

--- newWorld: returns a new world from support/worlds.lua.
return function(newWorld)
	local tests = {}

	local function quiver(actor) return actor:getInven("QUIVER")[1] end
	local function carried(actor) return actor:getInven("INVEN") end

	-- Neither check gave the actor anything.
	local function assertGetsNothing(actor, message)
		assertNone(actor:hasAlchemistWeapon(), message)
		assertNone(actor:hasArcheryWeapon(), message)
		assertNone(quiver(actor), message)
	end

	-- Gems

	function tests.test_an_enemy_without_a_gem_gets_a_stack_that_is_not_loot()
		for roll, expected in pairs{[math.min] = 40, [math.max] = 80} do
			local world = newWorld()
			world.rng.range = roll
			local enemy = world.enemy()
			local gem = enemy:hasAlchemistWeapon()
			assertSome(gem)
			assertSame(quiver(enemy), gem)
			lu.assertEquals(gem.type, "alchemist-gem")
			lu.assertEquals(gem:getNumber(), expected)
			lu.assertTrue(gem.no_drop)
		end
	end

	function tests.test_the_gem_tier_follows_the_enemys_level()
		local world = newWorld()
		for level, tier in pairs{[1] = 1, [10] = 1, [11] = 2, [30] = 3, [31] = 4, [50] = 5, [120] = 5} do
			local gem = world.enemy(nil, {level = level}):hasAlchemistWeapon()
			lu.assertEquals(gem and gem.material_level, tier, "level "..level)
		end
	end

	-- Ammunition

	function tests.test_an_enemy_with_a_launcher_gets_ammunition_that_fits_and_is_not_loot()
		for kind, fits in pairs{bow = "bow", sling = "sling", steamgun = "sling"} do
			for _, asked in ipairs{kind, false} do -- talents ask for one kind of launcher, or for any
				local world = newWorld()
				local launcher = world.item("archery_kind", kind)
				local enemy = world.enemy{MAINHAND = launcher}
				local weapon, ammo = enemy:hasArcheryWeapon(asked or nil)
				assertSame(weapon, launcher, kind)
				assertSame(quiver(enemy), ammo, kind)
				lu.assertEquals(ammo.archery_ammo, fits, kind)
				lu.assertTrue(ammo.no_drop, kind)
			end
		end
	end

	function tests.test_every_launcher_slot_counts_and_every_result_is_passed_on()
		local world = newWorld()
		local main, off = world.item("archery_kind", "sling"), world.item("archery_kind", "sling")
		local focus = world.item("archery_kind", "sling")
		local both = world.enemy({MAINHAND = main, OFFHAND = off, PSIONIC_FOCUS = focus},
			{can_offshoot = 1, psi_focus_combat = 1})
		for _, when in ipairs{"when given", "when already there"} do
			local weapon, ammo, offweapon, pf_weapon = both:hasArcheryWeapon()
			assertSame(weapon, main, when)
			assertSame(ammo, quiver(both), when)
			assertSame(offweapon, off, when)
			assertSame(pf_weapon, focus, when)
		end

		assertSame(world.enemy({OFFHAND = off}, {can_offshoot = 1}):hasArcheryWeapon(), off)
		local _, ammo, _, pf_weapon = world.enemy({PSIONIC_FOCUS = focus}, {psi_focus_combat = 1}):hasArcheryWeapon()
		assertSame(pf_weapon, focus)
		lu.assertEquals(ammo.archery_ammo, "sling")
	end

	function tests.test_checks_that_ammunition_would_not_fix_give_nothing_and_do_not_use_up_the_one_try()
		local world = newWorld()
		local enemy = world.enemy({MAINHAND = world.item("archery_kind", "sling")}, {disarmed = 1})
		assertFails("disarmed", enemy:hasArcheryWeapon())
		enemy.disarmed = nil
		assertNone((enemy:hasArcheryWeapon("bow"))) -- another kind of launcher
		assertNone((enemy:hasArcheryWeapon(nil, true))) -- the second weapon set
		assertNone(quiver(enemy))
		assertSome((enemy:hasArcheryWeapon("sling")))

		local unarmed = world.enemy()
		assertFails("no ammo", unarmed:hasArcheryWeapon())
		assertNone(quiver(unarmed))
	end

	-- The one quiver slot

	function tests.test_the_first_talent_to_ask_keeps_the_slot()
		local world = newWorld()
		local bomber = world.enemy{MAINHAND = world.item("archery_kind", "bow")}
		local gem = bomber:hasAlchemistWeapon()
		assertSome(gem)
		assertFails("bad ammo", bomber:hasArcheryWeapon())
		assertSame(quiver(bomber), gem)

		local archer = world.enemy{MAINHAND = world.item("archery_kind", "bow")}
		local _, ammo = archer:hasArcheryWeapon()
		assertSome(ammo)
		assertFails("bad or no ammo", archer:hasAlchemistWeapon())
		assertSame(quiver(archer), ammo)
	end

	function tests.test_ammunition_that_does_not_fit_is_replaced_and_kept_in_the_inventory()
		local world = newWorld()
		local function enemyWithArrows()
			local arrows = world.item("archery_ammo", "bow")
			return world.enemy{MAINHAND = world.item("archery_kind", "sling"), QUIVER = arrows}, arrows
		end

		local slinger, arrows = enemyWithArrows()
		local _, ammo = slinger:hasArcheryWeapon()
		lu.assertEquals(ammo and ammo.archery_ammo, "sling")
		lu.assertEquals(#carried(slinger), 1)
		assertSame(carried(slinger)[1], arrows)
		assertNone(arrows.no_drop) -- its own item, so still loot

		local bomber
		bomber, arrows = enemyWithArrows()
		assertSome(bomber:hasAlchemistWeapon())
		lu.assertEquals(#carried(bomber), 1)
		assertSame(carried(bomber)[1], arrows)
	end

	function tests.test_an_item_that_is_no_ammunition_at_all_is_replaced_too()
		local world = newWorld()
		local junk = world.item("archery_ammo", "bow")
		junk.archery_ammo = nil
		local archer = world.enemy{MAINHAND = world.item("archery_kind", "bow"), QUIVER = junk}
		local _, ammo = archer:hasArcheryWeapon()
		lu.assertEquals(ammo.archery_ammo, "bow")
		assertSame(carried(archer)[1], junk)
	end

	function tests.test_an_enemy_that_already_has_the_right_item_keeps_it()
		local world = newWorld()
		local arrows = world.item("archery_ammo", "bow")
		local archer = world.enemy{MAINHAND = world.item("archery_kind", "bow"), QUIVER = arrows}
		local _, ammo = archer:hasArcheryWeapon()
		assertSame(ammo, arrows)
		assertNone(arrows.no_drop)
		lu.assertEquals(#carried(archer), 0)
	end

	-- Limits

	function tests.test_each_item_is_given_only_once()
		local world = newWorld()
		local enemy = world.enemy{MAINHAND = world.item("archery_kind", "bow")}
		assertSome(enemy:hasAlchemistWeapon())
		table.remove(enemy:getInven("QUIVER"))
		assertNone(enemy:hasAlchemistWeapon())
		assertSome(enemy:hasArcheryWeapon())
		table.remove(enemy:getInven("QUIVER"))
		assertGetsNothing(enemy)
	end

	function tests.test_players_party_members_and_actors_outside_a_level_get_nothing()
		local world = newWorld()
		local function archer(props) return world.enemy({MAINHAND = world.item("archery_kind", "bow")}, props) end
		assertGetsNothing(archer{player = true}, "player")

		local ally = archer()
		world.game.party.members[ally] = {}
		assertGetsNothing(ally, "party member")

		local level = world.game.level
		world.game.level = nil
		local early = archer()
		assertGetsNothing(early, "no level")
		world.game.level = level
		assertSome(early:hasArcheryWeapon(), "once on a level")
	end

	function tests.test_an_enemy_without_a_quiver_slot_is_left_alone()
		local enemy = newWorld().enemy()
		enemy.inven[enemy.INVEN_QUIVER] = nil
		assertNone((enemy:hasAlchemistWeapon()))
	end

	function tests.test_when_no_ammunition_can_be_worn_or_made_nothing_changes()
		local world = newWorld()
		local arrows = world.item("archery_ammo", "bow")
		local weak = world.enemy({MAINHAND = world.item("archery_kind", "sling"), QUIVER = arrows}, {stats = {dex = 1}})
		assertFails("incompatible ammo", weak:hasArcheryWeapon())
		assertSame(quiver(weak), arrows)
		lu.assertEquals(#carried(weak), 0)

		local archer = world.enemy{MAINHAND = world.item("archery_kind", "bow")}
		world.game.zone.object_list = {}
		assertFails("no ammo", archer:hasArcheryWeapon())
	end

	return tests
end
