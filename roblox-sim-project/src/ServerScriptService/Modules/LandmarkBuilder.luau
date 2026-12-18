-- Builds the Landmark models that stand on a Plot (CONTEXT.md: Landmark).
-- An owned Landmark is built in full. A locked one is a stone plinth with a hologram of the
-- Landmark on top and a sign naming the Rebirth it needs, so a player can see it many runs ahead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local UnitVisuals = require(ReplicatedStorage.Shared.UnitVisuals)

local LandmarkBuilder = {}

local UP = CFrame.Angles(0, 0, math.rad(90)) -- turns a Cylinder part's axis (X) to vertical

local function part(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A flat disc: height h, diameter d, centred at y above origin.
local function disc(parent: Instance, name: string, origin: CFrame, y: number, h: number, d: number, color: Color3, material: Enum.Material?): Part
	return part(parent, name, Enum.PartType.Cylinder, Vector3.new(h, d, d), origin * CFrame.new(0, y, 0) * UP, color, material)
end

local function light(parent: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
end

---------------------------------------------------------------- Lily Fountain (R5)
local SPOUT_FROG = GameConfig.Encode(1, 1, 0)

local function buildFountain(m: Model, o: CFrame)
	local cream = Color3.fromRGB(255, 238, 242)
	local rose = Color3.fromRGB(255, 175, 200)
	local water = Color3.fromRGB(95, 195, 255)
	disc(m, "Basin", o, 0.8, 1.6, 7.4, cream, Enum.Material.Marble)
	disc(m, "Rim", o, 1.65, 0.4, 7.9, rose)
	local pool = disc(m, "Water", o, 1.5, 0.2, 6.6, water)
	pool.Transparency = 0.1
	pool.Reflectance = 0.25
	part(m, "Pillar", Enum.PartType.Cylinder, Vector3.new(3.4, 1.5, 1.5), o * CFrame.new(0, 3.2, 0) * UP, cream, Enum.Material.Marble)
	disc(m, "Bowl", o, 4.9, 0.7, 4.4, rose)
	local bowlWater = disc(m, "BowlWater", o, 5.27, 0.12, 3.8, water)
	bowlWater.Transparency = 0.1
	bowlWater.Reflectance = 0.25
	-- a little frog on top spits the water
	local frog = UnitVisuals.Build(SPOUT_FROG)
	local tag = frog:FindFirstChild("Tag", true)
	if tag then
		tag:Destroy()
	end
	frog:ScaleTo(frog:GetScale() * 1.15)
	frog.Name = "SpoutFrog"
	frog:PivotTo(o * CFrame.new(0, 5.35, 0))
	for _, d in frog:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	frog.Parent = m
	local _, fsize = frog:GetBoundingBox()
	for i = 1, 5 do
		local a = i * math.pi * 2 / 5 + 0.4
		local pos = CFrame.new(math.cos(a) * 2.5, 0, math.sin(a) * 2.5)
		disc(m, "LilyPad", o * pos, 1.65, 0.12, 1.4, Color3.fromRGB(120, 205, 110))
		part(m, "LilyFlower", Enum.PartType.Ball, Vector3.new(0.6, 0.6, 0.6), o * pos * CFrame.new(0, 1.9, 0), if i % 2 == 0 then Color3.fromRGB(255, 160, 200) else Color3.fromRGB(255, 235, 140))
	end
	local anchor = part(m, "SpoutAnchor", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), o * CFrame.new(0, 5.35 + fsize.Y * 0.95, 0), cream)
	anchor.Transparency = 1
	local att = Instance.new("Attachment")
	att.Name = "Spout"
	att.Parent = anchor
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Spray"
	pe.Color = ColorSequence.new(Color3.fromRGB(235, 250, 255), Color3.fromRGB(120, 205, 255))
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0.15) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.7) })
	pe.Lifetime = NumberRange.new(0.9, 1.2)
	pe.Rate = 70
	pe.Speed = NumberRange.new(7, 9)
	pe.SpreadAngle = Vector2.new(18, 18)
	pe.Acceleration = Vector3.new(0, -22, 0)
	pe.LightEmission = 0.3
	pe.Parent = att
end

---------------------------------------------------------------- Lantern Pond (R10)
local function buildLanterns(m: Model, o: CFrame)
	local pond = disc(m, "Water", o, 0.18, 0.3, 7.2, Color3.fromRGB(95, 190, 235), Enum.Material.Glass)
	pond.Transparency = 0.15
	for i = 1, 12 do
		local a = i * math.pi * 2 / 12
		local s = 0.9 + (i % 3) * 0.2
		part(m, "Stone", Enum.PartType.Ball, Vector3.new(s, s, s), o * CFrame.new(math.cos(a) * 3.8, 0.25, math.sin(a) * 3.8), Color3.fromRGB(190, 180, 205))
	end
	local warm = Color3.fromRGB(255, 190, 110)
	-- three lanterns: both sides and the side facing the frogs; none against the back fence
	for _, a in { 0, -math.pi / 2, math.pi } do
		local base = o * CFrame.new(math.cos(a) * 4.2, 0, math.sin(a) * 4.2)
		part(m, "Post", Enum.PartType.Cylinder, Vector3.new(4.2, 0.4, 0.4), base * CFrame.new(0, 2.1, 0) * UP, Color3.fromRGB(120, 85, 65))
		local lamp = part(m, "Lantern", Enum.PartType.Block, Vector3.new(0.95, 1.15, 0.95), base * CFrame.new(0, 4.6, 0), warm, Enum.Material.Neon)
		light(lamp, warm, 12, 1.2)
		part(m, "Cap", Enum.PartType.Block, Vector3.new(1.35, 0.25, 1.35), base * CFrame.new(0, 5.3, 0), Color3.fromRGB(210, 80, 70))
	end
	for i = 1, 3 do
		local a = i * math.pi * 2 / 3
		local pos = o * CFrame.new(math.cos(a) * 1.6, 0, math.sin(a) * 1.6)
		disc(m, "Pad", pos, 0.38, 0.1, 1.4, Color3.fromRGB(120, 205, 110))
		local f = part(m, "Floater", Enum.PartType.Ball, Vector3.new(0.6, 0.6, 0.6), pos * CFrame.new(0, 0.75, 0), Color3.fromRGB(255, 210, 140), Enum.Material.Neon)
		light(f, warm, 6, 0.6)
	end
end

---------------------------------------------------------------- Giant Mochi Frog (R15)
local STATUE_CODE = GameConfig.Encode(1, GameConfig.SecretTier, 0)

local function buildStatue(m: Model, o: CFrame)
	local cream = Color3.fromRGB(255, 244, 225)
	disc(m, "Pedestal", o, 0.75, 1.5, 6.6, cream, Enum.Material.Marble)
	disc(m, "Trim", o, 1.55, 0.25, 6.9, Color3.fromRGB(255, 205, 80), Enum.Material.Neon)
	local frog = UnitVisuals.Build(STATUE_CODE)
	local tag = frog:FindFirstChild("Tag", true)
	if tag then
		tag:Destroy()
	end
	frog:ScaleTo(frog:GetScale() * 2.6)
	frog.Name = "Frog"
	frog:PivotTo(o * CFrame.new(0, 1.65, 0))
	for _, d in frog:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	frog.Parent = m
	local _, size = frog:GetBoundingBox()
	local mouth = Instance.new("Attachment")
	mouth.Name = "Mouth"
	mouth.Parent = m.Pedestal
	-- in pedestal space the cylinder axis is X, so world up is +X; push toward the entrance (-Z of o)
	mouth.WorldPosition = (o * CFrame.new(0, 1.65 + size.Y * 0.45, -size.Z * 0.45)).Position
end

---------------------------------------------------------------- Aurora Canopy (R20)
local AURORA = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 255, 215)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(165, 135, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 220)),
})

local function buildSpire(m: Model, o: CFrame)
	disc(m, "Base", o, 0.4, 0.8, 3.2, Color3.fromRGB(225, 220, 245), Enum.Material.Marble)
	local c1 = part(m, "Crystal", Enum.PartType.Block, Vector3.new(1.2, 6, 1.2), o * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, math.rad(45), math.rad(6)), Color3.fromRGB(150, 235, 255), Enum.Material.Glass)
	c1.Transparency = 0.15
	local c2 = part(m, "Crystal2", Enum.PartType.Block, Vector3.new(0.8, 3.6, 0.8), o * CFrame.new(0.9, 2.4, 0.3) * CFrame.Angles(0, math.rad(20), math.rad(-18)), Color3.fromRGB(190, 160, 255), Enum.Material.Glass)
	c2.Transparency = 0.15
	light(c1, Color3.fromRGB(160, 220, 255), 14, 1)
end

local function buildCanopy(m: Model, o: CFrame, floor: BasePart)
	buildSpire(m, o)
	local half = floor.Size.X / 2 - 2.5
	local postH = 18
	local corners = {}
	for i, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local base = floor.CFrame * CFrame.new(c[1] * half, floor.Size.Y / 2, c[2] * half)
		part(m, "CanopyPost" .. i, Enum.PartType.Cylinder, Vector3.new(postH, 0.4, 0.4), base * CFrame.new(0, postH / 2, 0) * UP, Color3.fromRGB(235, 230, 255), Enum.Material.Marble)
		local gem = part(m, "CanopyGem" .. i, Enum.PartType.Ball, Vector3.new(1.2, 1.2, 1.2), base * CFrame.new(0, postH + 0.4, 0), Color3.fromRGB(170, 230, 255), Enum.Material.Neon)
		local att = Instance.new("Attachment")
		att.Parent = gem
		corners[i] = att
	end
	-- glowing ribbons that arc up between the posts, high over the frogs
	local function ribbon(a0: Attachment, a1: Attachment, curve: number, width: number)
		local b = Instance.new("Beam")
		b.Name = "Aurora"
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = AURORA
		b.Width0 = width
		b.Width1 = width
		b.CurveSize0 = curve
		b.CurveSize1 = curve
		b.Segments = 30
		b.FaceCamera = true
		b.LightEmission = 0.8
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.5, 0.5),
			NumberSequenceKeypoint.new(1, 0.85),
		})
		b.Parent = a0.Parent
	end
	-- attachments point +X by default; tilt them up so CurveSize bows the ribbons skyward
	for _, att in corners do
		att.Axis = Vector3.new(0, 1, 0)
		att.SecondaryAxis = Vector3.new(1, 0, 0)
	end
	for i = 1, 4 do
		ribbon(corners[i], corners[(i % 4) + 1], 6, 1)
	end
	ribbon(corners[1], corners[3], 10, 1.4)
	ribbon(corners[2], corners[4], 10, 1.4)
end

---------------------------------------------------------------- Honeycomb (R25)
local function buildHoneycomb(m: Model, o: CFrame)
	local amber = Color3.fromRGB(255, 186, 70)
	local cream = Color3.fromRGB(255, 236, 200)
	disc(m, "Base", o, 0.45, 0.9, 6.2, cream, Enum.Material.Marble)
	local comb = disc(m, "Comb", o, 1.35, 1.5, 4.6, amber, Enum.Material.Neon)
	disc(m, "CombTop", o, 2.55, 1.05, 3.2, Color3.fromRGB(255, 210, 90))
	light(comb, amber, 12, 0.9)
	for i = 1, 6 do
		local a = i * math.pi / 3
		local drop = part(
			m,
			"Drip",
			Enum.PartType.Ball,
			Vector3.new(0.5, 0.75, 0.5),
			o * CFrame.new(math.cos(a) * 1.7, 0.85, math.sin(a) * 1.7),
			amber,
			Enum.Material.Neon
		)
		light(drop, amber, 5, 0.35)
	end
end

local BUILDERS = {
	Fountain = buildFountain,
	Lanterns = buildLanterns,
	Statue = buildStatue,
	Honeycomb = buildHoneycomb,
}

---------------------------------------------------------------- locked look
local GHOST = Color3.fromRGB(185, 215, 255)

local function ghostify(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Beam") or d:IsA("SurfaceAppearance") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
			d.Material = Enum.Material.Glass
			d.Color = GHOST
			d.Reflectance = 0.1
			d.Transparency = math.max(d.Transparency, 0.45)
		end
	end
end

local function sign(m: Model, landmark: any, height: number, o: CFrame)
	local anchor = part(m, "SignAnchor", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), o * CFrame.new(0, height, 0), Color3.new(1, 1, 1))
	anchor.Transparency = 1
	local bb = Instance.new("BillboardGui")
	bb.Name = "LandmarkSign"
	-- sized in studs so far signs shrink and don't stack up over the Plot
	bb.Size = UDim2.fromScale(5.2, 1.85)
	bb.MaxDistance = 140
	bb.LightInfluence = 0
	bb.Parent = anchor
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(40, 28, 56)
	bg.BackgroundTransparency = 0.15
	bg.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = bg
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(255, 210, 90)
	stroke.Parent = bg
	local top = Instance.new("TextLabel")
	top.BackgroundTransparency = 1
	top.Size = UDim2.new(1, -12, 0.5, 0)
	top.Position = UDim2.fromOffset(6, 3)
	top.Font = Enum.Font.FredokaOne
	top.TextScaled = true
	top.TextColor3 = Color3.fromRGB(255, 215, 90)
	top.Text = "REBIRTH " .. landmark.Rebirth
	top.Parent = bg
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, -12, 0.42, 0)
	name.Position = UDim2.new(0, 6, 0.52, 0)
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.Text = landmark.Name
	name.Parent = bg
end

function LandmarkBuilder.Build(landmark: any, origin: CFrame, floor: BasePart, owned: boolean): Model
	local m = Instance.new("Model")
	m.Name = landmark.Id
	m:SetAttribute("Owned", owned)
	m:SetAttribute("Rebirth", landmark.Rebirth)
	if owned then
		if landmark.Id == "Canopy" then
			buildCanopy(m, origin, floor)
		else
			BUILDERS[landmark.Id](m, origin)
		end
	else
		disc(m, "Plinth", origin, 0.4, 0.8, 5.4, Color3.fromRGB(170, 165, 185), Enum.Material.Slate)
		disc(m, "PlinthTrim", origin, 0.85, 0.12, 5.6, Color3.fromRGB(235, 200, 120))
		local ghost = Instance.new("Model")
		ghost.Name = "Ghost"
		local scale = 0.85
		local lift = origin * CFrame.new(0, 0.9, 0)
		if landmark.Id == "Canopy" then
			buildSpire(ghost, lift)
		else
			BUILDERS[landmark.Id](ghost, lift)
		end
		ghostify(ghost)
		ghost.WorldPivot = lift
		ghost:ScaleTo(scale)
		ghost.Parent = m
		local _, size = ghost:GetBoundingBox()
		sign(m, landmark, 0.9 + size.Y + 2.2, origin)
	end
	m.WorldPivot = origin
	return m
end

return LandmarkBuilder
