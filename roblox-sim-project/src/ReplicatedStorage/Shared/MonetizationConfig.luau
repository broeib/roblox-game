-- ============================================================================
-- Creator Hub IDs (created 2026-12-17). Prices here are display-only; the real
-- price is whatever is set in Creator Hub > Monetization. An Id of 0 means the
-- item shows "Coming soon" and can't be bought.
-- ============================================================================
local MonetizationConfig = {}

-- GAME PASSES (one-time, permanent)
MonetizationConfig.Passes = {
	Cash2x = { Id = 2127344541, Name = "2x Cash", Description = "Double every sell, forever.", PriceRobux = 199, Offered = true },
	-- Left the shop. Ownership still applies for anyone who already bought it.
	AutoCollect = { Id = 2128094367, Name = "Auto-Collect", Description = "Pearls fly to you from anywhere.", PriceRobux = 149, Offered = false },
	PlotSlots = { Id = 2123723803, Name = "+3 Plot Slots", Description = "Keep 15 frogs on your plot instead of 12, forever.", PriceRobux = 299, Offered = false },
	Hatch8x = { Id = 2129014440, Name = "8x Hatch", Description = "Hatch up to 8 eggs at once, forever.", PriceRobux = 249, Offered = true },
}
MonetizationConfig.PlotSlotsBonus = 3

-- DEVELOPER PRODUCTS (repeatable)
MonetizationConfig.Products = {
	-- Not offered. A receipt for a copy already bought still grants the product.
	CoinPack = { Id = 3747023893, Name = "Coin Pack", Description = "15 minutes of coins, instantly.", PriceRobux = 49, PaidRandomRelated = true, Offered = false },
	LuckBoost = { Id = 3747023909, Name = "Luck Boost", Description = "2x rare & mutation odds for 15 minutes.", PriceRobux = 79, PaidRandomRelated = true, Offered = false },
	SuperLuck = { Id = 3747023917, Name = "Super Luck", Description = "4x rare & mutation odds for 15 minutes.", PriceRobux = 99, PaidRandomRelated = true, Offered = false },
	MegaCoinPack = { Id = 3747203929, Name = "Mega Coin Pack", Description = "90 minutes of coins, instantly.", PriceRobux = 199, PaidRandomRelated = true, Offered = false },
}

-- Place version 40 sold this (luck + a Rare Egg + coins). It is not offered: a Robux product
-- may not grant a hatch or change odds, and the coins alone are already the Coin Pack.
-- A receipt for a copy already bought grants the coins only.
MonetizationConfig.RetiredStarterPackId = 3747203918

-- SKIN SHOP (each skin is a developer product, ownership saved per player)
MonetizationConfig.Skins = {
	{ Key = "Cyber", Id = 3747023942, PriceRobux = 49, Color = Color3.fromRGB(0, 240, 255), Image = "rbxassetid://111736547367342" },
	{ Key = "Galaxy", Id = 3747023952, PriceRobux = 49, Color = Color3.fromRGB(150, 90, 255), Image = "rbxassetid://121874269196720" },
	{ Key = "Lava", Id = 3747023958, PriceRobux = 49, Color = Color3.fromRGB(255, 100, 20), Image = "rbxassetid://139233881109527" },
	{ Key = "Diamond", Id = 3747023973, PriceRobux = 49, Color = Color3.fromRGB(190, 240, 255), Image = "rbxassetid://110932163611453" },
	{ Key = "Shadow", Id = 3747023985, PriceRobux = 49, Color = Color3.fromRGB(60, 40, 80), Image = "rbxassetid://133209444784241" },
}

MonetizationConfig.CoinPackBase = 2500 -- floor, x rebirth multiplier
MonetizationConfig.CoinPackSeconds = 15 * 60 -- grants this many seconds of current income
MonetizationConfig.MegaCoinPackSeconds = 90 * 60
MonetizationConfig.LuckBoostSeconds = 15 * 60
MonetizationConfig.SuperLuckSeconds = 15 * 60

function MonetizationConfig.SkinByKey(key: string)
	for _, s in MonetizationConfig.Skins do
		if s.Key == key then
			return s
		end
	end
	return nil
end

return MonetizationConfig
