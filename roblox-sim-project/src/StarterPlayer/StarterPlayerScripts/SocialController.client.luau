-- Mochi Frogs social layer: buddy frogs that follow every player, "Make Buddy" prompts on your own
-- plot, and player-to-player trading UI. Server (TradeService / GameService.SetBuddy) is authoritative.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local UnitVisuals = require(Shared:WaitForChild("UnitVisuals"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local TradeAction = Remotes:WaitForChild("TradeAction") :: RemoteEvent
local TradeUpdate = Remotes:WaitForChild("TradeUpdate") :: RemoteEvent
local SetBuddy = Remotes:WaitForChild("SetBuddy") :: RemoteEvent

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local gui = playerGui:WaitForChild("MochiHud") :: ScreenGui
local bridge = gui:WaitForChild("ModalBridge") :: BindableFunction

local FONT = Enum.Font.FredokaOne
local GOLD = Color3.fromRGB(255, 205, 60)
local GREEN = Color3.fromRGB(90, 220, 110)
local RED = Color3.fromRGB(255, 80, 80)
local BLUE = Color3.fromRGB(90, 170, 255)
local DARK = Color3.fromRGB(45, 30, 60)
local PANEL = Color3.fromRGB(62, 46, 86)
local INK = Color3.fromRGB(40, 25, 50)
local GREY = Color3.fromRGB(150, 145, 160)
local WHITE = Color3.new(1, 1, 1)

---------------------------------------------------------------- helpers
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
local function setText(b: GuiButton, text: string)
	((b :: any).Title :: TextLabel).Text = text
end

---------------------------------------------------------------- sound (Audio API, respects the SFX setting)
local output = SoundService:FindFirstChildOfClass("AudioDeviceOutput") or Instance.new("AudioDeviceOutput")
output.Parent = SoundService
local function sfx(id: string, speed: number?)
	if player:GetAttribute("SettingSfx") == false then
		return
	end
	local ap = Instance.new("AudioPlayer")
	ap.Asset = id
	ap.PlaybackSpeed = speed or 1
	ap.Volume = 0.6
	local w = Instance.new("Wire")
	w.SourceInstance = ap
	w.TargetInstance = output
	w.Parent = ap
	ap.Parent = SoundService
	ap:Play()
	task.delay(3, function()
		ap:Destroy()
	end)
end

---------------------------------------------------------------- small toast (top-centre)
local toast = label(gui, {
	Name = "SocialToast",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 200),
	Size = UDim2.fromOffset(560, 40),
	Text = "",
	Visible = false,
	ZIndex = 60,
})
local toastToken = 0
local function showToast(text: string, color: Color3?)
	toastToken += 1
	local my = toastToken
	toast.Text = text
	toast.TextColor3 = color or WHITE
	toast.Visible = true
	bump(toast, 1.2)
	task.delay(2.6, function()
		if toastToken == my then
			toast.Visible = false
		end
	end)
end

---------------------------------------------------------------- frog thumbnails (ViewportFrame cells)
local function frogCell(code: number, size: Vector2): Frame
	local _, tier = GameConfig.Decode(code)
	local rarity = GameConfig.Rarities[tier] or GameConfig.Rarities[1]
	local cell = Instance.new("Frame")
	cell.Size = UDim2.fromOffset(size.X, size.Y)
	cell.BackgroundColor3 = Color3.fromRGB(80, 62, 110)
	corner(cell, 12)
	stroke(cell, rarity.Color, 3)
	local v = Instance.new("ViewportFrame")
	v.Size = UDim2.new(1, -6, 1, -20)
	v.Position = UDim2.fromOffset(3, 2)
	v.BackgroundTransparency = 1
	v.Ambient = Color3.fromRGB(200, 200, 200)
	v.LightDirection = Vector3.new(-1, -1.4, 1)
	v.Parent = cell
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.Parent = v
	v.CurrentCamera = cam
	local m = UnitVisuals.Build(code)
	for _, d in m:GetDescendants() do
		if d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Light") then
			d:Destroy()
		end
	end
	local cf, sz = m:GetBoundingBox()
	m.Parent = v
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(sz.X * 0.3, sz.Y * 0.2, -math.max(sz.X, sz.Y, sz.Z) * 2.1), cf.Position)
	label(cell, {
		Name = "Rarity",
		Text = rarity.Name,
		Size = UDim2.new(1, -6, 0, 16),
		Position = UDim2.new(0, 3, 1, -18),
		TextColor3 = rarity.Color,
	})
	local mu = GameConfig.Mutation(code)
	if mu then -- mutation badge (top-right) + outline
		(cell:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = mu.Color
		label(cell, {
			Name = "Mutation",
			Text = string.sub(mu.Name, 1, 1),
			AnchorPoint = Vector2.new(1, 0),
			Size = UDim2.fromOffset(18, 18),
			Position = UDim2.new(1, -4, 0, 3),
			TextColor3 = mu.Color,
		})
	end
	local egg = GameConfig.Eggs[(GameConfig.Decode(code))]
	if egg and egg.Prefix ~= "" then
		label(cell, {
			Name = "Egg",
			Text = string.sub(egg.Prefix, 1, 1),
			Size = UDim2.fromOffset(18, 18),
			Position = UDim2.fromOffset(4, 3),
			TextColor3 = egg.Color,
		})
	end
	return cell
end

local function parseUnits(s: string?): { number }
	local t = {}
	for c in string.gmatch(s or "", "[^,]+") do
		local n = tonumber(c)
		if n then
			table.insert(t, n)
		end
	end
	return t
end

local function totalValue(list: { number }): number
	local v = 0
	for _, c in list do
		v += GameConfig.UnitValue(c)
	end
	return v
end

local function byValue(a: number, b: number): boolean
	local va, vb = GameConfig.UnitValue(a), GameConfig.UnitValue(b)
	if va == vb then
		return a > b
	end
	return va > vb
end

---------------------------------------------------------------- BUDDIES (client-rendered followers for every player)
local buddyFolder = Instance.new("Folder")
buddyFolder.Name = "Buddies"
buddyFolder.Parent = workspace

type Buddy = { model: Model, code: number, skin: string, pos: Vector3, yaw: number, phase: number, fresh: boolean }
local buddies: { [Player]: Buddy } = {}

local function destroyBuddy(p: Player)
	local b = buddies[p]
	if b then
		b.model:Destroy()
		buddies[p] = nil
	end
end

local function buildBuddy(p: Player, code: number): Model
	local skinKey = p:GetAttribute("EquippedSkin") or ""
	local skin = MonetizationConfig.SkinByKey(skinKey)
	local m = UnitVisuals.Build(code, skin and skinKey, skin and skin.Color)
	m:ScaleTo(m:GetScale() * 0.55)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("BillboardGui") then
			d:Destroy() -- no floating name tag on a follower
		end
	end
	m.Name = p.Name .. "_Buddy"
	m.Parent = buddyFolder
	return m
end

local function refreshBuddy(p: Player)
	local code = tonumber(p:GetAttribute("Buddy")) or 0
	local skin = p:GetAttribute("EquippedSkin") or ""
	if p ~= player and player:GetAttribute("SettingLowFx") == true then
		code = 0 -- low-detail mode: only your own buddy
	end
	local b = buddies[p]
	if b and b.code == code and b.skin == skin then
		return
	end
	local oldPos = b and b.pos
	destroyBuddy(p)
	if code <= 0 then
		return
	end
	buddies[p] = {
		model = buildBuddy(p, code),
		code = code,
		skin = skin,
		pos = oldPos or Vector3.zero,
		yaw = 0,
		phase = math.random() * 6,
		fresh = oldPos == nil,
	}
end

local function watchPlayer(p: Player)
	p:GetAttributeChangedSignal("Buddy"):Connect(function()
		refreshBuddy(p)
	end)
	p:GetAttributeChangedSignal("EquippedSkin"):Connect(function()
		refreshBuddy(p)
	end)
	refreshBuddy(p)
end
for _, p in Players:GetPlayers() do
	task.spawn(watchPlayer, p)
end
Players.PlayerAdded:Connect(watchPlayer)
Players.PlayerRemoving:Connect(destroyBuddy)
player:GetAttributeChangedSignal("SettingLowFx"):Connect(function()
	for _, p in Players:GetPlayers() do
		refreshBuddy(p)
	end
end)

local HIDDEN = CFrame.new(0, -500, 0)
RunService.Heartbeat:Connect(function(dt)
	for p, b in buddies do
		local char = p.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			b.model:PivotTo(HIDDEN)
			b.fresh = true
			continue
		end
		local footY = hrp.Position.Y - hrp.Size.Y / 2 - hum.HipHeight
		local side = (hrp.CFrame * CFrame.new(3.4, 0, -0.6)).Position -- beside you, never between you and the camera
		local target = Vector3.new(side.X, footY, side.Z)
		if b.fresh or (b.pos - target).Magnitude > 45 then
			b.pos = target
			b.fresh = false
		end
		local newPos = b.pos:Lerp(target, 1 - math.exp(-dt * 7))
		local flat = (newPos - b.pos) * Vector3.new(1, 0, 1) / math.max(dt, 1e-3)
		b.pos = newPos
		local speed = flat.Magnitude
		local look = if speed > 0.6 then flat.Unit else hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude > 0.01 then
			local want = math.atan2(-look.X, -look.Z)
			local dy = (want - b.yaw + math.pi) % (2 * math.pi) - math.pi
			b.yaw += dy * math.min(1, dt * 10)
		end
		local hop: number
		if speed > 1.5 then
			b.phase += dt * 11
			hop = math.abs(math.sin(b.phase)) * 1.1
		else
			b.phase += dt * 2.2
			hop = (math.sin(b.phase) * 0.5 + 0.5) * 0.12
		end
		b.model:PivotTo(CFrame.new(b.pos + Vector3.new(0, hop, 0)) * CFrame.Angles(0, b.yaw, 0))
	end
end)

---------------------------------------------------------------- "Make Buddy" prompts on your own plot's frogs (local-only prompts)
local prompts: { ProximityPrompt } = {}
local function promptText(pp: ProximityPrompt, code: number)
	local isBuddy = player:GetAttribute("BuddyHidden") ~= true and player:GetAttribute("Buddy") == code
	pp.ActionText = if isBuddy then "Send Home" else "Make Buddy"
end
local function attachPrompt(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local code = m:GetAttribute("Code")
	local root = m.PrimaryPart
	if typeof(code) ~= "number" or not root then
		return
	end
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "BuddyPrompt"
	pp.ObjectText = GameConfig.UnitName(code)
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonY
	pp.MaxActivationDistance = 8
	pp.RequiresLineOfSight = false
	pp.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	pp.HoldDuration = 0
	pp:SetAttribute("Code", code)
	promptText(pp, code)
	pp.Triggered:Connect(function()
		if pp.ActionText == "Send Home" then
			SetBuddy:FireServer(-1)
			showToast(GameConfig.UnitName(code) .. " went back to your plot")
		else
			SetBuddy:FireServer(code)
			showToast(GameConfig.UnitName(code) .. " is now your buddy!", GOLD)
			sfx(GameConfig.Sfx.MergePop, 1.2)
		end
	end)
	pp.Parent = root
	table.insert(prompts, pp)
	pp.Destroying:Connect(function()
		local i = table.find(prompts, pp)
		if i then
			table.remove(prompts, i)
		end
	end)
end
local function refreshPrompts()
	for _, pp in prompts do
		promptText(pp, pp:GetAttribute("Code"))
	end
end
player:GetAttributeChangedSignal("Buddy"):Connect(refreshPrompts)
player:GetAttributeChangedSignal("BuddyHidden"):Connect(refreshPrompts)

local unitsConn: RBXScriptConnection? = nil
local function bindPlot()
	if unitsConn then
		unitsConn:Disconnect()
		unitsConn = nil
	end
	local name = player:GetAttribute("PlotName")
	local plot = name and workspace:WaitForChild("Plots"):WaitForChild(name, 10)
	local units = plot and plot:WaitForChild("Units", 10)
	if not units then
		return
	end
	for _, m in units:GetChildren() do
		task.defer(attachPrompt, m)
	end
	unitsConn = units.ChildAdded:Connect(function(m)
		task.defer(attachPrompt, m)
	end)
end
player:GetAttributeChangedSignal("PlotName"):Connect(bindPlot)
task.spawn(bindPlot)

---------------------------------------------------------------- TRADING
local MAX_ITEMS = 9
local CELL = Vector2.new(62, 76)

local function modalFrame(name: string, w: number, h: number, title: string, accent: Color3, onClose: () -> ()): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, 86)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = DARK
	f.Visible = false
	f.ZIndex = 40
	corner(f, 20)
	stroke(f, accent, 4)
	f.Parent = gui
	label(f, { Name = "Title", Text = title, Size = UDim2.new(1, -110, 0, 46), Position = UDim2.fromOffset(20, 10), TextXAlignment = Enum.TextXAlignment.Left })
	local close = button(f, "Close", "X", RED, UDim2.fromOffset(52, 52))
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 8)
	close.Activated:Connect(onClose)
	return f
end

local function clearCells(container: Instance)
	for _, c in container:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

-- left-column TRADE button (cloned from the Options button so it matches exactly)
local leftCol = gui:WaitForChild("LeftColumn")
local tradeBtn = leftCol:WaitForChild("Settings"):Clone() :: TextButton
tradeBtn.Name = "Trade"
tradeBtn.LayoutOrder = 8
tradeBtn.BackgroundColor3 = BLUE
for _, d in tradeBtn:GetChildren() do
	if d.Name == "Dot" or d.Name == "FxScale" then
		d:Destroy()
	end
end
local tradeIcon = tradeBtn:FindFirstChild("Icon") :: ImageLabel?
if tradeIcon then
	tradeIcon.Image = "rbxassetid://82857394015453"
else
	((tradeBtn :: any).Title :: TextLabel).Text = "<>"
end
((tradeBtn :: any).Caption :: TextLabel).Text = "TRADE"
tradeBtn.Parent = leftCol
pressFx(tradeBtn)
local tradeDot = Instance.new("Frame")
tradeDot.Name = "Dot"
tradeDot.AnchorPoint = Vector2.new(0.5, 0.5)
tradeDot.Position = UDim2.new(1, -10, 0, 10)
tradeDot.Size = UDim2.fromOffset(20, 20)
tradeDot.BackgroundColor3 = RED
tradeDot.Visible = false
corner(tradeDot, 11)
stroke(tradeDot, WHITE, 2)
tradeDot.Parent = tradeBtn

-- player picker ---------------------------------------------------------
local listPanel = modalFrame("TradeListPanel", 480, 430, "Trade with...", BLUE, function()
	bridge:Invoke("close")
end)
local listScroll = Instance.new("ScrollingFrame")
listScroll.Position = UDim2.fromOffset(20, 66)
listScroll.Size = UDim2.new(1, -40, 1, -80)
listScroll.BackgroundTransparency = 1
listScroll.BorderSizePixel = 0
listScroll.ScrollBarThickness = 6
listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
listScroll.CanvasSize = UDim2.new()
listScroll.Parent = listPanel
local ll = Instance.new("UIListLayout")
ll.Padding = UDim.new(0, 8)
ll.SortOrder = Enum.SortOrder.LayoutOrder
ll.Parent = listScroll

local sentAt: { [number]: number } = {}
local function rebuildList()
	clearCells(listScroll)
	local others = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then
			table.insert(others, p)
		end
	end
	table.sort(others, function(a, b)
		return a.DisplayName:lower() < b.DisplayName:lower()
	end)
	if #others == 0 then
		label(listScroll, {
			Text = "Nobody else is here yet.\nInvite a friend to trade frogs!",
			Size = UDim2.new(1, -10, 0, 90),
			TextColor3 = GREY,
		})
		return
	end
	if player:GetAttribute("TradeAllowed") ~= true then
		label(listScroll, {
			Text = "Trading isn't available for your account.",
			Size = UDim2.new(1, -10, 0, 50),
			TextColor3 = GREY,
		})
	end
	for i, p in others do
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -10, 0, 66)
		row.BackgroundColor3 = PANEL
		corner(row, 14)
		label(row, { Text = p.DisplayName, Size = UDim2.new(1, -170, 0, 30), Position = UDim2.fromOffset(14, 6), TextXAlignment = Enum.TextXAlignment.Left })
		label(row, {
			Text = string.format("%d frogs  -  Rebirth %d", p:GetAttribute("UnitCount") or 0, p:GetAttribute("Rebirths") or 0),
			Size = UDim2.new(1, -170, 0, 20),
			Position = UDim2.fromOffset(14, 38),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = GREY,
		})
		local recent = os.clock() - (sentAt[p.UserId] or -100) < 20
		local b = button(row, "Send", recent and "SENT" or "TRADE", recent and GREY or GREEN, UDim2.fromOffset(140, 50))
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -8, 0.5, 0)
		b.Activated:Connect(function()
			if os.clock() - (sentAt[p.UserId] or -100) < 20 then
				return
			end
			sentAt[p.UserId] = os.clock()
			TradeAction:FireServer("request", p.UserId)
			setText(b, "SENT")
			b.BackgroundColor3 = GREY
		end)
		row.Parent = listScroll
	end
end
Players.PlayerAdded:Connect(function()
	if listPanel.Visible then
		rebuildList()
	end
end)
Players.PlayerRemoving:Connect(function()
	if listPanel.Visible then
		task.defer(rebuildList)
	end
end)

-- incoming request popup ------------------------------------------------
local req = Instance.new("Frame")
req.Name = "TradeRequest"
req.AnchorPoint = Vector2.new(0.5, 0)
req.Position = UDim2.new(0.5, 0, 0, 96)
req.Size = UDim2.fromOffset(460, 136)
req.BackgroundColor3 = DARK
req.Visible = false
req.ZIndex = 55
corner(req, 18)
stroke(req, BLUE, 4)
req.Parent = gui
local reqText = label(req, { Text = "", Size = UDim2.new(1, -24, 0, 40), Position = UDim2.fromOffset(12, 10) })
local reqBar = Instance.new("Frame")
reqBar.Size = UDim2.new(1, -24, 0, 6)
reqBar.Position = UDim2.fromOffset(12, 56)
reqBar.BackgroundColor3 = BLUE
reqBar.BorderSizePixel = 0
corner(reqBar, 3)
reqBar.Parent = req
local acceptBtn = button(req, "Accept", "ACCEPT", GREEN, UDim2.fromOffset(206, 54))
acceptBtn.Position = UDim2.fromOffset(12, 72)
local declineBtn = button(req, "Decline", "DECLINE", RED, UDim2.fromOffset(206, 54))
declineBtn.Position = UDim2.new(1, -218, 0, 72)
local pending: { fromId: number, fromName: string, expires: number }? = nil
local function hideRequest()
	pending = nil
	req.Visible = false
end
acceptBtn.Activated:Connect(function()
	if pending then
		TradeAction:FireServer("respond", { fromId = pending.fromId, accept = true })
	end
	hideRequest()
end)
declineBtn.Activated:Connect(function()
	if pending then
		TradeAction:FireServer("respond", { fromId = pending.fromId, accept = false })
	end
	hideRequest()
end)

-- trade window ------------------------------------------------------------
local state: { [string]: any }? = nil
local tradePanel = modalFrame("TradePanel", 760, 470, "Trade", BLUE, function()
	if state then
		TradeAction:FireServer("cancel")
	end
	bridge:Invoke("close")
end)
local tradeTitle = (tradePanel :: any).Title :: TextLabel

local function offerBox(x: number, title: string): (Frame, TextLabel, TextLabel, Frame, TextLabel)
	local box = Instance.new("Frame")
	box.Position = UDim2.fromOffset(x, 62)
	box.Size = UDim2.fromOffset(350, 214)
	box.BackgroundColor3 = PANEL
	corner(box, 16)
	local st = stroke(box, INK, 3)
	st.Name = "Edge"
	box.Parent = tradePanel
	local head = label(box, { Text = title, Size = UDim2.new(0.6, -10, 0, 26), Position = UDim2.fromOffset(10, 6), TextXAlignment = Enum.TextXAlignment.Left })
	local status = label(box, { Text = "", Size = UDim2.new(0.4, -10, 0, 22), Position = UDim2.new(0.6, 0, 0, 8), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GREY })
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.fromOffset(8, 36)
	grid.Size = UDim2.fromOffset(334, 158)
	grid.Parent = box
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(CELL.X, CELL.Y)
	g.CellPadding = UDim2.fromOffset(6, 6)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = grid
	local value = label(box, { Text = "", Size = UDim2.new(1, -20, 0, 18), Position = UDim2.new(0, 10, 1, -22), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left })
	return box, head, status, grid, value
end
local myBox, _, myStatus, myGrid, myValue = offerBox(20, "You give")
local theirBox, theirHead, theirStatus, theirGrid, theirValue = offerBox(390, "They give")

local invLabel = label(tradePanel, { Text = "Your frogs - tap one to offer it", Size = UDim2.new(1, -40, 0, 24), Position = UDim2.fromOffset(20, 284), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
local inv = Instance.new("ScrollingFrame")
inv.Position = UDim2.fromOffset(20, 312)
inv.Size = UDim2.fromOffset(720, 86)
inv.BackgroundColor3 = Color3.fromRGB(35, 24, 48)
inv.BorderSizePixel = 0
inv.ScrollBarThickness = 5
inv.ScrollingDirection = Enum.ScrollingDirection.X
inv.AutomaticCanvasSize = Enum.AutomaticSize.X
inv.CanvasSize = UDim2.new()
corner(inv, 12)
inv.Parent = tradePanel
local il = Instance.new("UIListLayout")
il.FillDirection = Enum.FillDirection.Horizontal
il.Padding = UDim.new(0, 6)
il.VerticalAlignment = Enum.VerticalAlignment.Center
il.SortOrder = Enum.SortOrder.LayoutOrder
il.Parent = inv
local ip = Instance.new("UIPadding")
ip.PaddingLeft = UDim.new(0, 5)
ip.PaddingRight = UDim.new(0, 5)
ip.Parent = inv

local readyBtn = button(tradePanel, "Ready", "READY", GREEN, UDim2.fromOffset(350, 56))
readyBtn.Position = UDim2.fromOffset(20, 404)
local cancelBtn = button(tradePanel, "Cancel", "CANCEL", RED, UDim2.fromOffset(350, 56))
cancelBtn.Position = UDim2.fromOffset(390, 404)
cancelBtn.Activated:Connect(function()
	if state then
		TradeAction:FireServer("cancel")
	end
end)

local cellKeys: { [Instance]: string } = {}
local function fillGrid(container: Instance, list: { number }, onClick: ((number) -> ())?, slots: number?)
	local key = table.concat(list, ",") .. (onClick and "+" or "") .. tostring(slots)
	if cellKeys[container] == key then
		return
	end
	cellKeys[container] = key
	clearCells(container)
	for i, code in list do
		local cell = frogCell(code, CELL)
		cell.LayoutOrder = i
		if onClick then
			local hit = Instance.new("TextButton")
			hit.BackgroundTransparency = 1
			hit.Text = ""
			hit.Size = UDim2.fromScale(1, 1)
			hit.ZIndex = 5
			hit.Parent = cell
			hit.Activated:Connect(function()
				bump(cell, 0.85)
				onClick(code)
			end)
		end
		cell.Parent = container
	end
	for i = #list + 1, slots or 0 do -- empty slot outlines
		local e = Instance.new("Frame")
		e.LayoutOrder = i
		e.BackgroundColor3 = Color3.fromRGB(50, 38, 70)
		e.BackgroundTransparency = 0.3
		corner(e, 12)
		e.Parent = container
	end
end

local function minus(all: { number }, take: { number }): { number }
	local rest = table.clone(all)
	for _, c in take do
		local i = table.find(rest, c)
		if i then
			table.remove(rest, i)
		end
	end
	return rest
end

local function statusText(ready: boolean, confirmed: boolean, phase: string): (string, Color3)
	if phase == "review" then
		return if confirmed then "CONFIRMED" else "READY", if confirmed then GREEN else GOLD
	end
	return if ready then "READY" else "Choosing...", if ready then GREEN else GREY
end

local function render()
	local s = state
	if not s then
		return
	end
	local mine = s.mine or {}
	local theirs = s.theirs or {}
	local review = s.phase == "review"
	tradeTitle.Text = "Trading with " .. s.partnerName
	theirHead.Text = s.partnerName .. " gives"
	local t1, c1 = statusText(s.myReady, s.myConfirm, s.phase)
	myStatus.Text, myStatus.TextColor3 = t1, c1
	local t2, c2 = statusText(s.theirReady, s.theirConfirm, s.phase)
	theirStatus.Text, theirStatus.TextColor3 = t2, c2;
	(myBox:FindFirstChild("Edge") :: UIStroke).Color = if s.myReady then GREEN else INK;
	(theirBox:FindFirstChild("Edge") :: UIStroke).Color = if s.theirReady then GREEN else INK
	fillGrid(myGrid, mine, if review then nil else function(code)
		local i = table.find(mine, code)
		if i then
			local new = table.clone(mine)
			table.remove(new, i)
			TradeAction:FireServer("offer", new)
		end
	end, MAX_ITEMS)
	fillGrid(theirGrid, theirs, nil, MAX_ITEMS)
	local mv, tv = totalValue(mine), totalValue(theirs)
	myValue.Text = "Value: " .. mv
	theirValue.Text = "Value: " .. tv
	-- your remaining frogs, best first
	local rest = minus(parseUnits(player:GetAttribute("Units")), mine)
	table.sort(rest, byValue)
	fillGrid(inv, rest, if review then nil else function(code)
		if #mine >= MAX_ITEMS then
			showToast("You can offer up to " .. MAX_ITEMS .. " frogs", RED)
			return
		end
		local new = table.clone(mine)
		table.insert(new, code)
		TradeAction:FireServer("offer", new)
	end)
	inv.BackgroundTransparency = if review then 0.6 else 0
	if review then
		if mv > 0 and tv < mv * 0.5 then
			invLabel.Text = "CAREFUL! You're giving much more value than you get."
			invLabel.TextColor3 = RED
		else
			invLabel.Text = "Both ready - check the trade, then CONFIRM"
			invLabel.TextColor3 = GOLD
		end
	else
		invLabel.Text = if #rest > 0 then "Your frogs - tap one to offer it (tap an offered frog to take it back)" else "No more frogs to offer"
		invLabel.TextColor3 = GREY
	end
end

-- READY / CONFIRM button (countdown in review)
local function refreshReadyBtn()
	local s = state
	if not s then
		return
	end
	if s.phase == "review" then
		local left = s.reviewAt - workspace:GetServerTimeNow()
		if s.myConfirm then
			setText(readyBtn, "WAITING...")
			readyBtn.BackgroundColor3 = GREY
		elseif left > 0 then
			setText(readyBtn, string.format("CONFIRM (%d)", math.ceil(left)))
			readyBtn.BackgroundColor3 = GREY
		else
			setText(readyBtn, "CONFIRM")
			readyBtn.BackgroundColor3 = GOLD
		end
	else
		setText(readyBtn, if s.myReady then "UNREADY" else "READY")
		readyBtn.BackgroundColor3 = if s.myReady then GREY else GREEN
	end
end
readyBtn.Activated:Connect(function()
	local s = state
	if not s then
		return
	end
	if s.phase == "review" then
		if not s.myConfirm and workspace:GetServerTimeNow() >= s.reviewAt then
			TradeAction:FireServer("confirm")
		end
	else
		TradeAction:FireServer("ready", not s.myReady)
	end
end)

-- trade complete celebration
local done = Instance.new("Frame")
done.Name = "TradeDone"
done.AnchorPoint = Vector2.new(0.5, 0.5)
done.Position = UDim2.fromScale(0.5, 0.45)
done.Size = UDim2.fromOffset(560, 220)
done.BackgroundColor3 = DARK
done.Visible = false
done.ZIndex = 58
corner(done, 20)
stroke(done, GREEN, 4)
done.Parent = gui
local doneTitle = label(done, { Text = "TRADE COMPLETE!", Size = UDim2.new(1, -24, 0, 46), Position = UDim2.fromOffset(12, 10), TextColor3 = GREEN })
local doneSub = label(done, { Text = "", Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 56), TextColor3 = GREY })
local doneRow = Instance.new("Frame")
doneRow.BackgroundTransparency = 1
doneRow.Position = UDim2.fromOffset(12, 88)
doneRow.Size = UDim2.new(1, -24, 0, CELL.Y + 30)
doneRow.Parent = done
local dl = Instance.new("UIListLayout")
dl.FillDirection = Enum.FillDirection.Horizontal
dl.HorizontalAlignment = Enum.HorizontalAlignment.Center
dl.VerticalAlignment = Enum.VerticalAlignment.Center
dl.Padding = UDim.new(0, 6)
dl.Parent = doneRow
local doneToken = 0

local function setTradeDot()
	tradeDot.Visible = (state ~= nil and not tradePanel.Visible) or pending ~= nil
end
tradePanel:GetPropertyChangedSignal("Visible"):Connect(setTradeDot)

tradeBtn.Activated:Connect(function()
	if state then
		bridge:Invoke("show", tradePanel)
		return
	end
	rebuildList()
	bridge:Invoke("toggle", listPanel)
end)

TradeUpdate.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "request" then
		if state then
			return
		end
		pending = { fromId = data.fromId, fromName = data.fromName, expires = os.clock() + (data.ttl or 20) - 1 }
		reqText.Text = data.fromName .. " wants to trade!"
		req.Visible = true
		bump(req, 1.1)
		sfx(GameConfig.Sfx.Coin, 1.4)
		setTradeDot()
	elseif kind == "state" then
		local first = state == nil
		local wasReview = state and state.phase == "review"
		state = data
		hideRequest()
		if first then
			cellKeys = {}
			bridge:Invoke("show", tradePanel)
			sfx(GameConfig.Sfx.MergePop, 0.9)
		elseif data.phase == "review" and not wasReview then
			bump(tradePanel, 1.04)
			sfx(GameConfig.Sfx.Coin, 1.1)
		end
		render()
		refreshReadyBtn()
		setTradeDot()
	elseif kind == "closed" then
		state = nil
		bridge:Invoke("close", tradePanel)
		showToast(tostring(data), RED)
		setTradeDot()
	elseif kind == "done" then
		state = nil
		bridge:Invoke("close", tradePanel)
		setTradeDot()
		clearCells(doneRow)
		local got = data.got or {}
		table.sort(got, byValue)
		for i, code in got do
			if i > 7 then
				break
			end
			frogCell(code, CELL).Parent = doneRow
		end
		if #got == 0 then
			label(doneRow, { Text = "You sent a gift - how kind!", Size = UDim2.new(1, 0, 0, 40), TextColor3 = GOLD })
		end
		local extra = ""
		if #(data.merges or {}) > 0 then
			extra = "  +" .. #data.merges .. " auto-merge!"
		end
		doneSub.Text = string.format("You got %d frog%s from %s%s", #got, #got == 1 and "" or "s", data.partnerName or "your partner", extra)
		doneTitle.Text = if #(data.newCodes or {}) > 0 then "TRADE COMPLETE!  NEW FROG!" else "TRADE COMPLETE!"
		done.Visible = true
		bump(done, 1.25)
		sfx(GameConfig.Sfx.MergePop, 1)
		task.delay(0.15, sfx, GameConfig.Sfx.Sell, 1.1)
		doneToken += 1
		local my = doneToken
		task.delay(3.8, function()
			if doneToken == my then
				done.Visible = false
			end
		end)
	end
end)

player:GetAttributeChangedSignal("Units"):Connect(function()
	if state then
		render()
	end
end)

-- countdowns (request expiry bar + review timer)
task.spawn(function()
	while true do
		task.wait(0.1)
		if pending then
			local left = pending.expires - os.clock()
			if left <= 0 then
				hideRequest()
				setTradeDot()
			else
				reqBar.Size = UDim2.new((1 - 0) * left / 19, -24 * left / 19, 0, 6)
			end
		end
		if state and state.phase == "review" then
			refreshReadyBtn()
		end
	end
end)
