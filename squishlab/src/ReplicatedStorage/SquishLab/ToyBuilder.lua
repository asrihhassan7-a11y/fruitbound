-- Squish Lab ToyBuilder (ModuleScript: ReplicatedStorage.SquishLab.ToyBuilder)
-- Builds a toy Model from saved toy data. Used for held tools (server) and previews (client).
-- Model.PrimaryPart = "Root". Slime/squishy Root has SpecialMesh "Squish" (animated via Scale).
local Config = require(script.Parent:WaitForChild("Config"))

local ToyBuilder = {}
local RAINBOW = {
	Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 230, 70),
	Color3.fromRGB(100, 220, 100), Color3.fromRGB(80, 160, 255), Color3.fromRGB(170, 100, 240),
}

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

local function weldTo(root, p)
	local w = Instance.new("Weld")
	w.Part0 = root
	w.Part1 = p
	w.C0 = root.CFrame:ToObjectSpace(p.CFrame)
	w.Parent = p
end

local function mesh(p, meshType)
	local m = Instance.new("SpecialMesh")
	m.Name = "Squish"
	m.MeshType = meshType
	m.Parent = p
	return m
end

local function emitter(parent, name, color, props)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = NumberRange.new(3, 6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	for k, v in props or {} do e[k] = v end
	e.Parent = parent
	return e
end

local function addSurfaceBits(model, root, count, radius, height, color, size, shape)
	local rng = Random.new(count * 7 + math.floor(radius * 10))
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = radius * rng:NextNumber(0.35, 0.85)
		local p = newPart(model, {
			Name = "Bit", Shape = shape, Size = size,
			Color = typeof(color) == "table" and color[(i - 1) % #color + 1] or color,
			CFrame = CFrame.new(math.cos(a) * r, height, math.sin(a) * r) * CFrame.Angles(0, a, rng:NextNumber(0, 1.5)),
		})
		weldTo(root, p)
	end
end

local function buildSlime(model, toy, color)
	local style = toy.opt
	local root = newPart(model, { Name = "Root", Size = Vector3.new(2.2, 1.1, 2.2), Color = color })
	mesh(root, Enum.MeshType.Sphere)
	if style == "Glossy" then root.Reflectance = 0.25
	elseif style == "Clear" then root.Transparency = 0.35; root.Reflectance = 0.1
	elseif style == "Glow" then root.Material = Enum.Material.Neon end
	local accent = color:Lerp(Color3.new(1, 1, 1), 0.6)
	if toy.addin == "foam" then
		addSurfaceBits(model, root, 10, 0.9, 0.3, { accent, Color3.fromRGB(255, 255, 255), color:Lerp(Color3.new(0, 0, 0), 0.2) }, Vector3.new(0.22, 0.22, 0.22), Enum.PartType.Ball)
	elseif toy.addin == "sprinkles" then
		addSurfaceBits(model, root, 12, 0.9, 0.42, RAINBOW, Vector3.new(0.3, 0.07, 0.07), Enum.PartType.Block)
	end
	return root
end

local function buildSquishy(model, toy, color)
	local shape = toy.opt
	local size, meshType = Vector3.new(1.8, 1.5, 1.8), Enum.MeshType.Sphere
	if shape == "Block" then size, meshType = Vector3.new(1.6, 1.4, 1.6), Enum.MeshType.Brick
	elseif shape == "Mochi" then size, meshType = Vector3.new(1.9, 1.3, 1.9), Enum.MeshType.Head end
	local root = newPart(model, { Name = "Root", Size = size, Color = color })
	mesh(root, meshType)
	local fz = -size.Z / 2 + (shape == "Block" and -0.01 or 0.12)
	local dark = Color3.fromRGB(40, 30, 40)
	for _, x in { -0.35, 0.35 } do
		weldTo(root, newPart(model, { Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(0.22, 0.22, 0.22), Color = dark, CFrame = CFrame.new(x, 0.15, fz) }))
		weldTo(root, newPart(model, { Name = "Cheek", Shape = Enum.PartType.Ball, Size = Vector3.new(0.16, 0.16, 0.16), Color = Color3.fromRGB(255, 130, 160), CFrame = CFrame.new(x * 1.45, -0.08, fz + 0.04) }))
	end
	weldTo(root, newPart(model, { Name = "Mouth", Size = Vector3.new(0.18, 0.06, 0.05), Color = dark, CFrame = CFrame.new(0, -0.08, fz) }))
	if toy.addin == "sprinkles" then
		addSurfaceBits(model, root, 10, 0.7, size.Y / 2 - 0.05, RAINBOW, Vector3.new(0.28, 0.07, 0.07), Enum.PartType.Block)
	elseif toy.addin == "rainbow" then
		for i, c in RAINBOW do
			local band = newPart(model, { Name = "Band", Size = Vector3.new(size.X * 0.92, 0.06, 0.06), Color = c,
				CFrame = CFrame.new(0, size.Y / 2 - 0.12 - i * 0.07, -size.Z / 2 + 0.05 + (shape == "Block" and -0.05 or 0.25)) })
			if i > 3 then band.Transparency = 1 end
			weldTo(root, band)
		end
	end
	return root
end

local function buildSpinner(model, toy, color)
	local arms = ({ Duo = 2, Tri = 3, Quad = 4 })[toy.opt] or 3
	local metal = Color3.fromRGB(210, 215, 225)
	-- spins around the X axis; parts lie in the Y/Z plane
	local root = newPart(model, { Name = "Root", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, 0.75, 0.75), Color = metal, Reflectance = 0.3 })
	weldTo(root, newPart(model, { Name = "Cap", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 0.45, 0.45), Color = color:Lerp(Color3.new(1, 1, 1), 0.3) }))
	for i = 1, arms do
		local a = (i - 1) / arms * math.pi * 2
		local c = (toy.addin == "rainbow") and RAINBOW[(i - 1) % #RAINBOW + 1] or color
		local dir = CFrame.Angles(a, 0, 0)
		weldTo(root, newPart(model, { Name = "Arm", Size = Vector3.new(0.3, 0.5, 1.2), Color = c, CFrame = dir * CFrame.new(0, 0, 0.75) }))
		local weight = newPart(model, { Name = "Weight", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.38, 0.8, 0.8), Color = c, CFrame = dir * CFrame.new(0, 0, 1.4) })
		weldTo(root, weight)
		local center = newPart(model, { Name = "Bearing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.42, 0.45, 0.45),
			Color = toy.addin == "led" and color:Lerp(Color3.new(1, 1, 1), 0.4) or metal, Reflectance = toy.addin == "led" and 0 or 0.3,
			Material = toy.addin == "led" and Enum.Material.Neon or Enum.Material.SmoothPlastic, CFrame = dir * CFrame.new(0, 0, 1.4) })
		weldTo(root, center)
	end
	return root
end

function ToyBuilder.Build(toy)
	local model = Instance.new("Model")
	model.Name = "Toy"
	local c = Config.ColorById[toy.color]
	local color = c and c.color or Color3.new(1, 1, 1)
	local root
	if toy.kind == "slime" then root = buildSlime(model, toy, color)
	elseif toy.kind == "squishy" then root = buildSquishy(model, toy, color)
	else root = buildSpinner(model, toy, color) end
	model.PrimaryPart = root

	emitter(root, "Burst", color:Lerp(Color3.new(1, 1, 1), 0.3))
	if toy.addin == "glitter" then
		emitter(root, "Glitter", Color3.new(1, 1, 1), { Rate = 6, Speed = NumberRange.new(0.2, 0.6), LightEmission = 1,
			Size = NumberSequence.new(0.12), Lifetime = NumberRange.new(0.5, 1) })
	elseif toy.addin == "stars" then
		local s = Instance.new("Sparkles")
		s.SparkleColor = color:Lerp(Color3.new(1, 1, 1), 0.5)
		s.Parent = root
	end
	return model
end

return ToyBuilder
