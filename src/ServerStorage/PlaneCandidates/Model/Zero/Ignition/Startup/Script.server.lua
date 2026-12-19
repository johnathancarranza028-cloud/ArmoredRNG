prop = script.Parent.Parent.Parent.PlanekitV2.Plane.Bodykit.ROTOR2

function onClicked()
prop.TopSurfaceInput = "Constant"
prop.START:Play()
for i = 0, 2, .005 do
	prop.TopParamA = i
	prop.TopParamB = i
	wait(0.01)
end
end

script.Parent.ClickDetector.MouseClick:connect(onClicked)