-- Enemy Ammo
-- Wraps the game's two quiver checks. When an NPC's talent asks for an
-- alchemist gem or for ammunition and the NPC has none, the NPC gets a
-- fitting item once and the check runs again. Any talent that uses these
-- checks is covered, whatever game, DLC or addon it comes from.
-- Random elites and bosses can get such talents without the item.

local _M = loadPrevious(...)

local Object = require "mod.class.Object"

local GEM_FILE = "/data/general/objects/gem.lua"
local LAUNCHER_SLOTS = {"MAINHAND", "OFFHAND", "PSIONIC_FOCUS"}

-- Only NPCs outside the player's party, while a level is loaded.
local function canSupply(self)
	return not self.player and game.zone and game.level and game.party
		and not game.party:hasMember(self) and self:getInven("QUIVER")
end

local function quiverItem(self)
	return table.get(self:getInven("QUIVER"), 1)
end

-- Ammunition kinds ("bow" or "sling") the NPC's equipped launchers shoot.
-- With launcher_kind, only launchers of that kind ("bow", "sling", "steamgun").
local function launcherAmmoKinds(self, launcher_kind)
	local kinds = {}
	for _, slot in ipairs(LAUNCHER_SLOTS) do
		local o = table.get(self:getInven(slot), 1)
		if o and o.archery_kind and o.archery and (not launcher_kind or o.archery_kind == launcher_kind) then
			kinds[#kinds+1] = o.archery
		end
	end
	return kinds
end

local function fitsLauncher(self, o)
	if not (o and o.archery_ammo) then return false end
	for _, kind in ipairs(launcherAmmoKinds(self)) do
		if kind == o.archery_ammo then return true end
	end
	return false
end

-- Alchemist gem define names, by tier, read once from the game's gem list.
local gems_by_tier
local function gemNames(tier)
	if not gems_by_tier then
		gems_by_tier = {}
		for _, e in ipairs(Object:loadList(GEM_FILE)) do
			if e.type == "alchemist-gem" and e.define_as and e.material_level then
				local l = gems_by_tier[e.material_level] or {}
				l[#l+1] = e.define_as
				gems_by_tier[e.material_level] = l
			end
		end
	end
	return gems_by_tier[tier] or gems_by_tier[1] or {}
end

-- A stack of alchemist gems matched to the NPC's level, like the ones
-- Create Alchemist Gems makes. Loaded from the gem file directly, so it
-- works in zones whose object list has no gems.
local function makeGemStack(self)
	local tier = util.bound(math.ceil((self.level or 1) / 10), 1, 5)
	local name = rng.table(gemNames(tier))
	if not name then return end
	local gem = game.zone:makeEntityByName(game.level, "mod.class.Object:"..GEM_FILE, name)
	if not gem then return end
	-- Clone before stacking: a clone of a stack would copy the whole stack.
	local extra = {}
	for i = 1, rng.range(40, 80) - 1 do extra[i] = gem:clone() end
	for _, g in ipairs(extra) do gem:stack(g) end
	return gem
end

local function makeAmmo(self, kind)
	return game.zone:makeEntity(game.level, "object", {
		type = "ammo", ego_chance = -1000,
		special = function(e) return e.archery_ammo == kind end,
	}, self.level, true)
end

-- Puts o in the quiver. Whatever it replaces goes to the main inventory.
local function wearInQuiver(self, o)
	o.no_drop = true -- not loot: the NPC was meant to have it already
	local ok = self:wearObject(o, true, false)
	if not ok then return false end
	if type(ok) == "table" then self:addObject(self.INVEN_INVEN, ok) end
	print("[Enemy Ammo] gave", o.name, "to", self.name, self.uid)
	return true
end

-- The quiver has one slot. A gem replaces anything but ammunition that fits
-- an equipped launcher; ammunition replaces anything but an alchemist gem.
-- So the first talent to ask keeps the slot, and the two never swap back
-- and forth.

local base_hasAlchemistWeapon = _M.hasAlchemistWeapon
function _M:hasAlchemistWeapon(...)
	local ammo, err = base_hasAlchemistWeapon(self, ...)
	if ammo or self.npcammo_gem_tried or not canSupply(self) then return ammo, err end
	self.npcammo_gem_tried = true -- set first: also guards against re-entry

	if fitsLauncher(self, quiverItem(self)) then return ammo, err end
	local gem = makeGemStack(self)
	if not (gem and wearInQuiver(self, gem)) then return ammo, err end
	return base_hasAlchemistWeapon(self, ...)
end

local base_hasArcheryWeapon = _M.hasArcheryWeapon
function _M:hasArcheryWeapon(launcher_kind, quickset, ...)
	local weapon, ammo, offweapon, pf_weapon = base_hasArcheryWeapon(self, launcher_kind, quickset, ...)
	if weapon or quickset or self.npcammo_ammo_tried or not canSupply(self) then
		return weapon, ammo, offweapon, pf_weapon
	end
	-- On failure the second value is the reason; only ammunition problems
	-- are fixed here, not "disarmed" or "no shooter".
	local err = ammo
	if err ~= "no ammo" and err ~= "bad ammo" and err ~= "incompatible ammo" then
		return weapon, ammo, offweapon, pf_weapon
	end
	local kind = launcherAmmoKinds(self, launcher_kind)[1]
	if not kind then return weapon, ammo, offweapon, pf_weapon end
	self.npcammo_ammo_tried = true -- set first: also guards against re-entry

	local current = quiverItem(self)
	if current and (current.alchemist_power or fitsLauncher(self, current)) then
		return weapon, ammo, offweapon, pf_weapon
	end
	local new_ammo = makeAmmo(self, kind)
	if not (new_ammo and wearInQuiver(self, new_ammo)) then
		return weapon, ammo, offweapon, pf_weapon
	end
	return base_hasArcheryWeapon(self, launcher_kind, quickset, ...)
end

return _M
