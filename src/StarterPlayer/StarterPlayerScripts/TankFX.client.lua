-- TankFX — per-vehicle client visuals: engine exhaust (heavier under load), spinning wheels with working suspension,
-- and real link-by-link tracks.
-- Works for any model under workspace.Squads that has a Root. Wheels are hung on "WheelMotor" Motor6Ds by the
-- server (WheelRig); here, for tanks near the camera:
--   SUSPENSION  every road wheel feels the ground under it (a ray down) and rides up or drops on its arm, sprung
--   TRACKS      each side's track mesh is replaced by a chain of links wrapped round that side's wheels as they sit
--               right now (so the bottom run follows the wheels over every bump), in the tank's own track texture;
--               the links run round with the distance that side has really travelled - so on a pivot turn the two
--               tracks run in opposite directions - and the wheels turn with them
-- Far tanks keep their own track mesh (cheap); a chain is built as one comes near and dropped as it goes away.
-- A track that's been shot off (DamageFX: Mod_Track + TrackSide) is left to DamageFX's thrown-track animation.
--   GEAR        a tank whose running gear only exists baked into one solid mesh gets our own instead (GearKit,
--               measured from that mesh by the GearScan tool): road wheels on their suspension, the toothed drive
--               sprocket, the idler and the return rollers, all turning with the track; the baked piece is hidden
--               while ours are out (near the camera), and shown again when they're packed away
local RunService = game:GetService("RunService")
-- (the platform: a PC always gets the full track detail - owner, 10 Dec 2026: no automatic lowering on PC;
--  consoles and phones keep their frame-time tiers below)
local IS_PC = true
do
	local console = false
	pcall(function() console = game:GetService("GuiService"):IsTenFootInterface() end)
	if workspace:GetAttribute("ForceConsolePerf") then console = true end
	local UIS = game:GetService("UserInputService")
	local mobile = (UIS.TouchEnabled and not UIS.KeyboardEnabled and not console) or workspace:GetAttribute("ForceMobile") == true
	IS_PC = not console and not mobile
end
-- TEST SWITCHES (workspace attributes, for before / after measuring in one Play session; unset = the new way):
--   FidOff_TankTiers  the PC gets the old frame-time tiers back
--   FidOff_Parked     parked tanks cast their suspension rays and write their wheel joints every frame again
--   FidOff_TrackTex   the plain link plates under modelled links keep their (invisible-plate) tread Textures
local GearKit = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("GearKit"))
local squads = workspace:WaitForChild("Squads")
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TRACK_TEX = "rbxassetid://9338531259"
local fx = Instance.new("Folder"); fx.Name = "TrackFX"; fx.Parent = workspace
local tanks = {}             -- model -> state

-- how each kind of suspension behaves (the model's "Susp" attribute, set on its template): how far a road wheel
-- rides UP into the hull and hangs DOWN below its rest, how stiff its spring is (K) and how well damped (C).
--   Christie     (BT, T-34): huge wheels on long coil springs - soft, long travel, bouncy
--   Interleaved  (Tiger, Panther, King Tiger...): torsion bars, long travel, very well damped - smooth
--   Torsion      (Pz III, StuG, KV, IS, SU-76, M18, M24, M26...): one torsion bar per wheel - supple
--   HVSS         (M4A3E8): horizontal volute springs - softer and longer than VVSS
--   VVSS         (M4, M10, M7, M3...): vertical volute bogies - stiff, short travel
--   Leaf         (Pz IV family, Pz 38(t), Pz II, Hetzer, Turan...): leaf-spring bogies - stiff and harsh
--   Bellcrank    (Chi-Ha, Ha-Go, Ke-Ni): bell-crank coil springs - middling
--   Coil         (Matilda, Valentine, Char B1, T-28, T-35...): coil-spring bogie nests - firm
-- Travel to scale (about 1.25 studs to the metre on these models) from the real figures: WW2 suspensions had
-- little of it - a Pz IV's road wheels moved about 100 mm in all, a Sherman's VVSS bogie little more, a T-34 or
-- a single-torsion-bar tank 200-250 mm; only the Panther's long interleaved arms (about 510 mm) gave a really
-- long stroke. So small stones are taken by the wheels and anything bigger lifts and pitches the whole hull.
-- (damped near critical: a road wheel under the weight of the hull and the tension of the track settles at once,
--  it doesn't ring up and down - lighter damping had the wheels and the track over them bouncing at every bump)
local SUSP = {
	Christie = { Up = 0.19, Down = 0.10, K = 170, C = 21 },
	Interleaved = { Up = 0.30, Down = 0.15, K = 200, C = 24 },
	Torsion = { Up = 0.17, Down = 0.09, K = 240, C = 26 },
	HVSS = { Up = 0.12, Down = 0.07, K = 280, C = 28 },
	VVSS = { Up = 0.09, Down = 0.05, K = 360, C = 32 },
	Leaf = { Up = 0.08, Down = 0.045, K = 420, C = 34 },
	Bellcrank = { Up = 0.10, Down = 0.06, K = 300, C = 29 },
	Coil = { Up = 0.08, Down = 0.045, K = 380, C = 33 },
}
local function suspOf(m)
	local s = m:GetAttribute("Susp")
	if s and SUSP[s] then return SUSP[s] end
	return SUSP.Torsion
end

-- dust behind the tracks: the colour of each ground (terrain material or part material), and how much it gives
-- (dry sand and dirt billow, grass and mud much less, paving hardly at all, water / snow slush none)
local KNOCK = "rbxassetid://9116888605"     -- metal hull thumped from below (suspension bottoming out)
local DUST = {
	Sand = { Color3.fromRGB(205, 186, 146), 1.0 }, Sandstone = { Color3.fromRGB(196, 170, 130), 0.8 },
	Ground = { Color3.fromRGB(140, 118, 90), 0.85 }, Mud = { Color3.fromRGB(104, 86, 66), 0.35 },
	Grass = { Color3.fromRGB(132, 120, 92), 0.45 }, LeafyGrass = { Color3.fromRGB(128, 118, 90), 0.4 },
	Salt = { Color3.fromRGB(225, 222, 212), 0.7 }, Limestone = { Color3.fromRGB(200, 192, 176), 0.5 },
	Rock = { Color3.fromRGB(150, 146, 136), 0.3 }, Slate = { Color3.fromRGB(130, 128, 122), 0.25 },
	Basalt = { Color3.fromRGB(110, 106, 100), 0.25 }, CrackedLava = { Color3.fromRGB(120, 104, 96), 0.3 },
	Pavement = { Color3.fromRGB(160, 156, 148), 0.2 }, Cobblestone = { Color3.fromRGB(150, 144, 134), 0.25 },
	Concrete = { Color3.fromRGB(170, 166, 158), 0.2 }, Asphalt = { Color3.fromRGB(120, 118, 114), 0.12 },
	Snow = { Color3.fromRGB(240, 242, 246), 0.9 }, Glacier = { Color3.fromRGB(226, 234, 240), 0.3 },
	Ice = { Color3.fromRGB(226, 234, 240), 0.1 },
	Water = false, Air = false,
}
local DUST_DEFAULT = { Color3.fromRGB(140, 126, 104), 0.4 }

-- TRACK DETAIL: each link gets the shape its real counterpart had, for the nearest few tanks (the links are
-- plain plates further out). Link local space: +Y = the outer (ground) face, -Y = the inner face the wheels run on,
-- Z = along the track. Per suspension family, as the real tracks were:
--   Christie   (T-34, BT): cast plates with a waffle grouser; a centre guide horn on every OTHER link
--   Interleaved (Tiger, Panther): two guide horns side by side on every link (the double wheels run between
--               and either side of them) and a chevron cleat outside
--   VVSS/HVSS  (Shermans): rubber-block links; a centre guide horn pair and the steel end connectors that clamp
--               each link to the next, standing proud of the track edges
--   the rest   (Pz III/IV, KV, IS, Japanese, French...): steel plate, one centre guide horn per link, a grouser bar
local DETAIL_NEAR, DETAIL_MAX = 90, 6
-- real modelled links (ReplicatedStorage.Squads.TrackLinkMeshes, made in Blender): one mesh per link, with its
-- grousers, guide horns and hinge knuckles - a track family listed here uses these instead of box detail.
-- Each mesh carries its size in link units (NX/NY/NZ: width 1, base plate 0.16 thick, pitch 1) and the height
-- of its centre (CY). Families with two meshes alternate them link by link (the T-34's horned / plain links).
local LinkMeshes = game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("TrackLinkMeshes", 10)
local WheelMeshFolder = game.ReplicatedStorage.Squads:WaitForChild("WheelMeshes", 10)
local MESH_SET = { T34 = { "T34A", "T34B" }, Twin = { "Twin" }, Rubber = { "Rubber" }, Plate = { "Plate" },
	Butterfly = { "ButterflyPad" }, Cleat = { "Cleat" } }
--   Butterfly  (Char B1): the wide "papillon" shoe - broad at both edges, pinched to a narrow waist in the middle
--               (a bow-tie seen from below), with the link pins exposed at the waist
-- (a template's TrackStyle attribute picks one directly; otherwise it follows the suspension)
local STYLE = { Christie = "T34", Interleaved = "Twin", VVSS = "Rubber", HVSS = "Rubber" }
-- (plain parts read much paler than the textured hulls in this lighting: the colours are set dark to match)
local STEEL = Color3.fromRGB(40, 38, 35)
local RUBBER_BLOCK = Color3.fromRGB(26, 26, 25)
local function detailFor(style, W, T, P)
	-- { {Size, Off, Col ("link" | "steel" | "horn"), Every (1 | 2), Shape} }
	local out = {}
	local function add(size, off, col, every) table.insert(out, { Size = size, Off = off, Col = col, Every = every or 1 }) end
	if style == "Cleat" then
		-- (LVT amphibian: tall W-shaped paddle grousers that drove it through the water, on every link)
		for _, zs in { -1, 1 } do
			add(Vector3.new(W * 0.5, T * 1.7, P * 0.16), CFrame.new(zs * W * 0.22, T * 1.1, 0) * CFrame.Angles(0, zs * 0.45, 0), "link")
		end
		add(Vector3.new(W * 0.1, T * 1.1, P * 0.45), CFrame.new(0, -(T * 1.0), 0), "horn")
	elseif style == "Butterfly" then
		-- the shoe seen from below is a butterfly: a narrow body down the middle (the plain link, narrowed while
		-- these are out) carrying the hinge lobes, and a wing either side that flares out to the track's edge -
		-- narrow where it meets the body, full length at the edge - so neighbouring wings meet at their tips and
		-- leave a V-shaped notch between them along each edge of the track
		local ww, root, tip = W * 0.34, P * 0.46, P * 0.97
		local L = (tip - root) / 2
		for _, sx in { -1, 1 } do
			add(Vector3.new(ww, T, root), CFrame.new(sx * (W / 2 - ww / 2), 0, 0), "link")
			for _, sz in { -1, 1 } do
				local up, back = Vector3.new(0, 0, sz), Vector3.new(sx, 0, 0)
				local corner = Vector3.new(sx * W / 2, 0, sz * root / 2)
				local pos = corner + up * (L / 2) - back * (ww / 2)
				table.insert(out, { Size = Vector3.new(T, L, ww), Off = CFrame.fromMatrix(pos, up:Cross(back), up, back), Col = "link", Every = 1, Class = "WedgePart" })
			end
		end
		-- the B1's tell-tale lumps: a big rounded grouser boss on each wing, standing proud of the shoe's ground
		-- face, so the track's outline is a row of round knobs all the way round
		for _, sx in { -1, 1 } do
			table.insert(out, { Size = Vector3.new(W * 0.26, P * 0.66, P * 0.66), Off = CFrame.new(sx * W * 0.34, T * 0.55, 0), Col = "link", Every = 1, Shape = Enum.PartType.Cylinder })
		end
		-- the hinge: a lobe at the front of the body either side of the centre, round on its pin
		for _, x in { -W * 0.09, W * 0.09 } do
			table.insert(out, { Size = Vector3.new(W * 0.09, T * 1.25, T * 1.25), Off = CFrame.new(x, 0, -P * 0.5), Col = "steel", Every = 1, Shape = Enum.PartType.Cylinder })
		end
	elseif style == "Twin" then
		for _, x in { -W * 0.11, W * 0.11 } do add(Vector3.new(W * 0.07, T * 1.3, P * 0.55), CFrame.new(x, -(T * 1.15), 0), "horn") end
		add(Vector3.new(W * 0.9, T * 0.4, P * 0.24), CFrame.new(0, T * 0.68, 0), "link")
	elseif style == "Rubber" then
		add(Vector3.new(W * 1.1, T * 0.9, P * 0.22), CFrame.new(0, 0, P * 0.5), "steel")
		add(Vector3.new(W * 0.2, T * 1.3, P * 0.5), CFrame.new(0, -(T * 1.15), 0), "horn")
	elseif style == "T34" then
		add(Vector3.new(W * 0.11, T * 1.3, P * 0.55), CFrame.new(0, -(T * 1.15), 0), "horn", 2)
		add(Vector3.new(W * 0.94, T * 0.45, P * 0.3), CFrame.new(0, T * 0.7, 0), "link")
	else
		add(Vector3.new(W * 0.1, T * 1.2, P * 0.5), CFrame.new(0, -(T * 1.1), 0), "horn")
		add(Vector3.new(W * 0.94, T * 0.4, P * 0.22), CFrame.new(0, T * 0.68, 0), "link")
	end
	return out
end

-- the ground a road wheel rests on: felt under the front, middle and back of its tyre (a bump meets the edge of the
-- tyre first) - the highest, as the tyre's curve would meet it
local GROUND_F = { -0.6, 0, 0.6 }
local function wheelGround(rc, w, floor, down, rp)
	local best
	for _, f in GROUND_F do
		local dz = f * w.R
		local top = rc:PointToWorldSpace(Vector3.new(w.X, w.Y + 1.2, w.Z + dz))
		local hit = workspace:Raycast(top, rc.UpVector * -(1.2 + (w.Y - floor) + down + 0.4), rp)
		if hit then
			-- (off-centre, the tyre's bottom curves up: the same height there lifts the wheel less)
			local y = rc:PointToObjectSpace(hit.Position).Y - (w.R - math.sqrt(math.max(0, w.R * w.R - dz * dz)))
			if not best or y > best then best = y end
		end
	end
	return best
end

local CHAIN_NEAR, CHAIN_FAR = 120, 160      -- build a chain inside NEAR, drop it beyond FAR
local MAX_CHAINS = 12                       -- the nearest this many tracked vehicles get chains
local WHEEL_NEAR = 170

-- ---------------- the outline a track takes round its wheels (side view: z, y in the Root's frame) ----------------
local function cross(o, a, b) return (a.X - o.X) * (b.Y - o.Y) - (a.Y - o.Y) * (b.X - o.X) end
local function hull(pts)
	table.sort(pts, function(p, q) return p.X < q.X or (p.X == q.X and p.Y < q.Y) end)
	local lo, up = {}, {}
	for _, p in pts do while #lo >= 2 and cross(lo[#lo - 1], lo[#lo], p) <= 0 do table.remove(lo) end; table.insert(lo, p) end
	for i = #pts, 1, -1 do local p = pts[i]; while #up >= 2 and cross(up[#up - 1], up[#up], p) <= 0 do table.remove(up) end; table.insert(up, p) end
	table.remove(lo); table.remove(up)
	for _, p in up do table.insert(lo, p) end
	return lo
end
local RING = {}
for k = 0, 13 do local a = k / 14 * math.pi * 2; RING[k + 1] = Vector2.new(math.cos(a), math.sin(a)) end
-- circ: { {z, y, r}, ... } -> path { Poly, Cum, P }
local function outline(circ, thk, zlo, zhi)
	local pts = {}
	local floor = math.huge
	for _, c in circ do floor = math.min(floor, c[2] - c[3]) end
	floor += thk * 0.45
	for _, c in circ do
		local rr = c[3] + thk / 2
		for _, u in RING do
			local z = c[1] + u.X * rr
			if zlo then z = math.clamp(z, zlo, zhi) end
			table.insert(pts, Vector2.new(z, math.max(c[2] + u.Y * rr, floor)))
		end
	end
	local poly = hull(pts)
	if #poly < 3 then return nil end
	local lowI, lowY = 1, math.huge
	for i, p in poly do if p.Y < lowY then lowY, lowI = p.Y, i end end
	if poly[lowI % #poly + 1].X < poly[lowI].X then
		local rev = {}; for i = #poly, 1, -1 do table.insert(rev, poly[i]) end; poly = rev
	end
	local cum, P = { 0 }, 0
	for i = 1, #poly do P += (poly[i % #poly + 1] - poly[i]).Magnitude; cum[i + 1] = P end
	return { Poly = poly, Cum = cum, P = P }
end

-- the loop from a recorded profile (TrackProfile: top and bottom edge of the real track mesh every 0.06 studs),
-- with the bottom run lifted / dropped under each road wheel by that wheel's suspension travel
local NOT_TRACK_WORDS = { "spare", "hull", "transmission", "shield", "wheel", "susp", "fender", "bogie" }
local function NOT_TRACK(name)
	name = name:lower()
	for _, w in NOT_TRACK_WORDS do if name:find(w, 1, true) then return true end end
	return false
end
local function profilePath(pr, thk, wheels, ground)
	local pts = {}
	local n = #pr.Top
	-- the road wheels front to back: the bottom run lies flat under each wheel (moved with it, up over a bump or
	-- hanging down into a dip) and runs straight from one wheel to the next, as a tensioned track does; past the
	-- end wheels it eases back to the sprocket / idler, which don't move
	local roads = {}
	for _, w in wheels do if w.Road then table.insert(roads, w) end end
	table.sort(roads, function(a, b) return a.Z < b.Z end)
	local function wOff(z)
		local nr = #roads
		if nr == 0 then return 0 end
		local first, last = roads[1], roads[nr]
		if z <= first.Z then
			local k = 1 - (first.Z - z) / (first.R * 1.35)
			return k > 0 and first.Off * math.min(1, k * 1.6) or 0
		end
		if z >= last.Z then
			local k = 1 - (z - last.Z) / (last.R * 1.35)
			return k > 0 and last.Off * math.min(1, k * 1.6) or 0
		end
		for j = 1, nr - 1 do
			local a, b = roads[j], roads[j + 1]
			if z <= b.Z then
				-- (flat for the bit of the tyre that touches, straight between)
				local za, zb = a.Z + a.R * 0.3, b.Z - b.R * 0.3
				if z <= za then return a.Off end
				if z >= zb or zb <= za then return b.Off end
				return a.Off + (b.Off - a.Off) * (z - za) / (zb - za)
			end
		end
		return 0
	end
	-- the top run is lifted wherever a wheel pushed up through it (Christie and big-wheel tanks carry the top run
	-- on the wheels themselves)
	-- (lifted in a long, gentle bend, as a tensioned top run is: full height over the wheel, easing out to the
	--  wheels either side)
	local function overTop(z, t)
		local lift = 0
		for _, w in roads do
			if w.Off > 0.01 then
				local need = (w.Y + w.Off + w.R + thk / 2) - t
				if need > 0 then
					local d = math.abs(z - w.Z)
					local a, b = w.R * 0.5, w.R * 2.6
					local f = d <= a and 1 or (d >= b and 0 or 0.5 + 0.5 * math.cos(math.pi * (d - a) / (b - a)))
					lift = math.max(lift, need * f)
				end
			end
		end
		return t + lift
	end
	-- where the links under the road wheels must be (their centre): the wheel's tyre resting ON the link's top face,
	-- never sunk into it (the recorded meshes often had the wheels pressed a little into the track)
	-- (how far each road wheel is pressed into the recorded run; the run is let down by that much under it, and
	--  smoothly from one wheel to the next - a straight, taut run, not a dip under every tyre)
	local function recordedB(z)
		local i = math.clamp(math.floor((z - pr.Z0) / pr.Step + 0.5) + 1, 1, n)
		local t, b = pr.Top[i] - thk / 2, pr.Bot[i] + thk / 2
		if t < b then b = (t + b) / 2 end
		return b
	end
	-- (the wheel is lifted by that much - Lift - so its tyre rides ON the links; the track keeps its recorded
	--  height, so it never sinks into the ground)
	for _, w in roads do
		if not w.Lift then
			-- (and a wheel floating above its track is let down onto it)
			w.Lift = math.clamp(recordedB(w.Z) + thk / 2 + 0.008 - (w.Y - w.R), -0.15, 0.12)
		end
	end
	local step = 2
	-- (RoundEnds: a track that wraps a big idler / sprocket at each end - the Char B1's - goes round them in a true
	--  half circle; the recorded scan there was boxy, so the run ends where the circle begins)
	local i0, i1 = 1, n
	if pr.Round then
		for k = 1, n do if (k - 1) * pr.Step >= (pr.Top[k] - pr.Bot[k]) / 2 then i0 = k break end end
		for k = n, 1, -1 do if (n - k) * pr.Step >= (pr.Top[k] - pr.Bot[k]) / 2 then i1 = k break end end
		if i1 <= i0 + 4 then i0, i1 = 1, n end
	end
	local function arc(k, a0, a1)
		local cz = pr.Z0 + (k - 1) * pr.Step
		local cy = (pr.Top[k] + pr.Bot[k]) / 2
		local r = (pr.Top[k] - pr.Bot[k]) / 2 - thk / 2
		local segs = 12
		for s = 1, segs - 1 do
			local a = a0 + (a1 - a0) * s / segs
			table.insert(pts, Vector2.new(cz + r * math.cos(a), cy + r * math.sin(a)))
		end
	end
	local idx = {}
	for i = i0, i1, step do table.insert(idx, i) end
	if idx[#idx] ~= i1 then table.insert(idx, i1) end
	-- (past the end road wheels the run goes STRAIGHT to the fixed idler / sprocket: with the end wheel pushed up a
	--  bump, the links ahead of it stay up at its height until the bend round the end wheel rises above them - they
	--  never dip back down and curl under it)
	local endF, endR
	if #roads > 0 then
		local f, l = roads[1], roads[#roads]
		endF = { Z = f.Z, Y = recordedB(f.Z) + f.Off, Off = f.Off }
		endR = { Z = l.Z, Y = recordedB(l.Z) + l.Off, Off = l.Off }
	end
	-- bottom run, front to rear
	for _, i in idx do
		local z = pr.Z0 + (i - 1) * pr.Step
		local t, b = pr.Top[i] - thk / 2, pr.Bot[i] + thk / 2
		if t < b then t, b = (t + b) / 2, (t + b) / 2 end
		local y = b + wOff(z)
		local e = (endF and z < endF.Z and endF) or (endR and z > endR.Z and endR) or nil
		if e and e.Off > 0 then y = math.max(y, math.min(e.Y, t - thk)) end
		-- (the ground under the run itself: a bump between two wheels pushes the track up over it, it never
		--  pokes through)
		-- (a taut track: it stands on the bump and runs down from it in straight lines either side - a smooth tent,
		--  not stepping round the bump's outline)
		if ground then
			local lift
			for _, gp in ground do
				if gp[2] then
					local v = gp[2] + thk / 2 + 0.004 - 0.42 * math.abs(z - gp[1])
					if not lift or v > lift then lift = v end
				end
			end
			-- (the run can only rise as far as the wheels above it can: a bigger obstacle lifts the hull instead)
			if lift and lift > y then y = math.min(lift, b + (pr.MaxUp or 0.2)) end
		end
		table.insert(pts, Vector2.new(z, y))
	end
	if pr.Round then arc(i1, -math.pi / 2, math.pi / 2) end
	-- top run, rear to front
	for j = #idx, 1, -1 do
		local i = idx[j]
		local z = pr.Z0 + (i - 1) * pr.Step
		local t, b = pr.Top[i] - thk / 2, pr.Bot[i] + thk / 2
		if t < b then t = (t + b) / 2 end
		table.insert(pts, Vector2.new(z, overTop(z, t)))
	end
	if pr.Round then arc(i0, math.pi / 2, math.pi * 1.5) end
	-- (drop near-duplicates)
	local poly = {}
	for _, p in pts do if #poly == 0 or (p - poly[#poly]).Magnitude > 0.01 then table.insert(poly, p) end end
	if (poly[#poly] - poly[1]).Magnitude < 0.01 then table.remove(poly) end
	if #poly < 4 then return nil end
	-- (smoothed, twice round: the scanned outline has little steps and sharp corners where the run meets the
	--  ends, and a chain laid on a kinked line folds up there - a real track under tension bends in curves)
	for _ = 1, 2 do
		local sm, np = {}, #poly
		for k = 1, np do
			local a, b, c = poly[(k - 2) % np + 1], poly[k], poly[k % np + 1]
			sm[k] = (a + b * 2 + c) / 4
		end
		poly = sm
	end
	local cum, P = { 0 }, 0
	for k = 1, #poly do P += (poly[k % #poly + 1] - poly[k]).Magnitude; cum[k + 1] = P end
	return { Poly = poly, Cum = cum, P = P }
end
local function readProfile(box)
	local top, bot = box:GetAttribute("ProfTop"), box:GetAttribute("ProfBot")
	if not (top and bot) then return nil end
	local T, B = {}, {}
	for _, v in top:split(",") do table.insert(T, tonumber(v)) end
	for _, v in bot:split(",") do table.insert(B, tonumber(v)) end
	if #T < 4 or #T ~= #B then return nil end
	-- the recorded top edge can catch hull bits that overhang the run (stowage, fenders, spare links):
	-- a real top run never rises above the line between the wheels at its two ends
	local n = #T
	-- (the run's own line: the median height of its front third and of its rear third - a median, so a stowed
	--  spare link or a tow cable caught in the scan can't drag it up - and nothing may stand above that line)
	local function median(i0, i1)
		local t = {}
		for i = i0, i1 do table.insert(t, T[i]) end
		table.sort(t)
		return t[math.max(1, (#t + 1) // 2)]
	end
	local third = math.max(2, n // 3)
	local a, b = median(1, third), median(n - third + 1, n)
	local ia, ib = (1 + third) / 2, (n - third + 1 + n) / 2
	for i = 1, n do
		local cap = a + (b - a) * (i - ia) / math.max(1, ib - ia) + 0.07
		if T[i] > cap then T[i] = cap end
	end
	return { Z0 = box:GetAttribute("ProfZ0"), Step = box:GetAttribute("ProfStep"), Top = T, Bot = B, X = box:GetAttribute("ProfX"), W = box:GetAttribute("ProfW"),
		Round = box:GetAttribute("RoundEnds") or (box.Parent and box.Parent:GetAttribute("RoundEnds")) }
end

-- ---------------- per-tank setup ----------------
local function trackBoxes(m, root)
	local b = {}
	for _, t in m:GetChildren() do
		if t.Name == "Track" and t:IsA("BasePart") then
			local c = root.CFrame:PointToObjectSpace(t.Position)
			b[c.X < 0 and -1 or 1] = { C = c, S = t.Size, Prof = readProfile(t), Part = t }
		end
	end
	return b
end
local function collectWheels(st)
	local list = {}
	local root = st.Root
	for _, mo in st.Model:GetDescendants() do
		if mo:IsA("Motor6D") and mo.Name == "WheelMotor" then
			-- (the wheel's rest C0 as the server rigged it, kept on the motor: by the time the wheels are looked for
			--  again - 1.5 s later, or when the tank streams back in - this script has already moved every C0 by its
			--  spring travel and lift, and taking THAT as the rest position set the wheels up into the top run, the
			--  bottom run hanging below them)
			local c0 = mo:GetAttribute("FXRestC0")
			if typeof(c0) ~= "CFrame" then c0 = mo.C0; mo:SetAttribute("FXRestC0", c0) end
			local c = c0.Position
			-- (Side 0: a whole axle in one piece - both wheels of a lorry's axle - turning about the middle; Steer: a
			--  front wheel / axle of a wheeled vehicle, turned with the steering)
			local sideOf = mo:GetAttribute("Axle") and 0 or (c.X < 0 and -1 or 1)
			table.insert(list, { M = mo, C0 = c0, R = mo:GetAttribute("R") or 0.5, Z = c.Z, Y = c.Y, X = c.X, Side = sideOf, Steer = mo:GetAttribute("Steer") == true, Off = 0, Vel = 0 })
		end
	end
	-- road wheels (the ones that carry the weight): bottoms down at the lowest wheel bottom on their side
	for _, sx in { -1, 1 } do
		local low = math.huge
		for _, w in list do if w.Side == sx then low = math.min(low, w.Y - w.R) end end
		for _, w in list do if w.Side == sx then w.Road = (w.Y - w.R) < low + 0.18 end end
	end
	return list
end
local function setup(m: Model)
	if tanks[m] then return end
	local root = m:FindFirstChild("Root")
	if not root then return end
	local st = { Model = m, Root = root, Exhaust = {}, Wheels = {}, Dist = { [-1] = 0, [1] = 0 }, Ang = { [-1] = 0, [1] = 0 } }
	local _, size = m:GetBoundingBox()
	st.Size = size
	if not m:GetAttribute("Static") then
		local rearZ = size.Z * 0.5 - 0.05
		-- (a template can place its exhaust outlets itself: ExhaustL / ExhaustR, root-local, smoke going up -
		--  the Ho-Ri's exhaust comes out of the boxes either side of the gun)
		local exL, exR = m:GetAttribute("ExhaustL"), m:GetAttribute("ExhaustR")
		local outlets = (typeof(exL) == "Vector3" and typeof(exR) == "Vector3") and { exL, exR } or { -0.85, 0.85 }
		for _, x in outlets do
			local a = Instance.new("Attachment"); a.Name = "Exhaust"
			local up = typeof(x) == "Vector3"
			a.CFrame = up and CFrame.new(x) or CFrame.new(x, 1.15, rearZ) * CFrame.Angles(math.rad(20), 0, 0)
			a.Parent = root
			local e = Instance.new("ParticleEmitter")
			e.Texture = TEX_SMOKE; e.EmissionDirection = up and Enum.NormalId.Top or Enum.NormalId.Back
			e.Color = ColorSequence.new(Color3.fromRGB(70, 68, 64), Color3.fromRGB(150, 148, 144))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1.6) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(1.2, 2.2); e.Speed = NumberRange.new(1.2, 2.2); e.SpreadAngle = Vector2.new(14, 14)
			e.Acceleration = Vector3.new(0, 1.6, 0); e.Drag = 1.2; e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-40, 40)
			e.LightInfluence = 0.7; e.Rate = 5
			e.Parent = a
			table.insert(st.Exhaust, e)
		end
	end
	st.Wheels = collectWheels(st)
	-- (the wheels are looked for again once the server has rigged them all; a chain already built round the
	--  first list would keep following those old entries - which no longer move - so it is rebuilt)
	-- (only when the rig really changed: the same motors at the same rest keep the list and the chain already
	--  built round it. Rebuilding anyway built every new tank's tracks twice - Perf3, 10 Dec 2026: the second
	--  build was a second 10-25 ms hitch 1.5 s after each respawn)
	task.delay(1.5, function()
		if tanks[m] == st then
			local list = collectWheels(st)
			local same = #list == #st.Wheels
			if same then
				local had = {}
				for _, w in st.Wheels do had[w.M] = w.C0 end
				for _, w in list do if had[w.M] ~= w.C0 then same = false; break end end
			end
			if not same then
				st.Wheels = list
				st.Rebuild = true
			end
		end
	end)
	-- the suspension's kind, and where flat ground sits under the tracks at rest (Root frame): a road wheel rides
	-- up when the ground under it is higher than that and hangs down when it falls away
	st.Susp = suspOf(m)
	local floor = math.huge
	for _, t in m:GetChildren() do
		if t.Name == "Track" and t:IsA("BasePart") then
			local bot = t:GetAttribute("ProfBot")
			if typeof(bot) == "string" then
				for _, v in bot:split(",") do local y = tonumber(v); if y then floor = math.min(floor, y) end end
			else
				floor = math.min(floor, root.CFrame:PointToObjectSpace(t.Position).Y - t.Size.Y / 2)
			end
		end
	end
	if floor == math.huge then
		local cf, sz = m:GetBoundingBox()
		floor = root.CFrame:PointToObjectSpace(cf.Position).Y - sz.Y / 2
	end
	st.Floor = floor
	-- DUST: a cloud kicked up behind each track while it drives, the colour of what it's driving on
	if not m:GetAttribute("Static") then
		st.Dust = {}
		local xs, rear = {}, nil
		for _, t in m:GetChildren() do
			if t.Name == "Track" and t:IsA("BasePart") then
				local c = root.CFrame:PointToObjectSpace(t.Position)
				table.insert(xs, c.X)
				rear = math.max(rear or -math.huge, c.Z + t.Size.Z / 2)
			end
		end
		if #xs == 0 then xs = { -size.X * 0.36, size.X * 0.36 }; rear = size.Z * 0.4 end
		for _, x in xs do
			local a = Instance.new("Attachment"); a.Name = "TrackDust"
			a.CFrame = CFrame.new(x, floor + 0.25, rear - 0.2)
			a.Parent = root
			local e = Instance.new("ParticleEmitter")
			e.Texture = TEX_SMOKE; e.EmissionDirection = Enum.NormalId.Back
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2.6) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.4, 0.75), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(1.4, 2.6); e.Speed = NumberRange.new(0.8, 2); e.SpreadAngle = Vector2.new(35, 20)
			e.Acceleration = Vector3.new(0, 0.7, 0); e.Drag = 1.6; e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-25, 25)
			e.LightInfluence = 0.85; e.Rate = 0; e.Enabled = true
			e.Parent = a
			table.insert(st.Dust, e)
		end
		-- SUSPENSION KNOCKS: a dull thump from inside the hull when a road wheel is slammed up its arm
		local s = Instance.new("Sound"); s.Name = "SuspKnock"; s.SoundId = KNOCK; s.Volume = 0
		s.RollOffMode = Enum.RollOffMode.InverseTapered; s.RollOffMinDistance = 8; s.RollOffMaxDistance = 110
		s.Parent = root
		st.Knock = s
	end
	tanks[m] = st
end

-- ---------------- pools ----------------
-- (Perf3, 10 Dec 2026) a chain is ~200 link plates a tank, and close up ~200 modelled links. Putting a part into the
-- world is what costs (15-25 us each in Studio, every DescendantAdded listener on the client firing for it); moving
-- one that's already in the world from one model to another is about five times cheaper. So the plates and
-- modelled links of a chain that goes are kept in the world - in TrackFX.Spare, invisible and still - and handed to
-- the next chain, instead of being destroyed and made again each time a tank comes near, drives off or respawns
-- (that rebuild was the worst frame of a battle). Each is set up in full as it's handed out, so it looks exactly as
-- a new one; a stock of plates is made ahead, a few dozen a frame, before the first battle.
local LINK_POOL_MAX, DET_POOL_MAX = IS_PC and 2600 or 1300, IS_PC and 1400 or 600
local linkPool = { [true] = {}, [false] = {} }      -- textured? -> { Part }
local detPool = {}                                   -- modelled link's mesh name -> { MeshPart }
local texOf = setmetatable({}, { __mode = "k" })     -- plate -> its two tread Textures
local NOTEX = {}
local LINK_FACES = { Enum.NormalId.Top, Enum.NormalId.Bottom }
local spare = Instance.new("Folder"); spare.Name = "Spare"; spare.Parent = fx
local function setTex(l, vis)
	local v = vis and 0 or 1
	for _, t in texOf[l] or NOTEX do if t.Transparency ~= v then t.Transparency = v end end
end
local function newLink(textured)
	local l = Instance.new("Part"); l.Name = "Link"; l.Anchored = true; l.CanCollide = false; l.CanQuery = false; l.CanTouch = false
	l.CastShadow = false; l.Material = Enum.Material.SmoothPlastic
	l.TopSurface = Enum.SurfaceType.Smooth; l.BottomSurface = Enum.SurfaceType.Smooth
	if textured then
		local ts = {}
		for _, face in LINK_FACES do
			local t = Instance.new("Texture"); t.Face = face
			-- (the tread texture tinted down to the link's own dark steel, not washed out pale)
			t.Color3 = Color3.new(0.45, 0.43, 0.41); t.Parent = l
			table.insert(ts, t)
		end
		texOf[l] = ts
	end
	return l
end
local function takeLink(textured)
	return table.remove(linkPool[textured]) or newLink(textured)
end
local function giveLink(l, textured)
	local pool = linkPool[textured]
	if #pool >= LINK_POOL_MAX then l:Destroy() return end
	-- (it went with its tank - the server took the model away - and can't be kept)
	if not pcall(function() l.Parent = spare end) then return end
	l.Transparency = 1; l.LocalTransparencyModifier = 0; setTex(l, false)
	if l:GetAttribute("FullSize") then l:SetAttribute("FullSize", nil) end
	table.insert(pool, l)
end
local function takeDet(name, src)
	local pool = detPool[name]
	local q = pool and table.remove(pool)
	if q then return q end
	q = src:Clone(); q.Name = "LinkDetail"
	-- (bare worn steel: a metal finish)
	q.Material = Enum.Material.Metal
	return q
end
local function giveDet(name, q)
	detPool[name] = detPool[name] or {}
	if #detPool[name] >= DET_POOL_MAX then q:Destroy() return end
	if not pcall(function() q.Parent = spare end) then return end
	q.Transparency = 1; q.LocalTransparencyModifier = 0
	table.insert(detPool[name], q)
end
-- (the stock made ahead: on PC enough plates for about six chains)
task.spawn(function()
	task.wait(3)
	local want = IS_PC and 1200 or 500
	while #linkPool[true] < want do
		for _ = 1, 40 do
			local l = newLink(true)
			l.Transparency = 1; setTex(l, false)
			l.Parent = spare
			table.insert(linkPool[true], l)
		end
		task.wait()
	end
end)
-- the plain plates stand aside while modelled links are out in their place: a plate there is invisible
-- (Transparency 1), but its tread Textures still drew, a flat printed skin over the modelled link's own faces and
-- two more draws a link (fidelity pass, 10 Dec: they were taken off), and every plate was still placed every
-- frame - half of all the parts TankFX moved (Perf3, 10 Dec 2026). Now they wait in TrackFX.Spare with their
-- Textures hidden, not moved, until the modelled links go again. (FidOff_TrackTex keeps them in the chain,
-- Textures showing on the invisible plate: the old way.)
local function linksOut(sd)
	if sd.LinksOut then return end
	sd.LinksOut = true
	for _, l in sd.Links do setTex(l, false); pcall(function() l.Parent = spare end) end
end
local function linksIn(sd, holder)
	if not sd.LinksOut then return end
	sd.LinksOut = nil
	if holder then for _, l in sd.Links do pcall(function() l.Parent = holder end) end end
	-- (laid round the wheels again at once, even on a parked tank - they were left where they stood aside - and
	--  only shown in the frame they're laid: see Reveal)
	sd.Need = true
	sd.Reveal = true
end

-- ---------------- chains ----------------
local function dropChain(st)
	if not st.Chain then return end
	for _, side in st.Chain.Sides do
		for _, d in (side.Det or {}) do if d.Src then giveDet(d.Src, d.P) else d.P:Destroy() end end
		side.Det = nil
		for _, l in side.Links do giveLink(l, side.Style ~= "Butterfly") end
	end
	local holder = st.Model and st.Model:FindFirstChild("TrackLinks"); if holder then holder:Destroy() end
	for _, p in st.Chain.Hidden do if p.Parent then p.LocalTransparencyModifier = 0 end end
	st.Chain = nil
	st.Gear = nil
	st.Bogies = nil
end
local function buildChain(st)
	local m, root = st.Model, st.Root
	local boxes = trackBoxes(m, root)
	if not next(boxes) then st.NoChain = true return end          -- wheeled / no track: leave it alone
	-- running gear modelled in one piece with its track (wheels baked in): the model keeps its own
	if m:GetAttribute("KeepTrack") then st.NoChain = true return end
	local rc = root.CFrame
	-- the hull's main texture (a track that shares it isn't a track texture)
	local count, mainTex, mainN = {}, nil, 0
	for _, p in m:GetDescendants() do
		if p:IsA("MeshPart") then
			local id = p:GetAttribute("Tex") or (p.TextureID ~= "" and p.TextureID) or nil
			if id then count[id] = (count[id] or 0) + 1; if count[id] > mainN then mainN, mainTex = count[id], id end end
		end
	end
	local wheelPart = {}
	for _, w in st.Wheels do wheelPart[w.M.Part1] = true end
	-- (one side a call - a frame: a side is ~200 plates and perhaps its own running gear, so a tank's tracks arrive
	--  over two frames instead of in one long hitch (Perf3, 10 Dec 2026). Until both are out the chain is Partial:
	--  the side still to come keeps the model's own track, and no modelled links are built)
	local ch = st.Chain or { Sides = {}, Hidden = {}, Tried = {} }
	local did = false
	for sx, box in boxes do
		if ch.Tried[sx] then continue end
		if did then break end
		did = true
		ch.Tried[sx] = true
		local list = {}
		for _, w in st.Wheels do
			if w.Side == sx and math.abs(w.Z - box.C.Z) <= box.S.Z / 2 + 0.3 then table.insert(list, w) end
		end
		local pr = box.Prof
		if pr then pr.MaxUp = (st.Susp and st.Susp.Up or 0.17) + 0.02 end
		local width = pr and math.max(pr.W * 0.94, 0.4) or math.max(box.S.X * 0.88, 0.45)
		-- running gear baked into a solid mesh: ours, from the measured spec (GearKit)
		local spec = (#list < 2 and pr) and GearKit.Parse(box.Part) or nil
		if spec then
			list = {}
			local holder = m:FindFirstChild("TrackLinks")
			if not holder then holder = Instance.new("Model"); holder.Name = "TrackLinks"; holder.Parent = m end
			-- (WheelPaint on the template: the running gear's real paint, where the measured colour came out wrong - the
			--  Shermans' wheels are olive drab like the hull)
			local paint = m:GetAttribute("WheelPaint") or box.Part:GetAttribute("GearPaint") or Color3.fromRGB(90, 92, 80)
			local drive = box.Part:GetAttribute("GearDrive") or "F"
			local gx = box.Part:GetAttribute("GearX") or pr.X
			st.Gear = st.Gear or {}
			st.Bogies = st.Bogies or {}
			-- the sprocket and idler sit exactly in the bend at each end of the recorded track: their centre where the
			-- track's top and bottom are a radius apart from the end, their size the bend's own (the measured ones were
			-- often too big or too low, so they hung below the track or out past it)
			local thk0 = math.clamp(width * 0.15, 0.1, 0.16)
			-- (the wheel touches the very tip of the track's end and the top run above it: a raised sprocket or idler
			--  - Pz IV, Pz III - with the track running down diagonally under it is sized by that, not by the whole
			--  height of the track there)
			local function endWheel(front)
				local n = #pr.Top
				local kt = front and 1 or n
				local tipY = (pr.Top[kt] + pr.Bot[kt]) / 2
				local zTip = pr.Z0 + (kt - 1) * pr.Step
				for j = 2, n do
					local k = front and j or (n - j + 1)
					local r = pr.Top[k] - tipY
					if r > 0.1 and (j - 1) * pr.Step >= r then
						local sz = front and 1 or -1
						return zTip + sz * r, tipY, math.max(0.12, r - thk0 * 1.1)
					end
				end
			end
			for _, g in spec do
				-- (the measured sprocket / idler kept where it was measured, but never bigger than the track loop
				--  around it: it may not poke out through the links or hang below them)
				if g.Kind == "F" or g.Kind == "B" then
					local n = #pr.Top
					local i = math.clamp(math.floor((g.Z - pr.Z0) / pr.Step + 0.5) + 1, 1, n)
					local room = math.min(pr.Top[i] - g.Y, g.Y - pr.Bot[i])
					local zEnd = g.Kind == "F" and pr.Z0 or (pr.Z0 + (n - 1) * pr.Step)
					room = math.min(room, math.abs(g.Z - zEnd)) - thk0 * 1.05
					if room > 0.1 and g.R > room then g.R = room end
				end
				local kind = g.Kind == "R" and "R" or (g.Kind == "O" and "O" or (g.Kind == drive and "S" or "I"))
				-- (GearWS / GearWI / GearWO / GearWR on the Track box: that kind of wheel's own width, where the default would
				--  stick out of the hull - the Char B1's sprocket sits in a shallow recess behind its skirt)
				local ww = box.Part:GetAttribute("GearW" .. kind) or width * (g.DX and 0.42 or (kind == "R" and 0.62 or (kind == "O" and 0.5 or 0.66)))
				local rpS, rcS, gin = box.Part:GetAttribute("GearRP"), box.Part:GetAttribute("GearRC"), box.Part:GetAttribute("GearIn")
				-- (a family with modelled wheels - WheelSet on the template - uses those instead of the measured rings)
				local wset = GearKit.HasSet and GearKit.HasSet(m:GetAttribute("WheelSet")) and m:GetAttribute("WheelSet") or nil
				local prof = (not wset and kind == "R" and rpS and rcS and gin and not g.DX) and GearKit.Profiled(rpS, rcS, g.R, sx) or nil
				-- ends and rollers in the colours measured off the model's own (GearRCF / GearRCB / GearRCO)
				local paintK, tyreK = paint, box.Part:GetAttribute("GearTire")
				local rcs = box.Part:GetAttribute(g.Kind == "O" and "GearRCO" or (g.Kind == "F" and "GearRCF" or (g.Kind == "B" and "GearRCB" or "")))
				if typeof(rcs) == "string" and rcs ~= "" and not m:GetAttribute("WheelPaint") then
					local cols = rcs:split(";")
					local function c(i) local f = (cols[i] or cols[1]):split(","); return Color3.fromRGB(tonumber(f[1]), tonumber(f[2]), tonumber(f[3])) end
					paintK, tyreK = c(4), c(10)
				end
				-- (same light correction as the profiled road wheels: a shade down, rubber tyres dark)
				if GearKit.Shade then
					if m:GetAttribute("WheelPaint") then paintK = Color3.new(math.min(1, paintK.R / 0.8), math.min(1, paintK.G / 0.8), math.min(1, paintK.B / 0.8)) end
					paintK = GearKit.Shade(paintK)
					if tyreK and (kind == "R" or kind == "O") then tyreK = GearKit.Rubber(GearKit.Shade(tyreK)) end
				end
				-- (the modelled wheels are lit as PBR surfaces with their own grime texture over the paint: they take the
				--  paint at its own shade, not the darkened one the flat rings need)
				local pM = Color3.new(math.min(1, paintK.R / 0.72 * 0.8), math.min(1, paintK.G / 0.72 * 0.8), math.min(1, paintK.B / 0.72 * 0.8))
				local pcs = wset and GearKit.MeshPieces(wset, kind, g.R, ww, pM, tyreK, sx) or nil
				local parts = {}
				pcs = pcs or prof or GearKit.Pieces(kind, g.R, ww, paintK, tyreK)
				for _, pc in pcs do
					local q = pc.Mesh and pc.Mesh:Clone() or Instance.new("Part"); q.Name = "Gear"; q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false
					q.CastShadow = false; if pc.Shape then q.Shape = pc.Shape end; q.Size = pc.Size; q.Color = pc.Color; q.Material = pc.Material
					q.TopSurface = Enum.SurfaceType.Smooth; q.BottomSurface = Enum.SurfaceType.Smooth
					-- (made on the tank, inside its hull, until the first update puts it on its wheel station: a new part
					--  sits at the world origin otherwise)
					q.CFrame = rc; q.Parent = holder
					table.insert(parts, { P = q, Off = pc.Off })
				end
				local w = { Pseudo = true, Z = g.Z, Y = g.Y, R = g.R, X = prof and (sx * gin) or (gx + sx * (g.DX or 0)), Side = sx, Road = kind == "R", Off = 0, Vel = 0, Ang = 0, Parts = parts,
					-- (GearSpinS / GearSpinI on the Track box: the radius the links wrap that wheel at, where it's drawn smaller
					--  than the bend - it turns at the track's speed there, not faster)
					SpinR = box.Part:GetAttribute("GearSpin" .. kind) }
				table.insert(st.Gear, w)
				table.insert(list, w)
			end
			-- the suspension that joins the road wheels, as the model's own had it (GearBogie on the Track box):
			--   VVSS  (M10, M4, M7): pairs of wheels on a bogie - two swing arms from the wheel hubs up to the
			--         bogie's pivot, the volute spring housing above it, a skid on top
			--   Leaf  (Pz IV family): pairs on a leaf-spring bogie - a rocker link between the hubs and a short
			--         arm up to the hull bracket
			--   Torsion (Pz III, M18, M24, SU-76M, Wespe, KV, ISU, StuG-type hulls): one trailing arm per wheel up to
			--         its torsion-bar hub in the hull
			local style = box.Part:GetAttribute("GearBogie")
			local roads = {}
			for _, w in list do if w.Road then table.insert(roads, w) end end
			table.sort(roads, function(p, q) return p.Z < q.Z end)
			if style and #roads > 0 then
				local R = roads[1].R
				local rp = box.Part:GetAttribute("GearRP")
				local depth = 0.08
				if typeof(rp) == "string" then depth = tonumber(rp:split(",")[1]) or depth end
				local gin = box.Part:GetAttribute("GearIn") or (pr.X and math.abs(pr.X) - pr.W / 2) or 1
				-- VVSS arms are outboard, in plain view; leaf-spring bogies and torsion arms sit inboard of the wheels
				local xo = style == "VVSS" and sx * (gin + depth + 0.035) or sx * (gin - 0.06)
				local col = m:GetAttribute("WheelSet") and Color3.new(paint.R * 0.85, paint.G * 0.85, paint.B * 0.85) or Color3.new(paint.R * 0.72, paint.G * 0.72, paint.B * 0.72)
				local function mk(size, shape)
					local q = Instance.new("Part"); q.Name = "Gear"; q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false
					q.CastShadow = false; q.Size = size; q.Color = col; q.Material = Enum.Material.SmoothPlastic
					if shape then q.Shape = shape end
					q.TopSurface = Enum.SurfaceType.Smooth; q.BottomSurface = Enum.SurfaceType.Smooth; q.CFrame = rc; q.Parent = holder
					return q
				end
				local groups = {}
				if style == "Torsion" then
					for _, w in roads do table.insert(groups, { w }) end
				else
					for k = 1, #roads - 1, 2 do table.insert(groups, { roads[k], roads[k + 1] }) end
				end
				for _, g in groups do
					local bg = { Style = style, W = g, X = xo, R = R, Side = sx, Parts = {} }
					bg.Arms = {}
					for _ = 1, #g do table.insert(bg.Arms, mk(Vector3.new(0.07, R * 0.28, 1))) end
					bg.Hubs = {}
					for _ = 1, #g do table.insert(bg.Hubs, mk(Vector3.new(0.08, R * 0.42, R * 0.42), Enum.PartType.Cylinder)) end
					bg.Pivot = mk(Vector3.new(0.1, R * 0.5, R * 0.5), Enum.PartType.Cylinder)
					if style == "VVSS" then
						-- (the modelled bracket casting with its two volute springs, when the family has one)
						local hm = WheelMeshFolder and m:GetAttribute("WheelSet") and WheelMeshFolder:FindFirstChild(m:GetAttribute("WheelSet") .. "_Housing_P")
						if hm then
							local sc = R * 1.2 / hm:GetAttribute("SY")
							local q = hm:Clone(); q.Name = "Gear"; q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false
							q.CastShadow = false; q.Color = col; q.Material = Enum.Material.SmoothPlastic
							q.Size = Vector3.new(hm:GetAttribute("SX"), hm:GetAttribute("SY"), hm:GetAttribute("SZ")) * sc; q.CFrame = rc; q.Parent = holder
							bg.Housing = q; bg.HousingMesh = true
						else
							bg.Housing = mk(Vector3.new(0.12, R * 1.1, R * 0.7))
							bg.Skid = mk(Vector3.new(0.1, R * 0.18, R * 1.5))
						end
					elseif style == "Leaf" then
						bg.Link = mk(Vector3.new(0.07, R * 0.24, 1))
					end
					table.insert(st.Bogies, bg)
				end
			end
			-- the baked running gear on this side goes while ours is out
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") and p:GetAttribute("GearMesh") == sx then p.LocalTransparencyModifier = 1; table.insert(ch.Hidden, p) end
			end
		end
		local thk = math.clamp(width * 0.15, 0.1, 0.16)
		local cx = pr and pr.X or box.C.X
		local zlo, zhi = box.C.Z - box.S.Z / 2 + thk / 2, box.C.Z + box.S.Z / 2 - thk / 2
		-- the fixed ends when the wheels don't span the run (merged running gear): from the track box
		local ends = {}
		local zmin, zmax = math.huge, -math.huge
		for _, w in list do zmin = math.min(zmin, w.Z - w.R); zmax = math.max(zmax, w.Z + w.R) end
		if #list < 2 or (zmax - zmin) < box.S.Z * 0.75 then
			local r = box.S.Y * 0.45
			local yb = box.C.Y - box.S.Y / 2 + r
			ends = { { box.C.Z - box.S.Z / 2 + r, yb, r }, { box.C.Z + box.S.Z / 2 - r, yb, r }, { box.C.Z, yb, r } }
		end
		local circ = {}
		for _, w in list do table.insert(circ, { w.Z, w.Y, w.R }) end
		for _, e in ends do table.insert(circ, e) end
		local path = pr and profilePath(pr, thk, list)   -- (no recorded track mesh: the model keeps its own)
		if path and path.P > 2 then
			-- hide this side's own track: long, narrow, low parts lying in the run (whatever they're called)
			local lowY = math.huge
			for _, p in path.Poly do lowY = math.min(lowY, p.Y) end
			local tex
			-- the model's own track meshes, as TrackProfile tagged them (exact); untagged models: found by shape
			local tagged, wide = {}, {}
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") and p:GetAttribute("TrackMesh") and not wheelPart[p] and not NOT_TRACK(p.Name) and not p:FindFirstAncestor("TrackLinks") then
					local c = rc:PointToObjectSpace(p.Position)
					local R = rc:ToObjectSpace(p.CFrame).Rotation
					local ex = math.abs(R.RightVector.X) * p.Size.X + math.abs(R.UpVector.X) * p.Size.Y + math.abs(R.LookVector.X) * p.Size.Z
					-- (never a merged chassis piece spanning the hull: that one carries the wheels too)
					if ex < width * 4 and c.X - ex / 2 <= cx + width / 2 and c.X + ex / 2 >= cx - width / 2 then table.insert(tagged, p)
					elseif ex >= width * 4 then table.insert(wide, p) end
				end
			end
			for _, p in tagged do
				p.LocalTransparencyModifier = 1; table.insert(ch.Hidden, p)
				local id = p:GetAttribute("Tex") or (p:IsA("MeshPart") and p.TextureID ~= "" and p.TextureID) or nil
				if id and not tex then tex = id end
			end
			-- only one-piece tracks spanning both sides were tagged: those are the track (they hold no wheels)
			if #tagged == 0 and #wide > 0 then
				for _, p in wide do
					if not table.find(ch.Hidden, p) then p.LocalTransparencyModifier = 1; table.insert(ch.Hidden, p) end
					local id = p:GetAttribute("Tex") or (p:IsA("MeshPart") and p.TextureID ~= "" and p.TextureID) or nil
					if id and not tex then tex = id end
				end
				tagged = wide
			end
			for _, p in (#tagged > 0 and {} or m:GetDescendants()) do
				if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "Track" and not wheelPart[p] and p ~= root and not p:FindFirstAncestor("TrackLinks") then
					local c = rc:PointToObjectSpace(p.Position)
					local R = rc:ToObjectSpace(p.CFrame).Rotation
					local sz = p.Size
					local ex = math.abs(R.RightVector.X) * sz.X + math.abs(R.UpVector.X) * sz.Y + math.abs(R.LookVector.X) * sz.Z
					local ez = math.abs(R.RightVector.Z) * sz.X + math.abs(R.UpVector.Z) * sz.Y + math.abs(R.LookVector.Z) * sz.Z
					local ey = math.abs(R.RightVector.Y) * sz.X + math.abs(R.UpVector.Y) * sz.Y + math.abs(R.LookVector.Y) * sz.Z
					local named = p.Name:lower():find("track") ~= nil
					if (named and math.sign(c.X) == sx) or (math.abs(c.X - cx) < width and ex < width * 1.8 and ez > path.P * 0.3 and c.Y - ey / 2 < lowY + 0.5) then
						p.LocalTransparencyModifier = 1; table.insert(ch.Hidden, p)
						if p:IsA("MeshPart") and not tex then
							local id = p:GetAttribute("Tex") or (p.TextureID ~= "" and p.TextureID) or nil
							if id and (id ~= mainTex or named) then tex = id end
						end
					end
				end
			end
			tex = tex or TRACK_TEX
			-- fine links, like the real thing (the shoe pattern of the texture repeats every 4)
			local pitch = math.clamp(width * 0.24, 0.14, 0.26)
			-- (the B1's cast shoes are big: about 63 a side on the real tank, each a deep rounded pad)
			if (m:GetAttribute("TrackStyle") or "") == "Butterfly" then pitch = math.clamp(width * 0.6, 0.26, 0.36) end
			local n = math.max(20, math.floor(path.P / pitch)); pitch = path.P / n
			local links = {}
			-- the links live inside the tank's own model, so anything outlining the tank (your green / selected
			-- yellow / revealed red Highlights) wraps the tracks too
			local holder = m:FindFirstChild("TrackLinks")
			if not holder then holder = Instance.new("Model"); holder.Name = "TrackLinks"; holder.Parent = m end
			-- the links in the colour of the model's own track (untextured, plain coloured track meshes), else steel;
			-- a Sherman's rubber blocks dark rubber
			local style = m:GetAttribute("TrackStyle") or STYLE[m:GetAttribute("Susp") or ""] or "Plate"
			local linkCol = STEEL
			for _, p in ch.Hidden do
				if p:IsA("BasePart") and not (p:IsA("MeshPart") and p.TextureID ~= "") and not p:FindFirstChildWhichIsA("SurfaceAppearance") then
					local h, s, v = p.Color:ToHSV()
					if v < 0.42 and v > 0.08 and s < 0.35 then linkCol = Color3.new(p.Color.R * 0.6, p.Color.G * 0.6, p.Color.B * 0.6); break end
				end
			end
			if style == "Rubber" then linkCol = RUBBER_BLOCK end
			-- (the B1's cast shoes: dark, weathered steel with a rust-brown cast)
			if style == "Butterfly" then linkCol = Color3.fromRGB(66, 60, 52) end
			-- (the B1's shoes carry their pattern as real relief: no tread texture over them)
			local textured = style ~= "Butterfly"
			local lsize = Vector3.new(width, thk, pitch * (style == "Butterfly" and 0.99 or 0.93))
			for k = 1, n do
				local l = takeLink(textured)
				l.Color = linkCol; l.Size = lsize; l.Transparency = 0; l.LocalTransparencyModifier = 0
				if textured then
					local ov = ((k - 1) % 4) * pitch
					for _, t in texOf[l] or NOTEX do t.Texture = tex; t.StudsPerTileU = width; t.StudsPerTileV = pitch * 4; t.OffsetStudsV = ov; t.Transparency = 0 end
				end
				l.CFrame = rc; l.Parent = holder
				links[k] = l
			end
			ch.Sides[sx] = { Links = links, N = n, X = cx, Thk = thk, Width = width, Wheels = list, Ends = ends, Zlo = zlo, Zhi = zhi, Path = path, Prof = pr, Dirty = true,
				Style = style, LinkCol = linkCol }
		end
	end
	local all = true
	for sx in boxes do if not ch.Tried[sx] then all = false end end
	ch.Partial = (not all) or nil
	st.Chain = ch
	st.HideCheck = os.clock()
	-- (a parked tank wakes for it: the new side's running gear is placed with the rest)
	st.Parked = false
end
-- the detail on one side's links (built for the nearest tanks only, dropped again further out)
local function buildDetail(st)
	local ch = st.Chain
	if not ch or ch.Detail then return end
	local holder = st.Model:FindFirstChild("TrackLinks")
	if not holder then return end
	-- (one side per call: a side's modelled links are a few hundred meshes, so a tank's detail arrives over two
	--  frames instead of one long hitch; Detail is set once every side has its own)
	ch.DetailPart = true
	local doneOne = false
	for _, sd in ch.Sides do
		if sd.Det then continue end
		if doneOne then break end
		doneOne = true
		local P = sd.Path.P / sd.N
		local spec = detailFor(sd.Style, sd.Width, sd.Thk, P)
		local c = sd.LinkCol
		-- (guide horns: the same steel, a touch brighter where the wheels polish them)
		local horn = Color3.new(math.min(1, c.R * 1.12), math.min(1, c.G * 1.12), math.min(1, c.B * 1.12))
		if sd.Style == "Rubber" then horn = Color3.fromRGB(48, 46, 43) end
		sd.Det = {}
		-- modelled links: the plain box steps aside and the mesh takes its place
		local set = LinkMeshes and MESH_SET[sd.Style]
		if set and LinkMeshes:FindFirstChild(set[1]) then
			-- (height scale: the plate's own thickness, but never stretched far beyond the link's length - round
			--  features like the B1's lumps stay round)
			local k3 = math.min(sd.Thk / 0.16, P * 2.2)
			-- (the B1's shoes stand deep off the track: nearly as deep as they are long)
			if sd.Style == "Butterfly" then k3 = P * 0.9 end
			-- (bare worn steel, a shade lighter than the plain links since metal reads darker)
			local dcol = Color3.new(math.min(1, c.R * 1.3), math.min(1, c.G * 1.25), math.min(1, c.B * 1.2))
			local keepTex = workspace:GetAttribute("FidOff_TrackTex")
			local byName = {}
			for k, l in sd.Links do
				local name = set[(k - 1) % #set + 1]
				local ms = byName[name]
				if not ms then
					local src = LinkMeshes:FindFirstChild(name)
					ms = { Src = src, Size = Vector3.new(sd.Width * src:GetAttribute("NX"), k3 * src:GetAttribute("NY"), P * src:GetAttribute("NZ")), Off = CFrame.new(0, k3 * src:GetAttribute("CY"), 0) }
					byName[name] = ms
				end
				local q = takeDet(name, ms.Src)
				q.Size = ms.Size
				q.Color = dcol
				q.Transparency = 0
				q.LocalTransparencyModifier = l.LocalTransparencyModifier
				q.Parent = holder
				l.Transparency = 1
				table.insert(sd.Det, { P = q, K = k, Off = ms.Off, Src = name })
			end
			-- (the plates, invisible now, stand aside: see linksOut)
			if not keepTex then linksOut(sd) end
			sd.MeshDet = true
			sd.Need = true
			continue
		end
		-- (the butterfly shoe: the plain link becomes just its body)
		if sd.Style == "Butterfly" then
			for _, l in sd.Links do
				l:SetAttribute("FullSize", l.Size)
				l.Size = Vector3.new(sd.Width * 0.34, l.Size.Y, l.Size.Z)
			end
		end
		for k = 1, sd.N do
			for _, d in spec do
				if d.Every == 1 or k % d.Every == 0 then
					local q = Instance.new(d.Class or "Part"); q.Name = "LinkDetail"; q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false
					q.CastShadow = false; q.Material = Enum.Material.SmoothPlastic; q.Size = d.Size
					if d.Shape then q.Shape = d.Shape end
					q.Color = d.Col == "horn" and horn or (d.Col == "steel" and Color3.fromRGB(58, 56, 52)
						or (d.Col == "rib" and Color3.new(math.min(1, c.R * 1.35), math.min(1, c.G * 1.3), math.min(1, c.B * 1.25)) or c))
					q.TopSurface = Enum.SurfaceType.Smooth; q.BottomSurface = Enum.SurfaceType.Smooth
					q.LocalTransparencyModifier = sd.Links[k].LocalTransparencyModifier
					q.Parent = holder
					table.insert(sd.Det, { P = q, K = k, Off = d.Off })
				end
			end
		end
		sd.Need = true
	end
	local all = true
	for _, sd in ch.Sides do if not sd.Det then all = false end end
	if all then ch.Detail = true end
end
local function dropDetail(st)
	local ch = st.Chain
	if not (ch and (ch.Detail or ch.DetailPart)) then return end
	ch.Detail = nil; ch.DetailPart = nil
	local holder = st.Model and st.Model:FindFirstChild("TrackLinks")
	for _, sd in ch.Sides do
		for _, d in (sd.Det or {}) do if d.Src then giveDet(d.Src, d.P) else d.P:Destroy() end end
		sd.Det = nil
		sd.MeshDet = nil
		for _, l in sd.Links do local fs = l:GetAttribute("FullSize"); if fs then l.Size = fs end; if not sd.LinksOut then l.Transparency = 0 end end
		linksIn(sd, holder)
		sd.Need = true
	end
end
local function along(path, s)
	s = s % path.P
	local cum, poly = path.Cum, path.Poly
	-- (binary search on the cumulative lengths)
	local lo, hi = 1, #poly
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if cum[mid] <= s then lo = mid else hi = mid - 1 end
	end
	local p, q = poly[lo], poly[lo % #poly + 1]
	local seg = cum[lo + 1] - cum[lo]
	return p:Lerp(q, seg > 0 and (s - cum[lo]) / seg or 0), (q - p).Unit
end

-- ---------------- the world, for the suspension's rays ----------------
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
local function refreshFilter()
	local ex = { squads, fx }
	for _, n in { "DamageFX", "LegendarySet", "Junk" } do local f = workspace:FindFirstChild(n); if f then table.insert(ex, f) end end
	local ch = game:GetService("Players").LocalPlayer.Character
	if ch then table.insert(ex, ch) end
	rp.FilterDescendantsInstances = ex
end
refreshFilter()
task.spawn(function() while true do task.wait(3); refreshFilter() end end)

local function scan(folder)
	for _, m in folder:GetChildren() do if m:IsA("Model") and m:FindFirstChild("Root") then setup(m) end end
	folder.ChildAdded:Connect(function(m) task.wait(0.2); if m:IsA("Model") then setup(m) end end)
	folder.ChildRemoved:Connect(function(m) local st = tanks[m]; if st then dropChain(st) end; tanks[m] = nil end)
end
for _, f in squads:GetChildren() do scan(f) end
squads.ChildAdded:Connect(scan)
-- (the test switch, flipped mid-session: every modelled side's plate Textures come back, or go again)
workspace:GetAttributeChangedSignal("FidOff_TrackTex"):Connect(function()
	local keep = workspace:GetAttribute("FidOff_TrackTex")
	for _, st in tanks do
		local ch = st.Chain
		if ch then
			local holder = st.Model:FindFirstChild("TrackLinks")
			for _, sd in ch.Sides do
				if sd.MeshDet then
					if keep then linksIn(sd, holder) else linksOut(sd) end
				end
			end
		end
	end
end)

-- ---------------- every frame ----------------
local lastExhaust, lastRank = 0, 0
local EMPTY = table.freeze({})
-- (the frame's moves, gathered for one BulkMoveTo: kept and cleared each frame, not made anew)
local moveList, moveCF = {}, {}
local allowed = {}
local chainBudget = 1
-- ADAPTIVE QUALITY: the frame time is watched; on a device that's struggling (under ~40 fps for a few seconds)
-- fewer tanks get link-by-link chains and modelled links, and under ~25 fps fewer again. It steps back up once
-- frames have been comfortable (over ~55 fps) for a while. (The nearest tanks always keep their chains.)
local TIERS = { { 12, 6 }, { 7, 3 }, { 4, 1 } }
local tier, emaFT, tierT = 1, 1 / 60, 0
local function adapt(dt, now)
	emaFT += (dt - emaFT) * 0.05
	-- (a PC: always the full counts - only the player's own Potato setting picks the simplest tracks)
	if IS_PC and not workspace:GetAttribute("FidOff_TankTiers") then
		local lp = game:GetService("Players").LocalPlayer
		local g = lp and lp:FindFirstChild("PlayerGui") and lp.PlayerGui:FindFirstChild("Garage")
		local want = (g and g:GetAttribute("Potato")) and 3 or 1
		if want ~= tier then
			tier = want; tierT = now
			MAX_CHAINS, DETAIL_MAX = TIERS[tier][1], TIERS[tier][2]
			lastRank = 0
		end
		return
	end
	if now - tierT < 4 then return end
	local want = tier
	if emaFT > 1 / 25 then want = math.min(3, tier + 1)
	elseif emaFT > 1 / 40 then want = math.max(tier, 2)
	elseif emaFT < 1 / 55 and now - tierT > 12 then want = math.max(1, tier - 1) end
	-- (Potato mode: always the simplest tracks)
	local lp = game:GetService("Players").LocalPlayer
	local g = lp and lp:FindFirstChild("PlayerGui") and lp.PlayerGui:FindFirstChild("Garage")
	if g and g:GetAttribute("Potato") then want = 3 end
	if want ~= tier then
		tier = want; tierT = now
		MAX_CHAINS, DETAIL_MAX = TIERS[tier][1], TIERS[tier][2]
		lastRank = 0
	end
end
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	adapt(dt, now)
	dt = math.min(dt, 0.05)
	local camCF = workspace.CurrentCamera.CFrame
	local cam = camCF.Position
	local camLook = camCF.LookVector
	local cosHalf = math.cos(math.rad(workspace.CurrentCamera.FieldOfView * 0.5 * 1.9))
	local doExhaust = now - lastExhaust > 0.25
	if doExhaust then lastExhaust = now end
	-- which tanks may have chains: the nearest MAX_CHAINS within range (re-ranked twice a second)
	if now - lastRank > 0.5 then
		lastRank = now
		local list = {}
		for m, st in tanks do
			if m.Parent and not st.NoChain then
				local d = (st.Root.Position - cam).Magnitude
				if d < (st.Chain and CHAIN_FAR or CHAIN_NEAR) then table.insert(list, { st, d }) end
			end
		end
		table.sort(list, function(a, b) return a[2] < b[2] end)
		allowed = {}
		for i = 1, math.min(#list, MAX_CHAINS) do allowed[list[i][1]] = true end
		-- the nearest few within reach get the detailed links
		local want = {}
		local nd = 0
		for i = 1, #list do
			local st, d = list[i][1], list[i][2]
			if d < DETAIL_NEAR and nd < DETAIL_MAX and st.Chain and not st.Chain.Partial then nd += 1; want[st] = true end
		end
		-- (one detailed set built per pass - each costs a few ms - and the ranking comes round again soon after
		--  if more are waiting, so a crowd of tanks arriving at once never makes one long hitch)
		local built = false
		for m2, st in tanks do
			if want[st] then
				if not (st.Chain and st.Chain.Detail) then
					if not built then built = true; buildDetail(st) else lastRank = now - 0.42 end
				end
			elseif st.Chain and (st.Chain.Detail or st.Chain.DetailPart) then dropDetail(st) end
		end
	end
	table.clear(moveList); table.clear(moveCF)
	chainBudget = 1
	local parkOK = not workspace:GetAttribute("FidOff_Parked")
	local bgX
	for m, st in tanks do
		-- (gone, or taken out of this player's world by SessionView - another player's battle: its chain goes too,
		--  instead of being left lying where the tank last was)
		if not m:IsDescendantOf(workspace) then dropChain(st); tanks[m] = nil; continue end
		local root = st.Root
		local dead = m:GetAttribute("Destroyed")
		if doExhaust and st.Dust then
			-- dust: what's under each track, and how fast it's driving over it (none standing still or far away)
			local spd = dead and 0 or math.abs(m:GetAttribute("Speed") or 0)
			local far = (root.Position - cam).Magnitude > 220
			for _, e in st.Dust do
				local rate = 0
				if spd > 1.5 and not far then
					local a = e.Parent
					local hit = workspace:Raycast(a.WorldPosition + root.CFrame.UpVector * 0.6, root.CFrame.UpVector * -2.2, rp)
					local d = hit and DUST[hit.Material.Name]
					if hit and d == nil then d = DUST_DEFAULT end
					if d then
						if e.Color.Keypoints[1].Value ~= d[1] then e.Color = ColorSequence.new(d[1]) end
						rate = math.clamp((spd - 1.5) / 11, 0, 1) * 26 * d[2]
					end
				end
				if math.abs(e.Rate - rate) > 0.5 then e.Rate = rate end
			end
		end
		if doExhaust then
			local spd = dead and 0 or (m:GetAttribute("Speed") or 0)
			local load = math.clamp(math.abs(spd) / 13, 0, 1)
			local rate = 5 + load * 28
			for _, e in st.Exhaust do
				e.Enabled = not dead
				if e.Rate ~= rate then e.Rate = rate; e.Speed = NumberRange.new(1.2 + load * 2, 2.2 + load * 3.5) end
			end
		end
		local rc = root.CFrame
		local dist = (rc.Position - cam).Magnitude
		-- (a tank off screen is brought up to date only every 6th frame: its travel since then is caught up all at
		--  once, as LastCF is left where it was)
		if dist > 20 and (rc.Position - cam).Unit:Dot(camLook) < cosHalf then
			st.OffN = (st.OffN or 0) + 1
			if st.OffN % 6 ~= 0 then continue end
		end
		-- how far each side has really travelled since last frame: the hull's run forward plus its turn
		local dF, dYaw = 0, 0
		-- (the links ride on the hull: any change to it at all - a pitch over a bump included - moves them)
		local changed = not st.LastCF or not st.LastCF:FuzzyEq(rc, 1e-4)
		if st.LastCF and not dead then
			local rel = st.LastCF:ToObjectSpace(rc)
			dF = -rel.Position.Z
			local _, yaw = rel:ToOrientation()
			dYaw = yaw
			if math.abs(dF) > 6 then dF = 0; dYaw = 0 end         -- (a teleport, not a drive)
		end
		st.LastCF = rc
		local ds = { [-1] = dF - dYaw * (st.Size.X * 0.4), [1] = dF + dYaw * (st.Size.X * 0.4), [0] = dF }
		-- the steering: the front wheels turned to the curve the vehicle is driving (yaw rate against speed over the
		-- wheelbase); straight ahead when it stops turning, held where it is when it stops
		if dt > 0 and math.abs(dF) / dt > 0.4 then
			local want = math.atan((dYaw / dt) * st.Size.Z * 0.55 / (dF / dt))
			st.Steer = (st.Steer or 0) + (math.clamp(want, -0.5, 0.5) - (st.Steer or 0)) * math.min(1, dt * 5)
		end
		-- chains come and go with distance
		-- a wreck keeps its own (static) track meshes: its moving chain goes, so nothing is left lying
		-- where it was if the wreck is shoved, thrown or towed
		if dead then
			if st.Chain then dropChain(st) end
			st.NoChain = true
		end
		if st.Rebuild then st.Rebuild = nil; if st.Chain then dropChain(st) end end
		-- (at most one new chain a frame, nearest first as the ranking found them)
		if allowed[st] and (not st.Chain or st.Chain.Partial) and not st.NoChain then
			if chainBudget > 0 then chainBudget -= 1; buildChain(st) end
		elseif st.Chain and not allowed[st] then dropChain(st) end
		if dist > WHEEL_NEAR then continue end
		local moving = math.abs(dF) > 1e-4 or math.abs(dYaw) > 1e-5
		-- PARKED: a hull that hasn't moved (to 1e-4 studs - any drive, pitch, recoil rock or hit shove on the server's
		-- HullRide moves it) with every spring settled on its ground has nothing to work out: its rays would find the
		-- same ground and its joints would be written with the same values. So that work is skipped until the hull
		-- moves, its chain or gear is built or dropped, it dies - or every ~half second, a check in case the ground
		-- under it changed (a crater, debris). Waking carries on from where each wheel sits: nothing snaps.
		local parkSkip = parkOK and st.Parked and not changed and st.ParkChain == st.Chain and st.ParkDead == (dead or false) and now < (st.ParkCheck or 0)
		local settled = parkOK and not changed
		-- suspension: each road wheel finds the ground under it (only when there's anything to see)
		local susp = st.Chain ~= nil and not dead
		for _, w in (parkSkip and EMPTY or st.Wheels) do
			if w.M.Parent then
				local side = w.Side
				w.Ang = (w.Ang or 0) - ds[side] / w.R
				local off = w.Off
				if susp and w.Road then
					local sp = st.Susp
					local up, down = math.min(sp.Up, w.R * 0.85), math.min(sp.Down, w.R * 0.6)
					-- the ground under this wheel against flat ground at rest, up the hull's own axis: higher pushes
					-- the wheel up its arm, lower (or nothing - the tank's in the air) lets it hang on its spring
					local gy = wheelGround(rc, w, st.Floor, down, rp)
					local want = -down
					-- (past its travel the wheel hits the bump stop and is shoved up with the track - it never sinks into
					--  the links that a bump has pushed up under it)
					-- (the track tented over a bump nearby lifts the wheels riding on it too)
					local sd = st.Chain and st.Chain.Sides[side]
					if sd and sd.Ground then
						for _, gp in sd.Ground do
							if gp[2] then
								local ty = gp[2] + sd.Thk - 0.42 * math.max(0, math.abs(w.Z - gp[1]) - w.R * 0.3)
								if not gy or ty > gy then gy = ty end
							end
						end
					end
					-- (no further than the real arm's travel: at the bump stop the wheel stops, and anything higher
					--  lifts the whole hull - HullRide on the server - instead of the wheel climbing into the hull)
					if gy then want = math.clamp(gy - st.Floor, -down, up) end
					-- (slammed up its arm by a sudden edge: a knock from the hull)
					if w.LastWant and moving and want - w.LastWant > 0.09 then st.Hit = math.max(st.Hit or 0, want - w.LastWant) end
					w.LastWant = want
					-- a damped spring, so it bounces and settles (soft Christie springs bounce more than leaf springs)
					w.Vel += ((want - off) * sp.K - w.Vel * sp.C) * dt
					off += w.Vel * dt
					off = math.clamp(off, -down - 0.03, up)
					-- (the ground / track is hard: the wheel is never left sunk in it while its spring catches up)
					if off < want - 0.02 then off = want - 0.02; if w.Vel < 0 then w.Vel = 0 end end
					if settled and (math.abs(w.Vel) > 1e-3 or math.abs(off - want) > 5e-4) then settled = false end
				else
					off += (0 - off) * math.min(1, dt * 8)
					if settled and math.abs(off) > 5e-4 then settled = false end
				end
				if math.abs(off - w.Off) > 0.003 and st.Chain and st.Chain.Sides[side] then st.Chain.Sides[side].Dirty = true end
				w.Off = off
				if w.Steer then
					w.M.C0 = CFrame.new(0, off + (w.Lift or 0), 0) * w.C0 * CFrame.Angles(0, st.Steer or 0, 0) * CFrame.Angles(w.Ang, 0, 0)
				else
					w.M.C0 = CFrame.new(0, off + (w.Lift or 0), 0) * w.C0 * CFrame.Angles(w.Ang, 0, 0)
				end
			end
		end
		-- our own running gear (GearKit): sprung, turning with its track, placed with the links
		if st.Gear and st.Chain and not parkSkip then
			for _, w in st.Gear do
				w.Ang = (w.Ang or 0) - ds[w.Side] / (w.SpinR or w.R)
				local off = w.Off
				if not dead and w.Road then
					local sp = st.Susp
					local up, down = math.min(sp.Up, w.R * 0.85), math.min(sp.Down, w.R * 0.6)
					local gy = wheelGround(rc, w, st.Floor, down, rp)
					local want = -down
					local sd = st.Chain.Sides[w.Side]
					if sd and sd.Ground then
						for _, gp in sd.Ground do
							if gp[2] then
								local ty = gp[2] + sd.Thk - 0.42 * math.max(0, math.abs(w.Z - gp[1]) - w.R * 0.3)
								if not gy or ty > gy then gy = ty end
							end
						end
					end
					if gy then want = math.clamp(gy - st.Floor, -down, up) end
					if w.LastWant and moving and want - w.LastWant > 0.09 then st.Hit = math.max(st.Hit or 0, want - w.LastWant) end
					w.LastWant = want
					w.Vel += ((want - off) * sp.K - w.Vel * sp.C) * dt
					off = math.clamp(off + w.Vel * dt, -down - 0.03, up)
					if off < want - 0.02 then off = want - 0.02; if w.Vel < 0 then w.Vel = 0 end end
					if settled and (math.abs(w.Vel) > 1e-3 or math.abs(off - want) > 5e-4) then settled = false end
				end
				local moved = math.abs(off - w.Off) > 0.003
				if moved and st.Chain.Sides[w.Side] then st.Chain.Sides[w.Side].Dirty = true end
				w.Off = off
				if moving or changed or moved or not w.Placed then
					w.Placed = true
					local cf = rc * CFrame.new(w.X, w.Y + off + (w.Lift or 0), w.Z) * CFrame.Angles(w.Ang, 0, 0)
					for _, pc in w.Parts do
						if pc.P.Parent then table.insert(moveList, pc.P); table.insert(moveCF, cf * pc.Off) end
					end
				end
			end
		end
		if not parkSkip then
			st.Parked = settled
			st.ParkChain = st.Chain; st.ParkDead = dead or false
			st.ParkCheck = now + 0.4 + math.random() * 0.2
		end
		-- the knock (one at a time, louder for a harder hit; within earshot only)
		if st.Hit then
			if st.Knock and now - (st.LastKnock or 0) > 0.22 and dist < 110 then
				st.LastKnock = now
				local k = st.Knock
				-- (the Settings sound-effects slider, as TankAudio)
				local pg = game.Players.LocalPlayer:FindFirstChild("PlayerGui")
				local gar = pg and pg:FindFirstChild("Garage")
				local vol = (gar and gar:GetAttribute("Volume")) or 1
				k.Volume = math.clamp(st.Hit * 2.2, 0.12, 0.6) * vol
				k.PlaybackSpeed = 0.72 + math.random() * 0.16
				k.TimePosition = 0
				k:Play()
			end
			st.Hit = nil
		end
		-- (each bogie remembers its own first placing: one flag for the whole tank left every bogie built after it -
		--  the second side of a two-frame chain, or a chain rebuilt after a drop - at the world origin until the tank
		--  moved, since dropChain never cleared it. 18 Dec 2026)
		if st.Bogies and st.Chain then
			local function put(p, cf) if p and p.Parent then table.insert(moveList, p); table.insert(moveCF, cf) end end
			-- a bar from point a to point b (in the Root's side plane, at x)
			local function bar(p, x, za, ya, zb, yb)
				local A, B = Vector3.new(x, ya, za), Vector3.new(x, yb, zb)
				local L = (B - A).Magnitude
				if L < 1e-3 then return end
				p.Size = Vector3.new(p.Size.X, p.Size.Y, L)
				put(p, rc * CFrame.lookAt((A + B) / 2, B, Vector3.xAxis:Cross((B - A).Unit).Magnitude > 0.1 and Vector3.xAxis:Cross((B - A).Unit) or Vector3.yAxis))
			end
			local function at(z, y) return rc * CFrame.new(bgX, y, z) end
			for _, bg in st.Bogies do
				if not (moving or changed or not bg.Placed) then continue end
				bg.Placed = true
				bgX = bg.X
				local R = bg.R
				local hubs = {}
				for k, w in bg.W do hubs[k] = { w.Z, w.Y + w.Off + (w.Lift or 0) } end
				for k, h in hubs do put(bg.Hubs[k], rc * CFrame.new(bg.X, h[2], h[1]) * CFrame.Angles(0, 0, 0)) end
				if bg.Style == "Torsion" then
					-- trailing arm: from the hub forward-up to the torsion bar's hub on the hull
					local h = hubs[1]
					local pz, py = h[1] - R * 0.9, h[2] + R * 0.55 - (bg.W[1].Off or 0)
					bar(bg.Arms[1], bg.X, h[1], h[2], pz, py)
					put(bg.Pivot, rc * CFrame.new(bg.X, py, pz))
				else
					local h1, h2 = hubs[1], hubs[2]
					local mz = (h1[1] + h2[1]) / 2
					local my = (h1[2] + h2[2]) / 2
					local off = ((bg.W[1].Off or 0) + (bg.W[2].Off or 0)) / 2
					local py = my + R * (bg.Style == "VVSS" and 0.75 or 0.6) - off * 0.5
					put(bg.Pivot, rc * CFrame.new(bg.X, py, mz))
					bar(bg.Arms[1], bg.X, h1[1], h1[2], mz, py)
					bar(bg.Arms[2], bg.X, h2[1], h2[2], mz, py)
					if bg.Housing then
						if bg.HousingMesh then
							put(bg.Housing, rc * CFrame.new(bg.X - bg.Side * 0.04, py + R * 0.56, mz) * CFrame.Angles(0, bg.Side > 0 and math.pi or 0, 0))
						else
							put(bg.Housing, rc * CFrame.new(bg.X, py + R * 0.62, mz))
							put(bg.Skid, rc * CFrame.new(bg.X, py + R * 1.2, mz))
						end
					end
					if bg.Link then bar(bg.Link, bg.X, h1[1], h1[2], h2[1], h2[2]) end
				end
			end
		end
		-- the chains
		local ch = st.Chain
		if ch then
			if now - (st.HideCheck or 0) > 1 then
				st.HideCheck = now
				for _, p in ch.Hidden do if p.Parent then p.LocalTransparencyModifier = 1 end end
			end
			-- (the side DamageFX has thrown, while its thrown track is showing - a wreck keeps it - else the server's)
			local thrown = m:GetAttribute("TrackThrownSide")
			local broken = thrown ~= nil or (m:GetAttribute("Mod_Track") ~= nil and not dead)
			local brokenSide = thrown or (broken and ((m:GetAttribute("TrackSide") == "R") and 1 or -1) or 0)
			for sx, sd in ch.Sides do
				local hide = sx == brokenSide
				if hide ~= (sd.Hidden or false) then
					sd.Hidden = hide
					for _, l in sd.Links do l.LocalTransparencyModifier = hide and 1 or 0 end
					for _, d in (sd.Det or {}) do d.P.LocalTransparencyModifier = hide and 1 or 0 end
					-- (shown again after a repair: lay it round the wheels where the tank is NOW - it had been left
					-- where the tank was when the track broke, a loop of track floating in the air behind it)
					if not hide then sd.Need = true; sd.Dirty = true; sd.Placed = false end
				end
				if hide then continue end
				-- the ground under the bottom run (detailed tanks, while they move): every 0.3 studs along it
				if ch.Detail and sd.Prof and (moving or changed or not sd.Ground) then
					local pr = sd.Prof
					local z0, z1 = pr.Z0, pr.Z0 + (#pr.Bot - 1) * pr.Step
					local low = math.huge
					for _, v in pr.Bot do if v < low then low = v end end
					local gr, diff = {}, not sd.Ground
					local k = 0
					for z = z0, z1 + 1e-3, 0.3 do
						k += 1
						local top = rc:PointToWorldSpace(Vector3.new(sd.X, low + 1.4, z))
						local hit = workspace:Raycast(top, rc.UpVector * -2.2, rp)
						local gy = hit and rc:PointToObjectSpace(hit.Position).Y or nil
						-- (only what stands up above flat ground matters)
						if gy and gy < low + 0.02 then gy = nil end
						gr[k] = { z, gy }
						local o = sd.Ground and sd.Ground[k]
						if not diff and ((o and o[2]) ~= gy) and math.abs((o and o[2] or -9) - (gy or -9)) > 0.01 then diff = true end
					end
					sd.Ground = gr
					if diff then sd.Dirty = true end
				elseif not ch.Detail and sd.Ground then
					sd.Ground = nil; sd.Dirty = true
				end
				if sd.Dirty then
					sd.Dirty = false
					local circ = {}
					for _, w in sd.Wheels do table.insert(circ, { w.Z, w.Y + w.Off, w.R }) end
					for _, e in sd.Ends do table.insert(circ, e) end
					local path = sd.Prof and profilePath(sd.Prof, sd.Thk, sd.Wheels, sd.Ground) or outline(circ, sd.Thk, sd.Zlo, sd.Zhi)
					if path then sd.Path = path end
					sd.Need = true
				end
				st.TrackOff = st.TrackOff or {}
				st.TrackOff[sx] = ((st.TrackOff[sx] or 0) + ds[sx]) % 100000
				if moving or changed or sd.Need or not sd.Placed then
					sd.Need = false; sd.Placed = true
					local path = sd.Path
					-- (the loop's length changes a little as the wheels ride up and down; the links' spacing follows that
					--  smoothly - taking each frame's length as it came made every link far round the loop twitch back
					--  and forth while the suspension worked, the whole track seeming to bounce)
					local want = path.P / sd.N
					sd.PitchS = sd.PitchS and (sd.PitchS + (want - sd.PitchS) * math.min(1, dt * 2.5)) or want
					local pitch = sd.PitchS
					-- (and the spacing is measured out both ways from the middle of the bottom run, so what slack there
					--  is goes half to each end instead of all piling up at one)
					local half = sd.N * 0.25
					local base = st.TrackOff[sx] + (want - pitch) * half
					local det = sd.Det
					local cfs
					if det then cfs = sd.CfBuf or {}; sd.CfBuf = cfs end
					-- each link is a rigid plate between two pins, and both pins ride on the path: the link lies along
					-- the chord between them (so where the path bends, the links bridge the bend like a real track -
					-- they never fold over each other at a corner, which they did when each took the line's own direction)
					-- (the pins found in one walk round the path, in order: link k hangs from pin k to pin k + 1. Each pin
					--  was looked up twice before, by binary search - as one link's back pin and the next one's front)
					local pins = sd.PinBuf or {}; sd.PinBuf = pins
					local poly, cum, P = path.Poly, path.Cum, path.P
					local np = #poly
					local s = base % P
					local i
					do
						local lo, hi = 1, np
						while lo < hi do
							local mid = (lo + hi + 1) // 2
							if cum[mid] <= s then lo = mid else hi = mid - 1 end
						end
						i = lo
					end
					local N = sd.N
					for k = 1, N + 1 do
						if k > 1 then
							s += pitch
							if s >= P then s -= P; i = 1 end
						end
						while i < np and cum[i + 1] <= s do i += 1 end
						local pp, qq = poly[i], poly[i % np + 1]
						local seg = cum[i + 1] - cum[i]
						pins[k] = pp:Lerp(qq, seg > 0 and (s - cum[i]) / seg or 0)
					end
					-- (plates back from standing aside: shown now, in the frame they're laid round the wheels)
					if sd.Reveal and not sd.LinksOut then
						sd.Reveal = nil
						local tr = sd.MeshDet and 1 or 0
						for _, l in sd.Links do l.Transparency = tr; setTex(l, true) end
					end
					-- (plates standing aside while modelled links are out: only the modelled links are placed)
					local plates = not sd.LinksOut
					local links = sd.Links
					local sxX = sd.X
					for k = 1, N do
						local pa, pb = pins[k], pins[k + 1]
						local pt = (pa + pb) / 2
						local dv = pb - pa
						local d = dv.Magnitude > 1e-4 and dv.Unit or select(2, along(path, (k - 1) * pitch + base))
						local p = Vector3.new(sxX, pt.Y, pt.X)
						local cf = rc * CFrame.lookAt(p, p + Vector3.new(0, d.Y, d.X), Vector3.new(0, -d.X, d.Y))
						if plates then
							local l = links[k]
							-- (a plate streamed out with its tank isn't moved)
							if l.Parent then table.insert(moveList, l); table.insert(moveCF, cf) end
						end
						if cfs then cfs[k] = cf end
					end
					if det then
						for _, dd in det do
							local cf = cfs[dd.K]
							if cf and dd.P.Parent then table.insert(moveList, dd.P); table.insert(moveCF, cf * dd.Off) end
						end
					end
				end
			end
		end
	end
	if #moveList > 0 then workspace:BulkMoveTo(moveList, moveCF, Enum.BulkMoveMode.FireCFrameChanged) end
end)