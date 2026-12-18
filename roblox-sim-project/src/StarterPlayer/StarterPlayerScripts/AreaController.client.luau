-- Pond areas on the client: entry banner, per-area lighting/water/music mood, and gate visuals
-- (local barrier collision + unlock prompt text). The server owns unlocks and kicks out
-- anyone inside a locked area, so everything here is presentation.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local Notify = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify") :: RemoteEvent

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("MochiHud") :: ScreenGui
local terrain = workspace.Terrain

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 25, 50)

---------------------------------------------------------------- mood presets
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
local grade = Lighting:FindFirstChild("MochiGrade") :: ColorCorrectionEffect?

type Mood = { [string]: any }
local function capture(): Mood
	return {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		AtmColor = atmosphere and atmosphere.Color,
		AtmDecay = atmosphere and atmosphere.Decay,
		AtmDensity = atmosphere and atmosphere.Density,
		AtmHaze = atmosphere and atmosphere.Haze,
		Tint = grade and grade.TintColor,
		Water = terrain.WaterColor,
	}
end
local DEFAULT = capture()

local MOODS: { [string]: Mood } = {
	Marsh = {
		AtmColor = Color3.fromRGB(205, 232, 200),
		AtmDecay = Color3.fromRGB(150, 200, 150),
		AtmDensity = 0.36,
		AtmHaze = 1.6,
		Tint = Color3.fromRGB(242, 255, 236),
		Water = Color3.fromRGB(70, 160, 140),
	},
	Petal = {
		AtmColor = Color3.fromRGB(255, 210, 225),
		AtmDecay = Color3.fromRGB(230, 160, 185),
		AtmDensity = 0.32,
		AtmHaze = 1.4,
		Tint = Color3.fromRGB(255, 236, 244),
		Water = Color3.fromRGB(120, 190, 175),
	},
	Coral = {
		ClockTime = 16.2,
		Brightness = 2.1,
		Ambient = Color3.fromRGB(160, 100, 90),
		OutdoorAmbient = Color3.fromRGB(200, 140, 120),
		AtmColor = Color3.fromRGB(255, 180, 160),
		AtmDecay = Color3.fromRGB(180, 90, 80),
		AtmDensity = 0.28,
		AtmHaze = 1.1,
		Tint = Color3.fromRGB(255, 230, 220),
		Water = Color3.fromRGB(40, 140, 160),
	},
	Aurora = {
		ClockTime = 2.2,
		Brightness = 1.8,
		Ambient = Color3.fromRGB(80, 110, 140),
		OutdoorAmbient = Color3.fromRGB(120, 160, 190),
		AtmColor = Color3.fromRGB(140, 220, 255),
		AtmDecay = Color3.fromRGB(90, 70, 160),
		AtmDensity = 0.34,
		AtmHaze = 1.5,
		Tint = Color3.fromRGB(220, 245, 255),
		Water = Color3.fromRGB(20, 50, 90),
	},
	Honey = {
		ClockTime = 15.5,
		Brightness = 2.4,
		Ambient = Color3.fromRGB(180, 130, 70),
		OutdoorAmbient = Color3.fromRGB(220, 170, 90),
		AtmColor = Color3.fromRGB(255, 210, 140),
		AtmDecay = Color3.fromRGB(200, 140, 60),
		AtmDensity = 0.3,
		AtmHaze = 1.3,
		Tint = Color3.fromRGB(255, 236, 200),
		Water = Color3.fromRGB(180, 140, 50),
	},
	Mist = {
		ClockTime = 7.2,
		Brightness = 1.7,
		Ambient = Color3.fromRGB(150, 145, 170),
		OutdoorAmbient = Color3.fromRGB(180, 175, 200),
		AtmColor = Color3.fromRGB(210, 205, 230),
		AtmDecay = Color3.fromRGB(160, 150, 190),
		AtmDensity = 0.42,
		AtmHaze = 2.1,
		Tint = Color3.fromRGB(235, 230, 245),
		Water = Color3.fromRGB(120, 130, 160),
	},
	Star = {
		ClockTime = 20.4,
		Brightness = 2.0,
		Ambient = Color3.fromRGB(90, 110, 50),
		OutdoorAmbient = Color3.fromRGB(140, 160, 70),
		AtmColor = Color3.fromRGB(180, 210, 90),
		AtmDecay = Color3.fromRGB(80, 60, 120),
		AtmDensity = 0.32,
		AtmHaze = 1.4,
		Tint = Color3.fromRGB(240, 255, 210),
		Water = Color3.fromRGB(30, 70, 50),
	},
	Lagoon = {
		ClockTime = 0.3,
		Brightness = 1.6,
		Ambient = Color3.fromRGB(90, 90, 140),
		OutdoorAmbient = Color3.fromRGB(120, 125, 185),
		AtmColor = Color3.fromRGB(120, 130, 200),
		AtmDecay = Color3.fromRGB(60, 70, 140),
		AtmDensity = 0.3,
		AtmHaze = 1,
		Tint = Color3.fromRGB(225, 228, 255),
		Water = Color3.fromRGB(30, 55, 115),
	},
}

local moodTweens: { Tween } = {}
local function musicFolder(): Folder?
	local f = SoundService:FindFirstChild("MochiSfx")
	return f and f:FindFirstChild("Music") :: Folder?
end
local areaTrackCursor: { [string]: number } = {}
local function crossfadeMusic(areaId: string, info: TweenInfo)
	local mf = musicFolder()
	if not mf then
		return
	end
	local targetArea = if mf:FindFirstChild(areaId .. "_1") then areaId else "Default"
	if mf:GetAttribute("ActiveArea") == targetArea then
		return
	end
	local tracks: { AudioPlayer } = {}
	for _, child in mf:GetChildren() do
		if child:IsA("AudioPlayer") and string.sub(child.Name, 1, #targetArea + 1) == targetArea .. "_" then
			table.insert(tracks, child)
		end
	end
	if #tracks == 0 then
		return
	end
	table.sort(tracks, function(a, b)
		return a.Name < b.Name
	end)
	local nextIdx = ((areaTrackCursor[targetArea] or 0) % #tracks) + 1
	areaTrackCursor[targetArea] = nextIdx
	local targetTrackName = tracks[nextIdx].Name
	mf:SetAttribute("ActiveArea", targetArea)
	mf:SetAttribute("ActiveTrack", targetTrackName)
	for _, child in mf:GetChildren() do
		if child:IsA("AudioPlayer") then
			local isTarget = child.Name == targetTrackName
			if isTarget then
				if not child.IsPlaying then
					child:Play()
				end
			end
			local t = TweenService:Create(child, info, { Volume = if isTarget then GameConfig.MusicVolume else 0 })
			t:Play()
			table.insert(moodTweens, t)
		end
	end
end
local function applyMood(id: string)
	for _, t in moodTweens do
		t:Cancel()
	end
	table.clear(moodTweens)
	local target = table.clone(DEFAULT)
	for k, v in MOODS[id] or {} do
		target[k] = v
	end
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Sine)
	local function tw(obj: Instance?, props: { [string]: any })
		if obj then
			local t = TweenService:Create(obj, info, props)
			t:Play()
			table.insert(moodTweens, t)
		end
	end
	-- ClockTime: handle 24h wraparound smoothly when entering Lagoon night (e.g. 14.5 -> 24.3 -> 0.3)
	local ctTarget = target.ClockTime
	if math.abs(Lighting.ClockTime - ctTarget) > 12 then
		Lighting.ClockTime = if Lighting.ClockTime > ctTarget then Lighting.ClockTime - 24 else Lighting.ClockTime + 24
	end
	tw(Lighting, { ClockTime = ctTarget, Brightness = target.Brightness, Ambient = target.Ambient, OutdoorAmbient = target.OutdoorAmbient })
	if atmosphere then
		tw(atmosphere, { Color = target.AtmColor, Decay = target.AtmDecay, Density = target.AtmDensity, Haze = target.AtmHaze })
	end
	if grade then
		tw(grade, { TintColor = target.Tint })
	end
	tw(terrain, { WaterColor = target.Water })
	crossfadeMusic(id, info)
end

---------------------------------------------------------------- entry banner
local banner = Instance.new("Frame")
banner.Name = "AreaBanner"
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Position = UDim2.fromScale(0.5, 0.3)
banner.Size = UDim2.fromOffset(640, 120)
banner.BackgroundTransparency = 1
banner.Visible = false
banner.Parent = gui
local function lbl(name: string, y: number, h: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Size = UDim2.new(1, 0, 0, h)
	l.Position = UDim2.fromOffset(0, y)
	local s = Instance.new("UIStroke")
	s.Thickness = 4
	s.Color = INK
	s.Parent = l
	l.Parent = banner
	return l
end
local bTitle = lbl("Title", 0, 72)
local bSub = lbl("Sub", 76, 36)
local bannerToken = 0
local function showBanner(title: string, sub: string, color: Color3)
	bannerToken += 1
	local my = bannerToken
	bTitle.Text = title
	bTitle.TextColor3 = color
	bSub.Text = sub
	banner.Visible = true
	for _, l in { bTitle, bSub } do
		l.TextTransparency = 1;
		(l:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 1
		TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 0 }):Play()
		TweenService:Create(l:FindFirstChildOfClass("UIStroke") :: UIStroke, TweenInfo.new(0.5), { Transparency = 0 }):Play()
	end
	banner.Position = UDim2.fromScale(0.5, 0.33)
	TweenService:Create(banner, TweenInfo.new(0.6, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.3) }):Play()
	task.delay(2.8, function()
		if bannerToken ~= my then
			return
		end
		for _, l in { bTitle, bSub } do
			TweenService:Create(l, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
			TweenService:Create(l:FindFirstChildOfClass("UIStroke") :: UIStroke, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		end
		task.delay(0.65, function()
			if bannerToken == my then
				banner.Visible = false
			end
		end)
	end)
end

---------------------------------------------------------------- area enter / leave
local currentArea = ""
local function onArea()
	local id = player:GetAttribute("Area") or ""
	if id == currentArea then
		return
	end
	currentArea = id
	applyMood(id)
	local area = GameConfig.AreaById(id)
	if area then
		showBanner(string.upper(area.Name), area.Tagline, area.Color)
	end
end
player:GetAttributeChangedSignal("Area"):Connect(onArea)
onArea()

---------------------------------------------------------------- gates (streamed in/out, so refresh often)
local function unlockedSet(): { [string]: boolean }
	local t = {}
	for id in string.gmatch(player:GetAttribute("Areas") or "", "[^,]+") do
		t[id] = true
	end
	return t
end
local function abbreviate(n: number): string
	if n >= 1e12 then
		return string.format("%gT", math.floor(n / 1e11) / 10)
	elseif n >= 1e9 then
		return string.format("%gB", math.floor(n / 1e8) / 10)
	elseif n >= 1e6 then
		return string.format("%gM", math.floor(n / 1e5) / 10)
	elseif n >= 1e3 then
		return string.format("%gK", math.floor(n / 1e2) / 10)
	end
	return tostring(n)
end
local function refreshGates()
	local folder = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Areas")
	if not folder then
		return
	end
	local open = unlockedSet()
	local rebirths = player:GetAttribute("Rebirths") or 0
	for _, area in GameConfig.Areas do
		local model = folder:FindFirstChild(area.Id)
		local gate = model and model:FindFirstChild("Gate")
		if gate then
			local isOpen = open[area.Id] == true
			local barrier = gate:FindFirstChild("AreaBarrier") :: BasePart?
			if barrier then
				barrier.CanCollide = not isOpen
				barrier.Transparency = if isOpen then 1 else 0.1
			end
			local prompt = gate:FindFirstChild("UnlockPrompt", true) :: ProximityPrompt?
			if prompt then
				prompt.Enabled = not isOpen
				if rebirths < area.RequiredRebirths then
					prompt.ActionText = string.format("Rebirth %d to open", area.RequiredRebirths)
				else
					prompt.ActionText = string.format("Open for %s coins", abbreviate(area.UnlockCost))
				end
				prompt.ObjectText = area.Name
			end
		end
	end
end
for _, a in { "Areas", "Rebirths" } do
	player:GetAttributeChangedSignal(a):Connect(refreshGates)
end
task.spawn(function()
	while true do
		refreshGates()
		task.wait(1)
	end
end)

-- celebrate an unlock
Notify.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind == "area" then
		local area = GameConfig.AreaById(payload and payload.id)
		if area then
			refreshGates()
			showBanner(string.upper(area.Name) .. " OPENED!", "Cross the bridge to hatch new frogs", area.Color)
		end
	end
end)
