--[[
	GearBuild (dev tool) - runs GearScan over the tank templates and writes the measured running gear onto each
	Track box (Gear, GearX, GearPaint, GearDrive), tags the baked side pieces it replaces (GearMesh = side), and
	lets a KeepTrack model have link tracks again now that its wheels no longer vanish with the baked track.
	B.One(template, opts) -> summary line; B.Run(list?) -> lines. opts.DryRun: measure only.
]]
local B = {}
local G = require(script.Parent.GearScan)
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local REAR_DRIVE = { FT17_Small = true, MatildaII_Small = true, Valentine_Small = true, CharB1_Small = true, CharB1b_Small = true,
	Cromwell_Small = true, BT5_Small = true, BT7_Small = true, M26_Small = true, T26E4_Small = true }
-- what each one really ran on, per side: road wheels, return rollers; Pairs = in two-wheel bogies (the
-- spacing inside a pair is tighter than between pairs); Interleaved = overlapping wheels (Schachtellaufwerk)
local EXP = {
	BT5_Small = { 4, 0 }, BT7_Small = { 4, 0 }, Ferdinand_Small = { 6, 0, Pairs = true }, H39_Small = { 6, 2, Pairs = true },
	HoNi_Small = { 6, 3, Pairs = true }, ISU152_Small = { 6, 3 }, KV1L11_Small = { 6, 3 }, KV2_Small = { 6, 3 }, KV85_Small = { 6, 3, Set = "KV" },
	JgPzIV_Small = { 8, 4, Pairs = true }, PzIV_Small = { 8, 4, Pairs = true }, PzIVF2_Small = { 8, 4, Pairs = true }, PzIVG_Small = { 8, 4, Pairs = true },
	PzIVH_Small = { 8, 4, Pairs = true }, PzIV70_Small = { 8, 4, Pairs = true },
	Jumbo_Small = { 6, 3, Pairs = true, Set = "Sherman" }, Jumbo75_Small = { 6, 3, Pairs = true, Set = "Sherman" }, M10_Small = { 6, 3, Pairs = true }, M36_Small = { 6, 3, Pairs = true },
	M4A1_76W_Small = { 6, 3, Pairs = true }, M7_Small = { 6, 3, Pairs = true },
	M18_Small = { 5, 4 }, M24_Small = { 5, 4 }, M26_Small = { 6, 5 }, T26E4_Small = { 6, 5 }, M3Stuart_Small = { 4, 3, Pairs = true },
	Marder3H_Small = { 4, 1 }, PzIIIJ1_Small = { 6, 3 }, PzIIIL_Small = { 6, 3 }, PzIIIM_Small = { 6, 3 }, StuG_Small = { 6, 3 },
	R35_Small = { 5, 3 }, S35_Small = { 8, 2, Pairs = true }, SU76M_Small = { 6, 3 }, Wespe_Small = { 5, 3 }, ZrinyiII_Small = { 8, 5, Pairs = true },
	PantherA_Small = { 8, 0, Interleaved = true }, PantherG_Small = { 8, 0, Interleaved = true }, PantherSperber_Small = { 8, 0, Interleaved = true },
	Sturmtiger_Small = { 8, 0, Interleaved = true }, MatildaII_Small = { 10, 5, Pairs = true }, CharB1b_Small = { 12, 5, Pairs = true },
	SU100Y_Small = { 8, 4, Pairs = true }, KeNi_Small = { 4, 2, Pairs = true }, PW42_Small = { 4, 0 },
	-- (Bug Audit A1, Dec 2026: the VVSS Shermans whose wheels are one both-sides mesh)
	M4A1_Small = { 6, 3, Pairs = true, Set = "Sherman" }, M4A1DD_Small = { 6, 3, Pairs = true, Set = "Sherman" }, ShermanUK_Small = { 6, 3, Pairs = true, Set = "Sherman" },
	Firefly_Small = { 6, 0, Pairs = true, Set = "Sherman" }, StuGG_Small = { 6, 3, Set = "PzIII" }, StuH42_Small = { 6, 3, Set = "PzIII" },
	Nashorn_Small = { 8, 4, Pairs = true, Set = "PzIV", Bogie = "Leaf" }, PzJgI_Small = { 5, 4 }, Cromwell_Small = { 5, 0 },
}
-- (the suspension to build over a side whose baked suspension went with the hidden side piece)
for _, n in { "StuGG_Small", "StuH42_Small" } do EXP[n].Bogie = "Torsion" end
-- (a model painted against its catalog year: the StuH 42 model is in panzer grey)
EXP.StuH42_Small.Paint = Color3.fromRGB(80, 86, 88)
B.EXP = EXP
-- the layout from what's known when the scan can't be trusted: n wheels along the flat of the bottom run
local function layout(a, pr, e, mirrorFrom)
	local n = #pr.Top
	local L = (n - 1) * pr.Step
	local function at(arr, z) local f = math.clamp((z - pr.Z0) / pr.Step + 1, 1, n); local i = math.floor(f); local j = math.min(i + 1, n); return arr[i] + (arr[j] - arr[i]) * (f - i) end
	local minB = math.huge
	for i = 1, n do minB = math.min(minB, pr.Bot[i]) end
	local fa, fb
	for i = 1, n do if pr.Bot[i] < minB + 0.06 then fa = fa or i; fb = i end end
	local za, zb = pr.Z0 + (fa - 1) * pr.Step, pr.Z0 + (fb - 1) * pr.Step
	local H = 0
	for i = math.floor(n * 0.4), math.floor(n * 0.6) do H = math.max(H, pr.Top[i] - pr.Bot[i]) end
	local cnt = e[1]
	local thk = 0.1
	local road = {}
	if e.Interleaved then
		-- overlapping big wheels: the stations evenly along the run, alternately outer and inner
		local sp = (zb - za) / (cnt - 1 + 1.3)
		local R = math.min(sp * 0.66 * 1.25, (H - 2 * thk) * 0.47)
		local z0 = za + sp * 0.65
		for k = 0, cnt - 1 do
			local z = z0 + k * sp
			table.insert(road, { Kind = "Road", Z = z, Y = at(pr.Bot, z) + thk + R, R = R, DX = (k % 2 == 0) and 0.12 or -0.12 })
		end
	else
		local trust = a and #a.Road >= math.max(2, cnt - 2) and a.Med and a.Med > (H - 2 * thk) * 0.18
		local R = trust and a.Med or (H - 2 * thk) * 0.3
		local first, last = za + R * 0.9, zb - R * 0.9
		if trust then first = math.max(first, a.Road[1].Z); last = math.min(last, a.Road[#a.Road].Z) end
		if e.Pairs and cnt % 2 == 0 then
			local np = cnt / 2
			local g = 2 * R + 0.06
			local span = (last - first) - g
			local step = np > 1 and span / (np - 1) or 0
			for k = 0, np - 1 do
				local c = first + g / 2 + k * step
				for _, z in { c - g / 2, c + g / 2 } do table.insert(road, { Kind = "Road", Z = z, Y = at(pr.Bot, z) + thk + R, R = R }) end
			end
		else
			for k = 0, cnt - 1 do
				local z = first + (cnt > 1 and (last - first) * k / (cnt - 1) or 0)
				table.insert(road, { Kind = "Road", Z = z, Y = at(pr.Bot, z) + thk + R, R = R })
			end
		end
	end
	local rolls = {}
	local nr = e[2]
	if nr > 0 then
		local R0 = road[1].R
		local rr = math.clamp(R0 * 0.42, 0.09, 0.2)
		local z1, z2 = road[1].Z + R0 * 0.4, road[#road].Z - R0 * 0.4
		for k = 0, nr - 1 do
			local z = nr > 1 and (z1 + (z2 - z1) * k / (nr - 1)) or (z1 + z2) / 2
			table.insert(rolls, { Kind = "Roller", Z = z, Y = at(pr.Top, z) - 0.12 - rr, R = rr })
		end
	end
	return road, rolls
end
local function catalogOf(name)
	for _, t in C.Tanks do if t.Template == name then return t end end
end
local function paintOf(name)
	local t = catalogOf(name)
	local f, y = t and t.Faction or "US", t and tonumber(t.Year) or 1943
	if f == "Germany" then return y >= 1943 and Color3.fromRGB(168, 150, 102) or Color3.fromRGB(80, 86, 88) end
	if f == "USSR" then return Color3.fromRGB(76, 90, 54) end
	if f == "US" then return Color3.fromRGB(84, 86, 60) end
	if f == "Japan" then return Color3.fromRGB(120, 110, 78) end
	if f == "France" then return Color3.fromRGB(98, 100, 78) end
	return Color3.fromRGB(98, 100, 74)
end
local function driveOf(name)
	if REAR_DRIVE[name] then return "B" end
	local t = catalogOf(name)
	return (t and t.Faction == "USSR") and "B" or "F"
end
local function fmt(list)
	local s = {}
	for _, c in list do
		local k = c.Kind == "Road" and "R" or (c.Kind == "Roller" and "O" or (c.Kind == "Front" and "F" or "B"))
		if c.DX then table.insert(s, string.format("%s,%.3f,%.3f,%.3f,%.3f", k, c.Z, c.Y, c.R, c.DX))
		else table.insert(s, string.format("%s,%.3f,%.3f,%.3f", k, c.Z, c.Y, c.R)) end
	end
	return table.concat(s, ";")
end
-- how believable a side's road wheels are: count, all one size, evenly enough spaced
local function score(a)
	local n = #a.Road
	if n < 3 then return -1 end
	local bad = 0
	for _, c in a.Road do if math.abs(c.R - a.Med) > a.Med * 0.08 then bad += 1 end end
	return n * 10 - bad * 4 - #a.Rollers * 0.5
end
function B.One(template, opts)
	opts = opts or {}
	local k = 0
	for _, d in template:GetDescendants() do if d:IsA("BasePart") then k += 1; d:SetAttribute("_gid", k) end end
	local ok, res = pcall(G.Run, template)
	local byGid = {}
	for _, d in template:GetDescendants() do if d:IsA("BasePart") then byGid[d:GetAttribute("_gid")] = d; d:SetAttribute("_gid", nil) end end
	if not ok then return template.Name .. ": ERR " .. tostring(res) end
	if not res then return template.Name .. ": nothing" end
	local sides = {}
	for _, r in res do if r.A then sides[r.Sx] = r end end
	if not next(sides) then
		local why = {}
		for key, r in res do table.insert(why, key .. " " .. tostring(r.Skip)) end
		return template.Name .. ": skipped (" .. table.concat(why, ", ") .. ")"
	end
	-- the better side is measured; the other mirrors it (the hull is symmetrical) unless it read as well
	local best, bs
	for sx, r in sides do local sc = score(r.A); if not bs or sc > bs then best, bs = sx, sc end end
	if bs < 0 and not EXP[template.Name] then return template.Name .. ": no believable road wheels" end
	local A = sides[best].A
	local lines = {}
	for _, t in template:GetChildren() do
		if t.Name == "Track" and t:GetAttribute("ProfX") then
			local sx = t:GetAttribute("ProfX") < 0 and -1 or 1
			local own = sides[sx]
			local use = (own and score(own.A) >= bs - 0.01) and own.A or A
			local e = EXP[template.Name]
			local road, rolls, how = use.Road, use.Rollers, "scan"
			if e then
				local pr = G.Profile(t)
				if e.Interleaved or #road ~= e[1] then
					road, rolls = layout(use, pr, e); how = "layout"
				elseif #rolls > e[2] and e[2] > 0 then
					-- (more than it ran on: the biggest are the rollers, the rest are bits of bracket)
					local r2 = table.clone(rolls)
					table.sort(r2, function(p, q) return p.R > q.R end)
					for i = #r2, e[2] + 1, -1 do table.remove(r2, i) end
					table.sort(r2, function(p, q) return p.Z < q.Z end)
					rolls = r2; how = "scan, rollers trimmed"
				elseif #rolls ~= e[2] then
					local _, r2 = layout(use, pr, e); rolls = r2; how = "scan+rollers"
				end
			end
			use = { Road = road, Ends = use.Ends, Rollers = rolls }
			local list = {}
			for _, c in use.Road do table.insert(list, c) end
			for _, c in use.Ends do table.insert(list, c) end
			for _, c in use.Rollers do table.insert(list, c) end
			local spec = fmt(list)
			table.insert(lines, string.format("%s %dR %dE %dO %s", sx < 0 and "L" or "R", #use.Road, #use.Ends, #use.Rollers, how))
			if not opts.DryRun then
				t:SetAttribute("Gear", spec)
				t:SetAttribute("GearX", t:GetAttribute("ProfX"))
				t:SetAttribute("GearPaint", (e and e.Paint) or paintOf(template.Name))
				t:SetAttribute("GearDrive", driveOf(template.Name))
				if e and e.Bogie then t:SetAttribute("GearBogie", e.Bogie) end
				-- the baked side pieces this side's gear replaces (measured on this side; mirrored: that side's own)
				local r = sides[sx]
				if r and (r.How == "side" or r.How == "both") then
					for _, p in r.Hide do local orig = byGid[p:GetAttribute("_gid")]; if orig then orig:SetAttribute("GearMesh", sx) end end
				end
			end
		end
	end
	local e = EXP[template.Name]
	if not opts.DryRun and e and e.Set and not template:GetAttribute("WheelSet") then
		-- (the family's modelled wheels, in the paint the M4S and M4A3 76W use)
		template:SetAttribute("WheelSet", e.Set)
		if e.Set == "Sherman" and not template:GetAttribute("WheelPaint") then template:SetAttribute("WheelPaint", Color3.fromRGB(80, 75, 54)) end
		table.insert(lines, "WheelSet " .. e.Set)
	end
	if not opts.DryRun and template:GetAttribute("KeepTrack") then
		template:SetAttribute("KeepTrack", nil); template:SetAttribute("KeepTrackWas", true)
		table.insert(lines, "KeepTrack lifted")
	end
	return template.Name .. ": " .. table.concat(lines, " | ")
end
return B
