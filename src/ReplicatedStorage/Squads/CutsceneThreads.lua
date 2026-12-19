--[[
	CutsceneThreads - the film kit's register of what a Legendary film leaves running: its threads (task.spawn /
	task.delay / task.defer) and its tweens. LegendaryCutscenes opens a register when a film starts (CS.Play) and
	S.close closes it, cancelling every tween and thread the film still has going. So a skipped film stops at
	once: no scene thread parked for ever in S.wait, no delayed call building on a set that's gone, no Lighting or
	FOV tween still writing the film's values after the area's have been put back (Bug Audit, 9 Dec 2026).
	Film code (LegendaryCutscenes, CutsceneKit and every Cutscene* film) calls SCN.spawn / SCN.delay / SCN.defer /
	SCN.tween instead of task.* and TweenService:Create(...):Play(). Outside a film they are just those calls.
]]
local TweenService = game:GetService("TweenService")
local R = {}
local reg   -- the open register while a film plays: { threads = {...}, tweens = {...} }

function R.open()
	reg = { threads = {}, tweens = {} }
	return reg
end
local function keep(th)
	if reg and type(th) == "thread" then
		local t = reg.threads
		t[#t + 1] = th
		-- (a long film spawns hundreds of short-lived threads: drop the finished ones now and then)
		if #t > 400 then
			local live = {}
			for _, x in t do if coroutine.status(x) ~= "dead" then live[#live + 1] = x end end
			reg.threads = live
		end
	end
	return th
end
function R.spawn(f, ...) return keep(task.spawn(f, ...)) end
function R.delay(t, f, ...) return keep(task.delay(t, f, ...)) end
function R.defer(f, ...) return keep(task.defer(f, ...)) end
-- TweenService:Create(inst, info, props):Play(), kept on the register; returns the tween
function R.tween(inst, info, props)
	local tw = TweenService:Create(inst, info, props)
	if reg then local t = reg.tweens; t[#t + 1] = tw end
	tw:Play()
	return tw
end
-- how many of the open register's threads are still alive (for tests)
function R.live()
	if not reg then return 0 end
	local n = 0
	for _, x in reg.threads do if coroutine.status(x) ~= "dead" then n += 1 end end
	return n
end
-- cancel everything the film left running; returns (threads cancelled, tweens cancelled)
function R.close()
	local r = reg
	reg = nil
	if not r then return 0, 0 end
	local tn = 0
	for _, tw in r.tweens do
		if tw.PlaybackState == Enum.PlaybackState.Playing or tw.PlaybackState == Enum.PlaybackState.Delayed then tn += 1 end
		pcall(function() tw:Cancel() end)
	end
	local me, n = coroutine.running(), 0
	for _, th in r.threads do
		if th ~= me and coroutine.status(th) ~= "dead" then
			if pcall(task.cancel, th) then n += 1 end
		end
	end
	return n, tn
end
return R
