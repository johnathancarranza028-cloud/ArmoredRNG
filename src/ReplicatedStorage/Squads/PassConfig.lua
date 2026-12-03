--[[
	PassConfig — game passes.
	  LuckBoostPassId  Luck Boost: Rare and every rarity above it weigh double in every crate roll (TankCatalog.Chance).
	                   (This is the pass that used to be "Skip Crate Cutscenes" - same ID, so its buyers keep it.)
	  AutoSkipPassId   owners never see the opening at all: the crate opens straight to the result. It's also the only
	                   way to skip an opening by hand (click / tap / Space / controller A) - nobody else can.
Create the pass on the Roblox Creator Dashboard (the experience > Monetization > Passes) and put its ID here.
]]
return {
	LuckBoostPassId = 2093117653,
	LuckBoostName = "Luck Boost",
	AutoSkipPassId = 2094479422,
	AutoSkipName = "Auto Skip Crates",
	-- starter packs: one time per account, 1,500 Supplies + a free tank from that nation's first front.
	-- Attr is the player attribute PassServer sets when the pass is owned.
	StarterSupplies = 1500,
	Starters = {
		{ Key = "USSR",    PassId = 2093903530, Name = "Soviet Starter Pack", Tank = "T34_1940", Front = "Leningrad", Attr = "OwnsStarter_USSR" },
		{ Key = "Germany", PassId = 2093915456, Name = "German Starter Pack", Tank = "PzIVC",    Front = "Paris",     Attr = "OwnsStarter_Germany" },
		{ Key = "US",      PassId = 2093129661, Name = "US Starter Pack",     Tank = "M4A2",     Front = "Tunisia",   Attr = "OwnsStarter_US" },
	},
	-- bundle: all three starter tanks + its own Supplies, one pass
	StarterBundlePassId = 2094479450,
	BundleSupplies = 6500,
	BundlePrice = 149,
	-- WAR BONDS: the premium currency. Spent on Elite crates (only Epic and rarer vehicles - TankCatalog.EliteOdds).
	-- Bought with Robux (the packs below are Developer Products: create each one on the Creator Dashboard - the
	-- experience > Monetization > Developer Products - and put its ID here; a pack with Id 0 shows as "soon"),
	-- and earned free: day 7 of the login streak, every weekly mission, every rebirth.
	Bonds = {
		Name = "War Bonds",
		ElitePrice = 100,
		LoginDay7 = 10,
		Weekly = 5,
		Rebirth = 10,
		Packs = {
			{ Id = 0, Bonds = 100,  Price = 99 },
			{ Id = 0, Bonds = 550,  Price = 449, Tag = "+10% EXTRA" },
			{ Id = 0, Bonds = 1200, Price = 899, Tag = "+20% EXTRA" },
		},
	},
}
