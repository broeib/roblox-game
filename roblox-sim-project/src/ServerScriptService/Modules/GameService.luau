-- Core gameplay operations. Every mutation runs synchronously under a per-player lock,
-- so merges can never double-fire.
local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DataService = require(ServerScriptService.Modules.DataService)
local PlotService = require(ServerScriptService.Modules.PlotService)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Notify = Remotes:WaitForChild("Notify") :: RemoteEvent
local HatchResult = Remotes:WaitForChild("HatchResult") :: RemoteEvent

local GameService = {}
local busy: { [Player]: boolean } = {}
local rng = Random.new()

local function count(units: { number }, code: number): number
	local n = 0
	for _, c in units do
		if c == code then
			n += 1
		end
	end
	return n
end

local function remove(units: { number }, code: number, amount: number)
	for i = #units, 1, -1 do
		if amount == 0 then
			break
		end
		if units[i] == code then
			table.remove(units, i)
			amount -= 1
		end
	end
end

local function today(): number
	return math.floor(os.time() / 86400)
end

---------------------------------------------------------------- upgrades
function GameService.UpgradeLevel(data: any, id: string): number
	local u = GameConfig.UpgradeById(id)
	local lvl = (data and data.Upgrades and data.Upgrades[id]) or 0
	return math.clamp(math.floor(lvl), 0, u and u.Max or 0)
end

function GameService.UpgradeEffect(player: Player, id: string): number
	return GameConfig.UpgradeEffect(id, GameService.UpgradeLevel(DataService.Get(player), id))
end

-- Walk speed lives on the character, so re-apply on every spawn and level-up.
function GameService.ApplyCharacter(player: Player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = GameService.UpgradeEffect(player, "Speed")
	end
end

---------------------------------------------------------------- pond areas
function GameService.AreaUnlocked(data: any, areaId: string?): boolean
	return areaId == nil or (data and data.Areas and data.Areas[areaId] == true) or false
end

-- Can this player buy this egg right now? (rebirth gate + area gate)
function GameService.EggAvailable(data: any, egg: any): (boolean, string?)
	if data.Rebirths < egg.RequiredRebirths then
		return false, string.format("Rebirth %d to unlock the %s!", egg.RequiredRebirths, egg.Name)
	end
	if not GameService.AreaUnlocked(data, egg.Area) then
		local area = GameConfig.AreaById(egg.Area)
		return false, string.format("Open the %s gate to buy %ss!", area and area.Name or "area", egg.Name)
	end
	return true
end

function GameService.UnlockArea(player: Player, id: any): boolean
	local area = typeof(id) == "string" and GameConfig.AreaById(id) or nil
	local data = DataService.Get(player)
	if not area or not data or busy[player] then
		return false
	end
	data.Areas = data.Areas or {}
	if data.Areas[area.Id] then
		return false
	end
	if data.Rebirths < area.RequiredRebirths then
		Notify:FireClient(player, "error", string.format("Rebirth %d time%s to open %s", area.RequiredRebirths, area.RequiredRebirths == 1 and "" or "s", area.Name))
		return false
	end
	if data.Coins < area.UnlockCost then
		Notify:FireClient(player, "error", string.format("Need $%d to open %s", area.UnlockCost, area.Name))
		return false
	end
	data.Coins -= area.UnlockCost
	data.Areas[area.Id] = true
	pcall(function()
		AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Sink, "Coins", area.UnlockCost, data.Coins, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "Area_" .. area.Id)
		AnalyticsService:LogProgressionCompleteEvent(player, "Areas", table.find(GameConfig.Areas, area) or 0, area.Name)
	end)
	GameService.Sync(player)
	Notify:FireClient(player, "area", { id = area.Id })
	return true
end

-- Frogs allowed on this player's plot (+3 with the Plot Slots pass)
function GameService.UnitCap(player: Player): number
	return GameConfig.PlotUnitCap + (if player:GetAttribute("OwnsPlotSlots") then 3 else 0)
end

---------------------------------------------------------------- multipliers
function GameService.LuckMultiplier(player: Player): number
	local data = DataService.Get(player)
	if data and (data.LuckBoostUntil or 0) > os.time() then
		return GameConfig.LuckBoostMultiplier
	end
	return 1
end

function GameService.IndexCount(data: any): number
	local n = 0
	for _, code in GameConfig.IndexEntries() do
		if data.Index[tostring(code)] then
			n += 1
		end
	end
	return n
end

function GameService.EarningsMultiplier(player: Player): number
	local data = DataService.Get(player)
	if not data then
		return 1
	end
	local rebirthMult = GameConfig.Multiplier(data.Rebirths)
	local indexMult = 1 + GameService.IndexCount(data) * GameConfig.IndexBonusPerEntry
	local cash = player:GetAttribute("CashPassMultiplier") or 1
	local value = GameConfig.UpgradeEffect("Value", GameService.UpgradeLevel(data, "Value"))
	return rebirthMult * indexMult * cash * value
end

function GameService.IncomePerSecond(player: Player): number
	local data = DataService.Get(player)
	if not data then
		return 0
	end
	local total = 0
	for _, code in data.Units do
		total += GameConfig.UnitValue(code)
	end
	local interval = GameConfig.UpgradeEffect("Drops", GameService.UpgradeLevel(data, "Drops"))
	return total / interval * GameService.EarningsMultiplier(player)
end

---------------------------------------------------------------- daily
function GameService.DailyState(data: any): (boolean, number)
	local t = today()
	if data.LastDailyDay == t then
		return false, data.DailyStreak
	end
	local nextStreak = (t - data.LastDailyDay == 1) and (data.DailyStreak % #GameConfig.DailyRewards) + 1 or 1
	return true, nextStreak
end

---------------------------------------------------------------- buddy (the frog that follows you around)
-- data.Buddy: 0 = auto (best frog), -1 = hidden, otherwise a unit code the player owns.
function GameService.BuddyCode(data: any): number
	local b = tonumber(data.Buddy) or 0
	if b == -1 then
		return 0
	end
	if b > 0 and table.find(data.Units, b) then
		return b
	end
	local best, bestV = 0, -1
	for _, c in data.Units do
		local v = GameConfig.UnitValue(c)
		if v > bestV then
			best, bestV = c, v
		end
	end
	return best
end

function GameService.SetBuddy(player: Player, code: any)
	local data = DataService.Get(player)
	local c = tonumber(code)
	if not data or not c then
		return
	end
	c = math.floor(c)
	if c == -1 or c == 0 then
		data.Buddy = c
	elseif table.find(data.Units, c) then
		data.Buddy = c
	else
		return
	end
	player:SetAttribute("Buddy", GameService.BuddyCode(data))
	player:SetAttribute("BuddyHidden", data.Buddy == -1)
end

---------------------------------------------------------------- sync to client (attributes)
function GameService.Sync(player: Player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("Carried", data.Carried)
	for i, egg in GameConfig.Eggs do
		player:SetAttribute("EggPrice" .. i, GameConfig.EggPrice(i, data.EggsBought[egg.Id] or 0))
	end
	player:SetAttribute("EggPrice", GameConfig.EggPrice(1, data.EggsBought.Frog or 0))
	player:SetAttribute("Rebirths", data.Rebirths)
	player:SetAttribute("RebirthCost", GameConfig.RebirthCost(data.Rebirths))
	player:SetAttribute("Multiplier", GameService.EarningsMultiplier(player))
	player:SetAttribute("IncomePerSecond", math.floor(GameService.IncomePerSecond(player) * 10) / 10)
	player:SetAttribute("UnitCount", #data.Units)
	player:SetAttribute("Units", table.concat(data.Units, ","))
	player:SetAttribute("Buddy", GameService.BuddyCode(data))
	player:SetAttribute("BuddyHidden", data.Buddy == -1)
	player:SetAttribute("TradesDone", data.TradesDone or 0)
	local areas = {}
	for k, v in data.Areas or {} do
		if v then
			table.insert(areas, k)
		end
	end
	player:SetAttribute("Areas", table.concat(areas, ","))
	player:SetAttribute("UnitCap", GameService.UnitCap(player))
	player:SetAttribute("OwnsStarterPack", data.StarterPack == true)
	player:SetAttribute("FreeRareEggs", data.FreeRareEggs or 0)
	local restricted = player:GetAttribute("PaidRandomRestricted") == true
	local schedCodes = {}
	local schedAt = {}
	local lifetime = data.LifetimeHatches or {}
	for i, egg in GameConfig.Eggs do
		local place = (lifetime[egg.Id] or 0) + 1
		schedAt[i] = tostring(place)
		schedCodes[i] = if restricted then tostring(GameConfig.ScheduledCode(i, place)) else "0"
	end
	player:SetAttribute("SchedCodes", table.concat(schedCodes, ","))
	player:SetAttribute("SchedAt", table.concat(schedAt, ","))
	player:SetAttribute("LuckMultiplier", GameService.LuckMultiplier(player))
	player:SetAttribute("LuckBoostUntil", data.LuckBoostUntil or 0)
	player:SetAttribute("EquippedSkin", data.EquippedSkin or "")
	local owned = {}
	for k, v in data.OwnedSkins or {} do
		if v then
			table.insert(owned, k)
		end
	end
	player:SetAttribute("OwnedSkins", table.concat(owned, ","))
	local idx = {}
	for k in data.Index do
		table.insert(idx, k)
	end
	player:SetAttribute("Index", table.concat(idx, ","))
	player:SetAttribute("IndexCount", GameService.IndexCount(data))
	player:SetAttribute("Tutorial", data.Tutorial)
	local claimable, streak = GameService.DailyState(data)
	player:SetAttribute("DailyClaimable", claimable)
	player:SetAttribute("DailyStreak", streak)
	player:SetAttribute("SettingMusic", data.Settings.Music)
	player:SetAttribute("SettingSfx", data.Settings.Sfx)
	player:SetAttribute("SettingLowFx", data.Settings.LowFx)
	for _, u in GameConfig.Upgrades do
		player:SetAttribute("Upgrade" .. u.Id, GameService.UpgradeLevel(data, u.Id))
	end
	player:SetAttribute("CollectRadius", GameConfig.UpgradeEffect("Range", GameService.UpgradeLevel(data, "Range")))
	player:SetAttribute("DropInterval", GameConfig.UpgradeEffect("Drops", GameService.UpgradeLevel(data, "Drops")))
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		(ls :: any).Coins.Value = data.Coins;
		(ls :: any).Rebirths.Value = data.Rebirths
	end
end

---------------------------------------------------------------- endless quests (start after the tutorial)
local QUEST_KINDS = { "Hatch", "Earn", "Merge", "Hatch", "Upgrade" }
local function questStat(data: any, kind: string): number
	if kind == "Hatch" then
		return data.TotalHatched or 0
	elseif kind == "Merge" then
		return data.Merges or 0
	elseif kind == "Earn" then
		return data.LifetimeCoins or 0
	elseif kind == "Upgrade" then
		local s = 0
		for _, v in data.Upgrades or {} do
			s += v
		end
		return s
	end
	return 0
end
local function upgradesMaxed(data: any): boolean
	for _, u in GameConfig.Upgrades do
		if GameService.UpgradeLevel(data, u.Id) < u.Max then
			return false
		end
	end
	return true
end
local function questText(q: any): string
	if q.Kind == "Hatch" then
		return string.format("Hatch %d eggs", q.Target)
	elseif q.Kind == "Merge" then
		return string.format("Merge frogs %d time%s", q.Target, q.Target == 1 and "" or "s")
	elseif q.Kind == "Upgrade" then
		return string.format("Buy %d upgrade%s", q.Target, q.Target == 1 and "" or "s")
	end
	local t = q.Target
	local s = t >= 1e6 and string.format("%.3gM", t / 1e6) or (t >= 1e3 and string.format("%.3gK", t / 1e3) or tostring(t))
	return "Earn $" .. s .. " by selling pearls"
end
local function newQuest(player: Player, data: any)
	local num = ((data.Quest and data.Quest.Num) or 0) + 1
	local kind = QUEST_KINDS[(num - 1) % #QUEST_KINDS + 1]
	if kind == "Upgrade" and upgradesMaxed(data) then
		kind = "Hatch"
	end
	local tier = math.floor((num - 1) / #QUEST_KINDS)
	local target: number
	if kind == "Hatch" then
		target = 5 + tier * 3
	elseif kind == "Merge" then
		target = math.min(2 + tier, 12)
	elseif kind == "Upgrade" then
		target = 1 + math.floor(tier / 2)
	else
		-- about two minutes of current income, rounded to a friendly number
		local raw = math.max(250, GameService.IncomePerSecond(player) * 120)
		local mag = 10 ^ math.floor(math.log10(raw))
		target = math.ceil(raw / mag) * mag
	end
	data.Quest = { Num = num, Kind = kind, Target = target, Base = questStat(data, kind) }
end
local function syncQuest(player: Player, data: any)
	local q = data.Quest
	if not q then
		return
	end
	player:SetAttribute("QuestNum", q.Num)
	player:SetAttribute("QuestText", questText(q))
	player:SetAttribute("QuestTarget", q.Target)
	player:SetAttribute("QuestProgress", math.clamp(questStat(data, q.Kind) - q.Base, 0, q.Target))
end
function GameService.CheckQuest(player: Player)
	local data = DataService.Get(player)
	if not data or data.Tutorial <= #GameConfig.Tutorial then
		return
	end
	if not data.Quest then
		newQuest(player, data)
	end
	local q = data.Quest
	if questStat(data, q.Kind) - q.Base >= q.Target then
		local coins = math.floor(math.max(GameConfig.GiftCoinFloor * 2 * GameConfig.Multiplier(data.Rebirths), GameService.IncomePerSecond(player) * 45))
		local egg = q.Num % 5 == 0
		data.Coins += coins
		if egg then
			data.FreeRareEggs = (data.FreeRareEggs or 0) + 1
		end
		pcall(function()
			AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Source, "Coins", coins, data.Coins, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "Quest")
		end)
		Notify:FireClient(player, "quest", { num = q.Num, text = questText(q), coins = coins, egg = egg })
		newQuest(player, data)
		GameService.Sync(player)
	end
	syncQuest(player, data)
end

---------------------------------------------------------------- onboarding
local TUTORIAL_DONE: { [string]: (any) -> boolean } = {
	Collect = function(d) return (d.LifetimePearls or 0) > 0 end,
	Sell = function(d) return (d.LifetimeCoins or 0) > 0 end,
	Buy = function(d) return d.TotalHatched >= 1 end,
	Hatch3 = function(d) return d.TotalHatched >= 3 end,
	Merge = function(d) return (d.Merges or 0) >= 1 end,
	Rebirth = function(d) return d.Rebirths >= 1 end,
}
function GameService.CheckTutorial(player: Player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local advanced = false
	while data.Tutorial <= #GameConfig.Tutorial do
		local step = GameConfig.Tutorial[data.Tutorial]
		if not TUTORIAL_DONE[step.Id](data) then
			break
		end
		pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, data.Tutorial, step.Id)
		end)
		data.Tutorial += 1
		advanced = true
	end
	if advanced then
		player:SetAttribute("Tutorial", data.Tutorial)
		if data.Tutorial > #GameConfig.Tutorial then
			Notify:FireClient(player, "info", "Tutorial complete! Unlock new eggs by rebirthing")
		end
	end
	GameService.CheckQuest(player)
end

---------------------------------------------------------------- merging
-- Merge 3 identical frogs (same egg + tier + mutation) into 1 of the next tier, repeatedly.
-- With mutationRng, each merge can also roll a better mutation (hatch merges only, not trades).
-- Returns list of {fromCode, toCode}. Caller re-renders.
function GameService.ApplyMerges(units: { number }, mutationRng: Random?, luck: number?): { { number } }
	local merges = {}
	local changed = true
	while changed do
		changed = false
		local seen = {}
		for _, code in units do
			local _, tier = GameConfig.Decode(code)
			if not seen[code] and tier < GameConfig.MaxMergeTier and count(units, code) >= GameConfig.MergeCount then
				remove(units, code, GameConfig.MergeCount)
				local newCode = code + 1
				if mutationRng then
					local _, _, m = GameConfig.Decode(newCode)
					newCode += (GameConfig.RollMutation(mutationRng, "Merge", luck, m) - m) * 100
				end
				table.insert(units, newCode)
				table.insert(merges, { code, newCode })
				changed = true
				break
			end
			seen[code] = true
		end
	end
	return merges
end

-- Would this known frog, after merges, still fit? Used only for posted hatches, whose result is already named.
local function fitsAfterMerge(units: { number }, code: number, cap: number): boolean
	local copy = table.clone(units)
	table.insert(copy, code)
	GameService.ApplyMerges(copy)
	return #copy <= cap
end

---------------------------------------------------------------- hatching
-- opts: { egg: number?, free: boolean?, minTier: number?, release: number? }
-- A full plot never drops a frog on its own. A random hatch (paid or free) waits until the
-- player names the frog to release. A posted hatch asks only when the named frog would still
-- leave the plot over the cap after merges. The chosen frog leaves only if the hatch succeeds.
function GameService.Hatch(player: Player, opts: { [string]: any }?): (boolean, string?)
	opts = opts or {}
	local eggIndex = tonumber(opts.egg) or 1
	local egg = GameConfig.Eggs[eggIndex]
	if not egg then
		return false, "bad egg"
	end
	if busy[player] then
		return false, "busy"
	end
	local data = DataService.Get(player)
	if not data or not PlotService.Get(player) then
		return false, "not ready"
	end
	data.LifetimeHatches = data.LifetimeHatches or {}
	local free = opts.free == true
	if not free then
		local okEgg, why = GameService.EggAvailable(data, egg)
		if not okEgg then
			Notify:FireClient(player, "error", why)
			return false, "LOCKED"
		end
		local price = GameConfig.EggPrice(eggIndex, data.EggsBought[egg.Id] or 0)
		if data.Coins < price then
			Notify:FireClient(player, "error", "Not enough coins - collect pearls & sell!")
			return false, "NO_COINS"
		end
	end
	local restricted = (not free) and player:GetAttribute("PaidRandomRestricted") == true
	local postedCode: number? = nil
	if restricted then
		local place = (data.LifetimeHatches[egg.Id] or 0) + 1
		postedCode = GameConfig.ScheduledCode(eggIndex, place)
	end
	local cap = GameService.UnitCap(player)
	local full = #data.Units >= cap
	local needsRelease = full and not (postedCode ~= nil and fitsAfterMerge(data.Units, postedCode :: number, cap))
	local releaseCode = tonumber(opts.release)
	if needsRelease then
		if not releaseCode or count(data.Units, releaseCode) < 1 then
			Notify:FireClient(player, "release", { egg = eggIndex, free = free })
			return false, "NEED_RELEASE"
		end
	end
	busy[player] = true
	local ok, reason = pcall(function()
		local removed: number? = nil
		if needsRelease then
			remove(data.Units, releaseCode :: number, 1)
			removed = releaseCode
		end
		if not free then
			local price = GameConfig.EggPrice(eggIndex, data.EggsBought[egg.Id] or 0)
			data.Coins -= price
			data.EggsBought[egg.Id] = (data.EggsBought[egg.Id] or 0) + 1
			data.LifetimeHatches[egg.Id] = (data.LifetimeHatches[egg.Id] or 0) + 1
			pcall(function()
				AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Sink, "Coins", price, data.Coins, Enum.AnalyticsEconomyTransactionType.Shop.Name, egg.Id)
			end)
		end
		local luck = GameService.LuckMultiplier(player)
		local code: number
		local tier: number
		local mutation: number
		if postedCode then
			code = postedCode
			_, tier, mutation = GameConfig.Decode(code)
		else
			tier = GameConfig.RollTier(rng, eggIndex, luck)
			if opts.minTier and tier < opts.minTier then
				tier = opts.minTier
			end
			mutation = GameConfig.RollMutation(rng, "Hatch", luck)
			code = GameConfig.Encode(eggIndex, tier, mutation)
		end
		table.insert(data.Units, code)
		data.TotalHatched += 1
		if mutation > 0 then
			data.Mutated = (data.Mutated or 0) + 1
		end
		-- Posted hatches do not roll a merge mutation. Free and random hatches still do.
		local mergeRng = if postedCode then nil else rng
		local merges = GameService.ApplyMerges(data.Units, mergeRng, luck)
		for _, m in merges do
			local _, _, fromM = GameConfig.Decode(m[1])
			local _, _, toM = GameConfig.Decode(m[2])
			if mergeRng and toM > fromM then
				data.Mutated = (data.Mutated or 0) + 1
				if toM >= 2 then
					local chance = GameConfig.MergeUpgradeChance(fromM, toM, luck) * 100
					Notify:FireAllClients("announce", { name = player.DisplayName, code = m[2], odds = chance, merged = true })
				end
			end
		end
		data.Merges = (data.Merges or 0) + #merges
		local _, tierNow = GameConfig.Decode(code)
		local have = count(data.Units, code)
		local progress: number? = nil
		if tierNow < GameConfig.MaxMergeTier and have > 0 and have < GameConfig.MergeCount then
			progress = have
		end
		-- index discovery (hatched code + anything created by merges)
		local newCodes = {}
		local function discover(c: number)
			for _, k in { c, c % 100 } do -- a mutated frog also counts for its base Index entry
				if not data.Index[tostring(k)] then
					data.Index[tostring(k)] = true
					if k == c then
						table.insert(newCodes, c)
					end
				end
			end
		end
		discover(code)
		for _, m in merges do
			discover(m[2])
		end
		PlotService.RenderUnits(player, data.Units)
		GameService.Sync(player)
		HatchResult:FireClient(player, code, merges, {
			isNew = table.find(newCodes, code) ~= nil,
			newCodes = newCodes,
			released = if removed then { removed } else {},
			posted = postedCode ~= nil,
			progress = progress,
			odds = if postedCode then nil else GameConfig.OutcomePercent(eggIndex, tier, mutation, luck),
		})
		-- Banner only for a rolled Secret, Crystal, or Glitch. A posted hatch never raises one.
		if not postedCode and (tier == GameConfig.SecretTier or mutation >= 2) then
			Notify:FireAllClients("announce", {
				name = player.DisplayName,
				code = code,
				odds = GameConfig.OutcomePercent(eggIndex, tier, mutation, luck),
			})
		end
	end)
	busy[player] = nil
	if not ok then
		local msg = tostring(reason)
		warn("[GameService] hatch error:", msg)
		return false, msg
	end
	GameService.CheckTutorial(player)
	return true
end

---------------------------------------------------------------- rebirth
-- Coins/eggs reset, permanent multiplier up, plot reset to ONE starter frog (never empty).
function GameService.Rebirth(player: Player, skipCost: boolean?): boolean
	if busy[player] then
		return false
	end
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local cost = GameConfig.RebirthCost(data.Rebirths)
	if not skipCost and data.Coins < cost then
		Notify:FireClient(player, "error", "Need " .. cost .. " coins to rebirth")
		return false
	end
	busy[player] = true
	data.Rebirths += 1
	data.Coins = 0
	data.Carried = 0
	data.EggsBought = {}
	data.Units = { 11 } -- soft-lock guard: always keep a starter frog
	PlotService.ClearPearls(player)
	PlotService.RenderUnits(player, data.Units)
	GameService.Sync(player)
	busy[player] = nil
	local unlocked = nil
	for _, egg in GameConfig.Eggs do
		if egg.RequiredRebirths == data.Rebirths and not egg.Area then
			unlocked = egg.Name
		end
	end
	for _, area in GameConfig.Areas do
		if area.RequiredRebirths == data.Rebirths and not GameService.AreaUnlocked(data, area.Id) then
			unlocked = area.Name .. " gate"
		end
	end
	Notify:FireClient(player, "rebirth", {
		multiplier = GameService.EarningsMultiplier(player),
		unlocked = unlocked,
	})
	pcall(function()
		AnalyticsService:LogProgressionCompleteEvent(player, "Rebirths", data.Rebirths, "Rebirth " .. data.Rebirths)
	end)
	GameService.CheckTutorial(player)
	return true
end

---------------------------------------------------------------- coins / pearls
function GameService.AddCoins(player: Player, amount: number)
	local data = DataService.Get(player)
	if data then
		data.Coins += math.floor(amount)
		GameService.Sync(player)
	end
end

function GameService.AddCarried(player: Player, amount: number)
	local data = DataService.Get(player)
	if data and amount > 0 then
		data.Carried += amount
		data.LifetimePearls = (data.LifetimePearls or 0) + amount
		player:SetAttribute("Carried", data.Carried)
		if data.Tutorial == 1 then
			GameService.CheckTutorial(player)
		end
	end
end

function GameService.Sell(player: Player): number
	local data = DataService.Get(player)
	if not data or data.Carried <= 0 then
		return 0
	end
	local earned = math.floor(data.Carried * GameService.EarningsMultiplier(player))
	data.Carried = 0
	data.Coins += earned
	data.LifetimeCoins = (data.LifetimeCoins or 0) + earned
	GameService.Sync(player)
	pcall(function()
		AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Source, "Coins", earned, data.Coins, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "Sell")
	end)
	Notify:FireClient(player, "sell", earned)
	GameService.CheckTutorial(player)
	return earned
end

---------------------------------------------------------------- daily + offline
function GameService.ClaimDaily(player: Player): boolean
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local claimable, streak = GameService.DailyState(data)
	if not claimable then
		return false
	end
	local reward = GameConfig.DailyRewards[streak]
	local coins = math.floor(math.max(reward.Coins * GameConfig.Multiplier(data.Rebirths), GameService.IncomePerSecond(player) * (reward.Minutes or 0) * 60))
	data.Coins += coins
	data.FreeRareEggs = (data.FreeRareEggs or 0) + (reward.FreeRareEggs or 0)
	data.DailyStreak = streak
	data.LastDailyDay = today()
	GameService.Sync(player)
	Notify:FireClient(player, "daily", { day = streak, coins = coins, freeRare = reward.FreeRareEggs or 0 })
	return true
end

function GameService.GrantOffline(player: Player)
	local data = DataService.Get(player)
	if not data or (data.LastSeen or 0) == 0 then
		return
	end
	local away = math.min(os.time() - data.LastSeen, GameConfig.OfflineMaxSeconds)
	if away < 60 then
		return
	end
	local earned = math.floor(away * GameService.IncomePerSecond(player) * GameConfig.OfflineEfficiency)
	if earned <= 0 then
		return
	end
	data.Coins += earned
	GameService.Sync(player)
	Notify:FireClient(player, "welcome", { seconds = away, coins = earned })
end

---------------------------------------------------------------- upgrade purchase
function GameService.BuyUpgrade(player: Player, id: any): boolean
	if typeof(id) ~= "string" then
		return false
	end
	local u = GameConfig.UpgradeById(id)
	local data = DataService.Get(player)
	if not u or not data or busy[player] then
		return false
	end
	data.Upgrades = data.Upgrades or {}
	local lvl = GameService.UpgradeLevel(data, id)
	if lvl >= u.Max then
		return false
	end
	local cost = GameConfig.UpgradeCost(id, lvl)
	if data.Coins < cost then
		Notify:FireClient(player, "error", "Not enough coins for " .. u.Name)
		return false
	end
	data.Coins -= cost
	data.Upgrades[id] = lvl + 1
	pcall(function()
		AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Sink, "Coins", cost, data.Coins, Enum.AnalyticsEconomyTransactionType.Shop.Name, "Upgrade_" .. id)
	end)
	GameService.Sync(player)
	GameService.ApplyCharacter(player)
	Notify:FireClient(player, "upgrade", { id = id, level = lvl + 1 })
	GameService.CheckQuest(player)
	return true
end

---------------------------------------------------------------- playtime gifts (per visit)
local sessionStart: { [Player]: number } = {}
local giftsClaimed: { [Player]: { [number]: boolean } } = {}

function GameService.StartSession(player: Player)
	if sessionStart[player] then
		return
	end
	sessionStart[player] = os.time()
	giftsClaimed[player] = {}
	player:SetAttribute("GiftStart", sessionStart[player])
	player:SetAttribute("GiftsClaimed", "")
end

-- Studio QA only: pretend the session started `seconds` earlier.
function GameService.StudioShiftSession(player: Player, seconds: number)
	if game:GetService("RunService"):IsStudio() and sessionStart[player] then
		sessionStart[player] -= seconds
		player:SetAttribute("GiftStart", sessionStart[player])
	end
end

function GameService.ClaimGift(player: Player, index: any): boolean
	local i = tonumber(index)
	local gift = i and GameConfig.PlaytimeGifts[i]
	local data = DataService.Get(player)
	local start = sessionStart[player]
	if not gift or not data or not start then
		return false
	end
	local claimed = giftsClaimed[player]
	if claimed[i :: number] or os.time() - start < gift.Minutes * 60 then
		return false
	end
	claimed[i :: number] = true
	local payload: { [string]: any } = { index = i, kind = gift.Kind }
	if gift.Kind == "Coins" then
		local floor = GameConfig.GiftCoinFloor * GameConfig.Multiplier(data.Rebirths)
		local coins = math.floor(math.max(floor, GameService.IncomePerSecond(player) * gift.Seconds))
		data.Coins += coins
		payload.coins = coins
		pcall(function()
			AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Source, "Coins", coins, data.Coins, Enum.AnalyticsEconomyTransactionType.TimedReward.Name, "PlaytimeGift")
		end)
	elseif gift.Kind == "Luck" then
		data.LuckBoostUntil = math.max(os.time(), data.LuckBoostUntil or 0) + gift.LuckMinutes * 60
		payload.minutes = gift.LuckMinutes
	elseif gift.Kind == "FreeEgg" then
		data.FreeRareEggs = (data.FreeRareEggs or 0) + 1
	end
	local list = {}
	for k in claimed do
		table.insert(list, tostring(k))
	end
	player:SetAttribute("GiftsClaimed", table.concat(list, ","))
	GameService.Sync(player)
	Notify:FireClient(player, "gift", payload)
	return true
end

---------------------------------------------------------------- settings
local SETTING_KEYS = { Music = true, Sfx = true, LowFx = true }
function GameService.SetSetting(player: Player, key: any, value: any)
	local data = DataService.Get(player)
	if data and typeof(key) == "string" and SETTING_KEYS[key] and typeof(value) == "boolean" then
		data.Settings[key] = value
		player:SetAttribute("Setting" .. key, value)
	end
end

function GameService.Cleanup(player: Player)
	busy[player] = nil
	sessionStart[player] = nil
	giftsClaimed[player] = nil
end

return GameService
