-- MochiPlus: My Frogs & Sanctuary Manager, Fast-Travel Bar, Live World Event Banner,
-- Multi-Hatch / Auto-Hatch QoL, and Progressive Tutorial HUD disclosure.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local gui = playerGui:WaitForChild("MochiHud") :: ScreenGui
local bridge = gui:WaitForChild("ModalBridge") :: BindableFunction
local leftCol = gui:WaitForChild("LeftColumn") :: Frame
local rightCol = gui:WaitForChild("RightColumn") :: Frame

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FrogAction = Remotes:WaitForChild("FrogAction") :: RemoteEvent
local TeleportRemote = Remotes:WaitForChild("Teleport") :: RemoteEvent
local SetBuddy = Remotes:WaitForChild("SetBuddy") :: RemoteEvent
local BuyEgg = Remotes:WaitForChild("BuyEgg") :: RemoteEvent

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

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end
local function stroke(p: Instance, col: Color3, thick: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end
local function lbl(parent: Instance, props: { [string]: any }): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = FONT
	t.TextScaled = true
	t.TextColor3 = WHITE
	t.TextStrokeTransparency = 0.35
	for k, v in props do
		(t :: any)[k] = v
	end
	t.Parent = parent
	return t
end
local function btn(parent: Instance, name: string, text: string, color: Color3, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = size
	b.BackgroundColor3 = color
	b.Text = ""
	b.AutoButtonColor = false
	corner(b, 12)
	stroke(b, INK, 3)
	b.Parent = parent
	lbl(b, { Name = "Title", Text = text, Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 3), ZIndex = b.ZIndex + 1 })
	return b
end
local function abbreviate(n: number): string
	if n >= 1e12 then return string.format("%.2gT", n / 1e12)
	elseif n >= 1e9 then return string.format("%.2gB", n / 1e9)
	elseif n >= 1e6 then return string.format("%.2gM", n / 1e6)
	elseif n >= 1e3 then return string.format("%.2gK", n / 1e3)
	end
	return tostring(math.floor(n))
end

leftCol.Position = UDim2.new(0, 12, 0.36, 0)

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
local eventLabel = lbl(eventBanner, { Name = "Text", Text = "", Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), TextColor3 = GOLD, ZIndex = 13 })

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
tpList.Parent = tpBar
local tpButtons: { [string]: TextButton } = {}
for _, def in {
	{ id = "Plot", label = "PLOT", color = GREEN },
	{ id = "Sell", label = "SELL", color = GOLD },
	{ id = "Marsh", label = "MARSH", color = Color3.fromRGB(130, 215, 110) },
	{ id = "Lagoon", label = "LAGOON", color = Color3.fromRGB(150, 165, 255) },
} do
	local tb = btn(tpBar, "TP_" .. def.id, def.label, def.color, UDim2.fromOffset(82, 32))
	tb.ZIndex = 11;
	(tb :: any).Title.ZIndex = 12
	tb.Activated:Connect(function()
		TeleportRemote:FireServer(def.id)
	end)
	tpButtons[def.id] = tb
end

local hatchBatch = 1
local autoHatchOn = false
local qolRow = Instance.new("Frame")
qolRow.Name = "HatchQoL"
qolRow.LayoutOrder = 2
qolRow.Size = UDim2.fromOffset(246, 36)
qolRow.BackgroundTransparency = 1
qolRow.Visible = false
qolRow.Parent = rightCol
local qolList = Instance.new("UIListLayout")
qolList.FillDirection = Enum.FillDirection.Horizontal
qolList.HorizontalAlignment = Enum.HorizontalAlignment.Right
qolList.Padding = UDim.new(0, 6)
qolList.Parent = qolRow
local batchBtn = btn(qolRow, "Batch", "1x HATCH", BLUE, UDim2.fromOffset(120, 34))
local autoBtn = btn(qolRow, "Auto", "AUTO: OFF", GREY, UDim2.fromOffset(120, 34))

local frogsBtn = btn(leftCol, "Frogs", "FROGS", PINK, UDim2.fromOffset(78, 78))
frogsBtn.LayoutOrder = 9
local frogsModal = Instance.new("Frame")
frogsModal.Name = "FrogsPanel"
frogsModal.AnchorPoint = Vector2.new(0.5, 0.5)
frogsModal.Position = UDim2.fromScale(0.5, 0.5)
frogsModal.Size = UDim2.fromOffset(720, 540)
frogsModal.BackgroundColor3 = DARK
frogsModal.Visible = false
frogsModal.ZIndex = 40
corner(frogsModal, 20)
stroke(frogsModal, PINK, 4)
frogsModal.Parent = gui
lbl(frogsModal, { Text = "MY FROGS & SANCTUARY", Size = UDim2.new(1, -80, 0, 44), Position = UDim2.fromOffset(20, 10), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = PINK, ZIndex = 41 })
local closeBtn = btn(frogsModal, "Close", "X", RED, UDim2.fromOffset(42, 42))
closeBtn.Position = UDim2.new(1, -54, 0, 10)
closeBtn.ZIndex = 41;
(closeBtn :: any).Title.ZIndex = 42
closeBtn.Activated:Connect(function()
	bridge:Invoke("close")
end)

local sanctBar = Instance.new("Frame")
sanctBar.Position = UDim2.fromOffset(16, 62)
sanctBar.Size = UDim2.new(1, -32, 0, 96)
sanctBar.BackgroundColor3 = Color3.fromRGB(60, 42, 82)
sanctBar.ZIndex = 41
corner(sanctBar, 14)
stroke(sanctBar, GOLD, 2)
sanctBar.Parent = frogsModal
local sanctHeader = lbl(sanctBar, { Text = "", Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 6), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 42 })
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
frogsScroll.Position = UDim2.fromOffset(16, 168)
frogsScroll.Size = UDim2.new(1, -32, 1, -182)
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

local function refreshFrogsModal()
	for _, ch in sanctList:GetChildren() do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end
	for _, ch in frogsScroll:GetChildren() do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end
	local sSlots = player:GetAttribute("SanctuarySlots") or 0
	local sCodes: { number } = {}
	for tok in string.gmatch(player:GetAttribute("Sanctuary") or "", "[^,]+") do
		local n = tonumber(tok)
		if n then table.insert(sCodes, n) end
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
		stroke(slot, code and GOLD or GREY, 2)
		slot.Parent = sanctList
		if sSlots == 0 then
			lbl(slot, { Text = "Unlocks at R1", Size = UDim2.fromScale(1, 1), TextColor3 = GREY, ZIndex = 44 })
		elseif code then
			local eB, lB = GameConfig.SanctuaryBuff(code)
			lbl(slot, { Text = GameConfig.UnitName(code), Size = UDim2.new(1, -68, 0.55, 0), Position = UDim2.fromOffset(6, 2), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, ZIndex = 44 })
			lbl(slot, { Text = string.format("+%d%%$ +%d%%L", math.floor(eB * 100 + 0.5), math.floor(lB * 100 + 0.5)), Size = UDim2.new(1, -68, 0.42, 0), Position = UDim2.new(0, 6, 0.54, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREEN, ZIndex = 44 })
			local unpin = btn(slot, "Unpin", "OUT", RED, UDim2.fromOffset(56, 36))
			unpin.Position = UDim2.new(1, -62, 0.5, -18)
			unpin.ZIndex = 44;
			(unpin :: any).Title.ZIndex = 45
			unpin.Activated:Connect(function() FrogAction:FireServer("unpinSanctuary", i) end)
		else
			lbl(slot, { Text = "Empty Trophy Slot", Size = UDim2.fromScale(1, 1), TextColor3 = GREY, ZIndex = 44 })
		end
	end
	local units: { number } = {}
	for tok in string.gmatch(player:GetAttribute("Units") or "", "[^,]+") do
		local n = tonumber(tok)
		if n then table.insert(units, n) end
	end
	table.sort(units, function(a, b) return GameConfig.UnitValue(a) > GameConfig.UnitValue(b) end)
	local locked = parseLocked()
	local buddyCode = player:GetAttribute("Buddy") or 0
	local maxEggMult = player:GetAttribute("MaxEggMult") or 1
	local counts: { [number]: number } = {}
	for _, c in units do counts[c] = (counts[c] or 0) + 1 end
	local shown: { [number]: boolean } = {}
	for _, code in units do
		if not shown[code] then
			shown[code] = true
			local isLocked = (locked[code] or 0) > 0
			local isBuddy = buddyCode == code
			local effVal = GameConfig.EffectiveUnitValue(code, maxEggMult)
			local softCapped = effVal < GameConfig.UnitValue(code)
			local _, tier, mut = GameConfig.Decode(code)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -12, 0, 56)
			row.BackgroundColor3 = Color3.fromRGB(58, 40, 78)
			row.ZIndex = 42
			corner(row, 12)
			stroke(row, isLocked and GOLD or INK, 2)
			row.Parent = frogsScroll
			local nameCol = if mut > 0 then GameConfig.Mutations[mut].Color else GameConfig.Rarities[tier].Color
			lbl(row, { Text = string.format("%s  x%d%s", GameConfig.UnitName(code), counts[code], isLocked and "  [LOCKED]" or ""), Size = UDim2.new(0.48, 0, 0.55, 0), Position = UDim2.fromOffset(10, 3), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = nameCol, ZIndex = 43 })
			lbl(row, { Text = string.format("%s pearls/drop%s", abbreviate(effVal), softCapped and " (soft-capped)" or ""), Size = UDim2.new(0.48, 0, 0.4, 0), Position = UDim2.new(0, 10, 0.55, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = softCapped and Color3.fromRGB(255, 190, 120) or PEARL, ZIndex = 43 })
			local lkBtn = btn(row, "Lock", isLocked and "UNLOCK" or "LOCK", isLocked and GOLD or GREY, UDim2.fromOffset(74, 38))
			lkBtn.Position = UDim2.new(1, -330, 0.5, -19); lkBtn.ZIndex = 43; (lkBtn :: any).Title.ZIndex = 44
			lkBtn.Activated:Connect(function() FrogAction:FireServer("lock", code) end)
			local budBtn = btn(row, "Buddy", isBuddy and "BUDDY*" or "BUDDY", isBuddy and GREEN or BLUE, UDim2.fromOffset(74, 38))
			budBtn.Position = UDim2.new(1, -250, 0.5, -19); budBtn.ZIndex = 43; (budBtn :: any).Title.ZIndex = 44
			budBtn.Activated:Connect(function() SetBuddy:FireServer(code) end)
			local pinBtn = btn(row, "Pin", "TROPHY", Color3.fromRGB(255, 185, 65), UDim2.fromOffset(78, 38))
			pinBtn.Position = UDim2.new(1, -170, 0.5, -19); pinBtn.ZIndex = 43; (pinBtn :: any).Title.ZIndex = 44
			pinBtn.Activated:Connect(function() FrogAction:FireServer("pinSanctuary", code) end)
			local relBtn = btn(row, "Release", "DEL", RED, UDim2.fromOffset(78, 38))
			relBtn.Position = UDim2.new(1, -86, 0.5, -19); relBtn.ZIndex = 43; (relBtn :: any).Title.ZIndex = 44
			relBtn.Activated:Connect(function() FrogAction:FireServer("release", code) end)
		end
	end
end

frogsBtn.Activated:Connect(function()
	refreshFrogsModal()
	bridge:Invoke("toggle", frogsModal)
end)

local function refreshAll()
	local tut = player:GetAttribute("Tutorial") or 1
	local rebirths = player:GetAttribute("Rebirths") or 0
	local doneTut = tut > #GameConfig.Tutorial or rebirths > 0
	local function setVis(name: string, vis: boolean)
		local ch = leftCol:FindFirstChild(name)
		if ch and ch:IsA("GuiObject") then ch.Visible = vis end
	end
	setVis("Shop", doneTut or tut >= 2)
	setVis("Upgrades", doneTut or tut >= 2)
	setVis("Gifts", doneTut or tut >= 3)
	setVis("Daily", doneTut or tut >= 3)
	setVis("Codes", doneTut or tut >= 3)
	setVis("Index", doneTut or tut >= 4)
	setVis("Settings", doneTut or tut >= 4)
	frogsBtn.Visible = doneTut or tut >= 4
	tpBar.Visible = doneTut or tut >= 3
	local openAreas = {}
	for id in string.gmatch(player:GetAttribute("Areas") or "", "[^,]+") do openAreas[id] = true end
	tpButtons.Marsh.BackgroundColor3 = openAreas.Marsh and Color3.fromRGB(130, 215, 110) or GREY
	tpButtons.Lagoon.BackgroundColor3 = openAreas.Lagoon and Color3.fromRGB(150, 165, 255) or GREY

	local evName = workspace:GetAttribute("WorldEventName") or ""
	local evUntil = workspace:GetAttribute("WorldEventUntil") or 0
	local evLeft = math.floor(evUntil - workspace:GetServerTimeNow())
	if evName ~= "" and evLeft > 0 then
		eventBanner.Visible = true
		local evDef = GameConfig.WorldEventById(workspace:GetAttribute("WorldEventId"))
		eventStroke.Color = evDef and evDef.Color or GOLD
		eventLabel.TextColor3 = evDef and evDef.Color or GOLD
		eventLabel.Text = string.format("%s (%d:%02d) — %s", string.upper(evName), evLeft // 60, evLeft % 60, workspace:GetAttribute("WorldEventDesc") or "")
	else
		eventBanner.Visible = false
	end

	local maxH = player:GetAttribute("MaxHatch") or 1
	if hatchBatch > maxH then hatchBatch = 1 end
	qolRow.Visible = doneTut or rebirths >= 1
	(batchBtn :: any).Title.Text = hatchBatch .. "x HATCH"
	batchBtn.BackgroundColor3 = maxH > 1 and (hatchBatch > 1 and GOLD or BLUE) or GREY
	local autoOk = player:GetAttribute("AutoHatchUnlocked") == true
	if not autoOk then autoHatchOn = false end
	(autoBtn :: any).Title.Text = if not autoOk then "AUTO (R3)" elseif autoHatchOn then "AUTO: ON" else "AUTO: OFF"
	autoBtn.BackgroundColor3 = if not autoOk then GREY elseif autoHatchOn then GREEN else Color3.fromRGB(120, 115, 140)
	if frogsModal.Visible then refreshFrogsModal() end
end

batchBtn.Activated:Connect(function()
	local maxH = player:GetAttribute("MaxHatch") or 1
	if maxH <= 1 then return end
	if hatchBatch == 1 then hatchBatch = 3
	elseif hatchBatch == 3 and maxH >= 8 then hatchBatch = 8
	else hatchBatch = 1 end
	refreshAll()
end)
autoBtn.Activated:Connect(function()
	if player:GetAttribute("AutoHatchUnlocked") ~= true then return end
	autoHatchOn = not autoHatchOn
	refreshAll()
end)

for _, a in { "Tutorial", "Rebirths", "Areas", "MaxHatch", "AutoHatchUnlocked", "Units", "Sanctuary", "SanctuarySlots", "Locked", "Buddy", "MaxEggMult" } do
	player:GetAttributeChangedSignal(a):Connect(refreshAll)
end
workspace:GetAttributeChangedSignal("WorldEventId"):Connect(refreshAll)
refreshAll()

local lastTick = 0
RunService.Heartbeat:Connect(function()
	local t = os.clock()
	if t - lastTick < 1 then return end
	lastTick = t
	if (workspace:GetAttribute("WorldEventUntil") or 0) > workspace:GetServerTimeNow() - 2 then
		refreshAll()
	end
	if autoHatchOn and not frogsModal.Visible then
		local bestEgg = 1
		local bestMult = 1
		local rb = player:GetAttribute("Rebirths") or 0
		local openAreas = {}
		for id in string.gmatch(player:GetAttribute("Areas") or "", "[^,]+") do openAreas[id] = true end
		for i, egg in GameConfig.Eggs do
			if rb >= egg.RequiredRebirths and (not egg.Area or openAreas[egg.Area]) and egg.ValueMult > bestMult then
				bestEgg, bestMult = i, egg.ValueMult
			end
		end
		local price = player:GetAttribute("EggPrice" .. bestEgg) or GameConfig.Eggs[bestEgg].BasePrice
		if (player:GetAttribute("Coins") or 0) >= price then
			BuyEgg:FireServer(bestEgg, hatchBatch)
		end
	end
end)
