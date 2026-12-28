-- Fidget Factory client entry point: HUD, guide arrow, messages from the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local Net = Shared:WaitForChild("Net")
local Store = require(script:WaitForChild("Store"))
local UI = require(script:WaitForChild("UI"))
local Panels = require(script:WaitForChild("Panels"))
local ToyPlay = require(script:WaitForChild("ToyPlay"))
-- decoration: if one of these ever breaks, the game itself keeps working
local function extra(name, ...)
	local args = table.pack(...)
	task.spawn(function()
		local ok, why = pcall(function() require(script:WaitForChild(name)).Start(table.unpack(args)) end)
		if not ok then warn("[FidgetFactory] " .. name .. " stopped: " .. tostring(why)) end
	end)
end

local player = Players.LocalPlayer
local new = UI.New
local hud = UI.Hud

---------------------------------------------------------------- make room among Roblox's own interface
-- The player list would cover the right-hand buttons; the "This Server" board shows the same thing.
task.spawn(function()
	for _ = 1, 10 do -- can fail in the first moments after joining
		if pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) end) then break end
		task.wait(0.5)
	end
end)
-- The chat starts top left, over the menu buttons. Phones keep it closed, and need that corner to walk.
task.spawn(function()
	local chat = TextChatService:WaitForChild("ChatWindowConfiguration", 10)
	if not chat or UserInputService.TouchEnabled then return end
	chat.VerticalAlignment = Enum.VerticalAlignment.Bottom
	chat.HeightScale, chat.WidthScale = 0.6, 0.8
end)

---------------------------------------------------------------- top: coins, income, guide
local pill = new("Frame", { Name = "Coins", Parent = hud, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(300, 66), BackgroundColor3 = UI.Cream }, { UI.Corner(33), UI.Stroke(UI.Line, 5) })
UI.Gloss(pill, 28)
UI.Icon("coin", { Parent = pill, Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(54, 54) })
local coinLabel = UI.Label({ Parent = pill, Position = UDim2.fromOffset(70, 4), Size = UDim2.new(1, -84, 0, 36), Text = "0", MaxSize = 36, TextXAlignment = Enum.TextXAlignment.Left })
local rateLabel = UI.Label({ Parent = pill, Position = UDim2.fromOffset(70, 38), Size = UDim2.new(1, -84, 0, 23), MaxSize = 21, TextColor3 = UI.Green, TextXAlignment = Enum.TextXAlignment.Left })
local guide = UI.Bright({ Name = "Guide", Parent = hud, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.fromOffset(620, 40), MaxSize = 30, TextColor3 = Color3.fromRGB(255, 232, 110) })

---------------------------------------------------------------- side buttons
local badges = {}
local function hudButton(parent, order, name, icon, color, onClick)
	local b = UI.Button({ Name = name, Parent = parent, LayoutOrder = order, Color = color, OnClick = onClick })
	b.Label.Position, b.Label.Size = UDim2.new(0, 2, 1, -34), UDim2.new(1, -4, 0, 28)
	b.Label.UITextSizeConstraint.MaxTextSize = 21
	b.Label.Text = name
	UI.Icon(icon, { Parent = b, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(52, 52), ZIndex = 1 })
	badges[name] = new("TextLabel", { Name = "Badge", Parent = b, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = UI.Red, Text = "!", TextColor3 = UI.White, FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"), TextSize = 24, Visible = false, ZIndex = 5 }, { UI.Corner(15), UI.Stroke(UI.White, 3) })
	return b
end
local left = new("Frame", { Name = "Left", Parent = hud, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.4, 0), Size = UDim2.fromOffset(194, 392) }, { UI.Grid(90, 90, 10) })
for i, b in {
	{ "Toys", "toys", UI.Pink, "toys" }, { "Factory", "factory", UI.Orange, "factory" },
	{ "Upgrade", "upgrade", UI.Green, "upgrades" }, { "Rebirth", "rebirth", UI.Blue, "rebirth" },
	{ "Goals", "trophy", UI.Purple, "goals" }, { "Gift", "gift", UI.Red, "gift" },
	{ "Book", "book", UI.Blue, "book" }, { "Settings", "settings", UI.Grey, "settings" },
} do
	hudButton(left, i, b[1], b[2], b[3], function() UI.Toggle(b[4]) end)
end
local right = new("Frame", { Name = "Right", Parent = hud, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 96), Size = UDim2.fromOffset(194, 290) }, { UI.Grid(90, 90, 10) })
hudButton(right, 3, "Pets", "pet", UI.Green, function() UI.Toggle("pets") end)
hudButton(right, 4, "Free", "clock", UI.Red, function() UI.Toggle("free") end)
hudButton(right, 1, "Orders", "gift", UI.Purple, function() UI.Toggle("orders") end)
hudButton(right, 5, "Trade", "toys", UI.Blue, function() UI.Toggle("trade") end)
hudButton(right, 2, "Shops", "shop", UI.Pink, function() UI.Ask("Travel", { to = "shops" }) end)
hudButton(right, 6, "Home", "home", UI.Orange, function() UI.Ask("Travel", { to = "home" }) end)

---------------------------------------------------------------- event banner + combo
local banner = new("Frame", { Name = "Event", Parent = hud, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(350, 78), Visible = false }, { UI.Corner(18), UI.Stroke(UI.Line, 5) })
UI.Gloss(banner)
local bannerText = UI.Bright({ Parent = banner, Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -24, 0, 36), MaxSize = 29 })
local bannerSub = UI.Bright({ Parent = banner, Position = UDim2.fromOffset(12, 40), Size = UDim2.new(1, -24, 0, 30), MaxSize = 21 })
local meter = UI.Bar({ Name = "Party", Parent = hud, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 40), Size = UDim2.fromOffset(300, 40), Color = UI.Pink })
local combo = UI.Bright({ Name = "Combo", Parent = hud, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -110), Size = UDim2.fromOffset(300, 52), MaxSize = 44, Visible = false })
local comboToken = 0

local function popCoins(amount)
	if UI.Hud.Visible == false then return end
	local l = UI.Bright({ Parent = hud, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.random(-120, 120), 0.62, math.random(-20, 20)), Size = UDim2.fromOffset(200, 44), Text = "+" .. Economy.Format(amount), MaxSize = 36, TextColor3 = Color3.fromRGB(255, 220, 70) })
	UI.Tween(l, "float", { Position = l.Position - UDim2.fromOffset(0, 110), TextTransparency = 1 })
	UI.Tween(l.UIStroke, "float", { Transparency = 1 })
	task.delay(0.95, l.Destroy, l)
end

---------------------------------------------------------------- guide: one clear next step, with an arrow
local beam, endPart = nil, nil
local function pointAt(position)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not position or not root then
		if beam then beam.Enabled = false end
		return
	end
	if not beam then
		endPart = new("Part", { Name = "GuideTarget", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one, Parent = workspace }, { new("Attachment", { Name = "End" }) })
		beam = new("Beam", { Name = "Guide", FaceCamera = true, Width0 = 1.2, Width1 = 1.2, Segments = 1, LightEmission = 0.6, LightInfluence = 0, Color = ColorSequence.new(Color3.fromRGB(255, 220, 70), UI.Pink),
			Transparency = NumberSequence.new(0.25), Attachment1 = endPart.End, Parent = endPart })
	end
	local a = root:FindFirstChild("GuideStart") or new("Attachment", { Name = "GuideStart", Position = Vector3.new(0, -1.5, 0), Parent = root })
	beam.Attachment0 = a
	endPart.CFrame = CFrame.new(position)
	beam.Enabled = true
end

local function shopAt(id) return Config.ShopCFrame(id).Position + Vector3.new(0, 3, 4) end
local function nextStep(data)
	local s = data.stats
	if s.made == 0 then return "Mix your first slime at the Mixing Table!", shopAt("mix") end
	if #data.lines == 1 and Economy.Income(data) == 0 then
		if #data.toys > 0 then return "Open Factory and put your toy in Line 1!" end
	end
	if s.plays < 10 then return ("Tap to play with your toy! %d/10"):format(s.plays) end
	if s.made < 3 then
		local dye = false
		for _, n in data.inv.dyes do if n > 0 then dye = true end end
		if not dye then return "Buy some dye at the Color Shop!", shopAt("color") end
		if data.coins < Config.Kinds.squishy.cost and (data.inv.glue < 1 or data.inv.activator < 1) then
			if data.inv.glue < 1 then return "Buy Glue for another slime!", shopAt("glue") end
			return "Buy Activator for another slime!", shopAt("activator")
		end
		return ("Mix more toys! %d/3"):format(s.made), shopAt("mix")
	end
	if s.levels == 0 then return "Open Factory and upgrade a machine!" end
	if s.sold == 0 and s.orders == 0 then return "Sell a spare toy at the Sell Stand!", shopAt("sell") end
	if s.orders == 0 then return "Open Orders and make a toy for a customer!" end
	if s.hatched == 0 and data.coins >= Config.Eggs.cozy.price then return "Open Pets and hatch your first egg!" end
	return nil
end

---------------------------------------------------------------- drawing
local function refreshHud(data)
	coinLabel.Text = Economy.Format(data.coins)
	local boost = Store.Boosts().income
	rateLabel.Text = ("+%s/s from factory"):format(Economy.FormatRate(Economy.Income(data, data.passes.double) * boost))
	badges.Goals.Visible = Panels.GoalsReady(data)
	badges.Gift.Visible = Panels.GiftReady(data)
	badges.Orders.Visible = Panels.OrderReady(data)
	badges.Free.Visible = Panels.FreeReady(data)
	badges.Rebirth.Visible = data.coins >= Economy.RebirthCost(data.rebirths)
	if Store.ready then
		local text, at = nextStep(data)
		guide.Text = text or ""
		pointAt(at)
	end
end
Store.OnChange(function(data)
	refreshHud(data)
	UI.Refresh()
end)

local music
local function refreshMusic()
	if Config.Sounds.Music == "" then return end
	music = music or new("Sound", { Name = "FidgetMusic", SoundId = Config.Sounds.Music, Looped = true, Volume = 0.25, Parent = SoundService })
	local on = Store.data.settings.music
	if on ~= music.IsPlaying then if on then music:Play() else music:Stop() end end
end

---------------------------------------------------------------- server messages
local on = {}
function on.State(state)
	Store.data, Store.at = state, os.clock()
	Store.ready = true
	refreshMusic()
	Store.Changed()
end
function on.Tick(coins, stats)
	Store.data.coins, Store.data.stats = coins, stats
	Store.Changed()
end
function on.Coins(coins, reward, count, stats)
	Store.data.coins, Store.data.stats = coins, stats
	refreshHud(Store.data)
	popCoins(reward)
	UI.Pop(pill, 1.06)
	comboToken += 1
	local mine = comboToken
	combo.Visible = count >= 3
	combo.Text = ("Combo x%d  +%d%%"):format(count, count * 2)
	combo.TextColor3 = Color3.fromHSV((0.14 - count / Config.COMBO_MAX * 0.2) % 1, 0.75, 1)
	if count >= 3 then UI.Pop(combo, 1.15) end
	task.delay(Config.COMBO_WINDOW, function() if comboToken == mine then combo.Visible = false end end)
end
function on.Open(id, line)
	if id == "mix" then UI.Open("mix")
	elseif id == "sell" then UI.Open("toys", "sell")
	elseif id == "orders" or id == "pets" then UI.Open(id)
	elseif id == "factory" then UI.Open("factory", line)
	else UI.Open("shop", id) end
end
on.Trade = Panels.Trade
function on.TradeAsk(id, name)
	UI.Question(name .. " wants to trade!", "Trade", Config.TRADE_TIMEOUT - 1, function() UI.Ask("TradeRequest", { id = id }) end)
end
function on.TradeCount(seconds) UI.Toast(("Trading in %d... change anything to stop"):format(seconds), UI.Purple) end
on.Fx = ToyPlay.OtherPlayed
on.Spin = ToyPlay.PushGiant
function on.Capsule(res)
	UI.Sound(res.gold and "Rare" or "Coin", 1.2)
	if res.gold then UI.Confetti(Config.Finishes.golden.color, 30) end
	UI.Toast((res.gold and "GOLDEN capsule! +%s%s" or "Capsule! +%s%s"):format(Config.Emoji.coin, Economy.Format(res.coins)) .. (res.potion and " and a " .. Config.Potions[res.potion].name .. "!" or ""), UI.Orange)
end
function on.Shout(text, color) UI.Toast(text, color:Lerp(UI.Ink, 0.35)) end
function on.Offline(coins, seconds)
	UI.Sound("Rare")
	UI.Toast(("Welcome back! Your factory made %s%s in %dh %dm."):format(Config.Emoji.coin, Economy.Format(coins), seconds // 3600, seconds % 3600 // 60), UI.Green)
end
Net.OnClientEvent:Connect(function(kind, ...)
	if on[kind] then on[kind](...) end
end)

Shared:GetAttributeChangedSignal("Event"):Connect(function()
	local e = Config.EventById[Store.Event() or ""]
	if e then
		UI.Sound("Rare")
		UI.Toast(e.name .. "! " .. e.text, e.color:Lerp(UI.Ink, 0.3))
	end
	Store.Changed()
end)

UserInputService.InputBegan:Connect(function(input, busy)
	if busy then return end
	local panel = ({ [Enum.KeyCode.T] = "toys", [Enum.KeyCode.F] = "factory", [Enum.KeyCode.U] = "upgrades", [Enum.KeyCode.G] = "goals" })[input.KeyCode]
	if panel then UI.Toggle(panel) end
end)

ToyPlay.Start()
extra("Customers")
extra("Showcase", workspace.World.Plots)
extra("Sky", workspace.World.Scenery)
task.spawn(function()
	while not Store.ready do -- the first State can arrive before this script is listening
		Store.Ask("Get")
		task.wait(1)
	end
end)
while true do
	local id, ends = Store.Event()
	local e = Config.EventById[id or ""]
	banner.Visible, meter.Visible = e ~= nil, e == nil
	local full = Shared:GetAttribute("Party") or 0
	UI.SetBar(meter, full, ("Party Meter %d%%"):format(full * 100))
	if e then
		banner.BackgroundColor3 = e.color
		bannerText.Text = ("%s  %ds"):format(e.name, math.max(0, math.ceil(ends - workspace:GetServerTimeNow())))
		bannerSub.Text = e.text
	end
	task.wait(0.5)
end
