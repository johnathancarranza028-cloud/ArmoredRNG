while true do
wait()
if script.Parent.Velocity.Magnitude > 270 then
script.Parent.Trail.Enabled = true
end

if script.Parent.Velocity.Magnitude < 270 then
script.Parent.Trail.Enabled = false
end
end