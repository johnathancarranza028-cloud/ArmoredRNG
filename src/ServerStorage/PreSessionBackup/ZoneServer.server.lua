-- ZoneServer: territory capture in the ACTIVE area ("Allied" = the player's side, whatever nation that is). Units that were ordered into a zone (State Moving/Holding) capture it over time.
local ZoneMap = require(game.ReplicatedStorage.Squads.ZoneMap)
local Battle = require(game.ServerStorage.Combat.Battle)
local CAPTURE_TIME = 10     -- seconds for one tank to take a zone (more tanks = faster)
local DECAY = 0.05          -- capture progress lost per second when nobody is capturing
local RED, GREEN = Color3.fromRGB(176, 42, 36), Color3.fromRGB(70, 150, 62)
local squads = workspace:WaitForChild("Squads")

local function paint(i: number)
	local m = ZoneMap.ZoneModel(i)
	if not m or m:GetAttribute("Home") then return end
	local owner, c = m:GetAttribute("Owner"), m:GetAttribute("Capture") or 0
	local flag, foot, pole = m:FindFirstChild("Flag"), m:FindFirstChild("Foot"), m:FindFirstChild("Pole")
	if not (flag and pole) then return end
	local base = m.Anchor.Position
	-- enemy flag lowers as capture grows; ours rises past the halfway point
	local green = owner == "Allied" or c >= 0.5
	local h = owner == "Allied" and 1 or (c < 0.5 and 1 - c * 2 or (c - 0.5) * 2)
	flag.Color = green and GREEN or RED
	if foot then foot.Color = owner == "Allied" and GREEN or RED end
	-- the height itself is animated on each client (FlagClient) from the FlagH attribute: smooth, no 4 Hz steps
	m:SetAttribute("FlagH", h)
	if not m:GetAttribute("FlagInit") then
		m:SetAttribute("FlagInit", true)
		flag.CFrame = CFrame.new(base + Vector3.new(1.75, 2.8 + 6 * h, 0))
	end
end
for i = 1, ZoneMap.Count do paint(i) end
-- capture pay: the first point taken in an area is worth 100 Supplies, every one after it 50 more than the last
local CAPTURE_PAY, CAPTURE_STEP = 100, 50
local captures = 0
ZoneMap.Changed:Connect(function() captures = 0; for i = 1, ZoneMap.Count do paint(i) end end)

local last = os.clock()
while true do
	task.wait(0.25)
	local now = os.clock(); local dt = now - last; last = now
	local counts = {}
	for _, sq in squads:GetChildren() do
		for _, u in sq:GetChildren() do
			local st = u:GetAttribute("State")
			if (st == "Moving" or st == "Holding") and u.PrimaryPart then
				local z = ZoneMap.ZoneAt(u.PrimaryPart.Position)
				if z > 0 then counts[z] = (counts[z] or 0) + 1 end
			end
		end
	end
	-- enemy infantry still in a zone contest it: no capture until they're cleared
	local axis = {}
	for sol in Battle.Soldiers do
		if not sol.Dead and sol.Root then
			local z = ZoneMap.ZoneAt(sol.Root.Position)
			if z > 0 then axis[z] = (axis[z] or 0) + 1 end
		end
	end
	for i = 1, ZoneMap.Count do
		local m = ZoneMap.ZoneModel(i)
		if m and not m:GetAttribute("Home") then
			local enemies = axis[i] or 0
			m:SetAttribute("Enemies", enemies)
			m:SetAttribute("Contested", enemies > 0 and (counts[i] or 0) > 0)
			local mine = counts[i] or 0
			local n = enemies > 0 and 0 or mine
			local rate = 1
			if enemies > 0 and mine > 0 then
				-- outnumbered two-to-one, the defenders' grip slips: slow capture; otherwise it holds
				if mine >= enemies * 2 then n = mine; rate = 0.35 else n = -1 end
			end
			m:SetAttribute("Units", n)
			if m:GetAttribute("Owner") ~= "Allied" then
				local c = m:GetAttribute("Capture") or 0
				local nc
				if n > 0 then nc = c + rate * dt / CAPTURE_TIME * math.min(1 + 0.25 * (n - 1), 2)
				elseif n < 0 then nc = c   -- contested: progress holds
				else nc = math.max(0, c - DECAY * dt) end
				if nc >= 1 then
					m:SetAttribute("Owner", "Allied"); m:SetAttribute("Capture", 1)
					local pay = CAPTURE_PAY + CAPTURE_STEP * captures
					captures += 1
					require(game.ServerStorage.Profiles).AwardAll(pay, (m:GetAttribute("DisplayName") or "Zone") .. " captured")
				else
					m:SetAttribute("Capture", nc)
				end
				if nc ~= c then paint(i) end
			end
		end
	end
end
