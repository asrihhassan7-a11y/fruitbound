-- lune run tools/test_live   ->  the real server and client scripts playing together
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local process = require("@lune/process")
local Env = require("./env")
Env.fast = true

local passed, failed = 0, 0
local function check(name, ok, extra)
	if ok then passed += 1 else failed += 1; print("FAIL  " .. name .. (extra ~= nil and "  -> " .. tostring(extra) or "")) end
end

local slime = { kind = "slime", opt = "Glossy", color = "bubblegum", addin = "none" }
---------------------------------------------------------------- live session
local function session()
local Instance, CFrame = roblox.Instance, roblox.CFrame
local live = Env.new()
local lshared, lserver, main, client = Env.install(live.game, ".")
local Players = live.game:GetService("Players")
local STORE = "SquishLab_Players_v1_Studio"
local function newPlayer(id)
	local p = Instance.new("Player")
	p.Name = "Player" .. id
	p.UserId = id
	for _, n in { "Backpack", "PlayerGui" } do local c = Instance.new(n == "Backpack" and "Backpack" or "Folder"); c.Name = n; c.Parent = p end
	local char = Instance.new("Model")
	char.Name = p.Name
	for _, n in { "Head", "HumanoidRootPart" } do local r = Instance.new("Part"); r.Name = n; r.Parent = char; char.PrimaryPart = r end
	local hum = Instance.new("Humanoid")
	hum.Health = 100
	hum.Parent = char
	char.Parent = live.workspace
	p.Parent = Players
	p.Character = char
	return p
end
local function noErrors(when)
	for _, e in Env.errors do print("  script error: " .. e) end
	check("no script errors " .. when, #Env.errors == 0)
	table.clear(Env.errors)
end

live.run(main, "Main")
local me = newPlayer(101)
Env.player = me
Players.LocalPlayer = me
local cam = Instance.new("Camera")
cam.CFrame = CFrame.new(-62, 20, 6)
live.workspace.CurrentCamera = cam
local chat = Instance.new("ChatWindowConfiguration")
chat.Parent = live.game:GetService("TextChatService")
live.env.task.spawn(function() live.run(client, "Client") end)
Env.sig(Players, "PlayerAdded"):Fire(me)
task.wait(0.6)
noErrors("on join")

local Data = live.require(lserver.DataService)
local data = Data.Get(me)
check("data loaded", data ~= nil)
check("save locked while playing", Env.stores[STORE]["player_101"].lock ~= nil)
local gui = me.PlayerGui.FidgetHud
check("HUD built", gui.Root.Coins ~= nil)
check("plot assigned", live.workspace.World.Plots.Plot1.OwnerSign.SurfaceGui.Owner.Text == "Player101's Fidget Factory")

local ask = lshared.Ask
local Config, Economy = live.require(lshared.Config), live.require(lshared.Economy)
Config.TRADE_COUNTDOWN = 0.4
local function goTo(id) me.Character.PrimaryPart.CFrame = live.require(lshared.Config).ShopCFrame(id) end
local function click(b) Env.sig(b, "Activated"):Fire() end
local function find(root, text)
	for _, d in root:GetDescendants() do
		if d:IsA("TextButton") and d:FindFirstChild("Label") and d.Label.Text:find(text, 1, true) and d.Visible then return d end
	end
	return nil
end
local panels = me.PlayerGui.FidgetPanels.Root

goTo("glue")
local ok, why = ask:InvokeServer("Make", slime)
check("crafting needs the table", not ok and why == "Go to the Mixing Table", why)

goTo("mix")
Env.sig(live.workspace.World.Shops.mix.Counter.ProximityPrompt, "Triggered"):Fire(me)
task.wait(0.05)
check("stand opens its menu", panels.mix.Visible)
-- double submit during the text filter's yield: v1 could charge or make twice
Env.filterDelay = 0.15
data.inv = { glue = 5, activator = 5, dyes = { bubblegum = 5 } }
local oks = 0
for _ = 1, 5 do
	task.spawn(function() if ask:InvokeServer("Make", { kind = "slime", opt = "Glossy", color = "bubblegum", addin = "none", name = "Goo 🧸🧸" }) then oks += 1 end end)
end
task.wait(0.4)
check("double submit makes one toy", oks == 1 and #data.toys == 1, oks)
check("emoji name survives", data.toys[1].name == "Goo 🧸🧸", data.toys[1].name)
Env.filterDelay = 0
check("toy equipped", me.Character:FindFirstChildOfClass("Tool") ~= nil)
task.wait(1.3)
click(find(panels.mix, "Mix!"))
task.wait(1.2)
check("client mix button works", #data.toys == 2)
local reveal = me.PlayerGui.FidgetTop.Root.Reveal
check("reveal shown", reveal.Visible)
task.wait(0.3)
Env.sig(reveal, "Activated"):Fire() -- skips the climb if it is still running, closes it otherwise
reveal.Visible = true
click(find(reveal, "Put in factory"))
task.wait(0.1)
check("toy loaded from reveal", data.lines[1].toy == 2, data.lines[1].toy)
check("belt visuals running", (function() Env.sig(live.game:GetService("RunService"), "RenderStepped"):Fire(1 / 60); task.wait(0.05); return #live.workspace.FidgetBelts:GetChildren() == 4 end)(), #live.workspace.FidgetBelts:GetChildren())
noErrors("while crafting")
do -- the rarity climb
	local P, toy = live.require(client.Panels), table.clone(data.toys[1])
	toy.rarity = 6
	P.Reveal({ toy = toy, found = 0 })
	local keep, title
	for _, d in reveal:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == "Keep & play" then keep = d.Parent end
		if d:IsA("TextLabel") and d.Text:sub(-1) == "?" then title = d end
	end
	task.wait(0.05)
	check("rare toys start as a black outline", not keep.Visible and title ~= nil)
	Env.sig(reveal, "Activated"):Fire()
	check("one tap skips to the toy", keep.Visible and reveal.Visible and title.Text:find("MYTHIC!", 1, true) ~= nil, title.Text)
	Env.sig(reveal, "Activated"):Fire()
	check("the next tap closes it", not reveal.Visible)
	P.Reveal({ toy = toy, found = 0 })
	task.wait(3)
	check("it finishes by itself", keep.Visible)
	P.RevealPets({ "kitty" })
	check("pets show right away", keep.Visible)
	Env.sig(reveal, "Activated"):Fire()
end

local coins = data.coins
task.wait(1)
check("factory earns", data.coins > coins)

local tool = me.Character:FindFirstChildOfClass("Tool")
coins = data.stats.plays
for _ = 1, 40 do lshared.Net:FireServer("Play") end
task.wait(0.05)
check("play spam pays once", data.stats.plays == coins + 1, data.stats.plays - coins)
Env.sig(tool, "Activated"):Fire(); Env.sig(tool, "Deactivated"):Fire()

local slowed = 0
for _ = 1, 60 do local _, m = ask:InvokeServer("Get", {}); if m == "Slow down" then slowed += 1 end end
check("request floods are limited", slowed > 40, slowed)
task.wait(2)
for _, junk in { { nil, nil }, { "Make", nil }, { "__index", {} }, { 5, {} }, { "Travel", { to = {} } } } do
	check("junk request refused", not ask:InvokeServer(junk[1], junk[2]))
end

data.coins = 1e9
data.owned.kinds = { popit = true, cube = true, orb = true, worm = true, slinky = true }
for i, kind in { "slime", "squishy", "spinner", "popit", "cube", "orb", "worm", "slinky" } do
	table.insert(data.toys, { id = 100 + i, kind = kind, opt = live.require(lshared.Config).Kinds[kind].options[2], color = "sky", addin = "none", name = kind .. i, rarity = i % 7 + 1, finish = i == 4 and "golden" or "normal" })
end
data.toys[#data.toys].size = "giant"
data.toys[#data.toys - 4].size = "big" -- a Pop It
data.nextId = 200
do -- best toy above the entrance
	local S, folder, view = live.require(client.Showcase), live.workspace.FidgetShowcase, live.workspace.CurrentCamera
	local E, back = live.require(lshared.Economy), view.CFrame
	for _, kind in Config.KindOrder do
		local t = { kind = kind, opt = Config.Kinds[kind].options[1], color = "sky", addin = "none", finish = "golden", size = "big", rarity = 3 }
		check("look survives the trip: " .. kind, E.Look(E.ReadLook(E.Look(t))) == E.Look(t))
	end
	ask:InvokeServer("Get", {})
	local plot
	for _, p in live.workspace.World.Plots:GetChildren() do if p:GetAttribute("OwnerId") == me.UserId then plot = p end end
	check("plot shows the best toy", plot:GetAttribute("Best") == E.Look(E.BestToy(data)), plot:GetAttribute("Best"))
	view.CFrame = plot.Floor.CFrame
	S.Step(live.workspace.World.Plots, 1)
	check("showcase drawn once", #folder:GetChildren() == 1)
	view.CFrame = roblox.CFrame.new(0, 10, 900)
	S.Step(live.workspace.World.Plots, 2)
	check("showcase hidden far away", #folder:GetChildren() == 0)
	view.CFrame = back
end
do -- order customers
	local C, S, folder = live.require(client.Customers), live.require(client.Store), live.workspace.FidgetCustomers
	local real, realCam, view = S.data.orders, live.workspace.CurrentCamera.CFrame, live.workspace.CurrentCamera
	view.CFrame = roblox.CFrame.new(0, 10, 900)
	C.Step(0, 0.1)
	view.CFrame = live.require(lshared.Config).ShopCFrame("orders") * roblox.CFrame.new(0, 8, 25)
	S.data.orders = { { who = "Pip", kind = "popit", rarity = 2 }, { who = "Jelly", kind = "slime", rarity = 7 }, { ready = 9e9 } }
	C.Step(0, 0.1)
	check("one customer and toy per open order", #folder:GetChildren() == 4, #folder:GetChildren())
	for _ = 1, 20 do C.Step(1, 0.1) end
	S.data.orders[1] = { ready = 9e9 }
	for _ = 1, 20 do C.Step(2, 0.1) end
	check("a served customer leaves", #folder:GetChildren() == 2, #folder:GetChildren())
	view.CFrame = roblox.CFrame.new(0, 10, 900)
	C.Step(3, 0.1)
	check("nobody is drawn far away", #folder:GetChildren() == 0)
	view.CFrame, S.data.orders = realCam, real
end
local UIlib = live.require(client.UI)
for _, name in { "mix", "toys", "factory", "themes", "orders", "pets", "free", "trade", "upgrades", "rebirth", "goals", "gift", "book", "settings" } do
	UIlib.Open(name)
	ask:InvokeServer("Get", {})
	task.wait(0.16)
	check("panel opens: " .. name, panels[name].Visible)
end
for _, id in { "color", "glue", "activator" } do UIlib.Open("shop", id); task.wait(0.02) end
check("one panel at a time", (function() local n = 0; for _, c in panels:GetChildren() do if c.Name ~= "Dim" and c:IsA("Frame") and c.Visible then n += 1 end end; return n == 1 end)())
noErrors("opening every panel")

UIlib.Open("upgrades")
for _ = 1, 3 do click(find(panels.upgrades.Body.ScrollingFrame.speed, "Buy")); task.wait(0.2) end
check("upgrade buttons work", data.upgrades.speed == 3 and me.Character.Humanoid.WalkSpeed == 22.5, data.upgrades.speed)
UIlib.Open("factory")
for _ = 1, 5 do click(find(panels.factory, "Unlock")); task.wait(0.2) end
check("all six lines unlocked", #data.lines == 6, #data.lines)
click(find(panels.factory, "Use best toys"))
task.wait(0.2)
Env.sig(live.game:GetService("RunService"), "RenderStepped"):Fire(1 / 60)
task.wait(0.1)
noErrors("running all toy kinds on belts")
for _, id in { 101, 102, 103, 104, 105, 106, 107, 108 } do -- play every kind in hand
	ask:InvokeServer("Equip", { id = id })
	task.wait(0.05)
	local t = me.Character:FindFirstChildOfClass("Tool")
	Env.sig(me.Character, "ChildAdded"):Fire(t)
	task.wait(0.05)
	for _ = 1, 12 do Env.sig(t, "Activated"):Fire(); Env.sig(t, "Deactivated"):Fire() end
	task.wait(0.2)
end
noErrors("playing with every toy")
lshared.Net.OnClientEvent:Fire("Offline", 5000, 7300)
lshared.Net.OnClientEvent:Fire("Shout", "Someone made a Secret Orb!", roblox.Color3.new(1, 0, 0))
lshared:SetAttribute("Event", "rush"); lshared:SetAttribute("EventEnds", os.time() + 50)
Env.sig(lshared, "attr_Event"):Fire()
task.wait(0.1)
noErrors("on messages")

check("player list moved out of the way", Env.core and Env.core.PlayerList == false)
UIlib.Open("mix")
check("menus show your coins", panels.mix.Head.Coins.Text:find(Economy.Format(data.coins), 1, true) ~= nil or #panels.mix.Head.Coins.Text > 1, panels.mix.Head.Coins.Text)
check("chat moved off the buttons", chat.VerticalAlignment == roblox.Enum.VerticalAlignment.Bottom)

---------------------------------------------------------------- orders, themes, trading
task.wait(1.5)
data.lines = { { level = 3, toy = 0 } }
data.orders = { { who = "Pip", kind = "cube", rarity = 1 }, { ready = os.time() + 99 }, { ready = os.time() + 99 } }
ask:InvokeServer("Get", {})
task.wait(0.05)
UIlib.Open("orders")
task.wait(0.05)
click(find(panels.orders, "Give toy"))
task.wait(0.1)
check("order filled from its button", data.stats.orders == 1 and data.orders[1].ready ~= nil)
data.orders[2] = { who = "Pip", kind = "squishy", rarity = 7, color = "gold" }
ask:InvokeServer("Get", {})
task.wait(0.05)
click(find(panels.orders, "Make it"))
task.wait(0.05)
check("missing toy leads to the mixing table", panels.mix.Visible)

local plot = live.workspace.World.Plots.Plot1
local before = plot.Arch.Color
data.owned.themes.ocean = true
check("theme repaints the factory", (ask:InvokeServer("Theme", { id = "ocean" })) and plot.Arch.Color ~= before)
ask:InvokeServer("Theme", { id = "classic" })
check("classic restores the plot color", plot.Arch.Color == before)

task.wait(1.5) -- let the request limiter refill
data.coins = 1e7
ask:InvokeServer("Get", {})
UIlib.Open("pets")
task.wait(0.05)
local hatched = data.stats.hatched
data.pets, data.petsOn = {}, {}
click(find(panels.pets, "Hatch"))
task.wait(0.1)
check("egg hatched from its button", data.stats.hatched == hatched + 1 and #data.petsOn == 1 and me:GetAttribute("Pets") == data.petsOn[1], ("%d %d %s"):format(data.stats.hatched - hatched, #data.petsOn, tostring(me:GetAttribute("Pets"))))
data.pets = { kitty = 4, ["chick*"] = 1 }
ask:InvokeServer("BestPets", {})
Env.sig(live.game:GetService("RunService"), "RenderStepped"):Fire(1 / 60)
Env.sig(live.game:GetService("RunService"), "RenderStepped"):Fire(1 / 60)
local drawn = 0
for _, m in live.workspace.FidgetBelts:GetChildren() do if m.PrimaryPart and m:FindFirstChild("Tail") then drawn += 1 end end
check("both pets drawn following", drawn == 2, drawn)
task.wait(0.05)
check("golden button shows progress", find(panels.pets, "3/3") ~= nil)

local capsule = live.workspace.Capsules:GetChildren()[1]
check("capsule waiting on the map", capsule ~= nil)
local touch = Env.sig(capsule, "Touched")
local grabbed, body = data.stats.capsules, me.Character.PrimaryPart
body.CFrame = CFrame.new(0, 500, 0)
Env.sig(capsule, "Touched"):Fire(body)
check("faked touch from far away refused", data.stats.capsules == grabbed and capsule.Parent ~= nil)
body.CFrame = capsule.CFrame
touch:Fire(body)
touch:Fire(body)
check("capsule grabbed once", data.stats.capsules == grabbed + 1 and capsule.Parent == nil, data.stats.capsules - grabbed)
local pad = live.workspace.World.Scenery.Trampoline.Pad
Env.sig(pad, "Touched"):Fire(live.workspace.World.Scenery.Grass)
check("trampoline ignores other things", body.x_AssemblyLinearVelocity.Y == 0)
Env.sig(pad, "Touched"):Fire(body)
check("trampoline bounces you", body.x_AssemblyLinearVelocity.Y == 85)
local Sky = live.require(client.Sky)
do
	local last, ok = nil, true
	for s = 0, 1200 do
		local clock, night = Sky.At(s)
		if clock < 0 or clock > 24 or night < 0 or night > 1 then ok = false end
		if last and (clock - last) % 24 > 0.2 then ok = false end
		last = clock
	end
	check("sky moves smoothly all day", ok)
	local _, noon = Sky.At(100)
	local _, midnight = Sky.At(530)
	check("day is day, night is night", noon == 0 and midnight == 1)
end
local pushes = 0
local spinPrompt = live.workspace.World.Scenery.Basin.ProximityPrompt
Env.sig(live.shared and live.shared.Net or live.game:GetService("ReplicatedStorage").FidgetFactory.Net, "OnClientEvent"):Connect(function(kind) if kind == "Spin" then pushes += 1 end end)
for _ = 1, 5 do Env.sig(spinPrompt, "Triggered"):Fire(me) end
task.wait(0.1)
check("giant spinner push reaches everyone, spam ignored", pushes == 1, pushes)
data.free.secs = 200
ask:InvokeServer("Get", {})
UIlib.Open("free")
task.wait(0.05)
click(find(panels.free, "Open!"))
task.wait(0.05)
check("play gift opened from its button", data.free.got["1"] == true)

Config.PARTY_GOAL = 5
lshared:SetAttribute("Event", nil)
local toy = data.toys[1]
ask:InvokeServer("Equip", { id = toy.id })
for _ = 1, 6 do
	lshared.Net:FireServer("Play")
	task.wait(Config.PLAY_COOLDOWN + 0.02)
end
task.wait(0.1)
check("party meter starts an event", lshared:GetAttribute("Event") ~= nil, lshared:GetAttribute("Party"))
Config.PARTY_GOAL = 600
task.wait(1)
check("a full party meter rains capsules", #live.workspace.Capsules:GetChildren() >= Config.CAPSULE_RAIN, #live.workspace.Capsules:GetChildren())

local pal = newPlayer(777)
local inbox = {}
local route = Env.toClient
Env.toClient = function(r, player, kind, ...)
	if player == pal then inbox[kind] = table.pack(...) else route(r, player, kind, ...) end
end
Env.sig(Players, "PlayerAdded"):Fire(pal)
task.wait(0.3)
local palData = Data.Get(pal)
for i = 1, 2 do palData.toys[i] = { id = i, kind = "slime", opt = "Glossy", color = "lime", addin = "none", name = "Pal" .. i, rarity = 5, finish = "normal" } end
palData.nextId = 3
local palPlot = live.workspace.World.Plots.Plot2
Env.sig(palPlot, "attr_OwnerId"):Fire() -- the simulator has no attribute signals
check("like prompt only on others' factories", palPlot.Entry.ProximityPrompt.MaxActivationDistance > 0 and plot.Entry.ProximityPrompt.MaxActivationDistance == 0, ("%s %s"):format(palPlot.Entry.ProximityPrompt.MaxActivationDistance, tostring(palPlot:GetAttribute("OwnerId"))))
Env.sig(palPlot.Entry.ProximityPrompt, "Triggered"):Fire(me)
Env.sig(palPlot.Entry.ProximityPrompt, "Triggered"):Fire(me)
check("like counted once and shown", palData.stats.likes == 1 and palPlot.OwnerSign.SurfaceGui.Owner.Text:find("1", 1, true) ~= nil, palPlot.OwnerSign.SurfaceGui.Owner.Text)
local function palAsk(...) return ask.OnServerInvoke(pal, ...) end
task.wait(1)
check("ask to trade", (ask:InvokeServer("TradeRequest", { id = 777 })) and inbox.TradeAsk ~= nil)
check("accept opens both windows", (palAsk("TradeRequest", { id = 101 })) and inbox.Trade[1].with == "Player101")
task.wait(0.05)
check("trade window open", panels.trade.Visible)
local give = data.toys[1].id
local mineBefore, palBefore = #data.toys, #palData.toys
check("live: locked toy type refused", data.toys[1].kind == "slime" and not ask:InvokeServer("TradeOffer", { id = 104 }))
ask:InvokeServer("TradeOffer", { id = give })
palAsk("TradeOffer", { id = 1 })
ask:InvokeServer("TradeReady", {})
palAsk("TradeReady", {})
palAsk("TradeOffer", { id = 1 }) -- the classic scam: pull the toy out during the countdown
task.wait(Config.TRADE_COUNTDOWN + 0.2)
check("changing an offer stops the countdown", #data.toys == mineBefore and #palData.toys == palBefore and data.stats.trades == 0)
palAsk("TradeOffer", { id = 1 })
ask:InvokeServer("TradeReady", {})
palAsk("TradeReady", {})
task.wait(Config.TRADE_COUNTDOWN + 0.2)
check("trade completes", data.stats.trades == 1 and palData.stats.trades == 1 and Economy.FindToy(data, give) == nil and Economy.FindToy(palData, 1) == nil)
check("both saved right away", Env.stores[STORE]["player_777"].stats.trades == 1 and Env.stores[STORE]["player_101"].stats.trades == 1)
data.petsOn = {}
check("friend bonus", Economy.Boosts(data, nil, os.time(), 1).income == 1.1)
ask:InvokeServer("TradeRequest", { id = 777 })
palAsk("TradeRequest", { id = 101 })
local sold = palData.toys[1].id
palAsk("TradeOffer", { id = sold })
palData.toys = {} -- the toy disappears by any other route before the swap
ask:InvokeServer("TradeReady", {})
palAsk("TradeReady", {})
local count = #data.toys
task.wait(Config.TRADE_COUNTDOWN + 0.2)
check("vanished toy can't be traded", #data.toys == count and data.stats.trades == 1)
pal.Parent = nil
Env.sig(Players, "PlayerRemoving"):Fire(pal)
Env.toClient = route
check("funnel steps logged in order", Env.funnel[1] == "1 Joined" and Env.funnel[2] == "2 Made a toy", table.concat(Env.funnel, ","))
noErrors("with orders, themes and trades")
do -- title over the head
	local E = live.require(lshared.Economy)
	check("titles by rebirth", E.Title(0).name == "Toy Rookie" and E.Title(4).name == "Toy Master" and E.Title(99).name == "Toy King")
	local keep = table.clone(data)
	data.rebirths, data.coins = 2, E.RebirthCost(2)
	check("rebirth accepted", (ask:InvokeServer("Rebirth", {})))
	local label = me.Character.Head:FindFirstChild("FidgetTitle")
	check("title grows with rebirths", label and label.Title.Text:find("Toy Master", 1, true) ~= nil, label and label.Title.Text)
	for k, v in keep do data[k] = v end
end

---------------------------------------------------------------- saving
task.wait(1)
data.coins = 4242
local snap = #data.toys
Env.storeDelay = 0.3
me.Parent = nil
Env.sig(Players, "PlayerRemoving"):Fire(me)
data = nil
local back = newPlayer(101) -- instant rejoin while the old save is still being written
Env.player = back
Env.sig(Players, "PlayerAdded"):Fire(back)
task.wait(1.2)
Env.storeDelay = 0
local again = Data.Get(back)
check("quick rejoin keeps latest progress", again and #again.toys == snap and again.coins >= 4242 and again.coins < 1e9, again and again.coins)

local other = newPlayer(202)
Env.stores[STORE]["player_202"] = { version = 2, coins = 9, lock = { job = "another-server", t = os.time() } }
local loaded, reason
task.spawn(function() loaded, reason = Data.Load(other) end)
task.wait(0.5)
check("locked save is refused, untouched", loaded == nil and reason == "session_locked" and Env.stores[STORE]["player_202"].coins == 9, reason)
Env.failStores = 1e6 -- a full outage: every call fails
local third = newPlayer(303)
Env.sig(Players, "PlayerAdded"):Fire(third)
task.wait(0.5)
Env.failStores = 0
check("outage kicks instead of wiping data", Env.bag(third).kicked ~= nil and Data.Get(third) == nil and Env.stores[STORE]["player_303"] == nil)
Env.stores[STORE]["player_101"].lock = { job = "thief", t = os.time() }
Env.stores[STORE]["player_101"].coins = 1
Data.Release(back)
check("never overwrites another server's data", Env.stores[STORE]["player_101"].coins == 1)
-- shutdown while a leaving player's save is still being written must wait for it
local last = newPlayer(404)
Env.sig(Players, "PlayerAdded"):Fire(last)
task.wait(0.3)
Data.Get(last).coins = 55555
Env.storeDelay = 0.4
last.Parent = nil
Env.sig(Players, "PlayerRemoving"):Fire(last)
Env.close()
check("shutdown waits for saves in flight", Env.stores[STORE]["player_404"].coins >= 55555 and Env.stores[STORE]["player_404"].lock == nil, Env.stores[STORE]["player_404"].coins)
noErrors("at shutdown")

do -- the Studio test report
	local MT, log = roblox.Enum.MessageType, live.game:GetService("LogService")
	Env.log = { { message = "Main:1: early problem", messageType = MT.MessageError } }
	live.env.task.spawn(function() live.run(lserver.TestReport, "TestReport") end)
	Env.log = {}
	live.env.task.spawn(function() live.run(live.game:GetService("StarterPlayer").StarterPlayerScripts.FidgetTestReport, "Report") end)
	check("report catches server errors", (lshared:GetAttribute("TestErrors") or ""):find("early problem", 1, true) ~= nil)
	local gui = me.PlayerGui:FindFirstChild("FidgetTestReport")
	Env.sig(log, "MessageOut"):Fire("hello", MT.MessageOutput)
	Env.sig(log, "MessageOut"):Fire("Panels:9: boom", MT.MessageError)
	check("report shows errors only", gui.Report.Text:find("boom", 1, true) ~= nil and not gui.Report.Text:find("hello", 1, true), gui.Report.Text)
	check("report counts as a problem", not gui.Report.Text:find("No problems", 1, true))
	noErrors("in the test report")
end

end
-- background loops keep running after an error, so always report and exit
local fine, err = xpcall(session, function(e) return debug.traceback(tostring(e)) end)
check("session ran to the end", fine, err)
for _, e in Env.errors do print("  script error: " .. e) end
for _, w in Env.warnings do if not fine or w:find(" error: ") then print("  warning: " .. w:sub(1, 500)) end end

print(("%d passed, %d failed"):format(passed, failed))
process.exit(failed == 0 and 0 or 1)
