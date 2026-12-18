-- Builds a frog model for a unit code (mutation*100 + eggIndex*10 + tier; plain tiers 1-6 also accepted).
-- If ReplicatedStorage.Assets.MascotModel exists it is cloned; Egg 1 keeps its original baked pink look,
-- while Egg Families 2-6, Mutations, and Paid Skins tint the mesh via SurfaceAppearance (preserving eyes/blush)
-- plus distinct 3D family accessories, materials, highlights, and particle auras.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(script.Parent.GameConfig)

local UnitVisuals = {}

local BASE_HEIGHT = 3
local PINK = Color3.fromRGB(255, 160, 195)

-- per egg family look (Tint is applied via SurfaceAppearance on MascotModel for Egg Families 2-6)
local FAMILY = {
	[1] = { Body = PINK, Material = Enum.Material.SmoothPlastic, Reflectance = 0 },
	[2] = { Body = Color3.fromRGB(255, 205, 70), Tint = Color3.fromRGB(255, 218, 95), Material = Enum.Material.SmoothPlastic, Reflectance = 0.25, Glow = Color3.fromRGB(255, 215, 90) },
	[3] = { Body = Color3.fromRGB(95, 70, 200), Tint = Color3.fromRGB(150, 110, 255), Material = Enum.Material.SmoothPlastic, Reflectance = 0.1, Glow = Color3.fromRGB(150, 120, 255), Stars = true },
	[4] = { Body = Color3.fromRGB(120, 235, 215), Tint = Color3.fromRGB(140, 255, 235), Material = Enum.Material.SmoothPlastic, Reflectance = 0.2, Glow = Color3.fromRGB(255, 170, 240), Stars = true },
	[5] = { Body = Color3.fromRGB(110, 195, 95), Tint = Color3.fromRGB(145, 235, 125), Material = Enum.Material.SmoothPlastic, Reflectance = 0.05, Glow = Color3.fromRGB(140, 230, 120) },
	[6] = { Body = Color3.fromRGB(45, 55, 140), Tint = Color3.fromRGB(130, 165, 255), Material = Enum.Material.SmoothPlastic, Reflectance = 0.15, Glow = Color3.fromRGB(160, 190, 255), Stars = true },
	[7] = { Body = Color3.fromRGB(255, 160, 195), Tint = Color3.fromRGB(255, 185, 210), Material = Enum.Material.SmoothPlastic, Reflectance = 0.12, Glow = Color3.fromRGB(255, 170, 205) },
	[8] = { Body = Color3.fromRGB(255, 120, 105), Tint = Color3.fromRGB(255, 150, 130), Material = Enum.Material.SmoothPlastic, Reflectance = 0.18, Glow = Color3.fromRGB(255, 130, 110) },
	[9] = { Body = Color3.fromRGB(150, 220, 255), Tint = Color3.fromRGB(180, 245, 255), Material = Enum.Material.SmoothPlastic, Reflectance = 0.22, Glow = Color3.fromRGB(170, 255, 220), Stars = true },
	[10] = { Body = Color3.fromRGB(255, 190, 70), Tint = Color3.fromRGB(255, 210, 120), Material = Enum.Material.SmoothPlastic, Reflectance = 0.2, Glow = Color3.fromRGB(255, 170, 50) },
	[11] = { Body = Color3.fromRGB(210, 205, 230), Tint = Color3.fromRGB(230, 225, 245), Material = Enum.Material.SmoothPlastic, Reflectance = 0.08, Glow = Color3.fromRGB(200, 190, 230) },
	[12] = { Body = Color3.fromRGB(190, 220, 80), Tint = Color3.fromRGB(210, 240, 110), Material = Enum.Material.SmoothPlastic, Reflectance = 0.16, Glow = Color3.fromRGB(170, 255, 90), Stars = true },
}

-- Applies a vibrant tint to MascotModel at runtime without touching Plugin-only SurfaceAppearance.ColorMap.
-- Uses a vivid Highlight fill (which preserves baked eyes/blush) + MeshPart Material/Transparency swaps.
local function tintMascotMesh(m: Model, tint: Color3, alpha: number?, material: Enum.Material?)
	local h = m:FindFirstChild("VariantTint") :: Highlight?
	if not h then
		h = Instance.new("Highlight")
		h.Name = "VariantTint"
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.OutlineTransparency = 0.25
		h.Parent = m
	end
	h.FillColor = tint
	h.OutlineColor = tint
	h.FillTransparency = 0.42
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") then
			if alpha then
				d.Transparency = alpha
			end
			if material then
				d.Material = material
			end
		end
	end
end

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

	if isMesh and fam.Tint then
		tintMascotMesh(m, fam.Tint)
	end

	-- Distinct 3D Egg Family accessories so every family reads at a glance
	if eggIndex == 2 then -- Golden: floating gold coin crest
		mkPart({ Name = "GoldenCrest", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.16, 0.9, 0.9), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 220, 75), CFrame = CFrame.new(center.X, topY + 0.35, center.Z - 0.1) * CFrame.Angles(0, math.rad(90), 0) }, fx)
	elseif eggIndex == 5 then -- Marsh: lily-pad leaf hat + pink lotus bud
		mkPart({ Name = "LilyPad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.16, 2.3, 2.3), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(90, 195, 85), CFrame = CFrame.new(center.X, topY - 0.05, center.Z) * CFrame.Angles(0, 0, math.rad(90)) }, fx)
		mkPart({ Name = "LotusBud", Shape = Enum.PartType.Ball, Size = Vector3.new(0.65, 0.55, 0.65), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 150, 210), CFrame = CFrame.new(center.X + 0.55, topY + 0.22, center.Z - 0.25) }, fx)
	elseif eggIndex == 3 then -- Cosmic: orbiting neon planet + ring
		local ring = mkPart({ Name = "CosmicRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, size.X + 1.3, size.X + 1.3), Material = Enum.Material.Neon, Color = Color3.fromRGB(150, 110, 255), Transparency = 0.35, CFrame = CFrame.new(center.X, center.Y + 0.1, center.Z) * CFrame.Angles(math.rad(16), 0, math.rad(90)) }, fx)
		ring.CastShadow = false
		mkPart({ Name = "CosmicOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(0.45, 0.45, 0.45), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 235, 130), CFrame = CFrame.new(center.X + size.X * 0.65, center.Y + 0.55, center.Z) }, fx)
	elseif eggIndex == 6 then -- Moon: glowing crescent moon overhead
		mkPart({ Name = "MoonOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(0.75, 0.75, 0.22), Material = Enum.Material.Neon, Color = Color3.fromRGB(190, 215, 255), CFrame = CFrame.new(center.X, topY + 0.65, center.Z) }, fx)
		mkPart({ Name = "MoonShadow", Shape = Enum.PartType.Ball, Size = Vector3.new(0.62, 0.62, 0.26), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(35, 42, 95), CFrame = CFrame.new(center.X + 0.22, topY + 0.72, center.Z - 0.02) }, fx)
	elseif eggIndex == 7 then -- Petal: blossom on top
		mkPart({ Name = "PetalBloom", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.45, 0.7), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 150, 190), CFrame = CFrame.new(center.X, topY + 0.35, center.Z) }, fx)
	elseif eggIndex == 8 then -- Coral: a small branch
		mkPart({ Name = "CoralBranch", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.28, 0.28), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 110, 100), CFrame = CFrame.new(center.X, topY + 0.4, center.Z) * CFrame.Angles(0, 0, math.rad(70)) }, fx)
	elseif eggIndex == 9 then -- Aurora: a pale band overhead
		mkPart({ Name = "AuroraBand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 2.4, 2.4), Material = Enum.Material.Neon, Color = Color3.fromRGB(160, 255, 220), Transparency = 0.35, CFrame = CFrame.new(center.X, topY + 0.7, center.Z) * CFrame.Angles(math.rad(70), 0, math.rad(90)) }, fx)
	elseif eggIndex == 10 then -- Honey: a dripping comb
		mkPart({ Name = "HoneyComb", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.22, 1.1, 1.1), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 180, 40), CFrame = CFrame.new(center.X, topY + 0.3, center.Z) * CFrame.Angles(0, 0, math.rad(90)) }, fx)
	elseif eggIndex == 11 then -- Mist: a pale ring
		mkPart({ Name = "MistRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.08, size.X + 0.8, size.X + 0.8), Material = Enum.Material.Neon, Color = Color3.fromRGB(220, 215, 245), Transparency = 0.4, CFrame = CFrame.new(center.X, center.Y + 0.2, center.Z) * CFrame.Angles(math.rad(18), 0, math.rad(90)) }, fx)
	elseif eggIndex == 12 then -- Starfruit: a small star overhead
		mkPart({ Name = "StarPoint", Shape = Enum.PartType.Ball, Size = Vector3.new(0.55, 0.55, 0.55), Material = Enum.Material.Neon, Color = Color3.fromRGB(230, 255, 120), CFrame = CFrame.new(center.X, topY + 0.55, center.Z) }, fx)
	elseif eggIndex == 4 then -- Rainbow: pastel tri-color arc behind the frog
		local arcColors = { Color3.fromRGB(255, 105, 165), Color3.fromRGB(255, 225, 90), Color3.fromRGB(100, 245, 225) }
		for idx, col in arcColors do
			local r = 1.7 + idx * 0.28
			for step = -2, 2 do
				local a = math.rad(step * 28)
				mkPart({ Name = "RainbowArc", Shape = Enum.PartType.Ball, Size = Vector3.new(0.32, 0.32, 0.32), Material = Enum.Material.Neon, Color = col, CFrame = CFrame.new(center.X + math.sin(a) * r, center.Y + math.cos(a) * r * 0.85, center.Z + 0.9) }, fx)
			end
		end
	end

	if tier >= 2 then
		particles(root, "Sparkles", "rbxassetid://101390933957800", rarity.Color, ({ 0, 2, 4, 7, 12, 24 })[tier], 0.35)
	end
	if fam.Stars then
		particles(root, "Stars", "rbxassetid://101390933957800", Color3.fromRGB(255, 255, 255), 6, 0.2, 1)
	end
	-- Highlight: rarity outline (Epic+), and on meshes the egg family is shown as a soft fill.
	-- Rare frogs rely on sparkles + their tag: outlines on every Rare made crowded plots look noisy
	-- and burned through the engine's ~31-highlight budget. WorldFX enables only the nearest ones.
	if tier >= 4 or (isMesh and fam.Glow) then
		local h = Instance.new("Highlight")
		h.Name = "RarityGlow"
		h.OutlineColor = tier >= 4 and rarity.Color or (fam.Glow :: Color3)
		h.FillColor = fam.Glow or rarity.Color
		h.FillTransparency = (isMesh and fam.Glow) and 0.82 or (tier >= 6 and 0.85 or 1)
		h.OutlineTransparency = tier >= 4 and 0.15 or 0.65
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = m
	end
	-- crown sits ON the head (band sunk slightly into the top of the bounds) instead of floating
	local crownY = topY - 0.12
	if tier == 4 or tier >= 6 then -- halo (Secret: floats just above the crown spikes)
		local haloY = if tier >= 6 then crownY + 1.25 else topY + 0.45
		local halo = mkPart({ Name = "Halo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 2.2, 2.2), Material = Enum.Material.SmoothPlastic, Color = tier >= 6 and Color3.fromRGB(255, 236, 150) or rarity.Color, CastShadow = false, CFrame = CFrame.new(center.X, haloY, center.Z) * CFrame.Angles(0, 0, math.rad(90)) }, fx)
		halo.Transparency = 0.2
	end
	if tier >= 5 then -- crown
		local gold = Color3.fromRGB(255, 205, 50)
		mkPart({ Name = "CrownBand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, 1.5, 1.5), Material = Enum.Material.Metal, Color = gold, CFrame = CFrame.new(center.X, crownY, center.Z) * CFrame.Angles(0, 0, math.rad(90)) }, fx)
		for i = 0, 4 do
			local a = math.rad(i * 72)
			mkPart({ Name = "CrownSpike", Size = Vector3.new(0.25, 0.55, 0.25), Material = Enum.Material.Metal, Color = gold, CFrame = CFrame.new(center.X + math.cos(a) * 0.62, crownY + 0.45, center.Z + math.sin(a) * 0.62) }, fx)
		end
		mkPart({ Name = "CrownGem", Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3), Material = Enum.Material.SmoothPlastic, Color = rarity.Color, CFrame = CFrame.new(center.X, crownY + 0.1, center.Z - 0.75) }, fx)
		-- soft rim light only: brighter lights blew the mascot's glossy eyes out to white blobs under bloom
		local light = Instance.new("PointLight")
		light.Color = rarity.Color
		light.Range = tier >= 6 and 9 or 7
		light.Brightness = tier >= 6 and 0.7 or 0.45
		light.Parent = root
	end

	-- name tag (Rare+ or any mutation). Fixed pixel size so every tag reads the same; WorldFX hides
	-- tags that would overlap a nearer tag or the HUD, so a crowded plot never piles labels up.
	local mutDef = GameConfig.Mutations[mut]
	if tier < 3 and not mutDef then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "Tag"
	bb.Size = UDim2.fromOffset(150, 30)
	bb.StudsOffsetWorldSpace = Vector3.new(0, size.Y / 2 + (tier >= 6 and 2.6 or (tier >= 5 and 1.4 or 0.9)), 0)
	bb.MaxDistance = 40
	bb.LightInfluence = 0
	bb.Parent = root
	-- dark pill behind the text so overlapping tags stay legible
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundColor3 = Color3.fromRGB(40, 28, 56)
	tl.BackgroundTransparency = 0.12
	tl.Font = Enum.Font.FredokaOne
	tl.TextScaled = true
	tl.Text = (if mutDef then mutDef.Name .. " " else "") .. GameConfig.Eggs[eggIndex].Prefix .. rarity.Name
	tl.TextColor3 = if mutDef then mutDef.Color else rarity.Color
	if mutDef then
		bb.Size = UDim2.fromOffset(190, 30)
	end
	tl.TextStrokeTransparency = 1
	local ts = Instance.new("UIStroke")
	ts.Thickness = 1.5
	ts.Color = Color3.fromRGB(25, 15, 35)
	ts.Parent = tl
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
	if isMesh then
		if mut == 1 then
			tintMascotMesh(m, Color3.fromRGB(255, 225, 95), nil, Enum.Material.Foil)
		elseif mut == 2 then
			tintMascotMesh(m, Color3.fromRGB(145, 235, 255), 0.18, Enum.Material.Glass)
		else
			tintMascotMesh(m, Color3.fromRGB(255, 90, 235), nil, Enum.Material.Neon)
		end
	else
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
	local pe = particles(root, "MutationFX", "rbxassetid://101390933957800", def.Color, ({ 8, 10, 16 })[mut] or 8, if mut == 3 then 0.5 else 0.4, 1)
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
		l.Range = 6
		l.Brightness = if mut == 1 then 0.4 else 0.6
		l.Parent = root
	end
end

-- Skin = aura on top (particles + glowing floor ring). Mesh textures untouched; placeholder body tinted.
local SKIN_FX = {
	Cyber = { Texture = "rbxassetid://101390933957800", Rate = 10 },
	Galaxy = { Texture = "rbxassetid://101390933957800", Rate = 14 },
	Lava = { Texture = "rbxasset://textures/particles/fire_main.dds", Rate = 8 },
	Diamond = { Texture = "rbxassetid://101390933957800", Rate = 18 },
	Shadow = { Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 6 },
}
local function applySkin(m: Model, skinKey: string, color: Color3, isMesh: boolean)
	local fx = SKIN_FX[skinKey]
	if not fx then
		return
	end
	local root = m.PrimaryPart :: BasePart
	if isMesh then
		local skinMat = if skinKey == "Diamond" then Enum.Material.Glass
			elseif skinKey == "Cyber" then Enum.Material.Neon
			elseif skinKey == "Lava" then Enum.Material.CrackedLava
			elseif skinKey == "Shadow" then Enum.Material.ForceField
			else Enum.Material.Foil
		tintMascotMesh(m, color:Lerp(Color3.new(1, 1, 1), skinKey == "Shadow" and 0.15 or 0.2), skinKey == "Diamond" and 0.12 or nil, skinMat)
	else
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

-- Silhouette version for undiscovered Index entries (uses MascotModel when available)
function UnitVisuals.BuildSilhouette(code: number): Model
	local eggIndex, tier = GameConfig.Decode(code)
	local m = cloneMascot() or buildPlaceholder(eggIndex, tier)
	for _, d in m:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			d:Destroy()
		elseif d:IsA("MeshPart") then
			d.TextureID = ""
			d.Color = Color3.fromRGB(25, 20, 35)
			d.Material = Enum.Material.SmoothPlastic
			d.Reflectance = 0
		elseif d:IsA("BasePart") then
			d.Color = Color3.fromRGB(25, 20, 35)
			d.Material = Enum.Material.SmoothPlastic
			d.Reflectance = 0
		end
	end
	return m
end

return UnitVisuals
