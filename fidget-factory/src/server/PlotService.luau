-- Gives each player a factory plot and mirrors their lines onto it. Lines carry attributes
-- (Kind, Opt, Color, AddIn, Finish, Rarity, Rate); clients animate the belts from those.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))

local PlotService = {}
local plots = {} -- [i] = { model, owner }
local byPlayer = {}

local function showLine(model, state)
	if model:GetAttribute("State") == state then return end
	model:SetAttribute("State", state)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p.Transparency = state == "open" and 0 or state == "locked" and 0.85 or 1
			p.CanCollide = state == "open" and p.Name ~= "Mouth" and p.Name ~= "Light" and p.Name ~= "Chimney" and p.Name ~= "Funnel"
		end
	end
	model.Bin.ProximityPrompt.Enabled = state ~= "empty"
end

local function setLine(model, i, data, double)
	local label = model.Machine.BillboardGui
	local line = data and data.lines[i]
	showLine(model, line and "open" or data and "locked" or "empty")
	local toy = line and Economy.FindToy(data, line.toy)
	label.Enabled = data ~= nil and i <= #data.lines + 1
	label.Title.Text = line and ("Line %d  •  Lv %d"):format(i, line.level) or "Line " .. i
	label.Info.Text = not data and "" or not line and "🔒 " .. Economy.Format(Config.LinePrices[i])
		or not toy and "Needs a toy!" or "+" .. Economy.FormatRate(Economy.LineRate(data, line, toy, double)) .. "/s"
	model.Chimney.Smoke.Enabled = toy ~= nil
	model.Light.Color = toy and Color3.fromRGB(110, 255, 130) or Color3.fromRGB(255, 90, 90)
	model:SetAttribute("Rate", toy and Economy.LineRate(data, line, toy, double) or 0)
	model:SetAttribute("Opt", toy and toy.opt)
	model:SetAttribute("Color", toy and toy.color)
	model:SetAttribute("AddIn", toy and toy.addin)
	model:SetAttribute("Finish", toy and toy.finish)
	model:SetAttribute("Size", toy and toy.size)
	model:SetAttribute("Rarity", toy and toy.rarity)
	model:SetAttribute("Kind", toy and toy.kind)
end

function PlotService.Setup(folder, onManage, onLike)
	for i = 1, Config.PLOT_COUNT do
		local plot = { model = folder["Plot" .. i], base = {} }
		plots[i] = plot
		plot.model.Entry.ProximityPrompt.Triggered:Connect(function(player)
			if plot.owner and plot.owner ~= player then onLike(player, plot.owner) end
		end)
		for l = 1, Config.LINE_COUNT do
			local line = plot.model.Lines["Line" .. l]
			line.Bin.ProximityPrompt.Triggered:Connect(function(player)
				if plot.owner == player then onManage(player, l) end
			end)
			setLine(line, l, nil)
		end
	end
end

function PlotService.Refresh(player, data, double)
	local plot = byPlayer[player]
	if not plot then return end
	plot.model.OwnerSign.SurfaceGui.Owner.Text = player.DisplayName .. "'s Fidget Factory" .. (data.stats.likes > 0 and "  ❤️ " .. Economy.Format(data.stats.likes) or "")
	local best = Economy.BestToy(data)
	plot.model:SetAttribute("Best", best and Economy.Look(best) or nil)
	for l = 1, Config.LINE_COUNT do setLine(plot.model.Lines["Line" .. l], l, data, double) end
end

-- which theme color each kind of part takes; "plot" colors come back with the classic theme
local PAINT = {
	BackWall = "wall", BackTrim = "accent", SideWall = "main", Pillar = "accent", PillarTop = "main", Arch = "main", Entry = "accent",
	Floor = "floor", Tile = "tile", Machine = "main", Rail = "accent", BinRim = "accent", Roof = "accent",
}
function PlotService.Theme(player, id)
	local plot = byPlayer[player]
	local theme = Config.ThemeById[id]
	if not plot or not theme then return end
	local main, floor, accent = theme.main, theme.floor, theme.accent
	local colors = main and { main = main, floor = floor, accent = accent, wall = main:Lerp(floor, 0.3), tile = floor:Lerp(main, 0.22) }
	for _, p in plot.model:GetDescendants() do
		local slot = p:IsA("BasePart") and PAINT[p.Name]
		if slot then
			plot.base[p] = plot.base[p] or p.Color
			p.Color = colors and colors[slot] or plot.base[p]
			p.Material = theme.glow and slot == "accent" and Enum.Material.Neon or Enum.Material.SmoothPlastic
		end
	end
end

function PlotService.Assign(player, data, double)
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			byPlayer[player] = plot
			plot.model:SetAttribute("OwnerId", player.UserId)
			PlotService.Refresh(player, data, double)
			return plot
		end
	end
	return nil -- server bigger than PLOT_COUNT: the factory still earns, it just isn't shown
end

function PlotService.Release(player)
	local plot = byPlayer[player]
	if not plot then return end
	PlotService.Theme(player, "classic")
	byPlayer[player], plot.owner = nil, nil
	plot.model:SetAttribute("OwnerId", nil)
	plot.model:SetAttribute("Best", nil)
	plot.model.OwnerSign.SurfaceGui.Owner.Text = "Empty Factory"
	for l = 1, Config.LINE_COUNT do setLine(plot.model.Lines["Line" .. l], l, nil) end
end

-- just inside the entrance, looking at the machines
function PlotService.HomeCFrame(player)
	local plot = byPlayer[player]
	return plot and plot.model.Floor.CFrame * CFrame.new(0, 3.5, -17.5) * CFrame.Angles(0, math.pi, 0)
end

return PlotService
