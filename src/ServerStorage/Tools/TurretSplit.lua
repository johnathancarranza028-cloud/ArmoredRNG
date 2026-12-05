local H=require(game.ServerStorage.Tools.AdaptHelper)
return function(m, opt)
 opt=opt or {}
 local ps=H.parts(m)
 local c,s,lo,hi=H.aabb(ps)
 local L=math.max(s.X,s.Z)
 local barrel,bl
 for i,p in ps do local sz={p.Size.X,p.Size.Y,p.Size.Z} table.sort(sz) if sz[3]>0.2*L and sz[2]<0.08*L and p.Position.Y>lo.Y+0.4*s.Y and (not bl or sz[3]>bl) then barrel,bl=p,sz[3] end end
 if opt.BarrelIdx then barrel=ps[opt.BarrelIdx] bl=math.max(barrel.Size.X,barrel.Size.Y,barrel.Size.Z) end
 local d=barrel.Position-c
 local fwd = math.abs(d.X)>math.abs(d.Z) and Vector3.new(math.sign(d.X),0,0) or Vector3.new(0,0,math.sign(d.Z))
 local by=barrel.Position.Y
 local bt=math.min(barrel.Size.X,barrel.Size.Y,barrel.Size.Z)
 -- shells straddle the barrel height
 local x0,x1,z0,z1,yb=math.huge,-math.huge,math.huge,-math.huge,math.huge
 local nsh=0
 for _,p in ps do if p~=barrel then local pc,pe,plo,phi=H.aabb({p})
  if plo.Y<by and phi.Y>by and math.max(pe.X,pe.Z)<(opt.MaxShell or 0.45)*L and math.min(pe.X,pe.Z)>0.12*L and pe.Y>bt*1.5 then
   local along=(pc-barrel.Position):Dot(fwd)
   if along < 0 then nsh+=1 x0=math.min(x0,plo.X) x1=math.max(x1,phi.X) z0=math.min(z0,plo.Z) z1=math.max(z1,phi.Z) yb=math.min(yb,plo.Y) end
  end end end
 if nsh==0 then return nil end
 local pad=opt.Pad or 0.03*L
 local tur,gun={}, {}
 for _,p in ps do
  local pc,pe=H.aabb({p})
  local dd=pc-barrel.Position
  local lat=(dd-fwd*dd:Dot(fwd)).Magnitude
  if p==barrel or (lat<math.max(bt*(opt.GunLatMul or 1.6),0.02*L) and dd:Dot(fwd)>-(bl/2)-0.05*L) then table.insert(gun,p)
  elseif pc.X>x0-pad and pc.X<x1+pad and pc.Z>z0-pad and pc.Z<z1+pad and pc.Y>yb+(opt.YOff or 0.02*s.Y) and math.max(pe.X,pe.Z)<(x1-x0+z1-z0) then table.insert(tur,p) end
 end
 local tb,tv for _,p in tur do local v=p.Size.X*p.Size.Y*p.Size.Z if not tv or v>tv then tb,tv=p,v end end
 local fw = fwd.Z<0 and "-Z" or (fwd.Z>0 and "+Z" or (fwd.X<0 and "-X" or "+X"))
 return {Barrel=barrel,Gun=gun,Turret=tur,TB=tb,Fwd=fw,Ring=Vector3.new((x0+x1)/2,yb,(z0+z1)/2),Shells=nsh}
end