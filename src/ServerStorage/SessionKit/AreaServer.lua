--[[
	AreaServer (session) — runs THIS player's campaign.
	  • The player fights in one area at a time (player attribute "Area"; clients follow it).
	  • When every zone of that area is theirs, the area's ExitGate swings open. Every player has their own copy
	    of the gate (ExitGate_<UserId>, hidden on other clients), so it only ever opens for whoever cleared it.
	  • Walking through the open gate: title card, the player and platoon arrive at the next area's camp.
	  • Respawning puts the player back at their area's camp. Admin teleport: ServerStorage.PlayerGoTo.
]]
local Kit = require(script.Parent.Kit)
local TweenService = game:GetService("TweenService")
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local ZoneMap = require(script.Parent.ZoneMap)
local Battle = require(script.Parent.Battle)
local Profiles = require(game.ServerStorage.Profiles)
local Stage = require(game.ServerStorage.AreaStage)
local Transition = game.ReplicatedStorage.Squads.AreaTransition
local Areas = workspace.Areas
local player = Kit.Player
local A = Kit.A
-- (a sub-campaign front is fought on another area's map: the map for everything physical, the front for the rest)
local function mapOf(id) return Defs.MapOf and Defs.MapOf(id) or id end

local function entryCF(id)
	local a = Areas:FindFirstChild(mapOf(id))
	local e = a and a:FindFirstChild("Zones") and a.Zones:FindFirstChild("Entry")
	if e then return e.CFrame + Vector3.new(0, 3, 0) end
	local asm = a and a.Zones:FindFirstChild("CampAssembly")
	return asm and (asm.CFrame + Vector3.new(0, 4, 0)) or CFrame.new(0, 10, 0)
end
-- (who = one player; nil = everyone in the battle - a party moves together)
local function placeAtEntry(id, who)
	-- (driving a tank himself: climb out first, or the tank pulls him straight back - SquadServer)
	if Kit.ReleaseTank then pcall(Kit.ReleaseTank, who) end
	for _, q in (who and { who } or Kit.Each()) do
		local char = q.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			local cf = entryCF(id) + Vector3.new(math.random(-4, 4), 0, math.random(-3, 3))
			-- (streaming is on: moved before the camp had loaded on his machine, he dropped straight through the
			--  ground and stuck under the map. Load it around the spot first, hold him still until it has, and
			--  if he still ends up below the camp, put him back on top)
			pcall(function() q:RequestStreamAroundAsync(cf.Position, 5) end)
			hrp.Anchored = true
			char:PivotTo(cf)
			task.delay(0.6, function() if hrp.Parent then hrp.Anchored = false end end)
			task.delay(3, function()
				if hrp.Parent and not hrp.Anchored and hrp.Position.Y < cf.Position.Y - 6 then
					pcall(function() q:RequestStreamAroundAsync(cf.Position, 5) end)
					char:PivotTo(cf)
				end
			end)
		end
	end
end

-- ---------- gates (this player's own copy) ----------
local function gateOf(id) local a = Areas:FindFirstChild(mapOf(id)); return a and (a:FindFirstChild("ExitGate_" .. Kit.UserId) or a:FindFirstChild("ExitGate")) end
local function setGate(id, open, instant)
	local g = gateOf(id)
	if not g or g:GetAttribute("Open") == open then return end
	g:SetAttribute("Open", open)
	local def = Defs.Get(id)
	local nextDef = def and def.Next and Defs.Get(def.Next)
	local sign = g:FindFirstChild("Sign")
	if sign then
		local sg = sign:FindFirstChildWhichIsA("SurfaceGui", true)
		local t = sg and sg:FindFirstChild("Text")
		if t then t.Text = open and (nextDef and ("TO " .. nextDef.Name) or "CAMPAIGN COMPLETE") or "SECURE THE AREA" end
	end
	for _, leaf in g:GetChildren() do
		if leaf.Name == "LeafL" or leaf.Name == "LeafR" then
			-- the hinge relative to the gate's own lintel (a world position stored at build time went stale when the
			-- areas were moved apart, and the leaves lunged off towards it)
			local lin = g:FindFirstChild("Lintel")
			local rel = leaf:GetAttribute("HingeRel")
			local sx = leaf:GetAttribute("Side")
			local hinge = (lin and rel) and lin.CFrame * rel or leaf:GetAttribute("Hinge")
			local W = leaf.Size.X * 2
			local closed = hinge * CFrame.new(-sx * W / 4, leaf.Size.Y / 2, 0)
			local opened = hinge * CFrame.Angles(0, sx * math.rad(100), 0) * CFrame.new(-sx * W / 4, leaf.Size.Y / 2, 0)
			local target = open and opened or closed
			leaf.CanCollide = not open
			if instant then leaf.CFrame = target else TweenService:Create(leaf, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = target }):Play() end
		end
	end
end

-- ---------- saved progress ----------
-- The points you hold on a front are kept in your profile (flag Prog_<area>: their ids), so leaving the game
-- (or the front) and coming back finds them still yours - the enemy garrisons, armour and flak deploy only
-- into what they still hold. A rebirth wipes it with the rest of the campaign.
local savedProg = {}
local restoredCleared = {}   -- (a front already cleared before: no second "area cleared" reward for coming back)
local function progKey(id) return "Prog_" .. id end
local function ownedIds(id)
	local a = Areas:FindFirstChild(mapOf(id))
	local Z = a and a:FindFirstChild("Zones")
	if not Z then return nil end
	local ids = {}
	for _, z in Z:GetChildren() do
		if z:GetAttribute("Id") and not z:GetAttribute("Home") and z:GetAttribute(A("Owner")) == "Allied" then table.insert(ids, z:GetAttribute("Id")) end
	end
	table.sort(ids)
	return table.concat(ids, ",")
end
local function saveProgress(id)
	local def = Defs.Get(id)
	if not def or def.Tutorial then return end
	local s = ownedIds(id)
	if s == nil or savedProg[id] == s then return end
	savedProg[id] = s
	-- (a party progressed together: the points held are saved to every member's campaign)
	for _, q in Kit.Each() do
		-- (not into the campaign of a member who's already further on: he's here helping a friend catch up)
		if not Profiles.PastFront(q, id) then pcall(Profiles.Flag, q, progKey(id), s) end
	end
end
local function restoreProgress(id)
	local def = Defs.Get(id)
	if not def or def.Tutorial then return 0 end
	local ok, s = pcall(Profiles.Flag, player, progKey(id))
	if not ok or typeof(s) ~= "string" or s == "" then savedProg[id] = "" return 0 end
	local want = {}
	for zid in s:gmatch("[^,]+") do want[zid] = true end
	local n = 0
	for _, z in Areas[mapOf(id)].Zones:GetChildren() do
		if z:GetAttribute("Id") and not z:GetAttribute("Home") and want[z:GetAttribute("Id")] then
			z:SetAttribute(A("Owner"), "Allied"); z:SetAttribute(A("Capture"), 1); z:SetAttribute(A("FlagH"), 1)
			n += 1
		end
	end
	savedProg[id] = s
	local total = 0
	for _, z in Areas[mapOf(id)].Zones:GetChildren() do if z:GetAttribute("Id") and not z:GetAttribute("Home") then total += 1 end end
	if n >= total then restoredCleared[id] = true end
	return n
end

-- ---------- moving on ----------
local moving = false

-- ---------- teleport back to base camp (the TELEPORT button) ----------
do
	local ev = game.ReplicatedStorage.Squads:WaitForChild("ToCamp")
	local last = {}
	Kit.Bind(ev.OnServerEvent, function(p)
		if not Kit.IsMember(p) or moving then return end
		if os.clock() - (last[p] or 0) < 5 then return end
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end
		last[p] = os.clock()
		if hum.Sit then hum.Sit = false end
		placeAtEntry(ZoneMap.Area, p)
	end)
end
local function goTo(id, announce)
	local def = Defs.Get(id)
	if not def then warn("[Area] no such area: " .. tostring(id)) return end
	moving = true
	Kit.SetAll("ClearedBanner", nil)
	if announce then
		Kit.FireAll(Transition, "Out", { Top = "THE CAMPAIGN MOVES ON", Name = def.Name, Sub = def.Sub .. "  ·  " .. def.Year })
		task.wait(2.6)
	end
	Stage.Enter(player, id)
	for _, q in Kit.Each() do if q ~= player then Stage.Follow(q, id) end end
	local mid = mapOf(id)
	if not (Areas:FindFirstChild(mid) and Areas[mid]:FindFirstChild("Zones")) then warn("[Area] not built: " .. id); moving = false return end
	-- every zone except the staging camp starts in enemy hands — for this player
	for _, z in Areas[mid].Zones:GetChildren() do
		if z:GetAttribute("Id") and not z:GetAttribute("Home") then
			z:SetAttribute(A("Owner"), "Axis"); z:SetAttribute(A("Capture"), 0); z:SetAttribute(A("FlagH"), 1)
		end
	end
	-- ...except the points this player had already taken here (saved progress)
	local kept = restoreProgress(id)
	if kept > 0 then task.delay(4, function() pcall(function() Kit.FireAll(game.ReplicatedStorage.Squads.SupplyFeed, 0, "Progress restored: " .. kept .. " point" .. (kept == 1 and "" or "s") .. " on this front are still yours") end) end) end
	-- the gate starts shut until this player clears the area
	setGate(id, false, true)
	Kit.SetAll("Area", mid)
	Kit.SetAll("Campaign", id)
	-- (a member who's already been further keeps his own place; once the battle reaches it, he moves on with it)
	for _, q in Kit.Each() do if not Profiles.PastFront(q, id) then pcall(Profiles.Flag, q, "LastArea", id) end end
	placeAtEntry(id)
	ZoneMap.Load(id)
	task.wait(1.5)
	if announce then Kit.FireAll(Transition, "In") end
	moving = false
end
Kit.Bind(game.ServerStorage:WaitForChild("PlayerGoTo").Event, function(p, id) if p == player then task.spawn(goTo, id, true) end end)

-- respawn at this battle's camp (every member)
local function bindRespawn(q)
	Kit.Bind(q.CharacterAdded, function(char)
		if not Kit.IsMember(q) then return end
		char:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.1)
		placeAtEntry(ZoneMap.Area, q)
	end)
end
bindRespawn(player)
-- a party member joins mid-battle: onto this front, at the camp, with the title card
Kit.Bind(Kit.MembersChanged.Event, function(q, joined)
	if not joined or not q.Parent then return end
	bindRespawn(q)
	local id = ZoneMap.Campaign or ZoneMap.Area
	local def = Defs.Get(id)
	if def then Transition:FireClient(q, "Out", { Top = "JOINING " .. player.Name:upper() .. "'S BATTLE", Name = def.Name, Sub = def.Sub .. "  ·  " .. def.Year }) end
	task.wait(2.6)
	Stage.Follow(q, id)
	q:SetAttribute("Area", mapOf(id))
	q:SetAttribute("Campaign", id)
	-- (from now on he progresses with the party: this front and the points held go into his campaign too)
	if not Profiles.PastFront(q, id) then pcall(Profiles.Flag, q, "LastArea", id) end
	savedProg[id] = nil
	placeAtEntry(id, q)
	task.wait(1.5)
	Transition:FireClient(q, "In")
end)

-- start: where this player left off (the tutorial for a new commander)
goTo(ZoneMap.Campaign or ZoneMap.Area, false)
Kit.Folder:SetAttribute("Ready", true)

-- ---------- watch this player's area ----------
local clearedAnnounced = {}
while Kit.Alive() do
	task.wait(0.5)
	local id = ZoneMap.Campaign or ZoneMap.Area
	if not moving and id then pcall(saveProgress, id) end
	if not moving and id then
		local g = gateOf(id)
		if ZoneMap.Cleared() then
			Stage.MarkCleared(player, mapOf(id))
			-- every point taken: remind them to spend before moving on (shown at the top of the screen while they stay)
			if not ZoneMap.Def.Tutorial then
				local nd = ZoneMap.Def.Next and Defs.Get(ZoneMap.Def.Next)
				local msg = nd and ("ALL ZONES CAPTURED — spend your Supplies on upgrades and crates before moving on to " .. nd.Name .. "!")
					or "ALL ZONES CAPTURED — spend your Supplies on upgrades and crates!"
				for _, q in Kit.Each() do if q:GetAttribute("ClearedBanner") ~= msg then q:SetAttribute("ClearedBanner", msg) end end
			end
			if g and not g:GetAttribute("Open") then setGate(id, true) end
			if not clearedAnnounced[id] and restoredCleared[id] then clearedAnnounced[id] = true end
			if not clearedAnnounced[id] then
				clearedAnnounced[id] = true
				local nextDef = ZoneMap.Def.Next and Defs.Get(ZoneMap.Def.Next)
				local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if hrp then Battle.Text(hrp.Position + Vector3.new(0, 4, 0), nextDef and ("AREA CLEARED — the gate to " .. nextDef.Name .. " is open") or "AREA CLEARED — CAMPAIGN COMPLETE", Color3.fromRGB(150, 240, 130)) end
				-- (a party: 75% of the pay each, and the front counts as cleared in every member's campaign)
				Kit.Pay(250, "Area cleared")
				for _, q in Kit.Each() do pcall(Profiles.CampaignCleared, q, id); Stage.MarkCleared(q, mapOf(id)) end
			end
			-- walked through the open gate
			local trig = g and g:FindFirstChild("Trigger")
			-- (in a party, any member walking through the gate takes the whole party on)
			local hrps = {}
			for _, q in Kit.Each() do local h = q.Character and q.Character:FindFirstChild("HumanoidRootPart"); if h then table.insert(hrps, h) end end
			-- after the last WW2 front: the Korean War, for commanders with 5 rebirths (once its areas exist)
			local nextId = ZoneMap.Def.Next
			if not nextId and Defs.NextFor then nextId = Defs.NextFor(ZoneMap.Def.Id or id, player:GetAttribute("Rebirths") or 0) end
			if trig and nextId then
				for _, hrp in hrps do
					local l = trig.CFrame:PointToObjectSpace(hrp.Position)
					if math.abs(l.X) < trig.Size.X / 2 and math.abs(l.Y) < trig.Size.Y / 2 + 4 and math.abs(l.Z) < trig.Size.Z / 2 then
						goTo(nextId, true)
						break
					end
				end
			end
		else
			for _, q in Kit.Each() do if q:GetAttribute("ClearedBanner") then q:SetAttribute("ClearedBanner", nil) end end
		end
	end
end
return true
