-- lune run tools/preview <out.json>  ->  dumps the menus and map so they can be drawn outside Studio
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Env = require("./env")
Env.fast = true
local Instance, CFrame = roblox.Instance, roblox.CFrame
Env.screen = { X = tonumber(process.args[2]) or 1280, Y = tonumber(process.args[3]) or 660 }
local live = Env.new()
local shared, server, main, client = Env.install(live.game, ".")
local Players = live.game:GetService("Players")
local function rgb(c) return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) } end
local function u2(u) return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset } end
local function get(i, k, d) local ok, v = pcall(function() return i[k] end) if ok and v ~= nil then return v end return d end

local function partJson(p)
	local mesh = p:FindFirstChildOfClass("SpecialMesh")
	local shape = mesh and (mesh.MeshType == roblox.Enum.MeshType.Sphere and "Ball") or get(p, "Shape", roblox.Enum.PartType.Block).Name
	return { s = { p.Size.X, p.Size.Y, p.Size.Z }, cf = { p.CFrame:GetComponents() }, c = rgb(p.Color), t = get(p, "Transparency", 0), n = p.Material == roblox.Enum.Material.Neon, sh = shape, ell = mesh ~= nil }
end
local function guiJson(i)
	local out = { cls = i.ClassName, name = i.Name, kids = {}, mods = {} }
	for _, c in i:GetChildren() do
		if c:IsA("GuiObject") then table.insert(out.kids, guiJson(c))
		elseif c:IsA("UIComponent") or c:IsA("UIBase") then
			local m = { cls = c.ClassName }
			if c:IsA("UICorner") then m.r = { c.CornerRadius.Scale, c.CornerRadius.Offset }
			elseif c:IsA("UIStroke") then m.th, m.c, m.t, m.border = c.Thickness, rgb(c.Color), get(c, "Transparency", 0), get(c, "ApplyStrokeMode", roblox.Enum.ApplyStrokeMode.Contextual).Name == "Border"
			elseif c:IsA("UIPadding") then m.p = { c.PaddingLeft.Offset, c.PaddingRight.Offset, c.PaddingTop.Offset, c.PaddingBottom.Offset }
			elseif c:IsA("UIListLayout") then m.gap, m.h, m.ha = c.Padding.Offset, get(c, "FillDirection", roblox.Enum.FillDirection.Vertical).Name == "Horizontal", get(c, "HorizontalAlignment", roblox.Enum.HorizontalAlignment.Left).Name
			elseif c:IsA("UIGridLayout") then m.cell, m.pad = u2(c.CellSize), u2(c.CellPadding)
			elseif c:IsA("UITextSizeConstraint") then m.max, m.min = c.MaxTextSize, c.MinTextSize
			elseif c:IsA("UISizeConstraint") then m.max = { c.MaxSize.X, c.MaxSize.Y }
			elseif c:IsA("UIGradient") then m.grad = {}; for _, k in c.Color.Keypoints do table.insert(m.grad, { k.Time, rgb(k.Value) }) end
			elseif c:IsA("UIScale") then m.s = c.Scale end
			table.insert(out.mods, m)
		elseif i.ClassName == "ViewportFrame" and c:IsA("Model") then
			out.parts = {}
			for _, p in c:GetDescendants() do if p:IsA("BasePart") then table.insert(out.parts, partJson(p)) end end
			out.cam = { i:FindFirstChildOfClass("Camera").CFrame:GetComponents() }
		end
	end
	out.size, out.pos = u2(get(i, "Size", roblox.UDim2.new())), u2(get(i, "Position", roblox.UDim2.new()))
	local a = get(i, "AnchorPoint", roblox.Vector2.new())
	out.a = { a.X, a.Y }
	out.vis, out.z, out.lo = get(i, "Visible", true), get(i, "ZIndex", 1), get(i, "LayoutOrder", 0)
	out.bg, out.bt = rgb(get(i, "BackgroundColor3", roblox.Color3.new(1, 1, 1))), get(i, "BackgroundTransparency", 0)
	out.rot, out.clip = get(i, "Rotation", 0), get(i, "ClipsDescendants", false) or i.ClassName == "ScrollingFrame"
	out.auto = get(i, "AutomaticSize", roblox.Enum.AutomaticSize.None).Name
	if i:IsA("ImageLabel") then out.img = i.Image end
	if i:IsA("TextLabel") or i:IsA("TextButton") or i:IsA("TextBox") then
		out.text = get(i, "Text", "")
		if out.text == "" and i:IsA("TextBox") then out.text = i.PlaceholderText end
		out.tc, out.ts, out.scaled = rgb(i.TextColor3), get(i, "TextSize", 14), get(i, "TextScaled", false)
		out.xa, out.wrap, out.tt = get(i, "TextXAlignment", roblox.Enum.TextXAlignment.Center).Name, get(i, "TextWrapped", false), get(i, "TextTransparency", 0)
	end
	return out
end

local p = Instance.new("Player")
p.Name = "Mochi"
p.UserId = 1
for _, n in { "Backpack", "PlayerGui" } do local c = Instance.new(n == "Backpack" and "Backpack" or "Folder"); c.Name = n; c.Parent = p end
local char = Instance.new("Model")
local root = Instance.new("Part"); root.Name = "HumanoidRootPart"; root.Parent = char; char.PrimaryPart = root
local hum = Instance.new("Humanoid"); hum.Health = 100; hum.Parent = char
char.Parent = live.workspace
p.Parent = Players
p.Character = char
Env.player = p
Players.LocalPlayer = p
live.run(main, "Main")
local cam = Instance.new("Camera")
cam.CFrame = CFrame.new(-62, 20, 6)
live.workspace.CurrentCamera = cam
if process.args[4] then -- show the PNG icons as they look once uploaded
	local icons = live.require(shared.Config).Icons
	for name in icons do icons[name] = name end
end
live.env.task.spawn(function() live.run(client, "Client") end)
Env.sig(Players, "PlayerAdded"):Fire(p)
task.wait(0.4)
local data = live.require(server.DataService).Get(p)
local Config = live.require(shared.Config)
local out = { screens = {}, world = {} }
local ask, UI = shared.Ask, live.require(client.UI)
local function shot(name)
	ask:InvokeServer("Get", {})
	task.wait(0.2)
	local s = {}
	for _, g in { "FidgetHud", "FidgetPanels", "FidgetTop" } do table.insert(s, guiJson(p.PlayerGui[g].Root)) end
	out.screens[name] = s
end
shot("start")
UI.Open("mix")
shot("mix_new")
data.coins = 7.35e6
data.stats.made, data.stats.plays, data.stats.sold, data.stats.earned, data.stats.rares, data.stats.levels = 31, 420, 12, 2.2e7, 6, 9
data.rebirths = 1
data.orders = { { who = "Mochi", kind = "cube", rarity = 2 }, { who = "Pip", kind = "squishy", color = "bubblegum", rarity = 3 }, { ready = os.time() + 40 } }
data.pets = { kitty = 5, puppy = 2, ["bunny*"] = 1, tiger = 1, parrot = 1 }
data.petsOn = { "parrot", "tiger", "bunny*" }
data.free.secs = 700
data.free.got = { ["1"] = true }
data.stats.hatched = 9
data.stats.likes = 12
data.potions = { luck = 2, income = 0, play = 1 }
data.boosts.income = os.time() + 431
data.owned = { themes = { candy = true, ocean = true }, kinds = { popit = true, cube = true, worm = true }, addins = { glitter = true, led = true, foam = true } }
data.inv = { glue = 12, activator = 9, dyes = { bubblegum = 4, lime = 2, sky = 7, gold = 1, midnight = 3 } }
data.upgrades = { luck = 7, sales = 4, play = 9, factory = 6, speed = 10, bag = 2 }
data.lines = { { level = 14, toy = 5 }, { level = 11, toy = 4 }, { level = 8, toy = 2 }, { level = 1, toy = 0 } }
local toys = { { "slime", "Glossy", "lime", "foam", 2 }, { "squishy", "Kitty", "bubblegum", "none", 4 }, { "spinner", "Tri", "sky", "led", 3 }, { "popit", "Square", "grape", "rainbow", 5 },
	{ "cube", "Classic", "mint", "led", 5 }, { "orb", "Saturn", "cherry", "none", 6 }, { "popit", "Round", "peach", "none", 1 }, { "cube", "Dice", "ocean", "none", 2, "golden" }, { "squishy", "Bun", "lemon", "rainbow", 1 },
	{ "worm", "Wiggly", "lime", "sprinkles", 4 }, { "worm", "Curly", "bubblegum", "none", 3 }, { "slinky", "Arch", "sky", "rainbow", 6 }, { "slinky", "Twist", "grape", "none", 2 }, { "slinky", "Tower", "gold", "led", 7 } }
data.toys = {}
for i, t in toys do
	data.toys[i] = { id = i, kind = t[1], opt = t[2], color = t[3], addin = t[4], rarity = t[5], finish = t[6] or "normal", size = i == 1 and "giant" or i == 5 and "big" or nil, name = t[3]:sub(1, 1):upper() .. t[3]:sub(2) .. " " .. Config.Kinds[t[1]].name, locked = i == 6 or nil }
	data.index[t[1] .. "_" .. t[5]] = true
end
UI.Open(nil)
shared:SetAttribute("Event", "rush"); shared:SetAttribute("EventEnds", os.time() + 71)
task.wait(0.1)
shot("hud")
for _, n in { "mix", "toys", "factory", "themes", "orders", "pets", "free", "trade", "upgrades", "rebirth", "goals", "gift", "book", "settings" } do UI.Open(n); shot(n) end
ask:InvokeServer("Theme", { id = "ocean" })
UI.Open("toys", "sell"); shot("sell")
UI.Open("shop", "color"); shot("shop")
live.require(client.Panels).Trade({ with = "Waffles", mine = { data.toys[7], data.toys[10] }, theirs = { data.toys[12], data.toys[6], data.toys[4] }, theirReady = true })
shot("trading")
live.require(client.Panels).Trade(nil)
UI.Open(nil)
UI.Question("Waffles wants to trade!", "Trade", 20, function() end)
shot("ask")
UI.Top.Question:Destroy()
live.require(client.Panels).RevealPets({ "kitty", "unicorn*", "bunny" })
shot("petreveal")
live.require(client.Panels).Reveal({ toy = data.toys[4], found = 6000 })
shot("reveal")
Env.sig(live.game:GetService("RunService"), "RenderStepped"):Fire(1 / 60)
task.wait(0.1)
do -- customers at the Order Desk
	local C, view = live.require(client.Customers), cam.CFrame
	cam.CFrame = CFrame.new(0, 10, -10)
	for i = 1, 30 do C.Step(i / 10, 0.1) end
	cam.CFrame = view
end
for _, d in live.workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Name ~= "Handle" then
		local j = partJson(d)
		if j.t < 1 then table.insert(out.world, j) end
	elseif d:IsA("BillboardGui") and d.Parent:IsA("BasePart") and get(d, "Enabled", true) then
		local l = {}
		for _, t in d:GetChildren() do table.insert(l, t.Text) end
		local q = d.Parent.CFrame.Position
		table.insert(out.world, { bill = l, at = { q.X, q.Y + d.StudsOffsetWorldSpace.Y, q.Z }, w = d.Size.X.Scale, h = d.Size.Y.Scale })
	end
end
for _, e in Env.errors do print("script error: " .. e) end
fs.writeFile(process.args[1], serde.encode("json", out))
process.exit(#Env.errors == 0 and 0 or 1)
