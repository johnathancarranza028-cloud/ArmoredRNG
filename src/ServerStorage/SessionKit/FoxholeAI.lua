--[[
	FoxholeAI (session) - when our men in the player's foxholes duck and come back up (Coder, 15 Dec 2026; the
	Animator's "Foxhole animation plan" in the Dig-in Defences note, owner-approved). Server state only: the
	client (SoldierAnim) animates it from the attributes below. CraterUse sinks and lifts the man (Fox, FoxFace,
	FoxLip, FoxFloor, InT/InKind, OutT/OutKind); this module decides the duck.
	A man in a foxhole is up (watching or firing, Pose Idle / Aim) or ducked (Pose Cover, attributes Duck = true,
	DuckT = server time he went down, DuckWhy = "Shell" | "Tank" | "Fire" | "Reload"). He ducks for:
	  * a burst within DUCK_NEAR studs (any HE), or within DUCK_FAR of 150 mm and up / a bomb: 1.5-3 s (Battle.BlastFns);
	  * suppression: a round hitting or passing close (the incoming-fire roll x SUP_CLOSE), then 60 %: 1-2 s;
	  * an enemy tank within TANK_NEAR studs, or driving at the hole within TANK_FAR: until it has passed;
	  * reloading: when his magazine is empty (InfantryRoles' Mag), for the reload's length (InfantryKit.RELOAD),
	    the reload starting at the duck (ReloadT = DuckT); a man without a magazine count (AT men) after every
	    RELOAD_SHOTS shots, RELOAD_T s, as before. (Fix15, 15 Dec 2026)
	Coming back up is staggered: each man waits his own 0.2-0.8 s once the reason has gone. While no HE is falling
	on the site (HE_QUIET s), one man per site stays up as its watcher: suppression and reloading never take the last
	man down (he reloads once another is up). Shell and tank ducks take everyone.
	Ducked: he can't fire (Events), tanks can't spot him past 14 studs (TankCombat), and Battle.CoverMul: flat small
	arms x0, an aircraft's guns x0.25, splinters x0.3 beyond 3 studs, a burst within 3 studs or a direct hit in full.
	Overrun hook (owner-approved, Historian sourcing the drill; the attack is NOT built): F.OnOverrun(fn) - fn(f, tank)
	is called once when an enemy tank that came within OVER_R studs of his hole has moved OVER_GONE studs off again.
API
	F.Init(setPose)                 once, from Events
	F.Down(f) -> bool               ducked (or still climbing in): can't fire
	F.Step(f, now, threat, chance)  every infantry step (0.5 s) for a man in a foxhole
	F.Shot(f)                       after each shot he fires
	F.UnderFire(f) -> bool          for CraterUse: dive in / roll out
	F.OnOverrun(fn)
]]
local Kit = require(script.Parent.Kit)
local Battle = require(script.Parent.Battle)
local IR = require(script.Parent.InfantryRoles)

local F = {}
F.DUCK_NEAR, F.DUCK_FAR, F.BIG_CAL = 12, 25, 150
F.SHELL_T = { 1.5, 3.0 }
F.SUP_T, F.SUP_P, F.SUP_CLOSE = { 1.0, 2.0 }, 0.6, 2.5
F.TANK_NEAR, F.TANK_FAR, F.TANK_AT = 10, 15, 0.7
F.RELOAD_SHOTS, F.RELOAD_T = 5, 3.0
F.POP = { 0.2, 0.8 }
F.HE_QUIET = 4
F.OVER_R, F.OVER_GONE = 4, 7

local setPose
local overrun = {}
function F.OnOverrun(fn) table.insert(overrun, fn) end
local function rnd(r) return r[1] + math.random() * (r[2] - r[1]) end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function inFox(f) local sl = f.Sunk; return sl and sl.Foxhole and sl.By == f and not f.Dead end
local function stime() return workspace:GetServerTimeNow() end

function F.Down(f)
	-- (FoxBusyUntil: climbing in or out - CraterUse)
	return os.clock() < (f.FoxBusyUntil or 0) or (inFox(f) and f.FoxDown) or false
end
function F.UnderFire(f)
	local sl = f.Sunk
	local heAt = sl and sl.Rec and sl.Rec.HeAt
	return (f.Threat or 0) > 0 or (heAt ~= nil and os.clock() - heAt < F.HE_QUIET) or (f.FoxDown and f.DuckWhy == "Shell") or false
end

-- the men up in this man's site, not counting him
local function othersUp(f)
	local rec = f.Sunk.Rec
	local n = 0
	for s in Battle.Allies do
		if s ~= f and not s.Dead and s.Sunk and s.Sunk.Rec == rec and s.Sunk.By == s and not s.FoxDown then n += 1 end
	end
	return n
end
-- anyone else in his site at all, up or down
local function othersIn(f)
	local rec = f.Sunk.Rec
	for s in Battle.Allies do
		if s ~= f and not s.Dead and s.Sunk and s.Sunk.Rec == rec and s.Sunk.By == s then return true end
	end
	return false
end
local function heQuiet(f)
	local at = f.Sunk.Rec.HeAt
	return not at or os.clock() - at > F.HE_QUIET
end

local popUp
-- each man comes back up in his own time: a timer per duck, POP s after the reason has gone (the 0.5 s step
-- alone would bring men up together in step; Play 15 Dec: three of five rose in the same frame)
local function popLater(f, tok)
	-- (F.PopExtra(f): extra seconds - a leaderless group comes up later, InfantryRoles)
	task.delay(math.max(0, (f.DuckUntil or 0) - os.clock()) + rnd(F.POP) + (F.PopExtra and F.PopExtra(f) or 0), function()
		if f.FoxTok ~= tok or not f.FoxDown or f.Dead then return end
		if os.clock() < (f.DuckUntil or 0) then popLater(f, tok) return end   -- held down longer meanwhile
		popUp(f)
	end)
end
-- down for `why` until at least now + t (a longer reason already running is kept)
local function duck(f, why, t)
	local now = os.clock()
	local till = now + t
	if f.FoxDown then
		if till > (f.DuckUntil or 0) then f.DuckUntil = till; f.DuckWhy = why; f.Model:SetAttribute("DuckWhy", why) end
		f.PopAt = nil
		return
	end
	f.FoxDown, f.DuckUntil, f.DuckWhy, f.PopAt = true, till, why, nil
	f.FoxTok = (f.FoxTok or 0) + 1
	local m = f.Model
	m:SetAttribute("Duck", true); m:SetAttribute("DuckT", stime()); m:SetAttribute("DuckWhy", why)
	setPose(f, "Cover")
	popLater(f, f.FoxTok)
end
function popUp(f)
	f.FoxDown, f.DuckUntil, f.PopAt = nil, nil, nil
	f.FoxTok = (f.FoxTok or 0) + 1
	if f.DuckWhy == "Reload" then f.FoxShots = 0 end
	f.DuckWhy = nil
	local m = f.Model
	m:SetAttribute("Duck", nil); m:SetAttribute("DuckWhy", nil); m:SetAttribute("UpT", stime())
	setPose(f, "Idle")
end
F.Duck = duck

-- enemy tanks: positions a step ago, for the way each is going
local lastPos = setmetatable({}, { __mode = "k" })
local lastT = 0
local function tankNear(f, p)
	local close, near = nil, false
	for v in Battle.Tanks do
		if v.Side ~= "Allied" and not v.Destroyed and v.Pos and v.Spec and not v.Spec.Static then
			local to = flat(p - v.Pos)
			local d = to.Magnitude
			if d < F.TANK_NEAR then near = true; close = (not close or d < close[2]) and { v, d } or close
			elseif d < F.TANK_FAR then
				local lp = lastPos[v]
				local vel = lp and flat(v.Pos - lp) or Vector3.zero
				if vel.Magnitude > 0.2 and vel.Unit:Dot(to.Unit) > F.TANK_AT then near = true end
			end
			if d < F.OVER_R then f.OverTank = v end
		end
	end
	return near
end
local function noteTanks(now)
	if now - lastT < 0.4 then return end
	lastT = now
	for v in Battle.Tanks do if v.Pos then lastPos[v] = v.Pos end end
end

function F.Step(f, now, threat, chance)
	if not inFox(f) then
		if f.FoxDown then f.FoxDown, f.DuckUntil, f.PopAt, f.DuckWhy = nil, nil, nil, nil end
		return
	end
	local p = f.Root.Position
	-- a tank on top of him or coming at him: down until it has gone by
	local wasOver = f.OverTank
	if tankNear(f, p) then duck(f, "Tank", 1.0) end
	if wasOver and f.OverTank == wasOver then
		local v = wasOver
		if v.Destroyed or not v.Pos or flat(v.Pos - p).Magnitude > F.OVER_GONE then
			f.OverTank = nil
			if not v.Destroyed then for _, fn in overrun do pcall(fn, f, v) end end
		end
	end
	-- rounds hitting or cracking past him: 60 % he gets his head down (never the site's last man up while no HE falls)
	if threat and threat > 0 and not f.FoxDown and math.random() < math.min(0.9, (chance or 0) * F.SUP_CLOSE)
		and math.random() < F.SUP_P and not (heQuiet(f) and othersUp(f) == 0) then
		duck(f, "Fire", rnd(F.SUP_T))
	end
	-- reloading at the bottom of the hole (the watcher waits for another man to be up - unless he's alone there;
	-- a man already down for something else reloads meanwhile)
	if f.Mag ~= nil then
		if f.Mag <= 0 and not f.ReloadUntil and (f.FoxDown or not (heQuiet(f) and othersUp(f) == 0 and othersIn(f))) then
			duck(f, "Reload", IR.ReloadLen(f))
			IR.StartReload(f, now)
		end
	elseif not f.FoxDown and (f.FoxShots or 0) >= F.RELOAD_SHOTS and not (heQuiet(f) and othersUp(f) == 0) then
		duck(f, "Reload", F.RELOAD_T)
	end
	-- (back up: popLater's timer, each man in his own time)
end
function F.Shot(f)
	if inFox(f) then f.FoxShots = (f.FoxShots or 0) + 1 end
end
-- a man leaving his hole: forget the duck (CraterUse.Lift)
function F.Clear(f)
	f.FoxDown, f.DuckUntil, f.PopAt, f.DuckWhy, f.OverTank, f.FoxShots = nil, nil, nil, nil, nil, nil
	f.FoxTok = (f.FoxTok or 0) + 1
	if f.Model then for _, k in { "Duck", "DuckT", "DuckWhy", "UpT" } do f.Model:SetAttribute(k, nil) end end
end

local inited = false
function F.Init(sp)
	setPose = sp
	if inited then return end
	inited = true
	-- shells and bombs: everyone near enough goes down; the site counts as under HE for HE_QUIET s
	table.insert(Battle.BlastFns, function(pos, radius, round)
		local cal = round and (round.Cal or (round.Kg and 999)) or ((radius or 0) >= 8 and 999 or 0)
		local reach = cal >= F.BIG_CAL and F.DUCK_FAR or F.DUCK_NEAR
		local now = os.clock()
		for s in Battle.Allies do
			if inFox(s) and s.Root then
				local d = (s.Root.Position - pos).Magnitude
				if d < F.DUCK_FAR then s.Sunk.Rec.HeAt = now end
				if d < reach then duck(s, "Shell", rnd(F.SHELL_T)) end
			end
		end
	end)
	-- (the tank-way memory: once a step is enough)
	task.spawn(function()
		while Kit.Alive() do
			task.wait(0.5)
			if not next(Battle.Allies) then continue end
			noteTanks(os.clock())
		end
	end)
end

return F
