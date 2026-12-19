local Active = true
local Waity = 0.007

function look(target)
	local list = target:GetChildren()
	for i = 1, #list do
		
		if list[i].Name == "Square" and list[i].ClassName == "Frame"  then
			list[i].Visible = true
			list[i].Position = UDim2.new(0,math.random(-100,200),0,math.random(-100,100))
			list[i].Size = UDim2.new(0,math.random(10,30),0,math.random(10,30))			
			wait(Waity)
			list[i].Visible = false
			
		end
	end
end

look(script.Parent.Main)
look(script.Parent.Main)
look(script.Parent.Main)
look(script.Parent.Main)

