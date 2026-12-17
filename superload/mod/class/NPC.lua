-- Enemy Ammo
-- On an NPC's first turn, gives it the quiver item its talents need:
-- alchemist gems for bomb talents, and ammunition that fits its missile
-- launcher. Random elites and bosses can get these talents without the item.

local _M = loadPrevious(...)

local Object = require "mod.class.Object"

local GEM_FILE = "/data/general/objects/gem.lua"

-- Talents that check hasAlchemistWeapon() and fail without an alchemist gem
-- in the first quiver slot.
local GEM_TALENTS = {
	"T_THROW_BOMB", "T_SHOCKWAVE_BOMB", "T_THUNDERCLAP", "T_GEM_PORTAL", "T_REFIT_GOLEM",
}

-- Talent trees whose talents fire the launcher; used only to choose between
-- a gem and ammunition when an NPC has both kinds of talent.
local ARCHERY_TREES = {
	"^technique/archery%-", "^technique/marksmanship$", "^technique/munitions$",
	"^technique/sniper$", "^steamtech/gunner%-training$", "^steamtech/gunslinging$",
	"^steamtech/bullets%-mastery$", "^steamtech/artillery$",
}

local function countGemTalents(self)
	local nb = 0
	for _, tid in ipairs(GEM_TALENTS) do
		if self.talents_def[tid] and self:knowTalent(tid) then nb = nb + 1 end
	end
	return nb
end

local function countArcheryTalents(self)
	local nb = 0
	for tid, _ in pairs(self.talents) do
		local t = self.talents_def[tid]
		local tt = t and t.type and t.type[1]
		if tt then
			for _, pattern in ipairs(ARCHERY_TREES) do
				if tt:find(pattern) then nb = nb + 1 break end
			end
		end
	end
	return nb
end

-- Ammunition kind ("bow" or "sling") the NPC's equipped launcher shoots, if any.
local function launcherAmmoKind(self)
	for _, slot in ipairs{"MAINHAND", "OFFHAND"} do
		local o = table.get(self:getInven(slot), 1)
		if o and o.archery_kind and o.archery then return o.archery end
	end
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
	return true
end

function _M:npcAmmoCheck()
	if not self:getInven("QUIVER") or game.party:hasMember(self) then return end

	local nb_gem = countGemTalents(self)
	local kind = launcherAmmoKind(self)
	local quiver = table.get(self:getInven("QUIVER"), 1)
	local has_gem = quiver and quiver.alchemist_power
	local has_ammo = kind and quiver and quiver.archery_ammo == kind

	-- One quiver slot: when an NPC has a launcher and bomb talents, it keeps
	-- whatever serves more of its talents.
	local want_gem = nb_gem > 0 and not (kind and countArcheryTalents(self) > nb_gem)

	if want_gem then
		if has_gem then return end
		local gem = makeGemStack(self)
		if gem and wearInQuiver(self, gem) then
			print("[Enemy Ammo] gave", gem.name, "to", self.name, self.uid)
		end
	elseif kind then
		if has_ammo then return end
		local ammo = makeAmmo(self, kind)
		if ammo and wearInQuiver(self, ammo) then
			print("[Enemy Ammo] gave", ammo.name, "to", self.name, self.uid)
		end
	end
end

local base_act = _M.act
function _M:act(...)
	if not self.npc_ammo_checked then
		self.npc_ammo_checked = true
		self:npcAmmoCheck()
	end
	return base_act(self, ...)
end

return _M
