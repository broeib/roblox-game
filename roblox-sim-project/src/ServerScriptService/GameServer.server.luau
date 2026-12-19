-- Mochi Frogs server entry point (the ONLY gameplay Script; logic lives in Modules).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DataService = require(ServerScriptService.Modules.DataService)
local RunawayService = require(ServerScriptService.Modules.RunawayService)
local PlotService = require(ServerScriptService.Modules.PlotService)
local GameService = require(ServerScriptService.Modules.GameService)
local MonetizationService = require(ServerScriptService.Modules.MonetizationService)
local CodeService = require(ServerScriptService.Modules.CodeService)
local LeaderboardService = require(ServerScriptService.Modules.LeaderboardService)
local TradeService = require(ServerScriptService.Modules.TradeService)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Notify = Remotes.Notify :: RemoteEvent
local function ensureRemote(name: string): RemoteEvent
	local r = Remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = Remotes
	end
	return r :: RemoteEvent
end
local FrogAction = ensureRemote("FrogAction")
local TeleportRemote = ensureRemote("Teleport")

local sellZone = workspace:WaitForChild("SellRing"):WaitForChild("SellZone") :: BasePart

-- Open sea starts past the furthest pond, with room to walk that island's shore.
-- Derived from GameConfig so a new area cannot strand players inside the old rescue radius.
local function seaLimit(): number
	local edge = 0
	for _, area in GameConfig.Areas do
		local c = area.Center
		local reach = math.sqrt(c.X * c.X + c.Z * c.Z) + (area.Radius or 0)
		if reach > edge then
			edge = reach
		end
	end
	return edge + 80
end
local SEA_LIMIT_SQ = seaLimit() ^ 2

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
	PlotService.RenderSanctuary(player, data.Sanctuary or {}, GameConfig.SanctuarySlots(data.Rebirths or 0))
	RunawayService.Start(player, data.Rebirths or 0)
	ready[player] = true
	player:SetAttribute("Ready", true)
	teleportToPlot(player)
	GameService.ApplyCharacter(player)
	GameService.StartSession(player)
	GameService.GrantOffline(player)
	-- after the welcome-back panel, so a retroactive "Your pond grew!" queues behind it
	GameService.RefreshLandmarks(player)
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
	RunawayService.Stop(player)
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
	if ready[player] then
		GameService.HatchFreeRare(player, tonumber(releaseCode))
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

-- Buying eggs: proximity prompt at each pedestal OR the HUD button (supports 1x/3x/8x multi-hatch)
local function requestEgg(player: Player, eggIndex: any, count: any)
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
	if now - (lastEggRequest[player] or 0) < 0.3 then
		return
	end
	if GameService.Hatch(player, { egg = idx, release = release, count = tonumber(count) or 1 }) then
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

FrogAction.OnServerEvent:Connect(function(player, action, arg)
	if not ready[player] or typeof(action) ~= "string" then
		return
	end
	if action == "lock" then
		GameService.ToggleLock(player, arg)
	elseif action == "release" then
		GameService.ReleaseFrog(player, arg)
	elseif action == "pinSanctuary" then
		GameService.PinSanctuary(player, arg)
	elseif action == "unpinSanctuary" then
		GameService.UnpinSanctuary(player, arg)
	elseif action == "swapSanctuary" then
		GameService.SwapSanctuary(player, arg)
	end
end)

TeleportRemote.OnServerEvent:Connect(function(player, dest)
	if not ready[player] or typeof(dest) ~= "string" then
		return
	end
	local char = player.Character
	if not char then
		return
	end
	if dest == "Plot" then
		teleportToPlot(player)
	elseif dest == "Sell" then
		-- land inside the sell radius so the travel button actually sells (it used to stop 10 studs out)
		char:PivotTo(CFrame.new(sellZone.Position + Vector3.new(0, 3, GameConfig.SellRadius - 1.5), sellZone.Position))
	else
		local area = GameConfig.AreaById(dest)
		local data = DataService.Get(player)
		if area and data then
			if GameService.AreaUnlocked(data, area.Id) then
				char:PivotTo(CFrame.new(area.Center + Vector3.new(0, 5, -18), area.Center))
			else
				-- the travel bar teases the next locked Area: take the player to its gate
				char:PivotTo(gateSpot(area))
				if (data.Rebirths or 0) < (area.RequiredRebirths or 0) then
					Notify:FireClient(player, "error", area.Name .. " opens at Rebirth " .. area.RequiredRebirths .. "!")
				else
					Notify:FireClient(player, "info", "Open the " .. area.Name .. " gate to go in!")
				end
			end
		end
	end
end)

---------------------------------------------------------------- Procedural Area Sell Rings
local areaSellRings: { { area: any, pos: Vector3 } } = {}
do
	local folder = workspace:FindFirstChild("AreaSellRings") or Instance.new("Folder")
	folder.Name = "AreaSellRings"
	folder:ClearAllChildren()
	folder.Parent = workspace
	for _, area in GameConfig.Areas do
		if area.SellPos then
			local pos = area.SellPos
			local ring = Instance.new("Part")
			ring.Name = area.Id .. "SellRing"
			ring.Shape = Enum.PartType.Cylinder
			ring.Size = Vector3.new(0.4, GameConfig.SellRadius * 2, GameConfig.SellRadius * 2)
			ring.Material = Enum.Material.Neon
			ring.Color = area.Color
			ring.Transparency = 0.45
			ring.Anchored = true
			ring.CanCollide = false
			ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))
			ring.Parent = folder
			-- Dark pill sign drawn on top: plain yellow text over the bright neon ring washed out.
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromScale(8, 2.4)
			bb.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
			bb.MaxDistance = 90
			bb.LightInfluence = 0
			bb.AlwaysOnTop = true
			bb.Parent = ring
			local pill = Instance.new("Frame")
			pill.Size = UDim2.fromScale(1, 1)
			pill.BackgroundColor3 = Color3.fromRGB(28, 22, 40)
			pill.BackgroundTransparency = 0.1
			pill.Parent = bb
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = pill
			local border = Instance.new("UIStroke")
			border.Thickness = 3
			border.Color = Color3.fromRGB(255, 205, 60)
			border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			border.Parent = pill
			local tl = Instance.new("TextLabel")
			tl.AnchorPoint = Vector2.new(0.5, 0.5)
			tl.Position = UDim2.fromScale(0.5, 0.5)
			tl.Size = UDim2.fromScale(0.86, 0.72)
			tl.BackgroundTransparency = 1
			tl.Font = Enum.Font.FredokaOne
			tl.TextScaled = true
			tl.TextColor3 = Color3.fromRGB(255, 225, 90)
			tl.Text = string.format("SELL (+%d%%)", math.floor((area.SellBonus - 1) * 100 + 0.5))
			tl.Parent = pill
			local textStroke = Instance.new("UIStroke")
			textStroke.Thickness = 2
			textStroke.Color = Color3.fromRGB(0, 0, 0)
			textStroke.Parent = tl
			table.insert(areaSellRings, { area = area, pos = pos })
		end
	end
end

---------------------------------------------------------------- Server-Wide World Events
local eventPearlsFolder = workspace:FindFirstChild("EventPearls") or Instance.new("Folder")
eventPearlsFolder.Name = "EventPearls"
eventPearlsFolder:ClearAllChildren()
eventPearlsFolder.Parent = workspace

local eventRng = Random.new()
local function clearEventPearls()
	eventPearlsFolder:ClearAllChildren()
end

local function spawnEventPearl(ev: any)
	if #eventPearlsFolder:GetChildren() >= 18 then
		return
	end
	local center = Vector3.new(0, 4.5, 0)
	local radius = 38
	if ev.Area then
		local area = GameConfig.AreaById(ev.Area)
		if area then
			center = area.Center + Vector3.new(0, 0.8, 0)
			radius = area.Radius - 14
		end
	end
	local a = eventRng:NextNumber(0, math.pi * 2)
	local r = eventRng:NextNumber(8, radius)
	local p = Instance.new("Part")
	p.Name = "EventPearl"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(1.8, 1.8, 1.8)
	p.Material = Enum.Material.Neon
	p.Color = ev.Color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = CFrame.new(center + Vector3.new(math.cos(a) * r, 0.9, math.sin(a) * r))
	p.Parent = eventPearlsFolder
end

task.spawn(function()
	local eventIndex = 0
	task.wait(75) -- first event triggers shortly after server boot
	while true do
		eventIndex = (eventIndex % #GameConfig.WorldEvents) + 1
		local ev = GameConfig.WorldEvents[eventIndex]
		local untilTime = os.time() + GameConfig.WorldEventDuration
		GameService.ActiveWorldEvent = ev
		workspace:SetAttribute("WorldEventId", ev.Id)
		workspace:SetAttribute("WorldEventName", ev.Name)
		workspace:SetAttribute("WorldEventDesc", ev.Desc)
		workspace:SetAttribute("WorldEventArea", ev.Area or "")
		workspace:SetAttribute("WorldEventUntil", untilTime)
		for p in ready do
			GameService.Sync(p)
		end
		Notify:FireAllClients("worldEvent", { id = ev.Id, name = ev.Name, desc = ev.Desc, area = ev.Area })
		local endClock = os.clock() + GameConfig.WorldEventDuration
		while os.clock() < endClock do
			spawnEventPearl(ev)
			task.wait(3)
		end
		GameService.ActiveWorldEvent = nil
		workspace:SetAttribute("WorldEventId", "")
		workspace:SetAttribute("WorldEventName", "")
		workspace:SetAttribute("WorldEventDesc", "")
		workspace:SetAttribute("WorldEventArea", "")
		workspace:SetAttribute("WorldEventUntil", 0)
		clearEventPearls()
		for p in ready do
			GameService.Sync(p)
		end
		task.wait(GameConfig.WorldEventInterval)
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
			GameService.RefreshLandmarks(player)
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
		elseif op == "landmarks" then
			-- preview Landmarks at a Rebirth count without touching the profile
			PlotService.RenderLandmarks(player, arg)
		elseif op == "runaway" then
			-- arg = rebirth count to spawn with; spawns one Runaway Pearl now
			return RunawayService.DebugSpawn(player, arg, GameService.PearlsPerSecond(player))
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
	local step = accum -- real elapsed time; a fixed 0.2 drifted behind the client's gift countdown
	accum = 0
	local ev = GameService.ActiveWorldEvent
	PlotService.TickDrops(os.clock(), ev and ev.DropMult or 1)
	local sellPos = sellZone.Position
	for player in ready do
		GameService.TickPlaytime(player, step)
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
		local pdata = DataService.Get(player)
		if pdata then
			RunawayService.Tick(player, hrp, pdata.Rebirths or 0, function()
				return GameService.PearlsPerSecond(player)
			end, GameService.AddCarried)
		end
		if hrp then
			local p = hrp.Position
			-- collect bonus World Event pearls within CollectRadius
			if ev and #eventPearlsFolder:GetChildren() > 0 then
				local r2 = ((player:GetAttribute("CollectRadius") or GameConfig.CollectRadius) + 2) ^ 2
				local maxEggMult = player:GetAttribute("MaxEggMult") or 1
				local evGot = 0
				local evFx = {}
				for _, ep in eventPearlsFolder:GetChildren() do
					local part = ep :: BasePart
					local dp = part.Position - p
					if dp.X * dp.X + dp.Z * dp.Z <= r2 and math.abs(dp.Y) < 10 then
						evGot += 20 * maxEggMult
						table.insert(evFx, { part.Position, part.Color })
						part:Destroy()
					end
				end
				if evGot > 0 then
					GameService.AddCarried(player, evGot)
					Notify:FireClient(player, "collect", { amount = evGot, fx = evFx })
				end
			end
			local d = p - sellPos
			if d.X * d.X + d.Z * d.Z <= GameConfig.SellRadius ^ 2 and math.abs(d.Y) < 10 then
				GameService.Sell(player, 1)
			else
				for _, sr in areaSellRings do
					local sd = p - sr.pos
					if sd.X * sd.X + sd.Z * sd.Z <= GameConfig.SellRadius ^ 2 and math.abs(sd.Y) < 10 then
						if GameService.AreaUnlocked(DataService.Get(player), sr.area.Id) then
							GameService.Sell(player, sr.area.SellBonus)
						end
						break
					end
				end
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
			-- fell off the world or swam past every pond: bring them home
			if p.Y < -30 or (p.X * p.X + p.Z * p.Z) > SEA_LIMIT_SQ then
				teleportToPlot(player)
			end
		end
	end
end)
