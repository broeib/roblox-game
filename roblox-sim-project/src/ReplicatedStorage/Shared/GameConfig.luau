--!strict
-- Single source of truth for Mochi Frogs tuning (pacing tuned by simulation).
-- Units are stored as numeric codes.
-- Families 1-9: mutation * 100 + eggIndex * 10 + tier
-- (e.g. 11 = Common Frog, 25 = Legendary Golden, 125 = Shiny Legendary Golden).
-- Families 10+: 1000 * block + mutation * 100 + localIndex * 10 + tier.
-- Old saves stay on the first scheme. A code under 10 is a legacy plain tier.
local GameConfig = {}

GameConfig.GameName = "Mochi Frogs"

-- Economy
GameConfig.StartingCoins = 25
GameConfig.DropInterval = 2 -- seconds between pearl drops per frog
GameConfig.PlotUnitCap = 12
GameConfig.MaxPearlsPerPlot = 60
GameConfig.CollectRadius = 6
GameConfig.SellRadius = 8

-- Rebirth
-- Rebirth cost per run. The first ten entries are the opening through Rainbow.
-- Each new family is about 2.2x income (ValueMult doubles, and the sell ring steps up).
-- Through Rebirth 10, the cost paid once a family is open jumps by that much, then 1.35x per run,
-- so a chapter stays a chapter after the plot switches eggs.
-- Rebirth 5 onward is 2.5x the original curve (2026-12-18): with Index bonuses and Runaway Pearls a
-- perfect player reached R15 in ~4h.
-- Rebirth 11 onward was refit on 2026-12-19 with tools/progression-sim/sim3.py, which models every
-- income source (Index, Sanctuary + luck, Landmarks, Runaway Pearls, the Lucky Charm upgrade). Runs rise
-- from ~40 to ~85 min for a typical player (35% of Runaway Pearls caught): R15 ~9h, R20 ~13h, R25 ~19.5h,
-- R30 ~27.5h.
GameConfig.RebirthCosts = {
	1e3, 85e3, 2e6, 220e6, 1.375e9, 4.5e9, 16.25e9, 25e9, 37.5e9, 50e9,
	200e9, 225e9, 325e9, 550e9, 1e12, 1.75e12, 2.75e12, 4.5e12, 15e12, 20e12,
	35e12, 67.5e12,
	-- Honey Hollow opens at Rebirth 22 (~2.2x income). These four runs use that egg.
	100e12, 125e12, 275e12, 400e12,
	-- Mist Atoll opens at Rebirth 26, another ~2.2x. The last of these buys Rebirth 30.
	775e12, 1e15, 1.5e15, 2e15,
	-- Starfruit Grove opens at Rebirth 30. This is the first run on that egg.
	3.5e15,
}
GameConfig.RebirthCostTail = 1.2 -- growth per rebirth after the table ends (runs keep growing ~10% each)
GameConfig.RebirthBaseCost = GameConfig.RebirthCosts[1]
GameConfig.RebirthMultiplierStep = 0.6

-- Rebirth milestone unlocks. One Sanctuary slot on each gate below.
GameConfig.RebirthMilestones = {
	[1] = "Sanctuary Slot #1 + Golden Egg",
	[2] = "3x Multi-Hatch + Lily Marsh Gate",
	[3] = "Auto-Hatch + Cosmic Egg",
	[4] = "Sanctuary Slot #2 + Moonlit Lagoon Gate",
	[5] = "+15% Permanent Mutation Luck",
	[6] = "Rainbow Egg",
	[8] = "Sanctuary Slot #3",
	[10] = "+1 Plot Pad + Petal Grove + Sanctuary Slot #4 + Lucky Charm",
	[14] = "Coral Shelf + Sanctuary Slot #5",
	[18] = "Aurora Reach + Sanctuary Slot #6",
	[22] = "Honey Hollow + Sanctuary Slot #7",
	[26] = "Mist Atoll + Sanctuary Slot #8",
	[30] = "Starfruit Grove + Sanctuary Slot #9",
}

-- Rebirth Road: rewards that are new on the road (Landmarks and Runaway Pearl / Merge Chain unlocks).
-- They are listed beside RebirthMilestones so the empty Rebirths through Starfruit Grove give something.
GameConfig.RoadRewards = {
	[5] = "Landmark: Lily Fountain",
	[7] = "Runaway Pearls last 2s longer",
	[9] = "Runaway Pearls appear more often",
	[10] = "Landmark: Lantern Pond",
	[11] = "Caught Runaway Pearls burst into a Pearl shower",
	[12] = "Merge Chain",
	[13] = "Golden Runaway Pearls (rare, 5x)",
	[15] = "Landmark: Giant Mochi Frog",
	[16] = "+25% Runaway Pearl value",
	[17] = "Golden Runaway Pearls twice as often",
	[19] = "Runaway Pearls last 1s longer",
	[20] = "Landmark: Aurora Canopy",
	[21] = "Merge Chain lasts 30s",
	[23] = "Giant Mochi Frog spits 5 Runaway Pearls",
	[24] = "Merge Chain reaches 7 steps",
	[25] = "Landmark: Honeycomb",
	[27] = "Runaway Pearls last 2s longer",
	[28] = "Giant Mochi Frog spits every 2 minutes",
	[29] = "Merge Chain is easier to keep going",
}

-- Every reward a Rebirth unlocks, in display order. Empty when that Rebirth adds nothing.
function GameConfig.RoadEntries(rebirth: number): { string }
	local list = {}
	local road = GameConfig.RoadRewards[rebirth]
	if road then
		table.insert(list, road)
	end
	local base = GameConfig.RebirthMilestones[rebirth]
	if base then
		table.insert(list, base)
	end
	return list
end

-- Landmarks: big structures on the Plot. Pos is plot-local (entrance is -Z). Each does one small thing.
export type Landmark = { Id: string, Name: string, Rebirth: number, Pos: Vector3, Effect: string }
GameConfig.Landmarks = {
	{ Id = "Fountain", Name = "Lily Fountain", Rebirth = 5, Pos = Vector3.new(-16.5, 0, 18), Effect = "+10% Pearl value" },
	{ Id = "Lanterns", Name = "Lantern Pond", Rebirth = 10, Pos = Vector3.new(16.5, 0, 18), Effect = "Frogs drop Pearls 10% faster" },
	{ Id = "Statue", Name = "Giant Mochi Frog", Rebirth = 15, Pos = Vector3.new(0, 0, 18.5), Effect = "Spits 3 Runaway Pearls every 3 minutes" },
	{ Id = "Canopy", Name = "Aurora Canopy", Rebirth = 20, Pos = Vector3.new(18, 0, 2), Effect = "Runaway Pearls appear 25% more often" },
	{ Id = "Honeycomb", Name = "Honeycomb", Rebirth = 25, Pos = Vector3.new(-18, 0, 2), Effect = "Runaway Pearls are worth 25% more" },
} :: { Landmark }

function GameConfig.LandmarkOwned(id: string, rebirths: number): boolean
	for _, l in GameConfig.Landmarks do
		if l.Id == id then
			return rebirths >= l.Rebirth
		end
	end
	return false
end

-- Runaway Pearls (ADR 0011): only while the player is in the game, never auto-collected.
GameConfig.RunawayPearl = {
	IntervalMin = 45,
	IntervalMax = 60,
	Life = 6,
	IncomeSeconds = 45, -- worth this many seconds of the plot's Pearl output
	StatueIncomeSeconds = 15, -- Giant Mochi Frog pearls come in bursts, so each is worth a third
	CatchRadius = 4, -- fixed; the Collect Range upgrade does not widen it
	HopTime = 0.5,
	HopDistance = 3.2,
	GoldenChance = 1 / 8,
	GoldenMult = 5,
	ShowerPearls = 6,
	StatueInterval = 180,
	StatueBurst = 3,
}

-- The Runaway Pearl rules at a Rebirth count (Rebirth Road unlocks applied).
function GameConfig.RunawayStats(rebirths: number): any
	local c = GameConfig.RunawayPearl
	local freq = 1
	if rebirths >= 9 then
		freq *= 1.33
	end
	if GameConfig.LandmarkOwned("Canopy", rebirths) then
		freq *= 1.25
	end
	local golden = 0
	if rebirths >= 13 then
		golden = c.GoldenChance * (if rebirths >= 17 then 2 else 1)
	end
	local valueMult = if rebirths >= 16 then 1.25 else 1
	if GameConfig.LandmarkOwned("Honeycomb", rebirths) then
		valueMult *= 1.25
	end
	return {
		IntervalMin = c.IntervalMin / freq,
		IntervalMax = c.IntervalMax / freq,
		Life = c.Life + (if rebirths >= 7 then 2 else 0) + (if rebirths >= 19 then 1 else 0) + (if rebirths >= 27 then 2 else 0),
		ValueMult = valueMult,
		Shower = rebirths >= 11,
		GoldenChance = golden,
		StatueBurst = if rebirths >= 23 then 5 else c.StatueBurst,
		StatueInterval = if rebirths >= 28 then 120 else c.StatueInterval,
	}
end

-- Merge Chain numbers after the Rebirth 21–29 road upgrades.
function GameConfig.MergeChainStats(rebirths: number): any
	local c = GameConfig.MergeChain
	return {
		Rebirth = c.Rebirth,
		Window = if rebirths >= 29 then 12 else c.Window,
		StepBonus = c.StepBonus,
		MaxSteps = if rebirths >= 24 then 7 else c.MaxSteps,
		Hold = if rebirths >= 21 then 30 else c.Hold,
	}
end

-- Merge Chain (unlocks at Rebirth 12)
GameConfig.MergeChain = {
	Rebirth = 12,
	Window = 8, -- seconds between Merges to keep the chain going
	StepBonus = 0.10,
	MaxSteps = 5,
	Hold = 20, -- seconds the bonus lasts after the last Merge
}

-- One Sanctuary pedestal per gate. Order is the unlock, not a formula.
local SANCTUARY_GATES = { 1, 4, 8, 10, 14, 18, 22, 26, 30 }

function GameConfig.SanctuarySlots(rebirths: number): number
	local n = 0
	for _, gate in SANCTUARY_GATES do
		if rebirths >= gate then
			n += 1
		end
	end
	return n
end

function GameConfig.MaxHatchCount(rebirths: number, ownsHatch8x: boolean?): number
	if ownsHatch8x then
		return 8
	elseif rebirths >= 2 then
		return 3
	end
	return 1
end

function GameConfig.AutoHatchUnlocked(rebirths: number): boolean
	return rebirths >= 3
end

function GameConfig.RebirthPlotBonus(rebirths: number): number
	return if rebirths >= 10 then 1 else 0
end

function GameConfig.RebirthMutationLuck(rebirths: number): number
	return if rebirths >= 5 then 0.15 else 0
end

-- Rarity tiers
export type Rarity = { Name: string, PearlValue: number, Color: Color3, Scale: number }
GameConfig.Rarities = {
	{ Name = "Common", PearlValue = 3, Color = Color3.fromRGB(205, 205, 205), Scale = 1.0 },
	{ Name = "Uncommon", PearlValue = 7, Color = Color3.fromRGB(110, 220, 110), Scale = 1.1 },
	{ Name = "Rare", PearlValue = 16, Color = Color3.fromRGB(80, 160, 255), Scale = 1.2 },
	{ Name = "Epic", PearlValue = 40, Color = Color3.fromRGB(190, 100, 255), Scale = 1.35 },
	{ Name = "Legendary", PearlValue = 100, Color = Color3.fromRGB(255, 200, 40), Scale = 1.5 },
	{ Name = "Secret", PearlValue = 450, Color = Color3.fromRGB(255, 70, 140), Scale = 1.7 },
} :: { Rarity }
GameConfig.SecretTier = 6
GameConfig.MaxMergeTier = 5 -- 3x tier N -> 1x tier N+1 (same egg) for N < 5. Secret is hatch-only.
GameConfig.MergeCount = 3

-- Eggs (odds per tier, must sum to 100)
export type Egg = {
	Id: string, Name: string, Prefix: string, BasePrice: number, Growth: number,
	RequiredRebirths: number, ValueMult: number, Odds: { number }, Color: Color3, Pedestal: string,
	Area: string?, -- nil = hub egg; otherwise sold only once that area is unlocked
}
GameConfig.Eggs = {
	{ Id = "Frog", Name = "Frog Egg", Prefix = "", BasePrice = 50, Growth = 1.2, RequiredRebirths = 0, ValueMult = 1,
		Odds = { 60, 25, 10, 4, 0.9, 0.1 }, Color = Color3.fromRGB(255, 250, 235), Pedestal = "EggPedestal" },
	{ Id = "Golden", Name = "Golden Egg", Prefix = "Golden ", BasePrice = 1500, Growth = 1.2, RequiredRebirths = 1, ValueMult = 4,
		Odds = { 0, 55, 30, 11, 3.6, 0.4 }, Color = Color3.fromRGB(255, 205, 60), Pedestal = "GoldenEggPedestal" },
	{ Id = "Cosmic", Name = "Cosmic Egg", Prefix = "Cosmic ", BasePrice = 40000, Growth = 1.2, RequiredRebirths = 3, ValueMult = 15,
		Odds = { 0, 0, 55, 32, 12, 1 }, Color = Color3.fromRGB(120, 90, 255), Pedestal = "CosmicEggPedestal" },
	-- late-game chase egg: long-term goal after the Cosmic Egg
	{ Id = "Rainbow", Name = "Rainbow Egg", Prefix = "Rainbow ", BasePrice = 800000, Growth = 1.2, RequiredRebirths = 6, ValueMult = 60,
		Odds = { 0, 0, 0, 60, 36, 4 }, Color = Color3.fromRGB(120, 235, 215), Pedestal = "RainbowEggPedestal" },
	-- area eggs (appended so existing unit codes never change)
	{ Id = "Marsh", Name = "Marsh Egg", Prefix = "Marsh ", BasePrice = 6000, Growth = 1.2, RequiredRebirths = 2, ValueMult = 8,
		Odds = { 0, 40, 35, 18, 6.2, 0.8 }, Color = Color3.fromRGB(130, 205, 110), Pedestal = "MarshEggPedestal", Area = "Marsh" },
	{ Id = "Moon", Name = "Moon Egg", Prefix = "Moon ", BasePrice = 150000, Growth = 1.2, RequiredRebirths = 4, ValueMult = 30,
		Odds = { 0, 0, 45, 38, 15, 2 }, Color = Color3.fromRGB(150, 165, 255), Pedestal = "MoonEggPedestal", Area = "Lagoon" },
	-- second act, appended so existing unit codes never change. Epic floor, Secret stays 4%.
	{ Id = "Petal", Name = "Petal Egg", Prefix = "Petal ", BasePrice = 50000000, Growth = 1.2, RequiredRebirths = 10, ValueMult = 120,
		Odds = { 0, 0, 0, 55, 41, 4 }, Color = Color3.fromRGB(255, 170, 200), Pedestal = "PetalEggPedestal", Area = "Petal" },
	{ Id = "Coral", Name = "Coral Egg", Prefix = "Coral ", BasePrice = 400000000, Growth = 1.2, RequiredRebirths = 14, ValueMult = 240,
		Odds = { 0, 0, 0, 50, 46, 4 }, Color = Color3.fromRGB(255, 120, 110), Pedestal = "CoralEggPedestal", Area = "Coral" },
	{ Id = "Aurora", Name = "Aurora Egg", Prefix = "Aurora ", BasePrice = 2500000000, Growth = 1.2, RequiredRebirths = 18, ValueMult = 480,
		Odds = { 0, 0, 0, 45, 51, 4 }, Color = Color3.fromRGB(150, 230, 255), Pedestal = "AuroraEggPedestal", Area = "Aurora" },
	-- third act, appended so families 1-9 keep their codes. Epic floor, Secret stays 4%.
	{ Id = "Honey", Name = "Honey Egg", Prefix = "Honey ", BasePrice = 25000000000, Growth = 1.2, RequiredRebirths = 22, ValueMult = 960,
		Odds = { 0, 0, 0, 40, 56, 4 }, Color = Color3.fromRGB(255, 186, 70), Pedestal = "HoneyEggPedestal", Area = "Honey" },
	{ Id = "Mist", Name = "Mist Egg", Prefix = "Mist ", BasePrice = 170000000000, Growth = 1.2, RequiredRebirths = 26, ValueMult = 1920,
		Odds = { 0, 0, 0, 35, 61, 4 }, Color = Color3.fromRGB(210, 205, 235), Pedestal = "MistEggPedestal", Area = "Mist" },
	{ Id = "Star", Name = "Starfruit Egg", Prefix = "Star ", BasePrice = 1250000000000, Growth = 1.2, RequiredRebirths = 30, ValueMult = 3840,
		Odds = { 0, 0, 0, 30, 66, 4 }, Color = Color3.fromRGB(190, 220, 80), Pedestal = "StarEggPedestal", Area = "Star" },
} :: { Egg }

-- Pond areas: islands across a bridge, opened with a one-time coin unlock at the gate (kept through rebirth).
GameConfig.Areas = {
	{ Id = "Marsh", Name = "Lily Marsh", RequiredRebirths = 2, UnlockCost = 750000, Center = Vector3.new(265, 4, 0), Radius = 62,
		SellBonus = 1.15, SellPos = Vector3.new(265, 4, -22),
		Color = Color3.fromRGB(130, 215, 110), Tagline = "Misty reeds and lotus ponds (+15% Sell)", Travel = "MARSH" },
	{ Id = "Lagoon", Name = "Moonlit Lagoon", RequiredRebirths = 4, UnlockCost = 150000000, Center = Vector3.new(-265, 4, 0), Radius = 62,
		SellBonus = 1.30, SellPos = Vector3.new(-265, 4, -22),
		Color = Color3.fromRGB(150, 165, 255), Tagline = "Where the frogs glow at night (+30% Sell)", Travel = "MOON" },
	{ Id = "Petal", Name = "Petal Grove", RequiredRebirths = 10, UnlockCost = 25000000000, Center = Vector3.new(0, 4, 280), Radius = 62,
		SellBonus = 1.45, SellPos = Vector3.new(22, 4, 280),
		Color = Color3.fromRGB(255, 170, 200), Tagline = "Blossom ponds past the hub (+45% Sell)", Travel = "PETAL" },
	{ Id = "Coral", Name = "Coral Shelf", RequiredRebirths = 14, UnlockCost = 80000000000, Center = Vector3.new(0, 4, -280), Radius = 62,
		SellBonus = 1.60, SellPos = Vector3.new(-22, 4, -280),
		Color = Color3.fromRGB(255, 120, 110), Tagline = "A warm reef under the water (+60% Sell)", Travel = "CORAL" },
	{ Id = "Aurora", Name = "Aurora Reach", RequiredRebirths = 18, UnlockCost = 1200000000000, Center = Vector3.new(0, 4, 520), Radius = 62,
		SellBonus = 1.75, SellPos = Vector3.new(22, 4, 520),
		Color = Color3.fromRGB(150, 230, 255), Tagline = "A sky past the moon (+75% Sell)", Travel = "AURORA" },
	{ Id = "Honey", Name = "Honey Hollow", RequiredRebirths = 22, UnlockCost = 8400000000000, Center = Vector3.new(0, 4, 760), Radius = 62,
		SellBonus = 1.90, SellPos = Vector3.new(22, 4, 760),
		Color = Color3.fromRGB(255, 186, 70), Tagline = "Amber ponds and dripping combs (+90% Sell)", Travel = "HONEY" },
	{ Id = "Mist", Name = "Mist Atoll", RequiredRebirths = 26, UnlockCost = 59000000000000, Center = Vector3.new(0, 4, 1000), Radius = 62,
		SellBonus = 2.05, SellPos = Vector3.new(22, 4, 1000),
		Color = Color3.fromRGB(200, 195, 230), Tagline = "A pale fog past the aurora (+105% Sell)", Travel = "MIST" },
	{ Id = "Star", Name = "Starfruit Grove", RequiredRebirths = 30, UnlockCost = 430000000000000, Center = Vector3.new(0, 4, 1240), Radius = 62,
		SellBonus = 2.20, SellPos = Vector3.new(22, 4, 1240),
		Color = Color3.fromRGB(190, 220, 80), Tagline = "An orchard under a warm night (+120% Sell)", Travel = "STAR" },
}

-- Server-wide timed World Events
GameConfig.WorldEventInterval = 360 -- 6 minutes between events
GameConfig.WorldEventDuration = 90 -- 90 seconds active
GameConfig.WorldEvents = {
	{ Id = "GoldenRain", Name = "Golden Rain", Area = nil, DropMult = 1.5, ValueMult = 1.5, MutationLuck = 1.0,
		Color = Color3.fromRGB(255, 210, 60), Desc = "Hub: 1.5x drop speed & pearl value + Golden Pearls!" },
	{ Id = "FireflySwarm", Name = "Firefly Swarm", Area = "Marsh", DropMult = 2.0, ValueMult = 1.35, MutationLuck = 1.25,
		Color = Color3.fromRGB(145, 255, 120), Desc = "Lily Marsh: 2x drop speed + bonus Firefly Pearls!" },
	{ Id = "LunarEclipse", Name = "Lunar Eclipse", Area = "Lagoon", DropMult = 1.25, ValueMult = 1.4, MutationLuck = 2.0,
		Color = Color3.fromRGB(175, 140, 255), Desc = "Moonlit Lagoon: 2x Mutation odds + Star Pearls!" },
	{ Id = "PetalDrift", Name = "Petal Drift", Area = "Petal", DropMult = 2.0, ValueMult = 1, MutationLuck = 1,
		Color = Color3.fromRGB(255, 170, 200), Desc = "Petal Grove: 2x drop speed + blossom pearls!" },
	{ Id = "HighTide", Name = "High Tide", Area = "Coral", DropMult = 1, ValueMult = 1.5, MutationLuck = 1,
		Color = Color3.fromRGB(255, 120, 110), Desc = "Coral Shelf: 1.5x pearl value + tide pearls!" },
	{ Id = "AuroraVeil", Name = "Aurora Veil", Area = "Aurora", DropMult = 1, ValueMult = 1, MutationLuck = 2.0,
		Color = Color3.fromRGB(150, 230, 255), Desc = "Aurora Reach: 2x Mutation odds + veil pearls!" },
	{ Id = "HoneyDrip", Name = "Honey Drip", Area = "Honey", DropMult = 1.5, ValueMult = 1.25, MutationLuck = 1,
		Color = Color3.fromRGB(255, 186, 70), Desc = "Honey Hollow: 1.5x drop speed & 1.25x pearl value + honey pearls!" },
	{ Id = "MistShroud", Name = "Mist Shroud", Area = "Mist", DropMult = 1, ValueMult = 1, MutationLuck = 2.0,
		Color = Color3.fromRGB(200, 195, 230), Desc = "Mist Atoll: 2x Mutation odds + mist pearls!" },
	{ Id = "Starfall", Name = "Starfall", Area = "Star", DropMult = 2.0, ValueMult = 1, MutationLuck = 1,
		Color = Color3.fromRGB(190, 220, 80), Desc = "Starfruit Grove: 2x drop speed + star pearls!" },
}

function GameConfig.WorldEventById(id: string?): any
	for _, ev in GameConfig.WorldEvents do
		if ev.Id == id then
			return ev
		end
	end
	return nil
end

function GameConfig.AreaById(id: string?): any
	for _, a in GameConfig.Areas do
		if a.Id == id then
			return a
		end
	end
	return nil
end

-- Which area (if any) a world position is inside.
function GameConfig.AreaAt(pos: Vector3): any
	for _, a in GameConfig.Areas do
		local d = Vector3.new(pos.X - a.Center.X, 0, pos.Z - a.Center.Z)
		if d.Magnitude <= a.Radius then
			return a
		end
	end
	return nil
end

-- Mutations: rare variants rolled on a random hatch, and again when a random hatch's merge creates a frog.
-- A merge keeps the mutation of the frogs merged (3 Shiny Commons -> Shiny Uncommon).
-- A random hatch can roll a better one. A posted hatch never rolls.
-- Luck boosts multiply these chances too (shown in the odds panel).
GameConfig.Mutations = {
	{ Id = "Shiny", Name = "Shiny", Mult = 2, HatchChance = 1 / 40, MergeChance = 1 / 12, Color = Color3.fromRGB(255, 225, 110) },
	{ Id = "Crystal", Name = "Crystal", Mult = 5, HatchChance = 1 / 300, MergeChance = 1 / 70, Color = Color3.fromRGB(140, 225, 255) },
	{ Id = "Glitch", Name = "Glitch", Mult = 12, HatchChance = 1 / 2500, MergeChance = 1 / 500, Color = Color3.fromRGB(255, 70, 230) },
}

-- Rolls rarest-first; never returns worse than `current`.
function GameConfig.RollMutation(rng: Random, kind: string, luck: number?, current: number?): number
	local cur = current or 0
	for i = #GameConfig.Mutations, cur + 1, -1 do
		local m = GameConfig.Mutations[i] :: any
		local chance = (if kind == "Merge" then m.MergeChance else m.HatchChance) * (luck or 1)
		if rng:NextNumber() < chance then
			return i
		end
	end
	return cur
end

GameConfig.LuckBoostMultiplier = 2
GameConfig.SuperLuckMultiplier = 4
GameConfig.IndexBonusPerEntry = 0.03 -- +3% earnings per discovered base frog
GameConfig.IndexBonusPerMutated = 0.02 -- +2% earnings per discovered mutated frog

-- Frog Index milestones (total unique base + mutated discoveries)
GameConfig.IndexMilestones = {
	{ Count = 10, Earnings = 0.10, Luck = 0.10, Label = "+10% Coins & +10% Luck" },
	{ Count = 20, Earnings = 0.20, Luck = 0.20, Label = "+20% Coins & +20% Luck" },
	{ Count = 35, Earnings = 0.35, Luck = 0.35, Label = "+35% Coins & +35% Luck" },
	{ Count = 50, Earnings = 0.55, Luck = 0.50, Label = "+55% Coins & +50% Luck" },
	{ Count = 75, Earnings = 0.85, Luck = 0.75, Label = "+85% Coins & +75% Luck" },
}

-- Sanctuary trophy buffs (passive Earnings % and Luck % per Sanctuary Frog)
local SANCTUARY_EARN = { 0.04, 0.07, 0.12, 0.18, 0.28, 0.45 }
local SANCTUARY_LUCK = { 0.02, 0.04, 0.07, 0.12, 0.20, 0.35 }
local SANCTUARY_MUT_EARN = { [0] = 1.0, [1] = 1.4, [2] = 2.0, [3] = 3.0 }
local SANCTUARY_MUT_LUCK = { [0] = 1.0, [1] = 1.3, [2] = 1.8, [3] = 2.5 }

function GameConfig.SanctuaryBuff(code: number): (number, number)
	local _, t, m = GameConfig.Decode(code)
	local e = (SANCTUARY_EARN[t] or 0.04) * (SANCTUARY_MUT_EARN[m] or 1.0)
	local l = (SANCTUARY_LUCK[t] or 0.02) * (SANCTUARY_MUT_LUCK[m] or 1.0)
	return e, l
end

-- returns eggIndex, tier, mutation (0 = none)
function GameConfig.Decode(code: number): (number, number, number)
	if code < 10 then
		return 1, code, 0 -- legacy save: plain tier
	end
	local block = 0
	if code >= 1000 then
		block = math.floor(code / 1000)
		code = code % 1000
	end
	local rest = code % 100
	return math.floor(rest / 10) + block * 9, rest % 10, math.floor(code / 100)
end

function GameConfig.Encode(eggIndex: number, tier: number, mutation: number?): number
	local mut = mutation or 0
	if eggIndex <= 9 then
		return mut * 100 + eggIndex * 10 + tier
	end
	local block = math.floor((eggIndex - 1) / 9)
	local localIndex = ((eggIndex - 1) % 9) + 1
	return block * 1000 + mut * 100 + localIndex * 10 + tier
end

-- Index key for the unmutated frog. Families 1-9 match code % 100. Later families do not.
function GameConfig.BaseCode(code: number): number
	local eggIndex, tier = GameConfig.Decode(code)
	return GameConfig.Encode(eggIndex, tier, 0)
end

function GameConfig.Mutation(code: number): any
	local _, _, m = GameConfig.Decode(code)
	return GameConfig.Mutations[m]
end

function GameConfig.UnitValue(code: number): number
	local e, t, m = GameConfig.Decode(code)
	local mut = GameConfig.Mutations[m]
	return GameConfig.Rarities[t].PearlValue * GameConfig.Eggs[e].ValueMult * (if mut then mut.Mult else 1)
end

-- Soft-Capped Frog value: if the frog's Egg Family is not yet unlocked by the owner,
-- its ValueMult is clamped to the owner's highest unlocked Egg Family.
function GameConfig.EffectiveUnitValue(code: number, maxEggMult: number?): number
	local e, t, m = GameConfig.Decode(code)
	local mut = GameConfig.Mutations[m]
	local eggMult = GameConfig.Eggs[e].ValueMult
	if maxEggMult and eggMult > maxEggMult then
		eggMult = maxEggMult
	end
	return GameConfig.Rarities[t].PearlValue * eggMult * (if mut then mut.Mult else 1)
end

function GameConfig.UnitName(code: number): string
	local e, t, m = GameConfig.Decode(code)
	local mut = GameConfig.Mutations[m]
	return (if mut then mut.Name .. " " else "") .. GameConfig.Eggs[e].Prefix .. GameConfig.Rarities[t].Name .. " Frog"
end


function GameConfig.MinTier(eggIndex: number): number
	for i, o in GameConfig.Eggs[eggIndex].Odds do
		if o > 0 then
			return i
		end
	end
	return 1
end

-- Luck multiplies every tier above the egg's lowest tier; the lowest tier absorbs the rest.
function GameConfig.GetOdds(eggIndex: number?, luckMultiplier: number?): { number }
	local egg = GameConfig.Eggs[eggIndex or 1]
	local luck = luckMultiplier or 1
	local minT = GameConfig.MinTier(eggIndex or 1)
	local odds = {}
	local rareTotal = 0
	for i, base in egg.Odds do
		if i > minT then
			odds[i] = base * luck
			rareTotal += odds[i]
		else
			odds[i] = 0
		end
	end
	if rareTotal > 100 then
		for i = minT + 1, #odds do
			odds[i] = odds[i] * 100 / rareTotal
		end
		rareTotal = 100
	end
	odds[minT] = 100 - rareTotal
	return odds
end

function GameConfig.RollTier(rng: Random, eggIndex: number?, luckMultiplier: number?): number
	local odds = GameConfig.GetOdds(eggIndex, luckMultiplier)
	local roll = rng:NextNumber(0, 100)
	local acc = 0
	for i, o in odds do
		acc += o
		if roll < acc and o > 0 then
			return i
		end
	end
	return GameConfig.MinTier(eggIndex or 1)
end

-- Actual mutation odds for one hatch. Rarest is tested first, so the four results partition 1.
-- Index 0 is no mutation. Luck is the same multiplier the roll uses.
function GameConfig.MutationChances(luckMultiplier: number?): { number }
	local luck = luckMultiplier or 1
	local remain = 1
	local p: { number } = { [0] = 0 }
	for i = #GameConfig.Mutations, 1, -1 do
		local c = math.clamp(GameConfig.Mutations[i].HatchChance * luck, 0, 1)
		p[i] = remain * c
		remain *= (1 - c)
	end
	p[0] = remain
	return p
end

-- Percent chance of one exact frog (tier and mutation together). The 24 figures for an egg sum to 100.
function GameConfig.OutcomePercent(eggIndex: number, tier: number, mutation: number, luckMultiplier: number?): number
	local odds = GameConfig.GetOdds(eggIndex, luckMultiplier)
	local chances = GameConfig.MutationChances(luckMultiplier)
	return (odds[tier] or 0) * (chances[mutation] or 0)
end

-- Chance a merge roll lands on exactly toMut, starting from fromMut, rarest first.
function GameConfig.MergeUpgradeChance(fromMut: number, toMut: number, luckMultiplier: number?): number
	local luck = luckMultiplier or 1
	local remain = 1
	for i = #GameConfig.Mutations, fromMut + 1, -1 do
		local c = math.clamp(GameConfig.Mutations[i].MergeChance * luck, 0, 1)
		if i == toMut then
			return remain * c
		end
		remain *= (1 - c)
	end
	return 0
end

function GameConfig.FormatPercent(p: number): string
	if p <= 0 then
		return "0%"
	elseif p >= 10 then
		return string.format("%.1f%%", p)
	elseif p >= 1 then
		return string.format("%.2f%%", p)
	elseif p >= 0.01 then
		return string.format("%.4f%%", p)
	end
	return string.format("%.6f%%", p)
end

-- Posted hatches. Tier counts match the published odds over every 1000 paid hatches of that egg.
-- Mutations follow a fixed rule on the lifetime purchase number: Glitch every 2500th,
-- otherwise Crystal every 300th, otherwise Shiny every 40th. Rares are spread through the
-- cycle. Rebirth does not move the place.
local function buildTierCycle(odds: { number }): { number }
	local cycle = 1000
	local counts: { number } = {}
	local sum = 0
	local minT = 1
	local foundMin = false
	for i, o in odds do
		local n = math.floor(o * 10 + 0.5)
		counts[i] = n
		sum += n
		if o > 0 and not foundMin then
			minT = i
			foundMin = true
		end
	end
	counts[minT] = (counts[minT] or 0) + (cycle - sum)
	local slots = table.create(cycle, 0)
	local function place(tier: number, n: number)
		if n <= 0 then
			return
		end
		local step = cycle / n
		for k = 0, n - 1 do
			local idx = math.floor((k + 0.5) * step) % cycle + 1
			local guard = 0
			while slots[idx] ~= 0 and guard < cycle do
				idx = idx % cycle + 1
				guard += 1
			end
			slots[idx] = tier
		end
	end
	for tier = #odds, 1, -1 do
		if tier ~= minT then
			place(tier, counts[tier] or 0)
		end
	end
	for i = 1, cycle do
		if slots[i] == 0 then
			slots[i] = minT
		end
	end
	return slots
end

local tierCycles: { { number } } = {}
for eggIndex, egg in GameConfig.Eggs do
	tierCycles[eggIndex] = buildTierCycle(egg.Odds)
end

function GameConfig.ScheduledMutation(place: number): number
	if place % 2500 == 0 then
		return 3
	elseif place % 300 == 0 then
		return 2
	elseif place % 40 == 0 then
		return 1
	end
	return 0
end

function GameConfig.ScheduledTier(eggIndex: number, place: number): number
	local cycle = tierCycles[eggIndex]
	local slot = ((place - 1) % #cycle) + 1
	return cycle[slot]
end

function GameConfig.ScheduledCode(eggIndex: number, place: number): number
	return GameConfig.Encode(eggIndex, GameConfig.ScheduledTier(eggIndex, place), GameConfig.ScheduledMutation(place))
end

function GameConfig.ScheduleRule(eggIndex: number, place: number): string
	local egg = GameConfig.Eggs[eggIndex]
	local bits = {}
	for i, o in egg.Odds do
		if o > 0 then
			table.insert(bits, string.format("%d %s", math.floor(o * 10 + 0.5), GameConfig.Rarities[i].Name))
		end
	end
	return string.format(
		"Every 1000 paid hatches: %s. Spread through the cycle, not piled at the start. Next is hatch %d. Glitch every 2500th, else Crystal every 300th, else Shiny every 40th.",
		table.concat(bits, ", "),
		place
	)
end

function GameConfig.EggPrice(eggIndex: number, bought: number): number
	local egg = GameConfig.Eggs[eggIndex]
	return math.floor(egg.BasePrice * egg.Growth ^ bought)
end

function GameConfig.RebirthCost(rebirths: number): number
	local t = GameConfig.RebirthCosts
	if rebirths < #t then
		return t[rebirths + 1]
	end
	return math.floor(t[#t] * GameConfig.RebirthCostTail ^ (rebirths - #t + 1))
end

function GameConfig.Multiplier(rebirths: number): number
	return 1 + rebirths * GameConfig.RebirthMultiplierStep
end

-- Every collectible variant, in Index order
function GameConfig.IndexEntries(): { number }
	local list = {}
	for e, egg in GameConfig.Eggs do
		for t, o in egg.Odds do
			if o > 0 then
				table.insert(list, GameConfig.Encode(e, t))
			end
		end
	end
	return list
end

-- Daily streak rewards: Minutes of current income (floor: Coins x rebirth multiplier), so they stay
-- meaningful at every stage of the game.
GameConfig.DailyRewards = {
	{ Coins = 250, Minutes = 3 }, { Coins = 500, Minutes = 5 }, { Coins = 1000, Minutes = 8 }, { Coins = 2000, Minutes = 12 },
	{ Coins = 4000, Minutes = 15 }, { Coins = 8000, Minutes = 20 }, { Coins = 15000, Minutes = 30, FreeRareEggs = 1 },
}

-- Offline earnings (8 hours @ 30% = up to 2.4h active income overnight)
GameConfig.OfflineMaxSeconds = 8 * 60 * 60
GameConfig.OfflineEfficiency = 0.30
-- One return pays at most this share of the current Rebirth cost (ADR 0011)
GameConfig.OfflineRebirthShare = 0.25

-- Onboarding quest chain
GameConfig.Tutorial = {
	{ Id = "Collect", Text = "Collect pearls from your frog", Target = "Plot" },
	{ Id = "Sell", Text = "Sell your pearls at the SELL ring", Target = "SellRing" },
	{ Id = "Buy", Text = "Buy a Frog Egg", Target = "EggPedestal" },
	{ Id = "Hatch3", Text = "Hatch 3 eggs", Target = "EggPedestal" },
	{ Id = "Merge", Text = "Merge 3 matching frogs", Target = "EggPedestal" },
	{ Id = "Rebirth", Text = "Rebirth for a permanent boost", Target = nil },
}

-- Permanent coin upgrades (kept through rebirth). Cost = floor(BaseCost * Growth ^ level).
-- Tuned so QoL upgrades (Walk Speed, Collect Range) finish around R6-R9 while economy sinks
-- (Frog Speed, Pearl Value) stay meaningful through Honey Hollow (R22) and Starfruit Grove (R30).
GameConfig.Upgrades = {
	{ Id = "Value", Name = "Pearl Value", Icon = "$", Desc = "+10% coins per level", Max = 50, BaseCost = 150, Growth = 1.85, Color = Color3.fromRGB(255, 200, 60) },
	{ Id = "Drops", Name = "Frog Speed", Icon = ">>", Desc = "Frogs drop pearls faster", Max = 20, BaseCost = 400, Growth = 3.5, Color = Color3.fromRGB(110, 220, 120) },
	{ Id = "Range", Name = "Collect Range", Icon = "O", Desc = "Grab pearls from further away", Max = 15, BaseCost = 150, Growth = 3.5, Color = Color3.fromRGB(120, 190, 255) },
	{ Id = "Speed", Name = "Walk Speed", Icon = "~", Desc = "Run faster", Max = 12, BaseCost = 150, Growth = 4.2, Color = Color3.fromRGB(255, 140, 190) },
	-- Act 2/3 sink: one level about every two Rebirths from R10, maxed near R30 (tools/progression-sim/sim3.py).
	{ Id = "Luck", Name = "Lucky Charm", Icon = "%", Desc = "+5% Luck per level", Max = 10, BaseCost = 25e9, Growth = 2.4, Color = Color3.fromRGB(120, 230, 150), RequiredRebirths = 10 },
}

-- Rebirths needed before an upgrade can be bought (most are open from the start).
function GameConfig.UpgradeUnlocked(u: any, rebirths: number): boolean
	return rebirths >= (u.RequiredRebirths or 0)
end

function GameConfig.UpgradeById(id: string): any
	for _, u in GameConfig.Upgrades do
		if u.Id == id then
			return u
		end
	end
	return nil
end

function GameConfig.UpgradeCost(id: string, level: number): number
	local u = GameConfig.UpgradeById(id)
	return math.floor(u.BaseCost * u.Growth ^ level)
end

-- Seconds between drops: the Frog Speed upgrade, then the Lantern Pond Landmark (used by server + HUD text)
function GameConfig.DropSeconds(level: number, rebirths: number): number
	local interval = GameConfig.UpgradeEffect("Drops", level)
	if GameConfig.LandmarkOwned("Lanterns", rebirths) then
		interval /= 1.1
	end
	return interval
end

-- Effect of an upgrade at a level (used by server + HUD text)
function GameConfig.UpgradeEffect(id: string, level: number): number
	if id == "Value" then
		return 1 + 0.1 * level -- coin multiplier
	elseif id == "Drops" then
		return GameConfig.DropInterval * 0.93 ^ level -- seconds between drops
	elseif id == "Range" then
		return GameConfig.CollectRadius + 1.5 * level -- studs
	elseif id == "Speed" then
		return 16 + 2 * level -- WalkSpeed
	elseif id == "Luck" then
		return 1 + 0.05 * level -- Luck multiplier (tier odds + mutations)
	end
	return 0
end

-- Session playtime gifts (reset each visit). Coins = Seconds of current income (with a floor).
GameConfig.PlaytimeGifts = {
	{ Minutes = 1, Kind = "Coins", Seconds = 60 },
	{ Minutes = 3, Kind = "Coins", Seconds = 120 },
	{ Minutes = 6, Kind = "Luck", LuckMinutes = 5 },
	{ Minutes = 10, Kind = "Coins", Seconds = 240 },
	{ Minutes = 15, Kind = "FreeEgg" },
	{ Minutes = 22, Kind = "Coins", Seconds = 480 },
	{ Minutes = 30, Kind = "Luck", LuckMinutes = 10 },
	{ Minutes = 45, Kind = "FreeEgg" },
}
GameConfig.GiftCoinFloor = 60 -- x rebirth multiplier

-- Background music playlists (4 procedural MIDI tracks per area, auto-rotating)
GameConfig.MusicAsset = "rbxassetid://71419103793109"
GameConfig.AreaMusic = {
	Default = {
		"rbxassetid://71419103793109",  -- Lily Pad Hop (F Major, 112 BPM)
		"rbxassetid://72487735295345",  -- Sunny Meadow Stroll (G Major, 118 BPM)
		"rbxassetid://135632278640330", -- Mochi Picnic (C Major, 124 BPM)
		"rbxassetid://99066341779634",  -- Clover Breeze (D Major, 106 BPM)
	},
	Marsh = {
		"rbxassetid://114155615706832", -- Mossy Grove (D Dorian, 98 BPM)
		"rbxassetid://80720380336076",  -- Firefly Bog (A Dorian, 92 BPM)
		"rbxassetid://74643342801476",  -- Lantern Swamp (E Dorian, 104 BPM)
		"rbxassetid://114355693242615", -- Dewdrop Hollow (G Dorian, 86 BPM)
	},
	Lagoon = {
		"rbxassetid://135067030674616", -- Moonlit Pond (Ab Major, 88 BPM)
		"rbxassetid://99390801161286",  -- Starlight Drift (Eb Major 3/4 Waltz, 84 BPM)
		"rbxassetid://116303180147658", -- Aurora Tide (Db Major, 92 BPM)
		"rbxassetid://86086488219316",  -- Midnight Lotus (Bb Major Nocturne, 78 BPM)
	},
	-- Later ponds reuse a playlist that matches the time of day. New tracks would need their own uploads.
	Petal = {
		"rbxassetid://71419103793109",
		"rbxassetid://72487735295345",
		"rbxassetid://135632278640330",
		"rbxassetid://99066341779634",
	},
	Coral = {
		"rbxassetid://114155615706832",
		"rbxassetid://80720380336076",
		"rbxassetid://74643342801476",
		"rbxassetid://114355693242615",
	},
	Honey = {
		"rbxassetid://71419103793109",
		"rbxassetid://135632278640330",
		"rbxassetid://72487735295345",
		"rbxassetid://99066341779634",
	},
	Aurora = {
		"rbxassetid://135067030674616",
		"rbxassetid://99390801161286",
		"rbxassetid://116303180147658",
		"rbxassetid://86086488219316",
	},
	Mist = {
		"rbxassetid://99390801161286",
		"rbxassetid://86086488219316",
		"rbxassetid://135067030674616",
		"rbxassetid://116303180147658",
	},
	Star = {
		"rbxassetid://116303180147658",
		"rbxassetid://86086488219316",
		"rbxassetid://99390801161286",
		"rbxassetid://135067030674616",
	},
}
GameConfig.MusicVolume = 0.3

-- SFX & musical fanfare stingers
GameConfig.Sfx = {
	Coin = "rbxassetid://4612375051",
	Sell = "rbxassetid://4612374393",
	EggCrack = "rbxassetid://9113959343",
	MergePop = "rbxassetid://109359226723492",
	RareHatch = "rbxassetid://136694233670683",
	MythicHatch = "rbxassetid://78616955116124",
	Rebirth = "rbxassetid://99771631501066",
	Reward = "rbxassetid://120108287482291",
}

return GameConfig
