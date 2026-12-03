local H = {}
function H.aabb(list)
  local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
  for _, p in list do
    local h = p.Size / 2
    for _, c in { Vector3.new(-1,-1,-1), Vector3.new(-1,-1,1), Vector3.new(-1,1,-1), Vector3.new(-1,1,1), Vector3.new(1,-1,-1), Vector3.new(1,-1,1), Vector3.new(1,1,-1), Vector3.new(1,1,1) } do
      local w = p.CFrame:PointToWorldSpace(h * c); lo = lo:Min(w); hi = hi:Max(w) end
  end
  return (lo + hi) / 2, hi - lo, lo, hi
end
function H.parts(m) local t = {} for _, d in m:GetDescendants() do if d:IsA("BasePart") then table.insert(t, d) end end return t end
-- fwd: unit world vector of the model's front. opts: TurretAt (Vector3 offset from centre, horizontal), Radius, MinY (fraction of height above bottom), Barrel (part) or auto
function H.classify(m, fwd, o)
  local ps = H.parts(m)
  local c, s, lo, hi = H.aabb(ps)
  local barrel = o.Barrel
  if not barrel then
    local best
    for _, p in ps do
      local sz = { p.Size.X, p.Size.Y, p.Size.Z }; table.sort(sz)
      local along = (p.Position - c):Dot(fwd)
      if sz[1] > sz[2] * 0.55 and sz[2] < (o.Thin or 0.9) and sz[3] > (o.MinLen or 2.5) and along > 0 and (p.Position.Y - lo.Y) > s.Y * 0.3 then
        local sc = sz[3] + along
        if not best or sc > best[2] then best = { p, sc } end
      end
    end
    barrel = best and best[1]
  end
  local tc = c + (o.TurretAt or Vector3.zero)
  local turret, gun = {}, {}
  local ylim = lo.Y + s.Y * (o.MinY or 0.5)
  for _, p in ps do
    local d = p.Position - tc
    local hz = Vector3.new(d.X, 0, d.Z).Magnitude
    if p ~= barrel and p.Position.Y > ylim and hz < (o.Radius or 3) and p.Size.Magnitude < (o.MaxSize or 1e9) then table.insert(turret, p) end
  end
  if barrel then
    local bax = barrel.CFrame
    for _, p in ps do
      local d = p.Position - barrel.Position
      local lat = d - fwd * d:Dot(fwd)
      if p ~= barrel and math.abs(lat.Magnitude) < (o.GunLat or 0.35) and d:Dot(fwd) > -(o.GunBack or 1) then table.insert(gun, p) end
    end
  end
  return { Barrel = barrel, Turret = turret, Gun = gun, Centre = c, Size = s, Lo = lo }
end
function H.base(list)
  local b
  for _, p in list do if not b or p.Size.Magnitude > b.Size.Magnitude then b = p end end
  return b
end
return H
