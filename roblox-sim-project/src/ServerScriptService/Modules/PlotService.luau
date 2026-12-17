-- Plot ownership, unit rendering (raycast-grounded) and pearl drops.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local UnitVisuals = require(ReplicatedStorage.Shared.UnitVisuals)
local MonetizationConfig = require(ReplicatedStorage.Shared.MonetizationConfig)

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
-- +3 Plot Slots pass: a front row toward the entrance
for _, x in { 0, -12, 12 } do
	table.insert(SLOTS, Vector3.new(x, 0, -8.5))
end
assert(#SLOTS >= GameConfig.PlotUnitCap + 3, "not enough slots for PlotUnitCap + Plot Slots pass")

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
			player:SetAttribute("PlotName", plot.Name)
			return plot
		end
	end
	return nil
end

function PlotService.Get(player: Player): Model?
	return owners[player]
end

function PlotService.Release(player: Player)
	local plot = owners[player]
	if not plot then
		return
	end
	owners[player] = nil
	folderIn(plot, "Units"):ClearAllChildren()
	folderIn(plot, "Pearls"):ClearAllChildren()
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
		-- Invisible tap target. Frog parts are CanQuery false, so a mouse click would miss them.
		local hit = Instance.new("Part")
		hit.Name = "Pick"
		hit.Size = Vector3.new(6, 7, 6)
		hit.Transparency = 1
		hit.Anchored = true
		hit.CanCollide = false
		hit.CanTouch = false
		hit.CanQuery = true
		hit.CFrame = model:GetPivot() + Vector3.new(0, 2.5, 0)
		hit.Parent = model
		local click = Instance.new("ClickDetector")
		click.MaxActivationDistance = 120
		click.Parent = hit
		model.Parent = unitsFolder
	end
end

function PlotService.ClearPearls(player: Player)
	local plot = owners[player]
	if plot then
		folderIn(plot, "Pearls"):ClearAllChildren()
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
	pearl.Parent = pearls
end

-- Called by the server heartbeat; drops pearls from every frog whose timer elapsed.
function PlotService.TickDrops(now: number)
	for owner, plot in owners do
		local unitsFolder = plot:FindFirstChild("Units")
		local interval = owner:GetAttribute("DropInterval") or GameConfig.DropInterval -- Frog Speed upgrade
		if unitsFolder then
			for _, unit in unitsFolder:GetChildren() do
				local nextDrop = unit:GetAttribute("NextDrop") or 0
				if now >= nextDrop then
					unit:SetAttribute("NextDrop", now + interval)
					local code = unit:GetAttribute("Code") or 11
					spawnPearl(plot, unit, GameConfig.UnitValue(code), unit:GetAttribute("Tier") or 1)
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
	return total, fx
end

return PlotService
