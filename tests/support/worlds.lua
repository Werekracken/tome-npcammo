-- A small world with enemies, a zone that makes objects, and the addon loaded, in two versions:
--   simple()         a short imitation of the ToME functions the addon wraps and calls, for the
--                    unit tests
--   real(gamecode)   ToME's own functions, gems, ammunition and launchers, for the integration tests
-- Both run the same scenarios (cases/quiver_behavior.lua), so the imitation can't drift from the game
-- without a test failing.

local engine = require "support.engine"

local M = {}

local GEM_FILE = "/data/general/objects/gem.lua"
local slots = {"INVEN", "MAINHAND", "OFFHAND", "PSIONIC_FOCUS", "QUIVER"}

local function noop() end

local function define(class, functions)
	for name, f in pairs(functions) do class[name] = f end
end

local function newActorClass()
	local class = {inven_def = {}}
	class.__index = class
	for id, name in ipairs(slots) do
		class["INVEN_"..name] = id
		class.inven_def[id] = {id = id, name = name, short_name = name, is_worn = name ~= "INVEN"}
	end
	function class:attr(name) return self[name] end
	function class:getStat(name) return self.stats[name] end
	return class
end

local function newObjectClass()
	local class = {}
	class.__index = class
	-- Like ToME's clone, copies the whole stack. Cloning a growing stack doubles it every time, so there's
	-- a limit to make that mistake fail instead of using up all memory.
	local clones = 0
	function class:clone()
		clones = clones + 1
		assert(clones < 10000, "far too many clones: is a whole stack being cloned?")
		local copy = setmetatable({}, class)
		for k, v in pairs(self) do copy[k] = v end
		if self.stacked then
			copy.stacked = {}
			for i, o in ipairs(self.stacked) do copy.stacked[i] = o:clone() end
		end
		return copy
	end
	return class
end

--- Make a world from its classes and game.
-- items: the game's objects, each found by its define_as or name.
local function newWorld(Actor, Object, game, rng, items)
	local world = {game = game, rng = rng, items = items}
	Actor = engine.superloadActor(Actor, {
		game = game, rng = rng, require = engine.requirer{["mod.class.Object"] = Object},
	})

	--- A new object with the given ammunition or launcher kind, straight from the item list.
	function world.item(field, kind)
		for _, e in ipairs(items) do
			if e[field] == kind and e.level_range then return e:clone() end
		end
		error("no item with "..field.." = "..kind)
	end

	--- An enemy that can use everything. worn: objects by slot name.
	function world.enemy(worn, props)
		local actor = setmetatable(props or {}, Actor)
		actor.name, actor.level = "enemy", actor.level or 1
		actor.stats = actor.stats or {dex = 100}
		actor.inven = {}
		for id, name in ipairs(slots) do
			actor.inven[id] = {id = id, name = name, worn = name ~= "INVEN", max = name == "INVEN" and 1000 or 1}
			actor.inven[id][1] = worn and worn[name]
		end
		return actor
	end

	return world
end

-- rng that always rolls the highest number and the first entry. A test can replace either.
local function newRng()
	return {
		range = function(_, max) return max end,
		table = function(t) return t[1] end,
	}
end

function M.simple()
	local Actor, Object, rng = newActorClass(), newObjectClass(), newRng()
	local gems, items = {}, {}

	for tier = 1, 5 do
		local function gem(props)
			props.material_level, props.slot = tier, "QUIVER"
			gems[#gems+1] = setmetatable(props, Object)
			gems[props.define_as] = props
		end
		gem{type = "gem", define_as = "GEM_"..tier, name = "gem"}
		gem{type = "alchemist-gem", define_as = "ALCHEMIST_GEM_"..tier, name = "alchemist gem", alchemist_power = tier}
	end
	for _, item in ipairs{
		{type = "weapon", name = "bow", archery_kind = "bow", archery = "bow"},
		{type = "weapon", name = "sling", archery_kind = "sling", archery = "sling"},
		{type = "weapon", name = "steamgun", archery_kind = "steamgun", archery = "sling"},
		{type = "ammo", name = "arrows", archery_ammo = "bow", slot = "QUIVER"},
		{type = "ammo", name = "shots", archery_ammo = "sling", slot = "QUIVER"},
	} do
		item.combat, item.level_range, item.require = {}, {1, 10}, {stat = {dex = 11}}
		items[#items+1] = setmetatable(item, Object)
	end

	function Object:loadList(file) return file == GEM_FILE and gems or {} end -- luacheck: ignore 212
	function Object:getNumber() return 1 + #(self.stacked or {}) end
	function Object:stack(o)
		self.stacked = self.stacked or {}
		table.insert(self.stacked, o)
	end

	local game = {level = {}, party = {members = {}}, zone = {object_list = items}}
	function game.party:hasMember(actor) return self.members[actor] end
	function game.zone:makeEntityByName(_, list, name) -- luacheck: ignore 212
		return list == "mod.class.Object:"..GEM_FILE and gems[name] and gems[name]:clone() or nil
	end
	function game.zone:makeEntity(_, _, filter)
		for _, e in ipairs(self.object_list) do
			if e.type == filter.type and filter.special(e) then return e:clone() end
		end
	end

	function Actor:getInven(name) return self.inven[type(name) == "string" and self["INVEN_"..name] or name] end
	function Actor:addObject(inven, o) table.insert(self:getInven(inven), o) end
	function Actor:wearObject(o, replace)
		local inven = self:getInven(o.slot)
		if o.require and self.stats.dex < o.require.stat.dex then return false end
		if inven[1] and not replace then return false end
		local old = table.remove(inven, 1)
		table.insert(inven, o)
		return old or true
	end

	function Actor:hasAlchemistWeapon()
		local ammo = (self:getInven("QUIVER") or {})[1]
		if not ammo or not ammo.alchemist_power then return nil, "bad or no ammo" end
		return ammo
	end
	function Actor:hasArcheryWeapon(kind, quickset)
		if self.disarmed then return nil, "disarmed" end
		local ammo = not quickset and (self:getInven("QUIVER") or {})[1]
		if not ammo then return nil, "no ammo" end
		if not ammo.archery_ammo then return nil, "bad ammo" end
		local err = "no shooter"
		local function launcher(slot)
			local o = self:getInven(slot)[1]
			if not o or not o.archery_kind then return end
			if kind and o.archery_kind ~= kind then err = "incompatible missile launcher" return end
			if o.archery ~= ammo.archery_ammo then err = "incompatible ammo" return end
			return o
		end
		local main = launcher("MAINHAND")
		local off = self.can_offshoot and launcher("OFFHAND")
		local focus = self.psi_focus_combat and launcher("PSIONIC_FOCUS")
		if not main then main, off = off, nil end
		if not main and not focus then return nil, err end
		return main, ammo, off, focus
	end

	return newWorld(Actor, Object, game, rng, items)
end

-- Run one of ToME's object files and return its objects, without what resolvers would add.
local function loadObjects(text, Object)
	local list = {}
	local anything = setmetatable({}, {__index = function() return {} end})
	local env = engine.env{
		class = {triggerHook = noop}, colors = anything, load = noop, loadIfNot = noop,
		resolvers = setmetatable({}, {__index = function() return function() end end}),
		require = function() -- the files use ActorStats and ActorTalents only for the ids in them
			return setmetatable({}, {__index = function(_, id) return id end})
		end,
		newEntity = function(def)
			local e = setmetatable({}, Object)
			for k, v in pairs(list[def.base] or {}) do if k ~= "define_as" then e[k] = v end end
			for k, v in pairs(def) do e[k] = v end
			list[#list+1] = e
			if def.define_as then list[def.define_as] = e end
		end,
	}
	setfenv(assert(loadstring(text)), env)()
	return list
end

--- gamecode is support/gamecode.lua.
function M.real(gamecode)
	local Actor, Object, rng = newActorClass(), newObjectClass(), newRng()

	local gems, items = loadObjects(gamecode.tome("data/general/objects/gem.lua"), Object), {}
	for _, text in ipairs{
		gamecode.tome("data/general/objects/bows.lua"), gamecode.tome("data/general/objects/slings.lua"),
		gamecode.dlc("orcs", "tome-orcs/data/general/objects/steamgun.lua"),
	} do
		for _, e in ipairs(loadObjects(text, Object)) do items[#items+1] = e end
	end
	function Object:loadList(file) return file == GEM_FILE and gems or {} end -- luacheck: ignore 212

	local game = {
		level = {level = 1}, party = {members = {}}, uniques = {},
		zone = {base_level = 1, object_list = items},
		logSeen = noop, hasEntity = function() return true end,
	}
	local env = engine.env{
		game = game, rng = rng, resolvers = {},
		require = engine.requirer{["mod.class.Object"] = Object, ["engine.interface.ActorInventory"] = Actor},
	}

	-- Messages and side effects that have nothing to do with what ends up in the quiver.
	for _, name in ipairs{"onAddObject", "onRemoveObject", "onTakeoff", "onWear"} do Actor[name] = noop end
	function Object:getName() return self.name end
	-- Zone's own versions pick egos and weigh rarity by level. The addon's filter still decides what
	-- can be picked.
	function game.zone:finishEntity(_, _, e) return e:clone() end -- luacheck: ignore 212
	function game.zone:computeRarities(_, list, _, filter) -- luacheck: ignore 212
		local r = {total = 0}
		for _, e in ipairs(list) do
			if e.rarity and e.level_range and filter(e) then
				r.total = r.total + 1
				r[#r+1] = {e = e, genprob = r.total}
			end
		end
		return r
	end

	define(Actor, gamecode.functions(gamecode.engine("engine/interface/ActorInventory.lua"), {
		"addObject", "canWearObject", "getInven", "getObjectOffslot", "invenStackLimit", "removeObject",
		"slotForbidCheck", "takeoffObject", "wearObject",
	}, env))
	define(Actor, gamecode.functions(gamecode.tome("mod/class/interface/Combat.lua"), {"hasAlchemistWeapon"}, env))
	define(Actor, gamecode.functions(gamecode.tome("mod/class/interface/Archery.lua"), {"hasArcheryWeapon"}, env))
	for _, class in ipairs{Actor, Object} do
		define(class, gamecode.functions(gamecode.engine("engine/Entity.lua"), {"check"}, env))
	end
	define(Object, gamecode.functions(gamecode.engine("engine/Object.lua"), {
		"canStack", "getNumber", "stack", "stackable", "unstack", "wornInven",
	}, env))
	define(game.zone, gamecode.functions(gamecode.engine("engine/Zone.lua"), {
		"checkFilter", "makeEntity", "makeEntityByName", "pickEntity",
	}, env))
	define(game.party, gamecode.functions(gamecode.tome("mod/class/Party.lua"), {"hasMember"}, env))

	return newWorld(Actor, Object, game, rng, items)
end

return M
