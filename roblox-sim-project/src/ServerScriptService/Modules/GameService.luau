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
GameService.ActiveWorldEvent = nil :: any -- set by WorldEvent loop in GameServer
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

-- Frogs allowed on this player's plot (+3 with Plot Slots pass, +1 at Rebirth 10)
function GameService.UnitCap(player: Player): number
	local data = DataService.Get(player)
	local rb = data and data.Rebirths or 0
	return GameConfig.PlotUnitCap + (if player:GetAttribute("OwnsPlotSlots") then 3 else 0) + GameConfig.RebirthPlotBonus(rb)
end

-- Highest Egg Family unlocked by this player (for FreeRareEgg + Soft-Capped Frog value cap)
function GameService.HighestUnlockedEgg(data: any): number
	local bestIdx, bestMult = 1, GameConfig.Eggs[1].ValueMult
	for i, egg in GameConfig.Eggs do
		if GameService.EggAvailable(data, egg) and egg.ValueMult > bestMult then
			bestIdx, bestMult = i, egg.ValueMult
		end
	end
	return bestIdx
end

function GameService.MaxUnlockedEggMult(data: any): number
	return GameConfig.Eggs[GameService.HighestUnlockedEgg(data)].ValueMult
end

function GameService.SanctuaryBuffs(data: any): (number, number)
	local earn, luck = 0, 0
	for _, code in data.Sanctuary or {} do
		local e, l = GameConfig.SanctuaryBuff(code)
		earn += e
		luck += l
	end
	return earn, luck
end

---------------------------------------------------------------- multipliers
function GameService.IndexStats(data: any): (number, number, number, number)
	local baseN, mutN = 0, 0
	local baseSet: { [string]: boolean } = {}
	for _, code in GameConfig.IndexEntries() do
		local k = tostring(code)
		baseSet[k] = true
		if data.Index[k] then
			baseN += 1
		end
	end
	for k in data.Index do
		if not baseSet[k] then
			local num = tonumber(k)
			if num and num >= 100 then
				mutN += 1
			end
		end
	end
	local total = baseN + mutN
	local mEarn, mLuck = 0, 0
	for _, ms in GameConfig.IndexMilestones do
		if total >= ms.Count then
			mEarn, mLuck = ms.Earnings, ms.Luck
		end
	end
	return baseN, mutN, mEarn, mLuck
end

function GameService.IndexCount(data: any): number
	local baseN = GameService.IndexStats(data)
	return baseN
end

function GameService.LuckMultiplier(player: Player): number
	local data = DataService.Get(player)
	if not data then
		return 1
	end
	local now = os.time()
	local base = 1
	if (data.SuperLuckUntil or 0) > now then
		base = GameConfig.SuperLuckMultiplier
	elseif (data.LuckBoostUntil or 0) > now then
		base = GameConfig.LuckBoostMultiplier
	end
	local _, sanctLuck = GameService.SanctuaryBuffs(data)
	local _, _, _, indexLuck = GameService.IndexStats(data)
	local rbLuck = GameConfig.RebirthMutationLuck(data.Rebirths or 0)
	local ev = GameService.ActiveWorldEvent
	local evLuck = (ev and ev.MutationLuck) or 1
	local charm = GameConfig.UpgradeEffect("Luck", GameService.UpgradeLevel(data, "Luck"))
	return base * (1 + sanctLuck + indexLuck + rbLuck) * evLuck * charm
end

-- Seconds between drops: the Frog Speed upgrade, then the Lantern Pond Landmark.
function GameService.DropInterval(data: any): number
	return GameConfig.DropSeconds(GameService.UpgradeLevel(data, "Drops"), data.Rebirths or 0)
end

function GameService.EarningsMultiplier(player: Player): number
	local data = DataService.Get(player)
	if not data then
		return 1
	end
	local rebirthMult = GameConfig.Multiplier(data.Rebirths)
	local baseN, mutN, mEarn = GameService.IndexStats(data)
	local indexMult = 1 + baseN * GameConfig.IndexBonusPerEntry + mutN * GameConfig.IndexBonusPerMutated + mEarn
	local sanctEarn = GameService.SanctuaryBuffs(data)
	local cash = player:GetAttribute("CashPassMultiplier") or 1
	local value = GameConfig.UpgradeEffect("Value", GameService.UpgradeLevel(data, "Value"))
	local ev = GameService.ActiveWorldEvent
	local evMult = (ev and ev.ValueMult) or 1
	local fountain = if GameConfig.LandmarkOwned("Fountain", data.Rebirths or 0) then 1.1 else 1
	return rebirthMult * indexMult * (1 + sanctEarn) * cash * value * evMult * fountain
end

-- Pearls per second from the Plot, before any Coin multiplier (what a Runaway Pearl is priced from).
function GameService.PearlsPerSecond(player: Player): number
	local data = DataService.Get(player)
	if not data then
		return 0
	end
	local maxEggMult = GameService.MaxUnlockedEggMult(data)
	local total = 0
	for _, code in data.Units do
		total += GameConfig.EffectiveUnitValue(code, maxEggMult)
	end
	return total / GameService.DropInterval(data)
end

function GameService.IncomePerSecond(player: Player): number
	local data = DataService.Get(player)
	if not data then
		return 0
	end
	local maxEggMult = GameService.MaxUnlockedEggMult(data)
	local total = 0
	for _, code in data.Units do
		total += GameConfig.EffectiveUnitValue(code, maxEggMult)
	end
	local interval = GameService.DropInterval(data)
	local rate = total / interval * GameService.EarningsMultiplier(player)
	if rate > (data.PeakIncomeThisRebirth or 0) then
		data.PeakIncomeThisRebirth = rate
	end
	return rate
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
	if b > 0 and (table.find(data.Units, b) or table.find(data.Sanctuary or {}, b)) then
		return b
	end
	local best, bestV = 0, -1
	for _, c in data.Sanctuary or {} do
		local v = GameConfig.UnitValue(c)
		if v > bestV then
			best, bestV = c, v
		end
	end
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
	elseif table.find(data.Units, c) or table.find(data.Sanctuary or {}, c) then
		data.Buddy = c
	else
		return
	end
	player:SetAttribute("Buddy", GameService.BuddyCode(data))
	player:SetAttribute("BuddyHidden", data.Buddy == -1)
end

---------------------------------------------------------------- Frog Manager (Lock, Release, Sanctuary)
local function trimLocked(data: any)
	data.Locked = data.Locked or {}
	local owned: { [number]: number } = {}
	for _, c in data.Units do
		owned[c] = (owned[c] or 0) + 1
	end
	for k, n in pairs(data.Locked) do
		local c = tonumber(k)
		local have = c and owned[c] or 0
		if have <= 0 or n <= 0 then
			data.Locked[k] = nil
		elseif n > have then
			data.Locked[k] = have
		end
	end
end

function GameService.ToggleLock(player: Player, code: any): boolean
	local data = DataService.Get(player)
	local c = tonumber(code)
	if not data or not c or busy[player] then
		return false
	end
	c = math.floor(c)
	local have = count(data.Units, c)
	if have <= 0 then
		return false
	end
	data.Locked = data.Locked or {}
	local k = tostring(c)
	local cur = data.Locked[k] or 0
	if cur > 0 then
		data.Locked[k] = nil
	else
		data.Locked[k] = 1
	end
	GameService.Sync(player)
	return true
end

function GameService.ReleaseFrog(player: Player, code: any): boolean
	local data = DataService.Get(player)
	local c = tonumber(code)
	if not data or not c or busy[player] then
		return false
	end
	c = math.floor(c)
	if #data.Units <= 1 then
		Notify:FireClient(player, "error", "You must keep at least 1 frog on your plot!")
		return false
	end
	local have = count(data.Units, c)
	local locked = (data.Locked and data.Locked[tostring(c)]) or 0
	if have <= locked then
		Notify:FireClient(player, "error", "Unlock this frog before releasing it")
		return false
	end
	remove(data.Units, c, 1)
	trimLocked(data)
	PlotService.RenderUnits(player, data.Units)
	GameService.Sync(player)
	Notify:FireClient(player, "info", "Released " .. GameConfig.UnitName(c))
	return true
end

function GameService.PinSanctuary(player: Player, code: any): boolean
	local data = DataService.Get(player)
	local c = tonumber(code)
	if not data or not c or busy[player] then
		return false
	end
	c = math.floor(c)
	local maxSlots = GameConfig.SanctuarySlots(data.Rebirths or 0)
	if maxSlots <= 0 then
		Notify:FireClient(player, "error", "Rebirth 1 time to unlock your first Sanctuary pedestal!")
		return false
	end
	data.Sanctuary = data.Sanctuary or {}
	if #data.Sanctuary >= maxSlots then
		Notify:FireClient(player, "error", "Sanctuary is full. Tap TROPHY, then SWAP on the trophy to switch.")
		return false
	end
	if #data.Units <= 1 then
		Notify:FireClient(player, "error", "Keep at least 1 active frog on your plot!")
		return false
	end
	if count(data.Units, c) <= 0 then
		return false
	end
	remove(data.Units, c, 1)
	trimLocked(data)
	table.insert(data.Sanctuary, c)
	PlotService.RenderUnits(player, data.Units)
	PlotService.RenderSanctuary(player, data.Sanctuary, maxSlots)
	GameService.Sync(player)
	Notify:FireClient(player, "info", GameConfig.UnitName(c) .. " placed in Sanctuary!")
	return true
end

function GameService.UnpinSanctuary(player: Player, index: any): boolean
	local data = DataService.Get(player)
	local idx = tonumber(index)
	if not data or not idx or busy[player] then
		return false
	end
	idx = math.floor(idx)
	data.Sanctuary = data.Sanctuary or {}
	local c = data.Sanctuary[idx]
	if not c then
		return false
	end
	if #data.Units >= GameService.UnitCap(player) then
		Notify:FireClient(player, "error", "Plot is full. Tap OUT, then SWAP on a frog to switch.")
		return false
	end
	table.remove(data.Sanctuary, idx)
	table.insert(data.Units, c)
	PlotService.RenderUnits(player, data.Units)
	PlotService.RenderSanctuary(player, data.Sanctuary, GameConfig.SanctuarySlots(data.Rebirths or 0))
	GameService.Sync(player)
	Notify:FireClient(player, "info", GameConfig.UnitName(c) .. " moved back to your plot")
	return true
end

-- Trade a plot frog for a trophy. Counts stay the same, so a full plot and a full
-- sanctuary can still switch without releasing a frog.
function GameService.SwapSanctuary(player: Player, payload: any): boolean
	local data = DataService.Get(player)
	if not data or busy[player] or typeof(payload) ~= "table" then
		return false
	end
	local c = tonumber(payload.code)
	local idx = tonumber(payload.index)
	if not c or not idx then
		return false
	end
	c = math.floor(c)
	idx = math.floor(idx)
	data.Sanctuary = data.Sanctuary or {}
	local old = data.Sanctuary[idx]
	if type(old) ~= "number" or count(data.Units, c) <= 0 then
		return false
	end
	remove(data.Units, c, 1)
	trimLocked(data)
	table.insert(data.Units, old)
	data.Sanctuary[idx] = c
	PlotService.RenderUnits(player, data.Units)
	PlotService.RenderSanctuary(player, data.Sanctuary, GameConfig.SanctuarySlots(data.Rebirths or 0))
	GameService.Sync(player)
	Notify:FireClient(player, "info", string.format("Switched %s with %s", GameConfig.UnitName(c), GameConfig.UnitName(old)))
	return true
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
	player:SetAttribute("MaxEggMult", GameService.MaxUnlockedEggMult(data))
	player:SetAttribute("SanctuarySlots", GameConfig.SanctuarySlots(data.Rebirths or 0))
	player:SetAttribute("Sanctuary", table.concat(data.Sanctuary or {}, ","))
	local sanctEarn, sanctLuck = GameService.SanctuaryBuffs(data)
	player:SetAttribute("SanctuaryEarnBonus", math.floor(sanctEarn * 100 + 0.5))
	player:SetAttribute("SanctuaryLuckBonus", math.floor(sanctLuck * 100 + 0.5))
	local lockedList = {}
	for k, n in data.Locked or {} do
		if n > 0 then
			table.insert(lockedList, k .. ":" .. n)
		end
	end
	player:SetAttribute("Locked", table.concat(lockedList, ","))
	player:SetAttribute("MaxHatch", GameConfig.MaxHatchCount(data.Rebirths or 0, player:GetAttribute("OwnsHatch8x") == true))
	player:SetAttribute("AutoHatchUnlocked", GameConfig.AutoHatchUnlocked(data.Rebirths or 0))
	player:SetAttribute("OwnsStarterPack", data.StarterPack == true or (data.OneTimeProducts and data.OneTimeProducts.StarterPack == true))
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
	player:SetAttribute("SuperLuckUntil", data.SuperLuckUntil or 0)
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
	local baseN, mutN = GameService.IndexStats(data)
	player:SetAttribute("IndexCount", baseN)
	player:SetAttribute("IndexMutatedCount", mutN)
	player:SetAttribute("Tutorial", data.Tutorial)
	local claimable, streak = GameService.DailyState(data)
	player:SetAttribute("DailyClaimable", claimable)
	player:SetAttribute("DailyStreak", streak)
	player:SetAttribute("SettingMusic", data.Settings.Music)
	player:SetAttribute("SettingSfx", data.Settings.Sfx)
	player:SetAttribute("SettingLowFx", data.Settings.LowFx)
	player:SetAttribute("SettingFastHatch", data.Settings.FastHatch == true)
	-- Daily-persisted playtime gifts sync
	local gClaimed = {}
	for k, v in data.GiftsClaimed or {} do
		if v then
			table.insert(gClaimed, tostring(k))
		end
	end
	player:SetAttribute("GiftsClaimed", table.concat(gClaimed, ","))
	player:SetAttribute("GiftPlaySeconds", math.floor(data.GiftPlaySeconds or 0))
	for _, u in GameConfig.Upgrades do
		player:SetAttribute("Upgrade" .. u.Id, GameService.UpgradeLevel(data, u.Id))
	end
	player:SetAttribute("CollectRadius", GameConfig.UpgradeEffect("Range", GameService.UpgradeLevel(data, "Range")))
	player:SetAttribute("DropInterval", GameService.DropInterval(data))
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
		if GameConfig.UpgradeUnlocked(u, data.Rebirths or 0) and GameService.UpgradeLevel(data, u.Id) < u.Max then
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

---------------------------------------------------------------- hatching
-- Releases the weakest unlocked frogs until the plot is back at the cap. Lowest effective pearl
-- value goes first; on a tie, the frog with fewer copies goes, so a near-merge pair stays together.
-- Locked frogs never leave. Returns the released codes.
local function releaseWeakest(data: any, cap: number): { number }
	local released: { number } = {}
	local maxEggMult = GameService.MaxUnlockedEggMult(data)
	while #data.Units > cap do
		local have: { [number]: number } = {}
		for _, c in data.Units do
			have[c] = (have[c] or 0) + 1
		end
		local pick: number? = nil
		local pickValue, pickHave = math.huge, math.huge
		for c, n in have do
			local locked = (data.Locked and data.Locked[tostring(c)]) or 0
			if n > locked then
				local v = GameConfig.EffectiveUnitValue(c, maxEggMult)
				if v < pickValue or (v == pickValue and n < pickHave) then
					pick, pickValue, pickHave = c, v, n
				end
			end
		end
		if not pick then
			break
		end
		remove(data.Units, pick, 1)
		table.insert(released, pick)
	end
	return released
end

local function lockedTotal(data: any): number
	local n = 0
	for k, locked in data.Locked or {} do
		n += math.min(locked, count(data.Units, tonumber(k) or -1))
	end
	return n
end

-- opts: { egg: number?, free: boolean?, minTier: number?, release: number?, count: number? }
-- A full plot makes room on its own: the egg hatches (and merges) first, then the weakest unlocked
-- frogs are released until the plot is back at the cap. A frog the player names in opts.release
-- leaves first instead. A plot where every frog is locked refuses the hatch, so nothing is spent.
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
	local cap = GameService.UnitCap(player)
	local full = #data.Units >= cap
	local releaseCode = tonumber(opts.release)
	local manualRelease = full and releaseCode ~= nil and count(data.Units, releaseCode) >= 1
	if full and not manualRelease and lockedTotal(data) >= cap then
		Notify:FireClient(player, "error", "Every frog on your plot is locked. Unlock one in FROGS to make room.")
		return false, "ALL_LOCKED"
	end
	local maxBatch = if opts.free then 1 else GameConfig.MaxHatchCount(data.Rebirths or 0, player:GetAttribute("OwnsHatch8x") == true)
	local wantCount = math.clamp(math.floor(tonumber(opts.count) or 1), 1, maxBatch)
	busy[player] = true
	local ok, reason = pcall(function()
		local removed: number? = nil
		if manualRelease then
			remove(data.Units, releaseCode :: number, 1)
			removed = releaseCode
		end
		local luck = GameService.LuckMultiplier(player)
		local hatchedCodes: { number } = {}
		local totalSpent = 0
		local batch = if free then 1 else wantCount
		for n = 1, batch do
			if not free then
				local price = GameConfig.EggPrice(eggIndex, data.EggsBought[egg.Id] or 0)
				if data.Coins < price then
					if n == 1 then
						error("NO_COINS", 0)
					end
					break
				end
				data.Coins -= price
				totalSpent += price
				data.EggsBought[egg.Id] = (data.EggsBought[egg.Id] or 0) + 1
				data.LifetimeHatches[egg.Id] = (data.LifetimeHatches[egg.Id] or 0) + 1
			end
			local tier = GameConfig.RollTier(rng, eggIndex, luck)
			if opts.minTier and tier < opts.minTier then
				tier = opts.minTier
			end
			local mutation = GameConfig.RollMutation(rng, "Hatch", luck)
			local code = GameConfig.Encode(eggIndex, tier, mutation)
			table.insert(data.Units, code)
			table.insert(hatchedCodes, code)
			data.TotalHatched += 1
			if mutation > 0 then
				data.Mutated = (data.Mutated or 0) + 1
			end
		end
		if totalSpent > 0 then
			pcall(function()
				AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Sink, "Coins", totalSpent, data.Coins, Enum.AnalyticsEconomyTransactionType.Shop.Name, egg.Id)
			end)
		end
		local mergeRng = rng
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
		GameService.AddMerges(player, #merges)
		trimLocked(data)
		local released = if removed then { removed } else {}
		for _, c in releaseWeakest(data, cap) do
			table.insert(released, c)
		end
		trimLocked(data)
		-- index discovery (hatched codes + anything created by merges)
		local newCodes = {}
		local function discover(c: number)
			for _, k in { c, GameConfig.BaseCode(c) } do -- a mutated frog also counts for its base Index entry
				if not data.Index[tostring(k)] then
					data.Index[tostring(k)] = true
					if k == c then
						table.insert(newCodes, c)
					end
				end
			end
		end
		local bestCode = hatchedCodes[1]
		for _, c in hatchedCodes do
			discover(c)
			if GameConfig.UnitValue(c) > GameConfig.UnitValue(bestCode) then
				bestCode = c
			end
			local e, t, mut = GameConfig.Decode(c)
			-- Banner only for a rolled Secret, Crystal, or Glitch.
			if t == GameConfig.SecretTier or mut >= 2 then
				Notify:FireAllClients("announce", {
					name = player.DisplayName,
					code = c,
					odds = GameConfig.OutcomePercent(e, t, mut, luck),
				})
			end
		end
		for _, m in merges do
			discover(m[2])
		end
		local _, bestTier, bestMut = GameConfig.Decode(bestCode)
		local have = count(data.Units, bestCode)
		local progress: number? = nil
		if bestTier < GameConfig.MaxMergeTier and have > 0 and have < GameConfig.MergeCount then
			progress = have
		end
		PlotService.RenderUnits(player, data.Units)
		GameService.Sync(player)
		HatchResult:FireClient(player, bestCode, merges, {
			codes = hatchedCodes,
			isNew = table.find(newCodes, bestCode) ~= nil or #newCodes > 0,
			newCodes = newCodes,
			released = released,
			posted = false,
			progress = progress,
			odds = GameConfig.OutcomePercent(eggIndex, bestTier, bestMut, luck),
		})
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

-- FreeRareEgg always hatches from the player's highest unlocked Egg Family with an elevated min tier.
function GameService.HatchFreeRare(player: Player, releaseCode: number?): boolean
	local data = DataService.Get(player)
	if not data or (data.FreeRareEggs or 0) <= 0 then
		return false
	end
	local bestEgg = GameService.HighestUnlockedEgg(data)
	local minTier = math.clamp(math.max(3, GameConfig.MinTier(bestEgg) + 1), 3, 5)
	local ok = GameService.Hatch(player, { egg = bestEgg, free = true, minTier = minTier, release = releaseCode, count = 1 })
	if ok then
		data.FreeRareEggs -= 1
		GameService.Sync(player)
	end
	return ok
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
	data.Locked = {}
	data.PeakIncomeThisRebirth = 0
	PlotService.ClearPearls(player)
	PlotService.RenderUnits(player, data.Units)
	PlotService.RenderSanctuary(player, data.Sanctuary or {}, GameConfig.SanctuarySlots(data.Rebirths))
	GameService.Sync(player)
	busy[player] = nil
	local entries = GameConfig.RoadEntries(data.Rebirths)
	local unlocked = if #entries > 0 then table.concat(entries, " + ") else nil
	GameService.RefreshLandmarks(player)
	if not unlocked then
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

-- Render Landmarks and celebrate any the player has not seen yet (retroactive for old profiles).
function GameService.RefreshLandmarks(player: Player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local rebirths = data.Rebirths or 0
	PlotService.RenderLandmarks(player, rebirths)
	local seen = data.LandmarksSeen or 0
	local fresh = {}
	local owned = 0
	for _, l in GameConfig.Landmarks do
		if rebirths >= l.Rebirth then
			owned += 1
			if owned > seen then
				table.insert(fresh, { id = l.Id, name = l.Name, effect = l.Effect })
			end
		end
	end
	if owned > seen then
		data.LandmarksSeen = owned
		Notify:FireClient(player, "landmark", fresh)
	end
end

-- Merge Chain: each Merge within the window adds a step; the Pearl bonus holds after the last Merge.
local chains: { [Player]: { steps: number, last: number } } = {}

function GameService.AddMerges(player: Player, n: number)
	local data = DataService.Get(player)
	if n <= 0 or not data then
		return
	end
	local rebirths = data.Rebirths or 0
	local cfg = GameConfig.MergeChainStats(rebirths)
	if rebirths < cfg.Rebirth then
		return
	end
	local now = os.clock()
	local c = chains[player]
	if not c or now - c.last > cfg.Window then
		c = { steps = 0, last = now }
	end
	c.steps = math.min(c.steps + n, cfg.MaxSteps)
	c.last = now
	chains[player] = c
	local bonus = c.steps * cfg.StepBonus
	local untilTime = workspace:GetServerTimeNow() + cfg.Hold
	player:SetAttribute("ChainBonus", bonus)
	player:SetAttribute("ChainSteps", c.steps)
	player:SetAttribute("ChainUntil", untilTime)
	Notify:FireClient(player, "mergeChain", { steps = c.steps, bonus = bonus, untilTime = untilTime })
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

function GameService.Sell(player: Player, areaBonus: number?): number
	local data = DataService.Get(player)
	if not data or data.Carried <= 0 then
		return 0
	end
	local bonus = areaBonus or 1
	local earned = math.floor(data.Carried * GameService.EarningsMultiplier(player) * bonus)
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
	-- ADR 0011: a return never finishes a run for you.
	local cap = math.floor(GameConfig.RebirthCost(data.Rebirths or 0) * GameConfig.OfflineRebirthShare)
	local capped = earned > cap
	earned = math.min(earned, cap)
	if earned <= 0 then
		return
	end
	data.Coins += earned
	GameService.Sync(player)
	Notify:FireClient(player, "welcome", { seconds = away, coins = earned, capped = capped })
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
	if not GameConfig.UpgradeUnlocked(u, data.Rebirths or 0) then
		Notify:FireClient(player, "error", string.format("%s unlocks at Rebirth %d", u.Name, u.RequiredRebirths))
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

---------------------------------------------------------------- playtime gifts (persisted per UTC day)
local function ensureGiftDay(data: any)
	local t = today()
	if data.GiftDay ~= t then
		data.GiftDay = t
		data.GiftPlaySeconds = 0
		data.GiftsClaimed = {}
	end
end

function GameService.StartSession(player: Player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	ensureGiftDay(data)
	player:SetAttribute("GiftStart", os.time() - math.floor(data.GiftPlaySeconds or 0))
	GameService.Sync(player)
end

function GameService.TickPlaytime(player: Player, dt: number)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local prevDay = data.GiftDay
	ensureGiftDay(data)
	data.GiftPlaySeconds = (data.GiftPlaySeconds or 0) + dt
	if prevDay ~= data.GiftDay then
		player:SetAttribute("GiftStart", os.time())
		GameService.Sync(player)
	end
end

-- Studio QA only: pretend the player played `seconds` more today.
function GameService.StudioShiftSession(player: Player, seconds: number)
	local data = DataService.Get(player)
	if game:GetService("RunService"):IsStudio() and data then
		ensureGiftDay(data)
		data.GiftPlaySeconds = (data.GiftPlaySeconds or 0) + seconds
		player:SetAttribute("GiftStart", os.time() - math.floor(data.GiftPlaySeconds))
		GameService.Sync(player)
	end
end

function GameService.ClaimGift(player: Player, index: any): boolean
	local i = tonumber(index)
	local gift = i and GameConfig.PlaytimeGifts[i]
	local data = DataService.Get(player)
	if not gift or not data then
		return false
	end
	ensureGiftDay(data)
	local k = tostring(i)
	if data.GiftsClaimed[k] then
		return false
	end
	if (data.GiftPlaySeconds or 0) < gift.Minutes * 60 then
		-- client clock ran ahead: re-anchor its countdown so the tile shows the real time left
		player:SetAttribute("GiftStart", os.time() - math.floor(data.GiftPlaySeconds or 0))
		return false
	end
	data.GiftsClaimed[k] = true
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
	GameService.Sync(player)
	Notify:FireClient(player, "gift", payload)
	return true
end

---------------------------------------------------------------- settings
local SETTING_KEYS = { Music = true, Sfx = true, LowFx = true, FastHatch = true }
function GameService.SetSetting(player: Player, key: any, value: any)
	local data = DataService.Get(player)
	if data and typeof(key) == "string" and SETTING_KEYS[key] and typeof(value) == "boolean" then
		data.Settings[key] = value
		player:SetAttribute("Setting" .. key, value)
	end
end

function GameService.Cleanup(player: Player)
	busy[player] = nil
	chains[player] = nil
end

return GameService
