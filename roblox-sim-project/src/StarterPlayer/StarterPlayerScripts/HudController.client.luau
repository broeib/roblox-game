-- Mochi Frogs HUD v2 (mobile-first). Designed at a 900px-tall reference and scaled with UIScale.
-- Right column = eggs / buy / rebirth (mid-right, clear of the jump button).
-- Left grid = Shop, Codes, Daily, Index, Settings (mid-left).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local UnitVisuals = require(Shared:WaitForChild("UnitVisuals"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local BuyEgg = Remotes:WaitForChild("BuyEgg") :: RemoteEvent
local UseFreeEgg = Remotes:WaitForChild("UseFreeEgg") :: RemoteEvent
local RequestRebirth = Remotes:WaitForChild("RequestRebirth") :: RemoteEvent
local PromptPurchase = Remotes:WaitForChild("PromptPurchase") :: RemoteEvent
local EquipSkin = Remotes:WaitForChild("EquipSkin") :: RemoteEvent
local RedeemCode = Remotes:WaitForChild("RedeemCode") :: RemoteFunction
local ClaimDaily = Remotes:WaitForChild("ClaimDaily") :: RemoteEvent
local SetSetting = Remotes:WaitForChild("SetSetting") :: RemoteEvent
local HatchResult = Remotes:WaitForChild("HatchResult") :: RemoteEvent
local Notify = Remotes:WaitForChild("Notify") :: RemoteEvent
local FrogAction = Remotes:WaitForChild("FrogAction") :: RemoteEvent
local TeleportRemote = Remotes:WaitForChild("Teleport") :: RemoteEvent
local SetBuddy = Remotes:WaitForChild("SetBuddy") :: RemoteEvent

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FONT = Enum.Font.FredokaOne
local GOLD = Color3.fromRGB(255, 205, 60)
local PINK = Color3.fromRGB(255, 120, 170)
local GREEN = Color3.fromRGB(90, 220, 110)
local RED = Color3.fromRGB(255, 80, 80)
local BLUE = Color3.fromRGB(120, 170, 255)
local PEARL = Color3.fromRGB(150, 230, 255)
local DARK = Color3.fromRGB(45, 30, 60)
local INK = Color3.fromRGB(40, 25, 50)
local GREY = Color3.fromRGB(150, 145, 160)
local WHITE = Color3.new(1, 1, 1)

-- painted HUD icons (one matching glossy set)
local ICONS = {
	Shop = "rbxassetid://133700584968637",
	Upgrades = "rbxassetid://79966375256365",
	Gifts = "rbxassetid://104638490760397",
	Daily = "rbxassetid://92139191342149",
	Codes = "rbxassetid://134143341714485",
	Index = "rbxassetid://137149209528640",
	Options = "rbxassetid://109090824944332",
	Trade = "rbxassetid://82857394015453",
	Coin = "rbxassetid://125792202413001",
	Pearl = "rbxassetid://138808435857521",
}
local EGG_ICONS: { [string]: string } = {
	Frog = "rbxassetid://71420697104560",
	Golden = "rbxassetid://96127827430970",
	Cosmic = "rbxassetid://139576235215910",
	Rainbow = "rbxassetid://121874514301840",
	Marsh = "rbxassetid://70774449206725",
	Moon = "rbxassetid://76798504520050",
	Petal = "rbxassetid://130986243708187",
	Coral = "rbxassetid://118684736934612",
	Aurora = "rbxassetid://77008630599018",
	Honey = "rbxassetid://83431955751497",
	Mist = "rbxassetid://74120029641638",
	Star = "rbxassetid://136905336014564",
}
local UPGRADE_ICONS: { [string]: string } = {
	Value = "rbxassetid://104666867475955",
	Drops = "rbxassetid://122659274270910",
	Range = "rbxassetid://106345816472536",
	Speed = "rbxassetid://113071146800619",
	Luck = "rbxassetid://76606016382169",
}
local EGG_BUTTON_COLORS = {
	PINK,
	Color3.fromRGB(255, 185, 40),
	Color3.fromRGB(140, 100, 255),
	Color3.fromRGB(70, 200, 190),
	Color3.fromRGB(100, 185, 85),
	Color3.fromRGB(110, 120, 230),
	Color3.fromRGB(255, 150, 190),
	Color3.fromRGB(255, 110, 100),
	Color3.fromRGB(130, 210, 255),
	Color3.fromRGB(255, 180, 60),
	Color3.fromRGB(190, 180, 220),
	Color3.fromRGB(170, 210, 70),
}

---------------------------------------------------------------- helpers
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

local function duration(sec: number): string
	sec = math.floor(sec)
	local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
	if h > 0 then
		return string.format("%dh %dm", h, m)
	end
	return string.format("%dm", math.max(1, m))
end

local function oneIn(pct: number): string
	return "1 in " .. abbreviate(math.max(1, math.floor(100 / pct + 0.5)))
end

local function corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 14)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3?, thick: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or INK
	s.Thickness = thick or 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = WHITE
	l.TextScaled = true
	for k, v in props do
		(l :: any)[k] = v
	end
	local ts = Instance.new("UIStroke")
	ts.Thickness = 2
	ts.Color = INK
	ts.Parent = l
	l.Parent = parent
	return l
end

local function scaleOf(obj: GuiObject): UIScale
	local s = obj:FindFirstChild("FxScale") :: UIScale?
	if not s then
		local n = Instance.new("UIScale")
		n.Name = "FxScale"
		n.Parent = obj
		s = n
	end
	return s :: UIScale
end

local function bump(obj: GuiObject, amount: number?)
	local s = scaleOf(obj)
	s.Scale = amount or 1.15
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function pressFx(b: GuiButton)
	local s = scaleOf(b)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(s, TweenInfo.new(0.07), { Scale = 0.9 }):Play()
	end)
	local function up()
		TweenService:Create(s, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	b.MouseButton1Up:Connect(up)
	b.MouseLeave:Connect(up)
end

local function button(parent: Instance, name: string, text: string, color: Color3, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = size
	b.BackgroundColor3 = color
	b.AutoButtonColor = false
	b.Text = ""
	corner(b, 16)
	stroke(b, INK, 3)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(WHITE, Color3.fromRGB(190, 190, 190))
	grad.Rotation = 90
	grad.Parent = b
	label(b, { Name = "Title", Text = text, Size = UDim2.new(1, -16, 1, -12), Position = UDim2.fromOffset(8, 6) })
	pressFx(b)
	b.Parent = parent
	return b
end

local function redDot(parent: GuiObject): Frame
	local d = Instance.new("Frame")
	d.Name = "Dot"
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.new(1, -10, 0, 10) -- inside the corner so it never clips at a screen edge
	d.Size = UDim2.fromOffset(20, 20)
	d.BackgroundColor3 = RED
	d.Visible = false
	d.ZIndex = (parent.ZIndex or 1) + 5
	corner(d, 11)
	stroke(d, WHITE, 2)
	d.Parent = parent
	return d
end

---------------------------------------------------------------- audio (Audio API)
local audioFolder = Instance.new("Folder")
audioFolder.Name = "MochiSfx"
audioFolder.Parent = SoundService
local output = Instance.new("AudioDeviceOutput")
output.Parent = audioFolder
local sfxPlayers: { [string]: AudioPlayer } = {}
local function wire(ap: AudioPlayer)
	local w = Instance.new("Wire")
	w.SourceInstance = ap
	w.TargetInstance = output
	w.Parent = ap
end
for name, asset in GameConfig.Sfx do
	local ap = Instance.new("AudioPlayer")
	ap.Name = name
	ap.Asset = asset
	ap.Volume = name == "Coin" and 0.35 or 0.6
	ap.Parent = audioFolder
	wire(ap)
	sfxPlayers[name] = ap
end
local musicBus = Instance.new("AudioFader")
musicBus.Name = "MusicBus"
musicBus.Volume = if player:GetAttribute("SettingMusic") == false then 0 else 1
musicBus.Parent = audioFolder
local busWire = Instance.new("Wire")
busWire.SourceInstance = musicBus
busWire.TargetInstance = output
busWire.Parent = musicBus

local musicFolder = Instance.new("Folder")
musicFolder.Name = "Music"
musicFolder:SetAttribute("ActiveArea", "Default")
musicFolder:SetAttribute("ActiveTrack", "Default_1")
musicFolder.Parent = audioFolder

local musicPlayers: { [string]: AudioPlayer } = {}
local areaPlaylists: { [string]: { AudioPlayer } } = {}
local areaMusic = GameConfig.AreaMusic or { Default = { GameConfig.MusicAsset } }

local function crossfadeToTrack(targetName: string, fadeSec: number)
	musicFolder:SetAttribute("ActiveTrack", targetName)
	local info = TweenInfo.new(fadeSec, Enum.EasingStyle.Sine)
	for trackName, m in musicPlayers do
		local isTarget = trackName == targetName
		if isTarget then
			m.TimePosition = 0
			m:Play()
		end
		TweenService:Create(m, info, { Volume = if isTarget then GameConfig.MusicVolume else 0 }):Play()
	end
end

for areaId, entry in areaMusic do
	local list = if type(entry) == "table" then entry else { entry }
	local players: { AudioPlayer } = {}
	for idx, asset in list do
		if asset ~= "" then
			local trackName = string.format("%s_%d", areaId, idx)
			local m = Instance.new("AudioPlayer")
			m.Name = trackName
			m.Asset = asset
			m.Looping = #list <= 1
			m.Volume = if trackName == "Default_1" then GameConfig.MusicVolume else 0
			m.Parent = musicFolder
			local w = Instance.new("Wire")
			w.SourceInstance = m
			w.TargetInstance = musicBus
			w.Parent = m
			if #list > 1 then
				m.Ended:Connect(function()
					if musicFolder:GetAttribute("ActiveTrack") == trackName and musicFolder:GetAttribute("ActiveArea") == areaId then
						local nextIdx = (idx % #list) + 1
						crossfadeToTrack(string.format("%s_%d", areaId, nextIdx), 1.4)
					end
				end)
			end
			if trackName == "Default_1" then
				m:Play()
			end
			musicPlayers[trackName] = m
			table.insert(players, m)
		end
	end
	areaPlaylists[areaId] = players
end

local duckToken = 0
local function applyAudioSettings()
	local muted = player:GetAttribute("SettingMusic") == false
	TweenService:Create(musicBus, TweenInfo.new(0.25, Enum.EasingStyle.Sine), {
		Volume = if muted then 0 else 1,
	}):Play()
end

local function duckMusic(holdSec: number)
	if player:GetAttribute("SettingMusic") == false then
		return
	end
	duckToken += 1
	local myToken = duckToken
	TweenService:Create(musicBus, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Volume = 0.32,
	}):Play()
	task.delay(holdSec, function()
		if duckToken == myToken and player:GetAttribute("SettingMusic") ~= false then
			TweenService:Create(musicBus, TweenInfo.new(0.85, Enum.EasingStyle.Sine), {
				Volume = 1,
			}):Play()
		end
	end)
end

local function stinger(name: string, duckSec: number?)
	local ap = sfxPlayers[name]
	if not ap or player:GetAttribute("SettingSfx") == false then
		return
	end
	if duckSec and duckSec > 0 then
		duckMusic(duckSec)
	end
	ap.PlaybackSpeed = 1
	ap.TimePosition = 0
	ap:Play()
end
local lastSfx: { [string]: number } = {}
local function sfx(name: string, speed: number?)
	local ap = sfxPlayers[name]
	if not ap or player:GetAttribute("SettingSfx") == false then
		return
	end
	if os.clock() - (lastSfx[name] or 0) < 0.08 then
		return
	end
	lastSfx[name] = os.clock()
	ap.PlaybackSpeed = speed or 1
	ap.TimePosition = 0
	ap:Play()
end

---------------------------------------------------------------- root gui
local gui = Instance.new("ScreenGui")
gui.Name = "MochiHud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.DisplayOrder = 5 -- above the touch thumbstick zone so buttons always get the tap
gui.Parent = playerGui

local profileNotice = Instance.new("TextLabel")
profileNotice.Name = "ProfileNotice"
profileNotice.AnchorPoint = Vector2.new(0.5, 1)
profileNotice.Position = UDim2.new(0.5, 0, 1, -24)
profileNotice.Size = UDim2.fromOffset(620, 64)
profileNotice.BackgroundColor3 = DARK
profileNotice.BackgroundTransparency = 0.08
profileNotice.Font = FONT
profileNotice.TextColor3 = Color3.fromRGB(255, 228, 170)
profileNotice.TextScaled = true
profileNotice.TextWrapped = true
profileNotice.Visible = false
profileNotice.ZIndex = 60
profileNotice.Parent = gui
corner(profileNotice, 16)
stroke(profileNotice, Color3.fromRGB(255, 180, 80), 3)
local function showProfileNotice()
	local text = player:GetAttribute("ProfileNotice")
	profileNotice.Text = if type(text) == "string" then text else ""
	profileNotice.Visible = profileNotice.Text ~= ""
end
showProfileNotice()
player:GetAttributeChangedSignal("ProfileNotice"):Connect(showProfileNotice)

-- unscaled layer for particles that fly between absolute screen points (below gui so modals stay readable)
local fxGui = Instance.new("ScreenGui")
fxGui.Name = "MochiHudFx"
fxGui.ResetOnSpawn = false
fxGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
fxGui.DisplayOrder = 4
fxGui.Parent = playerGui

local uiScale = Instance.new("UIScale")
uiScale.Parent = gui
local function rescale()
	local cam = workspace.CurrentCamera
	if cam then
		uiScale.Scale = math.clamp(math.min(cam.ViewportSize.X / 1400, cam.ViewportSize.Y / 900), 0.55, 1.25)
	end
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

-- Live World Event Banner (top-center, below TopBar)
local eventBanner = Instance.new("Frame")
eventBanner.Name = "WorldEventBanner"
eventBanner.AnchorPoint = Vector2.new(0.5, 0)
eventBanner.Position = UDim2.new(0.5, 0, 0, 162)
eventBanner.Size = UDim2.fromOffset(480, 38)
eventBanner.BackgroundColor3 = DARK
eventBanner.BackgroundTransparency = 0.1
eventBanner.Visible = false
eventBanner.ZIndex = 12
corner(eventBanner, 18)
local eventStroke = stroke(eventBanner, GOLD, 3)
eventBanner.Parent = gui
local eventLabel = label(eventBanner, { Name = "Text", Text = "", Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), TextColor3 = GOLD, ZIndex = 13 })

-- Fast-Travel Bar (bottom-center)
local tpBar = Instance.new("Frame")
tpBar.Name = "FastTravelBar"
tpBar.AnchorPoint = Vector2.new(0.5, 1)
tpBar.Position = UDim2.new(0.5, 0, 1, -12)
tpBar.Size = UDim2.fromOffset(370, 42)
tpBar.BackgroundColor3 = DARK
tpBar.BackgroundTransparency = 0.2
tpBar.Visible = false
tpBar.ZIndex = 10
corner(tpBar, 20)
stroke(tpBar, INK, 3)
tpBar.Parent = gui
local tpList = Instance.new("UIListLayout")
tpList.FillDirection = Enum.FillDirection.Horizontal
tpList.HorizontalAlignment = Enum.HorizontalAlignment.Center
tpList.VerticalAlignment = Enum.VerticalAlignment.Center
tpList.Padding = UDim.new(0, 6)
tpList.SortOrder = Enum.SortOrder.LayoutOrder
tpList.Parent = tpBar
local Extra: { [string]: any } = {}
do
	local tpFixedDefs = {
		{ id = "Plot", label = "PLOT", color = GREEN, width = 64 },
		{ id = "Sell", label = "SELL", color = GOLD, width = 64 },
	}
	local lastTpKey: string? = nil
	function Extra.rebuildFastTravel()
		local areasStr = tostring(player:GetAttribute("Areas") or "")
		local rebirths = player:GetAttribute("Rebirths") or 0
		local key = areasStr .. "|" .. tostring(rebirths)
		if key == lastTpKey then
			return
		end
		lastTpKey = key
		for _, c in tpBar:GetChildren() do
			if c:IsA("TextButton") then
				c:Destroy()
			end
		end
		local openAreas: { [string]: boolean } = {}
		for id in string.gmatch(areasStr, "[^,]+") do
			openAreas[id] = true
		end
		local nextLocked: any = nil
		for _, area in GameConfig.Areas do
			if not openAreas[area.Id] then
				if not nextLocked or area.RequiredRebirths < nextLocked.RequiredRebirths then
					nextLocked = area
				end
			end
		end
		local order = 0
		local totalW = 0
		local count = 0
		local function addTpButton(id: string, text: string, color: Color3, width: number, locked: boolean?)
			order += 1
			count += 1
			totalW += width
			local tb = button(tpBar, "TP_" .. id, text, color, UDim2.fromOffset(width, 32))
			tb.LayoutOrder = order
			tb.ZIndex = 11
			local titleLbl = (tb :: any).Title :: TextLabel
			titleLbl.ZIndex = 12
			if locked then
				titleLbl.TextColor3 = Color3.fromRGB(215, 210, 230)
				local st = tb:FindFirstChildOfClass("UIStroke")
				if st then
					st.Color = Color3.fromRGB(70, 60, 85)
				end
			end
			tb.Activated:Connect(function()
				sfx("Coin", locked and 0.7 or 1.3)
				TeleportRemote:FireServer(id)
			end)
		end
		for _, def in tpFixedDefs do
			addTpButton(def.id, def.label, def.color, def.width, false)
		end
		for _, area in GameConfig.Areas do
			if openAreas[area.Id] then
				addTpButton(area.Id, area.Travel or string.upper(area.Id), area.Color, 64, false)
			end
		end
		if nextLocked then
			local travelName = nextLocked.Travel or string.upper(nextLocked.Id)
			local tag = if rebirths >= nextLocked.RequiredRebirths then "GATE" else "R" .. nextLocked.RequiredRebirths
			addTpButton(nextLocked.Id, string.format("🔒 %s · %s", travelName, tag), Color3.fromRGB(95, 90, 110), 112, true)
		end
		tpBar.Size = UDim2.fromOffset(totalW + math.max(0, count - 1) * 6 + 16, 42)
	end
end

---------------------------------------------------------------- top bar
local top = Instance.new("Frame")
top.Name = "TopBar"
top.AnchorPoint = Vector2.new(0.5, 0)
top.Position = UDim2.new(0.5, 0, 0, 10)
top.Size = UDim2.fromOffset(440, 64)
top.BackgroundTransparency = 1
top.Parent = gui
local topList = Instance.new("UIListLayout")
topList.FillDirection = Enum.FillDirection.Horizontal
topList.HorizontalAlignment = Enum.HorizontalAlignment.Center
topList.Padding = UDim.new(0, 12)
topList.Parent = top

local function pill(name: string, icon: string, color: Color3): (TextLabel, ImageLabel)
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = UDim2.fromOffset(210, 60)
	f.BackgroundColor3 = DARK
	f.BackgroundTransparency = 0.15
	corner(f, 30)
	stroke(f, color, 3)
	f.Parent = top
	-- painted currency icon that overhangs the pill's left edge
	local ic = Instance.new("ImageLabel")
	ic.Name = "Icon"
	ic.Image = icon
	ic.BackgroundTransparency = 1
	ic.ScaleType = Enum.ScaleType.Fit
	ic.AnchorPoint = Vector2.new(0.5, 0.5)
	ic.Size = UDim2.fromOffset(62, 62)
	ic.Position = UDim2.new(0, 24, 0.5, 0)
	ic.ZIndex = 3
	ic.Parent = f
	-- value centred in the space right of the icon (left-aligned left a dead gap on short numbers)
	local v = label(f, { Name = "Value", Text = "0", Size = UDim2.new(1, -72, 1, -16), Position = UDim2.fromOffset(58, 8), TextColor3 = color })
	return v, ic
end
local coinsLabel, coinIcon = pill("Coins", ICONS.Coin, GOLD)
local pearlsLabel, pearlIcon = pill("Pearls", ICONS.Pearl, PEARL)

local statLine = label(gui, {
	Name = "StatLine",
	Text = "",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 76),
	Size = UDim2.fromOffset(320, 26),
	TextColor3 = Color3.fromRGB(255, 240, 170),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.1,
	RichText = true,
})
corner(statLine, 13)
do
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 3)
	pad.PaddingBottom = UDim.new(0, 3)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = statLine
end

-- quest / hint card
local quest = Instance.new("Frame")
quest.Name = "QuestCard"
quest.AnchorPoint = Vector2.new(0.5, 0)
quest.Position = UDim2.new(0.5, 0, 0, 114) -- clear of the stat line (its 3px stroke used to cut into it)
quest.Size = UDim2.fromOffset(470, 50)
quest.BackgroundColor3 = DARK
quest.BackgroundTransparency = 0.1
quest.Visible = false
corner(quest, 23)
local questStroke = stroke(quest, GREEN, 3)
quest.Parent = gui
local questTag = Instance.new("Frame")
questTag.Size = UDim2.fromOffset(96, 34)
questTag.Position = UDim2.fromOffset(6, 8)
questTag.BackgroundColor3 = GREEN
corner(questTag, 17)
questTag.Parent = quest
local questTagText = label(questTag, { Text = "QUEST", Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 4) })
local questText = label(quest, { Text = "", Size = UDim2.new(1, -124, 1, -22), Position = UDim2.fromOffset(112, 5) })
-- progress bar under the quest text (endless quests have a numeric target)
local questBar = Instance.new("Frame")
questBar.Name = "Progress"
questBar.Position = UDim2.new(0, 112, 1, -14)
questBar.Size = UDim2.new(1, -124, 0, 8)
questBar.BackgroundColor3 = INK
questBar.Visible = false
corner(questBar, 4)
questBar.Parent = quest
local questFill = Instance.new("Frame")
questFill.Size = UDim2.fromScale(0, 1)
questFill.BackgroundColor3 = GOLD
corner(questFill, 4)
questFill.Parent = questBar

---------------------------------------------------------------- toasts, floaters, banners
local toast = label(gui, {
	Name = "Toast",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.fromOffset(600, 46),
	Text = "",
	Visible = false,
	ZIndex = 60,
})
local toastToken = 0
local function showToast(text: string, color: Color3?, hold: number?)
	toastToken += 1
	local my = toastToken
	-- drop below any open panel so the message never covers its contents
	local panelOpen = false
	for _, c in gui:GetChildren() do
		if c:IsA("Frame") and c.Visible and string.sub(c.Name, -5) == "Panel" then
			panelOpen = true
			break
		end
	end
	toast.Position = UDim2.fromScale(0.5, panelOpen and 0.86 or 0.3)
	toast.Text = text
	toast.TextColor3 = color or WHITE
	toast.Visible = true
	bump(toast, 1.25)
	task.delay(hold or 2.2, function()
		if toastToken == my then
			toast.Visible = false
		end
	end)
end

local floatSlot = 0
local function floatText(text: string, color: Color3, y: number?, big: boolean?)
	-- cycle through 3 lanes so rapid popups (standing in the sell ring) don't pile up
	floatSlot = (floatSlot % 3) + 1
	local lane = ({ 0, -0.13, 0.13 })[floatSlot]
	local l = label(gui, {
		Text = text,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5 + lane + (math.random() - 0.5) * 0.04, (y or 0.5) + (math.random() - 0.5) * 0.04),
		Size = big and UDim2.fromOffset(440, 72) or UDim2.fromOffset(320, 56),
		TextColor3 = color,
		ZIndex = 15,
	})
	-- heavy ink outline + stay fully opaque for the first half so it reads against sky and grass
	local st = l:FindFirstChildOfClass("UIStroke")
	if st then
		st.Thickness = 3.5
	end
	bump(l, big and 1.65 or 1.4)
	local t = TweenService:Create(l, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = l.Position - UDim2.fromScale(0, 0.12),
	})
	t:Play()
	local fade = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.7)
	TweenService:Create(l, fade, { TextTransparency = 1 }):Play()
	if st then
		TweenService:Create(st, fade, { Transparency = 1 }):Play()
	end
	t.Completed:Once(function()
		l:Destroy()
	end)
end

-- Merge Chain light HUD chip (sits cleanly above the bottom Fast-Travel bar)
do
	local mergeChip = Instance.new("Frame")
	mergeChip.Name = "MergeChainChip"
	mergeChip.AnchorPoint = Vector2.new(0.5, 1)
	mergeChip.Position = UDim2.new(0.5, 0, 1, -62)
	mergeChip.Size = UDim2.fromOffset(300, 32)
	mergeChip.BackgroundColor3 = DARK
	mergeChip.BackgroundTransparency = 0.15
	mergeChip.Visible = false
	mergeChip.ZIndex = 12
	corner(mergeChip, 16)
	stroke(mergeChip, PINK, 2.5)
	mergeChip.Parent = gui
	local mergeChipLabel = label(mergeChip, {
		Name = "Text",
		Text = "",
		Size = UDim2.new(1, -20, 1, -6),
		Position = UDim2.fromOffset(10, 3),
		TextColor3 = Color3.fromRGB(255, 220, 240),
		ZIndex = 13,
	})
	Extra.mergeChip = mergeChip
	Extra.mergeChipLabel = mergeChipLabel
	Extra.mergeChainUntil = 0
	Extra.mergeChainSteps = 0
	Extra.mergeChainPct = 0
	Extra.runawaySpawnToasts = 0
end

-- coins (or pearls) fly from the screen centre into a counter icon
local function burstInto(icon: GuiObject, color: Color3, count: number)
	if player:GetAttribute("SettingLowFx") == true then
		count = math.min(count, 3)
	end
	local s = uiScale.Scale
	local target = icon.AbsolutePosition + icon.AbsoluteSize / 2 - fxGui.AbsolutePosition
	local view = workspace.CurrentCamera.ViewportSize
	local origin = Vector2.new(view.X * 0.5, view.Y * 0.55) - fxGui.AbsolutePosition
	for i = 1, count do
		local c = Instance.new("Frame")
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Size = UDim2.fromOffset(30 * s, 30 * s)
		c.BackgroundColor3 = color
		corner(c, 100)
		stroke(c, INK, 2)
		local spread = Vector2.new((math.random() - 0.5) * 220 * s, (math.random() - 0.5) * 140 * s)
		c.Position = UDim2.fromOffset(origin.X, origin.Y)
		c.Parent = fxGui
		local mid = origin + spread
		local t1 = TweenService:Create(c, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(mid.X, mid.Y) })
		t1:Play()
		t1.Completed:Once(function()
			local t2 = TweenService:Create(c, TweenInfo.new(0.35 + i * 0.03, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(target.X, target.Y),
				Size = UDim2.fromOffset(16 * s, 16 * s),
			})
			t2:Play()
			t2.Completed:Once(function()
				c:Destroy()
				bump(icon, 1.25)
			end)
		end)
	end
end

local function confetti(n: number)
	if player:GetAttribute("SettingLowFx") == true then
		n = math.floor(n / 4)
	end
	local view = workspace.CurrentCamera.ViewportSize
	local colors = { GOLD, PINK, GREEN, BLUE, PEARL, WHITE }
	for _ = 1, n do
		local c = Instance.new("Frame")
		c.Size = UDim2.fromOffset(math.random(8, 16), math.random(12, 22))
		c.BackgroundColor3 = colors[math.random(#colors)]
		c.BorderSizePixel = 0
		c.Rotation = math.random(0, 360)
		c.Position = UDim2.fromOffset(math.random() * view.X, -30 - math.random() * 200)
		c.Parent = fxGui
		local t = TweenService:Create(c, TweenInfo.new(1.6 + math.random() * 1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(c.Position.X.Offset + (math.random() - 0.5) * 200, view.Y + 40),
			Rotation = c.Rotation + math.random(-540, 540),
		})
		t:Play()
		t.Completed:Once(function()
			c:Destroy()
		end)
	end
end

-- server-wide announcement banner (big hatches)
local banner = Instance.new("Frame")
banner.Name = "Announce"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, -400)
banner.Visible = false
banner.Size = UDim2.fromOffset(620, 58)
banner.BackgroundColor3 = Color3.fromRGB(255, 90, 160)
banner.ZIndex = 55
corner(banner, 18)
stroke(banner, WHITE, 3)
local bannerGrad = Instance.new("UIGradient")
bannerGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 200, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 90, 170)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 100, 255)),
})
bannerGrad.Parent = banner
banner.Parent = gui
local bannerText = label(banner, { Text = "", Size = UDim2.new(1, -24, 1, -14), Position = UDim2.fromOffset(12, 7), ZIndex = 56 })
local bannerQueue: { string } = {}
local bannerBusy = false
local function pumpBanner()
	if bannerBusy or #bannerQueue == 0 then
		return
	end
	bannerBusy = true
	bannerText.Text = table.remove(bannerQueue, 1) :: string
	banner.Visible = true
	TweenService:Create(banner, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 160) }):Play()
	task.delay(3.6, function()
		local t = TweenService:Create(banner, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 0, -400) })
		t:Play()
		t.Completed:Wait()
		banner.Visible = false
		bannerBusy = false
		pumpBanner()
	end)
end

local function chatSystem(text: string, hex: string)
	pcall(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral") :: TextChannel?
		if general then
			general:DisplaySystemMessage(string.format('<font color="#%s">%s</font>', hex, text))
		end
	end)
end

local function escapeRich(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

---------------------------------------------------------------- right column: egg tabs, buy, rebirth
local right = Instance.new("Frame")
right.Name = "RightColumn"
right.AnchorPoint = Vector2.new(1, 0.5)
right.Position = UDim2.new(1, -16, 0.42, 0)
right.Size = UDim2.fromOffset(246, 330)
right.BackgroundTransparency = 1
right.Parent = gui
local rlist = Instance.new("UIListLayout")
rlist.Padding = UDim.new(0, 10)
rlist.HorizontalAlignment = Enum.HorizontalAlignment.Right
rlist.VerticalAlignment = Enum.VerticalAlignment.Center
rlist.SortOrder = Enum.SortOrder.LayoutOrder
rlist.Parent = right

local freeBtn = button(right, "FreeEgg", "FREE RARE EGG", Color3.fromRGB(255, 120, 200), UDim2.fromOffset(246, 56))
freeBtn.LayoutOrder = 0
freeBtn.Visible = false
local freeGrad = Instance.new("UIGradient")
freeGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 200)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 220, 90)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 200, 255)),
})
freeGrad.Parent = (freeBtn :: any).Title

local tabsRow = Instance.new("Frame")
tabsRow.Name = "EggTabs"
tabsRow.LayoutOrder = 1
tabsRow.Size = UDim2.fromOffset(246, 58)
tabsRow.BackgroundTransparency = 1
tabsRow.Parent = right
local tabsList = Instance.new("UIListLayout")
tabsList.FillDirection = Enum.FillDirection.Horizontal
tabsList.Padding = UDim.new(0, 8)
tabsList.HorizontalAlignment = Enum.HorizontalAlignment.Right
tabsList.SortOrder = Enum.SortOrder.LayoutOrder
tabsList.Parent = tabsRow

local selectedEgg = 1
local seenUnlock: { [number]: boolean } = { [1] = true }
local forceOdds = false
type Tab = { button: TextButton, egg: GuiObject, lock: TextLabel, sel: UIStroke, dot: Frame }
local tabs: { Tab } = {}
local refresh: () -> () = function() end
-- hub eggs share the row; an area's eggs replace them while you stand in that area
local hubEggCount = 0
for _, e in GameConfig.Eggs do
	if not e.Area then
		hubEggCount += 1
	end
end
for i, e in GameConfig.Eggs do
	local b = Instance.new("TextButton")
	b.Name = e.Id
	b.LayoutOrder = i
	-- tabs share the column width so any number of eggs fits
	b.Size = UDim2.fromOffset(math.floor((246 - 8 * (hubEggCount - 1)) / hubEggCount), 58)
	b.Visible = e.Area == nil
	b.BackgroundColor3 = DARK
	b.AutoButtonColor = false
	b.Text = ""
	corner(b, 14)
	local sel = stroke(b, INK, 3)
	b.Parent = tabsRow
	pressFx(b)
	local eggShape: GuiObject
	if EGG_ICONS[e.Id] then
		local img = Instance.new("ImageLabel")
		img.Image = EGG_ICONS[e.Id]
		img.BackgroundTransparency = 1
		img.ScaleType = Enum.ScaleType.Fit
		img.Size = UDim2.fromOffset(52, 52)
		eggShape = img
	else
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(30, 40)
		f.BackgroundColor3 = e.Color
		corner(f, 14)
		stroke(f, INK, 2)
		eggShape = f
	end
	eggShape.Name = "Egg"
	eggShape.AnchorPoint = Vector2.new(0.5, 0.5)
	eggShape.Position = UDim2.fromScale(0.5, 0.5)
	eggShape.Parent = b
	-- locked tabs: greyed egg silhouette + a small lock badge saying what opens it
	local lock = label(b, { Name = "Lock", Text = "", Size = UDim2.new(1, -6, 0, 18), Position = UDim2.new(0, 3, 1, -20), ZIndex = 4, Visible = false, BackgroundColor3 = INK, BackgroundTransparency = 0.1 })
	corner(lock, 9)
	local dot = redDot(b)
	tabs[i] = { button = b, egg = eggShape, lock = lock, sel = sel, dot = dot }
	b.Activated:Connect(function()
		selectedEgg = i
		seenUnlock[i] = true
		forceOdds = true
		sfx("Coin", 1.4)
		refresh()
	end)
end

local eggBtn = button(right, "BuyEgg", "BUY FROG EGG", PINK, UDim2.fromOffset(246, 90))
eggBtn.LayoutOrder = 2
local eggTitle = (eggBtn :: any).Title :: TextLabel
eggTitle.Size = UDim2.new(1, -16, 0.5, 0)
-- price row: painted frog coin + amount (matches the HUD coin counter instead of a "$")
local priceRow = Instance.new("Frame")
priceRow.Name = "PriceRow"
priceRow.BackgroundTransparency = 1
priceRow.Position = UDim2.new(0, 8, 0.54, 0)
priceRow.Size = UDim2.new(1, -16, 0.38, 0)
priceRow.Parent = eggBtn
local priceList = Instance.new("UIListLayout")
priceList.FillDirection = Enum.FillDirection.Horizontal
priceList.HorizontalAlignment = Enum.HorizontalAlignment.Center
priceList.VerticalAlignment = Enum.VerticalAlignment.Center
priceList.Padding = UDim.new(0, 4)
priceList.SortOrder = Enum.SortOrder.LayoutOrder
priceList.Parent = priceRow
local priceCoin = Instance.new("ImageLabel")
priceCoin.Name = "Coin"
priceCoin.Image = ICONS.Coin
priceCoin.BackgroundTransparency = 1
priceCoin.ScaleType = Enum.ScaleType.Fit
priceCoin.Size = UDim2.fromOffset(30, 30)
priceCoin.LayoutOrder = 1
priceCoin.Parent = priceRow
local eggPrice = label(priceRow, { Name = "Price", Text = "50", TextScaled = false, TextSize = 30, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), TextColor3 = GOLD, LayoutOrder = 2 })
local function setEggPrice(text: string, isCost: boolean)
	eggPrice.Text = text
	priceCoin.Visible = isCost
	if isCost then
		eggPrice.TextScaled = false
		eggPrice.AutomaticSize = Enum.AutomaticSize.X
		eggPrice.Size = UDim2.fromScale(0, 1)
	else -- long "REBIRTH 6 TO UNLOCK" text: fill the row and shrink to fit
		eggPrice.AutomaticSize = Enum.AutomaticSize.None
		eggPrice.Size = UDim2.fromScale(1, 0.8)
		eggPrice.TextScaled = true
	end
end
-- The word ODDS stays on the buy button. A bare % mark is not the disclosure.
local oddsBtn = button(eggBtn, "Odds", "ODDS", BLUE, UDim2.fromOffset(70, 28))
oddsBtn.AnchorPoint = Vector2.new(1, 0)
oddsBtn.Position = UDim2.new(1, -6, 0, 6)
oddsBtn.ZIndex = 5
eggTitle.Position = UDim2.fromOffset(8, 4)
eggTitle.Size = UDim2.new(1, -86, 0.48, 0)

-- Multi-Hatch (1x / 3x / 8x) + Auto-Hatch QoL row
local hatchBatch = 1
local autoHatchOn = false
local qolRow = Instance.new("Frame")
qolRow.Name = "HatchQoL"
qolRow.LayoutOrder = 2
qolRow.Size = UDim2.fromOffset(246, 36)
qolRow.BackgroundTransparency = 1
qolRow.Visible = false
qolRow.Parent = right
local qolList = Instance.new("UIListLayout")
qolList.FillDirection = Enum.FillDirection.Horizontal
qolList.HorizontalAlignment = Enum.HorizontalAlignment.Right
qolList.Padding = UDim.new(0, 6)
qolList.Parent = qolRow
local batchBtn = button(qolRow, "Batch", "1x HATCH", BLUE, UDim2.fromOffset(120, 34))
local autoBtn = button(qolRow, "Auto", "AUTO: OFF", GREY, UDim2.fromOffset(120, 34))
batchBtn.Activated:Connect(function()
	local maxH = player:GetAttribute("MaxHatch") or 1
	if maxH <= 1 then
		showToast("Rebirth 2 times to unlock 3x Multi-Hatch!", GOLD)
		return
	end
	if hatchBatch == 1 then
		hatchBatch = 3
	elseif hatchBatch == 3 and maxH >= 8 then
		hatchBatch = 8
	else
		hatchBatch = 1
	end
	sfx("Coin", 1.35)
	refresh()
end)
autoBtn.Activated:Connect(function()
	if player:GetAttribute("AutoHatchUnlocked") ~= true then
		showToast("Rebirth 3 times to unlock Auto-Hatch!", GOLD)
		return
	end
	autoHatchOn = not autoHatchOn
	sfx("Coin", autoHatchOn and 1.4 or 0.8)
	refresh()
end)

do
	local rebirthRow = Instance.new("Frame")
	rebirthRow.Name = "RebirthRow"
	rebirthRow.LayoutOrder = 3
	rebirthRow.Size = UDim2.fromOffset(246, 80)
	rebirthRow.BackgroundTransparency = 1
	rebirthRow.Parent = right
	Extra.rebirthRow = rebirthRow
end

local rebirthBtn = button(Extra.rebirthRow, "Rebirth", "REBIRTH", Color3.fromRGB(130, 220, 120), UDim2.fromOffset(178, 80))
rebirthBtn.Position = UDim2.fromOffset(0, 0)
local rebirthTitle = (rebirthBtn :: any).Title :: TextLabel
rebirthTitle.Size = UDim2.new(1, -16, 0.5, 0)
local rebirthBar = Instance.new("Frame")
rebirthBar.Name = "Bar"
rebirthBar.Position = UDim2.new(0, 12, 0.6, 0)
rebirthBar.Size = UDim2.new(1, -24, 0.26, 0)
rebirthBar.BackgroundColor3 = INK
corner(rebirthBar, 8)
rebirthBar.Parent = rebirthBtn
local rebirthFill = Instance.new("Frame")
rebirthFill.Name = "Fill"
rebirthFill.Size = UDim2.fromScale(0, 1)
rebirthFill.BackgroundColor3 = GOLD
corner(rebirthFill, 8)
rebirthFill.Parent = rebirthBar
local rebirthText = label(rebirthBar, { Name = "Text", Text = "0 / 2.5K", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
local rebirthStroke = rebirthBtn:FindFirstChildOfClass("UIStroke") :: UIStroke
local rebirthReady = false

do
	local roadBtn = button(Extra.rebirthRow, "RebirthRoad", "ROAD", GOLD, UDim2.fromOffset(62, 80))
	roadBtn.Position = UDim2.fromOffset(184, 0)
	Extra.roadBtn = roadBtn
end

---------------------------------------------------------------- odds panel
local oddsPanel = Instance.new("Frame")
oddsPanel.Name = "OddsPanel"
oddsPanel.AnchorPoint = Vector2.new(1, 0.5)
oddsPanel.Position = UDim2.new(1, -272, 0.44, 0) -- clear of the right column (246 wide + 16 margin)
oddsPanel.Size = UDim2.fromOffset(270, 300)
oddsPanel.BackgroundColor3 = DARK
oddsPanel.BackgroundTransparency = 0.08
corner(oddsPanel, 16)
stroke(oddsPanel, BLUE, 3)
oddsPanel.Visible = true
oddsPanel.Parent = gui
local oddsHeader = label(oddsPanel, { Name = "Header", Text = "Frog Egg Odds", Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 8) })
local oddsRows = {}
for i, r in GameConfig.Rarities do
	oddsRows[i] = label(oddsPanel, {
		Name = r.Name,
		Text = "",
		Size = UDim2.new(1, -24, 0, 30),
		Position = UDim2.fromOffset(12, 46 + (i - 1) * 36),
		TextColor3 = r.Color,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
end
local mutRows = {}
for i, mu in GameConfig.Mutations do
	mutRows[i] = label(oddsPanel, {
		Name = "Mut" .. mu.Id,
		Text = "",
		Size = UDim2.new(1, -24, 0, 22),
		TextColor3 = mu.Color,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
end
local oddsLuck = label(oddsPanel, { Text = "", Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 266), TextColor3 = GREEN })
local detailScroll = Instance.new("ScrollingFrame")
detailScroll.Name = "Detail"
detailScroll.Position = UDim2.fromOffset(8, 44)
detailScroll.Size = UDim2.new(1, -16, 1, -52)
detailScroll.BackgroundTransparency = 1
detailScroll.BorderSizePixel = 0
detailScroll.ScrollBarThickness = 6
detailScroll.Visible = false
detailScroll.CanvasSize = UDim2.fromOffset(0, 0)
detailScroll.Parent = oddsPanel
local detailLayout = Instance.new("UIListLayout")
detailLayout.Padding = UDim.new(0, 2)
detailLayout.Parent = detailScroll
local ruleLabel = label(oddsPanel, {
	Name = "Rule",
	Text = "",
	Size = UDim2.new(1, -24, 1, -56),
	Position = UDim2.fromOffset(12, 46),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextWrapped = true,
	TextScaled = false,
	TextSize = 16,
	Visible = false,
})
local oddsHeld = true
local showDetail = false

local function schedField(attr: string, index: number): number
	local raw = player:GetAttribute(attr)
	if type(raw) ~= "string" then
		return 0
	end
	local i = 0
	for part in string.gmatch(raw, "[^,]+") do
		i += 1
		if i == index then
			return tonumber(part) or 0
		end
	end
	return 0
end

local function postedCode(_index: number): number
	return 0
end

local function refreshOdds()
	local nextCode = postedCode(selectedEgg)
	local posted = nextCode > 0
	for _, row in oddsRows do
		row.Visible = not posted and not showDetail
	end
	for _, row in mutRows do
		row.Visible = not posted and not showDetail
	end
	oddsLuck.Visible = not posted and not showDetail
	ruleLabel.Visible = posted
	detailScroll.Visible = (not posted) and showDetail
	if posted then
		oddsHeader.Text = "Next: " .. GameConfig.UnitName(nextCode)
		ruleLabel.Text = GameConfig.ScheduleRule(selectedEgg, math.max(1, schedField("SchedAt", selectedEgg)))
		oddsPanel.Size = UDim2.fromOffset(300, 300)
		return
	end
	local luck = player:GetAttribute("LuckMultiplier") or 1
	if showDetail then
		oddsHeader.Text = GameConfig.Eggs[selectedEgg].Name .. "  every frog"
		for _, child in detailScroll:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		local odds = GameConfig.GetOdds(selectedEgg, luck)
		local rows = 0
		for tier, r in GameConfig.Rarities do
			if (odds[tier] or 0) > 0 then
				for mut = 0, #GameConfig.Mutations do
					local pct = GameConfig.OutcomePercent(selectedEgg, tier, mut, luck)
					local code = GameConfig.Encode(selectedEgg, tier, mut)
					label(detailScroll, {
						Text = string.format("%s   %s", GameConfig.UnitName(code), GameConfig.FormatPercent(pct)),
						Size = UDim2.new(1, -12, 0, 22),
						TextColor3 = if mut > 0 then GameConfig.Mutations[mut].Color else r.Color,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextScaled = false,
						TextSize = 15,
					})
					rows += 1
				end
			end
		end
		label(detailScroll, {
			Text = "Probabilities are rounded; displayed figures may not add to exactly 100%.",
			Size = UDim2.new(1, -12, 0, 44),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			TextScaled = false,
			TextSize = 13,
			TextColor3 = Color3.fromRGB(200, 200, 210),
		})
		detailScroll.CanvasSize = UDim2.fromOffset(0, rows * 24 + 52)
		oddsPanel.Size = UDim2.fromOffset(320, 420)
		return
	end
	oddsHeader.Text = GameConfig.Eggs[selectedEgg].Name .. " Odds"
	local y = 46
	local tierOdds = GameConfig.GetOdds(selectedEgg, luck)
	for i, r in GameConfig.Rarities do
		local row = oddsRows[i]
		row.Visible = tierOdds[i] > 0
		if tierOdds[i] > 0 then
			row.Position = UDim2.fromOffset(12, y)
			y += 28
			row.Text = string.format("%s   %s", r.Name, GameConfig.FormatPercent(tierOdds[i]))
		end
	end
	local chances = GameConfig.MutationChances(luck)
	y += 6
	for i, mu in GameConfig.Mutations do
		local row = mutRows[i]
		row.Visible = true
		row.Position = UDim2.fromOffset(12, y)
		row.Text = string.format("%s   %s   (x%d)", mu.Name, GameConfig.FormatPercent(chances[i] * 100), mu.Mult)
		y += 24
	end
	oddsLuck.Text = luck > 1 and ("LUCK x" .. (string.gsub(string.format("%.2f", luck), "%.?0+$", "")) .. " ACTIVE") or "ODDS lists every frog"
	oddsLuck.Position = UDim2.fromOffset(12, y + 4)
	oddsPanel.Size = UDim2.fromOffset(280, y + (if luck > 1 then 40 else 36))
end

---------------------------------------------------------------- modal system
local openModal: Frame? = nil
local modalClosed = Instance.new("BindableEvent")
local function closeModal(restoreOdds: boolean?)
	if openModal then
		openModal.Visible = false
		openModal = nil
		modalClosed:Fire()
	end
	if oddsHeld and restoreOdds ~= false then
		oddsPanel.Visible = true
		refreshOdds()
	end
end
local function modal(name: string, w: number, h: number, title: string, accent: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, 86) -- below the coin bar so balances stay visible
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = DARK
	f.Visible = false
	f.ZIndex = 40
	corner(f, 20)
	stroke(f, accent or GOLD, 4)
	f.Parent = gui
	label(f, { Name = "Title", Text = title, Size = UDim2.new(1, -110, 0, 46), Position = UDim2.fromOffset(20, 10), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 41 })
	local close = button(f, "Close", "X", RED, UDim2.fromOffset(52, 52))
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 8)
	close.ZIndex = 42;
	(close :: any).Title.ZIndex = 43
	close.Activated:Connect(closeModal)
	return f
end
local function showModal(f: Frame)
	if openModal and openModal ~= f then
		openModal.Visible = false
	end
	f.Visible = true
	openModal = f
	oddsPanel.Visible = false
	local s = scaleOf(f)
	s.Scale = 0.85
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end
local function toggleModal(f: Frame)
	if openModal == f then
		closeModal()
	else
		showModal(f)
	end
end
-- lets other LocalScripts (SocialController) share this one-modal-at-a-time system
do
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "ModalBridge"
	bridge.OnInvoke = function(op: string, f: Frame?)
		if op == "toggle" and f then
			toggleModal(f)
		elseif op == "show" and f then
			showModal(f)
		elseif op == "close" then
			if f == nil or openModal == f then
				closeModal()
			end
		end
		return openModal
	end
	bridge.Parent = gui
end
oddsBtn.Activated:Connect(function()
	local posted = postedCode(selectedEgg) > 0
	if not oddsPanel.Visible then
		oddsHeld = true
		showDetail = false
		if openModal then
			openModal.Visible = false
			openModal = nil
		end
		oddsPanel.Visible = true
		refreshOdds()
		return
	end
	if posted or showDetail then
		oddsHeld = false
		showDetail = false
		oddsPanel.Visible = false
		return
	end
	showDetail = true
	refreshOdds()
end)
local function zify(root: Instance, base: number)
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") and d.ZIndex < base then
			d.ZIndex = base
		end
	end
end

---------------------------------------------------------------- hatch overlay
local overlay = Instance.new("TextButton")
overlay.Name = "HatchOverlay"
overlay.Text = ""
overlay.AutoButtonColor = false
overlay.Size = UDim2.fromScale(1, 1)
overlay.Position = UDim2.fromOffset(0, 0)
-- transparent: the dim lives on a 3D backdrop (see hatch stage below) so the frog can sit in front of it
overlay.BackgroundTransparency = 1
overlay.BorderSizePixel = 0 -- default 1px border drew a seam under the inset fill
overlay.Visible = false
overlay.ZIndex = 30
overlay.Parent = gui
local rays: { Frame } = {}
for i = 1, 12 do
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.fromScale(0.5, 0.45)
	r.Size = UDim2.fromOffset(46, 900)
	r.BorderSizePixel = 0
	r.BackgroundColor3 = WHITE
	r.ZIndex = 30
	r.Visible = false
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.35, 0.55),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(0.65, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = r
	r.Parent = overlay
	rays[i] = r
end

-- Hatch stage: the revealed frog renders in the real 3D scene, a few studs in front of the camera,
-- instead of in a ViewportFrame. ViewportFrames render below screen resolution with flat lighting and
-- skip Highlights (the variant tints), so the frog looked blurry and washed out. A backdrop part just
-- behind the frog carries the dim + rays on a SurfaceGui, so the world is dimmed but the frog is not.
-- (kept in one table: this script is near Luau's 200-locals limit)
local stage = {
	FROG_DIST = 3.5, -- studs from camera; close enough that the character/world sits behind it
	BACK_DIST = 6,
	MARGIN = 1.2, -- backdrop overscan so its edges never show
	FROG_PX = 205, -- on-screen size (px) of the frog's largest dimension
	STEP = "MochiHatchStage",
	model = nil :: Model?,
	offset = CFrame.identity, -- model pivot relative to its bounding-box center, at pop = 1
	baseScale = 1, -- model scale that makes it FROG_PX big at pop = 1
	pop = Instance.new("NumberValue"), -- tweened 0.3 -> 1 for the reveal pop
	appliedPop = 1,
}
stage.pop.Value = 1

local revealAnchor = Instance.new("Frame") -- invisible; marks where on screen the frog goes
revealAnchor.Name = "RevealAnchor"
revealAnchor.AnchorPoint = Vector2.new(0.5, 0.5)
revealAnchor.Position = UDim2.fromScale(0.5, 0.45)
revealAnchor.Size = UDim2.fromOffset(340, 340)
revealAnchor.BackgroundTransparency = 1
revealAnchor.Parent = overlay

local stagePart = Instance.new("Part")
stagePart.Name = "HatchBackdrop"
stagePart.Anchored = true
stagePart.CanCollide = false
stagePart.CanQuery = false
stagePart.CanTouch = false
stagePart.CastShadow = false
stagePart.Transparency = 1
stagePart.Size = Vector3.new(1, 1, 0.05)
local stageGui = Instance.new("SurfaceGui")
stageGui.Face = Enum.NormalId.Back -- the part is oriented like the camera, so its Back face looks at it
stageGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
stageGui.LightInfluence = 0
stageGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
stageGui.Parent = stagePart
do
	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.fromRGB(20, 10, 30)
	dim.BackgroundTransparency = 0.35
	dim.BorderSizePixel = 0
	dim.Parent = stageGui
end
for _, r in rays do
	r.Parent = stageGui
end

local eggFrame = Instance.new("Frame")
eggFrame.AnchorPoint = Vector2.new(0.5, 0.5)
eggFrame.Position = UDim2.fromScale(0.5, 0.45)
eggFrame.Size = UDim2.fromOffset(170, 220)
eggFrame.BackgroundColor3 = Color3.fromRGB(255, 250, 235)
eggFrame.ZIndex = 32
corner(eggFrame, 110)
local eggStroke = stroke(eggFrame, PINK, 6)
eggFrame.Parent = overlay
local eggSpots: { Frame } = {}
for i, p in { Vector2.new(0.3, 0.3), Vector2.new(0.68, 0.48), Vector2.new(0.4, 0.7), Vector2.new(0.62, 0.18) } do
	local s = Instance.new("Frame")
	s.AnchorPoint = Vector2.new(0.5, 0.5)
	s.Position = UDim2.fromScale(p.X, p.Y)
	s.Size = UDim2.fromOffset(i == 4 and 22 or 34, i == 4 and 22 or 34)
	s.BackgroundColor3 = PINK
	s.ZIndex = 33
	corner(s, 20)
	s.Parent = eggFrame
	eggSpots[i] = s
end

local flash = Instance.new("Frame")
flash.Position = UDim2.fromOffset(0, -300)
flash.Size = UDim2.new(1, 0, 1, 300)
flash.BorderSizePixel = 0
flash.BackgroundColor3 = WHITE
flash.BackgroundTransparency = 1
flash.ZIndex = 36
flash.Parent = overlay

local newBadge = Instance.new("Frame")
newBadge.AnchorPoint = Vector2.new(0.5, 0.5)
newBadge.Position = UDim2.new(0.5, 130, 0.45, -130)
newBadge.Size = UDim2.fromOffset(110, 50)
newBadge.BackgroundColor3 = RED
newBadge.Rotation = 14
newBadge.ZIndex = 35
newBadge.Visible = false
corner(newBadge, 14)
stroke(newBadge, WHITE, 3)
newBadge.Parent = overlay
label(newBadge, { Text = "NEW!", Size = UDim2.new(1, -12, 1, -10), Position = UDim2.fromOffset(6, 5), ZIndex = 36 })

local resultTitle = label(overlay, { Name = "Result", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromOffset(700, 66), Text = "", ZIndex = 34 })
local resultSub = label(overlay, { Name = "Sub", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.68, 70), Size = UDim2.fromOffset(600, 34), Text = "", ZIndex = 34 })
local tapHint = label(overlay, { Name = "Tap", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.68, 112), Size = UDim2.fromOffset(300, 24), Text = "tap to continue", TextTransparency = 0.3, ZIndex = 34, Visible = false })

local hatching = false
local raysOn = false
local skipRequested = false
overlay.Activated:Connect(function()
	skipRequested = true
end)

-- world-space size of one screen pixel at distance d from the camera
function stage.pxSize(cam: Camera, d: number): number
	return 2 * d * math.tan(math.rad(cam.FieldOfView) / 2) / math.max(1, cam.ViewportSize.Y)
end

function stage.update()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camCF = cam.CFrame
	local vs = cam.ViewportSize
	-- backdrop fills the view (with overscan) just behind the frog
	local h = 2 * stage.BACK_DIST * math.tan(math.rad(cam.FieldOfView) / 2) * stage.MARGIN
	stagePart.Size = Vector3.new(h * vs.X / math.max(1, vs.Y), h, 0.05)
	stagePart.CFrame = camCF * CFrame.new(0, 0, -stage.BACK_DIST)
	stageGui.CanvasSize = vs * stage.MARGIN
	-- frog sits on the camera ray through the GUI anchor, so it lines up with the title/badge
	local c = revealAnchor.AbsolutePosition + revealAnchor.AbsoluteSize / 2
	local ray = cam:ScreenPointToRay(c.X, c.Y)
	local pos = ray.Origin + ray.Direction * stage.FROG_DIST
	local vp = cam:WorldToViewportPoint(pos)
	local pad = vs * (stage.MARGIN - 1) / 2
	for _, r in rays do
		r.Position = UDim2.fromOffset(vp.X + pad.X, vp.Y + pad.Y)
	end
	local model = stage.model
	if model then
		if stage.appliedPop ~= stage.pop.Value then
			stage.appliedPop = stage.pop.Value
			model:ScaleTo(stage.baseScale * math.max(0.05, stage.appliedPop))
		end
		local wobble = math.sin(os.clock() * 1.6) * 0.35
		local face = CFrame.lookAt(pos, camCF.Position + camCF.UpVector * 0.4) * CFrame.Angles(0, wobble, 0)
		model:PivotTo(face * (stage.offset - stage.offset.Position + stage.offset.Position * stage.appliedPop))
	end
end

function stage.show()
	stagePart.Parent = workspace.CurrentCamera
	RunService:UnbindFromRenderStep(stage.STEP)
	RunService:BindToRenderStep(stage.STEP, Enum.RenderPriority.Camera.Value + 1, stage.update)
	stage.update()
end

function stage.clear()
	if stage.model then
		stage.model:Destroy()
		stage.model = nil
	end
end

function stage.hide()
	stage.clear()
	RunService:UnbindFromRenderStep(stage.STEP)
	stagePart.Parent = nil
end

local function waitOrSkip(t: number)
	local start = os.clock()
	while os.clock() - start < t and not skipRequested do
		task.wait()
	end
end

local function playHatch(code: number, merges: { { number } }, info: { [string]: any })
	local eggIndex, tier = GameConfig.Decode(code)
	local rarity = GameConfig.Rarities[tier]
	local eggDef = GameConfig.Eggs[eggIndex]
	hatching = true
	closeModal(false)
	oddsPanel.Visible = false
	skipRequested = false
	overlay.Visible = true
	tapHint.Visible = false
	newBadge.Visible = false
	for _, r in rays do
		r.Visible = false
	end
	raysOn = false
	stage.clear()
	stage.show()
	resultTitle.Text = ""
	resultSub.Text = ""
	-- egg look per family (distinct colors for all 6 egg families)
	local EGG_STROKES = {
		[1] = PINK,
		[2] = Color3.fromRGB(200, 140, 20),
		[3] = Color3.fromRGB(90, 55, 220),
		[4] = Color3.fromRGB(255, 110, 195),
		[5] = Color3.fromRGB(70, 155, 65),
		[6] = Color3.fromRGB(90, 115, 235),
	}
	local EGG_SPOT_COLORS = {
		[1] = PINK,
		[2] = WHITE,
		[3] = Color3.fromRGB(255, 230, 120),
		[4] = Color3.fromRGB(255, 235, 120),
		[5] = Color3.fromRGB(255, 165, 215),
		[6] = Color3.fromRGB(220, 235, 255),
	}
	eggFrame.BackgroundColor3 = eggDef.Color
	eggStroke.Color = EGG_STROKES[eggIndex] or PINK
	for _, s in eggSpots do
		s.BackgroundColor3 = EGG_SPOT_COLORS[eggIndex] or WHITE
	end
	local fastHatch = player:GetAttribute("SettingFastHatch") == true or autoHatchOn
	if not fastHatch then
		eggFrame.Visible = true
		eggFrame.Rotation = 0
		local es = scaleOf(eggFrame)
		es.Scale = 0.2
		TweenService:Create(es, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.wait(0.25)
		-- shake harder and harder (longer for rarer pulls to build hype)
		local shakes = tier >= 4 and 10 or 6
		for i = 1, shakes do
			local amp = 6 + i * 2.2
			eggFrame.Rotation = (i % 2 == 0) and amp or -amp
			eggFrame.Position = UDim2.new(0.5, (i % 2 == 0) and 4 or -4, 0.45, 0)
			if i % 3 == 0 then
				sfx("Coin", 0.7 + i * 0.05)
			end
			task.wait(math.max(0.04, 0.13 - i * 0.008))
		end
		eggFrame.Position = UDim2.fromScale(0.5, 0.45)
	else
		eggFrame.Visible = false
	end
	sfx("EggCrack")
	flash.BackgroundTransparency = 0
	TweenService:Create(flash, TweenInfo.new(fastHatch and 0.22 or 0.45), { BackgroundTransparency = 1 }):Play()
	eggFrame.Visible = false
	-- reveal: build the frog and place it on the 3D stage in front of the camera
	local model = UnitVisuals.Build(code)
	for _, d in model:GetDescendants() do
		if d:IsA("BillboardGui") or d:IsA("PointLight") then
			d:Destroy()
		elseif d:IsA("ParticleEmitter") then
			d.LockedToPart = true -- the frog follows the camera; keep its sparkles with it
		elseif d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	local cf, size = model:GetBoundingBox()
	local cam = workspace.CurrentCamera
	local targetSize = stage.FROG_PX * stage.pxSize(cam, stage.FROG_DIST)
	stage.baseScale = model:GetScale() * targetSize / math.max(size.X, size.Y, size.Z)
	model:ScaleTo(stage.baseScale)
	cf = model:GetBoundingBox()
	stage.offset = cf:ToObjectSpace(model:GetPivot())
	stage.pop.Value = 0.3
	stage.appliedPop = 1 -- forces a ScaleTo on the next stage update
	model.Name = "HatchReveal"
	model.Parent = stagePart.Parent
	stage.model = model
	stage.update()
	TweenService:Create(stage.pop, TweenInfo.new(fastHatch and 0.2 or 0.4, Enum.EasingStyle.Back), { Value = 1 }):Play()
	for _, r in rays do
		r.BackgroundColor3 = rarity.Color
		r.Visible = tier >= 2
	end
	raysOn = tier >= 2
	local batchCount = info.codes and #info.codes or 1
	resultTitle.Text = (if batchCount > 1 then string.format("%dx HATCH!  ", batchCount) else "") .. string.upper(GameConfig.UnitName(code)) .. "!"
	resultTitle.TextColor3 = rarity.Color
	local mutDef = GameConfig.Mutation(code)
	if mutDef then
		resultTitle.TextColor3 = mutDef.Color
		for _, r in rays do
			r.BackgroundColor3 = mutDef.Color
			r.Visible = true
		end
		raysOn = true
	end
	local pearlBit = string.format("%s pearls / drop", abbreviate(GameConfig.UnitValue(code)))
	local mutBit = if mutDef then string.format("  (%s x%d!)", string.upper(mutDef.Name), mutDef.Mult) else ""
	if info.posted then
		resultSub.Text = "Posted hatch  -  " .. pearlBit .. mutBit
	else
		local pct = tonumber(info.odds) or 0
		resultSub.Text = string.format("%s  -  %s%s", pct > 0 and oneIn(pct) or "Hatched", pearlBit, mutBit)
	end
	bump(resultTitle, 1.5)
	if info.isNew then
		newBadge.Visible = true
		bump(newBadge, 1.8)
	end
	if tier >= 5 or mutDef then
		stinger("MythicHatch", 2.8)
		confetti(90)
	elseif tier >= 4 then
		stinger("RareHatch", 1.9)
		confetti(40)
	end
	if fastHatch then
		task.wait(0.45)
	else
		task.wait(0.35)
		tapHint.Visible = true
		skipRequested = false
		waitOrSkip((tier >= 5 or mutDef) and 3.0 or (tier >= 4 and 2.0 or 1.2))
	end
	overlay.Visible = false
	raysOn = false
	stage.hide()
	hatching = false
	if info.progress then
		showToast(string.format("%d/3 toward %s", info.progress, GameConfig.UnitName(code + 1)), rarity.Color, 2.4)
	end
	for _, m in merges do
		sfx("MergePop", 1 + (select(2, GameConfig.Decode(m[2])) :: number) * 0.06)
		local _, toTier, toMut = GameConfig.Decode(m[2])
		local _, _, fromMut = GameConfig.Decode(m[1])
		if toMut > fromMut then
			-- the merge rolled a mutation: make it a moment
			local mu = GameConfig.Mutations[toMut]
			stinger("RareHatch", 1.9)
			confetti(60)
			showToast(string.format("LUCKY MERGE!  %s  (x%d value)", string.upper(GameConfig.UnitName(m[2])), mu.Mult), mu.Color, 3)
			task.wait(1.4)
		else
			showToast(string.format("MERGE!  3x %s  ->  %s", GameConfig.UnitName(m[1]), GameConfig.UnitName(m[2])), GameConfig.Rarities[toTier].Color)
		end
		task.wait(0.7)
	end
	local released = info.released or {}
	if #released > 0 then
		local text = if #released == 1
			then "Plot full: released " .. GameConfig.UnitName(released[1])
			else string.format("Plot full: released %d weakest frogs", #released)
		showToast(text, Color3.fromRGB(255, 220, 160), 2.2)
	end
end

---------------------------------------------------------------- left grid: Shop, Codes, Daily, Index, Settings
local left = Instance.new("Frame")
left.Name = "LeftColumn"
left.AnchorPoint = Vector2.new(0, 0.5)
left.Position = UDim2.new(0, 12, 0.36, 0) -- shifted up to stay clear of mobile thumbstick
left.Size = UDim2.fromOffset(164, 344)
left.BackgroundTransparency = 1
left.Parent = gui
local lgrid = Instance.new("UIGridLayout")
lgrid.CellSize = UDim2.fromOffset(78, 78)
lgrid.CellPadding = UDim2.fromOffset(8, 8)
lgrid.SortOrder = Enum.SortOrder.LayoutOrder
lgrid.Parent = left
local function iconButton(order: number, name: string, icon: string, caption: string, color: Color3): TextButton
	local b = button(left, name, "", color, UDim2.fromOffset(78, 78))
	b.LayoutOrder = order
	local t = (b :: any).Title :: TextLabel
	t.Text = ""
	t.Visible = false
	local img = Instance.new("ImageLabel")
	img.Name = "Icon"
	img.Image = icon
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.AnchorPoint = Vector2.new(0.5, 0)
	img.Size = UDim2.fromScale(0.7, 0.7)
	img.Position = UDim2.new(0.5, 0, 0, -6)
	img.ZIndex = b.ZIndex + 1
	img.Parent = b
	local cap = label(b, { Name = "Caption", Text = caption, Size = UDim2.new(1, -8, 0.28, 0), Position = UDim2.new(0, 4, 0.68, 0) })
	-- one shared cap so long words (UPGRADES) don't render smaller than short ones (SHOP)
	local cap2 = Instance.new("UITextSizeConstraint")
	cap2.MaxTextSize = 14
	cap2.Parent = cap
	return b
end
local shopBtn = iconButton(1, "Shop", ICONS.Shop, "SHOP", Color3.fromRGB(255, 190, 60))
local upgradesBtn = iconButton(2, "Upgrades", ICONS.Upgrades, "UPGRADES", Color3.fromRGB(110, 220, 120))
local giftsBtn = iconButton(3, "Gifts", ICONS.Gifts, "GIFTS", Color3.fromRGB(255, 150, 90))
local dailyBtn = iconButton(4, "Daily", ICONS.Daily, "DAILY", Color3.fromRGB(255, 120, 140))
local codesBtn = iconButton(5, "Codes", ICONS.Codes, "CODES", Color3.fromRGB(190, 120, 255))
local indexBtn = iconButton(6, "Index", ICONS.Index, "INDEX", Color3.fromRGB(90, 200, 160))
local frogsBtn = iconButton(7, "Frogs", EGG_ICONS.Frog, "FROGS", PINK)
local settingsBtn = iconButton(8, "Settings", ICONS.Options, "OPTIONS", Color3.fromRGB(150, 160, 190))

---------------------------------------------------------------- MY FROGS & SANCTUARY MANAGER
-- scoped in do/end: HudController sits near Luau's 200-local limit
do
	local frogsModal = modal("FrogsPanel", 720, 540, "My Frogs & Sanctuary", PINK)
	local sanctBar = Instance.new("Frame")
	sanctBar.Name = "SanctuaryBar"
	sanctBar.Position = UDim2.fromOffset(16, 64)
	sanctBar.Size = UDim2.new(1, -32, 0, 96)
	sanctBar.BackgroundColor3 = Color3.fromRGB(60, 42, 82)
	sanctBar.ZIndex = 41
	corner(sanctBar, 14)
	stroke(sanctBar, GOLD, 2)
	sanctBar.Parent = frogsModal
	local sanctHeader = label(sanctBar, { Name = "Header", Text = "SANCTUARY TROPHIES (0/0) — Survive Rebirth!", Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 6), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 42 })
	local sanctList = Instance.new("Frame")
	sanctList.Position = UDim2.fromOffset(8, 34)
	sanctList.Size = UDim2.new(1, -16, 0, 56)
	sanctList.BackgroundTransparency = 1
	sanctList.ZIndex = 42
	sanctList.Parent = sanctBar
	local sLayout = Instance.new("UIListLayout")
	sLayout.FillDirection = Enum.FillDirection.Horizontal
	sLayout.Padding = UDim.new(0, 8)
	sLayout.Parent = sanctList

	local frogsScroll = Instance.new("ScrollingFrame")
	frogsScroll.Name = "PlotFrogs"
	frogsScroll.Position = UDim2.fromOffset(16, 170)
	frogsScroll.Size = UDim2.new(1, -32, 1, -184)
	frogsScroll.BackgroundTransparency = 1
	frogsScroll.ScrollBarThickness = 8
	frogsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	frogsScroll.CanvasSize = UDim2.new()
	frogsScroll.ZIndex = 41
	frogsScroll.Parent = frogsModal
	local fListLayout = Instance.new("UIListLayout")
	fListLayout.Padding = UDim.new(0, 8)
	fListLayout.Parent = frogsScroll

	local function parseLocked(): { [number]: number }
		local t = {}
		for pair in string.gmatch(player:GetAttribute("Locked") or "", "[^,]+") do
			local c, n = string.match(pair, "(%d+):(%d+)")
			if c and n then
				t[tonumber(c) :: number] = tonumber(n) :: number
			end
		end
		return t
	end

	-- A full plot and a full sanctuary cannot pin or unpin. The player picks one side,
	-- then the other, and the two frogs trade places.
	local pending: { kind: string, index: number?, code: number? }? = nil
	local SWAP_COL = Color3.fromRGB(80, 200, 255)

	local function refreshFrogsModal()
		for _, ch in sanctList:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		for _, ch in frogsScroll:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local sSlots = player:GetAttribute("SanctuarySlots") or 0
		local sCodes: { number } = {}
		for tok in string.gmatch(player:GetAttribute("Sanctuary") or "", "[^,]+") do
			local n = tonumber(tok)
			if n then
				table.insert(sCodes, n)
			end
		end
		local earnB = player:GetAttribute("SanctuaryEarnBonus") or 0
		local luckB = player:GetAttribute("SanctuaryLuckBonus") or 0
		sanctHeader.Text = if sSlots == 0
			then "SANCTUARY TROPHIES — Rebirth 1 time to unlock your first trophy pedestal!"
			else string.format("SANCTUARY (%d/%d)  +%d%% Coins  +%d%% Luck  (Kept on Rebirth!)", #sCodes, sSlots, earnB, luckB)
		for i = 1, math.max(sSlots, 1) do
			local code = sCodes[i]
			local slot = Instance.new("Frame")
			slot.Size = UDim2.fromOffset(216, 52)
			slot.BackgroundColor3 = DARK
			slot.ZIndex = 43
			corner(slot, 10)
			local slotArmed = code ~= nil and pending ~= nil and pending.kind == "sanctuary" and pending.index == i
			stroke(slot, if slotArmed then SWAP_COL elseif code then GOLD else GREY, if slotArmed then 3 else 2)
			slot.Parent = sanctList
			if sSlots == 0 then
				label(slot, { Text = "Unlocks at R1", Size = UDim2.fromScale(1, 1), TextColor3 = GREY, ZIndex = 44 })
			elseif code then
				local eB, lB = GameConfig.SanctuaryBuff(code)
				local armed = pending ~= nil and pending.kind == "sanctuary" and pending.index == i
				local swapTarget = pending ~= nil and pending.kind == "plot"
				label(slot, { Text = GameConfig.UnitName(code), Size = UDim2.new(1, -68, 0.55, 0), Position = UDim2.fromOffset(6, 2), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, ZIndex = 44 })
				label(slot, { Text = string.format("+%d%%$ +%d%%L", math.floor(eB * 100 + 0.5), math.floor(lB * 100 + 0.5)), Size = UDim2.new(1, -68, 0.42, 0), Position = UDim2.new(0, 6, 0.54, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREEN, ZIndex = 44 })
				local unpinText = if armed or swapTarget then "SWAP" else "OUT"
				local unpinColor = if armed or swapTarget then SWAP_COL else RED
				local unpin = button(slot, "Unpin", unpinText, unpinColor, UDim2.fromOffset(56, 36))
				unpin.Position = UDim2.new(1, -62, 0.5, -18)
				unpin.ZIndex = 44;
				(unpin :: any).Title.ZIndex = 45
				unpin.Activated:Connect(function()
					if pending and pending.kind == "plot" and pending.code then
						FrogAction:FireServer("swapSanctuary", { code = pending.code, index = i })
						pending = nil
						return
					end
					if pending and pending.kind == "sanctuary" and pending.index == i then
						pending = nil
						showToast("Switch cancelled", WHITE)
						refreshFrogsModal()
						return
					end
					local cap = player:GetAttribute("UnitCap") or 0
					local unitCount = player:GetAttribute("UnitCount") or 0
					if cap > 0 and unitCount >= cap then
						pending = { kind = "sanctuary", index = i }
						showToast("Plot is full. Tap SWAP on a frog to switch, or tap SWAP again to cancel.", GOLD, 3.2)
						refreshFrogsModal()
						return
					end
					pending = nil
					FrogAction:FireServer("unpinSanctuary", i)
				end)
			else
				label(slot, { Text = "Empty Trophy Slot", Size = UDim2.fromScale(1, 1), TextColor3 = GREY, ZIndex = 44 })
			end
		end

		-- Active Plot Frogs
		local units: { number } = {}
		for tok in string.gmatch(player:GetAttribute("Units") or "", "[^,]+") do
			local n = tonumber(tok)
			if n then
				table.insert(units, n)
			end
		end
		table.sort(units, function(a, b)
			return GameConfig.UnitValue(a) > GameConfig.UnitValue(b)
		end)
		local locked = parseLocked()
		local buddyCode = player:GetAttribute("Buddy") or 0
		local maxEggMult = player:GetAttribute("MaxEggMult") or 1
		local seenCounts: { [number]: number } = {}
		for _, code in units do
			seenCounts[code] = (seenCounts[code] or 0) + 1
		end
		local shown: { [number]: boolean } = {}
		for _, code in units do
			if not shown[code] then
				shown[code] = true
				local cnt = seenCounts[code]
				local isLocked = (locked[code] or 0) > 0
				local isBuddy = buddyCode == code
				local effVal = GameConfig.EffectiveUnitValue(code, maxEggMult)
				local rawVal = GameConfig.UnitValue(code)
				local softCapped = effVal < rawVal
				local _, tier, mut = GameConfig.Decode(code)
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -12, 0, 56)
				row.BackgroundColor3 = Color3.fromRGB(58, 40, 78)
				row.ZIndex = 42
				corner(row, 12)
				local armedFrog = pending ~= nil and pending.kind == "plot" and pending.code == code
				stroke(row, if armedFrog then SWAP_COL elseif isLocked then GOLD else INK, if armedFrog then 3 else 2)
				row.Parent = frogsScroll
				local nameCol = if mut > 0 then GameConfig.Mutations[mut].Color else GameConfig.Rarities[tier].Color
				label(row, { Text = string.format("%s  x%d%s", GameConfig.UnitName(code), cnt, isLocked and "  [LOCKED]" or ""), Size = UDim2.new(0.48, 0, 0.55, 0), Position = UDim2.fromOffset(10, 3), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = nameCol, ZIndex = 43 })
				label(row, { Text = string.format("%s pearls/drop%s", abbreviate(effVal), softCapped and " (soft-capped)" or ""), Size = UDim2.new(0.48, 0, 0.4, 0), Position = UDim2.new(0, 10, 0.55, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = softCapped and Color3.fromRGB(255, 190, 120) or PEARL, ZIndex = 43 })

				local lkBtn = button(row, "Lock", isLocked and "UNLOCK" or "LOCK", isLocked and GOLD or GREY, UDim2.fromOffset(74, 38))
				lkBtn.Position = UDim2.new(1, -330, 0.5, -19)
				lkBtn.ZIndex = 43;
				(lkBtn :: any).Title.ZIndex = 44
				lkBtn.Activated:Connect(function()
					FrogAction:FireServer("lock", code)
				end)

				local budBtn = button(row, "Buddy", isBuddy and "BUDDY*" or "BUDDY", isBuddy and GREEN or BLUE, UDim2.fromOffset(74, 38))
				budBtn.Position = UDim2.new(1, -250, 0.5, -19)
				budBtn.ZIndex = 43;
				(budBtn :: any).Title.ZIndex = 44
				budBtn.Activated:Connect(function()
					SetBuddy:FireServer(code)
				end)

				local swapFrog = pending ~= nil and pending.kind == "sanctuary"
				local pinText = if armedFrog or swapFrog then "SWAP" else "TROPHY"
				local pinColor = if armedFrog or swapFrog then SWAP_COL else Color3.fromRGB(255, 185, 65)
				local pinBtn = button(row, "Pin", pinText, pinColor, UDim2.fromOffset(78, 38))
				pinBtn.Position = UDim2.new(1, -170, 0.5, -19)
				pinBtn.ZIndex = 43;
				(pinBtn :: any).Title.ZIndex = 44
				pinBtn.Activated:Connect(function()
					if pending and pending.kind == "sanctuary" and pending.index then
						FrogAction:FireServer("swapSanctuary", { code = code, index = pending.index })
						pending = nil
						return
					end
					if pending and pending.kind == "plot" and pending.code == code then
						pending = nil
						showToast("Switch cancelled", WHITE)
						refreshFrogsModal()
						return
					end
					if sSlots > 0 and #sCodes >= sSlots then
						pending = { kind = "plot", code = code }
						showToast("Sanctuary is full. Tap SWAP on a trophy to switch, or tap SWAP again to cancel.", GOLD, 3.2)
						refreshFrogsModal()
						return
					end
					pending = nil
					FrogAction:FireServer("pinSanctuary", code)
				end)

				local relBtn = button(row, "Release", "DEL", RED, UDim2.fromOffset(78, 38))
				relBtn.Position = UDim2.new(1, -86, 0.5, -19)
				relBtn.ZIndex = 43;
				(relBtn :: any).Title.ZIndex = 44
				relBtn.Activated:Connect(function()
					FrogAction:FireServer("release", code)
				end)
			end
		end
	end
	for _, a in { "Units", "Sanctuary", "SanctuarySlots", "Locked", "Buddy", "MaxEggMult" } do
		player:GetAttributeChangedSignal(a):Connect(function()
			if frogsModal.Visible then
				refreshFrogsModal()
			end
		end)
	end
	frogsBtn.Activated:Connect(function()
		pending = nil
		refreshFrogsModal()
		toggleModal(frogsModal)
	end)
end
local dailyDot = redDot(dailyBtn)
local indexDot = redDot(indexBtn)
local upgradesDot = redDot(upgradesBtn)
local giftsDot = redDot(giftsBtn)

---------------------------------------------------------------- SHOP
local shop = modal("ShopPanel", 720, 520, "Shop")
local scroll = Instance.new("ScrollingFrame")
scroll.Name = "Items"
scroll.Position = UDim2.fromOffset(16, 66)
scroll.Size = UDim2.new(1, -32, 1, -82)
scroll.BackgroundTransparency = 1
scroll.ScrollBarThickness = 8
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.CanvasSize = UDim2.new()
scroll.ZIndex = 41
scroll.Parent = shop
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(128, 200)
grid.CellPadding = UDim2.fromOffset(10, 10)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = scroll

local shopCards: { { frame: Frame, refresh: () -> () } } = {}
local function card(order: number, title: string, sub: string, color: Color3, image: string?, onBuy: () -> (), state: (() -> (string, boolean))?)
	local f = Instance.new("Frame")
	f.Name = title
	f.LayoutOrder = order
	f.BackgroundColor3 = color
	f.ZIndex = 42
	corner(f, 14)
	stroke(f, INK, 3)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(WHITE, Color3.fromRGB(120, 120, 140))
	g.Rotation = 90
	g.Parent = f
	f.Parent = scroll
	if image and image ~= "" then
		local img = Instance.new("ImageLabel")
		img.Name = "Art"
		img.BackgroundTransparency = 1
		img.Image = image
		img.Size = UDim2.new(1, -8, 1, -72)
		img.Position = UDim2.fromOffset(4, 4)
		img.ScaleType = Enum.ScaleType.Fit
		img.ZIndex = 43
		corner(img, 10)
		img.Parent = f
		label(f, { Text = string.upper(title), Size = UDim2.new(1, -12, 0, 24), Position = UDim2.new(0, 6, 1, -68), ZIndex = 44 })
	else
		label(f, { Text = title, Size = UDim2.new(1, -12, 0, 30), Position = UDim2.fromOffset(6, 14), ZIndex = 43 })
		label(f, { Text = sub, Size = UDim2.new(1, -12, 0, 60), Position = UDim2.fromOffset(6, 50), ZIndex = 43, TextColor3 = Color3.fromRGB(255, 245, 220), TextWrapped = true })
	end
	local b = button(f, "Buy", "", GREEN, UDim2.new(1, -16, 0, 34))
	b.Position = UDim2.new(0, 8, 1, -42)
	b.ZIndex = 43;
	(b :: any).Title.ZIndex = 44
	b.Activated:Connect(onBuy)
	local function refreshCard()
		local text, enabled = "", true
		if state then
			text, enabled = state()
		end
		(b :: any).Title.Text = text
		b.BackgroundColor3 = enabled and GREEN or Color3.fromRGB(150, 150, 160)
	end
	table.insert(shopCards, { frame = f, refresh = refreshCard })
	refreshCard()
	return f
end

local function ownedSkins(): { [string]: boolean }
	local t = {}
	for k in string.gmatch(player:GetAttribute("OwnedSkins") or "", "[^,]+") do
		t[k] = true
	end
	return t
end
for i, skin in MonetizationConfig.Skins do
	card(i, skin.Key, "Frog skin aura", skin.Color, skin.Image, function()
		if ownedSkins()[skin.Key] then
			EquipSkin:FireServer(skin.Key)
		else
			PromptPurchase:FireServer("skin", skin.Key)
		end
	end, function()
		if player:GetAttribute("EquippedSkin") == skin.Key then
			return "EQUIPPED", true
		elseif ownedSkins()[skin.Key] then
			return "EQUIP", true
		end
		return skin.Id == 0 and "SOON" or ("R$ " .. skin.PriceRobux), skin.Id ~= 0
	end)
end
local order = 10
for key, pass in MonetizationConfig.Passes do
	if pass.Offered == false then
		continue
	end
	order += 1
	card(order, pass.Name, pass.Description, Color3.fromRGB(255, 200, 70), nil, function()
		PromptPurchase:FireServer("pass", key)
	end, function()
		if player:GetAttribute("Owns" .. key) then
			return "OWNED", false
		end
		return pass.Id == 0 and "SOON" or ("R$ " .. pass.PriceRobux), pass.Id ~= 0
	end)
end
local productCards: { [string]: Frame } = {}
for key, product in MonetizationConfig.Products do
	if product.Offered == false then
		continue
	end
	order += 1
	productCards[key] = card(order, product.Name, product.Description, Color3.fromRGB(110, 200, 255), nil, function()
		PromptPurchase:FireServer("product", key)
	end, function()
		return product.Id == 0 and "SOON" or ("R$ " .. product.PriceRobux), product.Id ~= 0
	end)
end
local function refreshShop()
	for _, c in shopCards do
		c.refresh()
	end
	for key, product in MonetizationConfig.Products do
		local frame = productCards[key]
		if frame then
			frame.Visible = product.Offered ~= false
		end
	end
end
for _, a in { "OwnedSkins", "EquippedSkin", "OwnsCash2x", "OwnsAutoCollect", "OwnsPlotSlots", "PaidRandomRestricted" } do
	player:GetAttributeChangedSignal(a):Connect(refreshShop)
end
refreshShop()
shopBtn.Activated:Connect(function()
	toggleModal(shop)
end)

---------------------------------------------------------------- CODES
do
	local codes = modal("CodesPanel", 460, 250, "Redeem Code", Color3.fromRGB(190, 120, 255))
	local box = Instance.new("TextBox")
	box.Name = "CodeBox"
	box.Position = UDim2.fromOffset(20, 72)
	box.Size = UDim2.new(1, -40, 0, 56)
	box.BackgroundColor3 = WHITE
	box.PlaceholderText = "Enter code from TikTok..."
	box.Text = ""
	box.Font = FONT
	box.TextScaled = true
	box.TextColor3 = INK
	box.ClearTextOnFocus = false
	box.ZIndex = 41
	corner(box, 12)
	box.Parent = codes
	local redeem = button(codes, "Redeem", "REDEEM", GREEN, UDim2.new(1, -40, 0, 56))
	redeem.Position = UDim2.fromOffset(20, 138)
	redeem.ZIndex = 41;
	(redeem :: any).Title.ZIndex = 42
	local codeStatus = label(codes, { Name = "Status", Text = "", Size = UDim2.new(1, -40, 0, 30), Position = UDim2.fromOffset(20, 204), ZIndex = 41 })
	local redeeming = false
	redeem.Activated:Connect(function()
		if redeeming or box.Text == "" then
			return
		end
		redeeming = true
		codeStatus.Text = "..."
		local ok, success, msg = pcall(function()
			return RedeemCode:InvokeServer(box.Text)
		end)
		redeeming = false
		if ok then
			codeStatus.Text = msg or ""
			codeStatus.TextColor3 = success and Color3.fromRGB(140, 255, 140) or Color3.fromRGB(255, 130, 130)
			if success then
				sfx("Sell")
				confetti(40)
				burstInto(coinIcon, GOLD, 8)
				box.Text = ""
			end
		else
			codeStatus.Text = "Try again"
		end
	end)
	codesBtn.Activated:Connect(function()
		codeStatus.Text = ""
		toggleModal(codes)
	end)
end

---------------------------------------------------------------- DAILY
local daily = modal("DailyPanel", 700, 300, "Daily Rewards", Color3.fromRGB(255, 120, 140))
local dayTiles: { { frame: Frame, stroke: UIStroke, check: TextLabel } } = {}
for d, reward in GameConfig.DailyRewards do
	local f = Instance.new("Frame")
	f.Name = "Day" .. d
	f.Position = UDim2.fromOffset(20 + (d - 1) * 96, 70)
	f.Size = UDim2.fromOffset(88, 132)
	f.BackgroundColor3 = d == 7 and Color3.fromRGB(120, 70, 160) or Color3.fromRGB(70, 50, 95)
	f.ZIndex = 41
	corner(f, 14)
	local st = stroke(f, INK, 3)
	f.Parent = daily
	label(f, { Text = "Day " .. d, Size = UDim2.new(1, -10, 0, 26), Position = UDim2.fromOffset(5, 6), ZIndex = 42 })
	label(f, { Text = reward.Minutes .. " MIN", Size = UDim2.new(1, -10, 0, 30), Position = UDim2.fromOffset(5, 36), TextColor3 = GOLD, ZIndex = 42 })
	label(f, { Text = "of coins", Size = UDim2.new(1, -10, 0, 16), Position = UDim2.fromOffset(5, 64), TextColor3 = GOLD, ZIndex = 42 })
	if reward.FreeRareEggs then
		label(f, { Text = "+ RARE EGG", Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(5, 82), TextColor3 = PINK, ZIndex = 42 })
	end
	local check = label(f, { Text = "CLAIMED", Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(5, 104), TextColor3 = GREEN, ZIndex = 42, Visible = false })
	dayTiles[d] = { frame = f, stroke = st, check = check }
end
local claimBtn = button(daily, "Claim", "CLAIM!", GREEN, UDim2.new(1, -40, 0, 56))
claimBtn.Position = UDim2.fromOffset(20, 222)
claimBtn.ZIndex = 41;
(claimBtn :: any).Title.ZIndex = 42
local function refreshDaily()
	local claimable = player:GetAttribute("DailyClaimable") == true
	local streak = player:GetAttribute("DailyStreak") or 1
	local claimedThrough = claimable and streak - 1 or streak
	for d, t in dayTiles do
		t.check.Visible = d <= claimedThrough
		t.frame.BackgroundTransparency = d <= claimedThrough and 0.45 or 0
		local today = claimable and d == streak
		t.stroke.Color = today and GOLD or INK
		t.stroke.Thickness = today and 5 or 3
	end
	(claimBtn :: any).Title.Text = claimable and ("CLAIM DAY " .. streak .. "!") or "Come back tomorrow!"
	claimBtn.BackgroundColor3 = claimable and GREEN or GREY
	dailyDot.Visible = claimable
end
claimBtn.Activated:Connect(function()
	if player:GetAttribute("DailyClaimable") == true then
		ClaimDaily:FireServer()
	end
end)
dailyBtn.Activated:Connect(function()
	refreshDaily()
	toggleModal(daily)
end)
player:GetAttributeChangedSignal("DailyClaimable"):Connect(refreshDaily)
player:GetAttributeChangedSignal("DailyStreak"):Connect(refreshDaily)
refreshDaily()

---------------------------------------------------------------- UPGRADES (coin sink, kept through rebirth)
local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade") :: RemoteEvent
local ClaimGift = Remotes:WaitForChild("ClaimGift") :: RemoteEvent
local upgrades = modal("UpgradesPanel", 580, 82 + #GameConfig.Upgrades * 92, "Upgrades", Color3.fromRGB(110, 220, 120))
local upgRows: { [string]: { [string]: any } } = {}
local function fmtEffect(id: string, lvl: number): string
	local v = GameConfig.UpgradeEffect(id, lvl)
	if id == "Value" then
		return string.format("x%.1f coins", v)
	elseif id == "Drops" then
		-- match the server: Lantern Pond (R10) makes every level 10% faster
		return string.format("%.2fs per pearl", GameConfig.DropSeconds(lvl, player:GetAttribute("Rebirths") or 0))
	elseif id == "Range" then
		return string.format("%g studs", v)
	elseif id == "Luck" then
		return string.format("x%.2f luck", v)
	end
	return string.format("%d speed", v)
end
for i, u in GameConfig.Upgrades do
	local row = Instance.new("Frame")
	row.Name = u.Id
	row.Position = UDim2.fromOffset(16, 66 + (i - 1) * 92)
	row.Size = UDim2.new(1, -32, 0, 82)
	row.BackgroundColor3 = Color3.fromRGB(70, 50, 95)
	row.ZIndex = 41
	corner(row, 14)
	stroke(row, INK, 3)
	row.Parent = upgrades
	if UPGRADE_ICONS[u.Id] then
		local ic = Instance.new("ImageLabel")
		ic.Name = "Icon"
		ic.Image = UPGRADE_ICONS[u.Id]
		ic.BackgroundTransparency = 1
		ic.ScaleType = Enum.ScaleType.Fit
		ic.Size = UDim2.fromOffset(70, 70)
		ic.Position = UDim2.fromOffset(6, 6)
		ic.ZIndex = 42
		ic.Parent = row
	else
		local ic = Instance.new("Frame")
		ic.Size = UDim2.fromOffset(60, 60)
		ic.Position = UDim2.fromOffset(11, 11)
		ic.BackgroundColor3 = u.Color
		ic.ZIndex = 42
		corner(ic, 30)
		stroke(ic, INK, 3)
		ic.Parent = row
		label(ic, { Text = u.Icon, Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15), ZIndex = 43 })
	end
	local title = label(row, { Text = u.Name, Size = UDim2.fromOffset(250, 30), Position = UDim2.fromOffset(84, 8), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 42 })
	local info = label(row, { Text = "", Size = UDim2.fromOffset(250, 24), Position = UDim2.fromOffset(84, 46), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(225, 215, 240), ZIndex = 42 })
	local b = button(row, "Buy", "", GREEN, UDim2.fromOffset(150, 60))
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.new(1, -11, 0, 11)
	b.ZIndex = 42;
	(b :: any).Title.ZIndex = 43
	-- painted frog coin beside the price (hidden once maxed)
	local priceCoin = Instance.new("ImageLabel")
	priceCoin.Name = "Coin"
	priceCoin.BackgroundTransparency = 1
	priceCoin.Image = ICONS.Coin
	priceCoin.ScaleType = Enum.ScaleType.Fit
	priceCoin.AnchorPoint = Vector2.new(0, 0.5)
	priceCoin.Size = UDim2.fromOffset(34, 34)
	priceCoin.Position = UDim2.new(0, 10, 0.5, 0)
	priceCoin.ZIndex = 43
	priceCoin.Visible = false
	priceCoin.Parent = b
	b.Activated:Connect(function()
		BuyUpgrade:FireServer(u.Id)
	end)
	upgRows[u.Id] = { row = row, title = title, info = info, btn = b, u = u }
end
local function refreshUpgrades()
	local coins = player:GetAttribute("Coins") or 0
	local affordable = false
	for id, r in upgRows do
		local lvl = player:GetAttribute("Upgrade" .. id) or 0
		r.title.Text = string.format("%s  Lv %d/%d", r.u.Name, lvl, r.u.Max)
		local btnTitle = (r.btn :: any).Title :: TextLabel
		if not GameConfig.UpgradeUnlocked(r.u, player:GetAttribute("Rebirths") or 0) then
			r.title.Text = r.u.Name
			r.info.Text = string.format("Unlocks at Rebirth %d", r.u.RequiredRebirths)
			btnTitle.Text = "R" .. r.u.RequiredRebirths
			btnTitle.Position = UDim2.fromOffset(8, 6)
			btnTitle.Size = UDim2.new(1, -16, 1, -12);
			(r.btn :: any).Coin.Visible = false
			r.btn.BackgroundColor3 = GREY
		elseif lvl >= r.u.Max then
			r.info.Text = fmtEffect(id, lvl) .. "  (MAX)"
			btnTitle.Text = "MAXED"
			btnTitle.Position = UDim2.fromOffset(8, 6)
			btnTitle.Size = UDim2.new(1, -16, 1, -12);
			(r.btn :: any).Coin.Visible = false
			r.btn.BackgroundColor3 = GREY
		else
			local cost = GameConfig.UpgradeCost(id, lvl)
			r.info.Text = fmtEffect(id, lvl) .. "  ->  " .. fmtEffect(id, lvl + 1)
			btnTitle.Text = abbreviate(cost)
			btnTitle.Position = UDim2.fromOffset(48, 6)
			btnTitle.Size = UDim2.new(1, -56, 1, -12);
			(r.btn :: any).Coin.Visible = true
			local can = coins >= cost
			r.btn.BackgroundColor3 = can and GREEN or GREY
			affordable = affordable or can
		end
	end
	-- only nag once the tutorial is done, so new players focus on eggs first
	upgradesDot.Visible = affordable and (player:GetAttribute("Tutorial") or 1) > 3
end
for _, u in GameConfig.Upgrades do
	player:GetAttributeChangedSignal("Upgrade" .. u.Id):Connect(refreshUpgrades)
end
player:GetAttributeChangedSignal("Coins"):Connect(refreshUpgrades)
player:GetAttributeChangedSignal("Tutorial"):Connect(refreshUpgrades)
player:GetAttributeChangedSignal("Rebirths"):Connect(refreshUpgrades)
refreshUpgrades()
upgradesBtn.Activated:Connect(function()
	refreshUpgrades()
	toggleModal(upgrades)
end)

---------------------------------------------------------------- GIFTS (playtime rewards, reset each visit)
do
	local gifts = modal("GiftsPanel", 600, 346, "Playtime Gifts", Color3.fromRGB(255, 150, 90))
	local giftTiles: { { [string]: any } } = {}
	for i, g in GameConfig.PlaytimeGifts do
		local c, r = (i - 1) % 4, math.floor((i - 1) / 4)
		local t = Instance.new("TextButton")
		t.Name = "Gift" .. i
		t.Text = ""
		t.AutoButtonColor = false
		t.Position = UDim2.fromOffset(20 + c * 141, 66 + r * 136)
		t.Size = UDim2.fromOffset(131, 126)
		t.BackgroundColor3 = g.Kind == "FreeEgg" and Color3.fromRGB(120, 70, 160) or (g.Kind == "Luck" and Color3.fromRGB(60, 110, 90) or Color3.fromRGB(70, 50, 95))
		t.ZIndex = 41
		corner(t, 14)
		local st = stroke(t, INK, 3)
		t.Parent = gifts
		if g.Kind == "Coins" then
			-- painted frog coin, matching the HUD coin counter
			local coinImg = Instance.new("ImageLabel")
			coinImg.BackgroundTransparency = 1
			coinImg.Image = ICONS.Coin
			coinImg.ScaleType = Enum.ScaleType.Fit
			coinImg.AnchorPoint = Vector2.new(0.5, 0)
			coinImg.Size = UDim2.fromOffset(40, 40)
			coinImg.Position = UDim2.new(0.5, 0, 0, 7)
			coinImg.ZIndex = 42
			coinImg.Parent = t
		else
			local icon = g.Kind == "Luck" and "LUCK" or "EGG"
			label(t, { Text = icon, Size = UDim2.new(1, -16, 0, 38), Position = UDim2.fromOffset(8, 8), TextColor3 = g.Kind == "Luck" and GREEN or PINK, ZIndex = 42 })
		end
		local reward = label(t, { Text = "", Size = UDim2.new(1, -12, 0, 28), Position = UDim2.fromOffset(6, 50), ZIndex = 42 })
		local status = label(t, { Text = "", Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 86), ZIndex = 42 })
		t.Activated:Connect(function()
			ClaimGift:FireServer(i)
		end)
		pressFx(t)
		giftTiles[i] = { tile = t, stroke = st, reward = reward, status = status, gift = g }
	end
	local function giftsClaimed(): { [number]: boolean }
		local set = {}
		for s in string.gmatch(player:GetAttribute("GiftsClaimed") or "", "[^,]+") do
			local n = tonumber(s)
			if n then
				set[n] = true
			end
		end
		return set
	end
	local function mmss(sec: number): string
		sec = math.max(0, math.ceil(sec))
		return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
	end
	local giftCaption = (giftsBtn :: any).Caption :: TextLabel
	local function refreshGifts()
		local start = player:GetAttribute("GiftStart")
		if not start then
			return
		end
		local elapsed = workspace:GetServerTimeNow() - start
		local claimed = giftsClaimed()
		local ready, nextIn = 0, math.huge
		local ips = player:GetAttribute("IncomePerSecond") or 0
		local floorCoins = GameConfig.GiftCoinFloor * GameConfig.Multiplier(player:GetAttribute("Rebirths") or 0)
		for i, t in giftTiles do
			local g = t.gift
			if g.Kind == "Coins" then
				t.reward.Text = abbreviate(math.floor(math.max(floorCoins, ips * g.Seconds))) .. " coins"
			elseif g.Kind == "Luck" then
				t.reward.Text = "x2 Luck " .. g.LuckMinutes .. "m"
			else
				t.reward.Text = "Free Rare Egg"
			end
			local left = g.Minutes * 60 - elapsed
			if claimed[i] then
				t.status.Text = "CLAIMED"
				t.status.TextColor3 = GREY
				t.tile.BackgroundTransparency = 0.5
				t.stroke.Color = INK
			elseif left <= 0 then
				ready += 1
				t.status.Text = "CLAIM!"
				t.status.TextColor3 = GREEN
				t.tile.BackgroundTransparency = 0
				t.stroke.Color = GOLD
			else
				nextIn = math.min(nextIn, left)
				t.status.Text = mmss(left)
				t.status.TextColor3 = WHITE
				t.tile.BackgroundTransparency = 0
				t.stroke.Color = INK
			end
		end
		giftsDot.Visible = ready > 0
		if ready > 0 then
			giftCaption.Text = "CLAIM!"
		elseif nextIn < math.huge then
			giftCaption.Text = "GIFT " .. mmss(nextIn)
		else
			giftCaption.Text = "GIFTS"
		end
	end
	task.spawn(function()
		local wasReady = false
		while gui.Parent do
			refreshGifts()
			-- little wiggle on the button when a new gift unlocks
			if giftsDot.Visible and not wasReady then
				bump(giftsBtn, 1.3)
				sfx("Coin", 1.3)
			end
			wasReady = giftsDot.Visible
			task.wait(1)
		end
	end)
	player:GetAttributeChangedSignal("GiftsClaimed"):Connect(refreshGifts)
	player:GetAttributeChangedSignal("GiftStart"):Connect(refreshGifts)
	giftsBtn.Activated:Connect(function()
		refreshGifts()
		toggleModal(gifts)
	end)
end

---------------------------------------------------------------- INDEX
local refreshIndexDot: () -> () -- assigned inside the scoped block below
do
	local index = modal("IndexPanel", 700, 560, "Frog Index", Color3.fromRGB(90, 200, 160))
	local indexTitle = (index :: any).Title :: TextLabel
	-- scrolls once there are more egg rows than fit (one row of 6 per egg)
	local indexGrid = Instance.new("ScrollingFrame")
	indexGrid.Position = UDim2.fromOffset(20, 112)
	indexGrid.Size = UDim2.new(1, -40, 1, -124)
	indexGrid.BackgroundTransparency = 1
	indexGrid.BorderSizePixel = 0
	indexGrid.ScrollBarThickness = 6
	indexGrid.ScrollingDirection = Enum.ScrollingDirection.Y
	indexGrid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	indexGrid.CanvasSize = UDim2.new()
	indexGrid.Parent = index
	local ig = Instance.new("UIGridLayout")
	ig.CellSize = UDim2.fromOffset(104, 150)
	ig.CellPadding = UDim2.fromOffset(7, 8)
	ig.SortOrder = Enum.SortOrder.LayoutOrder
	ig.Parent = indexGrid
	local indexDirty = true
	local seenIndexCount = -1
	local indexMut = 0 -- which mutation tab is showing (0 = normal frogs)
	local function indexSet(): { [number]: boolean }
		local t = {}
		for c in string.gmatch(player:GetAttribute("Index") or "", "[^,]+") do
			local n = tonumber(c)
			if n then
				t[n] = true
			end
		end
		return t
	end
	local function buildIndex()
		indexDirty = false
		for _, c in indexGrid:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local have = indexSet()
		local entries = GameConfig.IndexEntries()
		local found = 0
		-- one row per egg, one column per rarity tier; tiers an egg can't roll get an empty slot
		local present: { [number]: boolean } = {}
		for _, code in entries do
			local e, t = GameConfig.Decode(code)
			present[(e - 1) * 6 + t] = true
		end
		for slot = 1, #GameConfig.Eggs * 6 do
			if not present[slot] then
				local gap = Instance.new("Frame")
				gap.BackgroundTransparency = 1
				gap.LayoutOrder = slot
				gap.Parent = indexGrid
			end
		end
		for _, baseCode in entries do
			local e, t = GameConfig.Decode(baseCode)
			local code = GameConfig.Encode(e, t, indexMut)
			local owned = have[code] == true
			if owned then
				found += 1
			end
			local cell = Instance.new("Frame")
			cell.LayoutOrder = (e - 1) * 6 + t
			cell.BackgroundColor3 = owned and Color3.fromRGB(70, 55, 100) or Color3.fromRGB(40, 32, 55)
			corner(cell, 12)
			stroke(cell, owned and GameConfig.Rarities[t].Color or INK, 3)
			local v = Instance.new("ViewportFrame")
			v.Size = UDim2.new(1, -8, 0, 108)
			v.Position = UDim2.fromOffset(4, 4)
			v.BackgroundTransparency = 1
			v.Ambient = Color3.fromRGB(200, 200, 200)
			v.LightDirection = Vector3.new(-1, -1.4, 1)
			v.Parent = cell
			local cam = Instance.new("Camera")
			cam.FieldOfView = 40
			cam.Parent = v
			v.CurrentCamera = cam
			local m = owned and UnitVisuals.Build(code) or UnitVisuals.BuildSilhouette(code)
			local cf, size = m:GetBoundingBox()
			m.Parent = v
			cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(size.X * 0.3, size.Y * 0.2, -math.max(size.X, size.Y, size.Z) * 2.2), cf.Position)
			label(cell, {
				Text = owned and GameConfig.UnitName(code) or "???",
				Size = UDim2.new(1, -8, 0, 32),
				Position = UDim2.new(0, 4, 1, -36),
				TextColor3 = owned and GameConfig.Rarities[t].Color or GREY,
				TextWrapped = true,
			})
			if not owned and (player:GetAttribute("Rebirths") or 0) < GameConfig.Eggs[e].RequiredRebirths then
				label(cell, { Text = "R" .. GameConfig.Eggs[e].RequiredRebirths, Size = UDim2.fromOffset(40, 24), Position = UDim2.fromOffset(6, 6), TextColor3 = GREY })
			end
			cell.Parent = indexGrid
		end
		local mu = GameConfig.Mutations[indexMut]
		if mu then
			indexTitle.Text = string.format("%s Index  %d/%d   (x%d value)", mu.Name, found, #entries, mu.Mult)
		else
			indexTitle.Text = string.format("Frog Index  %d/%d   (+%d%% coins)", found, #entries, math.floor(found * GameConfig.IndexBonusPerEntry * 100 + 0.5))
		end
		zify(indexGrid, 42)
	end
	-- tabs: Normal / Shiny / Crystal / Glitch
	do
		local tabs = Instance.new("Frame")
		tabs.Name = "MutationTabs"
		tabs.BackgroundTransparency = 1
		tabs.Position = UDim2.fromOffset(20, 62)
		tabs.Size = UDim2.new(1, -40, 0, 42)
		tabs.Parent = index
		local tl = Instance.new("UIListLayout")
		tl.FillDirection = Enum.FillDirection.Horizontal
		tl.Padding = UDim.new(0, 8)
		tl.SortOrder = Enum.SortOrder.LayoutOrder
		tl.Parent = tabs
		local list = { { 0, "Normal", Color3.fromRGB(90, 200, 160) } }
		for i, mu in GameConfig.Mutations do
			table.insert(list, { i, mu.Name, mu.Color })
		end
		local tabStrokes: { [number]: UIStroke } = {}
		local function paint()
			for i, s in tabStrokes do
				s.Color = if i == indexMut then WHITE else INK
				s.Thickness = if i == indexMut then 4 else 3
			end
		end
		for order, t in list do
			local b = button(tabs, "Tab" .. t[2], t[2], t[3], UDim2.fromOffset(150, 42))
			b.LayoutOrder = order
			tabStrokes[t[1]] = b:FindFirstChildOfClass("UIStroke") :: UIStroke
			b.Activated:Connect(function()
				if indexMut ~= t[1] then
					indexMut = t[1]
					paint()
					buildIndex()
				end
			end)
		end
		paint()
	end

	function refreshIndexDot()
		local n = player:GetAttribute("IndexCount") or 0
		if seenIndexCount < 0 then
			seenIndexCount = n
		end
		indexDot.Visible = n > seenIndexCount
	end
	player:GetAttributeChangedSignal("Index"):Connect(function()
		indexDirty = true
		if openModal == index then
			buildIndex()
		end
	end)
	player:GetAttributeChangedSignal("IndexCount"):Connect(refreshIndexDot)
	indexBtn.Activated:Connect(function()
		if indexDirty then
			buildIndex()
		end
		seenIndexCount = player:GetAttribute("IndexCount") or 0
		refreshIndexDot()
		toggleModal(index)
	end)
end

---------------------------------------------------------------- SETTINGS
do
	local settings = modal("SettingsPanel", 440, 360, "Options", Color3.fromRGB(150, 160, 190))
	local settingRows: { [string]: TextButton } = {}
	for i, def in { { "Music", "Music" }, { "Sfx", "Sound effects" }, { "LowFx", "Low graphics" }, { "FastHatch", "Fast / Skip Hatch" } } do
		local key, text = def[1], def[2]
		label(settings, { Text = text, Size = UDim2.fromOffset(240, 44), Position = UDim2.fromOffset(24, 68 + (i - 1) * 68), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 41 })
		local t = button(settings, key, "ON", GREEN, UDim2.fromOffset(120, 50))
		t.Position = UDim2.fromOffset(296, 64 + (i - 1) * 68)
		t.ZIndex = 41;
		(t :: any).Title.ZIndex = 42
		settingRows[key] = t
		t.Activated:Connect(function()
			local cur = player:GetAttribute("Setting" .. key)
			if key == "LowFx" or key == "FastHatch" then
				cur = cur == true
			else
				cur = cur ~= false
			end
			SetSetting:FireServer(key, not cur)
		end)
	end
	local function refreshSettings()
		for key, b in settingRows do
			local v = player:GetAttribute("Setting" .. key)
			local on = if (key == "LowFx" or key == "FastHatch") then v == true else v ~= false;
			(b :: any).Title.Text = on and "ON" or "OFF"
			b.BackgroundColor3 = on and GREEN or GREY
		end
		applyAudioSettings()
	end
	for _, k in { "SettingMusic", "SettingSfx", "SettingLowFx", "SettingFastHatch" } do
		player:GetAttributeChangedSignal(k):Connect(refreshSettings)
	end
	refreshSettings()
	settingsBtn.Activated:Connect(function()
		toggleModal(settings)
	end)
end

---------------------------------------------------------------- WELCOME BACK + REBIRTH CONFIRM + LANDMARK + REBIRTH ROAD
local welcome = modal("WelcomePanel", 480, 310, "Welcome back!", GOLD)
local welcomeText = label(welcome, { Text = "", Size = UDim2.new(1, -40, 0, 128), Position = UDim2.fromOffset(20, 68), TextWrapped = true, ZIndex = 41 })
local welcomeBtn = button(welcome, "Collect", "COLLECT!", GREEN, UDim2.new(1, -40, 0, 60))
welcomeBtn.Position = UDim2.fromOffset(20, 224)
welcomeBtn.ZIndex = 41;
(welcomeBtn :: any).Title.ZIndex = 42
welcomeBtn.Activated:Connect(function()
	closeModal()
	sfx("Sell")
	burstInto(coinIcon, GOLD, 12)
end)

do
	(function()
		local landmarkModal = modal("LandmarkPanel", 520, 340, "Your pond grew!", GOLD)
		local landmarkBody = label(landmarkModal, { Text = "", Size = UDim2.new(1, -44, 0, 160), Position = UDim2.fromOffset(22, 68), TextWrapped = true, TextColor3 = Color3.fromRGB(255, 240, 190), ZIndex = 41 })
		local landmarkBtn = button(landmarkModal, "CloseLandmark", "AWESOME!", GREEN, UDim2.new(1, -44, 0, 60))
		landmarkBtn.Position = UDim2.fromOffset(22, 254)
		landmarkBtn.ZIndex = 41;
		(landmarkBtn :: any).Title.ZIndex = 42
		landmarkBtn.Activated:Connect(function()
			closeModal()
			sfx("Coin", 1.35)
		end)
		Extra.landmarkModal = landmarkModal
		Extra.landmarkBody = landmarkBody

		local roadModal = modal("RebirthRoadPanel", 620, 560, "Rebirth Road", GOLD)
		local roadNextBar = Instance.new("Frame")
		roadNextBar.Name = "NextLandmarkBar"
		roadNextBar.Position = UDim2.fromOffset(18, 62)
		roadNextBar.Size = UDim2.new(1, -36, 0, 38)
		roadNextBar.BackgroundColor3 = Color3.fromRGB(72, 54, 42)
		roadNextBar.ZIndex = 41
		corner(roadNextBar, 12)
		stroke(roadNextBar, GOLD, 2)
		roadNextBar.Parent = roadModal
		local roadNextLabel = label(roadNextBar, {
			Name = "Text",
			Text = "",
			Size = UDim2.new(1, -20, 1, -6),
			Position = UDim2.fromOffset(10, 3),
			TextColor3 = GOLD,
			ZIndex = 42,
		})
		local roadScroll = Instance.new("ScrollingFrame")
		roadScroll.Name = "RoadList"
		roadScroll.Position = UDim2.fromOffset(18, 108)
		roadScroll.Size = UDim2.new(1, -36, 1, -124)
		roadScroll.BackgroundTransparency = 1
		roadScroll.BorderSizePixel = 0
		roadScroll.ScrollBarThickness = 8
		roadScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
		roadScroll.CanvasSize = UDim2.new()
		roadScroll.ZIndex = 41
		roadScroll.Parent = roadModal
		local roadListLayout = Instance.new("UIListLayout")
		roadListLayout.Padding = UDim.new(0, 8)
		roadListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		roadListLayout.Parent = roadScroll
		Extra.roadModal = roadModal

		local landmarkByRebirth: { [number]: any } = {}
		for _, lm in GameConfig.Landmarks do
			landmarkByRebirth[lm.Rebirth] = lm
		end

		local builtForRebirths: number? = nil
		-- snap = jump the list to the NEXT row (only when opening); otherwise keep the player's scroll
		local function rebuildRebirthRoad(snap: boolean?)
			local current = player:GetAttribute("Rebirths") or 0
			if not snap and builtForRebirths == current then
				return -- nothing on the road changed; rebuilding every HUD tick fought the player's scrolling
			end
			builtForRebirths = current
			local keepScroll = roadScroll.CanvasPosition
			for _, ch in roadScroll:GetChildren() do
				if ch:IsA("GuiObject") then
					ch:Destroy()
				end
			end
			local nextLandmark: any = nil
			for _, lm in GameConfig.Landmarks do
				if lm.Rebirth > current and (not nextLandmark or lm.Rebirth < nextLandmark.Rebirth) then
					nextLandmark = lm
				end
			end
			if nextLandmark then
				roadNextLabel.Text = string.format("★ Next Landmark: %s at Rebirth %d", nextLandmark.Name, nextLandmark.Rebirth)
			else
				roadNextLabel.Text = "★ All Landmarks unlocked!"
			end

			local maxRb = math.max(30, current + 6)
			local yCursor = 0
			local nextRowY = 0
			local pad = 8
			for n = 1, maxRb do
				local entries = GameConfig.RoadEntries(n)
				local lm = landmarkByRebirth[n]
				local reached = n <= current
				local isNext = n == current + 1
				local rowH = lm and 88 or 48
				if isNext then
					nextRowY = yCursor
				end

				local row = Instance.new("Frame")
				row.Name = "R" .. n
				row.LayoutOrder = n
				row.Size = UDim2.new(1, -12, 0, rowH)
				row.ZIndex = 42
				corner(row, lm and 16 or 12)

				if lm then
					row.BackgroundColor3 = if isNext then Color3.fromRGB(115, 86, 44) elseif reached then Color3.fromRGB(56, 46, 56) else Color3.fromRGB(92, 68, 38)
					stroke(row, if reached then Color3.fromRGB(130, 110, 80) else GOLD, isNext and 3.5 or 3)
					label(row, {
						Text = (reached and "✓ " or "") .. "R" .. n,
						Size = UDim2.fromOffset(76, 36),
						Position = UDim2.fromOffset(10, 10),
						TextColor3 = if reached then GREY else GOLD,
						ZIndex = 43,
					})
					label(row, {
						Text = "★ " .. lm.Name,
						Size = UDim2.new(1, -184, 0, 34),
						Position = UDim2.fromOffset(92, 8),
						TextXAlignment = Enum.TextXAlignment.Left,
						TextColor3 = if reached then Color3.fromRGB(190, 175, 140) else GOLD,
						ZIndex = 43,
					})
					local extras = {}
					local lmTag = "Landmark: " .. lm.Name
					for _, e in entries do
						if e ~= lmTag then
							table.insert(extras, e)
						end
					end
					local detail = lm.Effect
					if #extras > 0 then
						detail ..= "  •  " .. table.concat(extras, " + ")
					end
					label(row, {
						Text = detail,
						Size = UDim2.new(1, -184, 0, 36),
						Position = UDim2.fromOffset(92, 44),
						TextXAlignment = Enum.TextXAlignment.Left,
						TextWrapped = true,
						TextColor3 = if reached then GREY else Color3.fromRGB(255, 240, 200),
						ZIndex = 43,
					})
				else
					row.BackgroundColor3 = if isNext then Color3.fromRGB(68, 96, 70) elseif reached then Color3.fromRGB(48, 38, 62) else Color3.fromRGB(62, 48, 82)
					stroke(row, if isNext then GREEN elseif reached then INK else Color3.fromRGB(90, 72, 115), isNext and 3 or 2)
					label(row, {
						Text = (reached and "✓ " or "") .. "R" .. n,
						Size = UDim2.fromOffset(76, 32),
						Position = UDim2.fromOffset(10, 8),
						TextColor3 = if isNext then GREEN elseif reached then GREY else WHITE,
						ZIndex = 43,
					})
					local text = #entries > 0 and table.concat(entries, " + ") or "—"
					label(row, {
						Text = text,
						Size = UDim2.new(1, -184, 1, -10),
						Position = UDim2.fromOffset(92, 5),
						TextXAlignment = Enum.TextXAlignment.Left,
						TextWrapped = true,
						TextColor3 = if reached or #entries == 0 then GREY elseif isNext then WHITE else Color3.fromRGB(235, 230, 245),
						ZIndex = 43,
					})
				end

				if isNext then
					local badge = Instance.new("Frame")
					badge.Name = "NextBadge"
					badge.AnchorPoint = Vector2.new(1, 0.5)
					badge.Position = UDim2.new(1, -10, 0.5, 0)
					badge.Size = UDim2.fromOffset(74, 30)
					badge.BackgroundColor3 = GREEN
					badge.ZIndex = 43
					corner(badge, 10)
					stroke(badge, INK, 2)
					badge.Parent = row
					label(badge, { Text = "NEXT", Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 3), ZIndex = 44 })
				elseif reached then
					label(row, {
						Text = "✓",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -14, 0.5, 0),
						Size = UDim2.fromOffset(32, 32),
						TextColor3 = Color3.fromRGB(120, 195, 130),
						ZIndex = 43,
					})
				end

				row.Parent = roadScroll
				yCursor += rowH + pad
			end
			roadScroll.CanvasSize = UDim2.fromOffset(0, math.max(0, yCursor))
			roadScroll.CanvasPosition = if snap then Vector2.new(0, math.max(0, nextRowY - 8)) else keepScroll
			-- one text size per role, so short entries don't balloon next to long ones
			for _, d in roadScroll:GetDescendants() do
				if d:IsA("TextLabel") and d.TextScaled and not d:FindFirstChildOfClass("UITextSizeConstraint") then
					local c = Instance.new("UITextSizeConstraint")
					c.MaxTextSize = if d.Text == "NEXT" then 18 elseif d.TextColor3 == Color3.fromRGB(255, 215, 90) or d.Text:match("^R%d") then 26 else 22
					c.Parent = d
				end
			end
		end
		Extra.rebuildRebirthRoad = rebuildRebirthRoad

		local function openRebirthRoad()
			rebuildRebirthRoad(true)
			showModal(roadModal)
		end
		Extra.openRebirthRoad = openRebirthRoad

		Extra.roadBtn.Activated:Connect(function()
			sfx("Coin", 1.25)
			if openModal == roadModal then
				closeModal()
			else
				openRebirthRoad()
			end
		end)
	end)()
end

local confirm = modal("RebirthConfirm", 500, 320, "Rebirth?", Color3.fromRGB(130, 220, 120))
local confirmText = label(confirm, { Text = "", Size = UDim2.new(1, -40, 0, 140), Position = UDim2.fromOffset(20, 66), TextWrapped = true, ZIndex = 41 })
local confirmYes = button(confirm, "Yes", "REBIRTH!", GREEN, UDim2.new(0.5, -26, 0, 64))
confirmYes.Position = UDim2.fromOffset(20, 230)
confirmYes.ZIndex = 41;
(confirmYes :: any).Title.ZIndex = 42
local confirmNo = button(confirm, "No", "Not yet", GREY, UDim2.new(0.5, -26, 0, 64))
confirmNo.Position = UDim2.new(0.5, 6, 0, 230)
confirmNo.ZIndex = 41;
(confirmNo :: any).Title.ZIndex = 42
confirmNo.Activated:Connect(closeModal)
confirmYes.Activated:Connect(function()
	closeModal()
	RequestRebirth:FireServer()
end)

---------------------------------------------------------------- face the frogs after the server drops us on our plot
local function faceForward()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = workspace.CurrentCamera
	if hrp and cam then
		local look = hrp.CFrame.LookVector
		cam.CFrame = CFrame.lookAt(hrp.Position - look * 16 + Vector3.new(0, 8, 0), hrp.Position + look * 8)
	end
end
local function onSpawned()
	if not player:GetAttribute("Ready") then
		player:GetAttributeChangedSignal("Ready"):Wait()
	end
	task.wait(0.4) -- server PivotTo happens on a deferred step
	faceForward()
end
player.CharacterAdded:Connect(function()
	task.spawn(onSpawned)
end)
if player.Character then
	task.spawn(onSpawned)
end

---------------------------------------------------------------- state binding
local targetCoins = player:GetAttribute("Coins") or 0
local shownCoins = targetCoins
local function areaOpen(id: string?): boolean
	if not id then
		return true
	end
	for a in string.gmatch(player:GetAttribute("Areas") or "", "[^,]+") do
		if a == id then
			return true
		end
	end
	return false
end
local function unlocked(i: number): boolean
	local e = GameConfig.Eggs[i]
	return (player:GetAttribute("Rebirths") or 0) >= e.RequiredRebirths and areaOpen(e.Area)
end
local lastHubEgg = 1

refresh = function()
	if forceOdds then
		forceOdds = false
		oddsHeld = true
		showDetail = false
		oddsPanel.Visible = true
	end
	local coins = player:GetAttribute("Coins") or 0
	targetCoins = coins
	local carried = player:GetAttribute("Carried") or 0
	local rebirths = player:GetAttribute("Rebirths") or 0
	local rcost = player:GetAttribute("RebirthCost") or GameConfig.RebirthBaseCost
	pearlsLabel.Text = abbreviate(carried)

	-- stat line: income + multiplier + luck timer
	-- income is the coin value your frogs make per second once their pearls are sold, so say so
	local parts = {}
	local ips = player:GetAttribute("IncomePerSecond") or 0
	table.insert(parts, '<font color="#FFCD3C">+' .. abbreviate(ips) .. " coins/s</font>")
	local mult = player:GetAttribute("Multiplier") or 1
	table.insert(parts, '<font color="#78E68C">x' .. (if mult < 10 then string.format("%g", math.floor(mult * 10 + 0.5) / 10) else abbreviate(math.floor(mult + 0.5))) .. " boost</font>")
	local superUntil = player:GetAttribute("SuperLuckUntil") or 0
	local superLeft = math.floor(superUntil - workspace:GetServerTimeNow())
	local luckUntil = player:GetAttribute("LuckBoostUntil") or 0
	local luckLeft = math.floor(luckUntil - workspace:GetServerTimeNow())
	if superLeft > 0 then
		table.insert(parts, string.format("SUPER LUCK x4 %d:%02d", superLeft // 60, superLeft % 60))
	elseif luckLeft > 0 then
		table.insert(parts, string.format("LUCK x2 %d:%02d", luckLeft // 60, luckLeft % 60))
	end
	statLine.Text = table.concat(parts, "   |   ")

	-- Progressive HUD disclosure across Tutorial (cuts second-0 mobile cognitive overload)
	local tut = player:GetAttribute("Tutorial") or 1
	local doneTut = tut > #GameConfig.Tutorial or rebirths > 0
	shopBtn.Visible = doneTut or tut >= 2
	upgradesBtn.Visible = doneTut or tut >= 2
	giftsBtn.Visible = doneTut or tut >= 3
	dailyBtn.Visible = doneTut or tut >= 3
	codesBtn.Visible = doneTut or tut >= 3
	frogsBtn.Visible = doneTut or tut >= 4
	indexBtn.Visible = doneTut or tut >= 4
	settingsBtn.Visible = doneTut or tut >= 4
	tpBar.Visible = doneTut or tut >= 3
	Extra.rebuildFastTravel()
	if Extra.roadModal and openModal == Extra.roadModal then
		Extra.rebuildRebirthRoad()
	end

	-- World Event live banner
	local evName = workspace:GetAttribute("WorldEventName") or ""
	local evUntil = workspace:GetAttribute("WorldEventUntil") or 0
	local evLeft = math.floor(evUntil - workspace:GetServerTimeNow())
	if evName ~= "" and evLeft > 0 then
		eventBanner.Visible = true
		local evDef = GameConfig.WorldEventById(workspace:GetAttribute("WorldEventId"))
		eventStroke.Color = evDef and evDef.Color or GOLD
		eventLabel.TextColor3 = evDef and evDef.Color or GOLD
		eventLabel.Text = string.format("%s  (%d:%02d) — %s", string.upper(evName), evLeft // 60, evLeft % 60, workspace:GetAttribute("WorldEventDesc") or "")
	else
		eventBanner.Visible = false
	end

	-- Multi-hatch & Auto-Hatch QoL row
	local maxH = player:GetAttribute("MaxHatch") or 1
	if hatchBatch > maxH then
		hatchBatch = 1
	end
	qolRow.Visible = doneTut or rebirths >= 1
	(batchBtn :: any).Title.Text = hatchBatch .. "x HATCH"
	batchBtn.BackgroundColor3 = maxH > 1 and (hatchBatch > 1 and GOLD or BLUE) or GREY
	local autoOk = player:GetAttribute("AutoHatchUnlocked") == true
	if not autoOk then
		autoHatchOn = false
	end
	(autoBtn :: any).Title.Text = if not autoOk then "AUTO (R3)" elseif autoHatchOn then "AUTO: ON" else "AUTO: OFF"
	autoBtn.BackgroundColor3 = if not autoOk then GREY elseif autoHatchOn then GREEN else Color3.fromRGB(120, 115, 140)

	-- quest card
	local step = player:GetAttribute("Tutorial") or 1
	local def = GameConfig.Tutorial[step]
	if def then
		quest.Visible = true
		questTag.BackgroundColor3 = GREEN
		questStroke.Color = GREEN
		questTagText.Text = string.format("QUEST %d/%d", step, #GameConfig.Tutorial)
		questText.Text = def.Text
		questBar.Visible = false
	elseif player:GetAttribute("QuestText") then
		-- endless quest chain after the tutorial
		quest.Visible = true
		questTag.BackgroundColor3 = GOLD
		questStroke.Color = GOLD
		questTagText.Text = "QUEST #" .. (player:GetAttribute("QuestNum") or 1)
		local qp, qt = player:GetAttribute("QuestProgress") or 0, math.max(1, player:GetAttribute("QuestTarget") or 1)
		questText.Text = string.format("%s   %s/%s", player:GetAttribute("QuestText"), abbreviate(qp), abbreviate(qt))
		questBar.Visible = true
		questFill.Size = UDim2.fromScale(math.clamp(qp / qt, 0, 1), 1)
	elseif carried > 0 then
		quest.Visible = true
		questTag.BackgroundColor3 = PEARL
		questStroke.Color = PEARL
		questTagText.Text = "TIP"
		questText.Text = "Walk into the SELL ring to cash in!"
		questBar.Visible = false
	else
		quest.Visible = false
	end

	-- egg tabs: hub eggs normally, the area's own egg(s) while standing in a pond area
	local here = player:GetAttribute("Area") or ""
	local function inView(i: number): boolean
		return (GameConfig.Eggs[i].Area or "") == here
	end
	if not inView(selectedEgg) then
		if here == "" then
			selectedEgg = lastHubEgg
		else
			for i in GameConfig.Eggs do
				if inView(i) then
					selectedEgg = i
					break
				end
			end
		end
	end
	if here == "" then
		if not unlocked(selectedEgg) and selectedEgg ~= 1 then
			selectedEgg = 1
		end
		lastHubEgg = selectedEgg
	end
	for i, t in tabs do
		local open = unlocked(i)
		t.button.Visible = inView(i)
		t.lock.Visible = not open
		if not open then
			local need = GameConfig.Eggs[i].RequiredRebirths
			t.lock.Text = if (player:GetAttribute("Rebirths") or 0) < need then "🔒 REB " .. need else "🔒 GATE"
		end
		if t.egg:IsA("ImageLabel") then
			local eggImg = t.egg :: ImageLabel
			eggImg.ImageTransparency = open and 0 or 0.1
			eggImg.ImageColor3 = open and WHITE or Color3.fromRGB(95, 85, 115)
		else
			t.egg.BackgroundTransparency = open and 0 or 0.65
		end
		t.sel.Color = i == selectedEgg and GOLD or INK
		t.sel.Thickness = i == selectedEgg and 4 or 3
		t.button.BackgroundColor3 = i == selectedEgg and Color3.fromRGB(90, 70, 120) or DARK
		t.dot.Visible = open and not seenUnlock[i]
	end

	-- buy button
	local egg = GameConfig.Eggs[selectedEgg]
	local price = player:GetAttribute("EggPrice" .. selectedEgg) or egg.BasePrice
	local nextCode = postedCode(selectedEgg)
	if nextCode > 0 then
		eggTitle.Text = string.upper(GameConfig.UnitName(nextCode))
		;(oddsBtn :: any).Title.Text = "RULE"
	else
		eggTitle.Text = "BUY " .. string.upper(egg.Name)
		;(oddsBtn :: any).Title.Text = "ODDS"
	end
	if not unlocked(selectedEgg) then
		local area = GameConfig.AreaById(egg.Area)
		setEggPrice(if (player:GetAttribute("Rebirths") or 0) < egg.RequiredRebirths then "REBIRTH " .. egg.RequiredRebirths .. " TO UNLOCK" else "OPEN " .. string.upper(area and area.Name or "AREA") .. " GATE", false)
		eggBtn.BackgroundColor3 = GREY
	else
		setEggPrice(abbreviate(price), true)
		eggBtn.BackgroundColor3 = coins >= price and EGG_BUTTON_COLORS[selectedEgg] or Color3.fromRGB(170, 140, 155)
	end
	local free = player:GetAttribute("FreeRareEggs") or 0
	freeBtn.Visible = free > 0;
	(freeBtn :: any).Title.Text = free > 1 and ("FREE RARE EGG x" .. free) or "FREE RARE EGG!"

	-- rebirth
	local pct = math.clamp(coins / rcost, 0, 1)
	rebirthFill.Size = UDim2.fromScale(pct, 1)
	rebirthReady = pct >= 1 -- signalled by a pulsing gold border (see Heartbeat), not a red dot
	-- once affordable, say so plainly instead of showing an over-full "1.69B / 1.20B"
	rebirthText.Text = if rebirthReady then "READY! TAP TO REBIRTH" else abbreviate(coins) .. " / " .. abbreviate(rcost)
	rebirthTitle.Text = string.format("REBIRTH  x%.1f", GameConfig.Multiplier(rebirths + 1))
	rebirthBtn.BackgroundColor3 = rebirthReady and Color3.fromRGB(130, 220, 120) or Color3.fromRGB(140, 160, 140)
	if not rebirthReady then
		rebirthStroke.Color = INK
		rebirthStroke.Thickness = 3
	end
	if oddsPanel.Visible then
		refreshOdds()
	end
end
local watchAttrs = { "Areas", "Area", "Coins", "Carried", "RebirthCost", "Rebirths", "FreeRareEggs", "LuckMultiplier", "LuckBoostUntil", "SuperLuckUntil", "MaxHatch", "AutoHatchUnlocked", "IncomePerSecond", "Multiplier", "Tutorial", "QuestText", "QuestProgress", "QuestNum" }
for i in GameConfig.Eggs do
	table.insert(watchAttrs, "EggPrice" .. i)
end
for _, attr in watchAttrs do
	player:GetAttributeChangedSignal(attr):Connect(refresh)
end
workspace:GetAttributeChangedSignal("WorldEventId"):Connect(refresh)
refresh()
refreshIndexDot()

-- per-frame: coin tick-up, rays spin, viewport spin, free-egg shimmer, timers + auto-hatch
local lastSecond = 0
RunService.Heartbeat:Connect(function(dt)
	if shownCoins ~= targetCoins then
		local diff = targetCoins - shownCoins
		if math.abs(diff) < 1 then
			shownCoins = targetCoins
		else
			shownCoins += diff * math.min(1, dt * 9)
		end
		coinsLabel.Text = abbreviate(shownCoins)
	end
	local t = os.clock()
	if raysOn then
		for i, r in rays do
			r.Rotation = (i * 15 + t * 25) % 180
		end
	end
	if freeBtn.Visible then
		freeGrad.Offset = Vector2.new(math.sin(t * 2) * 0.5, 0)
	end
	if rebirthReady then
		local w = math.sin(t * 4) * 0.5 + 0.5
		rebirthStroke.Color = INK:Lerp(GOLD, 0.55 + 0.45 * w)
		rebirthStroke.Thickness = 3 + 2 * w
	end
	if Extra.mergeChainUntil > 0 then
		local left = math.ceil(Extra.mergeChainUntil - workspace:GetServerTimeNow())
		if left > 0 then
			Extra.mergeChip.Visible = true
			Extra.mergeChipLabel.Text = string.format("MERGE CHAIN x%d  +%d%%  (%ds)", Extra.mergeChainSteps, Extra.mergeChainPct, left)
		else
			Extra.mergeChainUntil = 0
			Extra.mergeChip.Visible = false
		end
	end
	if t - lastSecond > 1 then
		lastSecond = t
		local nowS = workspace:GetServerTimeNow()
		if (player:GetAttribute("LuckBoostUntil") or 0) > nowS - 2
			or (player:GetAttribute("SuperLuckUntil") or 0) > nowS - 2
			or (workspace:GetAttribute("WorldEventUntil") or 0) > nowS - 2 then
			refresh()
		end
		if autoHatchOn and not hatching and openModal == nil and unlocked(selectedEgg) then
			local price = player:GetAttribute("EggPrice" .. selectedEgg) or GameConfig.Eggs[selectedEgg].BasePrice
			if (player:GetAttribute("Coins") or 0) >= price then
				BuyEgg:FireServer(selectedEgg, hatchBatch)
			end
		end
	end
end)
coinsLabel.Text = abbreviate(shownCoins)

eggBtn.Activated:Connect(function()
	if hatching then
		return
	end
	if not unlocked(selectedEgg) then
		local egg = GameConfig.Eggs[selectedEgg]
		if (player:GetAttribute("Rebirths") or 0) < egg.RequiredRebirths then
			showToast(string.format("Rebirth %d time%s to unlock the %s!", egg.RequiredRebirths, egg.RequiredRebirths == 1 and "" or "s", egg.Name), RED)
		else
			local area = GameConfig.AreaById(egg.Area)
			showToast(string.format("Open the %s gate to unlock the %s!", area and area.Name or "area", egg.Name), RED)
		end
		return
	end
	BuyEgg:FireServer(selectedEgg, hatchBatch)
end)
freeBtn.Activated:Connect(function()
	if not hatching then
		UseFreeEgg:FireServer()
	end
end)
rebirthBtn.Activated:Connect(function()
	local coins = player:GetAttribute("Coins") or 0
	local rcost = player:GetAttribute("RebirthCost") or GameConfig.RebirthBaseCost
	if coins < rcost then
		Extra.openRebirthRoad()
		showToast("Need " .. abbreviate(rcost) .. " coins to rebirth - keep hatching!", RED)
		return
	end
	local rebirths = player:GetAttribute("Rebirths") or 0
	local nextRb = rebirths + 1
	local unlockText = ""
	local roadEntries = GameConfig.RoadEntries(nextRb)
	if #roadEntries > 0 then
		unlockText = "\nUnlocks: " .. table.concat(roadEntries, " + ") .. "!"
	else
		for _, e in GameConfig.Eggs do
			if e.RequiredRebirths == nextRb and not e.Area then
				unlockText ..= "\nUnlocks the " .. e.Name .. "!"
			end
		end
		for _, a in GameConfig.Areas do
			if a.RequiredRebirths == nextRb then
				unlockText ..= "\nLets you open " .. a.Name .. "!"
			end
		end
	end
	confirmText.Text = string.format("Reset coins & plot frogs\n(Sanctuary trophies + Index stay!)\nEarn x%g coins FOREVER%s", GameConfig.Multiplier(nextRb), unlockText)
	showModal(confirm)
end)

-- Serialized HatchResult queue (prevents concurrent hatch race from 3D prompts)
local hatchQueue: { { code: number, merges: any, info: any } } = {}
local function drainHatchQueue()
	if hatching then
		return
	end
	while #hatchQueue > 0 do
		local nextItem = table.remove(hatchQueue, 1)
		if nextItem then
			playHatch(nextItem.code, nextItem.merges, nextItem.info)
		end
	end
end
HatchResult.OnClientEvent:Connect(function(code, merges, info)
	table.insert(hatchQueue, { code = code, merges = merges or {}, info = info or {} })
	task.spawn(drainHatchQueue)
end)

-- queued popups: welcome-back first, then the daily reward
local welcomeShown = false
-- pickups arrive up to 5x/sec (auto-collect): batch them into one popup + one sound per 0.6s
local collectAcc = 0
local collectPending = false
Notify.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind == "collect" then
		local amount = type(payload) == "table" and payload.amount or payload
		collectAcc += tonumber(amount) or 0
		bump(pearlIcon, 1.25)
		if not collectPending then
			collectPending = true
			-- pitch climbs while pickups keep coming, then resets after a pause
			local now = os.clock()
			Extra.collectCombo = if now - (Extra.lastCollect or 0) <= 1.5 then (Extra.collectCombo or 0) + 1 else 0
			Extra.lastCollect = now
			sfx("Coin", math.min(0.95 + Extra.collectCombo * 0.07, 1.6))
			task.delay(0.6, function()
				collectPending = false
				if collectAcc >= 1 then
					floatText("+" .. abbreviate(collectAcc), PEARL, 0.6)
				end
				collectAcc = 0
			end)
		end
	elseif kind == "sell" then
		-- a bigger sale than usual rings higher
		local curLog = math.log10(math.max(1, tonumber(payload) or 1))
		local prev = Extra.sellLog or curLog
		sfx("Sell", math.clamp(1.05 + (curLog - prev) * 0.2, 0.9, 1.4))
		Extra.sellLog = prev * 0.7 + curLog * 0.3
		floatText("+" .. abbreviate(payload) .. " coins", GOLD)
		burstInto(coinIcon, GOLD, math.clamp(math.floor(math.log10(math.max(payload, 1)) * 3), 4, 12))
	elseif kind == "quest" then
		stinger("Reward", 1.4)
		confetti(70)
		bump(quest, 1.15)
		burstInto(coinIcon, GOLD, 10)
		showToast(string.format("QUEST COMPLETE!  +%s coins%s", abbreviate(payload.coins or 0), payload.egg and "  + FREE RARE EGG" or ""), GOLD, 2.8)
	elseif kind == "upgrade" then
		local u = GameConfig.UpgradeById(payload.id)
		sfx("MergePop", 1.1)
		local r = upgRows[payload.id]
		if r then
			bump(r.row, 1.06)
		end
		if u then
			showToast(string.format("%s  Lv %d!", u.Name, payload.level), u.Color, 1.6)
		end
	elseif kind == "gift" then
		stinger("Reward", 1.4)
		confetti(50)
		if payload.kind == "Coins" then
			floatText("+" .. abbreviate(payload.coins or 0) .. " coins", GOLD)
			burstInto(coinIcon, GOLD, 10)
		elseif payload.kind == "Luck" then
			showToast(string.format("x2 LUCK for %d minutes!", payload.minutes or 0), GREEN, 2.6)
		else
			showToast("FREE RARE EGG! Tap the egg button to hatch", PINK, 3)
		end
	elseif kind == "rebirth" then
		local p = type(payload) == "table" and payload or {}
		stinger("Rebirth", 3.0)
		confetti(120)
		showToast(string.format("REBIRTH!  Coins x%g forever", p.multiplier or 1), Color3.fromRGB(150, 255, 150), 3)
		if p.unlocked then
			task.delay(1.8, function()
				showToast(string.upper(p.unlocked) .. " UNLOCKED!", GOLD, 3)
			end)
		end
	elseif kind == "announce" then
		local p = payload
		local _, tier = GameConfig.Decode(p.code)
		local text = string.format("%s %s a %s! (%s)", p.name, p.merged and "merged" or "hatched", GameConfig.UnitName(p.code), oneIn(p.odds or 1))
		table.insert(bannerQueue, text)
		pumpBanner()
		chatSystem(escapeRich(text), tier >= 6 and "FF468C" or "FFC828")
	elseif kind == "daily" then
		stinger("Reward", 1.4)
		confetti(50)
		burstInto(coinIcon, GOLD, 10)
		showToast(string.format("Day %d reward: +%s coins%s", payload.day, abbreviate(payload.coins), payload.freeRare > 0 and " + FREE RARE EGG" or ""), GOLD, 2.8)
		task.delay(0.6, function()
			if openModal == daily then
				closeModal()
			end
		end)
	elseif kind == "welcome" then
		welcomeShown = true
		local body = string.format("Your frogs kept working while you were away (%s).\nThey earned %s coins!", duration(payload.seconds), abbreviate(payload.coins))
		if payload.capped == true then
			body ..= "\nOffline earnings are capped at 25% of your next Rebirth. Catch Runaway Pearls to earn more while you play!"
		end
		welcomeText.Text = body
		showModal(welcome)
	elseif kind == "landmark" then
		stinger("Rebirth", 2.4)
		confetti(90)
		local lines = {}
		if type(payload) == "table" then
			for _, lm in payload do
				if type(lm) == "table" then
					table.insert(lines, string.format("★ %s\n%s", tostring(lm.name or "Landmark"), tostring(lm.effect or "")))
				end
			end
		end
		Extra.landmarkBody.Text = #lines > 0 and table.concat(lines, "\n\n") or "A new Landmark appeared on your Plot!"
		-- never replace another open panel (welcome back on join); show it once that one closes
		task.spawn(function()
			while openModal and openModal ~= Extra.landmarkModal do
				modalClosed.Event:Wait()
				task.wait(0.3)
			end
			showModal(Extra.landmarkModal)
		end)
	elseif kind == "mergeChain" then
		local p = type(payload) == "table" and payload or {}
		local steps = tonumber(p.steps) or 1
		local bonus = tonumber(p.bonus) or 0
		local pct = math.floor(bonus * 100 + 0.5)
		local untilTime = tonumber(p.untilTime) or 0
		sfx("MergePop", 1.15)
		floatText(string.format("MERGE CHAIN x%d  +%d%% Pearls", steps, pct), Color3.fromRGB(255, 190, 230), 0.42)
		Extra.mergeChainSteps = steps
		Extra.mergeChainPct = pct
		Extra.mergeChainUntil = untilTime
		if untilTime > workspace:GetServerTimeNow() then
			local left = math.ceil(untilTime - workspace:GetServerTimeNow())
			Extra.mergeChipLabel.Text = string.format("MERGE CHAIN x%d  +%d%%  (%ds)", steps, pct, left)
			Extra.mergeChip.Visible = true
			bump(Extra.mergeChip, 1.12)
		end
	elseif kind == "runawayCatch" then
		local p = type(payload) == "table" and payload or {}
		local amount = tonumber(p.amount) or 0
		local golden = p.golden == true
		local shower = tonumber(p.shower) or 0
		sfx("Coin", golden and 1.45 or 1.2)
		local txt = "+" .. abbreviate(amount) .. " Pearls!"
		if shower > 0 then
			txt ..= " + shower!"
		end
		floatText(txt, golden and GOLD or PEARL, 0.48, golden)
	elseif kind == "runawaySpawn" then
		if Extra.runawaySpawnToasts < 3 then
			Extra.runawaySpawnToasts += 1
			local p = type(payload) == "table" and payload or {}
			if p.golden == true then
				showToast("A GOLDEN Runaway Pearl!", GOLD, 2.5)
			else
				showToast("A Runaway Pearl! Run into it before it pops!", PEARL, 2.5)
			end
		end
	elseif kind == "worldEvent" then
		stinger("Rebirth", 2.6)
		confetti(55)
		showToast("WORLD EVENT: " .. string.upper(payload.name or "POND EVENT") .. "! " .. (payload.desc or ""), GOLD, 4)
		refresh()
	elseif kind == "error" then
		sfx("Coin", 0.5)
		showToast(tostring(payload), Color3.fromRGB(255, 130, 130))
	elseif kind == "info" then
		showToast(tostring(payload), WHITE)
	end
	-- "runawayPop" and "statueBurst" are handled by WorldFX.client.luau
end)

-- auto-open the daily reward after joining (waits until Tutorial step 3+ so it never interrupts first pearls/sell)
task.spawn(function()
	if not player:GetAttribute("Ready") then
		player:GetAttributeChangedSignal("Ready"):Wait()
	end
	while (player:GetAttribute("Tutorial") or 1) < 3 and (player:GetAttribute("Rebirths") or 0) == 0 do
		player:GetAttributeChangedSignal("Tutorial"):Wait()
	end
	task.wait(1.5)
	if welcomeShown and openModal == welcome then
		modalClosed.Event:Wait()
		task.wait(0.4)
	end
	if player:GetAttribute("DailyClaimable") == true and not hatching and openModal == nil then
		refreshDaily()
		showModal(daily)
	end
end)
