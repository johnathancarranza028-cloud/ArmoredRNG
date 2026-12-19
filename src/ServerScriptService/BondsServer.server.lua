--[[
	BondsServer - War Bonds packs bought with Robux (Developer Products: PassConfig.Bonds.Packs).
	The game's ONE MarketplaceService.ProcessReceipt: a purchase is only confirmed to Roblox once the Bonds are
	on the profile and the profile is saved; until then Roblox keeps re-sending it (Profiles.GiveBonds pays each
	receipt once, so a re-send never pays twice).
	A profile that isn't saving (its load failed, or another server took it over) gets nothing: the purchase stays
	pending and Roblox delivers it on a later visit (Dec 2026, Game Review S2).
	Players whose region restricts paid random items (PaidRandomRestricted) can't buy packs: Bonds only open
	Elite crates.
	Client remote Squads.BuyBonds (RemoteEvent): FireServer(packIndex) -> the purchase prompt.
]]
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local PC = require(SQ:WaitForChild("PassConfig"))
local Profiles = require(game.ServerStorage:WaitForChild("Profiles"))
local BONDS = PC.Bonds or { Packs = {} }

local BY_ID = {}
for _, p in BONDS.Packs or {} do if (p.Id or 0) > 0 then BY_ID[p.Id] = p end end

local buy = SQ:FindFirstChild("BuyBonds") or Instance.new("RemoteEvent")
buy.Name = "BuyBonds"; buy.Parent = SQ
buy.OnServerEvent:Connect(function(player, k)
	local p = typeof(k) == "number" and (BONDS.Packs or {})[k]
	if not p or (p.Id or 0) <= 0 then return end
	if player:GetAttribute("PaidRandomRestricted") ~= false then return end
	pcall(function() MarketplaceService:PromptProductPurchase(player, p.Id) end)
end)

local heldNote = {}
local function processReceipt(info, testPack)
	local pack = BY_ID[info.ProductId] or testPack
	if not pack then
		warn("[BondsServer] receipt for an unknown product " .. tostring(info.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
	-- (the profile may still be loading just after joining)
	local t0 = os.clock()
	while player.Parent and not Profiles.Data[player] and os.clock() - t0 < 30 do task.wait(1) end
	if not Profiles.Data[player] then return Enum.ProductPurchaseDecision.NotProcessedYet end
	-- (never pay into a throwaway profile: it would be lost, and the receipt counted as granted)
	if not Profiles.IsSaving(player) then
		warn("[BondsServer] purchase " .. tostring(info.PurchaseId) .. " held: the profile of " .. info.PlayerId .. " is not saving")
		if not heldNote[player] then
			heldNote[player] = true
			Profiles.Notice(player, "Purchase on hold - it arrives when you rejoin")
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not Profiles.GiveBonds(player, pack.Bonds, "purchase", info.PurchaseId) then return Enum.ProductPurchaseDecision.NotProcessedYet end
	if not Profiles.SaveNow(player) then return Enum.ProductPurchaseDecision.NotProcessedYet end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
MarketplaceService.ProcessReceipt = processReceipt
Players.PlayerRemoving:Connect(function(p) heldNote[p] = nil end)
-- Studio tests: ServerStorage.BondsDebug:Invoke({ PlayerId, PurchaseId }, packIndex) runs the receipt handler
-- with that pack (the real packs have no product ids yet) and returns the decision's name
if game:GetService("RunService"):IsStudio() then
	local dbg = game.ServerStorage:FindFirstChild("BondsDebug") or Instance.new("BindableFunction")
	dbg.Name = "BondsDebug"; dbg.Parent = game.ServerStorage
	dbg.OnInvoke = function(info, k)
		return processReceipt(info, (BONDS.Packs or {})[k or 1]).Name
	end
end
