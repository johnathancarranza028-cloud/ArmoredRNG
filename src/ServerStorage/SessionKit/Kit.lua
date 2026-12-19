--[[
	Kit — the context of one player's private battle ("session"). SessionManager clones ServerStorage.SessionKit
	for every player who joins; every module in the clone requires its siblings, so each player gets their own
	enemies, zone captures, area and campaign, while the shared world (maps, everyone's tanks) stays shared.
	  Kit.Player / Kit.UserId        whose session this is
	  Kit.U / Kit.I / Kit.R          this session's collision groups: units, infantry, ray/overlap queries
	                                 (sessions' groups never touch each other, so shots and sight lines pass
	                                 straight through other players' enemies)
	  Kit.RP() / Kit.OP()            RaycastParams / OverlapParams already in the session's query group
	  Kit.A(name)                    per-player attribute name on shared instances (zone Owner, Capture...)
	  Kit.Area                       the area this session is fighting in (kept by the session's ZoneMap)
	  Kit.Alive() / Kit.Bind(sig, fn) loops and long-lived connections stop when the player leaves
]]
local Players = game:GetService("Players")
local folder = script.Parent
local Kit = {}
Kit.UserId = folder:GetAttribute("UserId")
Kit.Player = Players:GetPlayerByUserId(Kit.UserId)
Kit.Slot = folder:GetAttribute("Slot")
Kit.U, Kit.I, Kit.R = "U" .. Kit.Slot, "I" .. Kit.Slot, "R" .. Kit.Slot
Kit.Area = folder:GetAttribute("Area")
Kit.Folder = folder
local stopped = false
function Kit.Alive() return not stopped and folder.Parent ~= nil and Kit.Player ~= nil and Kit.Player.Parent ~= nil end
local binds = {}
function Kit.Bind(signal, fn)
	local c = signal:Connect(function(...) if Kit.Alive() then fn(...) end end)
	table.insert(binds, c)
	return c
end
function Kit.Stop()
	stopped = true
	for _, c in binds do c:Disconnect() end
	table.clear(binds)
end
function Kit.RP() local r = RaycastParams.new(); r.CollisionGroup = Kit.R; return r end
function Kit.OP() local o = OverlapParams.new(); o.CollisionGroup = Kit.R; return o end
function Kit.A(name) return name .. "_" .. Kit.UserId end

-- ---------- the party (co-op) ----------
-- A session is one battle. Its leader (Kit.Player) owns it - the map copy, enemies and zones are all named
-- after the leader - and up to two party members (PartyServer) can fight in it with him: each brings his own
-- platoon (the 6-tank platoon split between them, Kit.TankCap), and everything the battle tells its players
-- (effects, feed lines, banners) goes to all of them.
Kit.Members = { Kit.Player }
Kit.MembersChanged = Instance.new("BindableEvent")   -- (player, joined: boolean)
-- tanks each member may field: the platoon shared out (solo 6, two 3 each, three 2 each)
Kit.PARTY_CAP = { 6, 3, 2 }
function Kit.TankCap() return Kit.PARTY_CAP[Kit.TestSize or #Kit.Members] or 2 end
function Kit.IsMember(p)
	for _, q in Kit.Members do if q == p then return true end end
	return false
end
function Kit.AddMember(p)
	if Kit.IsMember(p) then return end
	table.insert(Kit.Members, p)
	p:SetAttribute("BattleId", Kit.UserId)
	Kit.MembersChanged:Fire(p, true)
end
function Kit.RemoveMember(p)
	for i, q in Kit.Members do
		if q == p and q ~= Kit.Player then
			table.remove(Kit.Members, i)
			if p.Parent then p:SetAttribute("BattleId", nil) end
			Kit.MembersChanged:Fire(p, false)
			return
		end
	end
end
-- everyone in this battle who's still in the game
function Kit.Each()
	local out = {}
	for _, q in Kit.Members do if q.Parent then table.insert(out, q) end end
	return out
end
function Kit.FireAll(remote, ...)
	for _, q in Kit.Each() do remote:FireClient(q, ...) end
end
-- whose unit this is (a member's tank carries Owner = his UserId); anything else counts as the leader's
function Kit.OwnerOf(u)
	local m = u and (u.Model or u)
	local id = typeof(m) == "Instance" and m:GetAttribute("Owner")
	local p = id and Players:GetPlayerByUserId(id)
	if p and Kit.IsMember(p) then return p end
	return Kit.Player
end
-- every member's platoon folder (workspace.Squads.<Name>)
function Kit.SquadFolders()
	local sq = workspace:FindFirstChild("Squads")
	local out = {}
	if not sq then return out end
	for _, q in Kit.Each() do local f = sq:FindFirstChild(q.Name); if f then table.insert(out, f) end end
	return out
end
-- every member's tank models
function Kit.AllTanks()
	local out = {}
	for _, f in Kit.SquadFolders() do for _, t in f:GetChildren() do table.insert(out, t) end end
	return out
end
-- this battle's own vehicles and guns on our side that aren't a platoon: called-in support tanks, the Advance's
-- tanks, the assault carriers and the emplaced AT guns (workspace.Squads._Support_<id>, like _SupportAA_ and
-- _Axis_). Under Squads so the client's tank code (turret and gun motors, tracks, track marks, engine audio,
-- recoil, crews, damage) runs on them; they lived in workspace.Support_<id> before 16 Dec 2026 and never moved
-- a turret. MG nests and towed AA guns are still in workspace.Support_<id>.
function Kit.SupportUnits()
	local sq = workspace:FindFirstChild("Squads")
	if not sq then sq = Instance.new("Folder"); sq.Name = "Squads"; sq.Parent = workspace end
	local f = sq:FindFirstChild("_Support_" .. Kit.UserId)
	if not f then f = Instance.new("Folder"); f.Name = "_Support_" .. Kit.UserId; f.Parent = sq end
	return f
end
-- Studio testing only: ServerStorage.Sessions.S_<id>.PartyTest:Invoke("Cap", n) pretends the party is n strong
-- (the platoon share recounts), Invoke("Cap", nil) puts it back
if game:GetService("RunService"):IsStudio() then
	local bf = Instance.new("BindableFunction"); bf.Name = "PartyTest"; bf.Parent = folder
	bf.OnInvoke = function(action, n)
		if action == "Cap" then
			Kit.TestSize = n
			Kit.MembersChanged:Fire(Kit.Player, nil)
			return Kit.TankCap()
		end
	end
end
-- battle pay: solo, the whole of it; in a party EVERY member gets 75% of it into his own Supplies (each spends
-- his own as he likes)
Kit.PARTY_PAY = 0.75
function Kit.PayShare() return #Kit.Each() > 1 and Kit.PARTY_PAY or 1 end
-- MANPOWER: the battle resource support is called in with (Squads.Support.MANPOWER) - per member, never saved,
-- refills by itself (SupportServer) and with everything the battle pays (a tenth of the Supplies)
local MPC
local function mpc() MPC = MPC or require(game.ReplicatedStorage.Squads.Support).MANPOWER; return MPC end
function Kit.AddManpower(q, n)
	if not (q and q.Parent) or not n or n == 0 then return end
	local c = mpc()
	-- (the British Army sub-campaign's reward raises the ceiling: player attribute MPBonus)
	local mx = c.Max + (q:GetAttribute("MPBonus") or 0)
	q:SetAttribute("ManpowerMax", mx)
	local v = math.clamp((q:GetAttribute("Manpower") or 0) + n, 0, mx)
	q:SetAttribute("Manpower", math.floor(v * 10 + 0.5) / 10)
end
function Kit.SpendManpower(q, n)
	local have = q and q:GetAttribute("Manpower") or 0
	if have < n then return false end
	q:SetAttribute("Manpower", math.floor((have - n) * 10 + 0.5) / 10)
	return true
end
function Kit.ResetManpower(q)
	if not (q and q.Parent) then return end
	local c = mpc()
	local bonus = q:GetAttribute("MPBonus") or 0
	q:SetAttribute("ManpowerMax", c.Max + bonus)
	q:SetAttribute("Manpower", c.Start + bonus)
end
function Kit.Pay(n, why)
	if not n or n <= 0 then return end
	local P = require(game.ServerStorage.Profiles)
	local k = Kit.PayShare()
	for _, q in Kit.Each() do
		pcall(P.Award, q, math.max(1, math.floor(n * k + 0.5)), why)
		pcall(Kit.AddManpower, q, math.max(1, math.floor(n / mpc().PayDiv + 0.5)))
	end
end
function Kit.SetAll(attr, value)
	for _, q in Kit.Each() do q:SetAttribute(attr, value) end
end
-- other session systems can send the platoon somewhere: Kit.Order:Fire(zoneIndex)
Kit.Order = Instance.new("BindableEvent")
-- a knocked-out tank came back from repairs: Kit.Respawned.Event(unitIndex)
Kit.Respawned = Instance.new("BindableEvent")
function Kit.AreaFolder() return workspace.Areas:FindFirstChild(Kit.Area or "") end
-- this player's private copy of a breakable map folder (Buildings, Barricades, Props, Dressing, Nature, ExitGate):
-- AreaStage clones them per player as "<name>_<UserId>", in this session's collision group, and every other
-- client hides them — so what you blow up only ever changes your own map.
function Kit.Map(name)
	local a = Kit.AreaFolder()
	return a and (a:FindFirstChild(name .. "_" .. Kit.UserId) or a:FindFirstChild(name))
end
-- loose debris, craters, chunks from this player's battle (hidden on every other client too)
function Kit.Junk()
	local a = Kit.AreaFolder() or workspace
	local n = "Junk_" .. Kit.UserId
	local f = a:FindFirstChild(n)
	if not f then f = Instance.new("Folder"); f.Name = n; f.Parent = a end
	return f
end
return Kit
