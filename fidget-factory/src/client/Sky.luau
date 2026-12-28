-- Day and night, and a tinted sky during events. Only a picture: every client works it out from
-- the server's clock, so everybody sees the same sky without the server sending anything.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("FidgetFactory"):WaitForChild("Config"))
local Store = require(script.Parent:WaitForChild("Store"))

local Sky = {}
local CYCLE = 600 -- seconds; three quarters of it is daytime
local FADE = TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local WHITE = Color3.new(1, 1, 1)
-- night stays bright enough to play and read every sign
local DAY = { ambient = Color3.fromRGB(150, 140, 165), outdoor = Color3.fromRGB(165, 160, 180), sun = 2.4 }
local NIGHT = { ambient = Color3.fromRGB(118, 108, 160), outdoor = Color3.fromRGB(105, 105, 165), sun = 1.4 }

-- time of day (0-24) and how much of a night it is (0-1)
function Sky.At(seconds)
	local t = seconds % CYCLE / CYCLE
	if t < 0.75 then return 8 + t / 0.75 * 9.5, 0 end
	if t < 0.8 then
		local p = (t - 0.75) / 0.05
		return 17.5 + p * 1.5, p
	end
	if t < 0.95 then return (19 + (t - 0.8) / 0.15 * 10) % 24, 1 end
	local p = (t - 0.95) / 0.05
	return 5 + p * 3, 1 - p
end

function Sky.Start(scenery)
	local phone = UserInputService.TouchEnabled
	local tint = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	local lamps, lit, shownEvent = {}, nil, nil
	for _, d in scenery:GetDescendants() do
		if d.Name == "Bulb" then table.insert(lamps, d) end
	end
	while true do
		local clock, night = 13.5, 0
		if Store.data.settings.effects then clock, night = Sky.At(workspace:GetServerTimeNow()) end
		Lighting.ClockTime = clock
		Lighting.Ambient = DAY.ambient:Lerp(NIGHT.ambient, night)
		Lighting.OutdoorAmbient = DAY.outdoor:Lerp(NIGHT.outdoor, night)
		Lighting.Brightness = DAY.sun + (NIGHT.sun - DAY.sun) * night

		local on = night > 0.4
		if on ~= lit then
			lit = on
			for _, bulb in lamps do
				local light = bulb:FindFirstChildOfClass("PointLight")
				if light then light.Enabled = on and not phone end
				bulb.Color = on and Color3.fromRGB(255, 235, 160) or Color3.fromRGB(255, 246, 215)
			end
		end

		local event = Store.data.settings.effects and Config.EventById[Store.Event() or ""] or nil
		if tint and event ~= shownEvent then
			shownEvent = event
			TweenService:Create(tint, FADE, { TintColor = event and WHITE:Lerp(event.color, 0.16) or WHITE }):Play()
		end
		task.wait(phone and 2 or 0.5)
	end
end

return Sky
