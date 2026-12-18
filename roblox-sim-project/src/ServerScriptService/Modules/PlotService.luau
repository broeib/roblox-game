-- Plot ownership, unit rendering (raycast-grounded) and pearl drops.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local UnitVisuals = require(ReplicatedStorage.Shared.UnitVisuals)
local MonetizationConfig = require(ReplicatedStorage.Shared.MonetizationConfig)
local LandmarkBuilder = require(script.Parent.LandmarkBuilder)

local PlotService = {}

local plotsFolder = workspace:WaitForChild("Plots")
local owners: { [Player]: Model } = {}
local rng = Random.new()

-- 4 x 3 grid in plot-local space; entrance (toward hub) is -Z, so units sit toward the back
local SLOTS = {}
for _, z in { -1, 6.5, 14 } do
	for _, x in { -4, 4, -12, 12 } do -- fill from the centre out so a small collection looks intentional
		table.insert(SLOTS, Vector3.new(x, 0, z))
	end
end
-- +3 Plot Slots pass + R10 milestone slot: a front row toward the entrance
for _, x in { 0, -12, 12, -6 } do
	table.insert(SLOTS, Vector3.new(x, 0, -8.5))
end
assert(#SLOTS >= GameConfig.PlotUnitCap + 4, "not enough slots for PlotUnitCap + pass + R10")

-- One pedestal per sanctuary gate, at the front of the Plot (outside the active cap).
-- The first six positions stay where they were. The last three sit on the outer corners,
-- still on the 44-stud floor (half-extent 22).
local SANCTUARY_SLOTS = {
	Vector3.new(0, 0, -15.5),
	Vector3.new(-9.5, 0, -15.5),
	Vector3.new(9.5, 0, -15.5),
	Vector3.new(0, 0, -22.5),
	Vector3.new(-9.5, 0, -22.5),
	Vector3.new(9.5, 0, -22.5),
	Vector3.new(-16.5, 0, -15.5),
	Vector3.new(16.5, 0, -15.5),
	Vector3.new(-16.5, 0, -22.5),
}
assert(#SANCTUARY_SLOTS >= GameConfig.SanctuarySlots(1e9), "one pedestal per sanctuary gate")

local function folderIn(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Folder
end

local function setSign(plot: Model, text: string)
	local sign = plot:FindFirstChild("OwnerSign")
	if not sign then
		return
	end
	for _, d in sign:GetDescendants() do -- front and back faces
		if d.Name == "OwnerText" and d:IsA("TextLabel") then
			d.Text = text
		end
	end
end

-- Raycast straight down onto this plot's floor. Returns the surface point (never below the floor).
function PlotService.GroundPoint(plot: Model, worldXZ: Vector3): Vector3
	local floor = plot:FindFirstChild("PlotFloor") :: BasePart
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { floor }
	local origin = Vector3.new(worldXZ.X, floor.Position.Y + 40, worldXZ.Z)
	local hit = workspace:Raycast(origin, Vector3.new(0, -80, 0), params)
	if hit then
		return hit.Position
	end
	-- fallback: top surface of the floor
	return Vector3.new(worldXZ.X, floor.Position.Y + floor.Size.Y / 2, worldXZ.Z)
end

function PlotService.Assign(player: Player): Model?
	if owners[player] then
		return owners[player]
	end
	local plots = plotsFolder:GetChildren()
	table.sort(plots, function(a, b)
		return (a:GetAttribute("PlotIndex") or 0) < (b:GetAttribute("PlotIndex") or 0)
	end)
	for _, plot in plots do
		if plot:IsA("Model") and (plot:GetAttribute("OwnerUserId") or 0) == 0 then
			plot:SetAttribute("OwnerUserId", player.UserId)
			owners[player] = plot
			setSign(plot, player.DisplayName .. "'s Frogs")
			folderIn(plot, "Units")
			folderIn(plot, "Pearls")
			folderIn(plot, "Sanctuary")
			folderIn(plot, "Landmarks")
			folderIn(plot, "Runaway")
			player:SetAttribute("PlotName", plot.Name)
			return plot
		end
	end
	return nil
end

function PlotService.Get(player: Player): Model?
	return owners[player]
end

-- Pearls that land far from the Plot. A Folder under Workspace streams each part by its own
-- position. Parenting them to the Plot hides them once the player is past the stream radius.
function PlotService.LooseFolder(player: Player): Folder
	local root = workspace:FindFirstChild("LoosePearls")
	if not root then
		root = Instance.new("Folder")
		root.Name = "LoosePearls"
		root.Parent = workspace
	end
	local name = tostring(player.UserId)
	local f = root:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = root
	end
	return f :: Folder
end

local function destroyLoose(player: Player)
	local root = workspace:FindFirstChild("LoosePearls")
	local f = root and root:FindFirstChild(tostring(player.UserId))
	if f then
		f:Destroy()
	end
end

function PlotService.Release(player: Player)
	local plot = owners[player]
	if not plot then
		return
	end
	owners[player] = nil
	folderIn(plot, "Units"):ClearAllChildren()
	folderIn(plot, "Pearls"):ClearAllChildren()
	folderIn(plot, "Sanctuary"):ClearAllChildren()
	folderIn(plot, "Landmarks"):ClearAllChildren()
	folderIn(plot, "Runaway"):ClearAllChildren()
	destroyLoose(player)
	plot:SetAttribute("OwnerUserId", 0)
	setSign(plot, "Empty Plot")
end

function PlotService.SpawnCFrame(plot: Model): CFrame
	local floor = plot:FindFirstChild("PlotFloor") :: BasePart
	-- inside the plot, facing OUT through the arch toward the hub so the quest beam,
	-- path and plaza are in view (the follow camera sits over the frogs behind)
	-- near the gate so the follow camera sits in front of the first frog row, not inside it
	local p = floor.CFrame * CFrame.new(0, floor.Size.Y / 2 + 3, -floor.Size.Z / 2 + 5)
	return CFrame.lookAt(p.Position, (floor.CFrame * CFrame.new(0, floor.Size.Y / 2 + 3, -40)).Position)
end

-- Rebuild all frog models for the player's unit list. highlightIndex pops one unit in.
function PlotService.RenderUnits(player: Player, units: { number })
	local plot = owners[player]
	if not plot then
		return
	end
	local floor = plot:FindFirstChild("PlotFloor") :: BasePart
	local unitsFolder = folderIn(plot, "Units")
	unitsFolder:ClearAllChildren()
	-- best frogs at the front row for show
	local sorted = table.clone(units)
	table.sort(sorted, function(a, b)
		return GameConfig.UnitValue(a) > GameConfig.UnitValue(b)
	end)
	local skinKey = player:GetAttribute("EquippedSkin") or ""
	local skin = MonetizationConfig.SkinByKey(skinKey)
	for i, code in sorted do
		local slot = SLOTS[i]
		if not slot then
			break
		end
		local model = UnitVisuals.Build(code, skin and skinKey, skin and skin.Color)
		local worldSlot = (floor.CFrame * CFrame.new(slot)).Position
		local ground = PlotService.GroundPoint(plot, worldSlot)
		-- face the plot entrance (toward the hub)
		local facing = (floor.CFrame * CFrame.new(slot + Vector3.new(0, 0, -10))).Position
		model:PivotTo(CFrame.lookAt(ground, Vector3.new(facing.X, ground.Y, facing.Z)))
		model:SetAttribute("UnitCode", code)
		model:SetAttribute("NextDrop", os.clock() + rng:NextNumber(0.2, GameConfig.DropInterval))
		model.Parent = unitsFolder
	end
end

-- Render permanent Sanctuary Trophy Pedestals at the front of the Plot.
function PlotService.RenderSanctuary(player: Player, codes: { number }, unlockedSlots: number?)
	local plot = owners[player]
	if not plot then
		return
	end
	local floor = plot:FindFirstChild("PlotFloor") :: BasePart
	local folder = folderIn(plot, "Sanctuary")
	folder:ClearAllChildren()
	local slotCount = unlockedSlots or #codes
	local skinKey = player:GetAttribute("EquippedSkin") or ""
	local skin = MonetizationConfig.SkinByKey(skinKey)
	for i = 1, math.min(slotCount, #SANCTUARY_SLOTS) do
		local slot = SANCTUARY_SLOTS[i]
		local worldSlot = (floor.CFrame * CFrame.new(slot)).Position
		local ground = PlotService.GroundPoint(plot, worldSlot)
		local ped = Instance.new("Part")
		ped.Name = "Pedestal" .. i
		ped.Shape = Enum.PartType.Cylinder
		ped.Size = Vector3.new(1.1, 4.4, 4.4)
		ped.Material = Enum.Material.Marble
		ped.Color = Color3.fromRGB(255, 240, 200)
		ped.Anchored = true
		ped.CanCollide = false
		ped.CFrame = CFrame.new(ground + Vector3.new(0, 0.55, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ped.Parent = folder
		local trim = Instance.new("Part")
		trim.Name = "PedestalTrim" .. i
		trim.Shape = Enum.PartType.Cylinder
		trim.Size = Vector3.new(0.22, 4.7, 4.7)
		trim.Material = Enum.Material.Neon
		trim.Color = Color3.fromRGB(255, 210, 75)
		trim.Anchored = true
		trim.CanCollide = false
		trim.CFrame = CFrame.new(ground + Vector3.new(0, 1.08, 0)) * CFrame.Angles(0, 0, math.rad(90))
		trim.Parent = folder
		local code = codes[i]
		if code then
			local model = UnitVisuals.Build(code, skin and skinKey, skin and skin.Color)
			local facing = (floor.CFrame * CFrame.new(slot + Vector3.new(0, 0, -10))).Position
			local top = ground + Vector3.new(0, 1.15, 0)
			model:PivotTo(CFrame.lookAt(top, Vector3.new(facing.X, top.Y, facing.Z)))
			model:SetAttribute("IsSanctuary", true)
			model.Parent = folder
		end
	end
end

function PlotService.ClearPearls(player: Player)
	local plot = owners[player]
	if plot then
		folderIn(plot, "Pearls"):ClearAllChildren()
	end
	local root = workspace:FindFirstChild("LoosePearls")
	local mine = root and root:FindFirstChild(tostring(player.UserId))
	if mine then
		for _, c in mine:GetChildren() do
			if c.Name == "Pearl" then
				c:Destroy()
			end
		end
	end
end

local function makePearl(plot: Model, ground: Vector3, value: number, tier: number, bucket: Folder?)
	local pearl = Instance.new("Part")
	pearl.Name = "Pearl"
	pearl.Shape = Enum.PartType.Ball
	pearl.Size = Vector3.new(0.9, 0.9, 0.9)
	-- glossy, not Neon: Neon pearls bloomed into featureless white orbs all over the plots
	pearl.Material = Enum.Material.SmoothPlastic
	pearl.Reflectance = 0.3
	pearl.Color = GameConfig.Rarities[tier].Color:Lerp(Color3.new(1, 1, 1), 0.2)
	pearl.Anchored = true
	pearl.CanCollide = false
	pearl.CanQuery = false
	pearl.CanTouch = false
	pearl.CastShadow = false
	pearl.CFrame = CFrame.new(ground + Vector3.new(0, 0.6, 0))
	pearl:SetAttribute("Value", value)
	pearl.Parent = bucket or folderIn(plot, "Pearls")
end

-- Keep a world point inside the Plot floor (with a margin) and drop it onto the ground.
function PlotService.ClampToPlot(plot: Model, worldPos: Vector3, margin: number?): Vector3
	local floor = plot:FindFirstChild("PlotFloor") :: BasePart
	local localP = floor.CFrame:PointToObjectSpace(worldPos)
	local m = margin or 2
	local half = floor.Size / 2 - Vector3.new(m, 0, m)
	localP = Vector3.new(math.clamp(localP.X, -half.X, half.X), 0, math.clamp(localP.Z, -half.Z, half.Z))
	return PlotService.GroundPoint(plot, floor.CFrame:PointToWorldSpace(localP))
end

-- Scatter ordinary Pearls around a point on the player's Plot (the Runaway Pearl shower).
function PlotService.ScatterPearls(player: Player, center: Vector3, count: number, totalValue: number)
	local plot = owners[player]
	if not plot or count <= 0 then
		return
	end
	local each = totalValue / count
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = rng:NextNumber(2, 4.5)
		local desired = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local ground = PlotService.ClampToPlot(plot, desired)
		-- A catch out on a pond should shower there, not yank the pearls back onto the Plot.
		local bucket: Folder? = nil
		local flat = Vector3.new(ground.X - desired.X, 0, ground.Z - desired.Z)
		if flat.Magnitude > 20 then
			ground = Vector3.new(desired.X, 2, desired.Z)
			bucket = PlotService.LooseFolder(player)
		end
		makePearl(plot, ground, each, 5, bucket)
	end
end

local function spawnPearl(plot: Model, unit: Model, value: number, tier: number)
	local pearls = folderIn(plot, "Pearls")
	local existing = pearls:GetChildren()
	if #existing >= GameConfig.MaxPearlsPerPlot then
		-- cap reached: stack value onto a random pearl instead of spawning a new part
		local p = existing[rng:NextInteger(1, #existing)] :: BasePart
		p:SetAttribute("Value", (p:GetAttribute("Value") or 0) + value)
		return
	end
	local floor = plot:FindFirstChild("PlotFloor") :: BasePart
	local pivot = unit:GetPivot().Position
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(2.5, 4)
	local target = pivot + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	-- keep inside the plot
	local localP = floor.CFrame:PointToObjectSpace(target)
	local half = floor.Size / 2 - Vector3.new(2, 0, 2)
	localP = Vector3.new(math.clamp(localP.X, -half.X, half.X), 0, math.clamp(localP.Z, -half.Z, half.Z))
	local ground = PlotService.GroundPoint(plot, floor.CFrame:PointToWorldSpace(localP))
	makePearl(plot, ground, value, tier)
end

-- Landmarks: owned ones are built in full; locked ones show a plinth, a ghost and the Rebirth they need.
function PlotService.RenderLandmarks(player: Player, rebirths: number)
	local plot = owners[player]
	if not plot then
		return
	end
	local floor = plot:FindFirstChild("PlotFloor") :: BasePart
	local folder = folderIn(plot, "Landmarks")
	folder:ClearAllChildren()
	for _, l in GameConfig.Landmarks do
		local ground = PlotService.GroundPoint(plot, (floor.CFrame * CFrame.new(l.Pos)).Position)
		local facing = (floor.CFrame * CFrame.new(l.Pos + Vector3.new(0, 0, -10))).Position
		local origin = CFrame.lookAt(ground, Vector3.new(facing.X, ground.Y, facing.Z))
		local model = LandmarkBuilder.Build(l, origin, floor, rebirths >= l.Rebirth)
		model.Parent = folder
	end
end

-- World position a Landmark stands at on this player's Plot (nil without a plot).
function PlotService.LandmarkPosition(player: Player, id: string): Vector3?
	local plot = owners[player]
	if not plot then
		return nil
	end
	local model = folderIn(plot, "Landmarks"):FindFirstChild(id)
	return model and (model :: Model):GetPivot().Position or nil
end

-- Called by the server heartbeat; drops pearls from every frog whose timer elapsed.
function PlotService.TickDrops(now: number, eventDropMult: number?)
	local dropBoost = eventDropMult or 1
	for owner, plot in owners do
		local unitsFolder = plot:FindFirstChild("Units")
		local baseInterval = owner:GetAttribute("DropInterval") or GameConfig.DropInterval -- Frog Speed upgrade
		local interval = baseInterval / dropBoost
		local maxEggMult = owner:GetAttribute("MaxEggMult") :: number?
		-- Merge Chain raises the value of Pearls dropped while it holds
		local chainMult = 1
		if (owner:GetAttribute("ChainUntil") or 0) > workspace:GetServerTimeNow() then
			chainMult += owner:GetAttribute("ChainBonus") or 0
		end
		if unitsFolder then
			for _, unit in unitsFolder:GetChildren() do
				local nextDrop = unit:GetAttribute("NextDrop") or 0
				if now >= nextDrop then
					unit:SetAttribute("NextDrop", now + interval)
					local code = unit:GetAttribute("Code") or 11
					spawnPearl(plot, unit, GameConfig.EffectiveUnitValue(code, maxEggMult) * chainMult, unit:GetAttribute("Tier") or 1)
				end
			end
		end
	end
end

-- Collect pearls within radius of a position (or all if collectAll).
-- Returns total value + up to 12 pearl positions/colors for the client fly-to-player VFX.
function PlotService.Collect(player: Player, position: Vector3, radius: number, collectAll: boolean): (number, { any })
	local plot = owners[player]
	local fx = {}
	if not plot then
		return 0, fx
	end
	local pearls = plot:FindFirstChild("Pearls")
	if not pearls then
		return 0, fx
	end
	local total = 0
	local r2 = radius * radius
	for _, p in pearls:GetChildren() do
		local part = p :: BasePart
		local d = part.Position - position
		if collectAll or (d.X * d.X + d.Z * d.Z <= r2 and math.abs(d.Y) < 8) then
			total += p:GetAttribute("Value") or 0
			if #fx < 12 then
				table.insert(fx, { part.Position, part.Color })
			end
			p:Destroy()
		end
	end
	local root = workspace:FindFirstChild("LoosePearls")
	local mine = root and root:FindFirstChild(tostring(player.UserId))
	if mine then
		for _, p in mine:GetChildren() do
			if p.Name ~= "Pearl" then
				continue
			end
			local part = p :: BasePart
			local d = part.Position - position
			if collectAll or (d.X * d.X + d.Z * d.Z <= r2 and math.abs(d.Y) < 8) then
				total += p:GetAttribute("Value") or 0
				if #fx < 12 then
					table.insert(fx, { part.Position, part.Color })
				end
				p:Destroy()
			end
		end
	end
	return total, fx
end

return PlotService
