-- The customers behind your orders, waiting at the Order Desk. Each player sees their own three.
-- Only a picture: the orders themselves live in Store.data and are filled through the menu.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local ToyBuilder = require(Shared:WaitForChild("ToyBuilder"))
local Store = require(script.Parent:WaitForChild("Store"))
local UI = require(script.Parent:WaitForChild("UI"))

local Customers = {}
local SCALE, GROUND, WALK = 1.7, 2.15, 14 -- WALK: how far away they appear and leave
local RANGE = 95
local slots = {} -- [slot] = { key, body, toy, label, at (0 = arrived, 1 = far), leaving }
local folder = Instance.new("Folder")
folder.Name = "FidgetCustomers"
folder.Parent = workspace

-- the same customer is always the same animal
local function animal(who)
	return Config.Pets[((table.find(Config.Customers, who) or 1) - 1) % #Config.Pets + 1].id
end

local function build(toy, scale)
	local m = ToyBuilder.Lite(ToyBuilder.Build(toy, true), 24)
	for _, d in m:GetDescendants() do
		if d:IsA("Weld") then d:Destroy() end
	end
	m:ScaleTo(scale)
	m.Parent = folder
	return m
end

local function arrive(i, order, key)
	local body = build(ToyBuilder.PetToy(animal(order.who)), SCALE)
	local toy = build({ kind = order.kind, opt = Config.Kinds[order.kind].options[1], color = order.color or "snow", addin = "none", rarity = 1, finish = "normal" }, 0.8)
	local gui = UI.New("BillboardGui", { Size = UDim2.fromScale(4.2, 1.5), StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0), MaxDistance = 60, LightInfluence = 0, Parent = body.PrimaryPart })
	local label = UI.New("TextLabel", { Name = "Say", Parent = gui, BackgroundColor3 = UI.White, Size = UDim2.fromScale(1, 1),
		FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"), TextScaled = true, TextColor3 = UI.Ink, Text = "" },
		{ UI.New("UICorner", { CornerRadius = UDim.new(0.3, 0) }), UI.New("UIPadding", { PaddingLeft = UDim.new(0.06, 0), PaddingRight = UDim.new(0.06, 0), PaddingTop = UDim.new(0.08, 0), PaddingBottom = UDim.new(0.08, 0) }) })
	slots[i] = { key = key, body = body, toy = toy, turn = toy:GetPivot().Rotation, label = label, at = 1 }
end

local function remove(i)
	local s = slots[i]
	s.body:Destroy()
	if s.toy then s.toy:Destroy() end
	slots[i] = nil
end

local function wants(order)
	return ("%s%s %s"):format(Config.Rarities[order.rarity].name, order.rarity < #Config.Rarities and "+" or "", Config.Kinds[order.kind].name)
end

function Customers.Step(now, dt)
	local cam = workspace.CurrentCamera
	local desk = Config.ShopCFrame("orders")
	local close = cam and (cam.CFrame.Position - desk.Position).Magnitude < RANGE
	for i = 1, Config.ORDER_COUNT do
		local order = Store.data.orders[i]
		local open = close and order and not order.ready
		local key = open and table.concat({ order.who, order.kind, order.rarity, order.color or "" }, "/") or ""
		local s = slots[i]
		if s and not close then
			remove(i)
		elseif s and s.key ~= key and not s.leaving then
			s.leaving = true
			s.label.BackgroundColor3 = UI.White
			s.label.Text = "Bye! ❤️"
			s.toy:Destroy()
			s.toy = nil
		elseif not s and open then
			arrive(i, order, key)
		end
		s = slots[i]
		if s then
			s.at = math.clamp(s.at + dt * (s.leaving and 0.9 or -0.7), 0, 1)
			if s.leaving and s.at >= 1 then
				remove(i)
			else
				if not s.leaving then
					local ready = Economy.OrderMatch(Store.data, order) ~= nil
					local text = ready and "You have it!" or wants(order)
					if s.label.Text ~= text then
						s.label.Text = text
						s.label.BackgroundColor3 = ready and Color3.fromRGB(190, 245, 190) or UI.White
					end
				end
				local moving = s.at > 0
				local hop = math.abs(math.sin(now * (moving and 11 or 2.2) + i)) * (moving and 0.9 or 0.15)
				-- they come in from the side of the plaza, then turn to face it
				local spot = desk * CFrame.new((i - 2) * 4.4, GROUND + hop, 6.5 + s.at * WALK)
				s.body:PivotTo(spot * CFrame.Angles(0, moving and not s.leaving and 0 or math.pi, 0))
				if s.toy then s.toy:PivotTo(spot * CFrame.new(0, 2.7, 0) * CFrame.Angles(0, now * 0.9, 0) * s.turn) end
			end
		end
	end
end

function Customers.Start()
	RunService.RenderStepped:Connect(function(dt) Customers.Step(os.clock(), dt) end)
end

return Customers
