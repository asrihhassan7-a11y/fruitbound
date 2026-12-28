-- Every owner's most valuable toy, huge, turning above the entrance of their factory.
-- The server only sets the plot's "Best" attribute; each client draws the toys near it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local ToyBuilder = require(Shared:WaitForChild("ToyBuilder"))
local Store = require(script.Parent:WaitForChild("Store"))
local UI = require(script.Parent:WaitForChild("UI"))

local Showcase = {}
local SPOT = CFrame.new(0, 16, -20) -- above the arch, in the plot's own space
local SCALE = 2.6
local shown = {} -- [plot] = { key, model, turn }
local folder = Instance.new("Folder")
folder.Name = "FidgetShowcase"
folder.Parent = workspace

local function clear(plot)
	if shown[plot] then
		shown[plot].model:Destroy()
		shown[plot] = nil
	end
end

local function build(plot, key)
	local toy = Economy.ReadLook(key)
	if not toy then return end
	local model = ToyBuilder.Lite(ToyBuilder.Build(toy, true), UserInputService.TouchEnabled and 12 or 28)
	for _, d in model:GetDescendants() do
		if d:IsA("Weld") then d:Destroy() end
	end
	model:ScaleTo(SCALE)
	local rarity = Config.Rarities[toy.rarity]
	UI.New("BillboardGui", { Size = UDim2.fromScale(9, 1.5), StudsOffsetWorldSpace = Vector3.new(0, 5.4, 0), MaxDistance = 90, LightInfluence = 0, Parent = model.PrimaryPart }, {
		UI.New("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextScaled = true, FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"),
			Text = Economy.FullName(toy) .. " " .. Config.Kinds[toy.kind].name, TextColor3 = rarity.color:Lerp(UI.White, 0.35), TextStrokeColor3 = UI.Ink, TextStrokeTransparency = 0 }),
	})
	model.Parent = folder
	shown[plot] = { key = key, model = model, turn = model:GetPivot().Rotation }
end

function Showcase.Step(plots, now)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local range = Store.data.settings.effects and 130 or 50
	for _, plot in plots:GetChildren() do
		local floor = plot:FindFirstChild("Floor")
		local at = floor and floor.CFrame * SPOT
		local key = at and (at.Position - cam.CFrame.Position).Magnitude < range and plot:GetAttribute("Best") or nil
		if shown[plot] and shown[plot].key ~= key then clear(plot) end
		if key and not shown[plot] then build(plot, key) end
		local s = shown[plot]
		if s then s.model:PivotTo(at * CFrame.new(0, math.sin(now * 1.3) * 0.3, 0) * CFrame.Angles(0, now * 0.6, 0) * s.turn) end
	end
end

function Showcase.Start(plots)
	RunService.RenderStepped:Connect(function() Showcase.Step(plots, os.clock()) end)
end

return Showcase
