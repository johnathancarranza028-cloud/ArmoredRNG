--[[
	InfantryRoles (session) - the SMG leader, both sides, and the leaderless rule (Coder, 15 Dec 2026; spec: vault
	"Infantry Roles and Trenches" §1, owner-approved 14 Dec). Numbers live in Squads.InfantryKit. Events and
	EnemyServer only call in here (short hooks), so neither grows.

	OUR SIDE (Events): every infantry group's man 1 is the SMG leader (RoleAt). He fires bursts at enemy soldiers
	within 25 studs only (Burst); riflemen fire as before, a semi-automatic rifle (M1 Garand) faster (Every). Each
	shot sets ShotT on the man (and Burst = rounds, for the client's per-round kick); the look is one Fx "Burst"
	(InfantryFX draws each round's flash, streak and report) - one message a burst, not one a round.
	LEADERLESS: the SMG leader killed -> his group for 20 s: fire x0.75, each pop-up from cover 0.5 s later, and the
	feed says "Squad leader down - Nth group". Enemy: an SMG man killed -> every enemy man in his zone, the same.
	THE ENEMY (EnemyServer): EnemyRole turns a share of riflemen into SMG men (InfantryKit.SMGRatio, by nation and
	year; only where the army's "SMG" template really carries one). Against tanks they do what a rifleman does,
	the shot drawn as a burst; against our men they count 2.0 in the incoming-fire roll within 25 studs (Threat).
API (server)
	R.Init(say)                          once per session (Events)
	R.RoleAt(k, n)                       "SMG" for a group's leader slot(s), else nil
	R.Template(T, nation, role, year)    the template to clone for a role (SMG -> SMG / SMG_Late)
	R.Equip(f)                           after spawning: reads the weapon attributes onto f
	R.Group(men)                         a new group (numbered); its men share the leaderless state
	R.Died(f)                            a friendly man died
	R.IsSMG(f), R.Reach(f), R.Every(f)   fire branch helpers; R.Leaderless(f), R.PopDelay(f)
	R.Burst(f, target, dist, eye, aimAt, hitOverride) -> hit   an SMG burst at a soldier (damage + look)
	R.Shot(f, rounds?)                   the shot's ShotT (rifles too)
	R.Threat(s, dist) -> weight          an enemy soldier in our men's incoming-fire roll
	R.EnemyRole(role) -> role            spawn-time pick ("SMG" for a share of "Rifleman")
	R.EnemyDied(s)                       an enemy man died
	R.EnemyBurst(s, from, to)            an enemy SMG man's shot at a tank (the look)
RELOADS (Fix15, 15 Dec 2026; the Animator's "Infantry reloads", owner-approved; numbers InfantryKit.CAP / RELOAD)
	Every rifleman and SMG man (both sides) keeps Mag, the rounds in his gun: a random start so a group doesn't
	reload as one. Each shot spends 1, a burst its rounds (cut to what's left). At 0 he reloads: ReloadT (server
	time) goes on the model, no shot until IK.ReloadLen(GunKind) later, then Mag is full again. A man in one of
	the player's foxholes reloads in FoxholeAI's Reload duck instead (it calls R.StartReload at the duck).
	Launchers: R.LauncherFired(x) sets ReloadT just after a Panzerfaust / bazooka shot (when he has another).
	R.Arm(x)  R.Ready(x)  R.Tick(x, now, fox)  R.StartReload(x, now)  R.ReloadLen(x)  R.LauncherFired(x, left, now)
]]
local Kit = require(script.Parent.Kit)
local Battle = require(script.Parent.Battle)
local ZoneMap = require(script.Parent.ZoneMap)
local IK = require(game.ReplicatedStorage.Squads:WaitForChild("InfantryKit"))

local R = {}
local say = function() end
local groupNo = 0
local function rnd(r) return r[1] + math.random() * (r[2] - r[1]) end
local function stime() return workspace:GetServerTimeNow() end
local function ordinal(n)
	local s = (n % 100 >= 11 and n % 100 <= 13) and "th" or ({ "st", "nd", "rd" })[n % 10] or "th"
	return n .. s
end

function R.Init(sayFn) say = sayFn or say end

-- ---------- our groups ----------
-- the leader's slot: man 1 of every group; a big group (8, the Advance) gets one per four men
function R.RoleAt(k, n)
	if k == 1 or (n and n >= 8 and k == 5) then return "SMG" end
	return nil
end
function R.Template(T, nation, role, year)
	if role ~= "SMG" then return role end
	local pick = IK.LeaderTemplate(nation, year)
	if T and not T:FindFirstChild(pick) then pick = "SMG" end
	return pick
end
function R.Equip(f)
	local m = f.Model
	f.Weapon = m:GetAttribute("Weapon") or "Rifle"
	f.Action = m:GetAttribute("Action") or "Bolt"
	f.GunKind = m:GetAttribute("GunKind")
	R.Arm(f)
end

-- ---------- reloads ----------
local function kindOf(x) return x.GunKind or (x.Model and x.Model:GetAttribute("GunKind")) end
function R.Arm(x)
	local cap = IK.Cap(kindOf(x))
	if not cap or not x.Model then return end
	x.Mag = math.random(1, cap)
	x.Model:SetAttribute("Mag", x.Mag)
end
function R.ReloadLen(x) return IK.ReloadLen(kindOf(x)) end
-- can he fire? (no Mag kept - AT men, men without a GunKind - always)
function R.Ready(x) return x.Mag == nil or (x.Mag > 0 and not x.ReloadUntil) end
function R.StartReload(x, now)
	if x.ReloadUntil or not x.Model then return end
	x.ReloadUntil = now + R.ReloadLen(x)
	x.NextShot = math.max(x.NextShot or 0, x.ReloadUntil)
	x.Model:SetAttribute("ReloadT", stime())
end
-- every step: a finished reload fills the magazine; an empty gun outside a foxhole starts one
function R.Tick(x, now, fox)
	if x.Mag == nil then return end
	if x.ReloadUntil then
		if now >= x.ReloadUntil then
			x.ReloadUntil = nil
			x.Mag = IK.Cap(kindOf(x)) or x.Mag
			if x.Model then x.Model:SetAttribute("Mag", x.Mag) end
		end
	elseif x.Mag <= 0 and not fox then
		R.StartReload(x, now)
	end
end
-- a burst's rounds, cut to what's left in the magazine
local function cut(x, n) if x.Mag then return math.max(1, math.min(n, x.Mag)) end return n end
-- a Panzerfaust / bazooka man has fired and has another (`left` counts it): he readies it - the clip starts once
-- the rocket is away, and he can't fire again before it ends
function R.LauncherFired(x, left, now)
	local m = x.Model
	if not m then return end
	local kind = IK.LauncherKind(m:GetAttribute("ATName"))
	if not kind or (left or 1) <= 0 then return end
	local len = IK.ReloadLen(kind)
	x.NextShot = math.max(x.NextShot or 0, now + 0.6 + len)
	task.delay(0.6, function() if not x.Dead and m.Parent then m:SetAttribute("ReloadT", stime()) end end)
	return len
end
function R.Group(men)
	groupNo += 1
	local g = { No = groupNo, Men = men, LeaderlessUntil = 0 }
	for _, f in men do f.Group = g end
	return g
end
function R.IsSMG(f) return f.Weapon == "SMG" end
function R.Leaderless(f)
	local g = f.Group
	return (g and os.clock() < g.LeaderlessUntil) or (f.LeaderlessUntil ~= nil and os.clock() < f.LeaderlessUntil) or false
end
function R.PopDelay(f) return R.Leaderless(f) and IK.Leaderless.PopDelay or 0 end
function R.Reach(f) return R.IsSMG(f) and IK.SMG.Reach or IK.Rifle.Reach end
function R.Every(f)
	local t = R.IsSMG(f) and rnd(IK.SMG.Every) or rnd(IK.Rifle.Every[f.Action] or IK.Rifle.Every.Bolt)
	if R.Leaderless(f) then
		t /= IK.Leaderless.FireMul
		if workspace:GetAttribute("InfLog") then print(string.format("[InfLog] leaderless %s next shot in %.2f s", f.Model and f.Model.Name or "?", t)) end
	end
	return t
end
function R.Died(f)
	local g = f.Group
	if f.Role ~= "SMG" or not g then return end
	local alive = 0
	for _, o in g.Men do if o ~= f and not o.Dead then alive += 1 end end
	if alive == 0 then return end
	-- (two SMG men down at once - the Advance has two - is one message, not two)
	local already = os.clock() < g.LeaderlessUntil
	g.LeaderlessUntil = os.clock() + IK.Leaderless.T
	if already then return end
	say("Squad leader down - " .. ordinal(g.No) .. " group")
end

function R.Shot(f, rounds)
	local m = f.Model
	if not m then return end
	if f.Mag then f.Mag = math.max(0, f.Mag - (rounds or 1)); m:SetAttribute("Mag", f.Mag) end
	if rounds then m:SetAttribute("Burst", rounds) end
	m:SetAttribute("ShotT", stime())
end
-- a burst at an enemy soldier: hit chance by range (50 % at 10 studs or less, 20 % at 25), halved against a man in
-- cover or a building; damage per burst. The look: one Fx message, InfantryFX draws each round.
function R.Burst(f, s, dist, eye, aimAt)
	local S = IK.SMG
	local a = math.clamp((dist - S.Near) / (S.Reach - S.Near), 0, 1)
	local p = S.HitNear + (S.HitFar - S.HitNear) * a
	if s.Pose == "Cover" or s.InBuilding then p *= S.CoverMul end
	local hit = math.random() < p
	local n = cut(f, math.random(S.Rounds[1], S.Rounds[2]))
	local mz = f.Model:FindFirstChild("Muzzle", true)
	local from = (mz and mz:IsA("Attachment")) and mz.WorldPosition or eye
	R.Shot(f, n)
	Battle.Fx("Burst", from, aimAt, n, IK.RoundGap(f.GunKind), hit and "Body" or "Miss")
	Battle.Noise(f.Root.Position, S.Noise)
	if hit then Battle.DamageSoldier(s, S.Dmg) end
	return hit
end
-- a burst at a soft vehicle or AT gun (3 hp, 40 %)
function R.BurstSoft(f, v, eye, aimAt)
	local S = IK.SMG
	local n = cut(f, math.random(S.Rounds[1], S.Rounds[2]))
	local mz = f.Model:FindFirstChild("Muzzle", true)
	local from = (mz and mz:IsA("Attachment")) and mz.WorldPosition or eye
	R.Shot(f, n)
	Battle.Fx("Burst", from, aimAt, n, IK.RoundGap(f.GunKind), "Spark")
	Battle.Noise(f.Root.Position, S.Noise)
	if math.random() < S.SoftP then
		v.Health = math.max(0, v.Health - S.SoftHp); v.Model:SetAttribute("Health", math.floor(v.Health + 0.5))
		if v.Health <= 0 and v.OnDestroyed then v.OnDestroyed(v) end
	end
end

-- an enemy soldier in our men's incoming-fire roll (within 60 studs and in sight - Events checks that)
function R.Threat(s, dist)
	if s.Role == "SMG" then return dist <= IK.Threat.Near and IK.Threat.SMGNear or IK.Threat.SMGFar end
	return 1
end

-- ---------- the enemy ----------
local enemyP
local function enemyShare()
	local def = ZoneMap.Def or {}
	local key = tostring(def.Enemy) .. "|" .. tostring(def.Year)
	if enemyP and enemyP.Key == key then return enemyP.P end
	local T = game.ServerStorage.EnemyTemplates
	local fac = T:FindFirstChild(tostring(def.Enemy)) or T:FindFirstChild("Germany")
	local tpl = fac and fac:FindFirstChild("SMG")
	-- (only where the army's leader template really carries an SMG: Japan and France have rifle leaders)
	local share = (tpl and tpl:GetAttribute("Weapon") == "SMG") and IK.SMGRatio(def.Enemy, def.Year) or 0
	-- the share is of a zone's men; riflemen are about 70 % of them (AT_RATIO 0.3)
	local p = math.min(1, share / 0.7)
	enemyP = { Key = key, P = p }
	return p
end
function R.EnemyRole(role)
	if role == "Rifleman" and math.random() < enemyShare() then return "SMG" end
	return role
end
function R.EnemyTemplate(fac, role)
	if role ~= "SMG" then return role end
	local def = ZoneMap.Def or {}
	return R.Template(fac, def.Enemy, "SMG", def.Year)
end
local function zoneOf(s)
	local t = s.Team
	if t and t.zone then return t.zone end
	if s.Cover and s.Cover.zone then return s.Cover.zone end
	return s.Root and ZoneMap.ZoneAt(s.Root.Position) or 0
end
function R.EnemyDied(s)
	if s.Role ~= "SMG" then return end
	local z = zoneOf(s)
	if not z or z == 0 then return end
	local till = os.clock() + IK.Leaderless.T
	for o in Battle.Soldiers do
		if o ~= s and not o.Dead and zoneOf(o) == z then o.LeaderlessUntil = till end
	end
	if workspace:GetAttribute("InfLog") then print("[InfLog] enemy SMG leader down: zone " .. z .. " leaderless 20 s") end
end
-- an enemy man's next-shot gap and pop-up delay while leaderless
function R.EnemyGap(s, t) return (s.LeaderlessUntil and os.clock() < s.LeaderlessUntil) and t / IK.Leaderless.FireMul or t end
function R.EnemyPop(s) return (s.LeaderlessUntil and os.clock() < s.LeaderlessUntil) and IK.Leaderless.PopDelay or 0 end
function R.EnemyBurst(s, from, to)
	local n = cut(s, math.random(IK.SMG.Rounds[1], IK.SMG.Rounds[2]))
	R.Shot(s, n)
	Battle.Fx("Burst", from, to, n, IK.RoundGap(s.Model:GetAttribute("GunKind")), "Spark")
end

return R
