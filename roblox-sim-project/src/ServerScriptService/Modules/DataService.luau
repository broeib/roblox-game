-- Player save data. Key = "User_" .. UserId (RTBF-compatible), userIds passed on writes.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local STORE_NAME = "MochiFrogs_v1"
local AUTOSAVE_INTERVAL = 60

local DataService = {}
local profiles: { [Player]: any } = {}
local canSave: { [Player]: boolean } = {}
DataService.OnBeforeSave = nil :: ((Player, any) -> ())?

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataService] DataStores unavailable:", result)
	end
end

local function defaultData()
	return {
		Version = 2,
		Coins = GameConfig.StartingCoins,
		Carried = 0,
		EggsBought = {}, -- [eggId] = count this life
		Rebirths = 0,
		Units = { 11 }, -- unit codes; always start with 1 Common Frog
		TotalHatched = 0,
		Merges = 0,
		Index = {}, -- [tostring(code)] = true
		RedeemedCodes = {},
		OwnedSkins = {},
		EquippedSkin = "",
		FreeRareEggs = 0,
		LuckBoostUntil = 0,
		ProcessedReceipts = {},
		Tutorial = 1, -- current onboarding step (#Tutorial + 1 = done)
		DailyStreak = 0,
		LastDailyDay = 0,
		LastSeen = 0,
		LifetimeCoins = 0,
		Settings = { Music = true, Sfx = true, LowFx = false },
		Upgrades = {}, -- [upgradeId] = level (kept through rebirth)
		Buddy = 0, -- 0 = auto (best frog), -1 = hidden, else a unit code
		TradesDone = 0,
		StarterPack = false, -- one-time Starter Pack bought
		Areas = {}, -- [areaId] = true once the gate is opened (kept through rebirth)
	}
end

local function reconcile(data: any)
	local def = defaultData()
	-- v1 -> v2 migration
	if type(data.EggsBought) == "number" then
		data.EggsBought = { Frog = data.EggsBought }
	end
	for k, v in def do
		if data[k] == nil then
			data[k] = v
		end
	end
	for k, v in def.Settings do
		if data.Settings[k] == nil then
			data.Settings[k] = v
		end
	end
	for i, u in data.Units do
		if u < 10 then
			data.Units[i] = GameConfig.Encode(1, u)
		end
	end
	if #data.Units == 0 then
		data.Units = { 11 } -- never soft-lock
	end
	for _, u in data.Units do
		data.Index[tostring(u)] = true
		data.Index[tostring(u % 100)] = true -- base entry for mutated frogs
	end
	if data.Version < 2 and data.TotalHatched > 0 then
		data.Tutorial = math.max(data.Tutorial, data.Rebirths > 0 and #GameConfig.Tutorial + 1 or 4)
	end
	data.Version = 2
	return data
end

local function key(player: Player): string
	return "User_" .. player.UserId
end

function DataService.Load(player: Player)
	local data = nil
	local loaded = false
	if store then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return (store :: DataStore):GetAsync(key(player))
			end)
			if ok then
				data = result
				loaded = true
				break
			end
			warn("[DataService] load attempt", attempt, "failed:", result)
			if string.find(tostring(result), "Studio access to APIs is not allowed", 1, true) then
				break -- Game Settings > Security > Enable Studio Access to API Services
			end
			task.wait(1)
		end
	end
	profiles[player] = reconcile(type(data) == "table" and data or defaultData())
	canSave[player] = loaded -- a failed load never overwrites real data
	return profiles[player]
end

function DataService.Get(player: Player)
	return profiles[player]
end

-- Studio QA only: swap in a brand-new profile that is never saved (tests the new-player flow).
function DataService.StudioFresh(player: Player)
	if not game:GetService("RunService"):IsStudio() then
		return nil
	end
	profiles[player] = reconcile(defaultData())
	canSave[player] = false
	return profiles[player]
end

local function write(player: Player): boolean
	local data = profiles[player]
	if not (store and data and canSave[player]) then
		return false
	end
	data.LastSeen = os.time()
	if DataService.OnBeforeSave then
		pcall(DataService.OnBeforeSave, player, data)
	end
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(key(player), function()
			return data, { player.UserId }
		end)
	end)
	if not ok then
		warn("[DataService] save failed for", player.UserId, err)
	end
	return ok
end

function DataService.Save(player: Player)
	write(player)
end

-- Save immediately and report success (used by ProcessReceipt before granting).
function DataService.SaveNow(player: Player): boolean
	if not (store and profiles[player] and canSave[player]) then
		return profiles[player] ~= nil -- Studio without API access: treat as saved
	end
	return write(player)
end

function DataService.Release(player: Player)
	write(player)
	profiles[player] = nil
	canSave[player] = nil
end

function DataService.Start()
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player in profiles do
				task.spawn(DataService.Save, player)
			end
		end
	end)
	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				DataService.Save(player)
				pending -= 1
			end)
		end
		local t = os.clock()
		while pending > 0 and os.clock() - t < 25 do
			task.wait(0.1)
		end
	end)
end

return DataService
