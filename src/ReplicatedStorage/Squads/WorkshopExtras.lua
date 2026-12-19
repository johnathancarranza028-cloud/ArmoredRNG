--[[
	WorkshopExtras — the rest of the works at work. Built by WorkshopLife.Build, run by WorkshopLife.SetActive, with
	WorkshopLife's kit (rigs, outfits, Blender clips). Places are in the life-size hall's coordinates (LAYOUT_K 1.6).
	  MAIN    the production tally chalked on the back wall (it goes up with every upgrade you buy); the steam
	          whistle on the roof blows for the shift change: men come in from the yard and others go off
	  LIGHT   the radio bench: a fitter in headphones testing a tank set; the test track behind the hall, where a
	          T-60 laps through the mud and over a log ramp
	  HEAVY   a KV gun tube on trestles, two men running the bore brush through it; a KV turret turning on the
	          traverse test stand
	  SPG     two range officers with binoculars on the ridge; a clerk chalks each gun's hits on the range card
	  ARTY    rounds passed hand to hand from the ammunition trailer up into the middle Priest; after each salvo
	          the empty case is thrown out
	The foreman walks over to whichever line you pick (its work lamps come on); buying an upgrade puts a weld
	flash on that line's tank and stencils the upgrade's name on its hull.
]]
local X = {}
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local K
local M = Enum.Material
local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
local I = CFrame.identity
local WHISTLE_SND = "rbxassetid://9114369509"
local ARC_SND = "rbxassetid://132585245765788"
local ENGINE_SND = "rbxassetid://81463666314251"
local CHALK = Color3.fromRGB(232, 232, 220)
local DATA = setmetatable({}, { __mode = "k" })
local CREW_FRONT = "USSR"        -- whose crews and officer are being dressed (the platoon yard follows your front)
local OFFICER_STYLE = nil
local function A(x, y, z) return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0)) end
local function vol()
	local pl = Players.LocalPlayer
	local g = pl and pl:FindFirstChild("PlayerGui") and pl.PlayerGui:FindFirstChild("Garage")
	return (g and g:GetAttribute("Volume")) or 1
end
local function smooth(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end

-- ---------------- outfits ----------------
local DRESS = {}
local function suit(r, top, bottom, arms)
	K.colour(r, { "UpperTorso" }, top, K.CLOTH); K.colour(r, K.ARMS_U, arms or top, K.CLOTH); K.colour(r, K.ARMS_L, arms or top, K.CLOTH)
	K.colour(r, { "LowerTorso" }, bottom, K.CLOTH); K.colour(r, K.LEGS, bottom, K.CLOTH)
end
local function front(r) local ut = K.sz(r, "UpperTorso"); return ut, -ut.Z / 2 - 0.03 end
-- the radio fitter: work shirt and waistcoat, check cap, tank-set headphones over it
DRESS.Radioman = function(r, skin)
	local SHIRT, VEST = Color3.fromRGB(112, 114, 100), Color3.fromRGB(50, 48, 44)
	suit(r, SHIRT, Color3.fromRGB(58, 56, 52))
	K.rolled(r, SHIRT, skin)
	local ut, FZ = front(r)
	for _, sx in { -1, 1 } do K.wear(r, "UpperTorso", "Waistcoat", Vector3.new(ut.X * 0.44, ut.Y * 0.8, 0.05), CFrame.new(sx * ut.X * 0.235, -ut.Y * 0.09, FZ), VEST, K.CLOTH) end
	for k = 0, 3 do K.wear(r, "UpperTorso", "VestButton", Vector3.new(0.05, 0.09, 0.09), CFrame.new(0.06, 0.25 - k * 0.22, FZ - 0.05) * CFrame.Angles(0, math.rad(90), 0), K.BRASS, M.Metal, CYL) end
	K.hat(r, "FlatCap", K.NEWSBOY, K.PLAID, 1.03, K.CAP_OFF)
	local h = K.sz(r, "Head")
	local BAND = Color3.fromRGB(36, 36, 34)
	-- the spring band arches over the cap: a top piece and two shoulders down to the earpieces
	local topY = h.Y / 2 + 0.36
	K.wear(r, "Head", "PhoneBand", Vector3.new(h.X * 0.7, 0.07, 0.12), CFrame.new(0, topY, 0.12), BAND, M.Metal)
	for _, sx in { -1, 1 } do
		local a = Vector3.new(sx * h.X * 0.35, topY, 0.12)
		local b = Vector3.new(sx * (h.X / 2 + 0.17), 0.12, 0.08)
		K.wear(r, "Head", "PhoneBandSide", Vector3.new(0.07, (b - a).Magnitude + 0.06, 0.1), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.rad(90), 0, 0), BAND, M.Metal)
		K.wear(r, "Head", sx < 0 and "EarpieceL" or "EarpieceR", Vector3.new(0.16, 0.44, 0.44), CFrame.new(sx * (h.X / 2 + 0.1), -0.06, 0.06), Color3.fromRGB(26, 24, 22), M.SmoothPlastic, CYL)
	end
	K.boots(r)
end
-- the bore-brush men: navy boiler suits, watch caps, leather gloves
DRESS.Borer = function(r, skin)
	local NAVY = Color3.fromRGB(42, 50, 68)
	suit(r, NAVY, NAVY)
	K.colour(r, { "LeftHand", "RightHand" }, Color3.fromRGB(118, 92, 60), M.Leather)
	local ut, FZ = front(r)
	K.wear(r, "UpperTorso", "ChestPocket", Vector3.new(0.42, 0.4, 0.05), CFrame.new(-0.32, 0.18, FZ), NAVY:Lerp(Color3.new(0, 0, 0), 0.2), K.CLOTH)
	K.wear(r, "LowerTorso", "Belt", Vector3.new(K.sz(r, "LowerTorso").X + 0.08, 0.16, K.sz(r, "LowerTorso").Z + 0.08), CFrame.new(0, 0.12, 0), Color3.fromRGB(70, 50, 34), M.Leather)
	K.hat(r, "WatchCap", K.WATCHCAP, K.WATCHTEX, 1, CFrame.new(0, 0.58, 0.02) * CFrame.Angles(0, math.pi, 0))
	K.boots(r)
end
-- the turret-stand tester: khaki boiler suit, tweed cap
DRESS.Tester = function(r, skin)
	local KH = Color3.fromRGB(100, 96, 66)
	suit(r, KH, KH)
	K.rolled(r, KH, skin)
	local ut, FZ = front(r)
	K.wear(r, "UpperTorso", "ChestPocket", Vector3.new(0.42, 0.4, 0.05), CFrame.new(0.32, 0.18, FZ), KH:Lerp(Color3.new(0, 0, 0), 0.2), K.CLOTH)
	K.hat(r, "FlatCap", K.NEWSBOY, K.TWEED, 1.03, K.CAP_OFF, Vector3.new(0.8, 0.7, 0.5))
	K.boots(r)
end
-- the foreman: dark jacket with lapels over a waistcoat and tie, check cap
DRESS.Foreman = function(r, skin)
	local COAT, TROU = Color3.fromRGB(54, 56, 60), Color3.fromRGB(62, 62, 64)
	suit(r, COAT, TROU)
	local ut, FZ = front(r)
	K.wear(r, "UpperTorso", "ShirtFront", Vector3.new(0.36, 0.7, 0.05), CFrame.new(0, 0.28, FZ), Color3.fromRGB(196, 192, 178), K.CLOTH)
	K.wear(r, "UpperTorso", "Tie", Vector3.new(0.14, 0.56, 0.05), CFrame.new(0, 0.26, FZ - 0.03), Color3.fromRGB(110, 40, 34), K.CLOTH)
	for _, sx in { -1, 1 } do
		K.wear(r, "UpperTorso", "Lapel", Vector3.new(0.22, 0.8, 0.05), CFrame.new(sx * 0.27, 0.24, FZ - 0.035) * CFrame.Angles(0, 0, math.rad(sx * 16)), COAT:Lerp(Color3.new(0, 0, 0), 0.25), K.CLOTH)
	end
	for k = 0, 1 do K.wear(r, "UpperTorso", "CoatButton", Vector3.new(0.05, 0.1, 0.1), CFrame.new(0.1, -0.25 - k * 0.3, FZ - 0.04) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(30, 30, 30), M.SmoothPlastic, CYL) end
	-- the jacket's skirts, one panel on each thigh so the legs never pass through them
	for _, leg in { "LeftUpperLeg", "RightUpperLeg" } do
		local s = K.sz(r, leg)
		K.wear(r, leg, "CoatSkirt", Vector3.new(s.X + 0.06, s.Y * 0.42, s.Z + 0.06), CFrame.new(0, s.Y * 0.29, 0), COAT, K.CLOTH)
	end
	K.hat(r, "FlatCap", K.NEWSBOY, K.PLAID, 1.03, K.CAP_OFF, Vector3.new(0.55, 0.55, 0.6))
	K.boots(r, Color3.fromRGB(30, 24, 20))
end
-- shift men: quilted cotton jackets (telogreika) and caps
DRESS.Shift = function(r, skin)
	local n = tonumber(r.Name:match("%d+")) or 1
	local JACK = ({ Color3.fromRGB(64, 70, 60), Color3.fromRGB(52, 54, 58), Color3.fromRGB(78, 70, 56) })[n % 3 + 1]
	suit(r, JACK, Color3.fromRGB(56, 54, 50))
	local ut, FZ = front(r)
	-- the quilting: stitched bands round the body
	for k = 0, 3 do K.wear(r, "UpperTorso", "Quilt", Vector3.new(ut.X + 0.05, 0.04, ut.Z + 0.05), CFrame.new(0, 0.42 - k * 0.3, 0), JACK:Lerp(Color3.new(0, 0, 0), 0.3), K.CLOTH) end
	K.wear(r, "UpperTorso", "JacketCollar", Vector3.new(ut.X * 0.8, 0.18, ut.Z + 0.12), CFrame.new(0, ut.Y / 2 - 0.04, 0), JACK:Lerp(Color3.new(0, 0, 0), 0.15), K.CLOTH)
	if n % 2 == 0 then K.hat(r, "WatchCap", K.WATCHCAP, K.WATCHTEX, 1, CFrame.new(0, 0.58, 0.02) * CFrame.Angles(0, math.pi, 0))
	else K.hat(r, "FlatCap", K.NEWSBOY, n % 3 == 0 and K.PLAID or K.TWEED, 1.03, K.CAP_OFF) end
	K.boots(r)
end
-- a sentry: khaki tunic, belt, steel helmet, rifle slung on his back (Soviet at the range, US at the battery)
DRESS.Sentry = function(r, skin)
	local us = r.Name:find("US") ~= nil
	local TUNIC = us and Color3.fromRGB(104, 92, 64) or Color3.fromRGB(122, 114, 78)
	local TROU = us and Color3.fromRGB(88, 78, 56) or Color3.fromRGB(104, 98, 70)
	suit(r, TUNIC, TROU)
	local ut, FZ = front(r)
	local lt = K.sz(r, "LowerTorso")
	K.wear(r, "LowerTorso", "Belt", Vector3.new(lt.X + 0.08, 0.18, lt.Z + 0.08), CFrame.new(0, 0.14, 0), us and Color3.fromRGB(150, 138, 100) or Color3.fromRGB(86, 56, 34), us and M.Fabric or M.Leather)
	for _, sx in { -0.3, 0.3 } do K.wear(r, "LowerTorso", "AmmoPouch", Vector3.new(0.32, 0.3, 0.16), CFrame.new(sx, 0.1, -lt.Z / 2 - 0.1), us and Color3.fromRGB(150, 138, 100) or Color3.fromRGB(86, 56, 34), M.Leather) end
	K.wear(r, "UpperTorso", "Collar", Vector3.new(ut.X * 0.62, 0.2, ut.Z + 0.1), CFrame.new(0, ut.Y / 2 - 0.02, 0), TUNIC, K.CLOTH)
	-- the rifle across his back: wooden stock and fore-end, the barrel and bolt
	local back = CFrame.new(0, 0.1, ut.Z / 2 + 0.14) * CFrame.Angles(0, 0, math.rad(28))
	K.wear(r, "UpperTorso", "RifleStock", Vector3.new(0.16, 2.6, 0.12), back * CFrame.new(0, -0.5, 0), Color3.fromRGB(110, 72, 40), M.Wood)
	K.wear(r, "UpperTorso", "RifleBarrel", Vector3.new(0.07, 1.5, 0.07), back * CFrame.new(0, 1.5, 0), Color3.fromRGB(46, 46, 46), M.Metal)
	K.wear(r, "UpperTorso", "RifleSling", Vector3.new(0.06, ut.Y * 1.2, 0.04), CFrame.new(0.1, 0, FZ - 0.01) * CFrame.Angles(0, 0, math.rad(-32)), Color3.fromRGB(90, 70, 46), M.Leather)
	K.boots(r)
	local src = SQ:FindFirstChild("HelmetMeshes") and SQ.HelmetMeshes:FindFirstChild("SSh40")
	local head = r:FindFirstChild("Head")
	if src and head then
		local k = head.Size.X / 0.6374
		local hm = src:Clone(); hm.Name = "Helmet"
		hm.Size = us and Vector3.new(0.9944 * 1.06, 0.6502 * 0.86, 0.9562 * 1.06) * k or Vector3.new(0.9944, 0.6502, 0.9562) * k
		hm.Color = us and Color3.fromRGB(80, 86, 60) or Color3.fromRGB(70, 84, 56); hm.Material = M.SmoothPlastic
		hm.Anchored = false; hm.CanCollide = false; hm.CanQuery = false; hm.CanTouch = false; hm.Massless = true
		hm.CFrame = head.CFrame * CFrame.new(0, (us and 0.19 or 0.2104) * k, 0.0191 * k) * CFrame.Angles(0, math.rad(-90), 0)
		local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = hm; w.Parent = hm
		hm.Parent = r
	end
end
DRESS.SentryUS = DRESS.Sentry
DRESS.Ammo = function(r, skin) DRESS.Shift(r, skin) end
DRESS.Smoker = function(r, skin) DRESS.Shift(r, skin) end
DRESS.Loader = function(r, skin) DRESS.Shift(r, skin) end
-- range officers: khaki tunic (gymnastyorka) with belt and cross strap, dark blue breeches, high boots, peaked cap
DRESS.Observer = function(r, skin)
	local sty = OFFICER_STYLE or {}
	local TUNIC, BREECH = sty.tunic or Color3.fromRGB(124, 116, 78), sty.breech or Color3.fromRGB(50, 56, 76)
	suit(r, TUNIC, BREECH)
	local ut, FZ = front(r)
	local lt = K.sz(r, "LowerTorso")
	local BELT = Color3.fromRGB(86, 56, 34)
	K.wear(r, "LowerTorso", "Belt", Vector3.new(lt.X + 0.08, 0.18, lt.Z + 0.08), CFrame.new(0, 0.14, 0), BELT, M.Leather)
	K.wear(r, "LowerTorso", "Buckle", Vector3.new(0.22, 0.16, 0.04), CFrame.new(0, 0.14, -lt.Z / 2 - 0.06), K.BRASS, M.Metal)
	K.wear(r, "UpperTorso", "CrossStrap", Vector3.new(0.12, ut.Y * 1.25, 0.04), CFrame.new(0.05, -0.05, FZ - 0.01) * CFrame.Angles(0, 0, math.rad(-38)), BELT, M.Leather)
	K.wear(r, "UpperTorso", "CrossStrapBack", Vector3.new(0.12, ut.Y * 1.25, 0.04), CFrame.new(0.05, -0.05, -FZ + 0.01) * CFrame.Angles(0, 0, math.rad(38)), BELT, M.Leather)
	for _, sx in { -1, 1 } do K.wear(r, "UpperTorso", "BreastPocket", Vector3.new(0.36, 0.34, 0.04), CFrame.new(sx * 0.38, 0.22, FZ), TUNIC:Lerp(Color3.new(0, 0, 0), 0.15), K.CLOTH) end
	K.wear(r, "UpperTorso", "Collar", Vector3.new(ut.X * 0.62, 0.2, ut.Z + 0.1), CFrame.new(0, ut.Y / 2 - 0.02, 0), TUNIC, K.CLOTH)
	-- breeches flare at the thigh; tall boots to the knee
	for _, leg in { "LeftUpperLeg", "RightUpperLeg" } do
		local s = K.sz(r, leg)
		K.wear(r, leg, "BreechFlare", Vector3.new(s.X + 0.14, s.Y * 0.4, s.Z + 0.12), CFrame.new(leg == "LeftUpperLeg" and -0.04 or 0.04, -s.Y * 0.08, 0), BREECH, K.CLOTH)
	end
	K.colour(r, { "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" }, Color3.fromRGB(28, 26, 24), M.Leather)
	for _, n in { "LeftLowerLeg", "RightLowerLeg" } do
		local s = K.sz(r, n)
		K.wear(r, n, "BootShaft", Vector3.new(s.X + 0.05, s.Y * 0.9, s.Z + 0.05), CFrame.new(0, -s.Y * 0.03, 0), Color3.fromRGB(28, 26, 24), M.Leather)
	end
	-- the peaked cap: khaki crown, black band (armour and artillery), black peak, red star
	local h = K.sz(r, "Head")
	K.wear(r, "Head", "CapBand", Vector3.new(0.28, h.X + 0.08, h.X + 0.08), CFrame.new(0, h.Y / 2 - 0.06, 0.02) * CFrame.Angles(0, 0, math.rad(90)), sty.band or Color3.fromRGB(26, 26, 26), M.Fabric, CYL)
	K.wear(r, "Head", "CapCrown", Vector3.new(0.2, h.X + 0.36, h.X + 0.36), CFrame.new(0, h.Y / 2 + 0.15, 0.06) * CFrame.Angles(math.rad(-4), 0, math.rad(90)), sty.crown or TUNIC, K.CLOTH, CYL)
	K.wear(r, "Head", "CapPeak", Vector3.new(h.X * 0.72, 0.05, 0.36), CFrame.new(0, h.Y / 2 - 0.17, -h.Z / 2 - 0.12) * CFrame.Angles(math.rad(-18), 0, 0), Color3.fromRGB(20, 20, 20), M.SmoothPlastic)
	K.wear(r, "Head", "CapStar", Vector3.new(0.04, 0.16, 0.16), CFrame.new(0, h.Y / 2 - 0.04, -h.Z / 2 - 0.06) * CFrame.Angles(0, math.rad(90), 0), sty.badge or Color3.fromRGB(190, 30, 26), sty.badge and M.Metal or M.SmoothPlastic, CYL)
end
-- the platoon commander, dressed for your front
DRESS.Officer = function(r, skin)
	if CREW_FRONT == "US" then
		OFFICER_STYLE = { tunic = Color3.fromRGB(104, 92, 64), breech = Color3.fromRGB(150, 128, 96), band = Color3.fromRGB(80, 56, 36), crown = Color3.fromRGB(104, 92, 64), badge = K.BRASS }
	elseif CREW_FRONT == "Germany" then
		OFFICER_STYLE = { tunic = Color3.fromRGB(92, 98, 86), breech = Color3.fromRGB(70, 74, 70), band = Color3.fromRGB(36, 40, 36), crown = Color3.fromRGB(92, 98, 86), badge = Color3.fromRGB(200, 200, 196) }
	else
		OFFICER_STYLE = nil
	end
	DRESS.Observer(r, skin)
	OFFICER_STYLE = nil
end
-- the range clerk: white shirt, black waistcoat, sleeve garters, grey trousers, cap
DRESS.Clerk = function(r, skin)
	local SHIRT, VEST = Color3.fromRGB(214, 210, 196), Color3.fromRGB(34, 34, 36)
	suit(r, SHIRT, Color3.fromRGB(84, 84, 86))
	local ut, FZ = front(r)
	for _, sx in { -1, 1 } do K.wear(r, "UpperTorso", "Waistcoat", Vector3.new(ut.X * 0.44, ut.Y * 0.8, 0.05), CFrame.new(sx * ut.X * 0.235, -ut.Y * 0.09, FZ), VEST, K.CLOTH) end
	for _, a in K.ARMS_U do local s = K.sz(r, a); K.wear(r, a, "Garter", Vector3.new(s.X + 0.05, 0.1, s.Z + 0.05), CFrame.new(0, -s.Y * 0.15, 0), Color3.fromRGB(40, 40, 42), K.CLOTH) end
	K.hat(r, "FlatCap", K.NEWSBOY, K.TWEED, 1.03, K.CAP_OFF, Vector3.new(0.6, 0.6, 0.62))
	K.boots(r, Color3.fromRGB(30, 24, 20))
end
-- the Priest crews: US Army olive drab wool shirt and trousers, canvas leggings, web belt, M1 helmet
DRESS.Gunner = function(r, skin)
	local SHIRT, TROU = Color3.fromRGB(104, 92, 64), Color3.fromRGB(88, 78, 56)
	suit(r, SHIRT, TROU)
	local n = tonumber(r.Name:match("%d+")) or 1
	if n % 2 == 0 then K.rolled(r, SHIRT, skin) end
	local ut, FZ = front(r)
	local lt = K.sz(r, "LowerTorso")
	local WEB = Color3.fromRGB(150, 138, 100)
	K.wear(r, "LowerTorso", "WebBelt", Vector3.new(lt.X + 0.1, 0.2, lt.Z + 0.1), CFrame.new(0, 0.12, 0), WEB, M.Fabric)
	for _, sx in { -1, 1 } do K.wear(r, "UpperTorso", "ShirtPocket", Vector3.new(0.36, 0.36, 0.04), CFrame.new(sx * 0.38, 0.2, FZ), SHIRT:Lerp(Color3.new(0, 0, 0), 0.15), K.CLOTH) end
	for _, nn in { "LeftLowerLeg", "RightLowerLeg" } do
		local s = K.sz(r, nn)
		K.wear(r, nn, "Legging", Vector3.new(s.X + 0.06, s.Y * 0.7, s.Z + 0.06), CFrame.new(0, -s.Y * 0.1, 0), Color3.fromRGB(160, 146, 106), M.Fabric)
	end
	K.colour(r, { "LeftFoot", "RightFoot" }, Color3.fromRGB(92, 62, 40), M.Leather)
	local src = SQ:FindFirstChild("HelmetMeshes") and SQ.HelmetMeshes:FindFirstChild("SSh40")
	local head = r:FindFirstChild("Head")
	if src and head then
		local k = head.Size.X / 0.6374
		local hm = src:Clone(); hm.Name = "Helmet"
		-- (the M1's lower, straighter-sided shell: the dome flattened and the rim widened a little)
		hm.Size = Vector3.new(0.9944 * 1.06, 0.6502 * 0.86, 0.9562 * 1.06) * k
		hm.Color = Color3.fromRGB(80, 86, 60); hm.Material = M.SmoothPlastic
		hm.Anchored = false; hm.CanCollide = false; hm.CanQuery = false; hm.CanTouch = false; hm.Massless = true
		hm.CFrame = head.CFrame * CFrame.new(0, 0.19 * k, 0.0191 * k) * CFrame.Angles(0, math.rad(-90), 0)
		local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = hm; w.Parent = hm
		hm.Parent = r
		-- chin strap hanging loose, as they wore it
		for _, sx in { -1, 1 } do K.wear(r, "Head", "ChinStrap", Vector3.new(0.04, 0.5, 0.08), CFrame.new(sx * (head.Size.X / 2 + 0.03), -0.05, 0.12), WEB, M.Fabric) end
	end
end

-- the platoon's tank crews: black cotton overalls and the padded tank helmet (shlemofon)
DRESS.Crew = function(r, skin)
	if CREW_FRONT == "US" then
		-- US tank crews: herringbone-twill coveralls, the fibre tanker's helmet with ear pads, goggles on the brow
		local HBT = Color3.fromRGB(110, 104, 78)
		suit(r, HBT, HBT)
		local ut, FZ = front(r)
		for _, sx in { -1, 1 } do K.wear(r, "UpperTorso", "ChestPocket", Vector3.new(0.38, 0.38, 0.05), CFrame.new(sx * 0.36, 0.18, FZ), HBT:Lerp(Color3.new(0, 0, 0), 0.18), K.CLOTH) end
		local h = K.sz(r, "Head")
		local HEL = Color3.fromRGB(86, 62, 40)
		K.wear(r, "Head", "HelmetShell", Vector3.new(h.X + 0.12, 0.52, h.Z + 0.12), CFrame.new(0, h.Y / 2 - 0.1, 0.02), HEL, M.Leather)
		for _, sx in { -0.3, 0.3 } do K.wear(r, "Head", "HelmetRib", Vector3.new(0.1, 0.12, h.Z + 0.14), CFrame.new(sx, h.Y / 2 + 0.17, 0.02), HEL:Lerp(Color3.new(0, 0, 0), 0.2), M.Leather) end
		for _, sx in { -1, 1 } do K.wear(r, "Head", "EarPad", Vector3.new(0.12, 0.5, 0.5), CFrame.new(sx * (h.X / 2 + 0.06), -0.06, 0.06), HEL, M.Leather, CYL) end
		for _, sx in { -0.24, 0.24 } do K.wear(r, "Head", "Goggle", Vector3.new(0.12, 0.3, 0.3), CFrame.new(sx, h.Y / 2 - 0.02, -h.Z / 2 - 0.1) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(60, 80, 70), M.Glass, CYL) end
		K.wear(r, "Head", "GoggleStrap", Vector3.new(h.X + 0.16, 0.08, 0.06), CFrame.new(0, h.Y / 2 - 0.02, -h.Z / 2 - 0.06), Color3.fromRGB(40, 36, 30), M.Fabric)
		K.boots(r, Color3.fromRGB(92, 62, 40))
		return
	elseif CREW_FRONT == "Germany" then
		-- Panzer crews: the black double-breasted jacket and trousers, black side cap
		local BLK = Color3.fromRGB(30, 30, 34)
		suit(r, BLK, BLK)
		local ut, FZ = front(r)
		K.wear(r, "UpperTorso", "JacketFlap", Vector3.new(ut.X * 0.55, ut.Y * 0.8, 0.05), CFrame.new(-ut.X * 0.12, -ut.Y * 0.05, FZ), BLK:Lerp(Color3.new(1, 1, 1), 0.05), K.CLOTH)
		for _, sx in { -1, 1 } do K.wear(r, "UpperTorso", "Collar", Vector3.new(0.32, 0.22, 0.05), CFrame.new(sx * 0.3, ut.Y / 2 - 0.12, FZ - 0.01) * CFrame.Angles(0, 0, math.rad(sx * 20)), BLK, K.CLOTH) end
		local h = K.sz(r, "Head")
		K.wear(r, "Head", "SideCap", Vector3.new(h.X * 0.78, 0.36, h.Z + 0.08), CFrame.new(0.06, h.Y / 2 + 0.12, 0.02) * CFrame.Angles(0, 0, math.rad(-8)), BLK, M.Fabric)
		K.wear(r, "Head", "CapFold", Vector3.new(h.X * 0.8, 0.14, h.Z + 0.12), CFrame.new(0.06, h.Y / 2 - 0.02, 0.02) * CFrame.Angles(0, 0, math.rad(-8)), BLK:Lerp(Color3.new(1, 1, 1), 0.06), M.Fabric)
		K.boots(r, Color3.fromRGB(26, 24, 22))
		return
	end
	local BLK = Color3.fromRGB(36, 38, 44)
	suit(r, BLK, BLK)
	K.colour(r, { "LeftHand", "RightHand" }, Color3.fromRGB(64, 46, 32), M.Leather)
	local ut, FZ = front(r)
	K.wear(r, "UpperTorso", "Collar", Vector3.new(1.1, 0.16, ut.Z + 0.14), CFrame.new(0, ut.Y / 2 - 0.06, 0), BLK:Lerp(Color3.new(0, 0, 0), 0.25), K.CLOTH)
	K.wear(r, "UpperTorso", "ChestPocket", Vector3.new(0.42, 0.4, 0.05), CFrame.new(-0.32, 0.18, FZ), BLK:Lerp(Color3.new(0, 0, 0), 0.3), K.CLOTH)
	local lt = K.sz(r, "LowerTorso")
	K.wear(r, "LowerTorso", "Belt", Vector3.new(lt.X + 0.08, 0.16, lt.Z + 0.08), CFrame.new(0, 0.12, 0), Color3.fromRGB(86, 56, 34), M.Leather)
	local h = K.sz(r, "Head")
	local HEL = Color3.fromRGB(30, 30, 30)
	K.wear(r, "Head", "HelmetShell", Vector3.new(h.X + 0.1, 0.5, h.Z + 0.1), CFrame.new(0, h.Y / 2 - 0.12, 0.02), HEL, M.Leather)
	for _, sx in { -0.32, 0, 0.32 } do K.wear(r, "Head", "HelmetRidge", Vector3.new(0.16, 0.16, h.Z + 0.12), CFrame.new(sx, h.Y / 2 + 0.17, 0.02), HEL:Lerp(Color3.new(1, 1, 1), 0.06), M.Leather) end
	for _, sx in { -1, 1 } do
		K.wear(r, "Head", "HelmetFlap", Vector3.new(0.1, 0.6, 0.62), CFrame.new(sx * (h.X / 2 + 0.05), -0.05, 0.08), HEL, M.Leather)
		K.wear(r, "Head", "HelmetEarpiece", Vector3.new(0.06, 0.3, 0.3), CFrame.new(sx * (h.X / 2 + 0.12), -0.05, 0.08), Color3.fromRGB(70, 70, 68), M.Metal, CYL)
	end
	K.wear(r, "Head", "HelmetBrow", Vector3.new(h.X + 0.12, 0.14, 0.1), CFrame.new(0, h.Y / 2 - 0.3, -h.Z / 2 - 0.06), HEL, M.Leather)
	K.boots(r)
end

-- ---------------- reaching: the arm put where the hand must be (forward kinematics through the rig's own joints) ----------------
local function jointChild(j, parentCF, T)
	if j:IsA("Motor6D") then return parentCF * j.C0 * T * j.C1:Inverse() end
	return parentCF * j.Attachment0.CFrame * T * j.Attachment1.CFrame:Inverse()
end
local function hrpOf(R)
	local j = R.js.Root
	if not j then return nil end
	if j:IsA("Motor6D") then return j.Part0 end
	return j.Attachment0 and j.Attachment0.Parent
end
-- solve one arm (shoulder turn and lift, elbow bend) so the middle of the hand sits on `target`; `along` (optional)
-- is a line direction the hand may slide along at little cost (a rod). sol = {y, p, e}, kept between frames.
local function solveArm(R, p, side, target, sol, along, wAlong)
	local js = R.js
	local hrp = hrpOf(R)
	local sh, el, wr = js[side .. "Shoulder"], js[side .. "Elbow"], js[side .. "Wrist"]
	if not (hrp and js.Root and js.Waist and sh and el and wr) then return end
	local lt = jointChild(js.Root, hrp.CFrame, p.Root or I)
	local ut = jointChild(js.Waist, lt, p.Waist or I)
	local function cost(y, pt, e)
		local ua = jointChild(sh, ut, A(0, y, 0) * A(pt, 0, 0))
		local la = jointChild(el, ua, A(e, 0, 0))
		local d = jointChild(wr, la, I).Position - target
		if along then
			local a = d:Dot(along)
			return (d - along * a).Magnitude + math.abs(a) * (wAlong or 0.2)
		end
		return d.Magnitude
	end
	local v = { sol.y, sol.p, sol.e }
	local lo, hi = { -110, -60, 0 }, { 110, 175, 150 }
	local best = cost(v[1], v[2], v[3])
	for _, step in { 8, 3, 1, 0.35 } do
		for _ = 1, 4 do
			local improved = false
			for k = 1, 3 do
				for _, s in { step, -step } do
					local c = { v[1], v[2], v[3] }
					c[k] = math.clamp(c[k] + s, lo[k], hi[k])
					local q = cost(c[1], c[2], c[3])
					if q < best then best = q; v = c; improved = true end
				end
			end
			if not improved then break end
		end
	end
	sol.y, sol.p, sol.e = v[1], v[2], v[3]
	p[side .. "Shoulder"] = A(0, v[1], 0) * A(v[2], 0, 0)
	p[side .. "Elbow"] = A(v[3], 0, 0)
	p[side .. "Wrist"] = I
	return best
end

-- ---------------- work poses (procedural, over the Blender idle / walk) ----------------
local POSES = {}
-- carrying a crate in both arms while walking (the walk clip under, arms round the load)
POSES.Carry = function(R, t, arg)
	local p = K.sampleClip("Walk", t * (R.rate or 1))
	p.Waist = (p.Waist or I) * A(-4, 0, 0)
	p.RightShoulder = A(0, 14, 0) * A(52, 0, 0)
	p.LeftShoulder = A(0, -14, 0) * A(52, 0, 0)
	p.RightElbow = A(58, 0, 0)
	p.LeftElbow = A(58, 0, 0)
	p.RightWrist, p.LeftWrist = I, I
	return p
end
-- a smoke break: standing easy, now and then the cigarette up to the lips (the arm reaches for the mouth)
POSES.Smoke = function(R, t, arg)
	local p = K.sampleClip("Idle", t)
	local hrp = hrpOf(R)
	local js = R.js
	if arg and (arg.up or 0) > 0.01 and hrp and js.Root and js.Waist and js.Neck then
		local lt = jointChild(js.Root, hrp.CFrame, p.Root or I)
		local ut = jointChild(js.Waist, lt, p.Waist or I)
		local head = jointChild(js.Neck, ut, p.Neck or I)
		arg.sol = arg.sol or { y = 20, p = 70, e = 120 }
		local q = {}
		solveArm(R, q, "Right", (head * CFrame.new(0.1, -0.3, -0.75)).Position, arg.sol)
		local u = arg.up
		p.RightShoulder = (p.RightShoulder or I):Lerp(q.RightShoulder or I, u)
		p.RightElbow = (p.RightElbow or I):Lerp(q.RightElbow or I, u)
		p.RightWrist = I
	end
	return p
end
-- the salute: right hand up to the helmet's brow
POSES.Salute = function(R, t, arg)
	local p = K.sampleClip("Idle", t)
	p.Neck = I
	local hrp = hrpOf(R)
	local js = R.js
	if hrp and js.Root and js.Waist and js.Neck then
		local lt = jointChild(js.Root, hrp.CFrame, p.Root or I)
		local ut = jointChild(js.Waist, lt, p.Waist or I)
		local head = jointChild(js.Neck, ut, I)
		arg.sol = arg.sol or { y = -45, p = 85, e = 115 }
		solveArm(R, p, "Right", (head * CFrame.new(0.55, 0.25, -0.5)).Position, arg.sol)
	end
	return p
end
local function idle(t) return K.sampleClip("Idle", t) end
-- binoculars up to the eyes: both arms forward and up, elbows bent, hands in front of the face
POSES.Binoc = function(R, t, arg)
	local p = idle(t)
	local u = arg and arg.up or 1
	p.RightShoulder = (p.RightShoulder or I):Lerp(A(0, 24, 0) * A(78, 0, 0), u)
	p.LeftShoulder = (p.LeftShoulder or I):Lerp(A(0, -24, 0) * A(78, 0, 0), u)
	p.RightElbow = (p.RightElbow or I):Lerp(A(118, 0, 0), u)
	p.LeftElbow = (p.LeftElbow or I):Lerp(A(118, 0, 0), u)
	p.RightWrist, p.LeftWrist = I, I
	-- a slow sweep along the range
	p.Neck = (p.Neck or I) * A(-3 * u, math.sin(t * 0.35) * 9 * u, 0)
	p.Waist = (p.Waist or I) * A(0, math.sin(t * 0.35) * 5 * u, 0)
	return p
end
-- passing a round along the chain: arms cradling it in front, the body turning from one man to the next;
-- arg.yaw = the twist (degrees, + to his left), arg.lift = lifting it up onto the vehicle
POSES.Pass = function(R, t, arg)
	local p = idle(t)
	local yaw = arg and arg.yaw or 0
	local lift = arg and arg.lift or 0
	p.Root = (p.Root or I) * A(0, yaw * 0.35, 0)
	p.Waist = A(8 - lift * 8, yaw * 0.65, 0)
	p.RightShoulder = A(0, 16, 0) * A(48 + lift * 80, 0, 0)
	p.LeftShoulder = A(0, -16, 0) * A(48 + lift * 80, 0, 0)
	p.RightElbow = A(62 - lift * 50, 0, 0)
	p.LeftElbow = A(62 - lift * 50, 0, 0)
	p.Neck = A(-8 + lift * 20, -yaw * 0.2, 0)
	p.RightWrist, p.LeftWrist = I, I
	return p
end
-- on the bore-brush staff: both hands on it at his left side, legs stepping with the push (walk clip run by
-- the distance moved, backwards on the pull)
POSES.Brush = function(R, t, arg)
	local p = K.sampleClip("Walk", arg and arg.walkT or 0)
	local push = arg and arg.push or 0
	p.Waist = A(8 + push * 6, 22, 0)
	p.RightShoulder = A(0, 76, 0) * A(36, 0, 0)
	p.LeftShoulder = A(0, -16, 0) * A(32, 0, 0)
	p.RightElbow = A(26, 0, 0)
	p.LeftElbow = A(14, 0, 0)
	p.RightWrist, p.LeftWrist = I, I
	p.Neck = A(-6, -12, 0)
	-- both hands closed round the staff, wherever his body is in the stride
	local hrp = hrpOf(R)
	if arg and arg.rodY and hrp then
		local fwd = (hrp.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
		local function onRod(dx) local q = hrp.Position + fwd * dx; return Vector3.new(q.X, arg.rodY, arg.rodZ) end
		arg.solR = arg.solR or { y = 76, p = 36, e = 26 }
		arg.solL = arg.solL or { y = -16, p = 32, e = 14 }
		solveArm(R, p, "Right", onRod(1.3), arg.solR, fwd, 0.2)
		solveArm(R, p, "Left", onRod(0.6), arg.solL, fwd, 0.2)
	end
	return p
end
-- chalking on a board: right arm up to the board, small writing strokes
POSES.Chalk = function(R, t, arg)
	local p = idle(t)
	local w = (arg and arg.write) and 1 or 0
	p.RightShoulder = A(0, 12, 0) * A(98 + math.sin(t * 11) * 5 * w, 0, math.sin(t * 7) * 4 * w)
	p.RightElbow = A(38, 0, 0)
	p.RightWrist = I
	p.Neck = (p.Neck or I) * A(-4, 0, 0)
	return p
end

-- ---------------- helpers ----------------
local function inHand(r, hand, list)
	local h = r and r:FindFirstChild(hand)
	if not h then return {} end
	local out = {}
	for _, d in list do
		local q = K.mk(r, d[1], d[2], h.CFrame * d[3], d[4], d[5], d[6])
		q.Anchored = false; q.Massless = true; q.CanQuery = false; q.CanCollide = false
		local w = Instance.new("WeldConstraint"); w.Part0 = h; w.Part1 = q; w.Parent = q
		out[d[1]] = q
	end
	return out
end
-- a turret/hull's road wheels (ground frame: -Z forward), for rolling them as it drives
local function wheelsOf(m, ground)
	local list = {}
	local _, size = m:GetBoundingBox()
	local H = size.Y
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and not d:FindFirstAncestor("Turret") and d.Transparency < 0.9 then
			local s = d.Size
			local rel = ground:ToObjectSpace(d.CFrame)
			local across = math.abs(rel.RightVector.X) > 0.9
			local round = math.abs(s.Y - s.Z) < 0.12 * math.max(s.Y, s.Z)
			if d.Name == "Wheel" or (across and round and s.X < 0.8 * s.Y and s.Y > 0.08 * H and s.Y < 0.55 * H and rel.Position.Y < 0.5 * H) then
				table.insert(list, { p = d, wg = rel, r = math.max(0.1, s.Y / 2), side = rel.Position.X > 0 and 1 or -1 })
			end
		end
	end
	return list
end
-- lowest visible point of a model
local function lowest(m)
	local lo = math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local h = d.Size / 2
			for _, c in { Vector3.new(1, -1, 1), Vector3.new(-1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1), Vector3.new(1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, 1) } do
				lo = math.min(lo, d.CFrame:PointToWorldSpace(h * c).Y)
			end
		end
	end
	return lo
end
-- which way a vehicle faces (flat): along the long side of its box, toward the end the gun's muzzle reaches
-- (neither a preview's Root nor the middle of its Barrel part can be trusted on every model)
local function frontOf(m)
	local cf, size = m:GetBoundingBox()
	local axis = size.Z >= size.X and cf.LookVector or cf.RightVector
	axis = Vector3.new(axis.X, 0, axis.Z)
	if axis.Magnitude < 0.1 then return Vector3.new(0, 0, -1) end
	axis = axis.Unit
	local c = cf.Position
	local b = m:FindFirstChild("Barrel", true)
	local far = 0
	if b and b:IsA("BasePart") then
		local h = b.Size / 2
		for _, cc in { Vector3.new(1, 1, 1), Vector3.new(-1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1) } do
			local d = (b.CFrame:PointToWorldSpace(h * cc) - c):Dot(axis)
			if math.abs(d) > math.abs(far) then far = d end
		end
	else
		local root = m:FindFirstChild("Root")
		if root then far = root.CFrame.LookVector:Dot(axis) end
	end
	return far < 0 and -axis or axis
end
local function noPhys(m)
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end end
end
local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0; e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	for k, v in props do e[k] = v end
	e.Parent = parent
	return e
end
local NS, NSK = NumberSequence.new, NumberSequenceKeypoint.new

-- the tally board's chalk: "TANKS BUILT THIS MONTH", five-bar gates, plan and total
local TALLY_BASE, TALLY_PLAN = 46, 150
-- the light tanks that take turns on the test track
local LIGHT_TANKS = { "T60", "T70", "BT7", "M3Stuart", "T26", "Pz38t", "BT5", "M2A4", "PzII", "M24", "HaGo", "R35" }
local function upgradeCount()
	local pl = Players.LocalPlayer
	local ok, t = pcall(function() return HttpService:JSONDecode(pl and pl:GetAttribute("Upgrades") or "{}") end)
	local n = 0
	if ok and type(t) == "table" then for _, v in t do if type(v) == "number" then n += v end end end
	return n
end
local function chalkLabel(parent, text, size, pos, ts, align)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = size; l.Position = pos
	l.Text = text; l.TextSize = ts; l.Font = Enum.Font.PatrickHand; l.TextColor3 = CHALK; l.TextTransparency = 0.08
	l.TextXAlignment = align or Enum.TextXAlignment.Center; l.Parent = parent
	return l
end
local function drawTally(gui, n, fresh)
	gui:ClearAllChildren()
	chalkLabel(gui, "TANKS BUILT THIS MONTH", UDim2.fromOffset(430, 40), UDim2.fromOffset(10, 6), 34)
	local ul = Instance.new("Frame"); ul.BorderSizePixel = 0; ul.BackgroundColor3 = CHALK; ul.BackgroundTransparency = 0.2
	ul.Size = UDim2.fromOffset(330, 3); ul.Position = UDim2.fromOffset(60, 46); ul.Rotation = -0.6; ul.Parent = gui
	local shown = math.min(n, 120)
	local rng = Random.new(5)
	local last
	for i = 1, shown do
		local g, j = (i - 1) // 5, (i - 1) % 5
		local row, col = g // 8, g % 8
		local x0, y0 = 22 + col * 52, 62 + row * 46
		local fr = Instance.new("Frame"); fr.BorderSizePixel = 0; fr.BackgroundColor3 = CHALK
		fr.BackgroundTransparency = 0.12 + rng:NextNumber(0, 0.15)
		if j < 4 then
			fr.Size = UDim2.fromOffset(3, 32); fr.Position = UDim2.fromOffset(x0 + j * 9 + rng:NextNumber(-1, 1), y0 + rng:NextNumber(-2, 2)); fr.Rotation = rng:NextNumber(-5, 5)
		else
			fr.Size = UDim2.fromOffset(42, 3); fr.Position = UDim2.fromOffset(x0 - 7, y0 + 15); fr.Rotation = -28 + rng:NextNumber(-4, 4)
		end
		fr.Parent = gui
		last = fr
	end
	chalkLabel(gui, "PLAN  " .. TALLY_PLAN, UDim2.fromOffset(200, 44), UDim2.fromOffset(20, 206), 32, Enum.TextXAlignment.Left)
	local done = chalkLabel(gui, "BUILT  " .. n, UDim2.fromOffset(200, 44), UDim2.fromOffset(230, 206), 36, Enum.TextXAlignment.Right)
	if n >= TALLY_PLAN then done.Text = "BUILT  " .. n .. " !" end
	if fresh and last then
		local tt = last.BackgroundTransparency
		last.BackgroundTransparency = 1
		TweenService:Create(last, TweenInfo.new(0.6), { BackgroundTransparency = tt }):Play()
		done.TextTransparency = 1
		TweenService:Create(done, TweenInfo.new(0.8), { TextTransparency = 0.08 }):Play()
		return last
	end
end

-- ---------------- build ----------------
function X.Build(f, at, life, kit)
	K = kit
	K.W.Dressers = DRESS
	K.W.Poses = POSES
	local LK = K.LK()
	local FLOOR, GRASS, CREST, PIT = 0.4 * LK, -1.1 * LK, 7 * LK, -0.8 * LK
	local O = f:GetAttribute("Origin") or Vector3.new(0, 0, 2600)
	local ex = Instance.new("Folder"); ex.Name = "Extras"; ex.Parent = life
	local data = { sounds = {}, FLOOR = FLOOR, GRASS = GRASS, CREST = CREST, PIT = PIT }
	DATA[life] = data
	local function P(name, size, cf, col, mat, shape) return K.mk(ex, name, size, cf, col, mat, shape) end
	local function man(name, k, x, y, z, yaw)
		local r = K.mechanic(ex, name, k)
		if r then r:PivotTo(at(x, y + (r:GetAttribute("RootH") or 3), z, yaw)) end
		return r
	end
	local function section(name, fn)
		local ok, e = pcall(fn)
		if not ok then warn("[Extras] " .. name .. ": " .. tostring(e)) end
	end
	local WOOD = Color3.fromRGB(112, 86, 58)
	local STEEL = Color3.fromRGB(70, 74, 76)

	-- ===== MAIN: the production tally on the back wall =====
	section("tally", function()
		local cf = at(-22, FLOOR + 5.4, -65.95)
		local board = P("TallyBoard", Vector3.new(9, 5.2, 0.15), cf, Color3.fromRGB(38, 44, 40), M.Slate)
		local FR = Color3.fromRGB(104, 78, 50)
		for _, sy in { -1, 1 } do P("TallyFrame", Vector3.new(9, 0.25, 0.25), cf * CFrame.new(0, sy * 2.725, 0.05), FR, M.Wood) end
		for _, sx in { -1, 1 } do P("TallyFrame", Vector3.new(0.25, 5.7, 0.25), cf * CFrame.new(sx * 4.625, 0, 0.05), FR, M.Wood) end
		P("ChalkLedge", Vector3.new(9, 0.12, 0.5), cf * CFrame.new(0, -2.91, 0.32), FR, M.Wood)
		for k = 0, 2 do P("Chalk", Vector3.new(0.5, 0.1, 0.1), cf * CFrame.new(-3 + k * 0.7, -2.8, 0.3 + (k % 2) * 0.1), CHALK, M.SmoothPlastic, CYL) end
		P("Duster", Vector3.new(0.9, 0.24, 0.36), cf * CFrame.new(2.8, -2.73, 0.32), Color3.fromRGB(120, 86, 52), M.Wood)
		local sg = Instance.new("SurfaceGui"); sg.Name = "Chalk"; sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 50; sg.LightInfluence = 1; sg.Parent = board
		drawTally(sg, TALLY_BASE + upgradeCount(), false)
		data.tally = { board = board, gui = sg }
	end)

	-- ===== MAIN: the shift whistle on the roof =====
	section("whistle", function()
		local wx, wz = -96, 52
		local top
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") and d.Name:find("Roof") then
				local cf, s = d.CFrame, d.Size
				local up = cf.UpVector
				if up.Y > 0.5 then
					local px = cf.Position
					local t = px.Y + (s.Y / 2 - ((O.X + wx) - px.X) * up.X - ((O.Z + wz) - px.Z) * up.Z) / up.Y
					local lp = cf:PointToObjectSpace(Vector3.new(O.X + wx, t, O.Z + wz))
					if math.abs(lp.X) <= s.X / 2 and math.abs(lp.Z) <= s.Z / 2 then top = math.max(top or -1e9, t - O.Y) end
				end
			end
		end
		top = top or 42
		local BR = Color3.fromRGB(184, 150, 74)
		P("WhistleFlange", Vector3.new(0.2, 1.1, 1.1), at(wx, top + 0.1, wz) * CFrame.Angles(0, 0, math.rad(90)), STEEL, M.Metal, CYL)
		P("WhistlePipe", Vector3.new(4.2, 0.45, 0.45), at(wx, top + 2.3, wz) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(60, 58, 54), M.Metal, CYL)
		P("WhistleValve", Vector3.new(0.9, 0.7, 0.7), at(wx, top + 4.7, wz), Color3.fromRGB(70, 66, 60), M.Metal)
		P("WhistleBowl", Vector3.new(0.5, 1.0, 1.0), at(wx, top + 5.3, wz) * CFrame.Angles(0, 0, math.rad(90)), BR, M.Metal, CYL)
		local bell = P("WhistleBell", Vector3.new(2.0, 0.9, 0.9), at(wx, top + 6.75, wz) * CFrame.Angles(0, 0, math.rad(90)), BR, M.Metal, CYL)
		P("WhistleCap", Vector3.new(0.35, 0.3, 0.3), at(wx, top + 7.9, wz), BR:Lerp(Color3.new(0, 0, 0), 0.2), M.Metal, BALL)
		-- the lever and the pull wire down to the boiler-house roof
		P("WhistleLever", Vector3.new(1.6, 0.12, 0.12), at(wx + 0.9, top + 4.85, wz), Color3.fromRGB(50, 50, 48), M.Metal)
		P("WhistleWire", Vector3.new(0.04, 4.7, 0.04), at(wx + 1.65, top + 2.5, wz), Color3.fromRGB(40, 40, 40), M.Metal)
		local mouth = P("WhistleMouth", Vector3.new(0.2, 0.2, 0.2), at(wx, top + 5.85, wz), BR, M.Metal)
		mouth.Transparency = 1
		local st = emitter(mouth, {
			Name = "Steam", Color = ColorSequence.new(Color3.fromRGB(245, 245, 245)), Size = NS({ NSK(0, 1.2), NSK(1, 11) }),
			Transparency = NS({ NSK(0, 0.25), NSK(1, 1) }), Lifetime = NumberRange.new(1.6, 3.2), Speed = NumberRange.new(7, 12),
			SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(3, 2, 0), Drag = 1.6, EmissionDirection = Enum.NormalId.Top,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), LightInfluence = 0.6,
		})
		local snd = Instance.new("Sound"); snd.Name = "Whistle"; snd.SoundId = WHISTLE_SND; snd.Volume = 0
		snd.RollOffMode = Enum.RollOffMode.InverseTapered; snd.RollOffMinDistance = 80; snd.RollOffMaxDistance = 1400; snd.Parent = bell
		table.insert(data.sounds, snd)
		data.whistle = { steam = st, snd = snd }
		-- the shift: three men in from the yard, three going off (kept out of sight till the whistle)
		data.shift = {}
		for k = 1, 6 do
			local r = man("Shift" .. k, k + 1, -200, -60, 0, 0)
			if r then
				-- a lunch tin
				inHand(r, k % 2 == 0 and "LeftHand" or "RightHand", { { "LunchTin", Vector3.new(0.5, 0.36, 0.26), CFrame.new(0, -0.3, 0), Color3.fromRGB(110, 112, 104), M.Metal } })
				table.insert(data.shift, r)
			end
		end
	end)

	-- ===== LIGHT: the radio bench in the back corner =====
	section("radio", function()
		local bx, bz = -92, -64.8
		P("RBenchTop", Vector3.new(7, 0.3, 2.2), at(bx, FLOOR + 3, bz), WOOD, M.WoodPlanks)
		P("RBenchShelf", Vector3.new(6.6, 0.2, 2), at(bx, FLOOR + 0.9, bz), WOOD:Lerp(Color3.new(0, 0, 0), 0.2), M.WoodPlanks)
		for _, c in { { -3.2, -0.9 }, { 3.2, -0.9 }, { -3.2, 0.9 }, { 3.2, 0.9 } } do P("RBenchLeg", Vector3.new(0.3, 2.85, 0.3), at(bx + c[1], FLOOR + 1.43, bz + c[2]), STEEL, M.Metal) end
		-- the 71-TK tank set: transceiver in its grey-green case, dial window and knobs; the power unit on the shelf
		local GG = Color3.fromRGB(88, 100, 84)
		local set = at(bx - 1.5, FLOOR + 3.15, bz - 0.1)
		local case = P("TankSet", Vector3.new(1.9, 1.05, 0.95), set * CFrame.new(0, 0.525, 0), GG, M.Metal)
		P("SetPanel", Vector3.new(1.7, 0.85, 0.04), set * CFrame.new(0, 0.525, 0.495), GG:Lerp(Color3.new(0, 0, 0), 0.35), M.Metal)
		local dial = P("SetDial", Vector3.new(0.5, 0.3, 0.03), set * CFrame.new(-0.4, 0.68, 0.53), Color3.fromRGB(214, 176, 108), M.Glass)
		dial.Reflectance = 0.1
		local dl = Instance.new("PointLight"); dl.Range = 2; dl.Brightness = 0.25; dl.Color = Color3.fromRGB(255, 200, 120); dl.Parent = dial
		for k = 0, 3 do P("SetKnob", Vector3.new(0.1, 0.18, 0.18), set * CFrame.new(0.1 + k * 0.3, 0.32, 0.56) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(26, 24, 22), M.SmoothPlastic, CYL) end
		P("SetMeter", Vector3.new(0.03, 0.3, 0.3), set * CFrame.new(0.55, 0.72, 0.53) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(230, 226, 210), M.SmoothPlastic, CYL)
		local jack = P("SetJack", Vector3.new(0.06, 0.1, 0.1), set * CFrame.new(-0.75, 0.25, 0.5) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(40, 40, 40), M.Metal, CYL)
		P("SetHandle", Vector3.new(1.0, 0.08, 0.08), set * CFrame.new(0, 1.12, 0), Color3.fromRGB(40, 40, 40), M.Metal)
		P("PowerUnit", Vector3.new(1.6, 0.9, 0.9), at(bx - 1.6, FLOOR + 1.45, bz), GG, M.Metal)
		P("Dynamotor", Vector3.new(1.1, 0.6, 0.6), at(bx + 0.4, FLOOR + 1.3, bz) , Color3.fromRGB(60, 64, 58), M.Metal, CYL)
		P("Battery", Vector3.new(1.1, 0.8, 0.7), at(bx + 2.2, FLOOR + 1.4, bz), Color3.fromRGB(30, 30, 30), M.SmoothPlastic)
		-- the aerial base with a stub of whip, a logbook and pencil, the microphone on its cord
		P("AerialBase", Vector3.new(0.5, 0.36, 0.36), at(bx + 1.2, FLOOR + 3.4, bz - 0.5) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(200, 190, 170), M.SmoothPlastic, CYL)
		P("Whip", Vector3.new(0.05, 3.2, 0.05), at(bx + 1.2, FLOOR + 5.2, bz - 0.5), Color3.fromRGB(60, 60, 60), M.Metal)
		P("Logbook", Vector3.new(0.9, 0.06, 0.7), at(bx + 2.4, FLOOR + 3.18, bz + 0.3, 12), Color3.fromRGB(210, 200, 176), M.SmoothPlastic)
		P("Pencil", Vector3.new(0.5, 0.04, 0.04), at(bx + 2.3, FLOOR + 3.23, bz + 0.3, 40), Color3.fromRGB(196, 150, 60), M.Wood)
		local r = man("Radioman", 3, bx, FLOOR, bz + 2.2, 0)
		local ear = r and r:FindFirstChild("EarpieceL")
		if ear and jack then
			local a0 = Instance.new("Attachment"); a0.Parent = jack
			local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -0.15, 0.05); a1.Parent = ear
			local bm = Instance.new("Beam"); bm.Attachment0 = a0; bm.Attachment1 = a1; bm.Width0 = 0.05; bm.Width1 = 0.05
			bm.Color = ColorSequence.new(Color3.fromRGB(30, 28, 26)); bm.Segments = 12; bm.CurveSize0 = -1.2; bm.CurveSize1 = 0.6
			bm.FaceCamera = true; bm.LightInfluence = 1; bm.Texture = ""; bm.Parent = jack
		end
	end)

	-- ===== LIGHT: the test track behind the hall =====
	section("track", function()
		local MUD, RUT = Color3.fromRGB(92, 72, 52), Color3.fromRGB(70, 54, 40)
		local G = GRASS + 0.1           -- the mud's top
		local R0, CX1, CX2, CZ = 22.5, 20, -60, -162.5
		local W = 8
		local function slab(name, len, cx, cz, yaw, col, h)
			return P(name, Vector3.new(W, 0.2, len), at(cx, G - 0.1 + (h or 0), cz, yaw), col or MUD, M.Mud)
		end
		-- straights
		slab("TrackMud", CX1 - CX2, (CX1 + CX2) / 2, CZ + R0, 90)
		slab("TrackMud", CX1 - CX2, (CX1 + CX2) / 2, CZ - R0, 90)
		-- the bends: short slabs every 6 degrees
		for _, bend in { { CX1, 1 }, { CX2, -1 } } do
			for a = -87, 87, 6 do
				local r = math.rad(a)
				local x, z = bend[1] + bend[2] * math.cos(r) * R0, CZ + math.sin(r) * R0
				local len = 2 * (R0 + W / 2) * math.sin(math.rad(3)) + 0.05
				local p = P("TrackMud", Vector3.new(W, 0.2, len), at(x, G - 0.1 + ((a + 87) / 6 % 2) * 0.004, z) * CFrame.Angles(0, bend[2] > 0 and -r or r, 0), MUD, M.Mud)
			end
		end
		-- ruts along the straights, puddles
		for _, zz in { CZ + R0, CZ - R0 } do
			for _, off in { -2.1, 2.1 } do P("Rut", Vector3.new(0.9, 0.02, CX1 - CX2), at((CX1 + CX2) / 2, G + 0.01, zz + off, 90), RUT, M.Mud) end
		end
		for _, pd in { { -40, CZ + R0 + 1.2, 3.2 }, { 4, CZ + R0 - 1.5, 2.4 }, { -50, CZ - R0 + 0.8, 2.8 } } do
			local pud = P("Puddle", Vector3.new(0.02, pd[3], pd[3] * 1.8), at(pd[1], G + 0.02, pd[2]) * CFrame.Angles(0, math.rad(90), math.rad(90)), Color3.fromRGB(44, 38, 30), M.SmoothPlastic, CYL)
			pud.Reflectance = 0.06
		end
		-- the log ramp across the far straight (she runs it westward: up at x -12, logs to x -30, down by -38)
		local RZ = CZ - R0
		local HT, LOG = 2.2, 0.7
		local function s(x)
			if x > -12 or x < -38 then return 0 end
			if x > -20 then return HT * (-12 - x) / 8 end
			if x > -30 then return HT end
			return HT * (x + 38) / 8
		end
		data.rampH = function(x, z) if math.abs(z - RZ) > W / 2 + 0.5 then return 0 end return s(x) end
		local EARTH = Color3.fromRGB(84, 66, 46)
		local x1 = -12 - (LOG / HT) * 8
		local up = Instance.new("WedgePart"); up.Name = "RampUp"; up.Anchored = true; up.CanCollide = false; up.CanQuery = false; up.CanTouch = false
		up.Size = Vector3.new(W - 0.4, HT - LOG, -20 - x1 + 0)
		up.Size = Vector3.new(W - 0.4, HT - LOG, x1 + 20)
		up.CFrame = at((x1 - 20) / 2, G + (HT - LOG) / 2, RZ, -90); up.Color = EARTH; up.Material = M.Ground; up.Parent = ex
		P("RampTop", Vector3.new(W - 0.4, HT - LOG, 10), at(-25, G + (HT - LOG) / 2, RZ, 90), EARTH, M.Ground)
		local dn = up:Clone(); dn.Name = "RampDown"; dn.CFrame = at(-38 - (x1 + 12) + (x1 + 20) / 2 - (x1 + 20) + (x1 + 20), G + (HT - LOG) / 2, RZ, 90); dn.Parent = ex
		dn.CFrame = at(-30 - (x1 + 20) / 2, G + (HT - LOG) / 2, RZ, 90)
		-- logs laid across, following the profile
		local LOGC = Color3.fromRGB(110, 84, 58)
		local x = -12.35
		while x > -37.7 do
			local c = math.max(s(x) - LOG / 2, LOG / 2)
			P("RampLog", Vector3.new(W, LOG, LOG), at(x, G + c, RZ) * CFrame.Angles(0, math.rad(90), 0), LOGC:Lerp(Color3.new(0, 0, 0), (math.floor(x * 7) % 3) * 0.06), M.Wood, CYL)
			x -= LOG * 0.97
		end
		-- corner marker posts with flags, a board
		for _, c in { { CX1 + R0 + 6, CZ }, { CX2 - R0 - 6, CZ }, { (CX1 + CX2) / 2, CZ } } do
			P("MarkerPost", Vector3.new(0.3, 4, 0.3), at(c[1], GRASS + 2, c[2]), Color3.fromRGB(230, 226, 214), M.Wood)
			for k = 0, 1 do P("MarkerBand", Vector3.new(0.34, 0.6, 0.34), at(c[1], GRASS + 1.2 + k * 1.4, c[2]), Color3.fromRGB(190, 40, 34), M.Wood) end
			P("MarkerFlag", Vector3.new(0.05, 0.8, 1.2), at(c[1], GRASS + 3.5, c[2] + 0.65), Color3.fromRGB(200, 50, 40), M.Fabric)
		end
		-- a belt of trees beyond the track, a post-and-rail fence along the near side.
		-- The trees are real birches and oaks (Squads.CutsceneProps), never ball-topped ones (house rule; 11 Dec 2026,
		-- replacing 16 cylinder trunks with 48 Ball crowns): the same two stands and 12-18 stud heights as before,
		-- each crown kept clear of the others so nothing overlaps; no collision, like the old ones.
		local trng = Random.new(31)
		local CPt = SQ:FindFirstChild("CutsceneProps")
		local belt = {}
		local function clearOf(x, z, r)
			for _, q in belt do if (q.X - x) ^ 2 + (q.Y - z) ^ 2 < (r + q.Z) ^ 2 then return false end end
			return true
		end
		for k = 1, 16 do
			local hgt = trng:NextNumber(12, 18)
			local src = CPt and CPt:FindFirstChild(trng:NextNumber() < 0.65 and ("Birch" .. trng:NextInteger(1, 6)) or ("Oak" .. trng:NextInteger(1, 3)))
			if src then
				local _, s0 = src:GetBoundingBox()
				local sc = hgt / s0.Y
				local r = math.max(s0.X, s0.Z) * sc / 2
				local tx, tz
				for _ = 1, 14 do
					local cx, cz = trng:NextNumber(-130, 90), trng:NextNumber(-232, -206)
					if k > 11 then cx, cz = trng:NextNumber(-134, -110), trng:NextNumber(-200, -150) end
					if clearOf(cx, cz, r) then tx, tz = cx, cz; break end
				end
				if tx then
					table.insert(belt, Vector3.new(tx, tz, r))
					local m = src:Clone(); m.Name = "TrackTree"
					m:ScaleTo(m:GetScale() * sc)
					for _, d in m:GetDescendants() do
						if d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy()
						elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end
					end
					-- upright, turned at random, its foot just into the grass on the spot
					local pv = m:GetPivot()
					m:PivotTo(CFrame.new(pv.Position) * CFrame.Angles(0, trng:NextNumber(0, math.pi * 2), 0) * pv.Rotation)
					local bcf, bs = m:GetBoundingBox()
					local foot = at(tx, GRASS - 0.15, tz).Position
					m:PivotTo(m:GetPivot() + (foot - Vector3.new(bcf.X, bcf.Y - bs.Y / 2, bcf.Z)))
					m.Parent = ex
				end
			end
		end
		for fx = -96, 56, 8 do
			P("FencePost", Vector3.new(0.35, 3, 0.35), at(fx, GRASS + 1.5, -122), WOOD, M.Wood)
			if fx < 56 then for _, ry in { 1.2, 2.4 } do P("FenceRail", Vector3.new(7.65, 0.22, 0.14), at(fx + 4, GRASS + ry, -122), WOOD, M.Wood) end end
		end
		local sign = P("TrackSign", Vector3.new(6, 2, 0.2), at(-20, GRASS + 3.2, CZ + R0 + 7), Color3.fromRGB(46, 52, 44), M.Wood)
		for _, sx in { -2.6, 2.6 } do P("TrackSignPost", Vector3.new(0.25, 3.2, 0.25), at(-20 + sx, GRASS + 1.6, CZ + R0 + 7.2), WOOD, M.Wood) end
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 40; sg.Parent = sign
		local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = "TEST TRACK"; tl.Font = Enum.Font.Oswald
		tl.TextScaled = true; tl.TextColor3 = Color3.fromRGB(230, 222, 196); tl.Parent = sg
		-- the lap: down the near straight eastward, round, back along the far straight over the ramp
		local pts = {}
		table.insert(pts, Vector2.new(CX2, CZ + R0))
		table.insert(pts, Vector2.new(CX1, CZ + R0))
		for a = 84, -84, -6 do table.insert(pts, Vector2.new(CX1 + math.cos(math.rad(a)) * R0, CZ + math.sin(math.rad(a)) * R0)) end
		table.insert(pts, Vector2.new(CX1, CZ - R0))
		table.insert(pts, Vector2.new(CX2, CZ - R0))
		for a = -96, -264, -6 do table.insert(pts, Vector2.new(CX2 + math.cos(math.rad(a)) * R0, CZ + math.sin(math.rad(a)) * R0)) end
		table.insert(pts, Vector2.new(CX2, CZ + R0))
		data.lap = pts
		data.trackG = G
		-- the light tank on test: a different one each time you come to the light line (RUN.track swaps them)
		local function makeTrackTank(id)
		local src = SQ:FindFirstChild("TankPreviews") and SQ.TankPreviews:FindFirstChild(id)
		if src then
			local m = src:Clone(); m.Name = "TrackTank"; m:SetAttribute("Id", id)
			m:ScaleTo(m:GetScale() * 1.4 * LK)
			noPhys(m)
			m.Parent = ex
			local c = m:GetBoundingBox().Position
			local look = frontOf(m)
			local lo = lowest(m)
			local ground = CFrame.lookAt(Vector3.new(c.X, lo, c.Z), Vector3.new(c.X, lo, c.Z) + look)
			data.ttRel = ground:ToObjectSpace(m:GetPivot())
			data.ttWheels = wheelsOf(m, ground)
			local _, size = m:GetBoundingBox()
			data.ttLen = math.max(size.X, size.Z)
			local L = data.ttLen
			local function fx(name, off)
				local p = Instance.new("Part"); p.Name = name; p.Size = Vector3.one * 0.2; p.Transparency = 1; p.Anchored = true
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CFrame = ground * off; p.Parent = m
				return p
			end
			emitter(fx("TTExhaust", CFrame.new(0.8, size.Y * 0.62, L * 0.44) * CFrame.Angles(math.rad(-50), 0, 0)), {
				Name = "Exhaust", Rate = 8, EmissionDirection = Enum.NormalId.Back, Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(1.5, 3),
				SpreadAngle = Vector2.new(15, 15), Drag = 1.2, Acceleration = Vector3.new(0, 1.2, 0), Rotation = NumberRange.new(0, 360),
				Size = NS({ NSK(0, 0.35), NSK(1, 1.8) }), Transparency = NS({ NSK(0, 0.55), NSK(1, 1) }),
				Color = ColorSequence.new(Color3.fromRGB(56, 54, 52), Color3.fromRGB(120, 118, 114)),
			})
			for _, sx in { -1, 1 } do
				emitter(fx("TTMud", CFrame.new(sx * size.X * 0.36, 0.4, L * 0.46)), {
					Name = "Mud", Rate = 14, EmissionDirection = Enum.NormalId.Top, Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(3, 6),
					SpreadAngle = Vector2.new(30, 30), Acceleration = Vector3.new(0, -24, 0), Drag = 0.6, Rotation = NumberRange.new(0, 360),
					Size = NS({ NSK(0, 0.25), NSK(1, 0.12) }), Transparency = NS({ NSK(0, 0.1), NSK(1, 0.6) }), Texture = "",
					Color = ColorSequence.new(Color3.fromRGB(78, 60, 42)),
				})
			end
			local snd = Instance.new("Sound"); snd.Name = "TTEngine"; snd.SoundId = ENGINE_SND; snd.Looped = true; snd.Volume = 0
			snd.PlaybackSpeed = 1.25; snd.RollOffMinDistance = 15; snd.RollOffMaxDistance = 220; snd.Parent = fx("TTEngineP", CFrame.new(0, 1.5, L * 0.3))
			table.insert(data.sounds, snd)
			data.ttSnd = snd
			data.trackTank = m
			return m
		end
		end
		data.makeTrackTank = function(id)
			local old = data.trackTank
			if old then
				local i = data.ttSnd and table.find(data.sounds, data.ttSnd)
				if i then table.remove(data.sounds, i) end
				old:Destroy()
				data.trackTank, data.ttSnd = nil, nil
			end
			return makeTrackTank(id)
		end
		data.trackIdx = math.random(#LIGHT_TANKS)
		makeTrackTank(LIGHT_TANKS[data.trackIdx])
	end)

	-- ===== HEAVY: the gun tube on trestles and the bore brush; the turret traverse stand =====
	section("heavy", function()
		local BZ, BY = -26, FLOOR + 3.0
		local GUN = Color3.fromRGB(66, 74, 60)
		-- the 76 mm tube: tapered barrel, muzzle swell, the breech ring (breech block out, so you can see through)
		for k = 0, 3 do
			local d = 0.46 + k * 0.035
			P("GunTube", Vector3.new(2.5, d, d), at(67.25 + k * 2.5, BY, BZ), GUN, M.Metal, CYL)
		end
		P("Muzzle", Vector3.new(0.4, 0.56, 0.56), at(65.8, BY, BZ), GUN, M.Metal, CYL)
		P("Bore", Vector3.new(0.02, 0.24, 0.24), at(65.59, BY, BZ), Color3.fromRGB(14, 14, 14), M.SmoothPlastic, CYL)
		P("BreechRing", Vector3.new(1.3, 1.1, 1.1), at(76.65, BY, BZ), GUN:Lerp(Color3.new(0, 0, 0), 0.15), M.Metal)
		P("BreechBore", Vector3.new(0.02, 0.3, 0.3), at(77.31, BY, BZ), Color3.fromRGB(14, 14, 14), M.SmoothPlastic, CYL)
		for _, tx in { 68.5, 74.2 } do
			-- a timber trestle with a V cradle
			for _, sz in { -1, 1 } do
				for _, sx in { -1, 1 } do
					local a = Vector3.new(tx + sx * 0.55, FLOOR, BZ + sz * 1.0)
					local b = Vector3.new(tx + sx * 0.2, FLOOR + 2.55, BZ + sz * 0.3)
					local mid = (a + b) / 2
					P("TrestleLeg", Vector3.new(0.22, (b - a).Magnitude, 0.22), CFrame.lookAt(O + mid, O + b) * CFrame.Angles(math.rad(90), 0, 0), WOOD, M.Wood)
				end
			end
			P("TrestleBeam", Vector3.new(0.6, 0.24, 1.2), at(tx, FLOOR + 2.66, BZ), WOOD, M.Wood)
			for _, sz in { -1, 1 } do P("Cradle", Vector3.new(0.5, 0.3, 0.2), at(tx, FLOOR + 2.86, BZ + sz * 0.34), WOOD:Lerp(Color3.new(0, 0, 0), 0.2), M.Wood) end
		end
		-- the cleaning staff and brush
		local rod = P("BoreRod", Vector3.new(10.5, 0.12, 0.12), at(60.75, BY, BZ), Color3.fromRGB(176, 146, 100), M.Wood, CYL)
		local brush = P("BoreBrush", Vector3.new(0.9, 0.22, 0.22), at(65.6, BY, BZ), Color3.fromRGB(46, 40, 32), M.Fabric, CYL)
		P("OilTin", Vector3.new(0.6, 0.5, 0.5), at(63, FLOOR + 0.3, BZ - 1.6) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(150, 40, 34), M.Metal, CYL)
		P("Rags", Vector3.new(1.0, 0.15, 0.7), at(64.4, FLOOR + 0.08, BZ - 1.9, 20), Color3.fromRGB(176, 166, 146), M.Fabric)
		local dirt = P("BreechDirt", Vector3.new(0.2, 0.2, 0.2), at(77.4, BY, BZ), Color3.new(0, 0, 0), M.SmoothPlastic)
		dirt.Transparency = 1
		local de = emitter(dirt, { Name = "Dirt", EmissionDirection = Enum.NormalId.Right, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(1.5, 3),
			SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(0, -6, 0), Size = NS({ NSK(0, 0.2), NSK(1, 0.7) }), Transparency = NS({ NSK(0, 0.4), NSK(1, 1) }),
			Color = ColorSequence.new(Color3.fromRGB(40, 36, 30)) })
		data.bore = { rod = rod, brush = brush, dirt = de, BY = BY, BZ = BZ }
		data.borers = { man("Borer1", 4, 59.7, FLOOR, BZ + 0.75, -90), man("Borer2", 1, 56.7, FLOOR, BZ + 0.75, -90) }

		-- the turret traverse stand
		local TX, TZ = 86, -46
		local CON = Color3.fromRGB(120, 118, 112)
		P("StandPlinth", Vector3.new(2.0, 8, 8), at(TX, FLOOR + 1.0, TZ) * CFrame.Angles(0, 0, math.rad(90)), CON, M.Concrete, CYL)
		P("StandRing", Vector3.new(0.3, 6.2, 6.2), at(TX, FLOOR + 2.15, TZ) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(64, 66, 66), M.Metal, CYL)
		P("TraverseMotor", Vector3.new(1.4, 1.0, 1.0), at(TX + 4.6, FLOOR + 0.5, TZ), Color3.fromRGB(70, 80, 72), M.Metal)
		P("MotorDrum", Vector3.new(0.9, 0.8, 0.8), at(TX + 5.7, FLOOR + 0.5, TZ), Color3.fromRGB(60, 66, 60), M.Metal, CYL)
		local desk = at(TX - 3, FLOOR, TZ - 8.2)
		P("ControlDesk", Vector3.new(1.8, 0.9, 1.0), desk * CFrame.new(0, 3.0, 0) * CFrame.Angles(math.rad(-20), 0, 0), Color3.fromRGB(64, 70, 64), M.Metal)
		P("DeskPost", Vector3.new(0.3, 2.6, 0.3), desk * CFrame.new(0, 1.3, 0), STEEL, M.Metal)
		P("DeskFoot", Vector3.new(1.2, 0.1, 1.0), desk * CFrame.new(0, 0.05, 0), STEEL, M.Metal)
		local lamp = P("DeskLamp", Vector3.new(0.18, 0.18, 0.18), desk * CFrame.new(0.5, 3.35, 0.2), Color3.fromRGB(90, 200, 90), M.Neon, BALL)
		P("StandCable", Vector3.new(0.08, 0.08, 7.2), at(TX + 0.8, FLOOR + 0.04, TZ - 4.4, 25), Color3.fromRGB(24, 24, 24), M.Rubber)
		data.tester = man("Tester", 2, TX - 3, FLOOR, TZ - 9.9, 180)
		data.deskLamp = lamp
		local src = SQ:FindFirstChild("TankPreviews") and SQ.TankPreviews:FindFirstChild("KV1")
		if src then
			local m = src:Clone(); m.Name = "StandTurret"
			m:ScaleTo(m:GetScale() * 1.4 * LK)
			for _, c in m:GetChildren() do if c.Name ~= "Turret" then c:Destroy() end end
			noPhys(m)
			m.Parent = ex
			local base = m:FindFirstChild("TurretBase", true)
			local barrel = m:FindFirstChild("Barrel", true)
			local c0 = base and base.Position or m:GetBoundingBox().Position
			-- gun to the west at rest
			local look = barrel and (barrel.Position - c0) * Vector3.new(1, 0, 1) or Vector3.new(-1, 0, 0)
			if look.Magnitude < 0.1 then look = Vector3.new(-1, 0, 0) end
			local ang = math.atan2(-1, 0) - math.atan2(look.X, look.Z)
			m:PivotTo(CFrame.new(c0) * CFrame.Angles(0, ang, 0) * CFrame.new(-c0) * m:GetPivot())
			c0 = base and base.Position or m:GetBoundingBox().Position
			local lo = lowest(m)
			local want = O + Vector3.new(TX, FLOOR + 2.3, TZ)
			m:PivotTo(m:GetPivot() + Vector3.new(want.X - c0.X, want.Y - lo, want.Z - c0.Z))
			data.standTurret = m
			data.standRel = CFrame.new(want):ToObjectSpace(m:GetPivot())
			data.standAt = want
		end
	end)

	-- ===== ASSAULT GUNS: range officers with binoculars, the clerk at the range card =====
	section("spg", function()
		local function binoculars(r)
			local head = r and r:FindFirstChild("Head")
			if not head then return end
			local h = head.Size
			local BL = Color3.fromRGB(28, 28, 26)
			for _, sx in { -0.19, 0.19 } do
				K.wear(r, "Head", "BinocBarrel", Vector3.new(0.5, 0.24, 0.24), CFrame.new(sx, 0.08, -h.Z / 2 - 0.3) * CFrame.Angles(0, math.rad(90), 0), BL, M.SmoothPlastic, CYL)
				K.wear(r, "Head", "BinocLens", Vector3.new(0.02, 0.2, 0.2), CFrame.new(sx, 0.08, -h.Z / 2 - 0.56) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(60, 80, 90), M.Glass, CYL)
			end
			K.wear(r, "Head", "BinocBridge", Vector3.new(0.2, 0.1, 0.24), CFrame.new(0, 0.08, -h.Z / 2 - 0.22), BL, M.SmoothPlastic)
		end
		local o1 = man("Observer1", 1, 397, CREST, 7.4, 0)
		local o2 = man("Observer2", 3, 403.4, CREST, 7.8, -8)
		binoculars(o1); binoculars(o2)
		-- map case on the second officer's hip
		if o2 then K.wear(o2, "LowerTorso", "MapCase", Vector3.new(0.12, 0.6, 0.7), CFrame.new(-K.sz(o2, "LowerTorso").X / 2 - 0.08, -0.2, 0), Color3.fromRGB(86, 56, 34), M.Leather) end
		data.observers = { o1, o2 }
		-- the range card on an easel
		local bcf = at(394, CREST + 3.6, 18)
		local board = P("RangeCard", Vector3.new(4.6, 3.2, 0.12), bcf * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(36, 42, 38), M.Slate)
		for _, sx in { -1.9, 1.9 } do
			local a = (bcf * CFrame.new(sx, -3.6, 0.6)).Position
			local b = (bcf * CFrame.new(sx * 0.9, 1.4, -0.2)).Position
			P("EaselLeg", Vector3.new(0.18, (b - a).Magnitude, 0.18), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.rad(90), 0, 0), WOOD, M.Wood)
		end
		do
			local a = (bcf * CFrame.new(0, -3.6, -1.6)).Position
			local b = (bcf * CFrame.new(0, 1.2, -0.25)).Position
			P("EaselLeg", Vector3.new(0.18, (b - a).Magnitude, 0.18), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.rad(90), 0, 0), WOOD, M.Wood)
		end
		P("EaselLedge", Vector3.new(4.4, 0.12, 0.4), bcf * CFrame.Angles(math.rad(-10), 0, 0) * CFrame.new(0, -1.66, 0.2), WOOD, M.Wood)
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 50
		sg.LightInfluence = 1; sg.Parent = board
		chalkLabel(sg, "RANGE CARD - HITS", UDim2.fromOffset(220, 30), UDim2.fromOffset(0, 4), 26)
		local rows = {}
		for k, nm in { "No.1  StuG F", "No.2  StuG G", "No.3  M3 GMC", "No.4  StuG" } do
			chalkLabel(sg, nm, UDim2.fromOffset(100, 28), UDim2.fromOffset(8, 8 + k * 30), 20, Enum.TextXAlignment.Left)
			local fr = Instance.new("Frame"); fr.BackgroundTransparency = 1; fr.Size = UDim2.fromOffset(110, 28); fr.Position = UDim2.fromOffset(112, 8 + k * 30); fr.Parent = sg
			rows[k] = { frame = fr, n = 0 }
		end
		data.card = { rows = rows, board = board }
		data.clerk = man("Clerk", 2, 397.1, CREST, 19.5, 28)
		if data.clerk then inHand(data.clerk, "RightHand", { { "ChalkStick", Vector3.new(0.08, 0.08, 0.3), CFrame.new(0, -0.25, -0.1), CHALK, M.SmoothPlastic } }) end
	end)

	-- ===== ARTILLERY: the ammunition party at the middle gun =====
	section("arty", function()
		local AX = (f:GetAttribute("BatteryX") or -260) * LK
		local GX = AX                    -- the middle Priest (hall coords)
		-- a one-ton ammunition trailer, tailboard down, rounds in their black fibre containers
		local OD = Color3.fromRGB(78, 82, 58)
		local tcf = at(GX + 4, GRASS, 46.5)
		P("TrailerBed", Vector3.new(4.6, 0.25, 7), tcf * CFrame.new(0, 2.1, 0), OD, M.Metal)
		for _, sx in { -1, 1 } do P("TrailerSide", Vector3.new(0.15, 1.5, 7), tcf * CFrame.new(sx * 2.22, 2.95, 0), OD, M.Metal) end
		P("TrailerFront", Vector3.new(4.3, 1.5, 0.15), tcf * CFrame.new(0, 2.95, 3.42), OD, M.Metal)
		P("Tailboard", Vector3.new(4.3, 0.12, 1.5), tcf * CFrame.new(0, 1.55, -4.0) * CFrame.Angles(math.rad(-70), 0, 0), OD, M.Metal)
		for _, sx in { -1, 1 } do
			P("TrailerWheel", Vector3.new(0.7, 2.6, 2.6), tcf * CFrame.new(sx * 2.75, 1.3, 0.4), Color3.fromRGB(26, 26, 26), M.Rubber, CYL)
			P("TrailerHub", Vector3.new(0.74, 1.2, 1.2), tcf * CFrame.new(sx * 2.76, 1.3, 0.4), OD, M.Metal, CYL)
			P("Mudguard", Vector3.new(0.9, 0.12, 3.0), tcf * CFrame.new(sx * 2.75, 2.75, 0.4), OD, M.Metal)
		end
		P("Drawbar", Vector3.new(0.3, 0.3, 4.2), tcf * CFrame.new(0, 1.6, 5.5) * CFrame.Angles(math.rad(-14), 0, 0), OD, M.Metal)
		P("DrawbarLeg", Vector3.new(0.2, 1.0, 0.2), tcf * CFrame.new(0, 0.5, 7.0), OD, M.Metal)
		for row = 0, 2 do
			for col = 0, 4 do
				P("AmmoTube", Vector3.new(2.6, 0.5, 0.5), tcf * CFrame.new(-1.6 + col * 0.8, 2.5 + row * 0.5, 1.0 - row * 0.1) * CFrame.Angles(0, math.rad(90), math.rad(8)), Color3.fromRGB(30, 30, 28), M.SmoothPlastic, CYL)
			end
		end
		-- the chain: four men from the trailer's tail to the back of the gun
		local chain = {}
		local spots = { { GX + 3.2, 40.4 }, { GX + 3.9, 36.9 }, { GX + 3.2, 33.4 }, { GX + 3.9, 29.9 }, { GX + 2.6, 25.4 } }
		for k, sp in spots do
			local g = sp[2] < 28.8 and PIT or GRASS
			local yaw = k == #spots and 0 or -90
			chain[k] = { r = man("Gunner" .. k, k, sp[1], g, sp[2], yaw), x = sp[1], z = sp[2], g = g }
		end
		data.chain = chain
		data.trailerTail = (tcf * CFrame.new(0.4, 2.9, -2.6)).Position - O
		-- one round (brass case, olive shell, fuze) for the passing
		local rnd = Instance.new("Model"); rnd.Name = "PassRound"; rnd.Parent = ex
		local function rp(name, size, off, col, mat, shape)
			local p = K.mk(rnd, name, size, off, col, mat, shape); return p
		end
		rp("Case", Vector3.new(1.2, 0.38, 0.38), CFrame.new(-0.55, 0, 0), Color3.fromRGB(196, 160, 70), M.Metal, CYL)
		rp("Shell", Vector3.new(0.95, 0.34, 0.34), CFrame.new(0.52, 0, 0), Color3.fromRGB(78, 84, 56), M.Metal, CYL)
		rp("Band", Vector3.new(0.08, 0.37, 0.37), CFrame.new(0.06, 0, 0), Color3.fromRGB(150, 100, 60), M.Metal, CYL)
		rp("Fuze", Vector3.new(0.4, 0.22, 0.22), CFrame.new(1.15, 0, 0), Color3.fromRGB(150, 130, 70), M.Metal, CYL)
		rnd.PrimaryPart = rnd.Case
		rnd.WorldPivot = CFrame.new()
		rnd:PivotTo(CFrame.new(O + Vector3.new(0, -100, 0)))
		data.round = rnd
		data.gunX = GX
		data.cases = {}
	end)

	-- ===== MAIN: the platoon handover yard, west of the hall =====
	-- one finished tank from each line drawn up on the apron, their crews in front of them, the platoon commander
	-- walking the line; the quartermaster's table with the stores; the flag. A platoon-wide upgrade goes to every tank here.
	section("platoon", function()
		local Z = 82
		local PV = SQ:FindFirstChild("TankPreviews")
		data.platoon, data.crew = {}, {}
		local WHITE = Color3.fromRGB(226, 222, 206)
		-- the tanks in your platoon right now (your front's slots), rebuilt whenever it changes (RUN.platoon)
		data.buildPlatoon = function(ids, front)
		local old = ex:FindFirstChild("PlatoonSet"); if old then old:Destroy() end
		local set = Instance.new("Folder"); set.Name = "PlatoonSet"; set.Parent = ex
		data.platoon, data.crew = {}, {}
		CREW_FRONT = front
		local nT = #ids
		local SP = 18
		-- up to three abreast; a bigger platoon forms a second rank of tanks lined up behind the first three
		local ROWGAP = 30
		local rows = nT > 3 and 2 or 1
		local xs, zs = {}, {}
		for i = 1, nT do
			local row = rows == 2 and (i > 3 and 1 or 0) or 0
			local cnt = rows == 2 and (row == 0 and 3 or nT - 3) or nT
			local col = row == 0 and i or i - 3
			-- (the second rank stands behind the first rank's columns, from the left)
			local across = rows == 2 and 3 or cnt
			xs[i] = -165 + (col - (across + 1) / 2) * SP
			zs[i] = Z - row * ROWGAP
		end
		for row = 0, rows - 1 do
			local cnt = rows == 2 and (row == 0 and 3 or nT - 3) or nT
			local across = rows == 2 and 3 or cnt
			local x0 = -165 - across / 2 * SP
			for k = 0, cnt do K.mk(set, "BayLine", Vector3.new(0.4, 0.04, 24), at(x0 + k * SP, 0.02, Z - row * ROWGAP), WHITE, M.SmoothPlastic) end
			K.mk(set, "BayLine", Vector3.new(cnt * SP + 0.4, 0.04, 0.4), at(x0 + cnt * SP / 2, 0.02, Z - row * ROWGAP + 12), WHITE, M.SmoothPlastic)
		end
		local function man2(name, k, x, z, yaw)
			local r = K.mechanic(set, name, k)
			if r then r:PivotTo(at(x, (r:GetAttribute("RootH") or 3), z, yaw)) end
			return r
		end
		local n = 0
		for i, id in ids do
			local src = PV and PV:FindFirstChild(id)
			if src then
				local m = src:Clone(); m.Name = "Platoon_" .. id
				m:ScaleTo(m:GetScale() * 1.4 * LK)
				noPhys(m)
				m.Parent = set
				local c = m:GetBoundingBox().Position
				local look = frontOf(m)
				local ang = math.atan2(0, 1) - math.atan2(look.X, look.Z)
				m:PivotTo(CFrame.new(c) * CFrame.Angles(0, ang, 0) * CFrame.new(-c) * m:GetPivot())
				c = m:GetBoundingBox().Position
				local want = O + Vector3.new(xs[i], 0, zs[i])
				m:PivotTo(m:GetPivot() + Vector3.new(want.X - c.X, want.Y - lowest(m), want.Z - c.Z))
				table.insert(data.platoon, m)
				local _, size = m:GetBoundingBox()
				-- (each pair at the front corners of its tank, so you can still see the tank)
				local fz = zs[i] + size.Z / 2 + 2.6
				for _, dx in { -(size.X / 2 - 0.4), size.X / 2 - 0.4 } do
					n += 1
					local r = man2("Crew" .. n, n, xs[i] + dx, fz, 180)
					if r then table.insert(data.crew, r) end
				end
			end
		end
		-- the commander walks the front rank
		local frontXs = {}
		for i = 1, math.min(nT, 3) do frontXs[i] = xs[i] end
		data.platoonXs, data.platoonLine = frontXs, Z + 19
		data.officerHome = (xs[1] or -165) - 13
		data.officer = man2("Officer1", 2, data.officerHome, Z + 19, -90)
		if data.officer then
			inHand(data.officer, "LeftHand", { { "MapCase", Vector3.new(0.7, 0.1, 0.9), CFrame.new(0.05, -0.25, -0.2) * CFrame.Angles(math.rad(-25), 0, 0), Color3.fromRGB(86, 56, 34), M.Leather } })
		end
		data.platoonTotal = n
		f:SetAttribute("PlatoonCount", math.min(#data.platoon, 3))
		f:SetAttribute("PlatoonRows", rows)
		end
		-- (until your platoon is fetched: the works' own demonstration line)
		data.buildPlatoon({ "T34", "KV1", "T60" }, "USSR")
		-- the quartermaster's table: ledgers, a stamp, stores crates stacked beside it
		local tcf = at(-106, 0, Z + 6, 90)
		P("QMTable", Vector3.new(5, 0.25, 2.4), tcf * CFrame.new(0, 2.8, 0), WOOD, M.WoodPlanks)
		for _, c in { { -2.2, -1 }, { 2.2, -1 }, { -2.2, 1 }, { 2.2, 1 } } do P("QMLeg", Vector3.new(0.2, 2.7, 0.2), tcf * CFrame.new(c[1], 1.35, c[2]), WOOD:Lerp(Color3.new(0, 0, 0), 0.2), M.Wood) end
		P("Ledger", Vector3.new(1.2, 0.12, 0.9), tcf * CFrame.new(-0.8, 2.99, 0.1) * CFrame.Angles(0, math.rad(8), 0), Color3.fromRGB(110, 40, 34), M.SmoothPlastic)
		P("LedgerOpen", Vector3.new(1.4, 0.05, 1.0), tcf * CFrame.new(0.8, 2.955, 0.2), Color3.fromRGB(226, 220, 200), M.SmoothPlastic)
		P("Stamp", Vector3.new(0.25, 0.35, 0.25), tcf * CFrame.new(1.9, 3.1, -0.4), Color3.fromRGB(40, 30, 24), M.Wood)
		for k = 0, 5 do
			local row, lvl = k % 3, k // 3
			P("StoresCrate", Vector3.new(2.6, 1.6, 1.8), at(-108.5 + row * 2.75, 0.8 + lvl * 1.6, Z - 3 - lvl * 0.2, (k * 7) % 10 - 5), Color3.fromRGB(96, 100, 70), M.WoodPlanks)
		end
		local clerk = man("Clerk2", 3, -103.3, 0, Z + 6, 90)
		if clerk then inHand(clerk, "RightHand", { { "Pen", Vector3.new(0.05, 0.05, 0.35), CFrame.new(0, -0.25, -0.1), Color3.fromRGB(30, 30, 30), M.SmoothPlastic } }) end
		data.qmClerk = clerk
		-- the flag and the platoon's board
		-- (out on the grass past the edge of the concrete: everything stands on the ground there)
		P("PlatoonFlagPole", Vector3.new(0.4, 20, 0.4), at(-226, GRASS + 10, Z - 4), Color3.fromRGB(200, 200, 200), M.Metal)
		P("PlatoonFlagTop", Vector3.new(0.7, 0.7, 0.7), at(-226, GRASS + 20.2, Z - 4), K.BRASS, M.Metal, BALL)
		P("PlatoonFlag", Vector3.new(5.6, 3.6, 0.08), at(-223, GRASS + 18, Z - 4), Color3.fromRGB(170, 32, 28), M.Fabric)
		-- a flower bed round the foot of the flagpole, edged with whitewashed stones
		do
			local fc = Vector3.new(-226, GRASS, Z - 4)
			P("FlowerBed", Vector3.new(0.3, 9, 9), at(fc.X, GRASS + 0.1, fc.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(78, 58, 40), M.Ground, CYL)
			for a = 0, 345, 15 do
				local r = math.rad(a)
				P("BedStone", Vector3.new(0.7, 0.45, 0.55), at(fc.X + math.cos(r) * 4.75, GRASS + 0.2, fc.Z + math.sin(r) * 4.75, -a), Color3.fromRGB(228, 226, 216), M.Slate)
			end
			local frng = Random.new(17)
			local COLS = { Color3.fromRGB(196, 34, 30), Color3.fromRGB(232, 226, 210), Color3.fromRGB(214, 170, 40), Color3.fromRGB(176, 40, 60) }
			for k = 1, 46 do
				local r, d = frng:NextNumber(0, math.pi * 2), 0.8 + math.sqrt(frng:NextNumber()) * 3.4
				local x, z = fc.X + math.cos(r) * d, fc.Z + math.sin(r) * d
				local h = frng:NextNumber(0.6, 1.1)
				P("FlowerStem", Vector3.new(0.06, h, 0.06), at(x, GRASS + 0.25 + h / 2, z), Color3.fromRGB(62, 96, 44), M.Grass)
				P("FlowerLeaf", Vector3.new(0.3, 0.04, 0.14), at(x + 0.1, GRASS + 0.3 + h * 0.4, z, frng:NextNumber(0, 180)), Color3.fromRGB(70, 110, 48), M.Grass)
				P("Flower", Vector3.new(0.32, 0.32, 0.32), at(x, GRASS + 0.25 + h + 0.08, z), COLS[frng:NextInteger(1, #COLS)], M.SmoothPlastic, BALL)
			end
		end
		local sign = P("PlatoonBoard", Vector3.new(8, 2.4, 0.25), at(-230, GRASS + 4.2, Z + 9), Color3.fromRGB(46, 52, 44), M.Wood)
		for _, sx in { -3.6, 3.6 } do P("PlatoonBoardPost", Vector3.new(0.3, 5.4, 0.3), at(-230 + sx, GRASS + 2.7, Z + 8.7), WOOD, M.Wood) end
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 40; sg.Parent = sign
		local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = "YOUR PLATOON"; tl.Font = Enum.Font.Oswald
		tl.TextScaled = true; tl.TextColor3 = Color3.fromRGB(230, 222, 196); tl.Parent = sg
	end)

	-- ===== OUTSIDE: trees, shrubs and grass round the works, a wheat field, the stores lorry, a smoke break =====
	section("outside", function()
		local CP = SQ:FindFirstChild("CutsceneProps")
		if not CP then return end
		local green = Instance.new("Folder"); green.Name = "Greenery"; green.Parent = ex
		local rng = Random.new(1941)
		local function plant(name, x, z, scale, y)
			local src = CP:FindFirstChild(name)
			if not src then return nil end
			local m = src:Clone()
			m:ScaleTo(m:GetScale() * (scale or 1))
			for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end end
			local cf, size = m:GetBoundingBox()
			local base = cf.Position.Y - size.Y / 2
			local yaw = rng:NextNumber(0, 360)
			m:PivotTo(CFrame.new(O + Vector3.new(x, (y or GRASS) - 0.25, z)) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(0, m:GetPivot().Position.Y - base, 0) * m:GetPivot().Rotation)
			m.Parent = green
			return m
		end
		-- a grove: birches (with the odd pine) scattered round a centre
		local function grove(cx, cz, r, n, pines)
			for k = 1, n do
				local a, d = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * r
				local x, z = cx + math.cos(a) * d, cz + math.sin(a) * d
				if pines and k % 4 == 0 then plant("Pine" .. rng:NextInteger(1, 12), x, z, rng:NextNumber(1.1, 1.4))
				else plant("Birch" .. rng:NextInteger(1, 6), x, z, rng:NextNumber(0.9, 1.25)) end
				-- undergrowth round the trunks
				if k % 2 == 0 then plant("Shrub" .. rng:NextInteger(1, 7), x + rng:NextNumber(-6, 6), z + rng:NextNumber(-6, 6), rng:NextNumber(0.5, 0.8)) end
				if k % 3 == 0 then plant("Fern" .. rng:NextInteger(1, 3), x + rng:NextNumber(-5, 5), z + rng:NextNumber(-5, 5), rng:NextNumber(0.5, 0.8)) end
			end
		end
		grove(-235, -150, 30, 10, true)      -- behind the hall, north-west
		grove(-285, 20, 28, 9, false)        -- west of the yard
		grove(-335, 150, 22, 6, true)        -- toward the battery
		grove(250, -20, 24, 7, false)        -- east, below the ridge
		grove(150, -150, 26, 7, true)        -- north-east, past the track
		-- a single big oak in the corner of the west yard, shading a bench
		plant("Oak" .. 3, -232, 148, 1.0)
		-- the dirt road the lorries use, in from the west to the yard
		P("DirtRoad", Vector3.new(150, 0.2, 9), at(-284, GRASS + 0.02, 118), Color3.fromRGB(104, 86, 62), M.Ground)
		for _, dz in { -2.2, 2.2 } do P("RoadRut", Vector3.new(150, 0.02, 0.9), at(-284, GRASS + 0.13, 118 + dz), Color3.fromRGB(84, 68, 50), M.Mud) end
		local function offRoad(x, z) return math.abs(z - 118) < 8 and x < -205 end
		-- shrubs along the edges of the yard and outside the fence
		for z = -100, 170, 18 do if rng:NextNumber() < 0.75 and math.abs(z - 118) > 12 then plant("Shrub" .. rng:NextInteger(1, 7), -216 - rng:NextNumber(0, 6), z + rng:NextNumber(-5, 5), rng:NextNumber(0.45, 0.75)) end end
		for x = -190, 190, 22 do if rng:NextNumber() < 0.7 then plant("Shrub" .. rng:NextInteger(1, 7), x + rng:NextNumber(-6, 6), 188 + rng:NextNumber(0, 6), rng:NextNumber(0.45, 0.75)) end end
		for z = -100, 170, 24 do if rng:NextNumber() < 0.6 then plant("Shrub" .. rng:NextInteger(1, 7), 216 + rng:NextNumber(0, 6), z + rng:NextNumber(-5, 5), rng:NextNumber(0.45, 0.75)) end end
		-- tufts of grass and ferns across the open grass, thickest near the works
		local function tufts(x0, x1, z0, z1, n, avoid)
			for _ = 1, n do
				local x, z = rng:NextNumber(x0, x1), rng:NextNumber(z0, z1)
				if not (avoid and avoid(x, z)) then
					local r = rng:NextNumber()
					if r < 0.62 then plant("Grass" .. rng:NextInteger(1, 2), x, z, rng:NextNumber(0.8, 1.3))
					elseif r < 0.82 then plant("Fern" .. rng:NextInteger(1, 3), x, z, rng:NextNumber(0.5, 0.8))
					else plant("Plant" .. rng:NextInteger(1, 2), x, z, rng:NextNumber(0.4, 0.6)) end
				end
			end
		end
		local function onTrack(x, z) return x > -110 and x < 70 and z > -200 and z < -125 end
		tufts(-330, -212, -110, 178, 80, function(x, z) return offRoad(x, z) or (x < -245 and z > 124 and z < 186) end)
		tufts(-230, 110, -205, -116, 70, onTrack)
		tufts(-200, 200, 183, 215, 35)
		tufts(212, 300, -100, 178, 35)
		-- weeds where the concrete meets the walls
		for z = -60, 62, 5 do if rng:NextNumber() < 0.7 then plant("Grass" .. rng:NextInteger(1, 2), -114.2 - rng:NextNumber(0, 0.8), z + rng:NextNumber(-1.5, 1.5), rng:NextNumber(0.35, 0.55), 0) end end
		for x = -108, 108, 6 do if rng:NextNumber() < 0.45 and math.abs(x) > 22 and math.abs(math.abs(x) - 69) > 16 then plant("Grass" .. rng:NextInteger(1, 2), x + rng:NextNumber(-2, 2), 68.8 + rng:NextNumber(0, 0.8), rng:NextNumber(0.35, 0.55), 0) end end
		-- the yard itself: weeds come up along the expansion joints, puddles and oil stains on the concrete
		for _, jx in { -201.6, -179.2, -156.8, -134.4, -112, 112, 134.4, 156.8, 179.2, 201.6 } do
			for z = 74, 156, 6 do
				if rng:NextNumber() < 0.35 then plant("Grass" .. rng:NextInteger(1, 2), jx + rng:NextNumber(-0.3, 0.3), z + rng:NextNumber(-2, 2), rng:NextNumber(0.22, 0.38), 0) end
			end
		end
		for _ = 1, 9 do
			local x, z = rng:NextNumber(-200, -120), rng:NextNumber(100, 170)
			if math.abs(z - 118) > 7 then
				local s = rng:NextNumber(2.5, 5)
				local pud = P("YardPuddle", Vector3.new(0.02, s, s * 1.6), at(x, 0.02, z, rng:NextNumber(0, 180)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(58, 60, 62), M.SmoothPlastic, CYL)
				pud.Reflectance = 0.18
			end
		end
		for _ = 1, 14 do
			local s = rng:NextNumber(1.5, 4)
			local st2 = P("YardStain", Vector3.new(0.02, s, s * rng:NextNumber(0.6, 1)), at(rng:NextNumber(-205, -100), 0.015, rng:NextNumber(70, 175), rng:NextNumber(0, 180)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 38, 34), M.SmoothPlastic, CYL)
			st2.Transparency = rng:NextNumber(0.5, 0.75)
		end
		-- the kolkhoz wheat beyond the west yard
		local WT = CP:FindFirstChild("WheatTile")
		if WT then
			local _, ws = WT:GetBoundingBox()
			for i = 0, 2 do
				for j = 0, 1 do
					local m = WT:Clone()
					for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end end
					local cf, size = m:GetBoundingBox()
					local x, z = -330 + i * (ws.X - 0.5), 138 + j * (ws.Z - 0.5)
					m:PivotTo(CFrame.new(O + Vector3.new(x, GRASS - 0.2, z)) * CFrame.new(0, m:GetPivot().Position.Y - (cf.Position.Y - size.Y / 2), 0))
					m.Parent = green
				end
			end
		end
		-- a bench under the oak, a bicycle against the hall wall
		local bcf = at(-226, GRASS, 140, 20)
		P("BenchSeat", Vector3.new(5, 0.25, 1.1), bcf * CFrame.new(0, 1.55, 0), WOOD, M.WoodPlanks)
		P("BenchBack", Vector3.new(5, 1.0, 0.2), bcf * CFrame.new(0, 2.3, 0.5) * CFrame.Angles(math.rad(-10), 0, 0), WOOD, M.WoodPlanks)
		for _, sx in { -2.2, 2.2 } do P("BenchLeg", Vector3.new(0.25, 1.45, 1.0), bcf * CFrame.new(sx, 0.72, 0), STEEL, M.Metal) end
		local bike = at(-113.6, 0, 30, 0)
		for _, dz in { -1.45, 1.45 } do
			P("BikeWheel", Vector3.new(0.08, 2.2, 2.2), bike * CFrame.new(-0.2, 1.1, dz) * CFrame.Angles(0, 0, math.rad(8)), Color3.fromRGB(26, 26, 26), M.Rubber, CYL)
		end
		P("BikeFrame", Vector3.new(0.1, 0.1, 2.4), bike * CFrame.new(-0.08, 1.75, 0) * CFrame.Angles(0, 0, math.rad(8)), Color3.fromRGB(40, 54, 40), M.Metal)
		P("BikeSeat", Vector3.new(0.3, 0.12, 0.6), bike * CFrame.new(0.0, 2.35, 0.7), Color3.fromRGB(60, 40, 28), M.Leather)
		P("BikeBars", Vector3.new(0.9, 0.08, 0.08), bike * CFrame.new(0.0, 2.5, -1.2), Color3.fromRGB(40, 54, 40), M.Metal)
		-- the smoke break by the west wall
		data.smokers = {}
		for k, s in { { -118.5, 44, 120 }, { -121.5, 47, -150 }, { -117.6, 49.6, 200 } } do
			local r = man("Smoker" .. k, k + 3, s[1], 0, s[2], s[3])
			if r then
				local cig = inHand(r, "RightHand", { { "Cigarette", Vector3.new(0.04, 0.04, 0.22), CFrame.new(0.05, -0.3, -0.15), Color3.fromRGB(236, 232, 220), M.SmoothPlastic } })
				if cig.Cigarette then
					local a = Instance.new("Attachment"); a.Position = Vector3.new(0, 0, -0.11); a.Parent = cig.Cigarette
					local ember = Instance.new("PointLight"); ember.Range = 0.6; ember.Brightness = 0.6; ember.Color = Color3.fromRGB(255, 120, 40); ember.Parent = a
					emitter(a, { Name = "CigSmoke", Rate = 3, Color = ColorSequence.new(Color3.fromRGB(210, 210, 206)), Size = NS({ NSK(0, 0.05), NSK(1, 0.5) }),
						Transparency = NS({ NSK(0, 0.6), NSK(1, 1) }), Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(0.2, 0.5), Acceleration = Vector3.new(0.1, 0.6, 0),
						EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(20, 20), Rotation = NumberRange.new(0, 360) })
				end
				table.insert(data.smokers, r)
			end
		end
		-- the stores lorry: a ZiS-5 bringing crates to the quartermaster, and the loader who carries them over
		local src = SQ:FindFirstChild("TankPreviews") and SQ.TankPreviews:FindFirstChild("ZiS5Truck")
		if src then
			local m = src:Clone(); m.Name = "StoresLorry"
			m:ScaleTo(m:GetScale() * 1.4 * LK)
			noPhys(m)
			m.Parent = ex
			local c = m:GetBoundingBox().Position
			local look = frontOf(m)
			local lo = lowest(m)
			local ground = CFrame.lookAt(Vector3.new(c.X, lo, c.Z), Vector3.new(c.X, lo, c.Z) + look)
			data.lorryRel = ground:ToObjectSpace(m:GetPivot())
			data.lorryWheels = wheelsOf(m, ground)
			local _, size = m:GetBoundingBox()
			data.lorryLen = math.max(size.X, size.Z)
			local ex2 = Instance.new("Part"); ex2.Name = "LorryExhaust"; ex2.Size = Vector3.one * 0.2; ex2.Transparency = 1; ex2.Anchored = true
			ex2.CanCollide = false; ex2.CanQuery = false; ex2.CanTouch = false; ex2.CFrame = ground * CFrame.new(size.X * 0.3, 0.8, data.lorryLen * 0.2); ex2.Parent = m
			emitter(ex2, { Name = "Exhaust", Rate = 5, EmissionDirection = Enum.NormalId.Back, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(1, 2),
				Size = NS({ NSK(0, 0.3), NSK(1, 1.4) }), Transparency = NS({ NSK(0, 0.6), NSK(1, 1) }), Acceleration = Vector3.new(0, 0.8, 0),
				Color = ColorSequence.new(Color3.fromRGB(90, 88, 84)), Rotation = NumberRange.new(0, 360) })
			local snd = Instance.new("Sound"); snd.Name = "LorryEngine"; snd.SoundId = ENGINE_SND; snd.Looped = true; snd.Volume = 0; snd.PlaybackSpeed = 1.5
			snd.RollOffMinDistance = 12; snd.RollOffMaxDistance = 160; snd.Parent = ex2
			table.insert(data.sounds, snd)
			data.lorrySnd = snd
			data.lorry = m
			m:PivotTo(CFrame.new(O + Vector3.new(0, -200, 0)) * data.lorryRel)
			data.loader = man("Loader1", 2, -118, 0, 96, 180)
		end
		data.delivered = {}
	end)

	-- ===== the ranges: the assault-gun ridge and its valley, the howitzer battery and its fields =====
	section("rangesGreen", function()
		local CP = SQ:FindFirstChild("CutsceneProps")
		if not CP then return end
		local green = ex:FindFirstChild("Greenery") or Instance.new("Folder")
		green.Name = "Greenery"; green.Parent = ex
		local rng = Random.new(1943)
		local function plant(name, x, z, scale, y)
			local src = CP:FindFirstChild(name)
			if not src then return nil end
			local m = src:Clone()
			m:ScaleTo(m:GetScale() * (scale or 1))
			for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end end
			local cf, size = m:GetBoundingBox()
			local base = cf.Position.Y - size.Y / 2
			m:PivotTo(CFrame.new(O + Vector3.new(x, (y or GRASS) - 0.25, z)) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0) * CFrame.new(0, m:GetPivot().Position.Y - base, 0) * m:GetPivot().Rotation)
			m.Parent = green
			return m
		end
		local function tree(x, z, y)
			local r = rng:NextNumber()
			if r < 0.55 then plant("Birch" .. rng:NextInteger(1, 6), x, z, rng:NextNumber(0.9, 1.25), y)
			elseif r < 0.85 then plant("Pine" .. rng:NextInteger(1, 12), x, z, rng:NextNumber(1.1, 1.4), y)
			else plant("Oak" .. rng:NextInteger(1, 3), x, z, rng:NextNumber(0.8, 1.0), y) end
		end
		local function tuft(x, z, y)
			local r = rng:NextNumber()
			if r < 0.6 then plant("Grass" .. rng:NextInteger(1, 2), x, z, rng:NextNumber(0.8, 1.3), y)
			elseif r < 0.8 then plant("Fern" .. rng:NextInteger(1, 3), x, z, rng:NextNumber(0.5, 0.8), y)
			elseif r < 0.9 then plant("Plant" .. rng:NextInteger(1, 2), x, z, rng:NextNumber(0.4, 0.6), y)
			else plant("Shrub" .. rng:NextInteger(1, 7), x, z, rng:NextNumber(0.4, 0.65), y) end
		end
		-- the assault-gun range's valley floor (its trees are FactoryClient's RangeTrees, real meshes since batch 7;
		-- the old swap loop for ball-topped "Tree" / "Crown" parts had nothing left to swap and was removed 11 Dec 2026)
		local VALLEY = -1.44
		-- copses along the valley's sides and at its far end, scrub round the targets, grass everywhere
		for _, g in { { 250, -130, 26, 8 }, { 560, -160, 28, 9 }, { 300, -380, 30, 10 }, { 520, -400, 30, 9 }, { 420, -440, 36, 12 } } do
			for _ = 1, g[4] do
				local a, d = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * g[3]
				tree(g[1] + math.cos(a) * d, g[2] + math.sin(a) * d, VALLEY)
			end
		end
		for _ = 1, 110 do tuft(rng:NextNumber(240, 560), rng:NextNumber(-430, -40), VALLEY) end
		-- the crest behind the guns: long grass, a few bushes, clear of the guns, ammunition and the range card
		local GUNX = { 337.6, 379.2, 420.8, 462.4 }
		local function nearGun(x, z)
			for _, gx in GUNX do if math.abs(x - gx) < 13 and z < 40 then return true end end
			return (x > 388 and x < 410 and z < 24) or false
		end
		for _ = 1, 70 do
			local x, z = rng:NextNumber(316, 486), rng:NextNumber(30, 72)
			if not nearGun(x, z) and not (math.abs(z - 60) < 3) then tuft(x, z, CREST) end
		end
		-- an ammunition dump behind the crest: crates under a tarpaulin
		local dump = at(400, CREST, 66)
		for k = 0, 5 do P("AmmoDumpBox", Vector3.new(2.6, 1.1, 1.7), dump * CFrame.new(-2.8 + (k % 3) * 2.8, 0.55 + (k // 3) * 1.1, 0), Color3.fromRGB(86, 92, 62), M.WoodPlanks) end
		P("Tarpaulin", Vector3.new(9.2, 0.12, 3.4), dump * CFrame.new(0, 2.3, 0) * CFrame.Angles(math.rad(4), 0, 0), Color3.fromRGB(88, 92, 66), M.Fabric)
		data.spgDump = Vector3.new(400, CREST, 63.4)
		data.spgAmmo = man("Ammo1", 3, 400, CREST, 62, 180)
		data.spgSentry = man("Sentry1", 4, 330, CREST, 58, -90)

		-- the howitzer battery: a treeline across the field ahead, copses either side, brushwood on the pits
		local PITS = { -464, -416, -368 }
		local function nearBattery(x, z)
			for _, px in PITS do if (Vector2.new(x - px, (z - 12.8) * 0.85)).Magnitude < 21 then return true end end
			if x > -512 and x < -484 and z > 28 and z < 52 then return true end       -- the fire-direction tent
			if x > -424 and x < -404 and z > 20 and z < 60 then return true end       -- the ammunition party and trailer
			return false
		end
		for x = -580, -260, 13 do
			if rng:NextNumber() < 0.85 then tree(x + rng:NextNumber(-5, 5), -130 - rng:NextNumber(0, 26)) end
		end
		for _, g in { { -575, 30, 24, 8 }, { -300, -40, 18, 5 } } do
			for _ = 1, g[4] do
				local a, d = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * g[3]
				tree(g[1] + math.cos(a) * d, g[2] + math.sin(a) * d)
			end
		end
		for _ = 1, 130 do
			local x, z = rng:NextNumber(-560, -300), rng:NextNumber(-120, 100)
			if not nearBattery(x, z) then tuft(x, z) end
		end
		-- cut brushwood laid on the sandbags at the front of each pit, to break up its outline
		for _, px in PITS do
			for _, a in { 140, 165, 195, 220 } do
				local r = math.rad(a)
				plant("Shrub" .. rng:NextInteger(1, 7), px + math.sin(r) * 16.5, 12.8 + math.cos(r) * 19.5, rng:NextNumber(0.4, 0.55))
			end
		end
		-- a worn path from the trailer to the guns
		P("BatteryPath", Vector3.new(3.2, 0.06, 26), at(-413, GRASS + 0.03, 44), Color3.fromRGB(104, 88, 64), M.Ground)
		-- the fire-direction post at work: a radio operator cranking the generator, the battery officer at the plot
		data.artyRadio = man("Gunner6", 6, -491.2, GRASS, 41.4, 180)
		data.artyOfficer = man("Gunner7", 7, -497.6, GRASS, 37.0, 180)
		data.artySentry = man("SentryUS1", 5, -540, GRASS, 70, -90)
	end)

	-- ===== the foreman =====
	section("foreman", function()
		local r = man("Foreman", 1, -16, FLOOR, 32, 0)
		if r then
			inHand(r, "LeftHand", {
				{ "Clipboard", Vector3.new(0.7, 0.05, 0.95), CFrame.new(0.05, -0.25, -0.25) * CFrame.Angles(math.rad(-30), 0, 0), Color3.fromRGB(120, 92, 60), M.Wood },
				{ "ClipPaper", Vector3.new(0.6, 0.02, 0.8), CFrame.new(0.05, -0.215, -0.27) * CFrame.Angles(math.rad(-30), 0, 0), Color3.fromRGB(226, 220, 200), M.SmoothPlastic },
			})
		end
		data.foreman = r
	end)
	return ex
end

-- ---------------- motion ----------------
local RUN = {}
local function person(st, r)
	if not r then return nil end
	local R = K.rigOf(r)
	K.setJob(R, "Idle")
	table.insert(st.workers, R)
	local o = { r = r, R = R, hrp = r:FindFirstChild("HumanoidRootPart"), rh = r:GetAttribute("RootH") or 3 }
	local cf = o.hrp.CFrame
	o.pos = cf.Position - Vector3.new(0, o.rh, 0) - st.O
	o.dir = (cf.LookVector * Vector3.new(1, 0, 1)).Unit
	function o.place(p, d)
		o.pos = p
		if d and d.Magnitude > 0.01 then o.dir = Vector3.new(d.X, 0, d.Z).Unit end
		local w = st.O + p + Vector3.new(0, o.rh, 0)
		o.hrp.CFrame = CFrame.lookAt(w, w + o.dir)
	end
	function o.walk(pts, rate)
		rate = rate or 1
		R.rate = rate
		K.setJob(R, "Walk")
		local speed = K.WALK_SPEED * rate
		for _, goal in pts do
			local from, fromDir = o.pos, o.dir
			local d = goal - from
			local flat = Vector3.new(d.X, 0, d.Z)
			local want = flat.Magnitude > 0.05 and flat.Unit or o.dir
			local T = flat.Magnitude / speed
			local t0 = os.clock()
			while st.alive and os.clock() - t0 < T do
				local u = (os.clock() - t0) / T
				local dd = fromDir:Lerp(want, smooth((os.clock() - t0) / 0.45))
				o.place(from:Lerp(goal, u), dd.Magnitude > 0.05 and dd or want)
				RunService.RenderStepped:Wait()
			end
			if not st.alive then return end
			o.place(goal, want)
		end
		K.setJob(R, "Idle")
	end
	function o.face(yawDeg, T)
		local face = Vector3.new(-math.sin(math.rad(yawDeg)), 0, -math.cos(math.rad(yawDeg)))
		local a = o.dir
		local t1 = os.clock()
		T = T or 0.6
		while st.alive and os.clock() - t1 < T do
			local v = a:Lerp(face, smooth((os.clock() - t1) / T))
			if v.Magnitude > 0.05 then o.place(o.pos, v) end
			RunService.RenderStepped:Wait()
		end
		o.place(o.pos, face)
	end
	return o
end
local function waitT(st, t) local t0 = os.clock(); while st.alive and os.clock() - t0 < t do task.wait(0.1) end end
local function listen(st, inst, attr, fn)
	table.insert(st.conns, inst:GetAttributeChangedSignal(attr):Connect(function() if st.alive then task.spawn(fn, inst:GetAttribute(attr)) end end))
end

-- MAIN: chalk up the tally when you buy
RUN.tally = function(f, life, data, st)
	if not data.tally then return end
	local last = TALLY_BASE + upgradeCount()
	drawTally(data.tally.gui, last, false)
	local pl = Players.LocalPlayer
	listen(st, pl, "Upgrades", function()
		local n = TALLY_BASE + upgradeCount()
		if n == last then return end
		local fresh = n > last
		last = n
		drawTally(data.tally.gui, n, fresh)
		if fresh then
			-- a puff of chalk dust off the board
			local b = data.tally.board
			local g = (n - 1) // 5
			local px = 22 + (g % 8) * 52 + 16
			local py = 62 + (g // 8) * 46 + 16
			local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.Transparency = 1; p.Size = Vector3.one * 0.2
			p.CFrame = b.CFrame * CFrame.new((px - 225) / 50, -(py - 130) / 50, 0.2); p.Parent = b
			local e = emitter(p, { Color = ColorSequence.new(CHALK), Size = NS({ NSK(0, 0.15), NSK(1, 0.6) }), Transparency = NS({ NSK(0, 0.5), NSK(1, 1) }),
				Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(0.3, 0.8), SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, -0.4, 0), EmissionDirection = Enum.NormalId.Back })
			e:Emit(14)
			Debris:AddItem(p, 2)
		end
	end)
end

-- MAIN: the whistle and the shift change
RUN.whistle = function(f, life, data, st)
	local w = data.whistle
	if not w then return end
	local men = {}
	for _, r in data.shift or {} do table.insert(men, person(st, r)) end
	local function hide(o) if o then o.place(Vector3.new(-200, -60, 0)) end end
	for _, o in men do hide(o) end
	local FLOOR = data.FLOOR
	local busy = false
	local lastBlow = os.clock() - 40
	local function blow()
		if busy then return end
		busy = true
		lastBlow = os.clock()
		w.snd.Volume = 0.8 * vol(); w.snd.TimePosition = 0; w.snd:Play()
		w.steam.Rate = 55
		task.delay(5.5, function() w.steam.Rate = 0 end)
		-- three in from the yard gate, three off through the middle door
		local IN = { Vector3.new(-70, 0, 172), Vector3.new(-18, 0, 140), Vector3.new(-18, 0, 108), Vector3.new(-5, 0, 80), Vector3.new(-5, 0, 66), Vector3.new(-5, FLOOR, 56) }
		local OUT = { Vector3.new(5, FLOOR, 56), Vector3.new(5, 0, 66), Vector3.new(5, 0, 80), Vector3.new(18, 0, 108), Vector3.new(18, 0, 140), Vector3.new(70, 0, 172) }
		local left = #men
		for k, o in men do
			task.spawn(function()
				local incoming = k <= 3
				local path = incoming and IN or OUT
				local j = (k - 1) % 3
				waitT(st, 1.5 + j * 1.6)
				local side = (j - 1) * 0.9
				local pts = {}
				for i, p in path do pts[i] = p + Vector3.new(side, 0, 0) end
				o.place(pts[1], pts[2] - pts[1])
				o.walk({ table.unpack(pts, 2) }, 0.95 + j * 0.05)
				hide(o)
				left -= 1
				if left <= 0 then busy = false end
			end)
		end
	end
	listen(st, f, "SelectedLine", function(v) if v == "Main" and os.clock() - lastBlow > 45 then task.wait(1.6); if st.alive then blow() end end end)
	waitT(st, 25)
	while st.alive do
		if os.clock() - lastBlow > 150 then blow() end
		waitT(st, 5)
	end
	w.steam.Rate = 0
end

-- LIGHT: the radio fitter
RUN.radio = function(f, life, data, st)
	local ex = life:FindFirstChild("Extras")
	local o = person(st, ex and ex:FindFirstChild("Radioman"))
	if not o then return end
	while st.alive do
		K.setJob(o.R, "Radio")
		waitT(st, 9 + math.random() * 4)
		K.setJob(o.R, "Inspect")
		waitT(st, 3)
	end
end

-- LIGHT: the T-60 lapping the test track
RUN.track = function(f, life, data, st)
	local m = data.trackTank
	if not (m and data.lap) then return end
	local at2, total = K.polyline(data.lap)
	local rel, wheels, L, halfW
	local function take()
		rel, wheels, L = data.ttRel, data.ttWheels or {}, data.ttLen or 10
		halfW = 0
		for _, w in wheels do halfW = math.max(halfW, math.abs(w.wg.Position.X)) end
	end
	take()
	-- each time you come over to the light line, the next light tank is out on the track
	local swap = false
	listen(st, f, "SelectedLine", function(v) if v == "Light" then swap = true end end)
	local G = data.trackG
	local O = st.O
	local s = 0
	local distL, distR = 0, 0
	local lastYaw
	local wp, wc = {}, {}
	if data.ttSnd then data.ttSnd.Volume = 0.35 * vol(); data.ttSnd:Play() end
	local last = os.clock()
	while st.alive do
		if swap or not (m and m.Parent) then
			swap = false
			data.trackIdx = data.trackIdx % #LIGHT_TANKS + 1
			local nm = data.makeTrackTank and data.makeTrackTank(LIGHT_TANKS[data.trackIdx])
			if nm then
				m = nm
				take()
				if data.ttSnd then data.ttSnd.Volume = 0.35 * vol(); data.ttSnd:Play() end
			end
			if not (m and m.Parent) then break end
		end
		local now = os.clock()
		local dt = math.min(0.1, now - last)
		last = now
		local p, d = at2(s)
		local h = data.rampH and data.rampH(p.X, p.Y) or 0
		local speed = (h > 0.05 or (data.rampH and data.rampH(p.X - 6, p.Y) > 0)) and 3.2 or 6.5
		local ds = speed * dt
		s += ds
		if s >= total then s -= total end
		p, d = at2(s)
		-- height and pitch from the ground under the front and back of the tracks
		local fwd = Vector2.new(d.X, d.Y)
		local pf, pb = p + fwd * L * 0.36, p - fwd * L * 0.36
		local hf = data.rampH and data.rampH(pf.X, pf.Y) or 0
		local hb = data.rampH and data.rampH(pb.X, pb.Y) or 0
		local pitch = math.atan2(hf - hb, L * 0.72)
		local roll = math.sin(s * 0.9) * 0.012 + math.sin(s * 2.3) * 0.006
		local yaw = math.atan2(-d.X, -d.Y)
		local g = CFrame.new(O.X + p.X, O.Y + G + (hf + hb) / 2, O.Z + p.Y) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll)
		m:PivotTo(g * rel)
		lastYaw = lastYaw or yaw
		local dy = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
		lastYaw = yaw
		distR += ds + halfW * dy
		distL += ds - halfW * dy
		table.clear(wp); table.clear(wc)
		for _, w in wheels do
			table.insert(wp, w.p)
			table.insert(wc, g * CFrame.new(w.wg.Position) * CFrame.Angles(-(w.side > 0 and distR or distL) / w.r, 0, 0) * w.wg.Rotation)
		end
		if #wp > 0 then workspace:BulkMoveTo(wp, wc, Enum.BulkMoveMode.FireCFrameChanged) end
		if data.ttSnd then data.ttSnd.PlaybackSpeed = 1.1 + speed * 0.03 end
		RunService.RenderStepped:Wait()
	end
end

-- HEAVY: the bore brush in and out, the turret turning on its stand
RUN.bore = function(f, life, data, st)
	local b = data.bore
	if not b then return end
	local m1, m2 = person(st, data.borers[1]), person(st, data.borers[2])
	if not (m1 and m2) then return end
	local O = st.O
	local FLOOR = data.FLOOR
	local arg1 = { walkT = 0, push = 0, rodY = O.Y + b.BY, rodZ = O.Z + b.BZ }
	local arg2 = { walkT = 0, push = 0, rodY = O.Y + b.BY, rodZ = O.Z + b.BZ }
	K.setJob(m1.R, "Brush", arg1); K.setJob(m2.R, "Brush", arg2)
	local d = -0.6
	local function put()
		b.rod.CFrame = CFrame.new(O + Vector3.new(60.75 + d, b.BY, b.BZ))
		b.brush.CFrame = CFrame.new(O + Vector3.new(66 + d - 0.45, b.BY, b.BZ))
		m1.place(Vector3.new(58.2 + d, FLOOR, b.BZ + 0.6), Vector3.new(1, 0, 0))
		m2.place(Vector3.new(55.2 + d, FLOOR, b.BZ + 0.6), Vector3.new(1, 0, 0))
	end
	put()
	local walkT = 0
	while st.alive do
		-- push in (slow, against the bore), then draw it out
		for _, leg in { { -0.6, 6.4, 3.4 }, { 6.4, -0.6, 2.6 } } do
			local d0, d1, T = leg[1], leg[2], leg[3]
			local t0 = os.clock()
			local prev = d
			if d1 < d0 and b.dirt then b.dirt.Rate = 0 end
			while st.alive and os.clock() - t0 < T do
				d = d0 + (d1 - d0) * smooth((os.clock() - t0) / T)
				walkT += (d - prev) / K.WALK_SPEED * 0.8
				prev = d
				arg1.walkT, arg2.walkT = walkT, walkT
				arg1.push = d1 > d0 and 1 or 0; arg2.push = arg1.push
				if d1 > d0 and b.dirt then b.dirt.Rate = d > 5.6 and 14 or 0 end
				put()
				RunService.RenderStepped:Wait()
			end
			if b.dirt then b.dirt.Rate = 0 end
			waitT(st, 0.5)
		end
		if math.random() < 0.3 then waitT(st, 2) end      -- a breather, hands still on the staff
	end
end
RUN.turret = function(f, life, data, st)
	local m = data.standTurret
	if not m then return end
	local o = person(st, data.tester)
	if o then K.setJob(o.R, "Inspect") end
	local base = CFrame.new(data.standAt)
	local rel = data.standRel
	local yaw = 0
	local lamp = data.deskLamp
	while st.alive do
		for _, target in { -65, 55, 0 } do
			local y0 = yaw
			local T = math.abs(target - y0) / 7 + 0.5
			if lamp then lamp.Color = Color3.fromRGB(240, 170, 60) end
			local t0 = os.clock()
			while st.alive and os.clock() - t0 < T do
				yaw = y0 + (target - y0) * smooth((os.clock() - t0) / T)
				m:PivotTo(base * CFrame.Angles(0, math.rad(yaw), 0) * rel)
				RunService.RenderStepped:Wait()
			end
			if lamp then lamp.Color = Color3.fromRGB(90, 200, 90) end
			waitT(st, 2.5)
		end
		waitT(st, 4)
	end
end

-- ASSAULT GUNS: binoculars up for each shot; the clerk chalks the hits
RUN.spg = function(f, life, data, st)
	local obs = {}
	for _, r in data.observers or {} do
		local o = person(st, r)
		if o then o.arg = { up = 1 }; K.setJob(o.R, "Binoc", o.arg); table.insert(obs, o) end
	end
	local clerk = person(st, data.clerk)
	local carg = { write = false }
	if clerk then K.setJob(clerk.R, "Idle") end
	local card = data.card
	local function raise(o, up, T)
		local a0 = o.arg.up
		local t0 = os.clock()
		while st.alive and os.clock() - t0 < T do o.arg.up = a0 + (up - a0) * smooth((os.clock() - t0) / T); RunService.RenderStepped:Wait() end
		o.arg.up = up
	end
	local lastShot = 0
	listen(st, f, "SPGShot", function(v)
		if type(v) ~= "string" then return end
		local gname, land = v:match("^(.-)|(.+)$")
		local k = tonumber((gname or ""):match("(%d+)$"))
		land = tonumber(land) or os.clock()
		lastShot = os.clock()
		for _, o in obs do if o.arg.up < 0.9 then task.spawn(raise, o, 1, 0.5) end end
		task.wait(math.max(0, land - os.clock()) + 0.6)
		if not (st.alive and k and card and card.rows[k]) or math.random() > 0.75 then return end
		-- a hit: the clerk turns to the card and chalks it up
		if clerk then
			carg.write = true; K.setJob(clerk.R, "Chalk", carg)
		end
		task.wait(0.7)
		local row = card.rows[k]
		row.n += 1
		local i = row.n
		if i <= 15 then
			local g, j = (i - 1) // 5, (i - 1) % 5
			local fr = Instance.new("Frame"); fr.BorderSizePixel = 0; fr.BackgroundColor3 = CHALK; fr.BackgroundTransparency = 1
			if j < 4 then fr.Size = UDim2.fromOffset(2, 18); fr.Position = UDim2.fromOffset(g * 34 + j * 6, 5)
			else fr.Size = UDim2.fromOffset(26, 2); fr.Position = UDim2.fromOffset(g * 34 - 4, 13); fr.Rotation = -30 end
			fr.Parent = row.frame
			TweenService:Create(fr, TweenInfo.new(0.5), { BackgroundTransparency = 0.15 }):Play()
		end
		task.wait(0.8)
		if clerk and st.alive then carg.write = false; K.setJob(clerk.R, "Idle") end
	end)
	-- between shots the officers lower their glasses now and then, talk, raise them again
	while st.alive do
		waitT(st, 3 + math.random() * 4)
		if os.clock() - lastShot > 6 then
			local o = obs[math.random(math.max(1, #obs))]
			if o then raise(o, 0, 0.6); waitT(st, 2.5 + math.random() * 2); raise(o, 1, 0.6) end
		end
	end
end

-- ARTILLERY: rounds hand to hand into the middle Priest; the empty case thrown out after each salvo
RUN.arty = function(f, life, data, st)
	local chain = {}
	for k, c in data.chain or {} do
		local o = person(st, c.r)
		if o then o.arg = { yaw = -60, lift = 0 }; K.setJob(o.R, "Pass", o.arg); chain[k] = o end
	end
	if #chain < 2 then return end
	local rnd = data.round
	local O = st.O
	local gun = f:FindFirstChild("BatteryGun_2")
	local gp = gun and gun:GetPivot().Position - O or Vector3.new(data.gunX, 0, 12.8)
	local _, gs = (gun or rnd):GetBoundingBox()
	local deck = Vector3.new(gp.X + 1.6, data.PIT + 4.4, 12.8 + math.max(gs.X, gs.Z) / 2 - 2.2)
	local function hands(o)
		local l, r = o.r:FindFirstChild("LeftHand"), o.r:FindFirstChild("RightHand")
		local ut = o.r:FindFirstChild("UpperTorso")
		if not (l and r and ut) then return o.hrp.CFrame end
		return CFrame.fromMatrix((l.Position + r.Position) / 2 - ut.CFrame.UpVector * 0.1, ut.CFrame.RightVector, ut.CFrame.UpVector)
	end
	local holder = nil
	local follow = RunService.RenderStepped:Connect(function()
		if holder then rnd:PivotTo(hands(holder)) end
	end)
	table.insert(st.conns, follow)
	local function twist(o, y1, T, lift)
		local y0, l0 = o.arg.yaw, o.arg.lift
		local t0 = os.clock()
		while st.alive and os.clock() - t0 < T do
			local u = smooth((os.clock() - t0) / T)
			o.arg.yaw = y0 + (y1 - y0) * u
			o.arg.lift = l0 + ((lift or 0) - l0) * u
			RunService.RenderStepped:Wait()
		end
		o.arg.yaw = y1; o.arg.lift = lift or 0
	end
	local passing = false
	local function passOne()
		if passing then return end
		passing = true
		-- the first man takes a round off the trailer's tail (turned right, toward it)
		local tail = CFrame.new(O + data.trailerTail) * CFrame.Angles(0, math.rad(90), 0)
		rnd:PivotTo(tail)
		twist(chain[1], -75, 0.4)
		holder = chain[1]
		for k = 1, #chain do
			local o = chain[k]
			holder = o
			if k < #chain then
				-- the next man turns to take it while this one swings round with it
				task.spawn(twist, chain[k + 1], -70, 0.55)
				twist(o, 70, 0.6)
				holder = chain[k + 1]
				task.spawn(twist, o, -60, 0.8)
			else
				-- the last man lifts it up to the loader in the fighting compartment
				twist(o, 0, 0.5, 1)
				holder = nil
				local from = rnd:GetPivot()
				local to = CFrame.new(O + deck) * from.Rotation
				local t0 = os.clock()
				while st.alive and os.clock() - t0 < 0.35 do rnd:PivotTo(from:Lerp(to, (os.clock() - t0) / 0.35)); RunService.RenderStepped:Wait() end
				rnd:PivotTo(CFrame.new(O + Vector3.new(0, -100, 0)))
				twist(o, -60, 0.6, 0)
			end
		end
		passing = false
	end
	local function ejectCase()
		-- the empty brass thrown out over the side of the hull onto the ground
		local c = Instance.new("Part"); c.Name = "SpentCase"; c.Shape = CYL; c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false
		c.Size = Vector3.new(1.2, 0.38, 0.38); c.Color = Color3.fromRGB(196, 160, 70); c.Material = M.Metal; c.Parent = life:FindFirstChild("Extras")
		local p0 = O + deck + Vector3.new(0, 0.6, -1.5)
		local p1 = O + Vector3.new(gp.X + 6 + math.random() * 2.5, data.PIT + 0.19, deck.Z - 1 - math.random() * 4)
		local spin = math.random() * 6
		local t0 = os.clock()
		while os.clock() - t0 < 0.7 do
			local u = (os.clock() - t0) / 0.7
			c.CFrame = CFrame.new(p0:Lerp(p1, u) + Vector3.new(0, math.sin(u * math.pi) * 2.2, 0)) * CFrame.Angles(0, spin, u * 9)
			RunService.RenderStepped:Wait()
		end
		c.CFrame = CFrame.new(p1) * CFrame.Angles(0, spin, 0)
		table.insert(data.cases, c)
		if #data.cases > 8 then table.remove(data.cases, 1):Destroy() end
	end
	listen(st, f, "ArtySalvo", function()
		-- gun 2 fires half a second into the salvo
		task.wait(1.4)
		if not st.alive then return end
		ejectCase()
		task.wait(0.4)
		if st.alive then passOne() end
	end)
	while st.alive do
		waitT(st, 10 + math.random() * 6)
		if st.alive and not passing then passOne() end
	end
end

-- the foreman goes to whichever line you're looking at
local FOREMAN = {
	Main = { pts = { Vector3.new(-16, 0, -20), Vector3.new(-22, 0, -60) }, yaw = 0, job = "Inspect" },
	Light = { pts = { Vector3.new(-30, 0, 20), Vector3.new(-30, 0, -22), Vector3.new(-57.5, 0, -22) }, yaw = 90, job = "Inspect" },
	Medium = { pts = { Vector3.new(-16, 0, -36), Vector3.new(-10.5, 0, -36) }, yaw = -90, job = "Inspect" },
	Heavy = { pts = { Vector3.new(27, 0, 22), Vector3.new(40, 0, -12), Vector3.new(50.5, 0, -12) }, yaw = -90, job = "Inspect" },
}
RUN.foreman = function(f, life, data, st)
	local o = person(st, data.foreman)
	if not o then return end
	local FLOOR = data.FLOOR
	local HOME = Vector3.new(-16, FLOOR, 32)
	local want = f:GetAttribute("SelectedLine")
	local at = "home"
	listen(st, f, "SelectedLine", function(v) want = v end)
	local function route(name)
		local r = FOREMAN[name]
		local out = {}
		if r then for i, p in r.pts do out[i] = Vector3.new(p.X, FLOOR, p.Z) end end
		return out
	end
	while st.alive do
		local target = FOREMAN[want] and want or "home"
		if target ~= at then
			-- back along the way he came, then out to the new line
			if at ~= "home" then
				local back = route(at)
				local rev = {}
				for i = #back - 1, 1, -1 do table.insert(rev, back[i]) end
				table.insert(rev, HOME)
				o.walk(rev, 1.4)
			end
			at = "home"
			target = FOREMAN[want] and want or "home"
			if target ~= "home" and st.alive then
				o.walk(route(target), 1.4)
				o.face(FOREMAN[target].yaw, 0.5)
				K.setJob(o.R, FOREMAN[target].job)
				at = target
			else
				o.face(0, 0.5)
			end
		end
		task.wait(0.25)
	end
end

-- MAIN: the platoon commander walks the line, stopping at each crew; the crews salute for a platoon-wide upgrade
RUN.platoon = function(f, life, data, st)
	-- the platoon you're using now: your current front's slots
	local G = SQ:FindFirstChild("Garage")
	local ok, s = pcall(function() return G and G:InvokeServer("Get") end)
	if not st.alive then return end
	if ok and type(s) == "table" and type(s.Slots) == "table" then
		local front = s.Front or "USSR"
		local slots = s.Slots[front] or {}
		local PV = SQ:FindFirstChild("TankPreviews")
		local ids = {}
		for i = 1, math.min(6, tonumber(s.Unlocked) or 6) do
			local id = slots[i] or slots[tostring(i)]
			if type(id) == "string" and PV and PV:FindFirstChild(id) then table.insert(ids, id) end
		end
		local sig = front .. ":" .. table.concat(ids, ",")
		if #ids > 0 and sig ~= data.platoonSig and data.buildPlatoon then
			data.platoonSig = sig
			data.buildPlatoon(ids, front)
			local flag = life:FindFirstChild("Extras") and life.Extras:FindFirstChild("PlatoonFlag")
			if flag then
				flag.Color = (front == "US" and Color3.fromRGB(40, 54, 112)) or (front == "Germany" and Color3.fromRGB(196, 110, 140)) or Color3.fromRGB(170, 32, 28)
			end
		end
	end
	local crew = {}
	for _, r in data.crew or {} do local o = person(st, r); if o then table.insert(crew, o) end end
	local off = person(st, data.officer)
	local clerk = person(st, data.qmClerk)
	if clerk then K.setJob(clerk.R, "Radio") end
	local saluting = false
	data.salute = function(T)
		if saluting then return end
		saluting = true
		for i, o in crew do task.delay(i * 0.06, function() if st.alive then o.sarg = { }; K.setJob(o.R, "Salute", o.sarg) end end) end
		if off then off.sarg = {}; K.setJob(off.R, "Salute", off.sarg) end
		waitT(st, T or 4)
		for _, o in crew do K.setJob(o.R, "Idle") end
		if off then K.setJob(off.R, off.job or "Idle") end
		saluting = false
	end
	if not off then return end
	local xs, lz = data.platoonXs or {}, data.platoonLine or 101
	while st.alive do
		for _, x in xs do
			while saluting and st.alive do task.wait(0.2) end
			off.job = "Walk"
			off.walk({ Vector3.new(x, 0, lz) }, 0.9)
			if not st.alive then return end
			off.face(0, 0.5)
			off.job = "Inspect"
			if not saluting then K.setJob(off.R, "Inspect") end
			waitT(st, 3.5 + math.random() * 2)
		end
		while saluting and st.alive do task.wait(0.2) end
		off.job = "Walk"
		off.walk({ Vector3.new(data.officerHome or -208, 0, lz) }, 1.1)
		off.face(-90, 0.5)
		off.job = "Idle"
		waitT(st, 6)
	end
end

-- OUTSIDE: the smoke break, the stores lorry and its loader, rooks wheeling over the fields
RUN.outside = function(f, life, data, st)
	local O = st.O
	-- the smokers: standing easy, a draw on the cigarette now and then, one of them talking with his hands
	for i, r in data.smokers or {} do
		local o = person(st, r)
		if o then
			task.spawn(function()
				local arg = { up = 0 }
				K.setJob(o.R, "Smoke", arg)
				waitT(st, i * 1.7)
				while st.alive do
					waitT(st, 5 + math.random() * 6)
					local t0 = os.clock()
					while st.alive and os.clock() - t0 < 0.7 do arg.up = smooth((os.clock() - t0) / 0.7); RunService.RenderStepped:Wait() end
					waitT(st, 1.4)
					t0 = os.clock()
					while st.alive and os.clock() - t0 < 0.8 do arg.up = 1 - smooth((os.clock() - t0) / 0.8); RunService.RenderStepped:Wait() end
					arg.up = 0
					if i == 2 and math.random() < 0.5 then K.setJob(o.R, "Inspect"); waitT(st, 3); K.setJob(o.R, "Smoke", arg) end
				end
			end)
		end
	end
	-- rooks: a loose flock wheeling over the field west of the works
	task.spawn(function()
		local birds = {}
		local fold = Instance.new("Folder"); fold.Name = "Rooks"; fold.Parent = life:FindFirstChild("Extras")
		local BLK = Color3.fromRGB(22, 22, 24)
		for k = 1, 9 do
			local function bp(name, size, shape)
				local p = Instance.new("Part"); p.Name = name; p.Size = size; p.Color = BLK; p.Material = M.SmoothPlastic; p.Anchored = true
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; if shape then p.Shape = shape end; p.Parent = fold
				return p
			end
			table.insert(birds, { body = bp("RookBody", Vector3.new(0.5, 0.45, 1.1), BALL), l = bp("RookWing", Vector3.new(1.5, 0.06, 0.6)), r = bp("RookWing", Vector3.new(1.5, 0.06, 0.6)),
				ph = k * 0.9, rad = 28 + (k % 4) * 7, h = 34 + (k % 3) * 5, sp = 0.16 + (k % 5) * 0.012, flap = 7 + (k % 3) })
		end
		local parts, cfs = {}, {}
		while st.alive do
			local t = os.clock()
			table.clear(parts); table.clear(cfs)
			for k, b in birds do
				local a = t * b.sp + b.ph
				local c = Vector3.new(-250 + math.sin(t * 0.05) * 30, b.h + math.sin(t * 0.7 + k) * 2, 40 + math.cos(t * 0.04) * 25)
				local p = O + c + Vector3.new(math.cos(a) * b.rad, 0, math.sin(a) * b.rad * 0.7)
				local dir = Vector3.new(-math.sin(a) * b.rad, 0, math.cos(a) * b.rad * 0.7).Unit
				-- banked into the turn; flapping, then gliding
				local cf = CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, math.rad(-18))
				local glide = math.sin(t * 0.6 + k) > 0.3
				local w = glide and math.rad(4) or math.sin(t * b.flap + k) * math.rad(38)
				table.insert(parts, b.body); table.insert(cfs, cf)
				table.insert(parts, b.l); table.insert(cfs, cf * CFrame.new(-0.2, 0.05, 0.05) * CFrame.Angles(0, 0, -w) * CFrame.new(-0.7, 0, 0))
				table.insert(parts, b.r); table.insert(cfs, cf * CFrame.new(0.2, 0.05, 0.05) * CFrame.Angles(0, 0, w) * CFrame.new(0.7, 0, 0))
			end
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			RunService.RenderStepped:Wait()
		end
		fold:Destroy()
	end)
	-- the stores lorry: in from the west road, stops by the quartermaster, the loader carries a crate across,
	-- then it carries on along the front of the hall and away east
	local m = data.lorry
	if not m then return end
	local loader = person(st, data.loader)
	local rel, wheels, L = data.lorryRel, data.lorryWheels or {}, data.lorryLen or 12
	local halfW = 0
	for _, w in wheels do halfW = math.max(halfW, math.abs(w.wg.Position.X)) end
	local distL, distR, lastYaw = 0, 0, nil
	local wp, wc = {}, {}
	local pos2, yaw = Vector2.new(-340, 118), math.atan2(-1, 0)
	local function ground(x, z) return (x < -208 or x > 208) and data.GRASS or 0 end
	local function put(ds)
		local g = CFrame.new(O.X + pos2.X, O.Y + ground(pos2.X, pos2.Y), O.Z + pos2.Y) * CFrame.Angles(0, yaw, 0)
		m:PivotTo(g * rel)
		lastYaw = lastYaw or yaw
		local dy = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
		lastYaw = yaw
		distR += (ds or 0) + halfW * dy
		distL += (ds or 0) - halfW * dy
		table.clear(wp); table.clear(wc)
		for _, w in wheels do
			table.insert(wp, w.p)
			table.insert(wc, g * CFrame.new(w.wg.Position) * CFrame.Angles(-(w.side > 0 and distR or distL) / w.r, 0, 0) * w.wg.Rotation)
		end
		if #wp > 0 then workspace:BulkMoveTo(wp, wc, Enum.BulkMoveMode.FireCFrameChanged) end
	end
	local function drive(pts, speed)
		local at2, total = K.polyline(pts)
		local T = total / speed + 1.5
		local t0 = os.clock()
		local last = 0
		while st.alive and os.clock() - t0 < T do
			local s = total * smooth((os.clock() - t0) / T)
			local p, d = at2(s)
			pos2 = p; yaw = math.atan2(-d.X, -d.Y)
			put(s - last); last = s
			RunService.RenderStepped:Wait()
		end
	end
	local function engine(on)
		local s = data.lorrySnd
		if not s then return end
		if on then s.Volume = 0.3 * vol(); if not s.IsPlaying then s:Play() end else s:Stop() end
	end
	local crateSrc = Instance.new("Part"); crateSrc.Name = "DeliveryCrate"; crateSrc.Size = Vector3.new(2.2, 1.3, 1.5); crateSrc.Color = Color3.fromRGB(96, 100, 70)
	crateSrc.Material = M.WoodPlanks; crateSrc.Anchored = true; crateSrc.CanCollide = false; crateSrc.CanQuery = false; crateSrc.CanTouch = false
	if loader then loader.place(Vector3.new(-112, 0, 96), Vector3.new(0, 0, 1)) end
	waitT(st, 6)
	while st.alive do
		-- in from the west road
		pos2, yaw = Vector2.new(-340, 118), math.atan2(-1, 0)
		engine(true)
		local pts = {}
		for x = -340, -126, 6 do table.insert(pts, Vector2.new(x, 118)) end
		drive(pts, 9)
		if not st.alive then break end
		waitT(st, 1.5)
		-- the loader takes a crate off the tail and carries it to the stores stack
		if loader then
			local tail = Vector3.new(-126 - L / 2 - 1.2, 0, 118)
			loader.walk({ Vector3.new(-112, 0, 112), tail + Vector3.new(0, 0, -2.2) }, 1.1)
			loader.face(180, 0.4)
			waitT(st, 0.6)
			local crate = crateSrc:Clone(); crate.Parent = life:FindFirstChild("Extras")
			local ut = loader.r:FindFirstChild("UpperTorso")
			local carry = RunService.RenderStepped:Connect(function()
				if ut and crate.Parent then crate.CFrame = ut.CFrame * CFrame.new(0, -0.35, -1.25) end
			end)
			table.insert(st.conns, carry)
			loader.R.rate = 0.95
			data.dropN = (data.dropN or 0) + 1
			local stackAt = Vector3.new(-98.5 + (data.dropN % 3) * 2.4, 0, 79.5)
			K.setJob(loader.R, "Carry")
			local function carryTo(goal)
				local from, fromDir = loader.pos, loader.dir
				local d = goal - from
				local want = Vector3.new(d.X, 0, d.Z).Unit
				local T = d.Magnitude / (K.WALK_SPEED * 0.95)
				local t0 = os.clock()
				while st.alive and os.clock() - t0 < T do
					local u = (os.clock() - t0) / T
					loader.place(from:Lerp(goal, u), fromDir:Lerp(want, smooth((os.clock() - t0) / 0.45)))
					RunService.RenderStepped:Wait()
				end
				loader.place(goal, want)
			end
			carryTo(Vector3.new(-112, 0, 104))
			carryTo(Vector3.new(stackAt.X, 0, 96))
			carryTo(stackAt + Vector3.new(0, 0, 2.4))
			carry:Disconnect()
			crate.CFrame = CFrame.new(O + stackAt + Vector3.new(0, 0.65, 0)) * CFrame.Angles(0, math.rad(math.random(-8, 8)), 0)
			table.insert(data.delivered, crate)
			if #data.delivered > 3 then table.remove(data.delivered, 1):Destroy() end
			K.setJob(loader.R, "Idle")
			waitT(st, 0.8)
			loader.walk({ Vector3.new(-112, 0, 96) }, 1)
			loader.face(180, 0.5)
		else
			waitT(st, 12)
		end
		waitT(st, 2)
		-- on, along the front of the hall and away east
		local out = { Vector2.new(-126, 118), Vector2.new(-100, 118), Vector2.new(-88, 108), Vector2.new(-80, 99) }
		for x = -70, 236, 8 do table.insert(out, Vector2.new(x, 98)) end
		drive(out, 9)
		engine(false)
		m:PivotTo(CFrame.new(O + Vector3.new(0, -200, 0)) * rel)
		waitT(st, 50 + math.random() * 40)
	end
	engine(false)
end

-- a loose flock of birds wheeling round a centre (hall coords)
local function flock(st, parent, cx, cz, n, h)
	task.spawn(function()
		local birds = {}
		local fold = Instance.new("Folder"); fold.Name = "Flock"; fold.Parent = parent
		local BLK = Color3.fromRGB(22, 22, 24)
		for k = 1, n do
			local function bp(name, size, shape)
				local p = Instance.new("Part"); p.Name = name; p.Size = size; p.Color = BLK; p.Material = M.SmoothPlastic; p.Anchored = true
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; if shape then p.Shape = shape end; p.Parent = fold
				return p
			end
			table.insert(birds, { body = bp("BirdBody", Vector3.new(0.5, 0.45, 1.1), BALL), l = bp("BirdWing", Vector3.new(1.5, 0.06, 0.6)), r = bp("BirdWing", Vector3.new(1.5, 0.06, 0.6)),
				ph = k * 0.9, rad = 26 + (k % 4) * 7, h = h + (k % 3) * 5, sp = 0.15 + (k % 5) * 0.013, flap = 7 + (k % 3) })
		end
		local parts, cfs = {}, {}
		while st.alive do
			local t = os.clock()
			table.clear(parts); table.clear(cfs)
			for k, b in birds do
				local a = t * b.sp + b.ph
				local c = Vector3.new(cx + math.sin(t * 0.05) * 25, b.h + math.sin(t * 0.7 + k) * 2, cz + math.cos(t * 0.04) * 20)
				local p = st.O + c + Vector3.new(math.cos(a) * b.rad, 0, math.sin(a) * b.rad * 0.7)
				local dir = Vector3.new(-math.sin(a) * b.rad, 0, math.cos(a) * b.rad * 0.7).Unit
				local cf = CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, math.rad(-18))
				local glide = math.sin(t * 0.6 + k) > 0.3
				local w = glide and math.rad(4) or math.sin(t * b.flap + k) * math.rad(38)
				table.insert(parts, b.body); table.insert(cfs, cf)
				table.insert(parts, b.l); table.insert(cfs, cf * CFrame.new(-0.2, 0.05, 0.05) * CFrame.Angles(0, 0, -w) * CFrame.new(-0.7, 0, 0))
				table.insert(parts, b.r); table.insert(cfs, cf * CFrame.new(0.2, 0.05, 0.05) * CFrame.Angles(0, 0, w) * CFrame.new(0.7, 0, 0))
			end
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			RunService.RenderStepped:Wait()
		end
		fold:Destroy()
	end)
end
-- a sentry pacing a beat: there and back, a pause at each end to look about
local function pace(st, o, a, b, y)
	task.spawn(function()
		while st.alive do
			o.walk({ Vector3.new(b.X, y, b.Y) }, 0.8)
			K.setJob(o.R, "Inspect"); waitT(st, 3 + math.random() * 3)
			o.walk({ Vector3.new(a.X, y, a.Y) }, 0.8)
			K.setJob(o.R, "Idle"); waitT(st, 3 + math.random() * 3)
		end
	end)
end
-- the ranges at work: sentries, the ammunition carrier on the ridge, the battery's fire-direction post, birds
RUN.ranges = function(f, life, data, st)
	local ex = life:FindFirstChild("Extras")
	flock(st, ex, 400, -220, 7, 40)
	flock(st, ex, -420, -150, 8, 42)
	local s1 = person(st, data.spgSentry)
	if s1 then pace(st, s1, Vector2.new(330, 58), Vector2.new(478, 58), data.CREST) end
	local s2 = person(st, data.artySentry)
	if s2 then pace(st, s2, Vector2.new(-540, 70), Vector2.new(-540, -60), data.GRASS) end
	local ro = person(st, data.artyRadio)
	if ro then K.setJob(ro.R, "Wrench") end
	local off = person(st, data.artyOfficer)
	if off then K.setJob(off.R, "Inspect") end
	-- the ammunition carrier: a box from the dump to the second gun, and back for another
	local am = person(st, data.spgAmmo)
	if am and data.spgDump then
		task.spawn(function()
			local Y = data.CREST
			local box = Instance.new("Part"); box.Name = "CarriedBox"; box.Size = Vector3.new(1.6, 0.9, 1.0); box.Color = Color3.fromRGB(86, 92, 62)
			box.Material = M.WoodPlanks; box.Anchored = true; box.CanCollide = false; box.CanQuery = false; box.CanTouch = false
			local ut = am.r:FindFirstChild("UpperTorso")
			while st.alive do
				waitT(st, 6 + math.random() * 6)
				if not st.alive then break end
				K.setJob(am.R, "Inspect"); waitT(st, 0.8)
				box.Parent = ex
				local conn = RunService.RenderStepped:Connect(function() if ut then box.CFrame = ut.CFrame * CFrame.new(0, -0.35, -1.2) end end)
				table.insert(st.conns, conn)
				K.setJob(am.R, "Carry")
				local function go(goal)
					local from, fromDir = am.pos, am.dir
					local d = goal - from
					local want = Vector3.new(d.X, 0, d.Z).Unit
					local T = d.Magnitude / (K.WALK_SPEED * 0.9)
					local t0 = os.clock()
					while st.alive and os.clock() - t0 < T do
						am.place(from:Lerp(goal, (os.clock() - t0) / T), fromDir:Lerp(want, smooth((os.clock() - t0) / 0.45)))
						RunService.RenderStepped:Wait()
					end
					am.place(goal, want)
				end
				am.R.rate = 0.9
				go(Vector3.new(384, Y, 50))
				go(Vector3.new(382.5, Y, 39.5))
				conn:Disconnect(); box.Parent = nil
				K.setJob(am.R, "Inspect"); waitT(st, 1.2)
				am.walk({ Vector3.new(384, Y, 50), Vector3.new(400, Y, 62) }, 1)
				am.face(0, 0.5)
				K.setJob(am.R, "Idle")
			end
		end)
	end
end

-- an upgrade bought: weld flash on the line's tank, then its name stencilled on the hull
local LOOK = {
	Main = Vector3.new(0, 0, 125), Light = Vector3.new(-73.6, 4.8, -22.4), Medium = Vector3.new(3.2, 6.4, -9.6),
	Heavy = Vector3.new(76.8, 0, 1.6), SPG = Vector3.new(409.6, 6.4, -96), Arty = Vector3.new(-416, 3.2, -80),
}
local function targetTank(f, tree, O)
	local want = LOOK[tree] and (O + LOOK[tree]) or nil
	if not want then return nil end
	local best, bd = nil, math.huge
	for _, m in f:GetChildren() do
		if m:IsA("Model") and (m:FindFirstChild("Turret") or m:FindFirstChild("Root")) and m.Name ~= "CraneLoad" then
			local kit = m:GetAttribute("KitType") ~= nil
			local okT = (tree == "SPG" and m.Name:find("^FiringGun_")) or (tree == "Arty" and m.Name == "BatteryGun_2")
				or ((tree == "Medium" or tree == "Heavy") and kit) or (tree == "Light" or tree == "Main")
			if okT then
				local d = (m:GetPivot().Position - want).Magnitude
				if d < bd then bd = d; best = m end
			end
		end
	end
	return best
end
local function weldStencil(m, tree, name)
		-- a pop-up over the tank: "+Upgrade" in gold, rising and fading away
		local old = m:FindFirstChild("UpgradePopup"); if old then old:Destroy() end
		local cf0, size0 = m:GetBoundingBox()
		local anchor = Instance.new("Part"); anchor.Name = "UpgradePopup"; anchor.Anchored = true; anchor.CanCollide = false; anchor.CanQuery = false
		anchor.CanTouch = false; anchor.Transparency = 1; anchor.Size = Vector3.one * 0.2
		anchor.CFrame = CFrame.new(cf0.Position + Vector3.new(0, size0.Y / 2 + 1.5, 0)); anchor.Parent = m
		local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(420, 70); bb.AlwaysOnTop = true; bb.LightInfluence = 0
		bb.MaxDistance = 2000; bb.StudsOffset = Vector3.zero; bb.Parent = anchor
		local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = "+" .. name
		tl.Font = Enum.Font.GothamBlack; tl.TextSize = 30; tl.TextColor3 = Color3.fromRGB(255, 214, 90)
		tl.TextStrokeColor3 = Color3.fromRGB(30, 24, 10); tl.TextStrokeTransparency = 0.2; tl.TextTransparency = 1; tl.Parent = bb
		local sc = Instance.new("UIScale"); sc.Scale = 0.6; sc.Parent = tl
		TweenService:Create(tl, TweenInfo.new(0.25), { TextTransparency = 0, TextStrokeTransparency = 0.2 }):Play()
		TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(bb, TweenInfo.new(2.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 3, 0) }):Play()
		task.delay(1.4, function()
			if not tl.Parent then return end
			TweenService:Create(tl, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end)
		Debris:AddItem(anchor, 2.8)
		local cam = workspace.CurrentCamera
		local c = m:GetBoundingBox().Position
		-- the side of the turret (or casemate) facing you, where the works painted their stencils: a level ray
		-- from your side at turret height (not the gun)
		local parts = {}
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and not d:FindFirstAncestor("Gun") and not d.Name:find("Barrel") and not d.Name:find("Mantlet") and d.Transparency < 0.5 then
				table.insert(parts, d); d.CanQuery = true
			end
		end
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
		local camP = cam.CFrame.Position
		local tur = m:FindFirstChild("Turret")
		local hy = c.Y
		if tur and tree ~= "Arty" then hy = tur:GetBoundingBox().Position.Y - 0.1 end
		local flat = Vector3.new(c.X - camP.X, 0, c.Z - camP.Z)
		if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, -1) end
		flat = flat.Unit
		local hit = workspace:Raycast(Vector3.new(c.X, hy, c.Z) - flat * 40, flat * 80, rp)
		if not hit then hit = workspace:Raycast(camP, (c - camP) * 1.5, rp) end
		for _, d in parts do d.CanQuery = false end
		local pos = hit and hit.Position or c
		local nrm = hit and hit.Normal or (from - c).Unit
		local owner = hit and hit.Instance or m:FindFirstChildWhichIsA("BasePart", true)
		-- the flash: an arc's blue-white glare flickering, a shower of sparks, the crackle
		local a = Instance.new("Part"); a.Name = "UpgradeArc"; a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false
		a.Shape = BALL; a.Material = M.Neon; a.Color = Color3.fromRGB(210, 230, 255); a.Size = Vector3.one * 0.35
		a.CFrame = CFrame.new(pos + nrm * 0.15 + Vector3.new(0, 0.55, 0)); a.Parent = m
		local gl = Instance.new("PointLight"); gl.Range = 16; gl.Brightness = 6; gl.Color = Color3.fromRGB(190, 210, 255); gl.Shadows = true; gl.Parent = a
		local sp = Instance.new("Attachment"); sp.Parent = a; sp.WorldCFrame = CFrame.lookAt(a.Position, a.Position + nrm) * CFrame.Angles(math.rad(-90), 0, 0)
		local pe = Instance.new("ParticleEmitter"); pe.Rate = 160; pe.Lifetime = NumberRange.new(0.25, 0.7); pe.Speed = NumberRange.new(6, 13)
		pe.SpreadAngle = Vector2.new(55, 55); pe.Size = NS({ NSK(0, 0.08), NSK(1, 0.02) }); pe.LightEmission = 1; pe.Drag = 1
		pe.Orientation = Enum.ParticleOrientation.VelocityParallel; pe.Squash = NS(-1.5)
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 240, 180), Color3.fromRGB(255, 130, 40)); pe.Acceleration = Vector3.new(0, -30, 0)
		pe.EmissionDirection = Enum.NormalId.Top; pe.Parent = sp
		local snd = Instance.new("Sound"); snd.SoundId = ARC_SND; snd.Volume = 0.6 * vol(); snd.Looped = true; snd.RollOffMinDistance = 20; snd.RollOffMaxDistance = 400; snd.Parent = a
		snd:Play()
		local t0 = os.clock()
		while os.clock() - t0 < 1.6 do
			local on = math.random() < 0.8
			gl.Brightness = on and (4 + math.random() * 5) or 0.5
			a.Transparency = on and 0 or 0.7
			task.wait(0.05)
		end
		pe.Rate = 0; snd:Stop()
		a.Transparency = 1; gl.Brightness = 0
		Debris:AddItem(a, 1)
		-- the hot spot cools from orange
		local glow = Instance.new("Part"); glow.Anchored = true; glow.CanCollide = false; glow.CanQuery = false; glow.CanTouch = false
		glow.Shape = CYL; glow.Size = Vector3.new(0.02, 0.5, 0.5); glow.Material = M.Neon; glow.Color = Color3.fromRGB(255, 140, 50)
		glow.CFrame = CFrame.lookAt(pos + nrm * 0.02, pos + nrm * 2) * CFrame.Angles(0, math.rad(90), 0); glow.Parent = m
		TweenService:Create(glow, TweenInfo.new(2.5), { Transparency = 1, Color = Color3.fromRGB(80, 30, 10) }):Play()
		Debris:AddItem(glow, 2.6)
end
RUN.upgrade = function(f, life, data, st)
	listen(st, f, "UpgradeFx", function(v)
		if type(v) ~= "string" then return end
		local tree, name = v:match("^(.-)|(.-)|")
		if not tree then return end
		if tree == "Main" and data.platoon and #data.platoon > 0 then
			-- a platoon-wide upgrade: the crews come to the salute and every tank in the line gets it, one after another
			if data.salute then task.spawn(data.salute, 4) end
			for _, m in data.platoon do
				if m.Parent then task.spawn(weldStencil, m, tree, name) end
				task.wait(0.45)
			end
			return
		end
		local m = targetTank(f, tree, st.O)
		if m then weldStencil(m, tree, name) end
	end)
end

function X.SetActive(f, on, life, kit)
	K = kit
	local data = DATA[life]
	if not data then return end
	if data.st then
		data.st.alive = false
		for _, c in data.st.conns do c:Disconnect() end
		data.st = nil
	end
	if not on then
		for _, s in data.sounds do s:Stop() end
		return
	end
	local st = { alive = true, conns = {}, workers = {}, O = f:GetAttribute("Origin") or Vector3.new(0, 0, 2600) }
	data.st = st
	table.insert(st.conns, RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for _, R in st.workers do pcall(K.stepWorker, R, now) end
	end))
	for name, fn in RUN do
		task.spawn(function()
			local ok, e = pcall(fn, f, life, data, st)
			if not ok then warn("[Extras] " .. name .. ": " .. tostring(e)) end
		end)
	end
end
return X
