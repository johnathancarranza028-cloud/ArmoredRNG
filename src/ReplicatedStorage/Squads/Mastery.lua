--[[
	Mastery — every tank has its own upgrade tree.
	  XP: a tank earns XP for what it does (vehicles it knocks out, points captured while it's in the field) and
	      +DUPE_XP for each extra copy that comes out of a crate. XP sets its MASTERY level (0..5).
	  Upgrades: four per tank, three tiers each, bought with Supplies. Tier n needs mastery level TierLevel[n].
	      Prices scale with the tank's rarity, so a Legendary's tree costs far more than a Common's.
	Profiles keeps d.Mastery[tankId] = { XP = n, U = { Ammo = tier, ... } }.
	Rebirths keep the mastery of the tanks you keep.
]]
local M = {}
M.Levels = { 150, 450, 900, 1600, 2600 }           -- XP needed for mastery level 1..5
M.TierLevel = { 1, 3, 5 }                           -- mastery level needed for tier 1 / 2 / 3
M.DUPE_XP = 120
M.KillXP = { Light = 30, Medium = 45, Heavy = 75, SPG = 45, TD = 50, AT = 35, Artillery = 40, Truck = 15 }
M.CAPTURE_XP = 20
M.List = {
	-- (Pct / Stat / Sign: shown as the running total in the MASTERY tab, e.g. "+10% penetration")
	{ Id = "Ammo", Name = "Improved Ammunition", Per = "+5% penetration", Base = { 300, 700, 1400 }, Pct = 5, Sign = "+", Stat = "penetration", Icon = "●" },
	{ Id = "Engine", Name = "Engine Tuning", Per = "+6% top speed", Base = { 250, 600, 1200 }, Pct = 6, Sign = "+", Stat = "top speed", Icon = "▲" },
	{ Id = "Armour", Name = "Hull Reinforcement", Per = "+6% health", Base = { 300, 700, 1400 }, Pct = 6, Sign = "+", Stat = "health", Icon = "◆" },
	{ Id = "Crew", Name = "Veteran Crew", Per = "-5% reload time", Base = { 300, 700, 1400 }, Pct = 5, Sign = "-", Stat = "reload time", Icon = "★" },
}
M.ById = {}
for _, u in M.List do M.ById[u.Id] = u end
M.RarityMul = { Issue = 0.8, Common = 1, Uncommon = 1.2, Rare = 1.5, Epic = 1.9, Legendary = 2.4, Mythic = 3, Unique = 3.5, Exotic = 4 }

function M.Level(xp)
	local l = 0
	for k, need in M.Levels do if (xp or 0) >= need then l = k end end
	return l
end
-- XP needed for the next level (nil at max)
function M.NextXP(xp) local l = M.Level(xp); return M.Levels[l + 1] end
function M.Cost(uid, tier, rarity)
	local u = M.ById[uid]; if not u or not u.Base[tier] then return nil end
	return math.floor(u.Base[tier] * (M.RarityMul[rarity] or 1) / 10 + 0.5) * 10
end
-- can tier `tier` of upgrade uid be bought now? -> ok, reason
function M.CanBuy(entry, uid, tier)
	entry = entry or {}
	local have = (entry.U and entry.U[uid]) or 0
	if tier ~= have + 1 then return false, have >= 3 and "Maxed" or "Buy the tier before" end
	if M.Level(entry.XP) < M.TierLevel[tier] then return false, "Needs mastery " .. M.TierLevel[tier] end
	return true
end
-- unit fields from this tank's tree (call after the platoon-wide upgrades have been applied)
function M.Apply(u, entry)
	local U = (entry and entry.U) or {}
	local function T(id) return U[id] or 0 end
	u.PenMul = 1 + 0.05 * T("Ammo")
	if T("Engine") > 0 then u.MaxSpeed = (u.MaxSpeed or 13) * (1 + 0.06 * T("Engine")) end
	if T("Armour") > 0 then u.MaxHealth = math.floor((u.MaxHealth or 100) * (1 + 0.06 * T("Armour")) + 0.5) end
	if T("Crew") > 0 then u.ReloadMul = (u.ReloadMul or 1) * (1 - 0.05 * T("Crew")) end
end
return M
