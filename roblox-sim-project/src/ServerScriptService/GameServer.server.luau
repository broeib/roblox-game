-- Mochi Frogs server entry point (the ONLY gameplay Script; logic lives in Modules).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DataService = require(ServerScriptService.Modules.DataService)
local PlotService = require(ServerScriptService.Modules.PlotService)
local GameService = require(ServerScriptService.Modules.GameService)
local MonetizationService = require(ServerScriptService.Modules.MonetizationService)
local CodeService = require(ServerScriptService.Modules.CodeService)
local LeaderboardService = require(ServerScriptService.Modules.LeaderboardService)
local TradeService = require(ServerScriptService.Modules.TradeService)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Notify = Remotes.Notify :: RemoteEvent

local sellZone = workspace:WaitForChild("SellRing"):WaitForChild("SellZone") :: BasePart

local ready: { [Player]: boolean } = {}
local lastEggRequest: { [Player]: number } = {}

local function makeLeaderstats(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = ls
	local rb = Instance.new("IntValue")
	rb.Name = "Rebirths"
	rb.Parent = ls
	ls.Parent = player
end

local function teleportToPlot(player: Player)
	local plot = PlotService.Get(player)
	local char = player.Character
	if plot and char then
		char:PivotTo(PlotService.SpawnCFrame(plot))
	end
end

local POND_FULL = "The pond is full. Try another server."

local function startGameplay(player: Player)
	if ready[player] or not player.Parent then
		return
	end
	local blocked = DataService.BlockReason(player)
	if blocked then
		player:SetAttribute("ProfileNotice", blocked)
		Notify:FireClient(player, "error", blocked)
		return
	end
	-- A Studio session that found a live lock already set a notice. Leave that up.
	local existingNotice = player:GetAttribute("ProfileNotice")
	if typeof(existingNotice) ~= "string" or existingNotice == "" then
		player:SetAttribute("ProfileNotice", "")
	end
	local plot = PlotService.Assign(player)
	if not plot then
		player:SetAttribute("ProfileNotice", POND_FULL)
		Notify:FireClient(player, "error", POND_FULL)
		task.delay(5, function()
			if player.Parent and not ready[player] then
				player:Kick(POND_FULL)
			end
		end)
		return
	end
	local data = DataService.Get(player)
	if #data.Units == 0 then
		data.Units = { 11 }
	end
	MonetizationService.SetupPlayer(player) -- passes + policy
	GameService.Sync(player)
	PlotService.RenderUnits(player, data.Units)
	ready[player] = true
	player:SetAttribute("Ready", true)
	teleportToPlot(player)
	GameService.ApplyCharacter(player)
	GameService.StartSession(player)
	GameService.GrantOffline(player)
	GameService.CheckTutorial(player)
end

-- Wait for Presence == Connected (pre-roll ads on mobile) before starting gameplay.
local function whenConnected(player: Player, fn: () -> ())
	local ok, presence = pcall(function()
		return (player :: any).Presence
	end)
	if not ok or presence == nil or presence == Enum.PlayerPresence.Connected then
		fn()
		return
	end
	local conn
	conn = player:GetPropertyChangedSignal("Presence"):Connect(function()
		if (player :: any).Presence == Enum.PlayerPresence.Connected then
			conn:Disconnect()
			fn()
		end
	end)
end

local function onPlayerAdded(player: Player)
	makeLeaderstats(player)
	DataService.Load(player)
	if not player.Parent then
		-- Load may have taken the session lock after PlayerRemoving already ran.
		DataService.Release(player)
		return
	end
	player.CharacterAdded:Connect(function()
		if ready[player] then
			task.defer(teleportToPlot, player)
			task.defer(GameService.ApplyCharacter, player)
		end
	end)
	whenConnected(player, function()
		startGameplay(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayerAdded, p)
end

Players.PlayerRemoving:Connect(function(player)
	ready[player] = nil
	lastEggRequest[player] = nil
	TradeService.Cleanup(player)
	CodeService.Cleanup(player)
	GameService.Cleanup(player)
	PlotService.Release(player)
	DataService.Release(player)
end)

DataService.Start()
MonetizationService.Start()
LeaderboardService.Start();

(Remotes.PromptPurchase :: RemoteEvent).OnServerEvent:Connect(function(player, kind, key)
	if ready[player] then
		MonetizationService.Prompt(player, kind, key)
	end
end);
(Remotes.EquipSkin :: RemoteEvent).OnServerEvent:Connect(function(player, key)
	if ready[player] then
		MonetizationService.EquipSkin(player, key)
	end
end);
(Remotes.RedeemCode :: RemoteFunction).OnServerInvoke = function(player, code)
	if not ready[player] then
		return false, "Still loading, try again"
	end
	return CodeService.Redeem(player, code)
end;
(Remotes.UseFreeEgg :: RemoteEvent).OnServerEvent:Connect(function(player, releaseCode)
	local data = DataService.Get(player)
	if not ready[player] or not data or (data.FreeRareEggs or 0) <= 0 then
		return
	end
	local ok = GameService.Hatch(player, { free = true, minTier = 3, release = tonumber(releaseCode) })
	if ok then
		data.FreeRareEggs -= 1
		GameService.Sync(player)
	end
end);
(Remotes.ClaimDaily :: RemoteEvent).OnServerEvent:Connect(function(player)
	if ready[player] then
		GameService.ClaimDaily(player)
	end
end);
(Remotes.SetSetting :: RemoteEvent).OnServerEvent:Connect(function(player, key, value)
	GameService.SetSetting(player, key, value)
end)

-- Buying eggs: proximity prompt at each pedestal OR the HUD button (mobile-friendly)
local function requestEgg(player: Player, eggIndex: any)
	if not ready[player] then
		return
	end
	local idx = 1
	local release: number? = nil
	if type(eggIndex) == "table" then
		idx = tonumber(eggIndex.egg) or 1
		release = tonumber(eggIndex.release)
	else
		idx = tonumber(eggIndex) or 1
	end
	if not GameConfig.Eggs[idx] then
		return
	end
	local now = os.clock()
	-- Limit successful hatches. A "pick a frog" reply does not count, so the tap that follows can land.
	if now - (lastEggRequest[player] or 0) < 0.35 then
		return
	end
	if GameService.Hatch(player, { egg = idx, release = release }) then
		lastEggRequest[player] = now
	end
end
for i, egg in GameConfig.Eggs do
	local ped = workspace:FindFirstChild(egg.Pedestal)
	local prompt = ped and ped:FindFirstChild("BuyEggPrompt", true)
	if prompt then
		(prompt :: ProximityPrompt).Triggered:Connect(function(player)
			requestEgg(player, i)
		end)
	end
end
(Remotes.BuyEgg :: RemoteEvent).OnServerEvent:Connect(requestEgg);

-- Pond area gates: a prompt on each gate opens the area (server-validated cost + rebirths)
local areasFolder = workspace:WaitForChild("World"):WaitForChild("Areas", 10)
for _, area in GameConfig.Areas do
	local model = areasFolder and areasFolder:FindFirstChild(area.Id)
	local prompt = model and model:FindFirstChild("UnlockPrompt", true)
	if prompt then
		(prompt :: ProximityPrompt).Triggered:Connect(function(player)
			if ready[player] then
				GameService.UnlockArea(player, area.Id)
			end
		end)
	end
end
-- just outside an area's gate, on the bridge (where locked players are sent back to)
local function gateSpot(area: any): CFrame
	local flat = Vector3.new(area.Center.X, 0, area.Center.Z)
	local toHub = -flat.Unit
	local p = area.Center + toHub * (area.Radius + 10) + Vector3.new(0, 4, 0)
	return CFrame.lookAt(p, p + toHub)
end

(Remotes.BuyUpgrade :: RemoteEvent).OnServerEvent:Connect(function(player, id)
	if ready[player] then
		GameService.BuyUpgrade(player, id)
	end
end);
(Remotes.ClaimGift :: RemoteEvent).OnServerEvent:Connect(function(player, index)
	if ready[player] then
		GameService.ClaimGift(player, index)
	end
end);

(Remotes.TradeAction :: RemoteEvent).OnServerEvent:Connect(function(player, action, arg)
	if ready[player] then
		TradeService.Action(player, action, arg)
	end
end);
(Remotes.SetBuddy :: RemoteEvent).OnServerEvent:Connect(function(player, code)
	if ready[player] then
		GameService.SetBuddy(player, code)
	end
end);

(Remotes.RequestRebirth :: RemoteEvent).OnServerEvent:Connect(function(player)
	if ready[player] then
		GameService.Rebirth(player, false)
	end
end)

-- Studio-only QA hook (never exists in live servers)
if RunService:IsStudio() then
	local dbg = Instance.new("BindableFunction")
	dbg.Name = "StudioDebug"
	dbg.OnInvoke = function(userId: number, op: string, arg: any)
		local player = Players:GetPlayerByUserId(userId)
		if not player then
			return "no player"
		end
		local data = DataService.Get(player)
		if op == "coins" then
			GameService.AddCoins(player, arg)
		elseif op == "setUnits" then
			data.Units = arg
			PlotService.RenderUnits(player, data.Units)
			GameService.Sync(player)
		elseif op == "set" then
			for k, v in arg do
				data[k] = v
			end
			GameService.Sync(player)
		elseif op == "hatch" then
			return GameService.Hatch(player, arg)
		elseif op == "rebirth" then
			return GameService.Rebirth(player, arg)
		elseif op == "receipt" then
			local fn = (MonetizationService :: any).TestReceipt
			return fn and fn({ PlayerId = userId, ProductId = arg.product, PurchaseId = arg.id, CurrencySpent = 0, CurrencyType = Enum.CurrencyType.Robux, PlaceIdWherePurchased = game.PlaceId }).Name or "no hook"
		elseif op == "redeem" then
			return CodeService.Redeem(player, arg)
		elseif op == "daily" then
			return GameService.ClaimDaily(player)
		elseif op == "offline" then
			return GameService.GrantOffline(player)
		elseif op == "equip" then
			data.OwnedSkins[arg] = true
			MonetizationService.EquipSkin(player, arg)
		elseif op == "leaderboard" then
			LeaderboardService.Refresh()
		elseif op == "giftskip" then
			GameService.StudioShiftSession(player, arg)
		elseif op == "fresh" then
			local fresh = DataService.StudioFresh(player)
			PlotService.ClearPearls(player)
			PlotService.RenderUnits(player, fresh.Units)
			GameService.Sync(player)
			GameService.CheckTutorial(player)
			teleportToPlot(player)
		elseif op == "trade" then
			-- arg = { action, value } ; lets a QA script drive one side of a trade
			TradeService.Action(player, arg[1], arg[2])
			return TradeService.Debug(player)
		elseif op == "tradeState" then
			return TradeService.Debug(player)
		elseif op == "area" then
			return GameService.UnlockArea(player, arg)
		elseif op == "goto" then
			local a = GameConfig.AreaById(arg)
			if a and player.Character then
				player.Character:PivotTo(CFrame.new(a.Center + Vector3.new(0, 5, -20)))
			end
		elseif op == "data" then
			return game:GetService("HttpService"):JSONEncode(data)
		end
		return true
	end
	dbg.Parent = ServerScriptService
end

-- Heartbeat: frog drops + pearl collection + sell ring + fall recovery (no Touched spam)
local accum = 0
RunService.Heartbeat:Connect(function(dt)
	accum += dt
	if accum < 0.2 then
		return
	end
	accum = 0
	PlotService.TickDrops(os.clock())
	local sellPos = sellZone.Position
	for player in ready do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local autoCollect = player:GetAttribute("AutoCollect") == true
		local pos = hrp and hrp.Position or Vector3.zero
		if hrp or autoCollect then
			local radius = player:GetAttribute("CollectRadius") or GameConfig.CollectRadius
			local got, fx = PlotService.Collect(player, pos, radius, autoCollect)
			if got > 0 then
				GameService.AddCarried(player, got)
				Notify:FireClient(player, "collect", { amount = got, fx = fx })
			end
		end
		if hrp then
			local p = hrp.Position
			local d = p - sellPos
			if d.X * d.X + d.Z * d.Z <= GameConfig.SellRadius ^ 2 and math.abs(d.Y) < 10 then
				GameService.Sell(player)
			end
			-- which pond area they're in (HUD swaps egg tabs; locked areas bounce you back to the gate)
			local area = GameConfig.AreaAt(p)
			if area and not GameService.AreaUnlocked(DataService.Get(player), area.Id) then
				char:PivotTo(gateSpot(area))
				Notify:FireClient(player, "error", "Open the gate to enter " .. area.Name .. "!")
				area = nil
			end
			local areaId = area and area.Id or ""
			if player:GetAttribute("Area") ~= areaId then
				player:SetAttribute("Area", areaId)
			end
			-- fell off the world or swam too far: bring them home (areas reach ~330 studs out)
			if p.Y < -30 or (p.X * p.X + p.Z * p.Z) > 350 * 350 then
				teleportToPlot(player)
			end
		end
	end
end)
