-- Runaway Pearls (CONTEXT.md, ADR 0011): a big Pearl a Frog drops while its owner is in the game.
-- It hops around the Plot and pops if nobody catches it in time. Only touching it catches it,
-- inside a fixed radius; Auto-Collect and the Collect Range upgrade never reach it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)

local Notify = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify") :: RemoteEvent

local RunawayService = {}

type Live = { part: BasePart, value: number, golden: boolean, dies: number, alive: boolean }
type State = { nextAt: number, statueAt: number, live: { Live } }

local states: { [Player]: State } = {}
local rng = Random.new()
local NEAR_PLOT = 70 -- studs: closer than this counts as standing on the pond

local function runawayFolder(plot: Model): Folder
	local f = plot:FindFirstChild("Runaway")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Runaway"
		f.Parent = plot
	end
	return f :: Folder
end

local function schedule(rebirths: number): number
	local s = GameConfig.RunawayStats(rebirths)
	return os.clock() + rng:NextNumber(s.IntervalMin, s.IntervalMax)
end

function RunawayService.Start(player: Player, rebirths: number)
	states[player] = {
		-- the first one comes a little sooner so a new session meets the mechanic early
		nextAt = os.clock() + rng:NextNumber(15, 25),
		statueAt = os.clock() + GameConfig.RunawayPearl.StatueInterval,
		live = {},
	}
end

function RunawayService.Stop(player: Player)
	local st = states[player]
	if st then
		for _, l in st.live do
			l.alive = false
			l.part:Destroy()
		end
	end
	states[player] = nil
end

local function makePart(plot: Model, at: Vector3, golden: boolean, bucket: Folder?): BasePart
	local p = Instance.new("Part")
	p.Name = if golden then "GoldenRunawayPearl" else "RunawayPearl"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(2.6, 2.6, 2.6)
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0.35
	p.Color = if golden then Color3.fromRGB(255, 205, 70) else Color3.fromRGB(255, 225, 245)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = CFrame.new(at + Vector3.new(0, 1, 0))
	p:SetAttribute("Golden", golden)
	local glow = Instance.new("PointLight")
	glow.Color = p.Color
	glow.Range = 9
	glow.Brightness = 1.4
	glow.Parent = p
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Color = ColorSequence.new(p.Color, Color3.new(1, 1, 1))
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(0.4, 0.7)
	sparkle.Rate = 18
	sparkle.Speed = NumberRange.new(1, 2.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.LightEmission = 0.7
	sparkle.Parent = p
	-- Far ponds sit outside the stream radius of the Plot, so those pearls live under Workspace.
	p.Parent = bucket or runawayFolder(plot)
	return p
end

-- Keep a hop inside a disc (an unlocked pond). Y is the water-level height of the pearl's feet.
local function clampToDisc(center: Vector3, radius: number, pos: Vector3, y: number): Vector3
	local flat = Vector3.new(pos.X - center.X, 0, pos.Z - center.Z)
	local limit = math.max(radius - 10, 8)
	if flat.Magnitude > limit then
		flat = flat.Unit * limit
	end
	return Vector3.new(center.X + flat.X, y, center.Z + flat.Z)
end

-- Hop to random spots, leaning away from the owner so it reads as running off.
local function hopLoop(player: Player, live: Live, clampPos: (Vector3) -> Vector3)
	local cfg = GameConfig.RunawayPearl
	local half = cfg.HopTime / 2
	while live.alive and os.clock() < live.dies do
		local here = live.part.Position
		local away = Vector3.zero
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local d = here - hrp.Position
			d = Vector3.new(d.X, 0, d.Z)
			if d.Magnitude > 0.1 and d.Magnitude < 16 then
				away = d.Unit
			end
		end
		local a = rng:NextNumber(0, math.pi * 2)
		local dir = (Vector3.new(math.cos(a), 0, math.sin(a)) + away * 1.2)
		dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(1, 0, 0)
		local target = clampPos(here + dir * cfg.HopDistance) + Vector3.new(0, 1, 0)
		local mid = (here + target) / 2 + Vector3.new(0, 2.2, 0)
		local up = TweenService:Create(live.part, TweenInfo.new(half, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(mid) })
		up:Play()
		task.wait(half)
		if not live.alive then
			return
		end
		local down = TweenService:Create(live.part, TweenInfo.new(half, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(target) })
		down:Play()
		task.wait(half + rng:NextNumber(0.05, 0.25))
	end
	if live.alive then
		live.alive = false
		Notify:FireClient(player, "runawayPop", { pos = live.part.Position, golden = live.golden })
		live.part:Destroy()
	end
end

local function spawnOne(player: Player, plot: Model, from: Vector3, value: number, rebirths: number, clampPos: (Vector3) -> Vector3, bucket: Folder?)
	local st = states[player]
	if not st then
		return
	end
	local stats = GameConfig.RunawayStats(rebirths)
	local golden = stats.GoldenChance > 0 and rng:NextNumber() < stats.GoldenChance
	local live: Live = {
		part = makePart(plot, clampPos(from), golden, bucket),
		value = value * stats.ValueMult * (if golden then GameConfig.RunawayPearl.GoldenMult else 1),
		golden = golden,
		dies = os.clock() + stats.Life,
		alive = true,
	}
	table.insert(st.live, live)
	Notify:FireClient(player, "runawaySpawn", { golden = golden, life = stats.Life })
	task.spawn(hopLoop, player, live, clampPos)
end

local function randomFrogPosition(plot: Model): Vector3?
	local units = plot:FindFirstChild("Units")
	local list = units and units:GetChildren() or {}
	if #list == 0 then
		return nil
	end
	return (list[rng:NextInteger(1, #list)] :: Model):GetPivot().Position
end

-- Called from the server heartbeat for each ready player.
-- pearlsPerSecond is the Plot's Pearl output before Coin multipliers; payout is Carried Pearls.
function RunawayService.Tick(player: Player, hrp: BasePart?, rebirths: number, pearlsPerSecond: () -> number, addCarried: (Player, number) -> ())
	local st = states[player]
	local plot = PlotService.Get(player)
	if not st or not plot then
		return
	end
	local now = os.clock()
	local cfg = GameConfig.RunawayPearl

	-- catch: touching only, fixed radius
	if hrp then
		local p = hrp.Position
		for i = #st.live, 1, -1 do
			local l = st.live[i]
			if not l.alive then
				table.remove(st.live, i)
			else
				local d = l.part.Position - p
				if d.X * d.X + d.Z * d.Z <= cfg.CatchRadius * cfg.CatchRadius and math.abs(d.Y) < 8 then
					l.alive = false
					table.remove(st.live, i)
					local pos = l.part.Position
					l.part:Destroy()
					local stats = GameConfig.RunawayStats(rebirths)
					local amount = math.floor(l.value)
					addCarried(player, amount)
					local shower = 0
					if stats.Shower then
						-- the shower is extra: half the pearl's value again, scattered as Pearls to sweep up
						shower = math.floor(l.value * 0.5)
						PlotService.ScatterPearls(player, pos, cfg.ShowerPearls, shower)
					end
					Notify:FireClient(player, "runawayCatch", { amount = amount, pos = pos, golden = l.golden, shower = shower })
				end
			end
		end
	end

	-- Spawn while the owner is at their pond, or standing in an unlocked area.
	-- Anywhere else (the path, the hub, a locked gate) pushes the timers forward so nothing piles up.
	local floor = plot:FindFirstChild("PlotFloor") :: BasePart?
	local nearPlot = hrp ~= nil and floor ~= nil and (hrp.Position - floor.Position).Magnitude <= NEAR_PLOT
	local area = if hrp and not nearPlot then GameConfig.AreaAt(hrp.Position) else nil
	local data = if area then DataService.Get(player) else nil
	local inArea = area ~= nil and data ~= nil and data.Areas ~= nil and data.Areas[area.Id] == true
	local plotClamp = function(pos: Vector3): Vector3
		return PlotService.ClampToPlot(plot, pos, 3)
	end
	if not nearPlot and not inArea then
		st.nextAt = math.max(st.nextAt, now + 5)
		st.statueAt = math.max(st.statueAt, now + 5)
		return
	end
	if now >= st.nextAt then
		st.nextAt = schedule(rebirths)
		local from = if inArea and hrp then hrp.Position else randomFrogPosition(plot)
		local clampPos = plotClamp
		local bucket: Folder? = nil
		if inArea and area then
			local pond = area
			bucket = PlotService.LooseFolder(player)
			clampPos = function(pos: Vector3): Vector3
				return clampToDisc(pond.Center, pond.Radius, pos, 2)
			end
		end
		if from then
			spawnOne(player, plot, from, pearlsPerSecond() * cfg.IncomeSeconds, rebirths, clampPos, bucket)
		end
	end
	-- The statue stands on the Plot, so it only spits while the owner is there.
	if not nearPlot then
		st.statueAt = math.max(st.statueAt, now + 5)
		return
	end
	local stats = GameConfig.RunawayStats(rebirths)
	if GameConfig.LandmarkOwned("Statue", rebirths) and now >= st.statueAt then
		st.statueAt = now + stats.StatueInterval
		local statue = plot:FindFirstChild("Landmarks") and (plot :: any).Landmarks:FindFirstChild("Statue")
		local mouth = statue and statue:FindFirstChild("Mouth", true) :: Attachment?
		local from = if mouth then mouth.WorldPosition else randomFrogPosition(plot)
		if from then
			local value = pearlsPerSecond() * cfg.StatueIncomeSeconds
			Notify:FireClient(player, "statueBurst", { pos = from })
			for k = 1, stats.StatueBurst do
				task.delay((k - 1) * 0.35, function()
					if states[player] then
						spawnOne(player, plot, from + Vector3.new(rng:NextNumber(-3, 3), 0, -3 - k), value, rebirths, plotClamp)
					end
				end)
			end
		end
	end
end

-- Studio QA only (called from the StudioDebug hook).
function RunawayService.DebugSpawn(player: Player, rebirths: number, pearlsPerSecond: number): boolean
	local plot = PlotService.Get(player)
	local from = plot and randomFrogPosition(plot)
	if not plot or not from then
		return false
	end
	spawnOne(player, plot, from, pearlsPerSecond * GameConfig.RunawayPearl.IncomeSeconds, rebirths, function(pos: Vector3): Vector3
		return PlotService.ClampToPlot(plot, pos, 3)
	end)
	return true
end

return RunawayService
