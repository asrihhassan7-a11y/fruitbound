-- Builds the whole map from code. The place file already contains the result (so you can edit it
-- in Studio); the server only calls this when workspace.World is missing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local ToyBuilder = require(Shared:WaitForChild("ToyBuilder"))

local World = {}
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(70, 45, 90)
local CREAM = Color3.fromRGB(255, 247, 238)
local BALL, CYL = Enum.PartType.Ball, Enum.PartType.Cylinder
local NEON = Enum.Material.Neon
local UP = CFrame.Angles(0, 0, math.rad(90)) -- stands a cylinder upright
local PLOT_COLORS = {
	Color3.fromRGB(255, 120, 150), Color3.fromRGB(255, 165, 80), Color3.fromRGB(250, 210, 70), Color3.fromRGB(125, 215, 105),
	Color3.fromRGB(80, 210, 200), Color3.fromRGB(95, 170, 255), Color3.fromRGB(150, 125, 250), Color3.fromRGB(235, 120, 230),
}

local function part(parent, name, size, cf, color, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.CFrame = cf
	p.Color = color
	for k, v in props or {} do p[k] = v end
	p.Parent = parent
	return p
end

local function deco(parent, name, size, cf, color, props)
	local p = part(parent, name, size, cf, color, props)
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	-- hundreds of tiny shadows cost phones a lot and nobody notices them
	p.CastShadow = math.max(size.X, size.Y, size.Z) >= 4 and size.Y > 0.3
	return p
end

local function group(parent, class, name)
	local g = Instance.new(class)
	g.Name = name
	g.Parent = parent
	return g
end

local function text(parent, name, value, size, pos, color)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Size = size
	l.Position = pos or UDim2.new()
	l.BackgroundTransparency = 1
	l.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	l.TextScaled = true
	l.TextColor3 = color or WHITE
	l.TextStrokeColor3 = INK
	l.TextStrokeTransparency = 0
	l.Text = value
	l.Parent = parent
	return l
end

-- sized in studs, so signs shrink with distance and never overlap
local function billboard(parent, w, h, offset, distance)
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromScale(w, h)
	b.StudsOffsetWorldSpace = Vector3.new(0, offset, 0)
	b.MaxDistance = distance
	b.LightInfluence = 0
	b.Parent = parent
	return b
end

local function prop(parent, toy, cf)
	local model = ToyBuilder.Build(toy, true)
	model.Name = "Display"
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then d.CFrame = cf * d.CFrame end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Weld") then d:Destroy() end
	end
	model.Parent = parent
end

local function toy(kind, opt, color, addin) return { kind = kind, opt = opt, color = color, addin = addin or "none", rarity = 1, finish = "normal" } end

function World.PlotCFrame(i)
	local left = i <= Config.PLOT_COUNT / 2
	local row = (i - 1) % (Config.PLOT_COUNT / 2)
	return CFrame.new(left and -46 or 46, 0, 8 + row * 44) * CFrame.Angles(0, math.rad(left and -90 or 90), 0)
end

---------------------------------------------------------------- stands
local function bottle(parent, cf, color, tall)
	deco(parent, "Bottle", Vector3.new(tall or 1.1, 0.8, 0.8), cf * CFrame.new(0, (tall or 1.1) / 2, 0) * UP, color, { Shape = CYL })
	deco(parent, "Cap", Vector3.new(0.35, 0.45, 0.45), cf * CFrame.new(0, (tall or 1.1) + 0.17, 0) * UP, WHITE, { Shape = CYL })
end

local function buildShop(folder, shop)
	-- local -Z is the customer side, turned to face spawn
	local cf = Config.ShopCFrame(shop.id) * CFrame.Angles(0, math.pi, 0)
	local m = group(folder, "Model", shop.id)
	part(m, "Floor", Vector3.new(14, 0.4, 11), cf * CFrame.new(0, 0.2, 0), shop.color:Lerp(WHITE, 0.55))
	part(m, "Back", Vector3.new(13, 9, 0.6), cf * CFrame.new(0, 4.9, 4.6), shop.color:Lerp(WHITE, 0.35))
	for _, x in { -6.2, 6.2 } do
		part(m, "Post", Vector3.new(0.8, 9.4, 0.8), cf * CFrame.new(x, 5.1, -3), WHITE)
		part(m, "Side", Vector3.new(0.6, 5, 7), cf * CFrame.new(x, 2.9, 1.2), shop.color:Lerp(WHITE, 0.2))
	end
	local counter = part(m, "Counter", Vector3.new(11, 3, 2.6), cf * CFrame.new(0, 1.9, -1.6), CREAM)
	part(m, "Top", Vector3.new(11.8, 0.5, 3.3), cf * CFrame.new(0, 3.65, -1.6), shop.color)
	for i = 0, 6 do -- scalloped awning
		local c = i % 2 == 0 and shop.color or WHITE
		local x = -6 + i * 2
		part(m, "Awning", Vector3.new(2, 0.5, 6.4), cf * CFrame.new(x, 9.7, -1.6) * CFrame.Angles(math.rad(-14), 0, 0), c)
		deco(m, "Scallop", Vector3.new(0.5, 2, 2), cf * CFrame.new(x, 8.9, -4.7) * CFrame.Angles(0, math.rad(90), 0), c, { Shape = CYL })
	end
	for y = 0, 1 do part(m, "Shelf", Vector3.new(11.4, 0.3, 1.6), cf * CFrame.new(0, 4.4 + y * 2.3, 3.6), WHITE) end

	if shop.id == "glue" or shop.id == "activator" then
		local tint = shop.id == "glue" and Color3.fromRGB(235, 240, 255) or Color3.fromRGB(110, 225, 95)
		for y = 0, 1 do for i = 1, 6 do bottle(m, cf * CFrame.new(-6 + i * 1.72, 4.55 + y * 2.3, 3.6), tint) end end
		for _, x in { -3.5, 3.5 } do bottle(m, cf * CFrame.new(x, 3.9, -1.6), tint, 1.6) end
	elseif shop.id == "color" then
		for i, c in Config.Colors do bottle(m, cf * CFrame.new(-6 + ((i - 1) % 6 + 1) * 1.72, 4.55 + (i > 6 and 2.3 or 0), 3.6), c.color) end
		for i = 1, 3 do
			deco(m, "Paint", Vector3.new(0.15, 1.5, 1.5), cf * CFrame.new(-4 + i * 2, 3.98, -1.6) * UP, Config.Colors[i * 2].color, { Shape = CYL })
		end
	elseif shop.id == "mix" then
		prop(m, toy("slime", "Glossy", "lime", "foam"), cf * CFrame.new(-3.8, 4.4, -1.6))
		prop(m, toy("squishy", "Kitty", "bubblegum"), cf * CFrame.new(3.8, 4.7, -1.6))
		deco(m, "Bowl", Vector3.new(1.3, 3, 3), cf * CFrame.new(0, 4.5, -1.6) * UP, Color3.fromRGB(135, 90, 230), { Shape = CYL })
		deco(m, "Goo", Vector3.new(0.3, 2.6, 2.6), cf * CFrame.new(0, 5.1, -1.6) * UP, Color3.fromRGB(255, 120, 200), { Shape = CYL, Material = NEON })
		local kinds = { toy("popit", "Square", "sky"), toy("cube", "Classic", "grape"), toy("spinner", "Tri", "cherry"), toy("orb", "Saturn", "mint") }
		for i, t in kinds do prop(m, t, cf * CFrame.new(-6 + i * 2.4, 5.7, 3.5) * (t.kind == "spinner" and CFrame.Angles(0, math.rad(90), 0) or CFrame.new())) end
	elseif shop.id == "orders" then
		for i = 1, 3 do -- parcels with bows, ready to ship
			local at = cf * CFrame.new(-5.2 + i * 2.6, 4.6, -1.6)
			local c = PLOT_COLORS[i * 2]
			deco(m, "Parcel", Vector3.new(1.7, 1.4, 1.7), at, c)
			deco(m, "Ribbon", Vector3.new(0.35, 1.45, 1.75), at, WHITE)
			deco(m, "Bow", Vector3.one * 0.55, at * CFrame.new(0, 0.85, 0), WHITE, { Shape = BALL })
		end
		for y = 0, 1 do for i = 1, 5 do deco(m, "Box", Vector3.new(1.4, 1.2, 1.2), cf * CFrame.new(-6 + i * 2, 5.15 + y * 2.3, 3.6), Color3.fromRGB(205, 160, 115)) end end
	elseif shop.id == "pets" then
		for i, id in Config.EggOrder do prop(m, ToyBuilder.EggToy(id), cf * CFrame.new(-5.6 + i * 2.8, 4.95, -1.6)) end
		for i, id in { "kitty", "panda", "unicorn" } do prop(m, ToyBuilder.PetToy(id), cf * CFrame.new(-6.4 + i * 3.2, 5.75, 3.4)) end
	else
		for i = 1, 5 do
			for h = 1, (i * 2) % 4 + 1 do
				deco(m, "Coin", Vector3.new(0.28, 1.3, 1.3), cf * CFrame.new(-5 + i * 1.65, 3.85 + h * 0.28, -1.6) * UP, Color3.fromRGB(255, 200, 50), { Shape = CYL, Reflectance = 0.15 })
			end
		end
		for y = 0, 1 do
			for i = 1, 4 do
				deco(m, "Bag", Vector3.one * 1.3, cf * CFrame.new(-6 + i * 2.4, 5.2 + y * 2.3, 3.6), Color3.fromRGB(95, 185, 90), { Shape = BALL })
			end
		end
	end

	local sign = billboard(counter, 12, 2.6, 10.6, 150)
	text(sign, "Label", Config.Emoji[shop.icon] .. " " .. shop.name, UDim2.fromScale(1, 1))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = shop.name
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	m.PrimaryPart = counter
end

---------------------------------------------------------------- player factories
local function buildLine(parent, cf, i, color)
	local m = group(parent, "Model", "Line" .. i)
	local x = cf * CFrame.new((i - 3.5) * 6.4, 0.6, 0)
	part(m, "Belt", Vector3.new(3.4, 0.8, 24), x * CFrame.new(0, 1.2, 1), Color3.fromRGB(62, 58, 78))
	for _, s in { -1.95, 1.95 } do
		part(m, "Rail", Vector3.new(0.5, 1.3, 24), x * CFrame.new(s, 1.3, 1), color)
	end
	for z = 0, 2 do
		part(m, "Leg", Vector3.new(3, 0.9, 0.8), x * CFrame.new(0, 0.4, -9 + z * 10), Color3.fromRGB(150, 150, 170))
	end
	local machine = part(m, "Machine", Vector3.new(5, 6.4, 6), x * CFrame.new(0, 3.2, 15.4), color)
	part(m, "Roof", Vector3.new(5.5, 0.7, 6.5), x * CFrame.new(0, 6.7, 15.4), WHITE)
	deco(m, "Mouth", Vector3.new(3.3, 3, 0.2), x * CFrame.new(0, 3, 12.35), Color3.fromRGB(45, 35, 60))
	deco(m, "Light", Vector3.one * 0.9, x * CFrame.new(1.6, 5.4, 12.4), Color3.fromRGB(110, 255, 130), { Shape = BALL, Material = NEON })
	local chimney = deco(m, "Chimney", Vector3.new(2.6, 1.3, 1.3), x * CFrame.new(-1.3, 8.2, 16.4) * UP, Color3.fromRGB(215, 215, 230), { Shape = CYL })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Enabled = false
	smoke.Rate = 3
	smoke.EmissionDirection = Enum.NormalId.Right -- the chimney lies on its side, so Right is up
	smoke.Speed = NumberRange.new(2, 3)
	smoke.Lifetime = NumberRange.new(1.2, 2)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(WHITE, color:Lerp(WHITE, 0.5))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	smoke.Parent = chimney
	deco(m, "Funnel", Vector3.new(1.4, 2.6, 2.6), x * CFrame.new(1.1, 7.6, 14.6) * UP, Color3.fromRGB(255, 220, 120), { Shape = CYL })
	local bin = part(m, "Bin", Vector3.new(4.4, 2, 3.6), x * CFrame.new(0, 1, -13), CREAM)
	part(m, "BinRim", Vector3.new(4.8, 0.5, 4), x * CFrame.new(0, 2.1, -13), color)

	local b = billboard(machine, 6, 2.8, 6.2, 70)
	text(b, "Title", "Line " .. i, UDim2.fromScale(1, 0.5))
	text(b, "Info", "Locked", UDim2.fromScale(1, 0.42), UDim2.fromScale(0, 0.54), Color3.fromRGB(255, 225, 90))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Manage"
	prompt.ObjectText = "Line " .. i
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = bin
	m.PrimaryPart = machine
end

local function buildPlot(folder, i)
	local cf, color = World.PlotCFrame(i), PLOT_COLORS[(i - 1) % #PLOT_COLORS + 1]
	local m = group(folder, "Model", "Plot" .. i)
	local floor = part(m, "Floor", Vector3.new(42, 0.6, 42), cf * CFrame.new(0, 0.3, 0), CREAM)
	for a = -2, 2 do
		for b = -2, 2 do
			if (a + b) % 2 == 0 then deco(m, "Tile", Vector3.new(8.3, 0.06, 8.3), cf * CFrame.new(a * 8.3, 0.61, b * 8.3), color:Lerp(WHITE, 0.72)) end
		end
	end
	part(m, "BackWall", Vector3.new(42, 10, 0.8), cf * CFrame.new(0, 5.3, 20.8), color:Lerp(WHITE, 0.35))
	part(m, "BackTrim", Vector3.new(42.6, 0.8, 1.4), cf * CFrame.new(0, 10.6, 20.8), WHITE)
	for w = -2, 2 do
		deco(m, "Window", Vector3.new(4.6, 2.2, 0.3), cf * CFrame.new(w * 8, 8.3, 20.4), Color3.fromRGB(175, 230, 255), { Material = NEON, Transparency = 0.2 })
	end
	for _, x in { -20.7, 20.7 } do
		part(m, "SideWall", Vector3.new(0.8, 3, 41), cf * CFrame.new(x, 1.8, 0), color)
		part(m, "Pillar", Vector3.new(2, 11, 2), cf * CFrame.new(x, 5.8, -20), WHITE)
		deco(m, "PillarTop", Vector3.one * 2.6, cf * CFrame.new(x, 12.2, -20), color, { Shape = BALL })
	end
	part(m, "Arch", Vector3.new(43, 3.6, 1.2), cf * CFrame.new(0, 11, -20), color)
	local sign = deco(m, "OwnerSign", Vector3.new(26, 3, 0.3), cf * CFrame.new(0, 11, -20.75), WHITE)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0
	gui.Parent = sign
	text(gui, "Owner", "Empty Factory", UDim2.fromScale(0.96, 0.86), UDim2.fromScale(0.02, 0.07))
	local entry = deco(m, "Entry", Vector3.new(12, 0.08, 4), cf * CFrame.new(0, 0.62, -18), color)
	local like = Instance.new("ProximityPrompt")
	like.ActionText = "Like"
	like.ObjectText = "This factory"
	like.MaxActivationDistance = 0 -- each client opens it for other players' factories
	like.RequiresLineOfSight = false
	like.HoldDuration = 0.3
	like.Parent = entry
	local lines = group(m, "Folder", "Lines")
	for l = 1, Config.LINE_COUNT do buildLine(lines, cf, l, color) end
	m.PrimaryPart = floor
end

---------------------------------------------------------------- scenery
local function tree(parent, x, z, s, color)
	local cf = CFrame.new(x, 0, z)
	part(parent, "Trunk", Vector3.new(6 * s, 1.7 * s, 1.7 * s), cf * CFrame.new(0, 3 * s, 0) * UP, Color3.fromRGB(150, 100, 80), { Shape = CYL })
	for i, o in { Vector3.new(0, 8.5, 0), Vector3.new(2.2, 7, 1), Vector3.new(-2, 7, -1.2), Vector3.new(0.3, 7, -2.2) } do
		deco(parent, "Leaves", Vector3.one * (i == 1 and 6 or 4.8) * s, cf * CFrame.new(o * s), i % 2 == 0 and color:Lerp(WHITE, 0.15) or color, { Shape = BALL })
	end
end

local function lamp(parent, x, z)
	part(parent, "Pole", Vector3.new(9, 0.5, 0.5), CFrame.new(x, 4.5, z) * UP, WHITE, { Shape = CYL })
	local bulb = deco(parent, "Bulb", Vector3.one * 2, CFrame.new(x, 9.6, z), Color3.fromRGB(255, 235, 160), { Shape = BALL, Material = NEON })
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 225, 160), 22, 0.8
	light.Parent = bulb
end

local LIFT = 10.5 -- boards stand behind the shops and look over the roofs, so they use no floor
local function board(parent, name, title, x, z, yaw)
	local cf = CFrame.new(x, LIFT, z) * CFrame.Angles(0, math.rad(yaw), 0)
	for _, s in { -5.6, 5.6 } do part(parent, "BoardPost", Vector3.new(0.9, 13 + LIFT, 0.9), cf * CFrame.new(s, 6.5 - LIFT / 2, 0), WHITE) end
	part(parent, "BoardFrame", Vector3.new(12.4, 11.4, 0.7), cf * CFrame.new(0, 7.4, 0.1), Color3.fromRGB(255, 195, 70))
	local face = part(parent, name, Vector3.new(11.4, 10.4, 0.7), cf * CFrame.new(0, 7.4, -0.1), INK)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = face
	text(gui, "Title", title, UDim2.fromScale(0.94, 0.13), UDim2.fromScale(0.03, 0.02), Color3.fromRGB(255, 225, 90))
	for i = 1, 10 do
		local row = text(gui, "Row" .. i, "", UDim2.fromScale(0.92, 0.07), UDim2.fromScale(0.04, 0.16 + (i - 1) * 0.082))
		row.TextXAlignment = Enum.TextXAlignment.Left
	end
end

function World.Build()
	local world = group(nil, "Folder", "World")
	local scenery = group(world, "Folder", "Scenery")
	part(scenery, "Grass", Vector3.new(176, 4, 240), CFrame.new(0, -2, 58), Color3.fromRGB(120, 210, 105), { Material = Enum.Material.Grass })
	part(scenery, "Street", Vector3.new(26, 0.2, 162), CFrame.new(0, 0.05, 81), Color3.fromRGB(255, 226, 190))
	for _, x in { -13.4, 13.4 } do part(scenery, "Curb", Vector3.new(0.8, 0.5, 138), CFrame.new(x, 0.15, 93), WHITE) end
	part(scenery, "Plaza", Vector3.new(0.4, 46, 46), CFrame.new(0, 0.1, 0) * UP, Color3.fromRGB(255, 236, 210), { Shape = CYL })
	part(scenery, "PlazaRing", Vector3.new(0.44, 34, 34), CFrame.new(0, 0.12, 0) * UP, Color3.fromRGB(255, 190, 215), { Shape = CYL })
	part(scenery, "PlazaMid", Vector3.new(0.48, 28, 28), CFrame.new(0, 0.14, 0) * UP, Color3.fromRGB(255, 240, 222), { Shape = CYL })
	part(scenery, "ShopPath", Vector3.new(102, 0.24, 14), CFrame.new(0, 0.06, -29), Color3.fromRGB(255, 226, 190))
	for i = 1, Config.PLOT_COUNT do -- path from the street to each factory
		part(scenery, "Path", Vector3.new(14, 0.2, 10), CFrame.new(i <= Config.PLOT_COUNT / 2 and -19 or 19, 0.04, World.PlotCFrame(i).Position.Z), Color3.fromRGB(255, 226, 190))
	end

	for i, w in { { 0, -61, 176, 2 }, { 0, 177, 176, 2 }, { -87, 58, 2, 240 }, { 87, 58, 2, 240 } } do -- keeps players on the map
		part(scenery, "Edge" .. i, Vector3.new(w[3], 120, w[4]), CFrame.new(w[1], 60, w[2]), WHITE, { Transparency = 1, CanQuery = false })
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 0.4, 12)
	spawn.CFrame = CFrame.new(0, 0.24, 4)
	spawn.Color = Color3.fromRGB(255, 150, 200)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = world

	-- landmark: a giant spinner over a fountain; clients spin the model named GiantSpinner
	local basin = part(scenery, "Basin", Vector3.new(2, 18, 18), CFrame.new(0, 1, 34) * UP, WHITE, { Shape = CYL })
	part(scenery, "Water", Vector3.new(2.1, 16, 16), CFrame.new(0, 1.05, 34) * UP, Color3.fromRGB(110, 205, 255), { Shape = CYL, Reflectance = 0.15 })
	part(scenery, "Column", Vector3.new(12, 2.4, 2.4), CFrame.new(0, 6, 34) * UP, WHITE, { Shape = CYL })
	local giant = group(scenery, "Model", "GiantSpinner")
	local hub = CFrame.new(0, 13.5, 34) * CFrame.Angles(0, math.rad(90), 0)
	local root = deco(giant, "Root", Vector3.new(2, 4, 4), hub, Color3.fromRGB(215, 220, 230), { Shape = CYL })
	for i, c in { Color3.fromRGB(255, 105, 170), Color3.fromRGB(90, 180, 255), Color3.fromRGB(255, 200, 60) } do
		local d = hub * CFrame.Angles(i * math.pi * 2 / 3, 0, 0)
		deco(giant, "Arm", Vector3.new(1.3, 2.6, 6), d * CFrame.new(0, 0, 3.6), c)
		deco(giant, "Weight", Vector3.new(1.6, 4.6, 4.6), d * CFrame.new(0, 0, 7), c, { Shape = CYL })
		deco(giant, "Bearing", Vector3.new(1.8, 2.4, 2.4), d * CFrame.new(0, 0, 7), WHITE, { Shape = CYL })
	end
	giant.PrimaryPart = root
	local push = Instance.new("ProximityPrompt")
	push.ActionText = "Spin!"
	push.ObjectText = "Fills the Party Meter"
	push.MaxActivationDistance = 15 -- the basin itself is 9 wide
	push.RequiresLineOfSight = false
	push.Parent = basin

	-- giant Pop It trampoline at the end of the street; clients do the bouncing (see ToyPlay)
	local tramp = group(scenery, "Model", "Trampoline")
	local pad = part(tramp, "Pad", Vector3.new(20, 1.4, 20), CFrame.new(0, 0.7, 151), Color3.fromRGB(150, 115, 245))
	for _, s in { -10.4, 10.4 } do
		deco(tramp, "Rim", Vector3.new(0.9, 1.5, 21.7), CFrame.new(s, 0.75, 151), WHITE)
		deco(tramp, "Rim", Vector3.new(20, 1.5, 0.9), CFrame.new(0, 0.75, 151 + s), WHITE)
	end
	for a = 0, 3 do
		for b = 0, 3 do
			deco(tramp, "Bubble", Vector3.one * 3.6, CFrame.new(-7.2 + a * 4.8, 1.2, 143.8 + b * 4.8), PLOT_COLORS[(a + b * 2) % 8 + 1], { Shape = BALL })
		end
	end
	tramp.PrimaryPart = pad

	for i = 0, 2 do -- flags between the lamp posts
		local z = 30 + i * 44
		for k = 0, 10 do
			local t = k / 10
			local sag = 1.8 * (1 - (2 * t - 1) ^ 2)
			deco(scenery, "Flag", Vector3.new(1.3, 1.3, 0.12), CFrame.new(-15 + t * 30, 9 - sag, z) * CFrame.Angles(0, 0, math.rad(45)), PLOT_COLORS[(k + i) % 8 + 1], { CastShadow = false })
		end
	end
	for _, side in { -1, 1 } do -- benches and flower beds on the plaza's back edge
		local seat = CFrame.new(side * 19, 0, -14) * CFrame.Angles(0, math.rad(side * 125), 0)
		part(scenery, "Bench", Vector3.new(7, 0.5, 2), seat * CFrame.new(0, 1.7, 0), Color3.fromRGB(205, 150, 110))
		part(scenery, "Bench", Vector3.new(7, 1.6, 0.4), seat * CFrame.new(0, 3, 1), Color3.fromRGB(205, 150, 110))
		for _, x in { -2.8, 2.8 } do part(scenery, "BenchLeg", Vector3.new(0.5, 1.5, 1.8), seat * CFrame.new(x, 0.75, 0), WHITE) end
		for i = 0, 2 do
			local z = 41 + i * 44 -- between the lamps and the factory paths
			part(scenery, "Bed", Vector3.new(4.4, 0.9, 12), CFrame.new(side * 17.5, 0.45, z), WHITE)
			deco(scenery, "Soil", Vector3.new(3.6, 0.2, 11.2), CFrame.new(side * 17.5, 0.95, z), Color3.fromRGB(140, 100, 80))
			for k = 0, 9 do
				local at = CFrame.new(side * 17.5 + (k % 2 - 0.5) * 1.8, 1.7, z - 4.9 + k * 1.08)
				deco(scenery, "Stem", Vector3.new(0.18, 1.4, 0.18), at * CFrame.new(0, -0.3, 0), Color3.fromRGB(80, 170, 85))
				deco(scenery, "Petals", Vector3.one * 1.1, at * CFrame.new(0, 0.5, 0), PLOT_COLORS[(k * 3 + i) % 8 + 1], { Shape = BALL })
			end
		end
	end

	local boards = group(world, "Folder", "Boards")
	board(boards, "Earned", "🏆 Top Earners", -16, -45, 180)
	board(boards, "Rebirths", "🔄 This Server", 16, -45, 180)

	local rng = Random.new(7)
	local greens = { Color3.fromRGB(90, 190, 95), Color3.fromRGB(255, 165, 200), Color3.fromRGB(130, 215, 120), Color3.fromRGB(120, 205, 190) }
	for i = 0, 9 do
		local z = -46 + i * 24
		tree(scenery, -75 - rng:NextNumber(0, 6), z + rng:NextNumber(-6, 6), rng:NextNumber(0.9, 1.3), greens[i % 4 + 1])
		tree(scenery, 75 + rng:NextNumber(0, 6), z + rng:NextNumber(-6, 6), rng:NextNumber(0.9, 1.3), greens[(i + 1) % 4 + 1])
	end
	for i = 0, 8 do
		tree(scenery, -72 + i * 18, -53 - rng:NextNumber(0, 3), rng:NextNumber(1.1, 1.8), greens[(i + 2) % 4 + 1])
		tree(scenery, -72 + i * 18, 169 + rng:NextNumber(0, 3), rng:NextNumber(1.1, 1.8), greens[(i + 3) % 4 + 1])
	end
	for i = 0, 3 do for _, x in { -16, 16 } do lamp(scenery, x, 30 + i * 44) end end
	for i = 1, 40 do -- flowers
		local x, z = rng:NextNumber(-80, 80), rng:NextNumber(163, 174)
		if i % 2 == 0 then z = rng:NextNumber(-58, -46) end
		deco(scenery, "Flower", Vector3.new(0.9, 0.9, 0.9), CFrame.new(x, 0.5, z), PLOT_COLORS[i % 8 + 1], { Shape = BALL })
	end
	for i = 1, 10 do -- clouds
		local cf = CFrame.new(rng:NextNumber(-120, 120), rng:NextNumber(75, 105), rng:NextNumber(-90, 200))
		for k = -1, 1 do
			deco(scenery, "Cloud", Vector3.new(16, 9, 11) * (k == 0 and 1.3 or 0.9), cf * CFrame.new(k * 10, k == 0 and 2 or 0, 0), WHITE, { CastShadow = false })
			local puff = Instance.new("SpecialMesh")
			puff.MeshType = Enum.MeshType.Sphere
			puff.Parent = scenery:GetChildren()[#scenery:GetChildren()]
		end
	end

	local shops, plots = group(world, "Folder", "Shops"), group(world, "Folder", "Plots")
	for _, shop in Config.Shops do buildShop(shops, shop) end
	for i = 1, Config.PLOT_COUNT do buildPlot(plots, i) end
	return world
end

return World
