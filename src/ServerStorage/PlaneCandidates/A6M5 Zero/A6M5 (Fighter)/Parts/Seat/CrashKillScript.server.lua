
function onTouched(hit)
	local humanoid = hit.Parent:findFirstChild("Humanoid")
		if (humanoid ~= nil) then
		humanoid.Health = humanoid.Health - 0
		end

end


script.Parent.Touched:connect(onTouched)
