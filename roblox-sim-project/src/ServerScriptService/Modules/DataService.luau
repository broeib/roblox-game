-- Player save data. Key = "User_" .. UserId (RTBF-compatible), userIds passed on writes.
-- Live servers wrap the profile as { Lock = { JobId, At }, Data = profile }.
-- A second server will not play a profile whose lock is younger than LOCK_LEASE.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local STORE_NAME = "MochiFrogs_v1"
local AUTOSAVE_INTERVAL = 60
local LOCK_LEASE = 180

local DataService = {}
local profiles: { [Player]: any } = {}
local canSave: { [Player]: boolean } = {}
-- "ok" live profile held by this server, "studio" playable without a live lock,
-- "locked" another server holds it, "failed" the load did not succeed.
local profileState: { [Player]: string } = {}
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
		EggsBought = {}, -- [eggId] = count this life (resets on rebirth)
		LifetimeHatches = {}, -- [eggId] = paid hatches ever (posted-hatch schedule; rebirth does not reset)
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
		SuperLuckUntil = 0,
		ProcessedReceipts = {},
		Tutorial = 1, -- current onboarding step (#Tutorial + 1 = done)
		DailyStreak = 0,
		LastDailyDay = 0,
		LastSeen = 0,
		LifetimeCoins = 0,
		Settings = { Music = true, Sfx = true, LowFx = false, FastHatch = false },
		Upgrades = {}, -- [upgradeId] = level (kept through rebirth)
		Buddy = 0, -- 0 = auto (best frog), -1 = hidden, else a unit code
		TradesDone = 0,
		StarterPack = false, -- set if a retired Starter Pack receipt was granted (coins only)
		OneTimeProducts = {}, -- [productKey] = true
		Areas = {}, -- [areaId] = true once the gate is opened (kept through rebirth)
		Sanctuary = {}, -- permanent trophy frog codes (kept through rebirth)
		Locked = {}, -- [tostring(code)] = locked count (protected from auto-release & trade)
		PeakIncomeThisRebirth = 0, -- prevents post-rebirth Coin Pack trap
		GiftDay = 0, -- UTC day for persisted Playtime Gifts
		GiftPlaySeconds = 0, -- accumulated play seconds today
		GiftsClaimed = {}, -- [tostring(index)] = true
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
	if data.StarterPack then
		data.OneTimeProducts.StarterPack = true
	end
	for _, u in data.Units do
		data.Index[tostring(u)] = true
		data.Index[tostring(GameConfig.BaseCode(u))] = true
	end
	for _, u in data.Sanctuary do
		data.Index[tostring(u)] = true
		data.Index[tostring(GameConfig.BaseCode(u))] = true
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

-- Legacy saves are the profile itself. New saves are { Lock, Data }.
-- A pre-lock server that loads a new save treats the whole record as a profile, fills in
-- defaults and writes it back, leaving stale top-level fields beside the real Data. A real
-- legacy profile never has a Data table, so Data always wins.
local function split(stored: any): (any?, any?)
	if type(stored) ~= "table" then
		return nil, nil
	end
	if type(stored.Data) == "table" then
		return stored.Data, stored.Lock
	end
	return stored, nil
end

local function lockHeldByOther(lock: any): boolean
	return type(lock) == "table"
		and lock.JobId ~= game.JobId
		and type(lock.At) == "number"
		and os.time() - lock.At < LOCK_LEASE
end

local function remember(player: Player, data: any, state: string)
	profiles[player] = data
	profileState[player] = state
	canSave[player] = state == "ok"
end

function DataService.IsPlayable(player: Player): boolean
	local state = profileState[player]
	return state == "ok" or state == "studio"
end

function DataService.BlockReason(player: Player): string?
	local state = profileState[player]
	if state == "locked" then
		return "Your Frogs are open on another server. Wait a moment and rejoin."
	elseif state == "failed" then
		return "Your Frogs did not load. Please rejoin."
	end
	return nil
end

local function acquire(player: Player): (any?, string)
	for attempt = 1, 3 do
		local held = false
		local loadedData = nil
		local ok, err = pcall(function()
			return (store :: DataStore):UpdateAsync(key(player), function(old)
				held = false
				local data, lock = split(old)
				if lockHeldByOther(lock) then
					held = true
					return nil
				end
				loadedData = reconcile(type(data) == "table" and data or defaultData())
				return { Lock = { JobId = game.JobId, At = os.time() }, Data = loadedData }, { player.UserId }
			end)
		end)
		if ok and held then
			return nil, "locked"
		end
		if ok and loadedData and not held then
			return loadedData, "ok"
		end
		warn("[DataService] lock attempt", attempt, "failed:", err)
		task.wait(1)
	end
	return nil, "failed"
end

function DataService.Load(player: Player)
	if store and not RunService:IsStudio() then
		local data, state = acquire(player)
		if state == "ok" then
			remember(player, data, "ok")
		else
			remember(player, reconcile(defaultData()), state)
		end
		return profiles[player]
	end

	local data = nil
	local loaded = false
	if store then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return (store :: DataStore):GetAsync(key(player))
			end)
			if ok then
				local profile, lock = split(result)
				data = profile
				loaded = true
				if lockHeldByOther(lock) then
					loaded = false
					player:SetAttribute("ProfileNotice", "Your Frogs are open on another server. This Studio session will not save.")
				end
				break
			end
			warn("[DataService] load attempt", attempt, "failed:", result)
			if string.find(tostring(result), "Studio access to APIs is not allowed", 1, true) then
				break
			end
			task.wait(1)
		end
	end
	-- Studio never takes the live lock. A failed Studio read still lets QA play, unsaved.
	remember(player, reconcile(type(data) == "table" and data or defaultData()), "studio")
	canSave[player] = loaded
	return profiles[player]
end

function DataService.Get(player: Player)
	return profiles[player]
end

-- Studio QA only: swap in a brand-new profile that is never saved (tests the new-player flow).
function DataService.StudioFresh(player: Player)
	if not RunService:IsStudio() then
		return nil
	end
	profiles[player] = reconcile(defaultData())
	canSave[player] = false
	profileState[player] = "studio"
	return profiles[player]
end

local function write(player: Player, clearLock: boolean?): boolean
	local data = profiles[player]
	if not (store and data and canSave[player]) then
		return false
	end
	data.LastSeen = os.time()
	if DataService.OnBeforeSave then
		pcall(DataService.OnBeforeSave, player, data)
	end
	local committed = false
	local lostLock = false
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(key(player), function(old)
			committed = false
			lostLock = false
			local _, lock = split(old)
			if lockHeldByOther(lock) then
				lostLock = true
				return nil
			end
			local newLock = nil
			if not RunService:IsStudio() and not clearLock then
				newLock = { JobId = game.JobId, At = os.time() }
			end
			committed = true
			return { Lock = newLock, Data = data }, { player.UserId }
		end)
	end)
	if not ok then
		warn("[DataService] save failed for", player.UserId, err)
		return false
	end
	if lostLock or not committed then
		warn("[DataService] save refused, lock held elsewhere", player.UserId)
		canSave[player] = false
		profileState[player] = "locked"
		player:SetAttribute("ProfileNotice", "Your Frogs are open on another server. Wait a moment and rejoin.")
		return false
	end
	return true
end

-- False for profiles that never persist (Studio fresh profiles, failed loads, locked elsewhere).
-- Anything that mirrors the profile into another store (leaderboards) must check this first.
function DataService.CanSave(player: Player): boolean
	return canSave[player] == true
end

function DataService.Save(player: Player)
	write(player)
end

-- True only after a write, except in Studio when this session is not allowed to persist.
-- A live profile that cannot save returns false so the receipt stays open.
function DataService.SaveNow(player: Player): boolean
	if not (profiles[player] and DataService.IsPlayable(player)) then
		return false
	end
	if not store or not canSave[player] then
		return RunService:IsStudio()
	end
	return write(player)
end

local releasing: { [Player]: boolean } = {}

function DataService.Release(player: Player)
	if releasing[player] or profiles[player] == nil then
		return
	end
	releasing[player] = true
	if canSave[player] then
		write(player, true)
	end
	profiles[player] = nil
	canSave[player] = nil
	profileState[player] = nil
	releasing[player] = nil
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
				DataService.Release(player)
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
