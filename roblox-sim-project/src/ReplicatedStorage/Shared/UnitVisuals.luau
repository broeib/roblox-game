-- Builds a frog model for a unit code (eggIndex*10 + tier; plain tiers 1-6 also accepted).
-- If ReplicatedStorage.Assets.MascotModel exists it is cloned and its baked textures
-- (SurfaceAppearance / TextureID / Color) are NEVER modified. Egg family, rarity and skins are
-- layered on top with Highlights, particles, lights and small procedural accessories.
-- Otherwise a procedural placeholder frog is built (and tinted, which is fine for placeholders).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(script.Parent.GameConfig)

local UnitVisuals = {}

local BASE_HEIGHT = 3
local PINK = Color3.fromRGB(255, 160, 195)

-- per egg family look
local FAMILY = {
	[1] = { Body = PINK, Material = Enum.Material.SmoothPlastic, Reflectance = 0 },
	[2] = { Body = Color3.fromRGB(255, 205, 70), Material = Enum.Material.SmoothPlastic, Reflectance = 0.25, Glow = Color3.fromRGB(255, 215, 90) },
	[3] = { Body = Color3.fromRGB(95, 70, 200), Material = Enum.Material.SmoothPlastic, Reflectance = 0.1, Glow = Color3.fromRGB(150, 120, 255), Stars = true },
	[4] = { Body = Color3.fromRGB(120, 235, 215), Material = Enum.Material.SmoothPlastic, Reflectance = 0.2, Glow = Color3.fromRGB(255, 170, 240), Stars = true },
	[5] = { Body = Color3.fromRGB(110, 195, 95), Material = Enum.Material.SmoothPlastic, Reflectance = 0.05, Glow = Color3.fromRGB(255, 190, 225) },
	[6] = { Body = Color3.fromRGB(45, 55, 140), Material = Enum.Material.SmoothPlastic, Reflectance = 0.15, Glow = Color3.fromRGB(160, 190, 255), Stars = true },
}

local function mkPart(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function buildPlaceholder(eggIndex: number, tier: number): Model
	local rarity = GameConfig.Rarities[tier]
	local fam = FAMILY[eggIndex] or FAMILY[1]
	local m = Instance.new("Model")
	local body = fam.Body:Lerp(rarity.Color, tier == 1 and 0 or 0.18)
	local belly = eggIndex == 1 and Color3.fromRGB(255, 230, 235) or fam.Body:Lerp(Color3.new(1, 1, 1), 0.55)
	local root = mkPart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(3.2, 3.2, 3.2), Color = body, Material = fam.Material, Reflectance = fam.Reflectance }, m)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(1, 0.78, 1)
	mesh.Parent = root
	root.CFrame = CFrame.new(0, 1.25, 0)
	mkPart({ Name = "Belly", Shape = Enum.PartType.Ball, Size = Vector3.new(2.2, 1.9, 1.2), CFrame = CFrame.new(0, 1.0, -1.05), Color = belly }, m)
	for _, sx in { -1, 1 } do
		mkPart({ Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 1.1, 1.1), CFrame = CFrame.new(sx * 0.75, 2.35, -0.75), Color = Color3.new(1, 1, 1) }, m)
		mkPart({ Name = "Pupil", Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 0.6, 0.6), CFrame = CFrame.new(sx * 0.75, 2.4, -1.18), Color = Color3.fromRGB(30, 25, 35) }, m)
		mkPart({ Name = "Sparkle", Shape = Enum.PartType.Ball, Size = Vector3.new(0.18, 0.18, 0.18), CFrame = CFrame.new(sx * 0.75 + 0.12, 2.55, -1.45), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon }, m)
		mkPart({ Name = "Cheek", Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 0.35, 0.2), CFrame = CFrame.new(sx * 1.05, 1.55, -1.35), Color = Color3.fromRGB(255, 110, 150) }, m)
		mkPart({ Name = "Foot", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 0.5, 1.3), CFrame = CFrame.new(sx * 0.95, 0.25, -0.7), Color = body, Material = fam.Material, Reflectance = fam.Reflectance }, m)
		mkPart({ Name = "Arm", Shape = Enum.PartType.Ball, Size = Vector3.new(0.55, 0.9, 0.55), CFrame = CFrame.new(sx * 1.55, 1.15, -0.45) * CFrame.Angles(0, 0, math.rad(sx * 30)), Color = body, Material = fam.Material, Reflectance = fam.Reflectance }, m)
	end
	-- iconic prop: tiny strawberry hat
	mkPart({ Name = "Strawberry", Shape = Enum.PartType.Ball, Size = Vector3.new(0.95, 1.1, 0.95), CFrame = CFrame.new(0, 2.75, 0.2), Color = Color3.fromRGB(235, 45, 70) }, m)
	mkPart({ Name = "Leaf", Size = Vector3.new(0.9, 0.18, 0.9), CFrame = CFrame.new(0, 3.3, 0.2) * CFrame.Angles(0, math.rad(45), 0), Color = Color3.fromRGB(70, 180, 80) }, m)
	m.PrimaryPart = root
	return m
end

local function cloneMascot(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local src = assets and assets:FindFirstChild("MascotModel")
	if not src then
		return nil
	end
	local m: Model
	if src:IsA("Model") then
		m = src:Clone()
	elseif src:IsA("BasePart") then
		m = Instance.new("Model")
		src:Clone().Parent = m
	else
		return nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	if not m.PrimaryPart then
		m.PrimaryPart = m:FindFirstChildWhichIsA("BasePart", true)
	end
	local _, size = m:GetBoundingBox()
	if size.Y > 0 then
		m:ScaleTo(m:GetScale() * (BASE_HEIGHT / size.Y))
	end
	m:SetAttribute("UsesMascotMesh", true)
	return m
end

local function particles(parent: Instance, name: string, texture: string, color: Color3, rate: number, size: number, emission: number?)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = name
	pe.Texture = texture
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = emission or 0.8
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	pe.Lifetime = NumberRange.new(0.8, 1.4)
	pe.Rate = rate
	pe.Speed = NumberRange.new(0.5, 1.5)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Parent = parent
	return pe
end

local function addAccessories(m: Model, eggIndex: number, tier: number, isMesh: boolean, mut: number)
	local rarity = GameConfig.Rarities[tier]
	local fam = FAMILY[eggIndex] or FAMILY[1]
	local root = m.PrimaryPart :: BasePart
	local cf, size = m:GetBoundingBox()
	local topY = cf.Position.Y + size.Y / 2
	local center = cf.Position
	local fx = Instance.new("Folder")
	fx.Name = "RarityFX"
	fx.Parent = m

	if tier >= 2 then
		particles(root, "Sparkles", "rbxasset://textures/particles/sparkles_main.dds", rarity.Color, ({ 0, 2, 4, 7, 12, 24 })[tier], 0.35)
	end
	if fam.Stars then
		particles(root, "Stars", "rbxasset://textures/particles/sparkles_main.dds", Color3.fromRGB(255, 255, 255), 6, 0.2, 1)
	end
	-- Highlight: rarity outline (Rare+), and on meshes the egg family is shown as a soft fill
	if tier >= 3 or (isMesh and fam.Glow) then
		local h = Instance.new("Highlight")
		h.Name = "RarityGlow"
		h.OutlineColor = tier >= 3 and rarity.Color or (fam.Glow :: Color3)
		h.FillColor = fam.Glow or rarity.Color
		h.FillTransparency = (isMesh and fam.Glow) and 0.75 or (tier >= 6 and 0.8 or 1)
		h.OutlineTransparency = tier >= 3 and 0 or 0.6
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = m
	end
	if tier == 4 or tier >= 6 then -- halo
		local halo = mkPart({ Name = "Halo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 2.2, 2.2), Material = Enum.Material.Neon, Color = tier >= 6 and Color3.fromRGB(255, 240, 160) or rarity.Color, CFrame = CFrame.new(center.X, topY + 0.6, center.Z) * CFrame.Angles(0, 0, math.rad(90)) }, fx)
		halo.Transparency = 0.15
	end
	if tier >= 5 then -- crown
		local gold = Color3.fromRGB(255, 205, 50)
		local crownY = topY + (tier >= 6 and 1.2 or 0.3)
		mkPart({ Name = "CrownBand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, 1.5, 1.5), Material = Enum.Material.Metal, Color = gold, CFrame = CFrame.new(center.X, crownY, center.Z) * CFrame.Angles(0, 0, math.rad(90)) }, fx)
		for i = 0, 4 do
			local a = math.rad(i * 72)
			mkPart({ Name = "CrownSpike", Size = Vector3.new(0.25, 0.55, 0.25), Material = Enum.Material.Metal, Color = gold, CFrame = CFrame.new(center.X + math.cos(a) * 0.62, crownY + 0.45, center.Z + math.sin(a) * 0.62) }, fx)
		end
		mkPart({ Name = "CrownGem", Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3), Material = Enum.Material.Neon, Color = rarity.Color, CFrame = CFrame.new(center.X, crownY + 0.1, center.Z - 0.75) }, fx)
		local light = Instance.new("PointLight")
		light.Color = rarity.Color
		light.Range = tier >= 6 and 14 or 9
		light.Brightness = tier >= 6 and 3 or 1.5
		light.Parent = root
	end

	-- name tag (Rare+ or any mutation), sized in studs so tags shrink with distance instead of piling up
	local mutDef = GameConfig.Mutations[mut]
	if tier < 3 and not mutDef then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "Tag"
	bb.Size = UDim2.fromScale(4.2, 0.95)
	bb.StudsOffsetWorldSpace = Vector3.new(0, size.Y / 2 + (tier >= 5 and 2.4 or 1.0), 0)
	bb.MaxDistance = 34
	bb.LightInfluence = 0
	bb.Parent = root
	-- dark pill behind the text so overlapping tags stay legible
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundColor3 = Color3.fromRGB(40, 28, 56)
	tl.BackgroundTransparency = 0.3
	tl.Font = Enum.Font.FredokaOne
	tl.TextScaled = true
	tl.Text = (if mutDef then mutDef.Name .. " " else "") .. GameConfig.Eggs[eggIndex].Prefix .. rarity.Name
	tl.TextColor3 = if mutDef then mutDef.Color else rarity.Color
	if mutDef then
		bb.Size = UDim2.fromScale(5.4, 0.95)
	end
	tl.TextStrokeTransparency = 0.4
	local uc = Instance.new("UICorner")
	uc.CornerRadius = UDim.new(0.5, 0)
	uc.Parent = tl
	local up = Instance.new("UIPadding")
	up.PaddingTop = UDim.new(0.14, 0)
	up.PaddingBottom = UDim.new(0.14, 0)
	up.PaddingLeft = UDim.new(0.06, 0)
	up.PaddingRight = UDim.new(0.06, 0)
	up.Parent = tl
	tl.Parent = bb
end

-- Mutation look: Shiny = gold sheen, Crystal = translucent ice glass, Glitch = dark body with neon belly.
local SKIN_PARTS = { Body = true, Foot = true, Arm = true, Belly = true }
local function applyMutation(m: Model, mut: number, isMesh: boolean)
	local def = GameConfig.Mutations[mut]
	if not def then
		return
	end
	local root = m.PrimaryPart :: BasePart
	if not isMesh then
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and SKIN_PARTS[d.Name] then
				if mut == 1 then
					d.Color = d.Color:Lerp(Color3.fromRGB(255, 210, 70), 0.7)
					d.Material = Enum.Material.Foil
					d.Reflectance = 0.3
				elseif mut == 2 then
					d.Color = d.Color:Lerp(def.Color, 0.65)
					d.Material = Enum.Material.Glass
					d.Transparency = 0.2
					d.Reflectance = 0.15
				else
					local belly = d.Name == "Belly"
					d.Color = if belly then def.Color else Color3.fromRGB(40, 22, 60)
					d.Material = if belly then Enum.Material.Neon else Enum.Material.SmoothPlastic
					d.Reflectance = 0.1
				end
			end
		end
	end
	local pe = particles(root, "MutationFX", "rbxasset://textures/particles/sparkles_main.dds", def.Color, ({ 8, 10, 16 })[mut] or 8, if mut == 3 then 0.5 else 0.4, 1)
	if mut == 3 then
		pe.Color = ColorSequence.new(def.Color, Color3.fromRGB(60, 255, 230))
		pe.Speed = NumberRange.new(2, 4)
	end
	if mut == 1 then -- big twinkles so Shiny reads at a glance, even next to Golden frogs
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
		pe.Rate = 14
		pe.Color = ColorSequence.new(Color3.new(1, 1, 1), def.Color)
	end
	if mut >= 1 then
		local l = Instance.new("PointLight")
		l.Name = "MutationLight"
		l.Color = def.Color
		l.Range = if mut == 1 then 6 else 8
		l.Brightness = if mut == 1 then 0.8 else 1.2
		l.Parent = root
	end
end

-- Skin = aura on top (particles + glowing floor ring). Mesh textures untouched; placeholder body tinted.
local SKIN_FX = {
	Cyber = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 10 },
	Galaxy = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 14 },
	Lava = { Texture = "rbxasset://textures/particles/fire_main.dds", Rate = 8 },
	Diamond = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 18 },
	Shadow = { Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 6 },
}
local function applySkin(m: Model, skinKey: string, color: Color3, isMesh: boolean)
	local fx = SKIN_FX[skinKey]
	if not fx then
		return
	end
	local root = m.PrimaryPart :: BasePart
	if not isMesh then
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and (d.Name == "Body" or d.Name == "Foot" or d.Name == "Arm") then
				d.Color = d.Color:Lerp(color, 0.55)
				if skinKey == "Diamond" or skinKey == "Cyber" then
					d.Material = Enum.Material.Glass
				end
			end
		end
	end
	local pe = particles(root, "SkinAura", fx.Texture, color, fx.Rate, 0.6, skinKey == "Shadow" and 0 or 0.7)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.SpreadAngle = Vector2.new(35, 35)
	pe.Speed = NumberRange.new(1, 2)
	local cf, size = m:GetBoundingBox()
	local ring = mkPart({
		Name = "SkinRing", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color, Transparency = 0.45, CastShadow = false,
		Size = Vector3.new(0.1, math.max(size.X, size.Z) + 1, math.max(size.X, size.Z) + 1),
		CFrame = CFrame.new(cf.Position.X, cf.Position.Y - size.Y / 2 + 0.06, cf.Position.Z) * CFrame.Angles(0, 0, math.rad(90)),
	}, m)
end

-- Returns an unparented model whose pivot sits at the CENTRE BOTTOM of its bounds.
function UnitVisuals.Build(code: number, skinKey: string?, skinColor: Color3?): Model
	local eggIndex, tier, mut = GameConfig.Decode(code)
	local rarity = GameConfig.Rarities[tier] or GameConfig.Rarities[1]
	local mascot = cloneMascot()
	local m = mascot or buildPlaceholder(eggIndex, tier)
	m.Name = "Frog_" .. GameConfig.Eggs[eggIndex].Id .. "_" .. rarity.Name
	m:SetAttribute("Code", GameConfig.Encode(eggIndex, tier, mut)) -- full code (drives pearl value)
	m:SetAttribute("Mutation", mut)
	m:SetAttribute("Tier", tier)
	m:SetAttribute("Egg", eggIndex)
	if rarity.Scale ~= 1 then
		m:ScaleTo(m:GetScale() * rarity.Scale)
	end
	addAccessories(m, eggIndex, tier, mascot ~= nil, mut)
	applyMutation(m, mut, mascot ~= nil)
	if skinKey and skinKey ~= "" and skinColor then
		applySkin(m, skinKey, skinColor, mascot ~= nil)
	end
	local cf, size = m:GetBoundingBox()
	local pivotWorld = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
	local root = m.PrimaryPart :: BasePart
	root.PivotOffset = root.CFrame:ToObjectSpace(pivotWorld)
	return m
end

-- Silhouette version for undiscovered Index entries
function UnitVisuals.BuildSilhouette(code: number): Model
	local eggIndex, tier = GameConfig.Decode(code)
	local m = buildPlaceholder(eggIndex, tier)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = Color3.fromRGB(25, 20, 35)
			d.Material = Enum.Material.SmoothPlastic
			d.Reflectance = 0
		end
	end
	return m
end

return UnitVisuals
