-- Mochi Frogs client-side world juice: frog hops, pearl bob + fly-to-player, spinning eggs,
-- per-player pedestal signs, quest guide beam, sell-ring pulse. Purely cosmetic (server stays authoritative).
-- Every part is remembered at its server CFrame and moved with workspace:BulkMoveTo, so it is
-- streaming-safe (parts that stream in later are picked up via DescendantAdded).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local Notify = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify") :: RemoteEvent

local player = Players.LocalPlayer
local Plots = workspace:WaitForChild("Plots")

local HOP_TIME = 0.42
local function lowFx(): boolean
	return player:GetAttribute("SettingLowFx") == true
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

local function refreshSigns()
	local rebirths = player:GetAttribute("Rebirths") or 0
	local coins = player:GetAttribute("Coins") or 0
	local areas = "," .. (player:GetAttribute("Areas") or "") .. ","
	for i, def in GameConfig.Eggs do
		local folder = workspace:FindFirstChild(def.Pedestal)
		local display = folder and folder:FindFirstChild("EggDisplay")
		if display then
			local sign = display:FindFirstChild("Sign")
			local price = sign and sign:FindFirstChild("Price") :: TextLabel?
			local prompt = display:FindFirstChild("BuyEggPrompt") :: ProximityPrompt?
			local locked = rebirths < def.RequiredRebirths
			local area = def.Area and GameConfig.AreaById(def.Area)
			local gateShut = area ~= nil and not string.find(areas, "," .. def.Area .. ",", 1, true)
			local lockText = if locked then "Rebirth " .. def.RequiredRebirths else "Open " .. (area and area.Name or "area")
			locked = locked or gateShut
			local cost = player:GetAttribute("EggPrice" .. i) or def.BasePrice
			if price then
				if locked then
					price.Text = "LOCKED - " .. lockText
					price.TextColor3 = Color3.fromRGB(200, 195, 210)
				else
					price.Text = "$" .. abbreviate(cost)
					price.TextColor3 = coins >= cost and Color3.fromRGB(120, 255, 130) or Color3.fromRGB(255, 215, 60)
				end
			end
			if prompt then
				prompt.ActionText = locked and (lockText .. " to unlock") or ("Buy  $" .. abbreviate(cost))
			end
		end
	end
end
for _, a in { "Rebirths", "Coins", "Areas", "EggPrice1", "EggPrice2", "EggPrice3", "EggPrice4", "EggPrice5", "EggPrice6" } do
	player:GetAttributeChangedSignal(a):Connect(refreshSigns)
end
task.spawn(function()
	for _ = 1, 20 do
		refreshSigns()
		task.wait(3)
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
type Flyer = { part: BasePart, from: Vector3, t0: number }
local flyers: { Flyer } = {}
Notify.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind ~= "collect" or type(payload) ~= "table" or type(payload.fx) ~= "table" or lowFx() then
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
			table.insert(flyers, { part = p, from = pos, t0 = os.clock() + math.random() * 0.08 })
		end
	end
end)

---------------------------------------------------------------- main loop
local ringGlow: BasePart? = nil
task.spawn(function()
	local ring = workspace:WaitForChild("SellRing")
	ringGlow = ring:WaitForChild("RingGlow", 60) :: BasePart?
end)
local ringBase = -1

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	-- flyers every frame (smooth)
	for i = #flyers, 1, -1 do
		local f = flyers[i]
		local t = math.clamp((now - f.t0) / 0.32, 0, 1)
		local to = hrp and hrp.Position or f.from
		local e = t * t
		local pos = f.from:Lerp(to, e) + Vector3.new(0, math.sin(t * math.pi) * 3, 0)
		f.part.Position = pos
		f.part.Size = Vector3.one * (0.9 - 0.5 * e)
		if t >= 1 then
			f.part:Destroy()
			table.remove(flyers, i)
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
