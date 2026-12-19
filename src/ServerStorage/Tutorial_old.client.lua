-- Tutorial — step-by-step coach for the first area (AreaDefs: Tutorial = true). Each step waits for the
-- player to actually do the thing; the panel can be hidden with H.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local Squads = game.ReplicatedStorage:WaitForChild("Squads")
local ZoneMap = require(Squads:WaitForChild("ZoneMap"))
local pg = player:WaitForChild("PlayerGui")
local ui = pg:WaitForChild("SquadMap", 30)

local gui = Instance.new("ScreenGui"); gui.Name = "Tutorial"; gui.ResetOnSpawn = false; gui.DisplayOrder = 4; gui.Parent = pg
local box = Instance.new("Frame"); box.AnchorPoint = Vector2.new(0, 0); box.Position = UDim2.new(0, 16, 0, 120); box.Size = UDim2.fromOffset(410, 176)
box.BackgroundColor3 = Color3.fromRGB(26, 30, 24); box.BackgroundTransparency = 0.12; box.Visible = false; box.Parent = gui
local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = box
local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(214, 190, 110); st.Thickness = 1.5; st.Parent = box
local head = Instance.new("TextLabel"); head.BackgroundTransparency = 1; head.Position = UDim2.fromOffset(14, 8); head.Size = UDim2.new(1, -28, 0, 22)
head.Font = Enum.Font.GothamBlack; head.TextSize = 15; head.TextXAlignment = Enum.TextXAlignment.Left; head.TextColor3 = Color3.fromRGB(240, 214, 130); head.Parent = box
local body = Instance.new("TextLabel"); body.BackgroundTransparency = 1; body.Position = UDim2.fromOffset(14, 34); body.Size = UDim2.new(1, -28, 1, -56)
body.Font = Enum.Font.Gotham; body.TextSize = 14; body.TextWrapped = true; body.TextXAlignment = Enum.TextXAlignment.Left; body.TextYAlignment = Enum.TextYAlignment.Top
body.TextColor3 = Color3.fromRGB(232, 228, 210); body.Parent = box
local foot = Instance.new("TextLabel"); foot.BackgroundTransparency = 1; foot.Position = UDim2.new(0, 14, 1, -22); foot.Size = UDim2.new(1, -28, 0, 16)
foot.Font = Enum.Font.Gotham; foot.TextSize = 11; foot.TextXAlignment = Enum.TextXAlignment.Left; foot.TextColor3 = Color3.fromRGB(170, 166, 150); foot.Parent = box
foot.Text = "Tutorial  ·  H to hide"
local hidden = false
UIS.InputBegan:Connect(function(i, gp) if not gp and i.KeyCode == Enum.KeyCode.H then hidden = not hidden end end)

local function myUnits()
	local f = workspace:FindFirstChild("Squads") and workspace.Squads:FindFirstChild(player.Name)
	return f and f:GetChildren() or {}
end
local function anyState(s) for _, u in myUnits() do if u:GetAttribute("State") == s then return true end end return false end
local function zoneOwned(id)
	for i, z in ZoneMap.Data.Zones do if z.id == id then return ZoneMap.Owner(i) == "Allied" end end
	return false
end
local function ownedCount() local n = 0; for i, z in ZoneMap.Data.Zones do if not z.home and ZoneMap.Owner(i) == "Allied" then n += 1 end end; return n end
local function attr(k) return ui and ui:GetAttribute(k) end
local base = {}
local function flag(k) return player:GetAttribute(k) == true end
local function garage() return pg:FindFirstChild("Garage") end
local function garageOpen() local g = garage(); return g and g:GetAttribute("Open") == true end
local function garageTab(t) local g = garage(); return g and g:GetAttribute("Open") == true and g:GetAttribute("Tab") == t end
local STEPS = {
	{ "WELCOME TO GUADALCANAL", "You command a single M2A4 light tank — your platoon grows as you earn Supplies. Walk up the beach toward the jungle; your tank follows you while you're in the beachhead.",
		function() return anyState("ToRally") or anyState("AtRally") or anyState("Moving") or anyState("Holding") or flag("Tut_Truck") end },
	{ "THE THEATRE MAP", "Your tanks stop at the rally point and wait for orders. Press M to open the theatre map.",
		function() return attr("MapOpened") or (attr("Orders") or 0) > 0 or flag("Tut_Truck") end },
	{ "FIRST TARGET: A TRUCK", "A Japanese troop truck is parked just behind the first point, Seawall. Open the map (M) and click Seawall to send your M2A4 — the gunner opens fire on his own as soon as he spots it. Destroying it earns 300 Supplies, plus a 400 first-kill bonus.",
		function() return flag("Tut_Truck") end },
	{ "BACK TO THE BEACHHEAD", "Supplies buy a bigger platoon and new tanks. Walk back to the SUPPLY DEPOT at the landing (the crates by the sign) and press E to open the menu — or press T (or the INVENTORY button on the left) anywhere.",
		function() return garageOpen() or flag("Tut_Unlock") or flag("Tut_Slot2") end },
	{ "A BIGGER PLATOON", "Your platoon has one slot. Slots you haven't bought are chained shut: in INVENTORY (T), press +1 TANK on slot #2 to buy it (400).",
		function() return flag("Tut_Unlock") or flag("Tut_Slot2") end },
	{ "OPEN A SUPPLY CRATE", "Now a tank to put in it. Open CRATES (G), pick the Guadalcanal Crate and press OPEN CRATE (300). Tanks you haven't found yet spin past as black silhouettes. Every crate gives you ONE tank, and each copy you own can fill one slot.",
		function() return flag("Tut_Crate") or flag("Tut_Slot2") end },
	{ "YOUR SECOND TANK", "Open INVENTORY (T), select slot #2 and click your new tank to put it there. It rolls out of the beachhead straight away.",
		function() return flag("Tut_Slot2") or flag("Tut_Ambush") end },
	{ "AMBUSH AT SEAWALL", "Enemy armour! A Japanese Chi-Ha has rolled onto Seawall. Send your tank there (M, click Seawall) and see what happens…",
		function() return flag("Tut_AmbushHit") or flag("Tut_Ambush") end },
	{ "KNOCKED OUT", "One shot. A knocked-out tank is towed back and repaired at the beachhead before it can fight again: a LIGHT tank takes 20 seconds, a medium 30, a heavy 45 — watch the timer on its card at the bottom. Losing tanks costs you time.",
		function() return flag("Tut_Respawned") or flag("Tut_Ambush") end },
	{ "PAYBACK", "Repaired — and the crew want revenge. Your tank is heading straight back to Seawall, and the Chi-Ha's gun has jammed. Finish it!",
		function() return flag("Tut_Ambush") end },
	{ "SAVE FOR MORE", "Your first tank kill paid a bonus. Keep earning: every slot you buy (INVENTORY, or UPGRADES (U) → MAIN → Platoon Size) needs a tank from a crate to fill it, and you can only field tanks you own.",
		function() return (attr("Selected") or 0) >= 1 or os.clock() - (base.SaveT or os.clock()) > 9 end, "SaveT" },
	{ "SELECTING TANKS", "Press 1–6 or click a tank to select it; ` selects all. Select TWO tanks now.",
		function() return (attr("Selected") or 0) >= 2 end },
	{ "SPLITTING THE PLATOON", "Right-click the ground inside a bright-red zone (or click it on the map) to send only the selected tanks. A Ha-Go is dug in at Coconut Grove and a Ke-Ni on the Airstrip.",
		function() return (attr("SelOrders") or 0) > (base.SelOrders or 0) end, "SelBase" },
	{ "SLOW ADVANCE", "Press Z for Slow Advance: ordered tanks crawl forward and keep firing, with only a little accuracy lost. Press Z again for a normal advance.",
		function() return attr("Slow") ~= nil end },
	{ "ANGLES AND ARMOUR", "Armour works by angle: a sloped or angled plate is thicker for the shell to cross, and a glancing hit RICOCHETS. Keep your front toward the enemy, never your side.",
		function() return ownedCount() >= 4 end },
	{ "TAKE THE ISLAND", "Capture every point. Broken tracks and engines are fixed in the field; a tank whose gun is knocked out drives itself back to the beachhead for repairs.",
		function() return ZoneMap.Cleared() end },
	{ "ISLAND SECURED", "The gate at the north end is open. Walk through it to ship out to the next front: LENINGRAD, 1941 — where a free T-26 is waiting for you.",
		function() return false end },
}
local step = 0
local function show(k)
	step = k
	local s = STEPS[k]
	if s[4] == "SelBase" then base.SelOrders = attr("SelOrders") or 0 end
	if s[4] == "SaveT" then base.SaveT = os.clock() end
	head.Text = string.format("%d/%d  %s", k, #STEPS, s[1]); body.Text = s[2]
	box.Position = UDim2.new(0, -20, 0, 120)
	TweenService:Create(box, TweenInfo.new(0.4, Enum.EasingStyle.Quint), { Position = UDim2.new(0, 16, 0, 120) }):Play()
end
while true do
	task.wait(0.4)
	local tut = ZoneMap.Def and ZoneMap.Def.Tutorial
	box.Visible = tut and not hidden and step > 0
	if tut then
		if step == 0 then show(1) end
		local s = STEPS[step]
		local guard = 0
		while s and s[3]() and step < #STEPS and guard < #STEPS do
			show(step + 1); s = STEPS[step]; guard += 1
		end
	else
		step = 0
	end
end
