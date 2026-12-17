-- Mochi-styled ProximityPrompts. Every prompt in the world (Make Buddy, Buy Egg, area gates) is
-- switched to Style = Custom on this client and drawn as a chunky pill that matches the HUD,
-- instead of Roblox's default grey box. Tapping / clicking the pill triggers the prompt.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(45, 30, 60)
local INK = Color3.fromRGB(40, 25, 50)
local GOLD = Color3.fromRGB(255, 205, 60)
local WHITE = Color3.new(1, 1, 1)
local SOFT = Color3.fromRGB(215, 200, 235)

local function restyle(d: Instance)
	if d:IsA("ProximityPrompt") then
		d.Style = Enum.ProximityPromptStyle.Custom
	end
end
for _, d in workspace:GetDescendants() do
	restyle(d)
end
workspace.DescendantAdded:Connect(restyle)

local holder = Instance.new("Folder")
holder.Name = "MochiPrompts"
holder.Parent = playerGui

local function corner(parent: Instance, r: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = r
	c.Parent = parent
end
local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = WHITE
	for k, v in props do
		(l :: any)[k] = v
	end
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Color = INK
	s.Parent = l
	l.Parent = parent
	return l
end

local function keyLabel(pp: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "TAP"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		local n = pp.GamepadKeyCode.Name
		return (string.gsub(n, "^Button", ""))
	end
	local n = pp.KeyboardKeyCode.Name
	return if #n > 3 then string.sub(n, 1, 3) else n
end

local function build(pp: ProximityPrompt, inputType: Enum.ProximityPromptInputType): BillboardGui
	local adornee = pp.Parent
	local bb = Instance.new("BillboardGui")
	bb.Name = "Prompt"
	bb.Adornee = if adornee and (adornee:IsA("BasePart") or adornee:IsA("Attachment")) then adornee else nil
	bb.AlwaysOnTop = true
	bb.Active = true
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	bb.Size = UDim2.fromOffset(196, 52) -- centred on the object, like the default prompt
	bb.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local pill = Instance.new("TextButton")
	pill.Name = "Pill"
	pill.AutoButtonColor = false
	pill.Text = ""
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = DARK
	pill.BackgroundTransparency = 0.06
	corner(pill, UDim.new(0.5, 0))
	local st = Instance.new("UIStroke")
	st.Thickness = 3
	st.Color = GOLD
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = pill
	pill.Parent = bb
	local scale = Instance.new("UIScale")
	scale.Parent = pill

	local key = Instance.new("Frame")
	key.Name = "Key"
	key.AnchorPoint = Vector2.new(0, 0.5)
	key.Position = UDim2.new(0, 6, 0.5, 0)
	key.Size = UDim2.fromOffset(40, 40)
	key.BackgroundColor3 = GOLD
	corner(key, UDim.new(0.5, 0))
	local kst = Instance.new("UIStroke")
	kst.Thickness = 2
	kst.Color = INK
	kst.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	kst.Parent = key
	key.Parent = pill
	local keyText = text(key, { Name = "Text", Text = keyLabel(pp, inputType), Size = UDim2.new(1, -10, 1, -12), Position = UDim2.fromOffset(5, 6), TextColor3 = INK })
	keyText:FindFirstChildOfClass("UIStroke"):Destroy()

	-- hold-duration ring stand-in: the key badge fills from the bottom
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, 0)
	fill.BackgroundColor3 = WHITE
	fill.BackgroundTransparency = 0.4
	fill.ZIndex = 2
	corner(fill, UDim.new(0.5, 0))
	fill.Parent = key

	local obj = text(pill, { Name = "Object", Text = pp.ObjectText, Size = UDim2.new(1, -64, 0, 15), Position = UDim2.fromOffset(54, 6), TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Left })
	local act = text(pill, { Name = "Action", Text = pp.ActionText, Size = UDim2.new(1, -64, 0, 24), Position = UDim2.fromOffset(54, 22), TextXAlignment = Enum.TextXAlignment.Left })
	local function layout()
		obj.Text = pp.ObjectText
		act.Text = pp.ActionText
		obj.Visible = pp.ObjectText ~= ""
		if obj.Visible then
			act.Size = UDim2.new(1, -64, 0, 24)
			act.Position = UDim2.fromOffset(54, 22)
		else
			act.Size = UDim2.new(1, -64, 0, 28)
			act.Position = UDim2.fromOffset(54, 12)
		end
	end
	layout()
	local conns: { RBXScriptConnection } = {}
	table.insert(conns, pp:GetPropertyChangedSignal("ActionText"):Connect(layout))
	table.insert(conns, pp:GetPropertyChangedSignal("ObjectText"):Connect(layout))

	-- click / tap the pill to use the prompt
	if pp.ClickablePrompt then
		table.insert(conns, pill.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				pp:InputHoldBegin()
			end
		end))
		table.insert(conns, pill.InputEnded:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				pp:InputHoldEnd()
			end
		end))
	end

	local holdTween: Tween? = nil
	table.insert(conns, pp.PromptButtonHoldBegan:Connect(function()
		if pp.HoldDuration > 0 then
			fill.Size = UDim2.fromScale(1, 0)
			holdTween = TweenService:Create(fill, TweenInfo.new(pp.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
			;(holdTween :: Tween):Play()
		end
		TweenService:Create(scale, TweenInfo.new(0.08), { Scale = 0.93 }):Play()
	end))
	table.insert(conns, pp.PromptButtonHoldEnded:Connect(function()
		if holdTween then
			holdTween:Cancel()
			holdTween = nil
		end
		fill.Size = UDim2.fromScale(1, 0)
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end))
	table.insert(conns, pp.Triggered:Connect(function()
		scale.Scale = 1.12
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end))

	bb.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
	end)
	scale.Scale = 0.6
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	bb.Parent = holder
	return bb
end

local shown: { [ProximityPrompt]: BillboardGui } = {}
ProximityPromptService.PromptShown:Connect(function(pp, inputType)
	if pp.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	if shown[pp] then
		shown[pp]:Destroy()
	end
	shown[pp] = build(pp, inputType)
end)
ProximityPromptService.PromptHidden:Connect(function(pp)
	local bb = shown[pp]
	if bb then
		shown[pp] = nil
		bb:Destroy()
	end
end)
