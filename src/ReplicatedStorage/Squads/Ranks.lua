--[[
	Ranks - the commander's rank, one promotion per rebirth, on the US Army's WW2 ladder: the enlisted grades,
	the warrant officer, then the commissioned officers up to General of the Army.
	  R.Of(rebirths) -> { Name, Short, Tier }   (0 rebirths = Private)
	  R.SupplyCost(rebirths) -> Supplies to buy the next rebirth without winning the war
]]
local R = {}
R.List = {
	{ "Private", "PVT" }, { "Private First Class", "PFC" }, { "Corporal", "CPL" }, { "Sergeant", "SGT" },
	{ "Staff Sergeant", "S/SGT" }, { "Technical Sergeant", "T/SGT" }, { "Master Sergeant", "M/SGT" }, { "First Sergeant", "1st SGT" },
	{ "Warrant Officer", "WO" },
	{ "Second Lieutenant", "2nd LT" }, { "First Lieutenant", "1st LT" }, { "Captain", "CPT" }, { "Major", "MAJ" },
	{ "Lieutenant Colonel", "LT COL" }, { "Colonel", "COL" },
	{ "Brigadier General", "BRIG GEN" }, { "Major General", "MAJ GEN" }, { "Lieutenant General", "LT GEN" }, { "General", "GEN" },
	{ "General of the Army", "GEN of the ARMY" },
}
-- enlisted / warrant / officer / general (for the badge colour)
local function tier(i) return i <= 8 and "Enlisted" or i == 9 and "Warrant" or i <= 15 and "Officer" or "General" end
function R.Of(rebirths)
	local i = math.clamp((tonumber(rebirths) or 0) + 1, 1, #R.List)
	local e = R.List[i]
	return { Name = e[1], Short = e[2], Tier = tier(i), Index = i }
end
-- the command perks of rank: officers' support comes faster, and from Captain one more MG nest and light AA gun
--   Second Lieutenant (rebirth 9): support cooldowns -10%  ·  Captain (rebirth 11): +1 MG nest, +1 light AA gun
--   Major (rebirth 12): support cooldowns -20%
R.PERKS = {
	{ Index = 3, Text = "+50 War Bonds (once)" },
	{ Index = 5, Text = "Mastery XP +10%  ·  Veteran missions" },
	{ Index = 7, Text = "+25 War Bonds  ·  +1,000 starting Supplies" },
	{ Index = 8, Text = "+25 War Bonds  ·  Mastery XP +5% more" },
	{ Index = 9, Text = "+25 War Bonds" },
	{ Index = 10, Text = "Support cooldowns -10%" },
	{ Index = 12, Text = "+1 MG nest and +1 light AA gun" },
	{ Index = 13, Text = "Support cooldowns -20%" },
}
-- the rank rewards before the officer perks: Corporal (rebirth 2) a one-off 50 War Bonds; from Staff Sergeant
-- (rebirth 4) every tank earns mastery XP 10% faster
-- (by rebirth count) one-off War Bonds on top of the 10 every rebirth gives, and extra starting Supplies
R.BONUS_BONDS = { [2] = 50, [6] = 25, [7] = 25, [8] = 25 }
R.START_SUPPLIES = { [6] = 1000 }
R.SUPPLY_BONUS = 0.05       -- +5% Supplies from everything, per rebirth (Profiles.REBIRTH_BONUS)
R.VETERAN_REBIRTHS = 4       -- the Veteran missions (War Bonds) open at Staff Sergeant
function R.MasteryMul(rebirths)
	local n = tonumber(rebirths) or 0
	return 1 + (n >= 4 and 0.10 or 0) + (n >= 7 and 0.05 or 0)
end
function R.CooldownMul(rebirths)
	local i = R.Of(rebirths).Index
	return i >= 13 and 0.8 or i >= 10 and 0.9 or 1
end
R.EXTRA_SLOT = { MGNest = true, AAGun = true }
-- (but never more than these, however big the party)
R.PARTY_MAX = { MGNest = 7, ATGun = 5, AAGun = 4, DigIn = 16 }   -- (DigIn: 8 per commander, 16 for a party - 14 Dec 2026)
-- partySize (co-op, player attribute PartySize): a party's defences go further - double for two
-- commanders, double and one more for three
function R.MaxFor(def, rebirths, partySize)
	if not def or not def.Max then return def and def.Max end
	local n = def.Max + ((R.EXTRA_SLOT[def.Id] and R.Of(rebirths).Index >= 12) and 1 or 0)
	partySize = tonumber(partySize) or 1
	if def.Tab == "Defensive" and partySize >= 2 then
		n = n * 2 + (partySize >= 3 and 1 or 0)
		if R.PARTY_MAX[def.Id] then n = math.min(n, R.PARTY_MAX[def.Id]) end
	end
	return n
end
R.COST_BASE = 25000
R.COST_STEP = 5000
function R.SupplyCost(rebirths)
	return R.COST_BASE + R.COST_STEP * (tonumber(rebirths) or 0)
end
R.TierColor = { Enlisted = Color3.fromRGB(200, 180, 120), Warrant = Color3.fromRGB(190, 200, 210), Officer = Color3.fromRGB(230, 200, 90), General = Color3.fromRGB(255, 225, 120) }
-- the insignia, drawn as images: two 1024 sheets of 3 x 4 cells of 340 px (ranks 1-12, then 13-20)
R.Sheets = { "rbxassetid://71776987653807", "rbxassetid://103664545576003" }
function R.Image(index)
	local i = math.clamp(index, 1, #R.List) - 1
	local sheet = i < 12 and 1 or 2
	local j = i % 12
	return R.Sheets[sheet], Vector2.new((j % 3) * 340, math.floor(j / 3) * 340), Vector2.new(340, 340)
end
return R
