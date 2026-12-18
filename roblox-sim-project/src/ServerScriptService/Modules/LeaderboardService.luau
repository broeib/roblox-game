-- Global leaderboard: one integer score per player in an OrderedDataStore (key "User_" .. UserId),
-- shown on the in-world board. A second store (RebirthsStoreName) holds plain rebirth counts:
-- register THAT one in Creator Hub for Roblox's Friends/Global player-list tabs, so the
-- tabs show readable numbers instead of the composite score.
-- Score = Rebirths * 1e9 + min(LifetimeCoins / 1000, 1e9 - 1)  (rebirths first, coins break ties)
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local UserService = game:GetService("UserService")
local ServerScriptService = game:GetService("ServerScriptService")

local DataService = require(ServerScriptService.Modules.DataService)

local LeaderboardService = {}
LeaderboardService.StoreName = "MochiFrogs_Leaderboard_v1"
LeaderboardService.RebirthsStoreName = "MochiFrogs_Rebirths_v1"

local REFRESH = 90
local SCALE = 1e9

local store: OrderedDataStore? = nil
local rebirthStore: OrderedDataStore? = nil
pcall(function()
	store = DataStoreService:GetOrderedDataStore(LeaderboardService.StoreName)
	rebirthStore = DataStoreService:GetOrderedDataStore(LeaderboardService.RebirthsStoreName)
end)
local lastRebirthWrite: { [number]: number } = {}

local nameCache: { [number]: string } = {}

function LeaderboardService.Score(data: any): number
	return data.Rebirths * SCALE + math.min(math.floor((data.LifetimeCoins or 0) / 1000), SCALE - 1)
end

function LeaderboardService.Write(player: Player, data: any)
	-- a profile that can't save (Studio QA, locked elsewhere) must not reach the global boards
	if not store or not DataService.CanSave(player) then
		return
	end
	pcall(function()
		(store :: OrderedDataStore):SetAsync("User_" .. player.UserId, LeaderboardService.Score(data))
	end)
	local rebirths = math.floor(data.Rebirths or 0)
	if rebirthStore and lastRebirthWrite[player.UserId] ~= rebirths then
		local ok = pcall(function()
			(rebirthStore :: OrderedDataStore):SetAsync("User_" .. player.UserId, rebirths)
		end)
		if ok then
			lastRebirthWrite[player.UserId] = rebirths
		end
	end
end

local function resolveNames(ids: { number })
	local missing = {}
	for _, id in ids do
		if not nameCache[id] then
			table.insert(missing, id)
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(missing)
	end)
	if ok and infos then
		for _, info in infos do
			nameCache[info.Id] = info.DisplayName
		end
	end
end

local function fetchTop(): { { name: string, rebirths: number, userId: number } }
	local rows = {}
	local ok = false
	if store then
		ok = pcall(function()
			local page = (store :: OrderedDataStore):GetSortedAsync(false, 10):GetCurrentPage()
			local ids = {}
			for _, entry in page do
				local id = tonumber(string.match(entry.key, "%d+")) or 0
				table.insert(ids, id)
				table.insert(rows, { userId = id, rebirths = math.floor(entry.value / SCALE), name = "" })
			end
			resolveNames(ids)
			for _, r in rows do
				r.name = nameCache[r.userId] or ("Player " .. r.userId)
			end
		end)
	end
	if not ok or #rows == 0 then
		-- fallback (Studio without API access / empty store): players in this server
		rows = {}
		for _, p in Players:GetPlayers() do
			local d = DataService.Get(p)
			if d then
				table.insert(rows, { userId = p.UserId, name = p.DisplayName, rebirths = d.Rebirths, score = LeaderboardService.Score(d) })
			end
		end
		table.sort(rows, function(a: any, b: any)
			return a.score > b.score
		end)
	end
	return rows
end

local function render(rows)
	local board = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Leaderboard")
	local list = board and board:FindFirstChild("List", true)
	if not list then
		return
	end
	for i = 1, 10 do
		local row = list:FindFirstChild("Row" .. i)
		if row then
			local r = rows[i]
			local rowAny = row :: any
			-- unfilled ranks stay blank instead of a column of "#8 ---" placeholders
			rowAny.Visible = r ~= nil or i == 1
			rowAny.NameText.Text = r and ("#" .. i .. "  " .. r.name) or "Be the first to rebirth!"
			rowAny.ScoreText.Text = r and (r.rebirths == 1 and "1 Rebirth" or (r.rebirths .. " Rebirths")) or ""
			local medal = i == 1 and Color3.fromRGB(255, 205, 60) or i == 2 and Color3.fromRGB(210, 220, 235) or i == 3 and Color3.fromRGB(230, 150, 90) or nil
			if medal then
				rowAny.NameText.TextColor3 = medal
			end
		end
	end
end

function LeaderboardService.Refresh()
	render(fetchTop())
end

-- Debounced refresh so a rebirth (or join/leave) shows on the board within ~2s instead of up to 90s.
local pending = false
function LeaderboardService.RequestRefresh()
	if pending then
		return
	end
	pending = true
	task.delay(2, function()
		pending = false
		LeaderboardService.Refresh()
	end)
end

function LeaderboardService.Start()
	DataService.OnBeforeSave = LeaderboardService.Write
	local function watch(p: Player)
		p:GetAttributeChangedSignal("Rebirths"):Connect(function()
			local d = DataService.Get(p)
			if d then
				LeaderboardService.Write(p, d)
			end
			LeaderboardService.RequestRefresh()
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		lastRebirthWrite[p.UserId] = nil
		LeaderboardService.RequestRefresh()
	end)
	task.spawn(function()
		task.wait(5)
		while true do
			LeaderboardService.Refresh()
			task.wait(REFRESH)
		end
	end)
end

return LeaderboardService
