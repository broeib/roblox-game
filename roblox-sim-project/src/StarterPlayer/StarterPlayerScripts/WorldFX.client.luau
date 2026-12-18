-- Mochi Frogs client-side world juice: frog hops, pearl bob + fly-to-player, spinning eggs,
-- per-player pedestal signs, quest guide beam, sell-ring pulse, camera-aware frog fading, highlight
-- budget and floating-label declutter. Purely cosmetic (server stays authoritative).
-- Every part is remembered at its server CFrame and moved with workspace:BulkMoveTo, so it is
-- streaming-safe (parts that stream in later are picked up via DescendantAdded).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local COIN_ICON = "rbxassetid://125792202413001" -- same painted frog coin as the HUD
local Notify = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify") :: RemoteEvent

local player = Players.LocalPlayer
local Plots = workspace:WaitForChild("Plots")

local HOP_TIME = 0.42
local function lowFx(): boolean
	return player:GetAttribute("SettingLowFx") == true
end
local audioOutput = SoundService:FindFirstChildOfClass("AudioDeviceOutput") or Instance.new("AudioDeviceOutput")
audioOutput.Parent = SoundService
local function playSfx(id: string, speed: number?, volume: number?)
	if player:GetAttribute("SettingSfx") == false then
		return
	end
	local ap = Instance.new("AudioPlayer")
	ap.Asset = id
	ap.PlaybackSpeed = speed or 1
	ap.Volume = volume or 0.6
	local w = Instance.new("Wire")
	w.SourceInstance = ap
	w.TargetInstance = audioOutput
	w.Parent = ap
	ap.Parent = SoundService
	ap:Play()
	task.delay(3, function()
		ap:Destroy()
	end)
end
local function abbreviate(n: number): string
	n = math.floor(n)
	local units = { "", "K", "M", "B", "T", "Qd", "Qn" }
	local i, v = 1, n
	while math.abs(v) >= 1000 and i < #units do
		v /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(n)
	end
	return string.format(v < 10 and "%.2f%s" or (v < 100 and "%.1f%s" or "%.0f%s"), v, units[i])
end

---------------------------------------------------------------- generic "rig": a group of parts moved as one around a base point
type Rig = {
	parts: { BasePart },
	orig: { [BasePart]: CFrame },
	base: Vector3,
	height: number,
	nextHop: number,
	hopStart: number?,
	yawAmp: number,
	alive: boolean,
}

local function newRig(root: Instance, base: Vector3, height: number): Rig
	local rig: Rig = {
		parts = {},
		orig = {},
		base = base,
		height = height,
		nextHop = os.clock() + math.random() * 3,
		hopStart = nil,
		yawAmp = (math.random() - 0.5) * 0.7,
		alive = true,
	}
	local function add(d: Instance)
		if d:IsA("BasePart") and not rig.orig[d] then
			rig.orig[d] = d.CFrame
			table.insert(rig.parts, d)
		end
	end
	if root:IsA("BasePart") then
		add(root)
	end
	for _, d in root:GetDescendants() do
		add(d)
	end
	root.DescendantAdded:Connect(add)
	root.DescendantRemoving:Connect(function(d)
		if rig.orig[d :: any] then
			rig.orig[d :: any] = nil
			local i = table.find(rig.parts, d :: any)
			if i then
				table.remove(rig.parts, i)
			end
		end
	end)
	root.AncestryChanged:Connect(function(_, parent)
		if not parent then
			rig.alive = false
		end
	end)
	return rig
end

local moveParts: { BasePart } = {}
local moveCFs: { CFrame } = {}
local function push(rig: Rig, xf: CFrame?)
	for _, p in rig.parts do
		table.insert(moveParts, p)
		table.insert(moveCFs, xf and xf * rig.orig[p] or rig.orig[p])
	end
end

---------------------------------------------------------------- frogs (every plot) + the hub statue
local frogs: { [Instance]: Rig } = {}
local function trackFrog(m: Instance, heightMul: number?)
	if not m:IsA("Model") or frogs[m] then
		return
	end
	local size = m:GetExtentsSize()
	local rig = newRig(m, m:GetPivot().Position, math.clamp(size.Y * 0.32, 0.6, 3) * (heightMul or 1))
	frogs[m] = rig
end

local pearls: { [Instance]: Rig } = {}
local function trackPearl(p: Instance)
	if p:IsA("BasePart") and not pearls[p] then
		local rig = newRig(p, p.Position, 0.25)
		rig.yawAmp = math.random() * math.pi * 2 -- phase
		pearls[p] = rig
	end
end

local function watchFolder(folder: Instance, fn: (Instance) -> ())
	for _, c in folder:GetChildren() do
		fn(c)
	end
	folder.ChildAdded:Connect(fn)
end
local function watchPlot(plot: Instance)
	local function onChild(c: Instance)
		if c.Name == "Units" then
			watchFolder(c, function(m)
				task.defer(trackFrog, m) -- let the model's children arrive first
			end)
		elseif c.Name == "Pearls" then
			watchFolder(c, trackPearl)
		end
	end
	for _, c in plot:GetChildren() do
		onChild(c)
	end
	plot.ChildAdded:Connect(onChild)
end
watchFolder(Plots, watchPlot)

task.spawn(function()
	local world = workspace:WaitForChild("World")
	local statue = world:WaitForChild("MochiStatue", 30)
	local frog = statue and statue:WaitForChild("Frog", 30)
	if frog then
		trackFrog(frog, 0.6)
		frogs[frog].nextHop = os.clock() + 1
	end
end)

---------------------------------------------------------------- eggs: spin + bob, and per-player price/lock signs
type EggFx = { rig: Rig?, folder: Instance?, center: Vector3 }
local eggs: { EggFx } = {}
local function bindEgg(i: number)
	local def = GameConfig.Eggs[i]
	local folder = workspace:WaitForChild(def.Pedestal, 60)
	if not folder then
		return
	end
	local display = folder:WaitForChild("EggDisplay", 60) :: BasePart?
	if not display then
		return
	end
	local rig = newRig(display, display.Position, 0.5)
	local function addSpot(c: Instance)
		if c:IsA("BasePart") and c.Name == "Spot" and not rig.orig[c] then
			rig.orig[c] = c.CFrame
			table.insert(rig.parts, c)
		end
	end
	for _, c in folder:GetChildren() do
		addSpot(c)
	end
	folder.ChildAdded:Connect(addSpot)
	eggs[i] = { rig = rig, folder = folder, center = display.Position }
end
for i in GameConfig.Eggs do
	task.spawn(bindEgg, i)
end

-- frog-coin icon hugging the left edge of a centred, TextScaled price label
local function coinIconFor(price: TextLabel): ImageLabel
	local icon = price:FindFirstChild("CoinIcon") :: ImageLabel?
	if icon then
		return icon
	end
	local img = Instance.new("ImageLabel")
	img.Name = "CoinIcon"
	img.Image = COIN_ICON
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.SizeConstraint = Enum.SizeConstraint.RelativeYY
	img.Size = UDim2.fromScale(1, 1)
	img.AnchorPoint = Vector2.new(1, 0.5)
	img.Parent = price
	local function place()
		img.Position = UDim2.new(0.5, -price.TextBounds.X / 2 - 4, 0.5, 0)
	end
	price:GetPropertyChangedSignal("TextBounds"):Connect(place)
	place()
	return img
end

local function refreshSigns()
	local rebirths = player:GetAttribute("Rebirths") or 0
	local coins = player:GetAttribute("Coins") or 0
	local areas = "," .. (player:GetAttribute("Areas") or "") .. ","
	for i, def in GameConfig.Eggs do
		local folder = workspace:FindFirstChild(def.Pedestal)
		local display = folder and folder:FindFirstChild("EggDisplay")
		if display then
			local sign = display:FindFirstChild("Sign")
			local title = sign and sign:FindFirstChild("Title") :: TextLabel?
			if title then
				title.Text = string.upper(def.Name)
			end
			local price = sign and sign:FindFirstChild("Price") :: TextLabel?
			local prompt = display:FindFirstChild("BuyEggPrompt") :: ProximityPrompt?
			local locked = rebirths < def.RequiredRebirths
			local area = def.Area and GameConfig.AreaById(def.Area)
			local gateShut = area ~= nil and not string.find(areas, "," .. def.Area .. ",", 1, true)
			local lockText = if locked then "Rebirth " .. def.RequiredRebirths else "Open " .. (area and area.Name or "area")
			locked = locked or gateShut
			local cost = player:GetAttribute("EggPrice" .. i) or def.BasePrice
			if price then
				local icon = coinIconFor(price)
				if locked then
					price.Text = "LOCKED - " .. lockText
					price.TextColor3 = Color3.fromRGB(200, 195, 210)
				else
					price.Text = abbreviate(cost)
					price.TextColor3 = coins >= cost and Color3.fromRGB(120, 255, 130) or Color3.fromRGB(255, 215, 60)
				end
				icon.Visible = not locked
			end
			if prompt then
				prompt.ActionText = locked and (lockText .. " to unlock") or ("Buy for " .. abbreviate(cost) .. " coins")
			end
		end
	end
end
local signAttrs = { "Rebirths", "Coins", "Areas" }
for i in GameConfig.Eggs do
	table.insert(signAttrs, "EggPrice" .. i)
end
for _, a in signAttrs do
	player:GetAttributeChangedSignal(a):Connect(refreshSigns)
end
task.spawn(function()
	while true do
		refreshSigns()
		task.wait(5)
	end
end)

---------------------------------------------------------------- quest guide beam
local beamHolder = Instance.new("Folder")
beamHolder.Name = "QuestGuide"
beamHolder.Parent = workspace
local targetPart = Instance.new("Part")
targetPart.Name = "QuestTarget"
targetPart.Anchored = true
targetPart.CanCollide = false
targetPart.CanQuery = false
targetPart.CanTouch = false
targetPart.Transparency = 1
targetPart.Size = Vector3.one
targetPart.Parent = beamHolder
local att1 = Instance.new("Attachment")
att1.Axis = Vector3.yAxis
att1.SecondaryAxis = Vector3.xAxis
att1.Parent = targetPart
local beam = Instance.new("Beam")
beam.Attachment1 = att1
-- solid, saturated ground trail (a faint sparkle texture was invisible in daylight + bloom)
beam.Width0 = 1.6
beam.Width1 = 1.6
beam.FaceCamera = true
beam.Segments = 24
beam.CurveSize0 = 2
beam.CurveSize1 = -2
beam.LightEmission = 0
beam.LightInfluence = 0
beam.Color = ColorSequence.new(Color3.fromRGB(60, 230, 110), Color3.fromRGB(255, 210, 60))
beam.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.06, 0.1),
	NumberSequenceKeypoint.new(0.94, 0.1),
	NumberSequenceKeypoint.new(1, 1),
})
beam.Enabled = false
beam.Parent = targetPart
local marker = Instance.new("BillboardGui")
marker.Size = UDim2.fromOffset(70, 70)
marker.AlwaysOnTop = true
marker.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
marker.Enabled = false
marker.Parent = targetPart
local arrow = Instance.new("TextLabel")
arrow.BackgroundTransparency = 1
arrow.Size = UDim2.fromScale(1, 1)
arrow.Font = Enum.Font.FredokaOne
arrow.TextScaled = true
arrow.Text = "V"
arrow.TextColor3 = Color3.fromRGB(120, 255, 140)
local arrowStroke = Instance.new("UIStroke")
arrowStroke.Thickness = 4
arrowStroke.Color = Color3.fromRGB(40, 25, 50)
arrowStroke.Parent = arrow
arrow.Parent = marker

local function questTarget(): Vector3?
	local step = GameConfig.Tutorial[player:GetAttribute("Tutorial") or 1]
	if not step or not step.Target then
		return nil
	end
	if step.Target == "Plot" then
		local plot = Plots:FindFirstChild(player:GetAttribute("PlotName") or "")
		local pearlsFolder = plot and plot:FindFirstChild("Pearls")
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if pearlsFolder and hrp then
			local best, bestD = nil, math.huge
			for _, p in pearlsFolder:GetChildren() do
				if p:IsA("BasePart") then
					local d = (p.Position - hrp.Position).Magnitude
					if d < bestD then
						best, bestD = p, d
					end
				end
			end
			if best then
				return (best :: BasePart).Position
			end
		end
		local floor = plot and plot:FindFirstChild("PlotFloor", true) :: BasePart?
		return floor and floor.Position + Vector3.new(0, 1, 0)
	elseif step.Target == "SellRing" then
		local ring = workspace:FindFirstChild("SellRing")
		local zone = ring and ring:FindFirstChild("SellZone") :: BasePart?
		return zone and Vector3.new(zone.Position.X, zone.Position.Y - zone.Size.Y / 2 + 1, zone.Position.Z)
	else
		local ped = workspace:FindFirstChild(step.Target)
		local disp = ped and ped:FindFirstChild("EggDisplay") :: BasePart?
		return disp and disp.Position
	end
end

---------------------------------------------------------------- pearl fly-to-player
local fxFolder = Instance.new("Folder")
fxFolder.Name = "ClientFx"
fxFolder.Parent = workspace

type Flyer = { part: BasePart, from: Vector3, side: Vector3, arcH: number, t0: number }
local flyers: { Flyer } = {}

type SellCoin = { part: BasePart, origin: Vector3, spread: Vector3, peak: number, spin: number, t0: number, dur: number }
local sellCoins: { SellCoin } = {}

local function spawnRing(pos: Vector3, color: Color3, maxDiam: number, duration: number)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.24, 1.2, 1.2)
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.2
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi * 0.5)
	ring.Parent = fxFolder
	local tw = TweenService:Create(
		ring,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.06, maxDiam, maxDiam), Transparency = 1 }
	)
	tw.Completed:Once(function()
		ring:Destroy()
	end)
	tw:Play()
end

local function spawnBurstParticles(
	pos: Vector3,
	color: Color3,
	count: number,
	speedMin: number,
	speedMax: number,
	sizeStart: number,
	sizeEnd: number,
	lightEmission: number,
	lifeMax: number
)
	local anchor = Instance.new("Part")
	anchor.Size = Vector3.one * 0.2
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Position = pos
	anchor.Parent = fxFolder

	local em = Instance.new("ParticleEmitter")
	em.Rate = 0
	em.Color = ColorSequence.new(color)
	em.LightEmission = lightEmission
	em.Lifetime = NumberRange.new(lifeMax * 0.55, lifeMax)
	em.Speed = NumberRange.new(speedMin, speedMax)
	em.SpreadAngle = Vector2.new(180, 180)
	em.Drag = 4.5
	em.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeStart),
		NumberSequenceKeypoint.new(1, sizeEnd),
	})
	em.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	em.Parent = anchor
	em:Emit(count)
	task.delay(lifeMax + 0.35, function()
		anchor:Destroy()
	end)
end

---------------------------------------------------------------- runaway pearls (local player's plot)
type RunawayTag = { bb: BillboardGui, phase: number }
local runawayTags: { [BasePart]: RunawayTag } = {}
local runawayConns: { RBXScriptConnection } = {}

local function decorateRunawayPearl(inst: Instance)
	if not inst:IsA("BasePart") or inst:FindFirstChild("RunawayBang") then
		return
	end
	local isGolden = inst:GetAttribute("Golden") == true or inst.Name == "GoldenRunawayPearl"

	local bb = Instance.new("BillboardGui")
	bb.Name = "RunawayBang"
	-- not AlwaysOnTop: in playtests an AlwaysOnTop badge here never drew; it floats above the pearl anyway
	bb.AlwaysOnTop = false
	-- sized in studs (with a pixel floor) so it reads at the pearl's scale instead of a speck
	bb.Size = UDim2.new(1.8, 22, 1.8, 22)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 140
	bb.LightInfluence = 0
	bb.Parent = inst

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 0
	lbl.BackgroundColor3 = if isGolden then Color3.fromRGB(255, 170, 30) else Color3.fromRGB(255, 95, 160)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = lbl
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.Text = "!"
	lbl.TextColor3 = Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = if isGolden then Color3.fromRGB(110, 65, 10) else Color3.fromRGB(50, 30, 80)
	stroke.Parent = lbl
	lbl.Parent = bb

	local hl = Instance.new("Highlight")
	hl.Name = "RunawayOutline"
	hl.FillTransparency = 0.85
	hl.FillColor = if isGolden then Color3.fromRGB(255, 215, 70) else Color3.fromRGB(160, 235, 255)
	hl.OutlineColor = if isGolden then Color3.fromRGB(255, 170, 30) else Color3.fromRGB(255, 95, 160)
	hl.OutlineTransparency = 0.2
	hl.Parent = inst

	runawayTags[inst] = { bb = bb, phase = math.random() * math.pi * 2 }
end

local function rebindRunaway()
	for _, conn in runawayConns do
		conn:Disconnect()
	end
	table.clear(runawayConns)
	for part, tag in runawayTags do
		if tag.bb.Parent then
			tag.bb:Destroy()
		end
		local hl = part:FindFirstChild("RunawayOutline")
		if hl then
			hl:Destroy()
		end
		runawayTags[part] = nil
	end

	local function bindLooseFolder(folder: Instance)
		for _, c in folder:GetChildren() do
			if c.Name == "Pearl" then
				trackPearl(c)
			else
				decorateRunawayPearl(c)
			end
		end
		table.insert(
			runawayConns,
			folder.ChildAdded:Connect(function(c)
				if c.Name == "Pearl" then
					trackPearl(c)
				else
					decorateRunawayPearl(c)
				end
			end)
		)
	end

	local looseRoot = workspace:FindFirstChild("LoosePearls")
	local looseName = tostring(player.UserId)
	local function bindLooseRoot(root: Instance)
		local mine = root:FindFirstChild(looseName)
		if mine then
			bindLooseFolder(mine)
		end
		table.insert(
			runawayConns,
			root.ChildAdded:Connect(function(c)
				if c.Name == looseName then
					bindLooseFolder(c)
				end
			end)
		)
	end
	if looseRoot then
		bindLooseRoot(looseRoot)
	else
		table.insert(
			runawayConns,
			workspace.ChildAdded:Connect(function(c)
				if c.Name == "LoosePearls" then
					bindLooseRoot(c)
				end
			end)
		)
	end

	local plotName = player:GetAttribute("PlotName")
	if type(plotName) ~= "string" or plotName == "" then
		return
	end

	local function bindRunawayFolder(folder: Instance)
		for _, c in folder:GetChildren() do
			decorateRunawayPearl(c)
		end
		table.insert(runawayConns, folder.ChildAdded:Connect(decorateRunawayPearl))
	end

	local function bindOwnPlot(plot: Instance)
		local existing = plot:FindFirstChild("Runaway")
		if existing then
			bindRunawayFolder(existing)
		end
		table.insert(
			runawayConns,
			plot.ChildAdded:Connect(function(c)
				if c.Name == "Runaway" then
					bindRunawayFolder(c)
				end
			end)
		)
	end

	local plot = Plots:FindFirstChild(plotName)
	if plot then
		bindOwnPlot(plot)
	end
	table.insert(
		runawayConns,
		Plots.ChildAdded:Connect(function(c)
			if c.Name == plotName then
				bindOwnPlot(c)
			end
		end)
	)
end
rebindRunaway()
player:GetAttributeChangedSignal("PlotName"):Connect(rebindRunaway)


Notify.OnClientEvent:Connect(function(kind: string, payload: any)
	-- collect and sell sounds (with their rising pitch) live in HudController; this is visuals only
	if kind == "collect" then
		local now = os.clock()
		if type(payload) ~= "table" or type(payload.fx) ~= "table" or lowFx() then
			return
		end
		for _, e in payload.fx do
			local pos, color = e[1], e[2]
			if typeof(pos) == "Vector3" then
				local p = Instance.new("Part")
				p.Shape = Enum.PartType.Ball
				p.Size = Vector3.one * 0.9
				p.Material = Enum.Material.Neon
				p.Color = typeof(color) == "Color3" and color or Color3.fromRGB(150, 230, 255)
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.Position = pos
				p.Parent = fxFolder
				local angle = math.random() * math.pi * 2
				local side = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (1.2 + math.random() * 1.4)
				table.insert(flyers, {
					part = p,
					from = pos,
					side = side,
					arcH = 2.4 + math.random() * 1.4,
					t0 = now + math.random() * 0.07,
				})
			end
		end
	elseif kind == "sell" then
		if type(payload) ~= "number" or payload <= 0 then
			return
		end
		local curLog = math.log10(math.max(1, payload))
		if lowFx() then
			return
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			return
		end
		local now = os.clock()
		local count = math.clamp(math.floor(6 + curLog * 3.5), 8, 20)
		local origin = hrp.Position + Vector3.new(0, 0.5, 0)
		for i = 1, count do
			local coin = Instance.new("Part")
			coin.Shape = Enum.PartType.Cylinder
			coin.Size = Vector3.new(0.18, 0.75, 0.75)
			coin.Material = Enum.Material.Neon
			coin.Color = Color3.fromRGB(255, 215, 65)
			coin.Anchored = true
			coin.CanCollide = false
			coin.CanQuery = false
			coin.CanTouch = false
			coin.CastShadow = false
			coin.Position = origin
			coin.Parent = fxFolder
			local angle = (i / count) * math.pi * 2 + (math.random() - 0.5) * 0.45
			local radius = 2.0 + math.random() * 2.5
			table.insert(sellCoins, {
				part = coin,
				origin = origin,
				spread = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius),
				peak = 3.5 + math.random() * 2.5,
				spin = math.random() * math.pi * 2,
				t0 = now + math.random() * 0.08,
				dur = 0.58 + math.random() * 0.16,
			})
		end
	elseif kind == "runawaySpawn" then
		local golden = type(payload) == "table" and payload.golden == true
		if golden then
			playSfx(GameConfig.Sfx.Reward, 1.45, 0.55)
		else
			playSfx(GameConfig.Sfx.Coin, 1.5, 0.5)
		end
	elseif kind == "runawayCatch" then
		if type(payload) ~= "table" then
			return
		end
		local golden = payload.golden == true
		playSfx(GameConfig.Sfx.MergePop, if golden then 1.2 else 1.05, 0.7)
		if lowFx() or typeof(payload.pos) ~= "Vector3" then
			return
		end
		local pos = payload.pos :: Vector3
		local mainColor = if golden then Color3.fromRGB(255, 220, 75) else Color3.fromRGB(160, 240, 255)
		spawnRing(pos, mainColor, if golden then 12 else 8, if golden then 0.5 else 0.4)
		if golden then
			spawnRing(pos + Vector3.new(0, 0.35, 0), Color3.fromRGB(255, 248, 170), 8.5, 0.38)
		end
		spawnBurstParticles(pos, mainColor, if golden then 28 else 18, 9, if golden then 22 else 16, if golden then 0.8 else 0.6, 0, 1, 0.65)
	elseif kind == "runawayPop" then
		playSfx(GameConfig.Sfx.MergePop, 0.65, 0.25)
		if lowFx() or type(payload) ~= "table" or typeof(payload.pos) ~= "Vector3" then
			return
		end
		spawnBurstParticles(payload.pos :: Vector3, Color3.fromRGB(215, 215, 225), 10, 3, 7, 0.65, 0.15, 0, 0.65)
	elseif kind == "statueBurst" then
		playSfx(GameConfig.Sfx.Reward, 0.72, 0.6)
		if lowFx() or type(payload) ~= "table" or typeof(payload.pos) ~= "Vector3" then
			return
		end
		local pos = payload.pos :: Vector3
		spawnRing(pos, Color3.fromRGB(165, 240, 205), 10, 0.5)
		spawnBurstParticles(pos, Color3.fromRGB(220, 255, 235), 16, 6, 13, 0.85, 0.1, 0.4, 0.7)
	end
end)

---------------------------------------------------------------- camera-aware frog fading
-- Frogs are CanQuery=false (so they never block clicks), which also means the camera's popper
-- ignores them: a big frog could sit right in front of the lens and fill the screen. Fade any frog
-- (plot frogs, the hub statue, everyone's buddies) that is very near the camera or between the
-- camera and your character.
type FadeInfo = { parts: { BasePart }, extras: { Instance }, radius: number, offset: Vector3, alpha: number }
local fadeInfo: { [Model]: FadeInfo } = {}
local function infoFor(m: Model): FadeInfo
	local f = fadeInfo[m]
	if f then
		return f
	end
	local parts, extras = {}, {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		elseif d:IsA("Highlight") or d:IsA("BillboardGui") then
			table.insert(extras, d)
		end
	end
	local bbCf, size = m:GetBoundingBox()
	f = { parts = parts, extras = extras, radius = math.max(size.X, size.Y, size.Z) * 0.5, offset = bbCf.Position - m:GetPivot().Position, alpha = 0 }
	fadeInfo[m] = f
	m.Destroying:Connect(function()
		fadeInfo[m] = nil
	end)
	return f
end
local function setFade(m: Model, f: FadeInfo, alpha: number)
	if math.abs(f.alpha - alpha) < 0.02 then
		return
	end
	f.alpha = alpha
	for _, p in f.parts do
		p.LocalTransparencyModifier = alpha
	end
end
-- distance from point p to segment a-b
local function segDist(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-4), 0, 1)
	return (a + ab * t - p).Magnitude
end
local function fadeFor(center: Vector3, radius: number, camPos: Vector3, head: Vector3?): number
	local d = (center - camPos).Magnitude - radius
	local a = math.clamp(1 - (d - 1) / 5, 0, 1) * 0.9 -- fully ~invisible within 1 stud of the lens
	if head then
		local toHead = (head - camPos).Magnitude
		if (center - camPos).Magnitude < toHead and segDist(center, camPos, head) < radius * 0.85 then
			a = math.max(a, 0.65)
		end
	end
	return a
end

---------------------------------------------------------------- floating label declutter
-- Every frame-group of world labels (pet tags, egg signs, the SELL sign) is ranked nearest-first;
-- a label is hidden if it would overlap a nearer label or sit under the HUD.
local hud: ScreenGui? = nil
task.spawn(function()
	hud = player:WaitForChild("PlayerGui"):WaitForChild("MochiHud", 60) :: ScreenGui?
end)
type Label = { bb: BillboardGui, priority: number }
local labels: { [BillboardGui]: Label } = {}
local function trackLabel(bb: Instance, priority: number)
	if bb:IsA("BillboardGui") and not labels[bb] then
		labels[bb] = { bb = bb, priority = priority }
		bb.Destroying:Connect(function()
			labels[bb] = nil
		end)
	end
end
local function labelWorldPos(bb: BillboardGui): Vector3?
	local a = bb.Adornee or bb.Parent
	local pos: Vector3
	if a and a:IsA("BasePart") then
		pos = a.Position
	elseif a and a:IsA("Attachment") then
		pos = a.WorldPosition
	else
		return nil
	end
	return pos + bb.StudsOffsetWorldSpace + Vector3.new(0, bb.StudsOffset.Y, 0)
end
local function overlaps(a: Rect, b: Rect): boolean
	return a.Min.X < b.Max.X and b.Min.X < a.Max.X and a.Min.Y < b.Max.Y and b.Min.Y < a.Max.Y
end
-- fraction of rect a covered by rect b
local function coverage(a: Rect, b: Rect): number
	local w = math.min(a.Max.X, b.Max.X) - math.max(a.Min.X, b.Min.X)
	local h = math.min(a.Max.Y, b.Max.Y) - math.max(a.Min.Y, b.Min.Y)
	if w <= 0 or h <= 0 then
		return 0
	end
	return (w * h) / math.max(a.Width * a.Height, 1)
end
type Cand = { bb: BillboardGui, rect: Rect, depth: number, priority: number }
local function declutter(cam: Camera)
	local vp = cam.ViewportSize
	local focal = vp.Y / 2 / math.tan(math.rad(cam.FieldOfView) / 2)
	local camPos = cam.CFrame.Position
	-- HUD rects in GUI space (below the top-bar inset), matching WorldToScreenPoint below.
	-- Every visible top-level HUD element counts; transparent layout containers contribute their
	-- visible children instead (so a tall column frame doesn't block empty space, and buttons that
	-- overflow it still count). Full-screen overlays are ignored.
	local blockers: { Rect } = {}
	local guiRoot = hud
	if guiRoot and guiRoot.Parent then
		local maxArea = vp.X * vp.Y * 0.4
		local function add(o: GuiObject)
			local size = o.AbsoluteSize
			if size.X * size.Y > maxArea or size.X < 2 or size.Y < 2 then
				return
			end
			local p = o.AbsolutePosition
			table.insert(blockers, Rect.new(p - Vector2.new(6, 6), p + size + Vector2.new(6, 6)))
		end
		for _, o in guiRoot:GetChildren() do
			if o:IsA("GuiObject") and o.Visible then
				if o.BackgroundTransparency < 1 then
					add(o)
				else
					for _, c in o:GetChildren() do
						if c:IsA("GuiObject") and c.Visible then
							add(c)
						end
					end
				end
			end
		end
	end
	local cands: { Cand } = {}
	for bb, l in labels do
		local wp = labelWorldPos(bb)
		local model = bb:FindFirstAncestorOfClass("Model")
		local faded = model and fadeInfo[model] and fadeInfo[model].alpha > 0.3
		if not wp or faded then
			bb.Enabled = false
			continue
		end
		local dist = (wp - camPos).Magnitude
		local sp, onScreen = cam:WorldToScreenPoint(wp)
		if not onScreen or sp.Z <= 0 or dist > bb.MaxDistance then
			bb.Enabled = false
			continue
		end
		local w = bb.Size.X.Offset + bb.Size.X.Scale * focal / sp.Z
		local h = bb.Size.Y.Offset + bb.Size.Y.Scale * focal / sp.Z
		local c = Vector2.new(sp.X, sp.Y)
		local half = Vector2.new(w, h) / 2
		table.insert(cands, { bb = bb, rect = Rect.new(c - half, c + half), depth = sp.Z, priority = l.priority })
	end
	table.sort(cands, function(a, b)
		if a.priority ~= b.priority then
			return a.priority > b.priority
		end
		return a.depth < b.depth
	end)
	local placed: { Rect } = {}
	for _, c in cands do
		local ok = true
		for _, r in blockers do
			if coverage(c.rect, r) > 0.1 then -- tucked under the HUD
				ok = false
				break
			end
		end
		if ok then
			for _, r in placed do
				if overlaps(c.rect, r) then
					ok = false
					break
				end
			end
		end
		c.bb.Enabled = ok
		if ok then
			table.insert(placed, c.rect)
		end
	end
end

-- register labels: egg signs, the SELL sign, and every frog tag (plots stream in/out)
for i in GameConfig.Eggs do
	task.spawn(function()
		local folder = workspace:WaitForChild(GameConfig.Eggs[i].Pedestal, 60)
		local display = folder and folder:WaitForChild("EggDisplay", 60)
		local sign = display and display:WaitForChild("Sign", 60)
		if sign then
			trackLabel(sign, 2)
		end
	end)
end
task.spawn(function()
	local zone = workspace:WaitForChild("SellRing"):WaitForChild("SellZone", 60)
	local bb = zone and zone:FindFirstChildOfClass("BillboardGui")
	if bb then
		trackLabel(bb, 3)
	end
end)
Plots.DescendantAdded:Connect(function(d)
	if d:IsA("BillboardGui") and d.Name == "Tag" then
		trackLabel(d, 1)
	end
end)
for _, d in Plots:GetDescendants() do
	if d:IsA("BillboardGui") and d.Name == "Tag" then
		trackLabel(d, 1)
	end
end

---------------------------------------------------------------- main loop
local ringGlow: BasePart? = nil
task.spawn(function()
	local ring = workspace:WaitForChild("SellRing")
	ringGlow = ring:WaitForChild("RingGlow", 60) :: BasePart?
end)
local ringBase = -1

local acc = 0
local labelTick = 0
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	-- flyers every frame (smooth magnet-arc ease-in)
	for i = #flyers, 1, -1 do
		local f = flyers[i]
		if now < f.t0 then
			continue
		end
		local t = math.clamp((now - f.t0) / 0.28, 0, 1)
		local to = hrp and hrp.Position or f.from
		local e = t * t * t
		local arc = math.sin(t * math.pi)
		local pos = f.from:Lerp(to, e) + f.side * (arc * (1 - e)) + Vector3.new(0, arc * (1 - e * 0.4) * f.arcH, 0)
		f.part.Position = pos
		f.part.Size = Vector3.one * ((0.9 + arc * 0.25) * (1 - 0.65 * e))
		if t >= 1 then
			f.part:Destroy()
			table.remove(flyers, i)
		end
	end

	-- sell coin burst every frame
	for i = #sellCoins, 1, -1 do
		local c = sellCoins[i]
		if now < c.t0 then
			continue
		end
		local t = math.clamp((now - c.t0) / c.dur, 0, 1)
		local anchor = hrp and (hrp.Position + Vector3.new(0, 0.5, 0)) or c.origin
		local base = c.origin:Lerp(anchor, t * t)
		local radial = math.sin(t * math.pi * 0.85)
		local up = math.sin(t * math.pi * 0.65) * c.peak + t * 2.2
		local pos = base + c.spread * radial + Vector3.new(0, up, 0)
		c.part.CFrame = CFrame.new(pos) * CFrame.Angles(0, now * 9 + c.spin, math.pi * 0.5)
		c.part.Transparency = if t > 0.55 then (t - 0.55) / 0.45 else 0
		if t >= 1 then
			c.part:Destroy()
			table.remove(sellCoins, i)
		end
	end

	-- runaway pearl bouncing "!" markers
	for part, tag in runawayTags do
		if not part.Parent or not tag.bb.Parent then
			runawayTags[part] = nil
		else
			tag.bb.StudsOffsetWorldSpace = Vector3.new(0, 2.5 + math.abs(math.sin(now * 6 + tag.phase)) * 0.9, 0)
		end
	end

	acc += dt
	if acc < 1 / 30 then
		return
	end
	acc = 0
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	local low = lowFx()
	local range = low and 60 or 150

	-- fade frogs near / in front of the camera, and keep only the nearest outlines on
	-- (the engine silently drops Highlights past ~31, so far-away ones would steal the budget)
	if cam then
		local head = char and char:FindFirstChild("Head") :: BasePart?
		local headPos = head and head.Position
		local outlines: { { h: Highlight, d: number } } = {}
		local function consider(m: Model)
			local f = infoFor(m)
			local center = m:GetPivot().Position + f.offset
			local a = fadeFor(center, f.radius, camPos, headPos)
			setFade(m, f, a)
			local d = (center - camPos).Magnitude
			for _, x in f.extras do
				if x:IsA("Highlight") then
					table.insert(outlines, { h = x, d = if a > 0.3 then math.huge else d })
				end
			end
		end
		for m in frogs do
			if m.Parent and m:IsA("Model") then
				consider(m)
			end
		end
		local buddyFolder = workspace:FindFirstChild("Buddies")
		if buddyFolder then
			for _, m in buddyFolder:GetChildren() do
				if m:IsA("Model") then
					consider(m)
				end
			end
		end
		-- display frogs on each plot's Sanctuary pedestals (static, so not in `frogs`)
		for _, plot in Plots:GetChildren() do
			local sanctuary = plot:FindFirstChild("Sanctuary")
			if sanctuary then
				for _, m in sanctuary:GetChildren() do
					if m:IsA("Model") then
						consider(m)
					end
				end
			end
		end
		table.sort(outlines, function(a, b)
			return a.d < b.d
		end)
		for i, o in outlines do
			o.h.Enabled = i <= 20 and o.d < 80
		end
	end
	labelTick += 1
	if cam and labelTick % 3 == 0 then
		declutter(cam)
	end

	-- frog hops (only moved while hopping; restored exactly afterwards)
	for m, rig in frogs do
		if not rig.alive then
			frogs[m] = nil
			continue
		end
		local near = (rig.base - camPos).Magnitude < range
		if rig.hopStart then
			local t = (now - rig.hopStart) / HOP_TIME
			if t >= 1 or not near then
				rig.hopStart = nil
				rig.nextHop = now + 1.2 + math.random() * 3.8
				push(rig, nil)
			else
				local s = math.sin(math.pi * t)
				local xf = CFrame.new(rig.base + Vector3.new(0, s * rig.height, 0)) * CFrame.Angles(0, s * rig.yawAmp, 0) * CFrame.new(-rig.base)
				push(rig, xf)
			end
		elseif near and now >= rig.nextHop then
			rig.hopStart = now
			rig.yawAmp = (math.random() - 0.5) * 0.7
		end
	end

	-- pearls bob
	for p, rig in pearls do
		if not rig.alive then
			pearls[p] = nil
			continue
		end
		if not low and (rig.base - camPos).Magnitude < 90 then
			push(rig, CFrame.new(0, math.sin(now * 2.6 + rig.yawAmp) * rig.height + rig.height, 0))
		end
	end

	-- eggs spin + bob
	for _, e in eggs do
		if e.rig and e.rig.alive and (e.center - camPos).Magnitude < 160 then
			local c = e.center
			local xf = CFrame.new(c + Vector3.new(0, math.sin(now * 1.8) * 0.5, 0)) * CFrame.Angles(0, now * 0.8, 0) * CFrame.new(-c)
			push(e.rig, xf)
		end
	end

	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveCFs)
	end

	-- sell ring pulse
	if ringGlow then
		if ringBase < 0 then
			ringBase = ringGlow.Transparency
		end
		ringGlow.Transparency = math.clamp(ringBase + math.sin(now * 3) * 0.18, 0, 0.95)
	end

	-- quest beam
	local target = questTarget()
	local show = target ~= nil and hrp ~= nil and (hrp.Position - target).Magnitude > 9
	if show and hrp then
		local a0 = hrp:FindFirstChild("QuestAtt") :: Attachment?
		if not a0 then
			local a = Instance.new("Attachment")
			a.Name = "QuestAtt"
			a.Position = Vector3.new(0, -2.5, 0)
			a.Axis = Vector3.yAxis
			a.SecondaryAxis = Vector3.xAxis
			a.Parent = hrp
			a0 = a
		end
		beam.Attachment0 = a0
		targetPart.Position = target :: Vector3
		marker.StudsOffsetWorldSpace = Vector3.new(0, 5 + math.abs(math.sin(now * 4)) * 1.2, 0)
	end
	beam.Enabled = show
	marker.Enabled = target ~= nil
end)
