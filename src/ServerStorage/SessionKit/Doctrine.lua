--[=[
	Doctrine - per-nation tactical dials for AI-driven tanks (AUTO Tactics, slice 1, owner 5 Dec 2026).
	Data only. Every dial comes from the vault notes [[Real Tank Tactics]] and [[AUTO Tactics Proposal]] (section 3.9).
	Flavour strength is MEDIUM (owner, 5 Dec): the dials plus a nation-specific callout line. No nation gets an
	ability another lacks; the dials only tune how often and how long.
	  HaltTime  seconds a tank stops to fire from the halt (Soviet crews "exactly two seconds"; US FM 17-30 halts)
	  Focus     weight of each platoon mate already on a target (T-34 platoons on the leader's target; German
	            platoon leaders' guiding rounds)
	  HaltCall / FocusCall   the callouts (format: tank short name, index / enemy name)
	Later slices use the empty slots (Bound, Smoke, Flank, CloseIn, enemy dials).
	Doctrine.For(u) -> the merged table for that tank's nation and the front's year (cached).
]=]
local ZoneMapOK, ZoneMap = pcall(require, script.Parent.ZoneMap)
local D = {}
local BASE = {
	HaltTime = 2.5, Focus = 1.0,
	HaltCall = "%s #%d: short halt, fire!", FocusCall = "Platoon: all guns on the %s!",
	-- (enemy gunners don't use the penetration check in slice 1; slice 5 = enemy defensive doctrine)
	EnemyPenCheck = false,
	-- slots for later slices
	Bound = nil, Smoke = false, Flank = false, CloseIn = false,
}
local NATION = {
	Germany = { Focus = 1.5, HaltCall = "%s #%d: halt - fire!", FocusCall = "Zug: on the %s - follow my tracer!" },
	USSR = { HaltTime = 2, Focus = 1.2, HaltCall = "%s #%d: short stop, fire!", FocusCall = "Platoon: all on the %s!" },
	USSR_Early = { HaltTime = 2, Focus = 2.0, HaltCall = "%s #%d: short stop, fire!", FocusCall = "Follow the leader: all on the %s!" },
	US = { HaltTime = 3, Focus = 1.0, HaltCall = "%s #%d: short halt, fire!", FocusCall = "Platoon: all guns on the %s!" },
	UK = { HaltTime = 2.5, Focus = 1.0, HaltCall = "%s #%d: driver halt - fire!", FocusCall = "Troop: all guns on the %s!" },
	Japan = { HaltTime = 2.5, Focus = 2.0, HaltCall = "%s #%d: halt, fire!", FocusCall = "Platoon: all on the %s!" },
	France = { HaltTime = 2.5, Focus = 1.0, HaltCall = "%s #%d: halt, fire!", FocusCall = "All guns on the %s!" },
}
local cache = {}
local function year()
	return tonumber(ZoneMapOK and ZoneMap.Def and ZoneMap.Def.Year) or 1943
end
function D.For(u)
	local fac = (u and u.Spec and u.Spec.Faction) or "?"
	local key = fac
	if fac == "USSR" and year() <= 1942 then key = "USSR_Early" end
	local t = cache[key]
	if t then return t end
	t = table.clone(BASE)
	for k, v in NATION[key] or {} do t[k] = v end
	cache[key] = t
	return t
end
-- (a new front loaded in the same server: the year may differ)
function D.Reset() table.clear(cache) end
return D
