-- ZoneServer (session): this player's tanks ordered into a zone (State Moving/Holding) capture it over time.
-- Capture state lives on the shared zone models as per-player attributes (Owner_/Capture_/FlagH_/Units_/
-- Contested_/Enemies_<UserId>); each client mirrors only its own (SessionView) and animates the flag (FlagClient).
local Kit = require(script.Parent.Kit)
local TextCase = require(game.ReplicatedStorage.Squads:WaitForChild("TextCase"))   -- UTF-8-aware upper (accented place names)
local ZoneMap = require(script.Parent.ZoneMap)
local Battle = require(script.Parent.Battle)
local CAPTURE_TIME = 10
local RECAPTURE_TIME = 18      -- an unguarded point falls back to the enemy this fast
local DECAY = 0.05
-- a tank has to be at the flag to take a point: within CAP_R studs of it (and in its zone). Before, anywhere in
-- the zone's whole territory counted, so a tank on a road at the edge took a flag it could barely see.
-- (a full 6-tank formation round the flag stays inside this; enemies anywhere in the zone still contest it)
local CAP_R = 30
local A = Kit.A

local function paint(i)
	local m = ZoneMap.ZoneModel(i)
	if not m or m:GetAttribute("Home") then return end
	local owner, c = m:GetAttribute(A("Owner")), m:GetAttribute(A("Capture")) or 0
	-- ours: the flag comes down as the enemy retakes it (Capture falls from 1 toward 0)
	local h = owner == "Allied" and c or (c < 0.5 and 1 - c * 2 or (c - 0.5) * 2)
	m:SetAttribute(A("FlagH"), h)
end
for i = 1, ZoneMap.Count do paint(i) end
-- the names on the zone models (the flag's label, the capture bar, the capture / lost feed lines) come from the map
-- data, as AUTO's status line and the HUD's do (round 5f, 6 Dec 2026): the baked models of several areas carry names
-- the data has since changed - Kursk's Zone_16 / 17 / 18 read "Prokhorovka", "Hill 252.2", "Oktyabrsky Farm" (the
-- names of zones 7, 8 and 3, whose ids they shared) instead of Ponyri, Samodurovka and Teterevino, so two
-- flags on screen had the same name. Ids made unique 13 Dec: saved progress, keyed by id, handed back twins.
local function syncNames()
	for i = 1, ZoneMap.Count do
		local m = ZoneMap.ZoneModel(i)
		local nm = ZoneMap.Data.Zones[i].name
		if m and typeof(nm) == "string" and nm ~= "" then
			if m:GetAttribute("DisplayName") ~= nm then m:SetAttribute("DisplayName", nm) end
			local a = m:FindFirstChild("Anchor")
			local g = a and a:FindFirstChild("Label")
			local t = g and g:FindFirstChild("Text")
			if t and t:IsA("TextLabel") and t.Text ~= nm then t.Text = nm end
		end
	end
end
syncNames()
-- capture pay: the first point taken in an area is worth 100 Supplies, every one after it 50 more than the last
local CAPTURE_PAY, CAPTURE_STEP, RECAPTURE_PAY = 100, 20, 30
local everTaken = {}       -- zones captured at least once this session (retaking one pays little: no farming)
local captures = 0
ZoneMap.Changed:Connect(function() captures = 0; table.clear(everTaken); for i = 1, ZoneMap.Count do paint(i) end; syncNames() end)

local last = os.clock()
while Kit.Alive() do
	task.wait(0.25)
	local now = os.clock(); local dt = now - last; last = now
	local counts = {}
	-- (every party member's tanks count)
	do
		for _, u in Kit.AllTanks() do
			local st = u:GetAttribute("State")
			-- any working tank standing in a zone counts (ordered there, parked there, or tagging along behind
			-- the commander) — before, only Moving/Holding tanks did, so a tank that had followed you in or
			-- dropped out of its group sat on the point without ever taking it
			if st and st ~= "Destroyed" and st ~= "InCamp" and u.PrimaryPart and not u:GetAttribute("Destroyed") then
				local z = ZoneMap.ZoneAt(u.PrimaryPart.Position)
				-- (only on the front line: a point behind enemy lines can't be taken by slipping past it)
				if z > 0 and ZoneMap.CanOrder(z, "Allied") then
					local fp = ZoneMap.FlagPos(z)
					local p = u.PrimaryPart.Position
					if Vector2.new(p.X - fp.X, p.Z - fp.Z).Magnitude <= CAP_R then counts[z] = (counts[z] or 0) + 1 end
				end
			end
		end
	end
	-- (called-in support tanks count like a platoon tank: one on DEFEND holds the point it was sent to, and one
	--  following helps take it - they were never counted, as they weren't in a platoon folder, 16 Dec 2026)
	do
		local sf = workspace:FindFirstChild("Squads"); sf = sf and sf:FindFirstChild("_Support_" .. Kit.UserId)
		for _, u in sf and sf:GetChildren() or {} do
			if u:GetAttribute("SupportUnit") and not u:GetAttribute("Destroyed") and u.PrimaryPart then
				local p = u.PrimaryPart.Position
				local z = ZoneMap.ZoneAt(p)
				if z > 0 and ZoneMap.CanOrder(z, "Allied") then
					local fp = ZoneMap.FlagPos(z)
					if Vector2.new(p.X - fp.X, p.Z - fp.Z).Magnitude <= CAP_R then counts[z] = (counts[z] or 0) + 1 end
				end
			end
		end
	end
	-- friendly infantry (the Advance, the Armoured infantry assault) at the flag help take it: three men count as a tank
	do
		local men = {}
		for f in Battle.Allies do
			-- (dig-in sappers - NoCapture - are builders, not an infantry group: they never take a point, 14 Dec 2026)
			if not f.Dead and f.Root and f.Root.Parent and not f.Riding and not f.NoCapture then
				local p = f.Root.Position
				local zi = ZoneMap.ZoneAt(p)
				if zi > 0 and ZoneMap.CanOrder(zi, "Allied") then
					local fp = ZoneMap.FlagPos(zi)
					if Vector2.new(p.X - fp.X, p.Z - fp.Z).Magnitude <= CAP_R then men[zi] = (men[zi] or 0) + 1 end
				end
			end
		end
		for zi, n in men do if n >= 3 then counts[zi] = (counts[zi] or 0) + math.floor(n / 3) end end
	end
	-- this session's enemy infantry and armour in a zone contest it
	local axis = {}
	local byZone = {}      -- zone -> enemy models in it (for the last-few highlight)
	local all = {}
	local function note(z, m) if m then byZone[z] = byZone[z] or {}; table.insert(byZone[z], m); table.insert(all, m) end end
	for sol in Battle.Soldiers do
		if not sol.Dead and sol.Root and sol.Root.Parent and not (sol.Hum and sol.Hum.Health <= 0) then
			local z = ZoneMap.ZoneAt(sol.Root.Position)
			if z > 0 then axis[z] = (axis[z] or 0) + 1; note(z, sol.Model) end
		end
	end
	local axisArmour = {}
	for u in Battle.Tanks do
		if u.Side == "Axis" and not u.Destroyed and u.Pos and not (u.Spec and u.Spec.Static) then
			local z = ZoneMap.ZoneAt(u.Pos)
			if z > 0 then axisArmour[z] = (axisArmour[z] or 0) + 2; note(z, u.Model) end   -- a tank counts as two men
		end
	end
	-- the last few: when a point our tanks are fighting for is down to under 6 defenders (or the whole
	-- area is), they're outlined for us so the stragglers hiding upstairs can be found
	local reveal = {}
	if #all > 0 and #all < 6 then for _, m in all do reveal[m] = true end end
	for z, list in byZone do
		if (counts[z] or 0) > 0 and #list < 6 then for _, m in list do reveal[m] = true end end
	end
	for _, m in all do
		local want = reveal[m] == true
		if (m:GetAttribute("Reveal") == true) ~= want then m:SetAttribute("Reveal", want) end
	end
	for i = 1, ZoneMap.Count do
		local m = ZoneMap.ZoneModel(i)
		if m and not m:GetAttribute("Home") then
			local enemies = (axis[i] or 0) + math.floor((axisArmour[i] or 0) / 2)
			local here = counts[i] or 0
			m:SetAttribute(A("Enemies"), enemies)
			m:SetAttribute(A("Contested"), enemies > 0 and here > 0)
			local n = enemies > 0 and 0 or here
			local rate = 1
			if enemies > 0 and here > 0 then
				-- a tank is worth three riflemen: outnumber what's left of the garrison and the point still falls,
				-- slower the closer the fight (before, one tank needed two tanks' worth for every man left,
				-- so a lone tank never took a point with a couple of riflemen hidden upstairs)
				local power = here * 3
				if power > enemies then n = here; rate = math.clamp((power - enemies) / power, 0.25, 1) else n = -1 end
			end
			m:SetAttribute(A("Units"), n)
			-- a point we hold but nobody is guarding: the enemy (men or tanks) can take it back
			if m:GetAttribute(A("Owner")) == "Allied" then
				local att = (axis[i] or 0) + (axisArmour[i] or 0)
				local c = m:GetAttribute(A("Capture")) or 1
				local nc = c
				if att > 0 and here == 0 then
					nc = c - dt / RECAPTURE_TIME * math.min(1 + 0.25 * (att - 1), 2)
				elseif here > 0 and c < 1 then
					nc = math.min(1, c + dt / CAPTURE_TIME)       -- our tanks back on it: flag goes back up
				end
				if nc <= 0 then
					m:SetAttribute(A("Owner"), "Axis"); m:SetAttribute(A("Capture"), 0)
					local name = m:GetAttribute("DisplayName") or "A point"
					Kit.FireAll(game.ReplicatedStorage.Squads.SupplyFeed, 0, TextCase.upper(name) .. " LOST — the enemy has retaken it")
					paint(i)
				elseif nc ~= c then
					m:SetAttribute(A("Capture"), nc); paint(i)
				end
				m:SetAttribute(A("Contested"), att > 0 and here > 0)
				if att > 0 and here == 0 then m:SetAttribute(A("Units"), -1) end
			end
			if m:GetAttribute(A("Owner")) ~= "Allied" then
				local c = m:GetAttribute(A("Capture")) or 0
				local nc
				if n > 0 then nc = c + rate * dt / CAPTURE_TIME * math.min(1 + 0.25 * (n - 1), 2)
				elseif n < 0 then nc = c
				else nc = math.max(0, c - DECAY * dt) end
				if nc >= 1 then
					m:SetAttribute(A("Owner"), "Allied"); m:SetAttribute(A("Capture"), 1)
					local pay
					if everTaken[i] then pay = RECAPTURE_PAY
					else
						everTaken[i] = true
						pay = CAPTURE_PAY + CAPTURE_STEP * captures
						captures += 1
						-- (first captures only count for missions: retaking a zone you lost isn't farmable)
						for _, q in Kit.Each() do pcall(function() require(game.ServerStorage.Profiles).MissionProgress(q, "Capture", 1) end) end
					end
					-- (a party: everyone in the battle gets 75% of the capture pay, and their own tanks the XP)
					Kit.Pay(pay, (m:GetAttribute("DisplayName") or "Zone") .. " captured")
					for _, q in Kit.Each() do
						local P = require(game.ServerStorage.Profiles)
						local MX = require(game.ReplicatedStorage.Squads.Mastery)
						local mine = workspace:FindFirstChild("Squads") and workspace.Squads:FindFirstChild(q.Name)
						for _, t in (mine and mine:GetChildren() or {}) do
							local tid = t:GetAttribute("TankId")
							if tid and not t:GetAttribute("Destroyed") then pcall(P.TankXP, q, tid, MX.CAPTURE_XP) end
						end
					end
				else
					m:SetAttribute(A("Capture"), nc)
				end
				if nc ~= c then paint(i) end
			end
		end
	end
end

return true
