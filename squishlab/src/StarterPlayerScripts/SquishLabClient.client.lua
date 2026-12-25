-- Squish Lab client (LocalScript: StarterPlayer.StarterPlayerScripts.SquishLabClient)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("SquishLab")
local Config = require(Shared:WaitForChild("Config"))
local ToyBuilder = require(Shared:WaitForChild("ToyBuilder"))
local Net = Shared:WaitForChild("Net")
local Ask = Shared:WaitForChild("Ask")

local state = { coins = 0, owned = { addins = {} }, inv = { glue = 0, activator = 0, dyes = {} }, toys = {} }
local design = { kind = "slime", opt = "Glossy", color = "bubblegum", addin = "none", name = "" }

---------------------------------------------------------------- theme + helpers
local FONT = Enum.Font.FredokaOne
local PINK = Color3.fromRGB(255, 110, 180)
local PURPLE = Color3.fromRGB(130, 90, 230)
local CREAM = Color3.fromRGB(255, 248, 252)
local INK = Color3.fromRGB(70, 45, 90)
local GREY = Color3.fromRGB(200, 190, 210)

local function mk(class, props, children)
	local i = Instance.new(class)
	for k, v in props or {} do
		if k ~= "Parent" then i[k] = v end
	end
	for _, c in children or {} do c.Parent = i end
	if props and props.Parent then i.Parent = props.Parent end
	return i
end
local function corner(r) return mk("UICorner", { CornerRadius = UDim.new(0, r or 12) }) end
local function stroke(c, t) return mk("UIStroke", { Color = c or INK, Thickness = t or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end

local function button(props)
	local b = mk("TextButton", {
		Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = PINK,
		AutoButtonColor = true, Text = "", Size = UDim2.fromOffset(100, 40),
	}, { corner(10), mk("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 10 }), mk("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }) })
	for k, v in props do
		if k ~= "Parent" then b[k] = v end
	end
	b.Parent = props.Parent
	b.MouseButton1Down:Connect(function()
		local s = b:FindFirstChildOfClass("UIScale") or mk("UIScale", { Parent = b })
		s.Scale = 0.92
		TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
	return b
end

local soundCache = {}
local function sfx(name, pitch)
	local id = Config.Sounds[name]
	if not id or id == "" then return end
	local s = soundCache[name]
	if not s then
		s = mk("Sound", { SoundId = id, Volume = 0.6, Parent = SoundService })
		soundCache[name] = s
	end
	s.PlaybackSpeed = pitch or 1
	SoundService:PlayLocalSound(s)
end

---------------------------------------------------------------- root gui
local gui = mk("ScreenGui", { Name = "SquishLabGui", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })

-- coins pill
local coinPill = mk("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(170, 44), BackgroundColor3 = CREAM }, { corner(22), stroke(PINK, 3) })
mk("TextLabel", { Parent = coinPill, BackgroundTransparency = 1, Size = UDim2.fromOffset(40, 44), Text = "🪙", TextScaled = true, Font = FONT })
local coinLabel = mk("TextLabel", { Parent = coinPill, BackgroundTransparency = 1, Position = UDim2.fromOffset(42, 4), Size = UDim2.new(1, -52, 1, -8), Text = "0", TextScaled = true, Font = FONT, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left })

local invLabel = mk("TextLabel", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.fromOffset(300, 24), BackgroundColor3 = INK, BackgroundTransparency = 0.25,
	TextColor3 = Color3.new(1, 1, 1), Font = FONT, TextScaled = true, Text = "" }, { corner(12), mk("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3) }) })
local function refreshInv()
	local dyes = 0
	for _, n in state.inv.dyes do dyes += n end
	invLabel.Text = ("🧴 Glue %d   ⚗️ Activator %d   🎨 Dyes %d"):format(state.inv.glue, state.inv.activator, dyes)
end

local function popCoins(amount)
	local lbl = mk("TextLabel", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Position = UDim2.new(0.5, 40 + math.random(-20, 20), 0, 50),
		Size = UDim2.fromOffset(80, 30), Text = "+" .. amount, Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 200, 40), TextStrokeTransparency = 0.3 })
	TweenService:Create(lbl, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = lbl.Position + UDim2.fromOffset(0, 40), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(0.85, function() lbl:Destroy() end)
	local s = coinPill:FindFirstChildOfClass("UIScale") or mk("UIScale", { Parent = coinPill })
	s.Scale = 1.12
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

-- toast
local toastLabel = mk("TextLabel", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 86), Size = UDim2.fromOffset(360, 36), BackgroundColor3 = INK,
	TextColor3 = Color3.new(1, 1, 1), Font = FONT, TextScaled = true, Visible = false, ZIndex = 50 }, { corner(12), mk("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }) })
local toastToken = 0
local function toast(text)
	toastToken += 1
	local my = toastToken
	toastLabel.Text = text
	toastLabel.Visible = true
	task.delay(2.2, function() if toastToken == my then toastLabel.Visible = false end end)
end

-- side buttons (left middle, clear of the mobile jump button)
local side = mk("Frame", { Parent = gui, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(110, 140) },
	{ mk("UIListLayout", { Padding = UDim.new(0, 10) }) })
local collBtn = button({ Parent = side, Text = "🧸 Toys", Size = UDim2.fromOffset(110, 60), BackgroundColor3 = PURPLE })
mk("UIStroke", { Parent = collBtn, Color = Color3.new(1, 1, 1), Thickness = 3 })

local function panel(title)
	local f = mk("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54), Size = UDim2.fromScale(0.92, 0.8), BackgroundColor3 = CREAM, Visible = false, ZIndex = 5 },
		{ corner(18), stroke(PINK, 4), mk("UISizeConstraint", { MaxSize = Vector2.new(760, 470) }) })
	mk("TextLabel", { Parent = f, BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 6), Size = UDim2.new(1, -80, 0, 36), Text = title, Font = FONT, TextScaled = true, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
	local close = button({ Parent = f, Text = "X", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = Color3.fromRGB(240, 90, 110), ZIndex = 6 })
	close.Activated:Connect(function() f.Visible = false end)
	return f
end

local makerPanel = panel("Mixing Table")
local collPanel = panel("My Toys")
local shopPanel = panel("Shop")
local allPanels = { makerPanel, collPanel, shopPanel }
local function showOnly(f)
	for _, p in allPanels do p.Visible = (p == f) end
end

---------------------------------------------------------------- viewport preview helper
local function viewportOf(parent, toy, props)
	local vp = mk("ViewportFrame", { Parent = parent, BackgroundTransparency = 1, Ambient = Color3.fromRGB(200, 190, 210), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -2, -1.5) })
	for k, v in props or {} do vp[k] = v end
	local cam = mk("Camera", { FieldOfView = 40, Parent = vp })
	vp.CurrentCamera = cam
	local model = ToyBuilder.Build(toy)
	model.Parent = vp
	local _, size = model:GetBoundingBox()
	local dist = size.Magnitude * 1.5 + 1
	local yaw = (toy.kind == "spinner") and math.rad(90) or 0
	model:PivotTo(CFrame.Angles(0, yaw, 0))
	cam.CFrame = CFrame.lookAt(Vector3.new(0, dist * 0.45, -dist), Vector3.zero)
	return vp, model
end

---------------------------------------------------------------- maker panel
local preview = mk("Frame", { Parent = makerPanel, Position = UDim2.new(0, 14, 0, 48), Size = UDim2.new(0.42, -14, 1, -62), BackgroundColor3 = Color3.fromRGB(255, 230, 244), ZIndex = 6 }, { corner(14) })
local makeBtn = button({ Parent = preview, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, 50), Text = "Make it!", BackgroundColor3 = Color3.fromRGB(90, 200, 120), ZIndex = 8 })
local nameBox = mk("TextBox", { Parent = preview, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -68), Size = UDim2.new(1, -20, 0, 36), PlaceholderText = "Name your toy...",
	Text = "", ClearTextOnFocus = false, Font = FONT, TextScaled = true, TextColor3 = INK, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 8 }, { corner(10), stroke(GREY, 2), mk("UITextSizeConstraint", { MaxTextSize = 20 }) })
local vpHolder = mk("Frame", { Parent = preview, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -112), ZIndex = 7 })
local previewModel, previewSpin = nil, 0

local optionsScroll = mk("ScrollingFrame", { Parent = makerPanel, Position = UDim2.new(0.42, 10, 0, 48), Size = UDim2.new(0.58, -24, 1, -62), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 6 },
	{ mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })

local order = 0
local function section(title)
	order += 1
	mk("TextLabel", { Parent = optionsScroll, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 24), Text = title, Font = FONT, TextScaled = true, TextColor3 = PURPLE, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
	order += 1
	return mk("Frame", { Parent = optionsScroll, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 6 },
		{ mk("UIGridLayout", { CellSize = UDim2.fromOffset(96, 40), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
end
local kindRow = section("1. Pick a toy (slime needs Glue + Activator)")
local optRow = section("2. Style")
local colorRow = section("3. Color (uses 1 dye)")
colorRow.UIGridLayout.CellSize = UDim2.fromOffset(60, 46)
local addinRow = section("4. Add-ins")

local pendingBuy = { key = nil, t = 0 }
local refreshMaker -- forward

local function tryUnlock(what, item, onDone)
	local key = what .. item.id
	if pendingBuy.key == key and os.clock() - pendingBuy.t < 3 then
		pendingBuy.key = nil
		local ok, err = Ask:InvokeServer("Buy", { what = what, id = item.id })
		if ok then
			sfx("Coin", 1.2)
			toast("Unlocked " .. item.name .. "!")
			onDone()
		else
			toast(err or "Can't unlock")
		end
	else
		pendingBuy.key, pendingBuy.t = key, os.clock()
		toast(("Tap again to unlock %s for %d coins"):format(item.name, item.price))
	end
end

local function clearRow(row)
	for _, c in row:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
end

local function rebuildPreview()
	if previewModel then previewModel.Parent:Destroy() end
	local vp
	vp, previewModel = viewportOf(vpHolder, design, { Size = UDim2.fromScale(1, 1), ZIndex = 7 })
	local kind = Config.Kinds[design.kind]
	makeBtn.Text = design.kind == "slime" and "Mix! (Glue + Activator + Dye)" or ("Make! 🪙%d + Dye"):format(kind.cost)
	-- tap preview to squish it
	local hit = mk("TextButton", { Parent = vp, BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 8 })
	hit.Activated:Connect(function()
		local m = previewModel and previewModel.PrimaryPart and previewModel.PrimaryPart:FindFirstChild("Squish")
		if m then
			m.Scale = Vector3.new(1.3, 0.6, 1.3)
			TweenService:Create(m, TweenInfo.new(0.7, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Scale = Vector3.one }):Play()
		else
			previewSpin += 25
		end
		sfx("Squish", 1 + math.random() * 0.2)
	end)
end

refreshMaker = function()
	clearRow(kindRow); clearRow(optRow); clearRow(colorRow); clearRow(addinRow)
	for i, k in Config.KindOrder do
		local kind = Config.Kinds[k]
		local b = button({ Parent = kindRow, LayoutOrder = i, Text = kind.name, BackgroundColor3 = design.kind == k and PINK or GREY, ZIndex = 7 })
		b.Activated:Connect(function()
			if design.kind == k then return end
			design.kind, design.opt = k, kind.options[1]
			if not Config.AddInById[design.addin].kinds[k] then design.addin = "none" end
			refreshMaker()
		end)
	end
	for i, o in Config.Kinds[design.kind].options do
		local b = button({ Parent = optRow, LayoutOrder = i, Text = o, BackgroundColor3 = design.opt == o and PURPLE or GREY, ZIndex = 7 })
		b.Activated:Connect(function() design.opt = o; refreshMaker() end)
	end
	for i, c in Config.Colors do
		local have = state.inv.dyes[c.id] or 0
		local b = button({ Parent = colorRow, LayoutOrder = i, Text = "x" .. have, BackgroundColor3 = c.color, ZIndex = 7,
			TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.2, TextTransparency = have > 0 and 0 or 0.4 })
		if have == 0 then b.BackgroundTransparency = 0.55 end
		if design.color == c.id then stroke(INK, 4).Parent = b end
		b.Activated:Connect(function()
			design.color = c.id
			if have == 0 then toast("Buy " .. c.name .. " dye at the Color Shop") end
			refreshMaker()
		end)
	end
	local n = 0
	for _, a in Config.AddIns do
		if a.kinds[design.kind] then
			n += 1
			local owned = a.price == 0 or state.owned.addins[a.id]
			local b = button({ Parent = addinRow, LayoutOrder = n, Text = owned and a.name or ("🔒 " .. a.name .. " " .. a.price), ZIndex = 7,
				BackgroundColor3 = design.addin == a.id and PINK or (owned and GREY or Color3.fromRGB(170, 160, 180)) })
			b.Activated:Connect(function()
				if owned then design.addin = a.id; refreshMaker()
				else tryUnlock("addin", a, function() design.addin = a.id end) end
			end)
		end
	end
	rebuildPreview()
end

local making = false
makeBtn.Activated:Connect(function()
	if making then return end
	making = true
	design.name = nameBox.Text
	local ok, res = Ask:InvokeServer("Make", design)
	making = false
	if ok then
		sfx("Make")
		toast("Made it! Tap to play, then sell it at the Sell Stand.")
		nameBox.Text = ""
		makerPanel.Visible = false
	else
		toast(res or "Couldn't make that")
	end
end)

---------------------------------------------------------------- collection panel
local collScroll = mk("ScrollingFrame", { Parent = collPanel, Position = UDim2.fromOffset(14, 48), Size = UDim2.new(1, -28, 1, -62), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 6 },
	{ mk("UIGridLayout", { CellSize = UDim2.fromOffset(130, 170), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })
local emptyLabel = mk("TextLabel", { Parent = collPanel, BackgroundTransparency = 1, Position = UDim2.fromScale(0.1, 0.4), Size = UDim2.fromScale(0.8, 0.15), ZIndex = 6,
	Text = "No toys yet! Open the Toy Maker to make your first one.", Font = FONT, TextScaled = true, TextColor3 = GREY })

local pendingRecycle = { id = nil, t = 0 }
local sellMode = false
local collTitle = collPanel:FindFirstChildOfClass("TextLabel")
local function refreshCollection()
	collTitle.Text = sellMode and "Sell Stand: tap Sell twice" or "My Toys"
	for _, c in collScroll:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	emptyLabel.Visible = #state.toys == 0
	for i, toy in state.toys do
		local card = mk("Frame", { Parent = collScroll, LayoutOrder = -i, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6 }, { corner(14), stroke(GREY, 2) })
		viewportOf(card, toy, { Size = UDim2.new(1, 0, 0, 90), ZIndex = 7 })
		mk("TextLabel", { Parent = card, BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 90), Size = UDim2.new(1, -12, 0, 26), Text = toy.name, Font = FONT, TextScaled = true, TextColor3 = INK, ZIndex = 7 })
		local action = button({ Parent = card, Position = UDim2.fromOffset(6, 122), Size = UDim2.new(1, -12, 0, 40), ZIndex = 7,
			Text = sellMode and ("Sell 🪙" .. Config.SellValue(toy)) or "Play",
			BackgroundColor3 = sellMode and Color3.fromRGB(255, 170, 60) or Color3.fromRGB(90, 200, 120) })
		action.Activated:Connect(function()
			if not sellMode then
				local ok, err = Ask:InvokeServer("Equip", { id = toy.id })
				if ok then collPanel.Visible = false else toast(err or "Couldn't equip") end
			elseif pendingRecycle.id == toy.id and os.clock() - pendingRecycle.t < 3 then
				pendingRecycle.id = nil
				local ok, res = Ask:InvokeServer("Sell", { id = toy.id })
				if ok then sfx("Coin"); popCoins(res); toast(("Sold %s for %d coins!"):format(toy.name, res))
				else toast(res or "Couldn't sell") end
			else
				pendingRecycle.id, pendingRecycle.t = toy.id, os.clock()
				toast(("Tap Sell again to sell %s"):format(toy.name))
			end
		end)
	end
end

---------------------------------------------------------------- shop panel
local shopScroll = mk("ScrollingFrame", { Parent = shopPanel, Position = UDim2.fromOffset(14, 48), Size = UDim2.new(1, -28, 1, -62), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 6 },
	{ mk("UIGridLayout", { CellSize = UDim2.fromOffset(150, 150), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })
local shopTitle = shopPanel:FindFirstChildOfClass("TextLabel")
local currentShop = nil

local function refreshShop()
	for _, c in shopScroll:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local items = {}
	if currentShop == "color" then
		shopTitle.Text = "🎨 Color Shop"
		for _, c in Config.Colors do
			table.insert(items, { what = "dye", id = c.id, name = c.name .. " Dye", price = c.price, color = c.color, have = state.inv.dyes[c.id] or 0 })
		end
	else
		local ing = Config.Ingredients[currentShop]
		shopTitle.Text = ing.icon .. " " .. ing.name .. " Shop"
		table.insert(items, { what = "ingredient", id = currentShop, name = ing.name, price = ing.price, color = Color3.fromRGB(230, 240, 255), have = state.inv[currentShop], icon = ing.icon })
	end
	for i, it in items do
		local card = mk("Frame", { Parent = shopScroll, LayoutOrder = i, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6 }, { corner(14), stroke(GREY, 2) })
		local bottle = mk("Frame", { Parent = card, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(40, 50), BackgroundColor3 = it.color, ZIndex = 7 }, { corner(10), stroke(INK, 2) })
		if it.icon then mk("TextLabel", { Parent = bottle, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = it.icon, TextScaled = true, ZIndex = 8 }) end
		mk("TextLabel", { Parent = card, BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 60), Size = UDim2.new(1, -8, 0, 22), Text = ("%s (have %d)"):format(it.name, it.have), Font = FONT, TextScaled = true, TextColor3 = INK, ZIndex = 7 })
		for j, qty in { 1, 5 } do
			local b = button({ Parent = card, Position = UDim2.new((j - 1) * 0.5, j == 1 and 6 or 3, 0, 92), Size = UDim2.new(0.5, -9, 0, 48), ZIndex = 7,
				Text = ("x%d\n🪙%d"):format(qty, it.price * qty), BackgroundColor3 = j == 1 and PURPLE or PINK })
			b.Activated:Connect(function()
				local ok, err = Ask:InvokeServer("Buy", { what = it.what, id = it.id, qty = qty })
				if ok then sfx("Coin", 1.2) else toast(err or "Can't buy") end
			end)
		end
	end
end

local function openShop(id)
	if id == "mix" then
		showOnly(makerPanel)
		refreshMaker()
	elseif id == "sell" then
		sellMode = true
		showOnly(collPanel)
		refreshCollection()
	else
		currentShop = id
		showOnly(shopPanel)
		refreshShop()
	end
end

collBtn.Activated:Connect(function()
	local open = not collPanel.Visible
	sellMode = false
	showOnly(open and collPanel or nil)
	if open then refreshCollection() end
end)

---------------------------------------------------------------- playing with toys
local spinners = {} -- [tool] = { weld, base, angle, speed }

local function toyParts(tool)
	local handle = tool:FindFirstChild("Handle")
	local weld = handle and handle:FindFirstChild("ToyWeld")
	local root = weld and weld.Part1
	return weld, root, root and root:FindFirstChild("Squish")
end

local function burst(root, n)
	local e = root and root:FindFirstChild("Burst")
	if e then e:Emit(n) end
end

local function squash(tool)
	local _, root, m = toyParts(tool)
	if not m then return end
	TweenService:Create(m, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = Vector3.new(1.35, 0.55, 1.35) }):Play()
	burst(root, 6)
end

local function release(tool, stretch)
	local _, root, m = toyParts(tool)
	if not m then return end
	if stretch then
		local t = TweenService:Create(m, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = Vector3.new(0.65, 1.9, 0.65) })
		t:Play()
		t.Completed:Connect(function()
			TweenService:Create(m, TweenInfo.new(0.9, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Scale = Vector3.one }):Play()
		end)
		burst(root, 10)
	else
		TweenService:Create(m, TweenInfo.new(0.7, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Scale = Vector3.one }):Play()
	end
end

local function spinBoost(tool, amount)
	local weld, root = toyParts(tool)
	if not weld then return end
	local s = spinners[tool]
	if not s then
		s = { weld = weld, base = weld.C0, angle = 0, speed = 0 }
		spinners[tool] = s
		tool.AncestryChanged:Connect(function() if not tool.Parent then spinners[tool] = nil end end)
	end
	s.speed = math.min(s.speed + amount, 70)
	burst(root, 3)
end

RunService.RenderStepped:Connect(function(dt)
	for tool, s in spinners do
		if s.speed > 0.05 then
			s.speed *= math.exp(-0.45 * dt)
			s.angle = (s.angle + s.speed * dt) % (math.pi * 2)
			s.weld.C0 = s.base * CFrame.Angles(s.angle, 0, 0)
		elseif s.speed > 0 then
			s.speed = 0
		end
	end
	if previewModel and makerPanel.Visible then
		local root = previewModel.PrimaryPart
		if design.kind == "spinner" then
			previewSpin = math.max(previewSpin * math.exp(-0.5 * dt), 2)
			previewModel:PivotTo(previewModel:GetPivot() * CFrame.Angles(previewSpin * dt, 0, 0))
		elseif root then
			previewModel:PivotTo(CFrame.Angles(0, dt * 0.8, 0) * previewModel:GetPivot())
		end
	end
end)

local lastSend = 0
local function hookTool(tool)
	if not tool:IsA("Tool") or not tool:GetAttribute("ToyId") or tool:GetAttribute("Hooked") then return end
	tool:SetAttribute("Hooked", true)
	local kind = tool:GetAttribute("Kind")
	local pressedAt = 0
	tool.Activated:Connect(function()
		pressedAt = os.clock()
		if kind == "spinner" then
			spinBoost(tool, 14)
			sfx("Spin", 0.9 + (spinners[tool] and spinners[tool].speed or 0) / 100)
		else
			squash(tool)
			sfx("Squish", 0.9 + math.random() * 0.3)
		end
		if os.clock() - lastSend >= Config.PLAY_COOLDOWN then
			lastSend = os.clock()
			Net:FireServer("Play")
		end
	end)
	tool.Deactivated:Connect(function()
		if kind ~= "spinner" then
			local stretch = kind == "slime" and os.clock() - pressedAt > 0.3
			if stretch then sfx("Stretch") end
			release(tool, stretch)
		end
	end)
end

local function hookCharacter(char)
	for _, c in char:GetChildren() do hookTool(c) end
	char.ChildAdded:Connect(hookTool)
end
if player.Character then hookCharacter(player.Character) end
player.CharacterAdded:Connect(hookCharacter)

---------------------------------------------------------------- network
Net.OnClientEvent:Connect(function(kind, a, b)
	if kind == "State" then
		state = a
		coinLabel.Text = tostring(state.coins)
		refreshInv()
		if makerPanel.Visible then refreshMaker() end
		if collPanel.Visible then refreshCollection() end
		if shopPanel.Visible then refreshShop() end
	elseif kind == "Coins" then
		state.coins = a
		coinLabel.Text = tostring(a)
		popCoins(b)
	elseif kind == "Open" then
		openShop(a)
	elseif kind == "Fx" then
		local char = a and a.Character
		local tool = char and char:FindFirstChildOfClass("Tool")
		if not tool then return end
		if b == "spinner" then
			spinBoost(tool, 14)
		else
			squash(tool)
			task.delay(0.12, release, tool, false)
		end
	end
end)

task.spawn(function() Ask:InvokeServer("Get", {}) end)
