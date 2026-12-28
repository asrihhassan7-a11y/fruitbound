-- Builds a toy Model from toy data. Used for held tools, factory lines and UI previews.
-- Model.PrimaryPart = "Root". Squeezable toys have a SpecialMesh "Squish" on Root (animated by Scale).
local Config = require(script.Parent:WaitForChild("Config"))

local ToyBuilder = {}
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local DARK, BLUSH = Color3.fromRGB(40, 30, 40), Color3.fromRGB(255, 130, 160)
local METAL = Color3.fromRGB(210, 215, 225)
local RAINBOW = {
	Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 230, 70),
	Color3.fromRGB(100, 220, 100), Color3.fromRGB(80, 160, 255), Color3.fromRGB(170, 100, 240),
}
local BALL, BLOCK, CYL = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder

local function newPart(model, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do p[k] = v end
	p.Parent = model
	return p
end

-- part welded to the toy's root
local function bit(root, props)
	local p = newPart(root.Parent, props)
	local w = Instance.new("Weld")
	w.Part0 = root
	w.Part1 = p
	w.C0 = root.CFrame:ToObjectSpace(p.CFrame)
	w.Parent = p
	return p
end

local function mesh(p, meshType)
	local m = Instance.new("SpecialMesh")
	m.Name = "Squish"
	m.MeshType = meshType
	m.Parent = p
end

local function fade(from) return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, 0) }) end

local function emitter(parent, name, color, props)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.6
	e.Size = fade(0.25)
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = NumberRange.new(3, 6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	for k, v in props or {} do e[k] = v end
	e.Parent = parent
end

local function topBits(root, count, radius, height, colors, size, shape)
	local rng = Random.new(count * 7 + math.floor(radius * 10))
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = radius * rng:NextNumber(0.35, 0.85)
		bit(root, { Name = "Bit", Shape = shape, Size = size, Color = colors[(i - 1) % #colors + 1],
			CFrame = CFrame.new(math.cos(a) * r, height, math.sin(a) * r) * CFrame.Angles(0, a, rng:NextNumber(0, 1.5)) })
	end
end

local function face(root, z, scale, y)
	scale, y = scale or 1, y or 0
	for _, x in { -0.35 * scale, 0.35 * scale } do
		bit(root, { Name = "Eye", Shape = BALL, Size = Vector3.one * 0.24 * scale, Color = DARK, CFrame = CFrame.new(x, y + 0.15 * scale, z) })
		bit(root, { Name = "Shine", Shape = BALL, Size = Vector3.one * 0.09 * scale, Color = WHITE, Material = Enum.Material.Neon,
			CFrame = CFrame.new(x + 0.05 * scale, y + 0.21 * scale, z - 0.09 * scale) })
		bit(root, { Name = "Cheek", Shape = BALL, Size = Vector3.one * 0.17 * scale, Color = BLUSH, CFrame = CFrame.new(x * 1.5, y - 0.06 * scale, z + 0.05) })
	end
	bit(root, { Name = "Mouth", Size = Vector3.new(0.18, 0.06, 0.05) * scale, Color = DARK, CFrame = CFrame.new(0, y - 0.05 * scale, z - 0.02) })
end

local builders = {}

function builders.slime(model, toy, color)
	local root = newPart(model, { Name = "Root", Size = Vector3.new(2.2, 1.15, 2.2), Color = color })
	mesh(root, Enum.MeshType.Sphere)
	if toy.opt == "Glossy" then root.Reflectance = 0.2
	elseif toy.opt == "Clear" then root.Transparency = 0.35; root.Reflectance = 0.1
	elseif toy.opt == "Glow" then root.Material = Enum.Material.Neon end
	-- a melting puddle, a few bubbles and a highlight make it read as slime, not as a ball
	local puddle = bit(root, { Name = "Puddle", Size = Vector3.new(2.9, 0.5, 2.7), Color = color, Material = root.Material, Transparency = root.Transparency, CFrame = CFrame.new(0, -0.42, 0) })
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Sphere
	round.Parent = puddle
	bit(root, { Name = "Highlight", Shape = BALL, Size = Vector3.one * 0.3, Color = WHITE, Transparency = 0.25, CFrame = CFrame.new(-0.5, 0.36, -0.45) })
	for i, at in { Vector3.new(0.45, 0.3, -0.5), Vector3.new(0.1, 0.42, 0.35), Vector3.new(-0.75, 0.12, 0.1) } do
		bit(root, { Name = "Bubble", Shape = BALL, Size = Vector3.one * (0.5 - i * 0.07), Color = color:Lerp(WHITE, 0.15), Material = root.Material, Transparency = root.Transparency, CFrame = CFrame.new(at) })
	end
	if toy.addin == "foam" then
		topBits(root, 14, 0.9, 0.36, { color:Lerp(WHITE, 0.6), WHITE, color:Lerp(BLACK, 0.2) }, Vector3.one * 0.22, BALL)
	elseif toy.addin == "sprinkles" then
		topBits(root, 14, 0.9, 0.46, RAINBOW, Vector3.new(0.3, 0.08, 0.08), BLOCK)
	end
	return root
end

function builders.squishy(model, toy, color)
	local size, meshType = Vector3.new(1.8, 1.5, 1.8), Enum.MeshType.Sphere
	if toy.opt == "Block" then size, meshType = Vector3.new(1.6, 1.4, 1.6), Enum.MeshType.Brick
	elseif toy.opt == "Mochi" then size = Vector3.new(2, 1.25, 1.9) end
	local root = newPart(model, { Name = "Root", Size = size, Color = color })
	mesh(root, meshType)
	face(root, -size.Z / 2 + (toy.opt == "Block" and -0.01 or 0.1))
	if toy.opt == "Kitty" then
		for _, x in { -0.5, 0.5 } do
			bit(root, { Name = "Ear", Size = Vector3.new(0.45, 0.45, 0.25), Color = color, CFrame = CFrame.new(x, 0.62, -0.1) * CFrame.Angles(0, 0, math.rad(45)) })
			bit(root, { Name = "Ear", Size = Vector3.new(0.26, 0.26, 0.27), Color = BLUSH, CFrame = CFrame.new(x, 0.62, -0.12) * CFrame.Angles(0, 0, math.rad(45)) })
		end
	end
	if toy.addin == "sprinkles" then
		topBits(root, 12, 0.6, size.Y / 2 - 0.08, RAINBOW, Vector3.new(0.28, 0.08, 0.08), BLOCK)
	elseif toy.addin == "rainbow" then
		for i, c in RAINBOW do
			local z = (i - 3.5) * 0.2
			local lift = toy.opt == "Block" and size.Y / 2 or size.Y / 2 * math.sqrt(math.max(0.05, 1 - (z / (size.Z / 2)) ^ 2))
			bit(root, { Name = "Band", Size = Vector3.new(0.75, 0.12, 0.2), Color = c, CFrame = CFrame.new(0, lift, z) })
		end
	end
	return root
end

function builders.spinner(model, toy, color)
	local arms = ({ Duo = 2, Tri = 3, Quad = 4, Star = 5 })[toy.opt] or 3
	local led = toy.addin == "led"
	-- spins around the X axis; parts lie in the Y/Z plane
	local root = newPart(model, { Name = "Root", Shape = CYL, Size = Vector3.new(0.45, 0.75, 0.75), Color = METAL, Reflectance = 0.2 })
	bit(root, { Name = "Cap", Shape = CYL, Size = Vector3.new(0.5, 0.45, 0.45), Color = color:Lerp(WHITE, 0.3) })
	for i = 1, arms do
		local c = (toy.addin == "rainbow") and RAINBOW[(i - 1) % #RAINBOW + 1] or color
		local dir = CFrame.Angles((i - 1) / arms * math.pi * 2, 0, 0)
		local w = arms == 5 and 0.62 or 0.8
		bit(root, { Name = "Arm", Size = Vector3.new(0.3, 0.42, 1.2), Color = c, CFrame = dir * CFrame.new(0, 0, 0.75) })
		bit(root, { Name = "Weight", Shape = CYL, Size = Vector3.new(0.38, w, w), Color = c, CFrame = dir * CFrame.new(0, 0, 1.4) })
		bit(root, { Name = "Bearing", Shape = CYL, Size = Vector3.new(0.42, w * 0.56, w * 0.56), CFrame = dir * CFrame.new(0, 0, 1.4),
			Color = led and color:Lerp(WHITE, 0.4) or METAL, Material = led and Enum.Material.Neon or Enum.Material.SmoothPlastic })
	end
	return root
end

function builders.popit(model, toy, color)
	local cols, rows = 3, 3
	if toy.opt == "Tall" then cols, rows = 2, 4 end
	local round, step = toy.opt == "Round", 0.52
	local size = Vector3.new(cols * step + 0.3, rows * step + 0.3, 0.28)
	local root = newPart(model, { Name = "Root", Size = size, Color = color })
	if round then
		root.Shape = CYL
		root.Size = Vector3.new(0.28, 2.15, 2.15)
		root.CFrame = CFrame.Angles(0, math.rad(90), 0)
	end
	local n = 0
	local function bubble(x, y)
		n += 1
		local rainbow = toy.addin == "rainbow"
		bit(root, { Name = "Bubble", Shape = BALL, Size = Vector3.one * 0.42, CFrame = CFrame.new(x, y, -0.14),
			Color = rainbow and RAINBOW[(n - 1) % #RAINBOW + 1] or color:Lerp(WHITE, 0.35),
			Material = toy.addin == "led" and Enum.Material.Neon or Enum.Material.SmoothPlastic })
	end
	if round then
		bubble(0, 0)
		for i = 1, 6 do local a = i / 6 * math.pi * 2; bubble(math.cos(a) * 0.66, math.sin(a) * 0.66) end
	else
		for y = 1, rows do
			for x = 1, cols do bubble((x - (cols + 1) / 2) * step, ((rows + 1) / 2 - y) * step) end
		end
	end
	return root
end

function builders.cube(model, toy, color)
	local root = newPart(model, { Name = "Root", Size = Vector3.one * 1.4, Color = color })
	mesh(root, Enum.MeshType.Brick)
	local led = toy.addin == "led"
	local mat = led and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local accent = color:Lerp(WHITE, 0.45)
	local faces = { CFrame.new(), CFrame.Angles(0, math.rad(90), 0), CFrame.Angles(0, math.rad(180), 0), CFrame.Angles(0, math.rad(-90), 0), CFrame.Angles(math.rad(90), 0, 0) }
	for f, turn in faces do
		local function on(x, y, size, c, shape)
			bit(root, { Name = "Button", Shape = shape or BLOCK, Size = size, Color = c, Material = mat, CFrame = turn * CFrame.new(x, y, -0.72) })
		end
		if toy.opt == "Dice" then
			local pips = ({ { { 0, 0 } }, { { -0.3, -0.3 }, { 0.3, 0.3 } }, { { -0.35, -0.35 }, { 0, 0 }, { 0.35, 0.35 } },
				{ { -0.3, -0.3 }, { 0.3, 0.3 }, { -0.3, 0.3 }, { 0.3, -0.3 } }, { { -0.35, -0.35 }, { 0.35, 0.35 }, { -0.35, 0.35 }, { 0.35, -0.35 }, { 0, 0 } } })[f]
			for i, p in pips do on(p[1], p[2], Vector3.one * 0.28, toy.addin == "rainbow" and RAINBOW[i] or WHITE, BALL) end
		elseif toy.opt == "Puzzle" then
			for x = -1, 1 do
				for y = -1, 1 do
					local i = (x + y * 3 + f * 2) % 6 + 1
					on(x * 0.44, y * 0.44, Vector3.new(0.38, 0.38, 0.08), toy.addin == "rainbow" and RAINBOW[i] or (i % 2 == 0 and accent or color:Lerp(BLACK, 0.25)))
				end
			end
		else
			local c = toy.addin == "rainbow" and RAINBOW[f] or accent
			if f % 2 == 1 then
				for _, x in { -0.32, 0.32 } do for _, y in { -0.32, 0.32 } do on(x, y, Vector3.one * 0.34, c, BALL) end end
			else
				on(0, 0.1, Vector3.one * 0.6, c, BALL)
				on(0, -0.45, Vector3.new(0.8, 0.16, 0.16), METAL)
			end
		end
	end
	return root
end

function builders.orb(model, toy, color)
	local root = newPart(model, { Name = "Root", Shape = BALL, Size = Vector3.one * 1.7, Color = color:Lerp(WHITE, 0.3), Transparency = 0.55, Reflectance = 0.1 })
	mesh(root, Enum.MeshType.Sphere)
	bit(root, { Name = "Core", Shape = BALL, Size = Vector3.one * 0.75, Color = color:Lerp(WHITE, 0.35), Material = Enum.Material.Neon })
	local function ring(tilt, radius, count, thick)
		for i = 1, count do
			local a = i / count * math.pi * 2
			bit(root, { Name = "Ring", Size = Vector3.new(radius * math.pi * 2 / count * 1.08, thick, thick), Material = Enum.Material.Neon,
				Color = toy.addin == "rainbow" and RAINBOW[(i - 1) % 6 + 1] or color, CFrame = tilt * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, radius) })
		end
	end
	if toy.opt == "Saturn" then
		ring(CFrame.Angles(math.rad(22), 0, 0), 1.35, 18, 0.12)
		ring(CFrame.Angles(math.rad(22), 0, 0), 1.12, 18, 0.07)
	elseif toy.opt == "Atom" then
		for i = 0, 2 do ring(CFrame.Angles(0, 0, math.rad(i * 60)) * CFrame.Angles(math.rad(20), 0, 0), 1.15, 14, 0.06) end
	else
		for i = 1, 8 do -- lightning arms inside the glass
			bit(root, { Name = "Bolt", Size = Vector3.new(0.06, 0.06, 0.62), Color = toy.addin == "rainbow" and RAINBOW[(i - 1) % 6 + 1] or color:Lerp(WHITE, 0.5), Material = Enum.Material.Neon,
				CFrame = CFrame.Angles(i * 1.9, i * 0.8, 0) * CFrame.new(0, 0, 0.5) })
		end
	end
	return root
end

function builders.worm(model, toy, color)
	local root = newPart(model, { Name = "Root", Size = Vector3.one * 0.95, Color = color, CFrame = CFrame.new() })
	mesh(root, Enum.MeshType.Sphere)
	face(root, -0.42, 0.7, 0.05)
	for _, x in { -0.18, 0.18 } do
		bit(root, { Name = "Feeler", Size = Vector3.new(0.07, 0.4, 0.07), Color = DARK, CFrame = CFrame.new(x, 0.58, 0) * CFrame.Angles(0, 0, -x * 1.5) })
		bit(root, { Name = "Tip", Shape = BALL, Size = Vector3.one * 0.17, Color = BLUSH, CFrame = CFrame.new(x * 1.7, 0.78, 0) })
	end
	local dark = color:Lerp(BLACK, 0.25)
	for i = 1, 6 do
		local at = Vector3.new(math.sin(i * 1.1) * 0.3, math.cos(i * 1.3) * 0.12 - 0.08, i * 0.42)
		if toy.opt == "Curly" then at = Vector3.new(math.sin(i * 0.75) * 0.95, -0.05, 0.3 + (1 - math.cos(i * 0.75)) * 0.75) end
		local c = toy.addin == "rainbow" and RAINBOW[i] or toy.opt == "Striped" and i % 2 == 1 and dark or color
		bit(root, { Name = "Segment", Shape = BALL, Size = Vector3.one * (0.86 - i * 0.06), Color = c, CFrame = CFrame.new(at) })
	end
	if toy.addin == "sprinkles" then topBits(root, 7, 0.4, 0.42, RAINBOW, Vector3.new(0.2, 0.07, 0.07), BLOCK) end
	return root
end

function builders.slinky(model, toy, color)
	local root = newPart(model, { Name = "Root", Shape = CYL, Size = Vector3.new(0.22, 1.3, 1.3), Color = color, CFrame = CFrame.Angles(0, 0, math.rad(90)) + Vector3.new(toy.opt == "Arch" and -0.85 or 0, -0.6, 0) })
	local count = 9
	for i = 1, count do
		local t = i / count
		local cf
		if toy.opt == "Arch" then
			local a = t * math.pi
			cf = CFrame.new(-math.cos(a) * 0.85, math.sin(a) * 0.95 - 0.6, 0) * CFrame.Angles(0, 0, math.rad(90) - a)
		elseif toy.opt == "Twist" then
			cf = CFrame.new(math.sin(t * 5) * 0.28, t * 1.5 - 0.6, math.cos(t * 5) * 0.28 - 0.28) * CFrame.Angles(0, 0, math.rad(90) + math.sin(t * 5) * 0.25)
		else
			cf = CFrame.new(0, t * 1.5 - 0.6, 0) * CFrame.Angles(0, 0, math.rad(90))
		end
		bit(root, { Name = "Coil", Shape = CYL, Size = Vector3.new(0.09, 1.2, 1.2), CFrame = cf,
			Color = toy.addin == "rainbow" and RAINBOW[(i - 1) % 6 + 1] or color:Lerp(WHITE, i % 2 * 0.35),
			Material = toy.addin == "led" and Enum.Material.Neon or Enum.Material.SmoothPlastic })
	end
	return root
end

-- pets and eggs go through the same path as toys: { kind = "pet", opt = pet id }
function ToyBuilder.PetToy(id, gold) return { kind = "pet", opt = id, color = "pet", addin = "none", rarity = 1, finish = gold and "golden" or "normal" } end
function ToyBuilder.EggToy(id) return { kind = "egg", opt = id, color = "egg", addin = "none", rarity = 1, finish = "normal" } end

function builders.egg(model, toy)
	local egg = Config.Eggs[toy.opt]
	local root = newPart(model, { Name = "Root", Size = Vector3.new(1.7, 2.1, 1.7), Color = egg.color, CFrame = CFrame.new() })
	mesh(root, Enum.MeshType.Sphere)
	for i = 1, 9 do
		local a, y = i * 2.4, -0.7 + i * 0.16
		local r = 0.85 * math.sqrt(1 - (y / 1.05) ^ 2) - 0.06
		bit(root, { Name = "Spot", Shape = BALL, Size = Vector3.one * (0.3 + i % 3 * 0.08), Color = egg.spots, CFrame = CFrame.new(math.cos(a) * r, y, math.sin(a) * r) })
	end
	return root
end

function builders.pet(model, toy, color)
	local pet = Config.PetById[toy.opt]
	if toy.finish ~= "golden" then color = pet.color end
	local accent = pet.dark and DARK or color:Lerp(BLACK, 0.22)
	local root = newPart(model, { Name = "Root", Size = Vector3.new(1.5, 1.35, 1.35), Color = color, CFrame = CFrame.new() })
	mesh(root, pet.box and Enum.MeshType.Brick or Enum.MeshType.Sphere)
	face(root, pet.box and -0.7 or -0.6, 1)
	bit(root, { Name = "Belly", Shape = BALL, Size = Vector3.one * 0.95, Color = color, CFrame = CFrame.new(0, -0.55, 0.45) })
	for _, x in { -0.38, 0.38 } do
		for _, z in { -0.1, 0.75 } do bit(root, { Name = "Foot", Shape = BALL, Size = Vector3.one * 0.4, Color = accent, CFrame = CFrame.new(x, -0.95, z) }) end
		local side = x > 0 and 1 or -1
		if pet.ears == "point" then bit(root, { Name = "Ear", Size = Vector3.new(0.42, 0.42, 0.22), Color = accent, CFrame = CFrame.new(x * 1.2, 0.6, 0) * CFrame.Angles(0, 0, math.rad(45)) })
		elseif pet.ears == "round" then bit(root, { Name = "Ear", Shape = BALL, Size = Vector3.one * 0.5, Color = accent, CFrame = CFrame.new(x * 1.25, 0.6, 0) })
		elseif pet.ears == "long" then bit(root, { Name = "Ear", Size = Vector3.new(0.28, 1, 0.18), Color = color, CFrame = CFrame.new(x * 0.75, 1, 0) * CFrame.Angles(0, 0, -side * 0.15) })
		elseif pet.ears == "flop" then bit(root, { Name = "Ear", Size = Vector3.new(0.22, 0.75, 0.42), Color = accent, CFrame = CFrame.new(side * 0.8, 0.2, 0) * CFrame.Angles(0, 0, side * 0.25) })
		elseif pet.ears == "bulb" then
			bit(root, { Name = "Stalk", Size = Vector3.new(0.08, 0.5, 0.08), Color = DARK, CFrame = CFrame.new(x * 0.8, 0.85, 0) })
			bit(root, { Name = "Bulb", Shape = BALL, Size = Vector3.one * 0.26, Color = Color3.fromRGB(255, 230, 90), Material = Enum.Material.Neon, CFrame = CFrame.new(x * 0.8, 1.15, 0) })
		end
		if pet.wings then
			for i = 0, 2 do bit(root, { Name = "Wing", Size = Vector3.new(0.75 - i * 0.15, 0.2, 0.32), Color = i % 2 == 0 and accent or color:Lerp(WHITE, 0.4), CFrame = CFrame.new(side * 1, 0.3 - i * 0.2, 0.4) * CFrame.Angles(0, 0, side * 0.5) }) end
		end
		if pet.dark then bit(root, { Name = "Patch", Shape = BALL, Size = Vector3.one * 0.42, Color = DARK, CFrame = CFrame.new(side * 0.36, 0.14, -0.46) }) end
	end
	if pet.ears == "tuft" then
		for i = -1, 1 do bit(root, { Name = "Tuft", Size = Vector3.new(0.14, 0.5, 0.14), Color = accent, CFrame = CFrame.new(i * 0.16, 0.8, 0) * CFrame.Angles(0, 0, -i * 0.45) }) end
		bit(root, { Name = "Beak", Size = Vector3.new(0.3, 0.2, 0.3), Color = Color3.fromRGB(255, 150, 50), CFrame = CFrame.new(0, -0.02, -0.75) * CFrame.Angles(0, math.rad(45), 0) })
	elseif pet.ears == "horn" then
		bit(root, { Name = "Horn", Size = Vector3.new(0.9, 0.2, 0.2), Shape = CYL, Color = Color3.fromRGB(255, 210, 80), Material = Enum.Material.Neon, CFrame = CFrame.new(0, 1, -0.3) * CFrame.Angles(0, 0, math.rad(90)) })
		for i = 1, 5 do bit(root, { Name = "Mane", Shape = BALL, Size = Vector3.one * 0.42, Color = RAINBOW[i], CFrame = CFrame.new(0, 0.75 - i * 0.2, 0.25 + i * 0.13) }) end
	end
	if pet.stripes then
		for i = 0, 2 do bit(root, { Name = "Stripe", Size = Vector3.new(0.8 - i * 0.12, 0.1, 0.12), Color = DARK, CFrame = CFrame.new(0, 0.66 - i * 0.06, -0.05 + i * 0.22) }) end
	end
	bit(root, { Name = "Tail", Shape = BALL, Size = Vector3.one * 0.38, Color = accent, CFrame = CFrame.new(0, -0.3, 1) })
	return root
end

function ToyBuilder.Build(toy, plain)
	local model = Instance.new("Model")
	model.Name = "Toy"
	local c = Config.ColorById[toy.color]
	local color = c and c.color or WHITE
	local finish = Config.Finishes[toy.finish]
	if finish and finish.color then color = finish.color end
	local root = (builders[toy.kind] or builders.slime)(model, toy, color)
	model.PrimaryPart = root
	if toy.finish == "golden" then root.Reflectance = 0.35
	elseif toy.finish == "galaxy" and toy.kind ~= "orb" then root.Material = Enum.Material.Neon end
	if plain then return model end -- factory copies skip particles

	emitter(root, "Burst", color:Lerp(WHITE, 0.3))
	if toy.addin == "glitter" then
		emitter(root, "Glitter", WHITE, { Rate = 6, Speed = NumberRange.new(0.2, 0.6), LightEmission = 1, Size = fade(0.14), Lifetime = NumberRange.new(0.5, 1) })
	elseif toy.addin == "stars" then
		emitter(root, "Stars", color:Lerp(WHITE, 0.5), { Rate = 5, Speed = NumberRange.new(0.6, 1.4), LightEmission = 1, Texture = "rbxasset://textures/particles/sparkles_main.dds", Size = fade(0.35), Lifetime = NumberRange.new(0.8, 1.3) })
	end
	if toy.finish == "galaxy" then
		emitter(root, "Galaxy", Color3.fromRGB(200, 170, 255), { Rate = 10, Speed = NumberRange.new(0.3, 0.8), LightEmission = 1, Size = fade(0.12), Lifetime = NumberRange.new(1, 1.6) })
	end
	if (toy.rarity or 1) >= 5 then
		local rc = Config.Rarities[toy.rarity].color
		emitter(root, "Aura", rc, { Rate = 8, Speed = NumberRange.new(1, 2), LightEmission = 1, Size = fade(0.4), Lifetime = NumberRange.new(0.6, 1.1) })
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = rc, 9, 1.5
		light.Parent = root
	end
	return model
end

-- drops the smallest details, for phones and for things that move all the time
-- pictures in menus stay one size; the hand and the belts show the real one
function ToyBuilder.Grow(model, toy, most)
	local size = Config.Sizes[toy.size]
	local scale = size and math.min(size.scale, most or 10) or 1
	if scale ~= 1 then model:ScaleTo(scale) end
	return scale
end

function ToyBuilder.Lite(model, keep)
	local bits = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= model.PrimaryPart and d.Name ~= "Eye" then table.insert(bits, d) end
	end
	table.sort(bits, function(a, b) return a.Size.Magnitude > b.Size.Magnitude end)
	for i = keep + 1, #bits do bits[i]:Destroy() end
	return model
end

return ToyBuilder
