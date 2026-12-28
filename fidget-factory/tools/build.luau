-- lune run tools/build   ->  writes FidgetFactory.rbxl from /src with the map baked in
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Env = require("./env")

local g = Env.new()
local _, server = Env.install(g.game, ".")
local world = g.require(server.WorldBuilder).Build()
world.Parent = g.workspace

g.workspace.StreamingEnabled = false -- small map; everything is always there

g.game:GetService("TextChatService").ChatVersion = roblox.Enum.ChatVersion.TextChatService

local Lighting = g.game:GetService("Lighting")
Lighting.ClockTime = 13.5
Lighting.Brightness = 2.4
Lighting.Ambient = roblox.Color3.fromRGB(150, 140, 165)
Lighting.OutdoorAmbient = roblox.Color3.fromRGB(165, 160, 180)
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.5
local function effect(class, props)
	local e = roblox.Instance.new(class)
	for k, v in props do e[k] = v end
	e.Parent = Lighting
end
effect("Atmosphere", { Density = 0.22, Haze = 0.6, Color = roblox.Color3.fromRGB(205, 230, 255), Decay = roblox.Color3.fromRGB(255, 220, 240) })
effect("BloomEffect", { Intensity = 0.35, Size = 20, Threshold = 1.4 })
effect("ColorCorrectionEffect", { Saturation = 0.14, Contrast = 0.05 })
g.game:GetService("StarterGui").ScreenOrientation = roblox.Enum.ScreenOrientation.LandscapeSensor

for _, d in g.game:GetDescendants() do
	if d:GetAttribute("__id") then d:SetAttribute("__id", nil) end
end
fs.writeFile("FidgetFactory.rbxl", roblox.serializePlace(g.game))
local parts = 0
for _, d in world:GetDescendants() do if d:IsA("BasePart") then parts += 1 end end
print("Built FidgetFactory.rbxl, map parts: " .. parts)
