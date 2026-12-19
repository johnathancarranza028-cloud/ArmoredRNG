--[[ MenuClient.UnitCard: the HQ > OFFENSIVE cards of the support units (infantry groups, support tanks) once
	some are out. (MenuClient is at its size limit: this is its own child, like DigInCard.)

	16 Dec 2026, owner: "they just dont move after i select defend an area". The card had two buttons, FOLLOW
	TANKS and DEFEND A POINT, and both always BOUGHT another unit; only at the most of that kind did a press
	re-order the ones out - and there the cooldown and Manpower greyed it out and the server refused it. So the
	units out never moved. Now, with any out:
	  FOLLOW / DEFEND   order every unit of that kind out (free; DEFEND picks the spot first) - SupportCmd "Order"
	  +1 MORE           calls in another, who joins their order (Manpower and cooldown as before) - "Use" "Join"
	The status line says how many are out and what they're doing. The server keeps the count and the order in
	player attributes U_<id> / UO_<id> (Events).
]]
local M = {}
local player = game:GetService("Players").LocalPlayer
local Cmd = game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("SupportCmd")
local GREY = Color3.fromRGB(70, 70, 64)
local RED = Color3.fromRGB(150, 66, 50)

local function out(d) return player:GetAttribute("U_" .. d.Id) or 0 end
-- FOLLOW pressed: true when it was an order to the ones out (MenuClient then does nothing else)
function M.Follow(d)
	if out(d) <= 0 then return false end
	Cmd:FireServer("Order", d.Id)
	return true
end
-- DEFEND pressed: the menu closes and the spot is picked as for a call-in (SupportClient), but sent as an order
function M.Defend(d, closeWin)
	if out(d) <= 0 then return false end
	if closeWin then closeWin() end
	local ev = player.PlayerGui:FindFirstChild("SupportTarget")
	if ev then ev:Fire(d.Id, "Order") end
	return true
end

-- the card's bottom row: FOLLOW TANKS | DEFEND A POINT with none out; FOLLOW | DEFEND | +1 MORE with some out
local function setup(r)
	if r.More then return end
	local fb, b = r.Button2, r.Button
	r.Orig = { fb.Size, fb.Position, b.Size, b.Position, fb.Text, b.Text }
	local more = fb:Clone()
	more.Name = "MoreUnits"; more.Text = "+1 MORE"; more.Visible = false
	more.Size = UDim2.fromOffset(79, 30); more.Position = UDim2.fromOffset(166, 158)
	more.Parent = fb.Parent
	more.Activated:Connect(function()
		if more:GetAttribute("Blocked") then
			r.Status.TextColor3 = Color3.fromRGB(255, 90, 70)
			task.spawn(function()
				for k = 1, 6 do more.Rotation = (k % 2 == 0) and 3 or -3; task.wait(0.04) end
				more.Rotation = 0
			end)
			return
		end
		Cmd:FireServer("Use", r.Def.Id, nil, nil, "Join")
	end)
	r.More = more
end
local function layout(r, n, canMore)
	local fb, b, o = r.Button2, r.Button, r.Orig
	local three = n > 0 and canMore
	if three then
		fb.Size = UDim2.fromOffset(72, 30); fb.Position = UDim2.fromOffset(10, 158)
		b.Size = UDim2.fromOffset(72, 30); b.Position = UDim2.fromOffset(88, 158)
	else
		fb.Size, fb.Position, b.Size, b.Position = o[1], o[2], o[3], o[4]
	end
	fb.Text = n > 0 and "FOLLOW" or o[5]
	b.Text = n > 0 and "DEFEND" or o[6]
	r.More.Visible = three
end

-- refresh (every half second while the card is open): returns the status text and whether FOLLOW / DEFEND are
-- greyed out - never, with some out: an order is free
function M.Row(r, txt, blocked)
	local d = r.Def
	if not (r.Button2 and r.Button) then return txt, blocked end
	setup(r)
	local n, mx = out(d), d.Max or 4
	layout(r, n, n < mx)
	if n <= 0 then return txt, blocked end
	local more = r.More
	more:SetAttribute("Blocked", blocked)
	more.BackgroundColor3 = blocked and GREY or RED
	more.AutoButtonColor = not blocked
	local ord = player:GetAttribute("UO_" .. d.Id)
	local s = string.format("%d / %d out · %s", n, mx, (ord == nil or ord == "") and "following your tanks" or ("holding " .. ord))
	if n < mx and blocked then
		local cd = txt:match("ready in %d+ s")
		s ..= "  ·  +1 " .. (cd or ("needs " .. d.Cost .. " MP"))
	end
	return s, false
end

return M
