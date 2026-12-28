-- Interface kit: one theme, one scale, one panel manager, one set of motions.
-- Designed at 1280x720 and scaled down to 0.6 on phones, so text here is never below size 20
-- (12 px on the smallest phone) and buttons never below 74 (44 px).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local ToyBuilder = require(Shared:WaitForChild("ToyBuilder"))
local Store = require(script.Parent:WaitForChild("Store"))

local UI = {}
UI.Pink = Color3.fromRGB(255, 95, 170)
UI.Purple = Color3.fromRGB(130, 90, 230)
UI.Green = Color3.fromRGB(70, 190, 100)
UI.Orange = Color3.fromRGB(255, 145, 40)
UI.Blue = Color3.fromRGB(60, 150, 245)
UI.Red = Color3.fromRGB(235, 75, 95)
UI.Cream = Color3.fromRGB(255, 249, 252)
UI.Ink = Color3.fromRGB(42, 24, 60) -- text
UI.Line = Color3.fromRGB(12, 10, 18) -- the thick outline around everything, same as in the icons
UI.Grey = Color3.fromRGB(150, 140, 165)
UI.Pale = Color3.fromRGB(243, 234, 250)
UI.White = Color3.new(1, 1, 1)
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")

function UI.New(class, props, children)
	local i = Instance.new(class)
	for k, v in props or {} do
		if k ~= "Parent" then i[k] = v end
	end
	for _, c in children or {} do c.Parent = i end
	if props and props.Parent then i.Parent = props.Parent end
	return i
end
local new = UI.New

function UI.Corner(r) return new("UICorner", { CornerRadius = UDim.new(0, r or 14) }) end
function UI.Stroke(color, thickness) return new("UIStroke", { Color = color or UI.Line, Thickness = thickness or 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end
-- the shiny look: darker towards the bottom, with a soft white reflection near the top
function UI.Gloss(target, radius, shine)
	new("UIGradient", { Name = "Shade", Rotation = 90, Parent = target, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, UI.White), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(245, 245, 245)), ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 190, 206)) }) })
	new("Frame", { Name = "Shine", Parent = target, Position = UDim2.new(0, 6, 0, 4), Size = UDim2.new(1, -12, shine or 0.34, 0), BackgroundColor3 = UI.White, BackgroundTransparency = 0.74, BorderSizePixel = 0, ZIndex = 0 }, { UI.Corner(radius or 12) })
end
function UI.Pad(x, y) return new("UIPadding", { PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x), PaddingTop = UDim.new(0, y), PaddingBottom = UDim.new(0, y) }) end

---------------------------------------------------------------- motion + sound
local MOTION = {
	press = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	open = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	reveal = TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	float = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	bar = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
}
function UI.Tween(target, motion, goal)
	local t = TweenService:Create(target, MOTION[motion], goal)
	t:Play()
	return t
end

-- scales from `from` back to 1 through a child UIScale, so layouts never jump
function UI.Pop(target, from, motion)
	local s = target:FindFirstChild("PopScale") or new("UIScale", { Name = "PopScale", Parent = target })
	if GuiService.ReducedMotionEnabled then s.Scale = 1 return end
	s.Scale = from
	UI.Tween(s, motion or "press", { Scale = 1 })
end

local sounds = {}
function UI.Sound(name, pitch)
	local id = Config.Sounds[name]
	if not id or id == "" or not Store.data.settings.sfx then return end
	local s = sounds[name] or new("Sound", { Name = "Fidget" .. name, SoundId = id, Volume = 0.45, Parent = SoundService })
	sounds[name] = s
	s.PlaybackSpeed = pitch or 1
	SoundService:PlayLocalSound(s)
end

---------------------------------------------------------------- root
local function screen(name, order)
	return new("ScreenGui", { Name = name, ResetOnSpawn = false, DisplayOrder = order, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
end
local function scaledRoot(gui)
	local root = new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	local scale = new("UIScale", { Name = "DeviceScale", Parent = root })
	local function fit()
		local s = gui.AbsoluteSize
		if s.X < 1 then return end
		scale.Scale = math.clamp(math.min(s.X / 1280, s.Y / 660), 0.6, 1.6)
		root.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return root
end
UI.Hud = scaledRoot(screen("FidgetHud", 1)) -- 1 = HUD, 5 = panels, 10 = reveals and toasts
UI.Layer = scaledRoot(screen("FidgetPanels", 5))
UI.Top = scaledRoot(screen("FidgetTop", 10))

---------------------------------------------------------------- widgets
function UI.Label(props)
	local size = props.MaxSize or 26
	props.MaxSize = nil
	local l = new("TextLabel", { BackgroundTransparency = 1, FontFace = FONT, TextScaled = true, TextColor3 = UI.Ink, Text = "" },
		{ new("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = math.min(12, size) }) })
	for k, v in props do if k ~= "Parent" then l[k] = v end end
	l.Parent = props.Parent
	return l
end

-- white text with a dark outline, readable on any color
function UI.Bright(props)
	props.TextColor3 = props.TextColor3 or UI.White
	local size = props.MaxSize
	local l = UI.Label(props)
	new("UIStroke", { Color = UI.Line, Thickness = size and size >= 34 and 4 or 3, Parent = l })
	return l
end

function UI.Icon(name, props)
	local id = Config.Icons[name]
	local i
	if id and id ~= "" then
		i = new("ImageLabel", { BackgroundTransparency = 1, Image = id, ScaleType = Enum.ScaleType.Fit })
	else
		i = new("TextLabel", { BackgroundTransparency = 1, Text = Config.Emoji[name] or "❔", TextScaled = true, FontFace = FONT, TextColor3 = UI.White })
	end
	i.Name = "Icon"
	for k, v in props or {} do if k ~= "Parent" then i[k] = v end end
	i.Parent = props and props.Parent
	return i
end

local function shade(c) return c:Lerp(Color3.new(0, 0, 0), 0.28) end

-- returns the button; call UI.Set(button, text, color) to change it later
function UI.Button(props)
	local color, text, max = props.Color or UI.Pink, props.Text or "", props.MaxSize or 26
	local onClick = props.OnClick
	props.Color, props.Text, props.MaxSize, props.OnClick = nil, nil, nil, nil
	local b = new("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = color, Size = UDim2.fromOffset(160, 74) }, { UI.Corner(18), UI.Stroke(UI.Line, 4) })
	for k, v in props do if k ~= "Parent" then b[k] = v end end
	-- raised bottom edge makes it look pressable
	new("Frame", { Name = "Edge", Parent = b, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 12), BackgroundColor3 = shade(color), BorderSizePixel = 0, ZIndex = 0 }, { UI.Corner(16) })
	UI.Gloss(b)
	local label = UI.Bright({ Name = "Label", Parent = b, Text = text, MaxSize = max, Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 1, -16), ZIndex = 2 })
	label.TextWrapped = true
	b.Parent = props.Parent
	b.Activated:Connect(function()
		UI.Pop(b, 0.92)
		UI.Sound("Click", 1.2)
		if onClick then onClick() end
	end)
	return b
end

function UI.Set(b, text, color)
	if text and b.Label.Text ~= text then b.Label.Text = text end
	if color and b.BackgroundColor3 ~= color then
		b.BackgroundColor3 = color
		b.Edge.BackgroundColor3 = shade(color)
	end
end

function UI.Card(props)
	local f = new("Frame", { BackgroundColor3 = UI.White }, { UI.Corner(18), UI.Stroke(UI.Line, 3) })
	for k, v in props do if k ~= "Parent" then f[k] = v end end
	f.Parent = props.Parent
	return f
end

function UI.Bar(props)
	local color = props.Color or UI.Green
	props.Color = nil
	local f = new("Frame", { BackgroundColor3 = UI.Ink:Lerp(UI.White, 0.75), ClipsDescendants = true }, { UI.Corner(12), UI.Stroke(UI.Line, 3) })
	for k, v in props do if k ~= "Parent" then f[k] = v end end
	new("Frame", { Name = "Fill", Parent = f, Size = UDim2.fromScale(0, 1), BackgroundColor3 = color }, { UI.Corner(12) })
	UI.Gloss(f.Fill, 8, 0.4)
	UI.Bright({ Name = "Label", Parent = f, Size = UDim2.new(1, 0, 1, -2), Position = UDim2.fromOffset(0, 1), MaxSize = 22, ZIndex = 2 })
	f.Parent = props.Parent
	return f
end
function UI.SetBar(bar, value, text)
	UI.Tween(bar.Fill, "bar", { Size = UDim2.fromScale(math.clamp(value, 0, 1), 1) })
	bar.Label.Text = text
end

function UI.Scroll(props, layout)
	local s = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, ScrollBarImageColor3 = UI.Purple,
		ScrollingDirection = Enum.ScrollingDirection.Y, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, { UI.Pad(6, 6), layout })
	for k, v in props do if k ~= "Parent" then s[k] = v end end
	s.Parent = props.Parent
	return s
end
function UI.List(gap, horizontal)
	return new("UIListLayout", { Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical })
end
function UI.Grid(w, h, gap)
	return new("UIGridLayout", { CellSize = UDim2.fromOffset(w, h), CellPadding = UDim2.fromOffset(gap or 12, gap or 12), SortOrder = Enum.SortOrder.LayoutOrder })
end
function UI.Clear(parent)
	for _, c in parent:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
end

-- 3D picture of a toy; returns the ViewportFrame and its model
function UI.Toy(parent, toy, props)
	local vp = new("ViewportFrame", { Name = "Toy", BackgroundTransparency = 1, Ambient = Color3.fromRGB(190, 180, 200), LightColor = UI.White, LightDirection = Vector3.new(0.6, -1.2, 1) })
	for k, v in props or {} do vp[k] = v end
	local model = ToyBuilder.Build(toy, true)
	model.Parent = vp
	local reach = toy.kind == "spinner" and 4 or toy.kind == "orb" and 3.1 or toy.kind == "pet" and 3 or 2.5
	local cam = new("Camera", { FieldOfView = 30, Parent = vp })
	local from = toy.kind == "spinner" and Vector3.new(-1, 0.25, -0.35) or Vector3.new(0.35, 0.45, -1)
	cam.CFrame = CFrame.lookAt(from.Unit * reach * 2.1, Vector3.zero)
	vp.CurrentCamera = cam
	vp.Parent = parent
	return vp, model
end

---------------------------------------------------------------- panels (one open at a time)
local panels, current = {}, nil
local dim = new("Frame", { Name = "Dim", Parent = UI.Layer, Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.Ink, BackgroundTransparency = 0.6, Visible = false, Active = false })

function UI.Panel(name, title, icon, color)
	local f = new("Frame", { Name = name, Parent = UI.Layer, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -24, 1, -16),
		BackgroundColor3 = UI.Cream, Visible = false, ZIndex = 5, Active = true },
		{ UI.Corner(26), UI.Stroke(UI.Line, 7), new("UISizeConstraint", { MaxSize = Vector2.new(980, 600) }) })
	local head = new("Frame", { Name = "Head", Parent = f, Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = color }, { UI.Corner(26) })
	new("Frame", { Name = "Square", Parent = head, Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = color, BorderSizePixel = 0 })
	new("Frame", { Name = "Shine", Parent = head, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 26), BackgroundColor3 = UI.White, BackgroundTransparency = 0.76, BorderSizePixel = 0 }, { UI.Corner(13) })
	new("Frame", { Name = "Line", Parent = head, Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = UI.Line, BorderSizePixel = 0 })
	UI.Icon(icon, { Parent = head, Position = UDim2.fromOffset(18, 10), Size = UDim2.fromOffset(64, 64), ZIndex = 2 })
	UI.Bright({ Name = "Title", Parent = head, Position = UDim2.fromOffset(94, 16), Size = UDim2.new(1, -370, 0, 52), Text = title, MaxSize = 42, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2 })
	-- the HUD is hidden behind menus, so every menu shows the money itself
	local coins = UI.Bright({ Name = "Coins", Parent = head, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -96, 0, 22), Size = UDim2.fromOffset(170, 40), MaxSize = 32, TextColor3 = Color3.fromRGB(255, 225, 90), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 2 })
	local close = UI.Button({ Name = "Close", Parent = head, Text = "X", MaxSize = 34, Color = UI.Red, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 5), Size = UDim2.fromOffset(74, 74), ZIndex = 3,
		OnClick = function() UI.Open(nil) end })
	local body = new("Frame", { Name = "Body", Parent = f, BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 94), Size = UDim2.new(1, -32, 1, -106) })
	local panel = { frame = f, body = body, title = head.Title, coins = coins, close = close, name = name, refresh = function() end }
	panels[name] = panel
	return panel
end

function UI.Open(name, ...)
	if current and current ~= name then
		local old = panels[current]
		old.frame.Visible = false
		if old.closed then old.closed() end
	end
	current = name
	dim.Visible = name ~= nil
	UI.Hud.Visible = name == nil
	local p = name and panels[name]
	if not p then
		GuiService.SelectedObject = nil
		return
	end
	if p.opened then p.opened(...) end
	p.coins.Text = Config.Emoji.coin .. Economy.Format(Store.data.coins)
	p.refresh(Store.data)
	p.frame.Visible = true
	UI.Pop(p.frame, 0.86, "open")
	if UserInputService:GetLastInputType().Name:find("Gamepad") then GuiService.SelectedObject = p.close end
end
function UI.Toggle(name)
	if current == name then UI.Open(nil) else UI.Open(name) end
end
function UI.Current() return current end
function UI.Refresh()
	local p = current and panels[current]
	if not p then return end
	p.coins.Text = Config.Emoji.coin .. Economy.Format(Store.data.coins)
	p.refresh(Store.data)
end

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.ButtonB and current then UI.Open(nil) end
end)

---------------------------------------------------------------- toasts
local toastBox = new("Frame", { Name = "Toasts", Parent = UI.Top, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 136), Size = UDim2.fromOffset(620, 200) },
	{ new("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }) })
local toastCount = 0
function UI.Toast(text, color)
	local live = {}
	for _, c in toastBox:GetChildren() do
		if c:IsA("TextLabel") then
			if c.Text == text then c:Destroy() else table.insert(live, c) end -- repeats replace, not stack
		end
	end
	table.sort(live, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
	if #live > 2 then live[1]:Destroy() end
	toastCount += 1
	local l = new("TextLabel", { Parent = toastBox, LayoutOrder = toastCount, Text = text, FontFace = FONT, TextSize = 26, TextColor3 = UI.White, BackgroundColor3 = color or UI.Ink,
		AutomaticSize = Enum.AutomaticSize.XY, TextWrapped = true }, { UI.Corner(18), UI.Pad(20, 10), UI.Stroke(UI.White, 3), new("UISizeConstraint", { MaxSize = Vector2.new(620, 120) }) })
	new("UIStroke", { Color = UI.Line, Thickness = 3, Parent = l })
	UI.Pop(l, 0.7, "open")
	task.delay(2.8, l.Destroy, l)
end

-- colored paper falling over the whole screen
function UI.Confetti(color, amount)
	if GuiService.ReducedMotionEnabled or not Store.data.settings.effects then return end
	for i = 1, amount do
		local bit = new("Frame", { Parent = UI.Top, Size = UDim2.fromOffset(math.random(12, 22), math.random(18, 32)), Position = UDim2.new(math.random(), 0, 0, -40), Rotation = math.random(0, 360),
			BackgroundColor3 = i % 3 == 0 and UI.White or i % 3 == 1 and color or Color3.fromHSV(math.random(), 0.6, 1), BorderSizePixel = 0, ZIndex = 30 })
		local time = 1.4 + math.random() * 1.4
		TweenService:Create(bit, TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { Position = UDim2.new(bit.Position.X.Scale + (math.random() - 0.5) * 0.25, 0, 1, 40), Rotation = bit.Rotation + math.random(-500, 500) }):Play()
		task.delay(time, bit.Destroy, bit)
	end
end

-- a small question at the top of the screen; goes away by itself
local question = nil
function UI.Question(text, yes, seconds, onYes)
	if question then question:Destroy() end
	local f = new("Frame", { Name = "Question", Parent = UI.Top, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = UDim2.fromOffset(620, 92), BackgroundColor3 = UI.Cream, ZIndex = 15 }, { UI.Corner(20), UI.Stroke(UI.Line, 4) })
	question = f
	UI.Label({ Parent = f, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -290, 1, -24), Text = text, TextWrapped = true, MaxSize = 26, ZIndex = 16 })
	UI.Button({ Parent = f, Text = yes, Color = UI.Green, Position = UDim2.new(1, -262, 0, 7), Size = UDim2.fromOffset(166, 78), ZIndex = 16, OnClick = function() f:Destroy(); onYes() end })
	UI.Button({ Parent = f, Text = "X", Color = UI.Red, Position = UDim2.new(1, -86, 0, 7), Size = UDim2.fromOffset(78, 78), ZIndex = 16, OnClick = function() f:Destroy() end })
	UI.Pop(f, 0.8, "open")
	UI.Sound("Coin")
	task.delay(seconds, f.Destroy, f)
end

-- runs a request and reports failure; returns the result when it worked
function UI.Ask(action, args)
	local ok, res = Store.Ask(action, args)
	if ok then return res == nil and true or res end
	UI.Toast(tostring(res or "That didn't work"), UI.Red)
	return nil
end

return UI
