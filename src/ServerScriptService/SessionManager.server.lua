--[[
	SessionManager — every player fights their own war. When someone joins, ServerStorage.SessionKit is cloned
	for them (ServerStorage.Sessions.S_<UserId>) and started: their own campaign area, enemies, zone captures,
	tutorial and platoon. Players see each other's tanks, but never each other's enemies (separate folders,
	hidden on every other client by SessionView) and can't affect them (separate collision groups: shots and
	sight lines pass straight through other players' battles). Leaving tears the session down.
]]
local Players = game:GetService("Players")
local PS = game:GetService("PhysicsService")
local Profiles = require(game.ServerStorage.Profiles)
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local Stage = require(game.ServerStorage.AreaStage)
local KitSrc = game.ServerStorage:WaitForChild("SessionKit")
local Sessions = game.ServerStorage:FindFirstChild("Sessions") or Instance.new("Folder")
Sessions.Name = "Sessions"; Sessions.Parent = game.ServerStorage
local sq = workspace:FindFirstChild("Squads") or Instance.new("Folder"); sq.Name = "Squads"; sq.Parent = workspace
local MAX_SESSIONS = 6
local RUN = { "AreaServer", "SquadServer", "EnemyServer", "ZoneServer", "ArmourServer", "TutorialServer", "SupportServer", "Reinforcements", "Events", "Recovery", "TreeFell", "BalanceLog" }

-- ---------- collision groups ----------
local function reg(g) pcall(function() PS:RegisterCollisionGroup(g) end) end
for _, g in { "Units", "Infantry", "Characters", "TroopPassable", "Debris", "Small", "NoGoVolume", "InfantryRail" } do reg(g) end
PS:CollisionGroupSetCollidable("Units", "Units", false)
PS:CollisionGroupSetCollidable("Units", "Characters", false)
PS:CollisionGroupSetCollidable("Units", "TroopPassable", false)
local made = {}
local function groups(k)
	local U, I, R = "U" .. k, "I" .. k, "R" .. k
	if not made[k] then
		for _, g in { U, I, R } do reg(g) end
		made[k] = true
	end
	local base = { [U] = "Units", [I] = "Infantry", [R] = "Default" }
	local all = {}
	for _, g in PS:GetRegisteredCollisionGroups() do table.insert(all, g.name) end
	for mine, from in base do
		for _, g in all do
			local other = g:match("^[UIR](%d+)$")
			if other then
				local ok = false
				if tonumber(other) == k then
					local gb = ({ U = "Units", I = "Infantry", R = "Default" })[g:sub(1, 1)]
					ok = PS:CollisionGroupsAreCollidable(from, gb)
				end
				PS:CollisionGroupSetCollidable(mine, g, ok)
			else
				PS:CollisionGroupSetCollidable(mine, g, PS:CollisionGroupsAreCollidable(from, g))
			end
		end
	end
	-- nobody bumps into enemies they can't see (other players' soldiers); the window rails still hold infantry
	PS:CollisionGroupSetCollidable(I, "Characters", false)
	PS:CollisionGroupSetCollidable(I, "InfantryRail", true)
	return U, I, R
end

-- ---------- sessions ----------
local live = {}      -- player -> { Folder, Kit, Slot }
local slotOf = {}
local function freeSlot()
	for k = 1, MAX_SESSIONS do if not slotOf[k] then return k end end
end
local function start(p)
	local t0 = os.clock()
	-- (20 s, or as long as Profiles is waiting for the player's last server to free their profile: ProfileWait)
	while p.Parent and not p:GetAttribute("ProfileLoaded") and (os.clock() - t0 < 20 or p:GetAttribute("ProfileWait")) and os.clock() - t0 < 240 do task.wait(0.2) end
	if not p.Parent or live[p] then return end
	local k = freeSlot()
	if not k then p:Kick("This server is full (" .. MAX_SESSIONS .. " commanders). Please join another one.") return end
	slotOf[k] = p
	groups(k)
	local area = Profiles.Flag(p, "LastArea")
	-- Studio test hook (never runs in a live server): workspace attribute StudioStartArea = area id to start in,
	-- StudioGive = comma-separated tank ids handed over first, StudioSlots = platoon size
	if game:GetService("RunService"):IsStudio() and workspace:GetAttribute("StudioStartArea") then
		area = workspace:GetAttribute("StudioStartArea")
		if workspace:GetAttribute("StudioSlots") then Profiles.Admin(p, "Slots", workspace:GetAttribute("StudioSlots")) end
		for id in string.gmatch(workspace:GetAttribute("StudioGive") or "", "[^,%s]+") do Profiles.AdminGive(p, id) end
	end
	if not (area and Defs.Get(area) and Stage.Model(area)) then area = "Pacific" end
	p:SetAttribute("BattleSlot", k)      -- AreaStage builds this player's private map copy in group R<k>
	Stage.Enter(p, area)
	p:SetAttribute("Area", Defs.MapOf and Defs.MapOf(area) or area)
	p:SetAttribute("Campaign", area)
	local f = KitSrc:Clone()
	f.Name = "S_" .. p.UserId
	f:SetAttribute("UserId", p.UserId); f:SetAttribute("Slot", k); f:SetAttribute("Area", area)
	f.Parent = Sessions
	local Kit = require(f.Kit)
	require(f.ZoneMap)
	live[p] = { Folder = f, Kit = Kit, Slot = k }
	for _, name in RUN do
		task.spawn(function()
			local ok, err = pcall(require, f[name])
			if not ok and Kit.Alive() then warn("[Session " .. p.Name .. "] " .. name .. ": " .. tostring(err)) end
		end)
	end
	print(string.format("[Session] %s started in %s (slot %d)", p.Name, area, k))
end
local stop
local party = {}       -- [player] = the party table he's in: { Leader = p, Members = { p, ... } }
local function stopOwn(p)
	local s = live[p]
	live[p] = nil
	for k, q in slotOf do if q == p then slotOf[k] = nil end end
	if s then
		pcall(s.Kit.Stop)
		local e = workspace:FindFirstChild("Enemies_" .. p.UserId); if e then e:Destroy() end
		local a = sq:FindFirstChild("_Axis_" .. p.UserId); if a then a:Destroy() end
		-- (his support: called-in tanks and AT guns, AA half-tracks, the ARV, MG nests and AA guns, dug-in cover -
		--  nothing else removes them, so they stood on in the world without their session, 16 Dec 2026)
		for _, n in { "_Support_", "_SupportAA_", "_Recovery_" } do local f = sq:FindFirstChild(n .. p.UserId); if f then f:Destroy() end end
		for _, n in { "Support_", "DigIn_" } do local f = workspace:FindFirstChild(n .. p.UserId); if f then f:Destroy() end end
		local mine = sq:FindFirstChild(p.Name); if mine then mine:Destroy() end
		s.Folder:Destroy()
	end
	Stage.Leave(p)
end

-- ---------- parties (co-op: up to 3 commanders in one battle) ----------
-- The leader's battle is the party's battle. A member who joins has his own battle shut down and fights in
-- the leader's (SessionKit Kit.AddMember: his platoon comes along, the platoon shared out 3 + 3 / 2 + 2 + 2).
-- Leaving the party (or being removed by the leader) starts his own battle again, where he left off. If the
-- leader leaves the party or the game, the party breaks up and everyone goes back to their own battle.
--   Squads.Party (RemoteEvent)  client -> server: "Invite", player | "Accept", inviter | "Decline", inviter |
--                                                  "Leave" | "Kick", player
--                               server -> client: "Invite", inviter | "State", { Leader = id, Members = { ids } } |
--                                                  "Notice", text
local PARTY_MAX = 3
local INVITE_T = 30
local PartyRE = game.ReplicatedStorage.Squads:FindFirstChild("Party") or Instance.new("RemoteEvent")
PartyRE.Name = "Party"; PartyRE.Parent = game.ReplicatedStorage.Squads
local invites = {}     -- [target] = { [inviter] = expiry }
local function notice(p, t) if p.Parent then PartyRE:FireClient(p, "Notice", t) end end
local function publish(pt)
	local ids = {}
	for _, q in pt.Members do table.insert(ids, q.UserId) end
	for _, q in pt.Members do
		if q.Parent then
			PartyRE:FireClient(q, "State", { Leader = pt.Leader.UserId, Members = ids })
			q:SetAttribute("PartyLeader", pt.Leader.UserId)
			-- (party size: defences go further, crates are cheaper, pay is shared - Ranks / TankCatalog / Kit.Pay)
			q:SetAttribute("PartySize", #pt.Members)
		end
	end
end
local function clearState(p)
	if not p.Parent then return end
	p:SetAttribute("PartyLeader", nil)
	p:SetAttribute("PartySize", nil)
	PartyRE:FireClient(p, "State", nil)
end
local function inTutorial(p)
	local d = Defs.Get(p:GetAttribute("Campaign") or "")
	return d and d.Tutorial
end
-- a member out of the leader's battle and back into his own
local function leaveParty(p, why, quitting)
	local pt = party[p]
	if not pt then return end
	party[p] = nil
	local i = table.find(pt.Members, p); if i then table.remove(pt.Members, i) end
	local ls = live[pt.Leader]
	if ls and ls.Kit and ls.Kit.RemoveMember then pcall(ls.Kit.RemoveMember, p) end
	live[p] = nil
	clearState(p)
	if why then notice(p, why) end
	if p.Parent and not quitting then p:SetAttribute("BattleSlot", nil); task.spawn(start, p) end
	if #pt.Members <= 1 then
		-- nobody left with the leader: no party
		party[pt.Leader] = nil
		clearState(pt.Leader)
	else
		publish(pt)
	end
end
local function disband(pt, why)
	for _, q in table.clone(pt.Members) do if q ~= pt.Leader then leaveParty(q, why) end end
	party[pt.Leader] = nil
	clearState(pt.Leader)
end
local function joinParty(p, leader)
	local ls = live[leader]
	if not ls or not ls.Kit or ls.Guest then notice(p, "That battle isn't running right now.") return end
	local pt = party[leader]
	if pt and pt.Leader ~= leader then notice(p, leader.DisplayName .. " is in someone else's party now.") return end
	if not pt then pt = { Leader = leader, Members = { leader } }; party[leader] = pt end
	if #pt.Members >= PARTY_MAX then notice(p, "That party is full (" .. PARTY_MAX .. ").") return end
	-- his own battle closes (his saved progress on his own campaign is kept), and he joins the leader's
	if party[p] then leaveParty(p) end
	local own = live[p]
	if own and own.Folder then stopOwn(p) end
	party[p] = pt
	table.insert(pt.Members, p)
	live[p] = { Guest = leader, Kit = ls.Kit, Slot = ls.Slot }
	p:SetAttribute("BattleSlot", ls.Slot)
	ls.Kit.AddMember(p)
	publish(pt)
	for _, q in pt.Members do if q ~= p then notice(q, p.DisplayName .. " joined the party.") end end
	print(string.format("[Party] %s joined %s's battle (%d/%d)", p.Name, leader.Name, #pt.Members, PARTY_MAX))
end
PartyRE.OnServerEvent:Connect(function(p, action, arg)
	if typeof(action) ~= "string" then return end
	local target = typeof(arg) == "Instance" and arg:IsA("Player") and arg.Parent == Players and arg or nil
	if action == "Invite" and target and target ~= p then
		local pt = party[p]
		if pt and pt.Leader ~= p then notice(p, "Only the party leader can invite.") return end
		if pt and #pt.Members >= PARTY_MAX then notice(p, "Your party is full (" .. PARTY_MAX .. ").") return end
		if party[target] then notice(p, target.DisplayName .. " is already in a party.") return end
		if inTutorial(p) then notice(p, "Finish the training before forming a party.") return end
		if inTutorial(target) then notice(p, target.DisplayName .. " is still in training.") return end
		invites[target] = invites[target] or {}
		if (invites[target][p] or 0) > os.clock() then notice(p, "Invite already sent.") return end
		invites[target][p] = os.clock() + INVITE_T
		PartyRE:FireClient(target, "Invite", p)
		notice(p, "Invite sent to " .. target.DisplayName .. ".")
	elseif action == "Accept" and target then
		local exp = invites[p] and invites[p][target]
		if invites[p] then invites[p][target] = nil end
		if not exp or exp < os.clock() then notice(p, "That invite has expired.") return end
		local pt = party[target]
		if pt and pt.Leader ~= target then notice(p, "That party has changed - ask for a new invite.") return end
		-- the inviter is on a front p hasn't reached yet: p can't skip ahead into it - so the inviter, who has
		-- already fought through p's front, comes into p's battle instead (p leads) and they go on together;
		-- once p catches up to where the inviter had got, both campaigns move on as one
		local tFront, pFront = target:GetAttribute("Campaign"), p:GetAttribute("Campaign")
		local tt = Profiles.FrontPos(tFront)
		local pt0 = Profiles.FrontPos(pFront)
		if tt and tt == pt0 and Profiles.NotReached(p, tFront) then
			local tp = party[target]
			if tp and #tp.Members > 1 then
				notice(p, target.DisplayName .. " is further on than you've got - " .. target.DisplayName .. " has to leave their party to come and fight in yours.")
				notice(target, p.DisplayName .. " hasn't reached your front yet. Leave your party to go and fight in " .. p.DisplayName .. "'s battle until they catch up.")
				return
			end
			if party[p] and party[p].Leader ~= p then notice(p, "Leave your party first.") return end
			if tp then party[target] = nil; clearState(target) end
			local fd = Defs.Get(tFront)
			notice(p, target.DisplayName .. " is further on (" .. ((fd and fd.Name) or tFront) .. ") - they join YOUR battle until you catch up. You lead the party.")
			notice(target, p.DisplayName .. " hasn't reached your front yet - you join their battle and lead them up to it. Your own progress is kept.")
			joinParty(target, p)
			return
		end
		if party[p] and party[p].Leader == p then disband(party[p], p.DisplayName .. " joined another party.") end
		joinParty(p, target)
	elseif action == "Decline" and target then
		if invites[p] then invites[p][target] = nil end
		notice(target, p.DisplayName .. " declined your invite.")
	elseif action == "Leave" then
		local pt = party[p]
		if not pt then return end
		if pt.Leader == p then disband(pt, "The party leader broke up the party.")
		else
			leaveParty(p, "You left the party - back to your own battle.")
			for _, q in pt.Members do notice(q, p.DisplayName .. " left the party.") end
		end
	elseif action == "Kick" and target then
		local pt = party[p]
		if not pt or pt.Leader ~= p or party[target] ~= pt or target == p then return end
		leaveParty(target, "You were removed from the party - back to your own battle.")
		for _, q in pt.Members do notice(q, target.DisplayName .. " was removed from the party.") end
	end
end)
function stop(p)
	invites[p] = nil
	for _, t in invites do t[p] = nil end
	local pt = party[p]
	if pt then
		if pt.Leader == p then disband(pt, "The party leader left the game - back to your own battle.")
		else
			leaveParty(p, nil, true)
			for _, q in pt.Members do notice(q, p.DisplayName .. " left the game.") end
		end
	end
	local s = live[p]
	if s and s.Guest then live[p] = nil; Stage.Leave(p) return end
	stopOwn(p)
end
-- ---------- players are bystanders ----------
-- Nothing in the battle ever aims at, or is stopped by, a player's avatar: shells, bullets, sight lines and
-- blast checks all pass straight through someone standing in front of a gun. (CanQuery off = invisible to
-- every raycast; the avatar still walks and collides normally.)
local function bystander(char)
	local function off(d) if d:IsA("BasePart") then d.CanQuery = false end end
	for _, d in char:GetDescendants() do off(d) end
	char.DescendantAdded:Connect(off)
end
local function hookChars(p)
	if p.Character then bystander(p.Character) end
	p.CharacterAdded:Connect(bystander)
end
for _, p in Players:GetPlayers() do hookChars(p) end
Players.PlayerAdded:Connect(hookChars)

-- (an update's hand-over server - ServerUpdate - only passes players straight on: no battle is started there)
local function bounce() return game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 end
Players.PlayerAdded:Connect(function(p) if not bounce() then task.spawn(start, p) end end)
for _, p in Players:GetPlayers() do if not bounce() then task.spawn(start, p) end end
Players.PlayerRemoving:Connect(stop)
