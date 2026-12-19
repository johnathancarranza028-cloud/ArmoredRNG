--[[
	MenuClient.DigInCard - the DIG IN card's status line on the DEFENSIVE tab (dig-in defences slice 1, 14 Dec 2026).
	MenuClient is at the script size cap: it calls Row() once per refresh for the DigIn row and keeps the rest of its
	generic card (name, blurb, price, PLACE button, which starts placing through PlayerGui.SupportTarget).
	  Row(r, txt, blocked) -> txt, blocked    "3 / 8 standing · 1 / 2 teams out" and why it's blocked, if it is
	Also, each refresh (v2339 review, 14 Dec): the blurb and the button speak the player's controls as they are now
	("Press E" was shown to phone and pad players, and the button kept "[E]" after a switch), and a frozen site's
	SEND SAPPERS sits on the card beside DIG IN, so a tap or the pad reaches it without the billboard over the site.
]]
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local S = require(SQ:WaitForChild("Support"))
local Ranks = require(SQ:WaitForChild("Ranks"))
local Input = require(SQ:WaitForChild("InputMode"))
local Cmd = SQ:WaitForChild("SupportCmd")
local C = {}
local function blurbFor(d)
	local t = d.Blurb
	if Input.Gamepad() then
		t = t:gsub("Pick DIG IN, then E changes it while placing", "Pick DIG IN, then " .. Input.Pad("Y") .. " changes it while placing")
		t = t:gsub("hold right%-click and drag to turn it", "turn it with " .. Input.Pad("LB") .. " / " .. Input.Pad("RB"))
	elseif Input.Mode() == "Touch" then
		t = t:gsub("Pick DIG IN, then E changes it while placing", "Tap DIG IN, then TYPE to change it")
		t = t:gsub("hold right%-click and drag to turn it", "tap the spot, then turn it with the TURN buttons")
	end
	return t
end
-- your first frozen site that can still take a team: { Id, Wait } (Wait: seconds until it can)
local function frozen()
	-- (the battle's folder: DigIn_<BattleId>, the host's id in a party - a guest looked for DigIn_<his own id>, never
	--  found it and never got SEND SAPPERS on the card; Slice 2 fix, 14 Dec 2026. The Owner check keeps it his own)
	local f = workspace:FindFirstChild("DigIn_" .. tostring(player:GetAttribute("BattleId") or player.UserId))
	if not f then return nil end
	for _, m in f:GetChildren() do
		local ra = m:GetAttribute("ResendAt") or 0
		if m:GetAttribute("State") == "NoTeam" and ra > 0 and m:GetAttribute("Owner") == player.UserId then
			return { Id = m:GetAttribute("SiteId"), Wait = math.max(0, math.ceil(ra - workspace:GetServerTimeNow())) }
		end
	end
	return nil
end
local function cardBits(r, d)
	local c = r.Button and r.Button.Parent
	if not c then return end
	if not r.DigBlurb then
		for _, l in c:GetChildren() do
			if l:IsA("TextLabel") and l.TextYAlignment == Enum.TextYAlignment.Top and l.Size.Y.Offset >= 80 then r.DigBlurb = l end
		end
	end
	if r.DigBlurb then local t = blurbFor(d); if r.DigBlurb.Text ~= t then r.DigBlurb.Text = t end end
	-- (the blurb ran past the bottom of its 100-stud box, under the status line, on every screen, owner 16 Dec
	--  2026: it's shorter now, and shrinks to fit - down to 9 - whatever the controls' wording makes it)
	if r.DigBlurb and not r.DigBlurb:FindFirstChild("Fit") then
		local f = Instance.new("UITextSizeConstraint"); f.Name = "Fit"; f.MaxTextSize = 12; f.MinTextSize = 9; f.Parent = r.DigBlurb
		r.DigBlurb.TextWrapped = true; r.DigBlurb.TextScaled = true
	end
	local lbl = "DIG IN"   -- (no [E]: E only changes the type while placing, owner 16 Dec 2026)
	local fz = frozen()
	if fz and not r.Sappers then
		local s = r.Button:Clone(); s.Name = "DigInSappers"; s.Rotation = 0
		for _, k in s:GetChildren() do if not k:IsA("UICorner") then k:Destroy() end end
		s.Parent = c
		s.Activated:Connect(function()
			local z = frozen()
			if z and z.Wait <= 0 then Cmd:FireServer("DigInSite", "Resend", z.Id) end
		end)
		r.Sappers = s
	end
	if r.Sappers then
		r.Sappers.Visible = fz ~= nil
		if fz then
			r.Sappers.Text = fz.Wait > 0 and ("SAPPERS IN " .. fz.Wait .. " s") or "SEND SAPPERS"
			r.Sappers.BackgroundColor3 = fz.Wait > 0 and Color3.fromRGB(70, 66, 58) or Color3.fromRGB(120, 92, 40)
			r.Sappers.AutoButtonColor = fz.Wait <= 0
		end
	end
	-- (DIG IN takes the left half while SEND SAPPERS shows, the whole width otherwise)
	local half = fz ~= nil
	r.Button.Size = half and UDim2.new(0.5, -13, 0, 30) or UDim2.new(1, -20, 0, 30)
	if r.Sappers then r.Sappers.Size = UDim2.new(0.5, -13, 0, 30); r.Sappers.Position = UDim2.new(0.5, 3, 0, r.Button.Position.Y.Offset) end
	if r.Button.Text ~= lbl then r.Button.Text = lbl end
end
function C.Row(r, txt, blocked)
	local d = S.ById.DigIn
	pcall(cardBits, r, d)
	local own = player:GetAttribute("N_DigIn") or 0
	local party = player:GetAttribute("N_DigInParty") or 0
	local cap = Ranks.MaxFor(d, player:GetAttribute("Rebirths") or 0, player:GetAttribute("PartySize")) or d.Max
	local teams = player:GetAttribute("DigInTeams") or 0
	local line = string.format("%d / %d standing  ·  %d / 2 sapper teams out", own, d.Max, teams)
	if cap > d.Max then line ..= string.format("  ·  party %d / %d", party, cap) end
	-- (the generic checks before this one: Manpower, nation, weather, locks - keep what they said if they blocked
	--  it; but not its own "n / 8 out" count, which is the party's N_DigIn under another name and hid this line at
	--  8 / 8, Play 14 Dec)
	if blocked and not txt:match("^%d+ / %d+ out") then return txt, true end
	if own >= d.Max then return line .. "  ·  limit reached", true end
	if party >= cap then return line .. "  ·  party limit reached", true end
	if teams >= 2 then return line .. "  ·  both teams busy", true end
	return line, false
end
return C
