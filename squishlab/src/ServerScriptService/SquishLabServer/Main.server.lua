-- Squish Lab server (Script: ServerScriptService.SquishLabServer.Main)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("SquishLab")
local Config = require(Shared:WaitForChild("Config"))
local ToyBuilder = require(Shared:WaitForChild("ToyBuilder"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local Net = Shared:FindFirstChild("Net") or Instance.new("RemoteEvent")
Net.Name = "Net"
Net.Parent = Shared
local Ask = Shared:FindFirstChild("Ask") or Instance.new("RemoteFunction")
Ask.Name = "Ask"
Ask.Parent = Shared

local lastPlay, lastAsk = {}, {}

local function publicState(data)
	return { coins = data.coins, owned = data.owned, inv = data.inv, toys = data.toys, stats = data.stats }
end

local function push(player)
	local data = DataService.Get(player)
	if data then Net:FireClient(player, "State", publicState(data)) end
end

local function findToy(data, id)
	for i, t in data.toys do
		if t.id == id then return t, i end
	end
end

local function filterName(player, text)
	text = tostring(text or ""):gsub("[%c]", ""):sub(1, Config.NAME_MAX)
	text = text:match("^%s*(.-)%s*$")
	if text == "" then return nil end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return ok and result or nil
end

local function near(player, shopId)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local cf = Config.ShopCFrame(shopId)
	return root and cf and (root.Position - cf.Position).Magnitude <= Config.SHOP_RANGE
end

local function ownsAddIn(data, id)
	local a = Config.AddInById[id]
	return a and (a.price == 0 or data.owned.addins[id] == true)
end

---------------------------------------------------------------- tools
local function clearToyTools(player)
	local containers = { player:FindFirstChildOfClass("Backpack"), player.Character }
	for _, c in containers do
		if c then
			for _, t in c:GetChildren() do
				if t:IsA("Tool") and t:GetAttribute("ToyId") then t:Destroy() end
			end
		end
	end
end

local function makeTool(toy)
	local tool = Instance.new("Tool")
	tool.Name = toy.name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ToolTip = "Tap to play!"
	tool:SetAttribute("ToyId", toy.id)
	tool:SetAttribute("Kind", toy.kind)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.4, 0.4)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool

	local model = ToyBuilder.Build(toy)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = false end
	end
	local w = Instance.new("Weld")
	w.Name = "ToyWeld"
	w.Part0 = handle
	w.Part1 = model.PrimaryPart
	w.C0 = Config.HoldOffset[toy.kind] or CFrame.new()
	w.Parent = handle
	model.Parent = tool
	return tool
end

local function equip(player, toy)
	clearToyTools(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	local tool = makeTool(toy)
	tool.Parent = backpack
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then hum:EquipTool(tool) end
end

---------------------------------------------------------------- requests
local handlers = {}

function handlers.Make(player, data, args)
	if not near(player, "mix") then return false, "Go to the Mixing Table" end
	local kind = Config.Kinds[args.kind]
	if not kind then return false, "Unknown toy" end
	if not table.find(kind.options, args.opt) then return false, "Pick a style" end
	local color = Config.ColorById[args.color]
	if not color then return false, "Pick a color" end
	if (data.inv.dyes[args.color] or 0) < 1 then return false, "Buy " .. color.name .. " dye at the Color Shop" end
	local addin = Config.AddInById[args.addin]
	if not addin or not addin.kinds[args.kind] then return false, "That add-in doesn't fit this toy" end
	if not ownsAddIn(data, args.addin) then return false, "Unlock that add-in first" end
	if args.kind == "slime" then
		if data.inv.glue < 1 then return false, "You need Glue (Glue Shop)" end
		if data.inv.activator < 1 then return false, "You need Activator (Activator Shop)" end
	end
	if #data.toys >= Config.MAX_TOYS then return false, "Collection full! Sell a toy first" end
	if data.coins < kind.cost then return false, ("You need %d coins"):format(kind.cost) end

	local name = filterName(player, args.name) or ("%s %s"):format(color.name, kind.name)
	data.coins -= kind.cost
	data.inv.dyes[args.color] -= 1
	if args.kind == "slime" then
		data.inv.glue -= 1
		data.inv.activator -= 1
	end
	local toy = { id = data.nextId, kind = args.kind, opt = args.opt, color = args.color, addin = args.addin, name = name }
	data.nextId += 1
	table.insert(data.toys, toy)
	data.stats.made += 1
	equip(player, toy)
	return true, toy.id
end

function handlers.Buy(player, data, args)
	local qty = (args.qty == 5) and 5 or 1
	if args.what == "addin" then
		if not near(player, "mix") then return false, "Go to the Mixing Table" end
		local item = Config.AddInById[args.id]
		if not item then return false, "Unknown item" end
		if item.price == 0 or data.owned.addins[args.id] then return true end
		if data.coins < item.price then return false, ("You need %d coins"):format(item.price) end
		data.coins -= item.price
		data.owned.addins[args.id] = true
		return true
	end
	local item, shop
	if args.what == "dye" then item, shop = Config.ColorById[args.id], "color"
	elseif args.what == "ingredient" then item, shop = Config.Ingredients[args.id], args.id end
	if not item then return false, "Unknown item" end
	if not near(player, shop) then return false, "Walk closer to the shop" end
	local cost = item.price * qty
	if data.coins < cost then return false, ("You need %d coins"):format(cost) end
	data.coins -= cost
	if args.what == "dye" then
		data.inv.dyes[args.id] = (data.inv.dyes[args.id] or 0) + qty
	else
		data.inv[args.id] += qty
	end
	return true
end

function handlers.Get()
	return true
end

function handlers.Equip(player, data, args)
	local toy = findToy(data, args.id)
	if not toy then return false, "Toy not found" end
	equip(player, toy)
	return true
end

function handlers.Sell(player, data, args)
	if not near(player, "sell") then return false, "Go to the Sell Stand" end
	local toy, i = findToy(data, args.id)
	if not toy then return false, "Toy not found" end
	table.remove(data.toys, i)
	local value = Config.SellValue(toy)
	data.coins += value
	for _, c in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		for _, t in c and c:GetChildren() or {} do
			if t:IsA("Tool") and t:GetAttribute("ToyId") == toy.id then t:Destroy() end
		end
	end
	return true, value
end

Ask.OnServerInvoke = function(player, action, args)
	if type(action) ~= "string" or type(args) ~= "table" or not handlers[action] then return false, "Bad request" end
	local now = os.clock()
	if lastAsk[player] and now - lastAsk[player] < 0.2 then return false, "Slow down" end
	lastAsk[player] = now
	local data = DataService.Get(player)
	if not data then return false, "Still loading" end
	local ok, a, b = pcall(handlers[action], player, data, args)
	if not ok then
		warn("[SquishLab] " .. action .. " error: " .. tostring(a))
		return false, "Something went wrong"
	end
	push(player)
	return a, b
end

Net.OnServerEvent:Connect(function(player, action)
	if action ~= "Play" then return end
	local now = os.clock()
	if lastPlay[player] and now - lastPlay[player] < Config.PLAY_COOLDOWN then return end
	local data = DataService.Get(player)
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	local id = tool and tool:GetAttribute("ToyId")
	local toy = data and id and findToy(data, id)
	if not toy then return end
	lastPlay[player] = now
	local reward = Config.Reward(toy)
	data.coins += reward
	data.stats.plays += 1
	Net:FireClient(player, "Coins", data.coins, reward)
	for _, other in Players:GetPlayers() do
		if other ~= player then Net:FireClient(other, "Fx", player, toy.kind) end
	end
end)

---------------------------------------------------------------- world stands
local function buildShops()
	local folder = workspace:FindFirstChild("SquishLabShops")
	if folder then folder:Destroy() end
	folder = Instance.new("Folder")
	folder.Name = "SquishLabShops"
	local function part(props)
		local p = Instance.new("Part")
		p.Anchored = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		for k, v in props do p[k] = v end
		return p
	end
	for _, shop in Config.Shops do
		local cf = Config.ShopCFrame(shop.id) * CFrame.Angles(0, math.pi, 0) -- front faces spawn
		local stand = Instance.new("Model")
		stand.Name = shop.id
		local counter = part({ Name = "Counter", Size = Vector3.new(10, 3.5, 4), CFrame = cf * CFrame.new(0, 1.75, 0), Color = Color3.fromRGB(255, 245, 235), Parent = stand })
		part({ Name = "Trim", Size = Vector3.new(10.4, 0.6, 4.4), CFrame = cf * CFrame.new(0, 3.8, 0), Color = shop.color, Parent = stand })
		for _, x in { -4.6, 4.6 } do
			part({ Name = "Post", Size = Vector3.new(0.6, 6, 0.6), CFrame = cf * CFrame.new(x, 7, 1.6), Color = Color3.new(1, 1, 1), Parent = stand })
		end
		for i = 0, 4 do
			part({ Name = "Awning", Size = Vector3.new(2.2, 0.5, 5), CFrame = cf * CFrame.new(-4.4 + i * 2.2, 10.2, 0.5) * CFrame.Angles(math.rad(-12), 0, 0),
				Color = (i % 2 == 0) and shop.color or Color3.new(1, 1, 1), Parent = stand })
		end
		local sign = Instance.new("BillboardGui")
		sign.Size = UDim2.fromScale(11, 2.6) -- studs, so signs shrink with distance and never overlap
		sign.StudsOffset = Vector3.new(0, 10, 0)
		sign.MaxDistance = 120
		sign.Parent = counter
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeColor3 = Color3.fromRGB(70, 45, 90)
		label.TextStrokeTransparency = 0
		label.Text = shop.name
		label.Parent = sign
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Open"
		prompt.ObjectText = shop.name
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = counter
		prompt.Triggered:Connect(function(player)
			if DataService.Get(player) then Net:FireClient(player, "Open", shop.id) end
		end)
		stand.PrimaryPart = counter
		stand.Parent = folder
	end
	folder.Parent = workspace
end
buildShops()

---------------------------------------------------------------- players
local function onPlayer(player)
	local data, reason = DataService.Load(player)
	if not data then
		if reason ~= "left" and player.Parent then
			player:Kick(reason == "session_locked"
				and "Your data is still open on another server. Please rejoin in a minute."
				or "Couldn't load your data safely. Please rejoin.")
		end
		return
	end
	push(player)
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end

Players.PlayerRemoving:Connect(function(player)
	lastPlay[player], lastAsk[player] = nil, nil
	DataService.Release(player)
end)
