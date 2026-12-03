-- SquadColors: every player gets their own colour (Player attribute SquadColor), so other commanders' tanks can be
-- told apart at a glance - their name tags, antenna pennants and map dots all use it. Your own tanks stay green,
-- selected ones yellow and enemies red, so those colours are never handed out. A colour is freed when its player leaves.
local Players = game:GetService("Players")
local PALETTE = {
	Color3.fromRGB(255, 150, 40),   -- orange
	Color3.fromRGB(70, 150, 255),   -- blue
	Color3.fromRGB(185, 110, 255),  -- violet
	Color3.fromRGB(50, 220, 235),   -- cyan
	Color3.fromRGB(255, 105, 185),  -- pink
	Color3.fromRGB(240, 240, 235),  -- white
	Color3.fromRGB(215, 170, 105),  -- tan
	Color3.fromRGB(120, 120, 255),  -- indigo
}
local taken = {}
local function give(p)
	for i, c in PALETTE do
		if not taken[i] then taken[i] = p; p:SetAttribute("SquadColor", c); p:SetAttribute("SquadColorIx", i) return end
	end
	-- more players than colours: pick one from their user id so it stays the same for them
	p:SetAttribute("SquadColor", PALETTE[p.UserId % #PALETTE + 1])
end
Players.PlayerAdded:Connect(give)
for _, p in Players:GetPlayers() do give(p) end
Players.PlayerRemoving:Connect(function(p)
	local i = p:GetAttribute("SquadColorIx")
	if i and taken[i] == p then taken[i] = nil end
end)
