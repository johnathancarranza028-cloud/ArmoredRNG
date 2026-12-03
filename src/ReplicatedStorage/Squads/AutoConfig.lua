--[[
	AutoConfig — who gets AUTO mode (the platoon commands itself: takes the next points, rushes to points
	being contested or lost).
	  GroupId     a Roblox group: members get Auto for free (0 = not used)
	  GamePassId  a game pass that unlocks Auto (0 = not used)
	If BOTH are 0, Auto is open to everyone (handy for testing; set one before release).
	Either one is enough: in the group OR owns the pass.
]]
return {
	GroupId = 13032098,
	GamePassId = 0,
	GroupName = "seal shenanigans",     -- shown in the "join the group to unlock" message
}
