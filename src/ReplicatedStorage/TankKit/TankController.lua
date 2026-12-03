--!strict
--[[
	TankController — reusable movement + aiming "animations" for any tank model.

	Works with any model laid out like the TankTemplates:
	  Model (PrimaryPart = Hull, front faces -Z)
	    Track (x2, left/right by X position)
	    RoadWheel / Sprocket / Idler / ReturnRoller / Tyre  (spin with the track on their side)
	    Turret (Model, PrimaryPart = TurretBase)  -> rotates around the hull's up axis
	      Gun (Model, contains Mantlet)          -> elevates around the turret's right axis

	Tuning comes from attributes on the tank model (all optional):
	  MaxSpeed (studs/s), ReverseSpeed, Acceleration, TurnRate (deg/s),
	  TraverseRate (deg/s), ElevationRate (deg/s), GunMin / GunMax (deg),
	  AimTolerance (deg), TrackLinks (number per side, 0 = none)

	Usage:
	  local tank = TankController.new(model)
	  tank:SetDrive(throttle, steer)   -- -1..1 each (steer + = left); pivot turns when throttle = 0
	  tank:AimAt(worldPos)             -- turret + gun track the point at their real speeds
	  tank:MoveTo(worldPos)            -- drives there: turns toward it, then drives
	  tank:IsReadyToFire()             -- true when the gun is on target
	  tank:Destroy()
]]

local RunService = game:GetService("RunService")

local TankController = {}
TankController.__index = TankController

local WHEEL_NAMES = { RoadWheel = true, Sprocket = true, Idler = true, ReturnRoller = true, Tyre = true }

local function attr(model: Model, name: string, default: number): number
	local v = model:GetAttribute(name)
	return if typeof(v) == "number" then v else default
end

local function approach(cur: number, target: number, maxStep: number): number
	if math.abs(target - cur) <= maxStep then return target end
	return cur + math.sign(target - cur) * maxStep
end

local function wrapAngle(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

function TankController.new(model: Model)
	local self = setmetatable({}, TankController)
	self.Model = model
	self.Hull = model.PrimaryPart :: BasePart
	assert(self.Hull, "Tank model needs a PrimaryPart (Hull)")
	self.Turret = model:FindFirstChild("Turret") :: Model?
	self.Gun = self.Turret and self.Turret:FindFirstChild("Gun") :: Model?

	self.MaxSpeed = attr(model, "MaxSpeed", 12)
	self.ReverseSpeed = attr(model, "ReverseSpeed", 4)
	self.Acceleration = attr(model, "Acceleration", 6)
	self.TurnRate = math.rad(attr(model, "TurnRate", 35))
	self.TraverseRate = math.rad(attr(model, "TraverseRate", 25))
	self.ElevationRate = math.rad(attr(model, "ElevationRate", 12))
	self.GunMin = math.rad(attr(model, "GunMin", -9.5))
	self.GunMax = math.rad(attr(model, "GunMax", 20))
	self.AimTolerance = math.rad(attr(model, "AimTolerance", 1.5))

	local root = model:GetPivot()
	self.Root = root
	self.Yaw = 0 -- radians, + = left
	self.Speed = 0
	self.YawRate = 0
	self.Throttle = 0
	self.Steer = 0
	self.TurretYaw = 0
	self.GunElev = 0
	self.AimTarget = nil :: Vector3?
	self.MoveTarget = nil :: Vector3?
	self.TrackDist = { L = 0, R = 0 }

	-- ground offset: distance from pivot down to the lowest point of the tank
	local bbCF, bbSize = model:GetBoundingBox()
	self.GroundOffset = root.Position.Y - (bbCF.Position.Y - bbSize.Y / 2)
	self.RayParams = RaycastParams.new()
	self.RayParams.FilterType = Enum.RaycastFilterType.Exclude
	self.RayParams.FilterDescendantsInstances = { model }

	-- cache every part's offset in the frame it moves with
	local hullInv = root:Inverse()
	local turretPivot = self.Turret and self.Turret:GetPivot() or root
	local gunPivot: CFrame = root
	if self.Gun then
		local mantlet = self.Gun:FindFirstChild("Mantlet") :: BasePart?
		gunPivot = if mantlet then turretPivot.Rotation + mantlet.Position else self.Gun:GetPivot()
	end
	self.TurretOffset = hullInv * turretPivot          -- turret pivot in hull space
	self.GunOffset = turretPivot:Inverse() * gunPivot   -- gun pivot in turret space

	self.HullParts, self.TurretParts, self.GunParts, self.Wheels = {}, {}, {}, {}
	local trackSides = {}
	for _, p in model:GetDescendants() do
		if not p:IsA("BasePart") then continue end
		p.Anchored = true
		if self.Gun and p:IsDescendantOf(self.Gun) then
			table.insert(self.GunParts, { part = p, off = gunPivot:Inverse() * p.CFrame })
		elseif self.Turret and p:IsDescendantOf(self.Turret) then
			table.insert(self.TurretParts, { part = p, off = turretPivot:Inverse() * p.CFrame })
		else
			local off = hullInv * p.CFrame
			if WHEEL_NAMES[p.Name] then
				local r = math.max(0.05, math.min(p.Size.Y, p.Size.Z) / 2)
				table.insert(self.Wheels, { part = p, off = off, r = r, side = if off.Position.X < 0 then "L" else "R" })
			else
				table.insert(self.HullParts, { part = p, off = off })
			end
			if p.Name == "Track" then
				trackSides[if off.Position.X < 0 then "L" else "R"] = { part = p, off = off }
			end
		end
	end
	local l, r = trackSides.L, trackSides.R
	self.HalfTrack = if l and r then math.abs(r.off.Position.X - l.off.Position.X) / 2 else 1

	-- moving track links (cleats) around each track's loop
	self.Links = {}
	local perSide = attr(model, "TrackLinks", 28)
	if perSide > 0 then
		for side, t in trackSides do
			local tp = t.part :: BasePart
			local folder = Instance.new("Folder"); folder.Name = "TrackLinks_" .. side; folder.Parent = model
			local L, H = tp.Size.Z, tp.Size.Y
			local rad = H / 2
			local straight = L - 2 * rad
			local loop = 2 * straight + 2 * math.pi * rad
			for i = 0, perSide - 1 do
				local link = Instance.new("Part")
				link.Name = "Link"; link.Anchored = true; link.CanCollide = false; link.CanQuery = false; link.CanTouch = false
				link.CastShadow = false; link.Material = Enum.Material.Metal
				link.Color = tp.Color:Lerp(Color3.new(0, 0, 0), 0.35)
				link.Size = Vector3.new(tp.Size.X * 1.04, attr(model, "TrackLinkThickness", 0.06), math.min(attr(model, "TrackLinkLength", 0.16), loop / perSide * 0.55))
				link.Parent = folder
				table.insert(self.Links, { part = link, side = side, s0 = loop * i / perSide, loop = loop,
					straight = straight, rad = rad, off = t.off })
			end
		end
	end
	return self
end

-- position along a stadium-shaped loop (in the track's local Y/Z plane), s measured around it
local function loopCFrame(s: number, straight: number, rad: number): CFrame
	local half = straight / 2
	-- segment 1: bottom run, front -> back (+Z)
	if s < straight then
		return CFrame.new(0, -rad, -half + s)
	end
	s -= straight
	local arc = math.pi * rad
	if s < arc then -- rear arc, bottom -> top
		local a = s / rad
		return CFrame.new(0, -rad * math.cos(a), half + rad * math.sin(a)) * CFrame.Angles(-a, 0, 0)
	end
	s -= arc
	if s < straight then -- top run, back -> front (-Z)
		return CFrame.new(0, rad, half - s) * CFrame.Angles(math.pi, 0, 0)
	end
	s -= straight
	local a = s / rad -- front arc, top -> bottom
	return CFrame.new(0, rad * math.cos(a), -half - rad * math.sin(a)) * CFrame.Angles(math.pi - a, 0, 0)
end

function TankController:SetDrive(throttle: number, steer: number)
	self.Throttle = math.clamp(throttle, -1, 1)
	self.Steer = math.clamp(steer, -1, 1)
	self.MoveTarget = nil
end

function TankController:AimAt(pos: Vector3?)
	self.AimTarget = pos
end

function TankController:MoveTo(pos: Vector3?)
	self.MoveTarget = pos
end

function TankController:GetAimError(): number
	if not self.AimTarget then return math.huge end
	local yawWant, elevWant = self:_aimAngles(self.AimTarget)
	return math.max(math.abs(wrapAngle(yawWant - self.TurretYaw)), math.abs(elevWant - self.GunElev))
end

function TankController:IsReadyToFire(): boolean
	return self:GetAimError() <= self.AimTolerance
end

function TankController:_hullCF(): CFrame
	return CFrame.new(self.Root.Position) * CFrame.Angles(0, self.Yaw, 0) * self.Root.Rotation
end

function TankController:_aimAngles(pos: Vector3): (number, number)
	local turretWorld = self:_hullCF() * self.TurretOffset
	local local_ = turretWorld:PointToObjectSpace(pos)
	local yaw = math.atan2(-local_.X, -local_.Z)
	local gunWorld = turretWorld * CFrame.Angles(0, yaw, 0) * self.GunOffset
	local g = gunWorld:PointToObjectSpace(pos)
	local elev = math.atan2(g.Y, math.sqrt(g.X * g.X + g.Z * g.Z))
	return yaw, math.clamp(elev, self.GunMin, self.GunMax)
end

function TankController:Step(dt: number)
	-- AI helper: steer toward MoveTarget (turn in place if facing badly, then drive)
	local throttle, steer = self.Throttle, self.Steer
	if self.MoveTarget then
		local hull = self:_hullCF()
		local rel = hull:PointToObjectSpace(self.MoveTarget)
		local dist = Vector2.new(rel.X, rel.Z).Magnitude
		local heading = math.atan2(-rel.X, -rel.Z)
		if dist < 1.5 then
			throttle, steer, self.MoveTarget = 0, 0, nil
		else
			steer = math.clamp(heading / math.rad(25), -1, 1)
			throttle = if math.abs(heading) > math.rad(35) then 0 else math.clamp(dist / 8, 0.3, 1)
		end
	end

	-- hull motion (smoothed like the Blender ease in/out)
	local targetSpeed = if throttle >= 0 then throttle * self.MaxSpeed else throttle * self.ReverseSpeed
	self.Speed = approach(self.Speed, targetSpeed, self.Acceleration * dt)
	local turnScale = if math.abs(self.Speed) > 0.5 then 0.7 else 1 -- slower turns on the move
	self.YawRate = approach(self.YawRate, steer * self.TurnRate * turnScale, self.TurnRate * 3 * dt)
	self.Yaw += self.YawRate * dt
	local fwd = (CFrame.Angles(0, self.Yaw, 0) * self.Root.Rotation).LookVector
	local pos = self.Root.Position + fwd * self.Speed * dt
	-- ground follow: look down from just above the tracks, so roofs/overhangs are ignored;
	-- anything taller than MaxStep blocks the tank instead of teleporting it on top
	local maxStep = attr(self.Model, "MaxStep", 1.2)
	local curY = self.Root.Position.Y
	local hit = workspace:Raycast(Vector3.new(pos.X, curY - self.GroundOffset + maxStep, pos.Z), Vector3.new(0, -(maxStep + 8), 0), self.RayParams)
	if hit then
		pos = Vector3.new(pos.X, hit.Position.Y + self.GroundOffset, pos.Z)
	end
	local blocked = workspace:Raycast(self.Root.Position, (pos - self.Root.Position) + fwd * math.sign(self.Speed) * 2, self.RayParams)
	if blocked and blocked.Position.Y > curY - self.GroundOffset + maxStep then
		pos = self.Root.Position; self.Speed = 0
	end
	self.Root = CFrame.new(pos) * self.Root.Rotation

	-- each track moves at hull speed -/+ the turning component (same rule as the Blender animation)
	local vL = self.Speed - self.YawRate * self.HalfTrack
	local vR = self.Speed + self.YawRate * self.HalfTrack
	self.TrackDist.L += vL * dt
	self.TrackDist.R += vR * dt

	-- turret traverse + gun elevation at their real rates
	if self.AimTarget then
		local yawWant, elevWant = self:_aimAngles(self.AimTarget)
		local dy = wrapAngle(yawWant - self.TurretYaw)
		self.TurretYaw = wrapAngle(self.TurretYaw + math.clamp(dy, -self.TraverseRate * dt, self.TraverseRate * dt))
		self.GunElev = approach(self.GunElev, elevWant, self.ElevationRate * dt)
	end

	-- build every CFrame and move them all in one call
	local hullCF = self:_hullCF()
	local parts, cfs = {}, {}
	local n = 0
	for _, e in self.HullParts do n += 1; parts[n] = e.part; cfs[n] = hullCF * e.off end
	for _, w in self.Wheels do
		local a = -self.TrackDist[w.side] / w.r
		n += 1; parts[n] = w.part
		cfs[n] = hullCF * CFrame.new(w.off.Position) * CFrame.fromAxisAngle(Vector3.xAxis, a) * w.off.Rotation
	end
	local turretCF = hullCF * self.TurretOffset * CFrame.Angles(0, self.TurretYaw, 0)
	for _, e in self.TurretParts do n += 1; parts[n] = e.part; cfs[n] = turretCF * e.off end
	local gunCF = turretCF * self.GunOffset * CFrame.Angles(self.GunElev, 0, 0)
	for _, e in self.GunParts do n += 1; parts[n] = e.part; cfs[n] = gunCF * e.off end
	for _, k in self.Links do
		local s = (k.s0 + self.TrackDist[k.side]) % k.loop
		n += 1; parts[n] = k.part
		cfs[n] = hullCF * k.off * loopCFrame(s, k.straight, k.rad) * CFrame.new(0, -0.03, 0)
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

function TankController:Start()
	if self.Conn then return end
	self.Conn = RunService.Heartbeat:Connect(function(dt) self:Step(dt) end)
end

function TankController:Destroy()
	if self.Conn then self.Conn:Disconnect(); self.Conn = nil end
end

return TankController
