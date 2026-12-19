local sound = script.Parent:findFirstChild("Sound")
	if sound == nil then
		sound = Instance.new("Sound")
		sound.Name = "Sound"
		sound.SoundId = "http://www.roblox.com/asset/?id=142317661"
		sound.Volume = 1
		sound.Parent = script.Parent.Parent.Parent.Parent
	end
	sound:play()
