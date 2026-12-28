-- Fidget Factory server entry point (the only server Script).
local AnalyticsService = game:GetService("AnalyticsService")
local BadgeService = game:GetService("BadgeService")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local ToyBuilder = require(Shared:WaitForChild("ToyBuilder"))
local Codes = require(script.Parent:WaitForChild("Codes"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Logic = require(script.Parent:WaitForChild("Logic"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local TradeService = require(script.Parent:WaitForChild("TradeService"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

local function remote(class, name)
	local r = Shared:FindFirstChild(name) or Instance.new(class)
	r.Name = name
	r.Parent = Shared
	return r
end
local Net, Ask = remote("RemoteEvent", "Net"), remote("RemoteFunction", "Ask")

local rng = Random.new()
local sessions = {} -- [Player] = { tokens, tokenTime, lastPlay, combo, lastMake, making, passes }
local event = nil -- active Config.Events entry
local party = 0 -- shared progress to the next bonus event

local function envFor(player)
	local session = sessions[player]
	local passes, data = session and session.passes or {}, DataService.Get(player)
	local boosts = data and Economy.Boosts(data, event, os.time(), session and session.friends) or { luck = 1, income = 1, play = 1 }
	return {
		now = os.time(),
		rng = function() return rng:NextNumber() end,
		luck = boosts.luck, income = boosts.income, play = boosts.play,
		double = passes.double, bigbag = passes.bigbag,
	}
end

local function passesOf(player)
	return sessions[player] and sessions[player].passes or {}
end

local function award(player, badge)
	local id = Config.Badges[badge]
	if id and id ~= 0 then task.spawn(function() pcall(function() BadgeService:AwardBadgeAsync(player.UserId, id) end) end) end
end

-- shows where new players stop, under Analytics > Funnels in the Creator Hub
local STEPS = { "Joined", "Made a toy", "Loaded a machine", "Upgraded a machine", "Filled an order", "Rebirthed" }
local function funnel(player, data)
	local s = data.stats
	local done = { true, s.made > 0, Economy.Income(data) > 0, s.levels > 0, s.orders > 0, data.rebirths > 0 }
	local session = sessions[player]
	while session and done[session.step + 1] do
		session.step += 1
		pcall(function() AnalyticsService:LogOnboardingFunnelStepEvent(player, session.step, STEPS[session.step]) end)
	end
end

local function push(player)
	local data = DataService.Get(player)
	if not data then return end
	local passes = passesOf(player)
	Net:FireClient(player, "State", {
		coins = data.coins, owned = data.owned, inv = data.inv, toys = data.toys, lines = data.lines, upgrades = data.upgrades,
		rebirths = data.rebirths, index = data.index, quests = data.quests, ach = data.ach, daily = data.daily,
		settings = data.settings, stats = data.stats, passes = passes, equipped = data.equipped,
		orders = data.orders, potions = data.potions, boosts = data.boosts, theme = data.theme, friends = sessions[player] and sessions[player].friends or 0,
		pets = data.pets, petsOn = data.petsOn, free = data.free,
	})
	player:SetAttribute("Pets", table.concat(data.petsOn, ",")) -- every client draws everyone's pets from this
	funnel(player, data)
	PlotService.Refresh(player, data, passes.double)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Coins.Value = Economy.Format(data.coins)
		stats.Rebirths.Value = data.rebirths
	end
end

local function near(player, data, shopId)
	if data.rebirths >= Config.REMOTE_SHOP_REBIRTHS then return true end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local cf = Config.ShopCFrame(shopId)
	return root and cf and (root.CFrame.Position - cf.Position).Magnitude <= Config.SHOP_RANGE
end

-- yields; nil means "use the default name"
local function filterName(player, text)
	if type(text) ~= "string" or #text > 200 then return nil end
	text = text:gsub("%c", "")
	local cut = utf8.offset(text, Config.NAME_MAX + 1) -- never slices an emoji or accent in half
	text = (cut and text:sub(1, cut - 1) or text):match("^%s*(.-)%s*$")
	if text == "" then return nil end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return ok and result or nil
end

---------------------------------------------------------------- tools
local function clearTools(player, keep)
	for _, c in { player:FindFirstChildOfClass("Backpack") or false, player.Character or false } do
		if c then
			for _, t in c:GetChildren() do
				local id = t:IsA("Tool") and t:GetAttribute("ToyId")
				if id and id ~= keep then t:Destroy() end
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
	handle.Size = Vector3.one * 0.4
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool

	local model = ToyBuilder.Build(toy)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = false end
	end
	local scale = ToyBuilder.Grow(model, toy)
	local w = Instance.new("Weld")
	w.Name = "ToyWeld"
	w.Part0 = handle
	w.Part1 = model.PrimaryPart
	-- the round Pop It root is turned on its side, so keep the root's own rotation
	local hold = Config.HoldOffset[toy.kind]
	w.C0 = hold.Rotation + hold.Position * scale
	w.C0 *= model.PrimaryPart.CFrame
	w.Parent = handle
	model.Parent = tool
	return tool
end

local function equip(player, data, toy)
	clearTools(player)
	data.equipped = toy.id
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	local tool = makeTool(toy)
	tool.Parent = backpack
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then hum:EquipTool(tool) end
end

local function dropMissingTool(player, data)
	if data.equipped ~= 0 and not Economy.FindToy(data, data.equipped) then
		data.equipped = 0
		clearTools(player)
	end
end

---------------------------------------------------------------- requests
local handlers = {}
local tag -- defined with the other character code below

function handlers.Make(player, data, args, env)
	if not near(player, data, "mix") then return false, "Go to the Mixing Table" end
	local session = sessions[player]
	if session.making or os.clock() - session.lastMake < Config.CRAFT_COOLDOWN then return false, "Still mixing..." end
	local ok, why = Logic.CanMake(data, args, env)
	if not ok then return false, why end
	-- Filtering yields, so it happens before Logic.Make re-checks everything and charges in one go.
	session.making = true
	local fine, name = pcall(filterName, player, args.name)
	session.making = false
	if DataService.Get(player) ~= data then return false, "Still loading" end
	local made, res = Logic.Make(data, args, envFor(player), fine and name or nil)
	if not made then return false, res end
	session.lastMake = os.clock()
	party += Config.PARTY_MAKE
	award(player, "firstToy")
	if res.toy.rarity >= 5 then award(player, ({ [5] = "legendary", [6] = "mythic", [7] = "secret" })[res.toy.rarity]) end
	equip(player, data, res.toy)
	if res.toy.rarity >= 5 or res.toy.finish == "galaxy" or res.toy.size == "giant" then
		Net:FireAllClients("Shout", ("%s made a %s %s!"):format(player.DisplayName, Economy.FullName(res.toy), Config.Kinds[res.toy.kind].name), Config.Rarities[res.toy.rarity].color)
	end
	return true, res
end

function handlers.Buy(player, data, args)
	local shop = "mix"
	if args.what == "dye" then shop = "color"
	elseif args.what == "ingredient" then shop = args.id end
	if args.what == "theme" then return Logic.Buy(data, args) end
	if type(shop) ~= "string" or not near(player, data, shop) then return false, "Walk closer to the shop" end
	return Logic.Buy(data, args)
end

function handlers.Equip(player, data, args)
	local toy = Economy.FindToy(data, args.id)
	if not toy then return false, "Toy not found" end
	equip(player, data, toy)
	return true
end

function handlers.Sell(player, data, args, env)
	if not near(player, data, "sell") then return false, "Go to the Sell Stand" end
	return Logic.Sell(data, args, env)
end

function handlers.SellAll(player, data, args, env)
	if not near(player, data, "sell") then return false, "Go to the Sell Stand" end
	return Logic.SellAll(data, args, env)
end

function handlers.Fuse(player, data, args)
	local ok, res = Logic.Fuse(data, args)
	if ok then equip(player, data, res.toy) end
	return ok, res
end

function handlers.Upgrade(player, data, args)
	local ok, res = Logic.Upgrade(data, args)
	local hum = ok and args.id == "speed" and player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = Economy.WalkSpeed(data) end
	return ok, res
end

function handlers.Rebirth(player, data)
	local ok, res = Logic.Rebirth(data)
	if ok then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = Economy.WalkSpeed(data) end
		tag(player, data)
		award(player, "rebirth")
		Net:FireAllClients("Shout", ("%s reached Rebirth %d!"):format(player.DisplayName, res), Color3.fromRGB(255, 200, 60))
	end
	return ok, res
end

function handlers.Travel(player, _, args)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false, "Try again in a moment" end
	local cf = args.to == "home" and PlotService.HomeCFrame(player)
	if args.to == "shops" then cf = CFrame.new(0, 3.5, -20) end
	if not cf then return false, "No factory plot free on this server" end
	hum.Sit = false
	char:PivotTo(cf)
	return true
end

function handlers.Theme(player, data, args)
	local ok, res = Logic.Theme(data, args)
	if ok then PlotService.Theme(player, data.theme) end
	return ok, res
end

function handlers.TradeRequest(player, data, args) return TradeService.Request(player, data, args) end
function handlers.TradeOffer(player, data, args) return TradeService.Offer(player, data, args) end
function handlers.TradeReady(player) return TradeService.Ready(player) end
function handlers.TradeCancel(player) return TradeService.Cancel(player) end

function handlers.Redeem(_, data, args, env) return Logic.Redeem(data, args, env, Codes) end
function handlers.Get() return true end

for _, name in { "Lock", "Load", "LoadBest", "BuyLine", "LevelLine", "ClaimQuest", "ClaimAchievement", "ClaimGift", "Setting", "FillOrder", "SkipOrder", "Drink", "Hatch", "EquipPet", "BestPets", "GoldPet", "ClaimFree" } do
	handlers[name] = function(_, data, args, env) return Logic[name](data, args, env) end
end

Ask.OnServerInvoke = function(player, action, args)
	local session = sessions[player]
	if type(action) ~= "string" or type(args) ~= "table" or not handlers[action] then return false, "Bad request" end
	if not session then return false, "Still loading" end
	-- token bucket: quick bursts of taps are fine, floods are not
	local now = os.clock()
	session.tokens = math.min(12, session.tokens + (now - session.tokenTime) * 7)
	session.tokenTime = now
	if session.tokens < 1 then return false, "Slow down" end
	session.tokens -= 1
	local data = DataService.Get(player)
	if not data then return false, "Still loading" end
	local fine, ok, res = pcall(handlers[action], player, data, args, envFor(player))
	if not fine then
		warn("[FidgetFactory] " .. action .. " error: " .. tostring(ok))
		return false, "Something went wrong"
	end
	dropMissingTool(player, data)
	push(player)
	return ok, res
end

Net.OnServerEvent:Connect(function(player, action)
	local session = sessions[player]
	if action ~= "Play" or not session then return end
	local now = os.clock()
	local gap = now - session.lastPlay
	if gap < Config.PLAY_COOLDOWN then return end
	local data = DataService.Get(player)
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local toy = data and tool and Economy.FindToy(data, tool:GetAttribute("ToyId"))
	if not toy then return end
	session.lastPlay = now
	party += 1
	session.combo = gap <= Config.COMBO_WINDOW and math.min(session.combo + 1, Config.COMBO_MAX) or 0
	local reward = Logic.Play(data, toy, session.combo, envFor(player))
	Net:FireClient(player, "Coins", data.coins, reward, session.combo, data.stats)
	for _, other in Players:GetPlayers() do
		if other ~= player then Net:FireClient(other, "Fx", player, toy.kind) end
	end
end)

---------------------------------------------------------------- world
local world = workspace:FindFirstChild("World")
if not world then
	world = WorldBuilder.Build()
	world.Parent = workspace
end
for _, shop in Config.Shops do
	world.Shops[shop.id].Counter.ProximityPrompt.Triggered:Connect(function(player)
		if DataService.Get(player) then Net:FireClient(player, "Open", shop.id) end
	end)
end
-- the giant spinner: everyone pushes it together, and every push helps the Party Meter
world.Scenery.Basin.ProximityPrompt.Triggered:Connect(function(player)
	local session = sessions[player]
	if not session or not DataService.Get(player) or os.clock() - session.lastSpin < Config.SPIN_COOLDOWN then return end
	session.lastSpin = os.clock()
	party += Config.PARTY_SPIN
	Net:FireAllClients("Spin", player)
end)
PlotService.Setup(world.Plots, function(player, line) Net:FireClient(player, "Open", "factory", line) end, function(player, owner) -- like
	local data, theirs = DataService.Get(player), DataService.Get(owner)
	if not data or not theirs then return end
	local ok, why = Logic.Like(data, theirs, owner.UserId, envFor(player))
	if not ok then return Net:FireClient(player, "Shout", why, Color3.fromRGB(230, 90, 100)) end
	Net:FireClient(player, "Shout", ("You liked %s's factory! ❤️"):format(owner.DisplayName), Color3.fromRGB(255, 105, 150))
	Net:FireClient(owner, "Shout", ("%s liked your factory! ❤️"):format(player.DisplayName), Color3.fromRGB(255, 105, 150))
	push(player)
	push(owner)
end)

TradeService.Setup({
	get = DataService.Get,
	send = function(player, ...) Net:FireClient(player, ...) end,
	max = function(player, data) return Economy.MaxToys(data, passesOf(player).bigbag) end,
	done = function(a, b)
		for _, p in { a, b } do
			local data = DataService.Get(p)
			if data then
				dropMissingTool(p, data)
				push(p)
				award(p, "trade")
				task.spawn(DataService.Save, p) -- both sides save at once, so a crash can't copy or lose the toys
			end
		end
	end,
})

---------------------------------------------------------------- players
local function countFriends()
	for _, p in Players:GetPlayers() do
		local session, n = sessions[p], 0
		for _, q in Players:GetPlayers() do
			if session and q ~= p then
				if session.known[q.UserId] == nil then
					local ok, yes = pcall(function() return p:IsFriendsWithAsync(q.UserId) end)
					if ok then session.known[q.UserId] = yes end
				end
				if session.known[q.UserId] then n += 1 end
			end
		end
		if session and session.friends ~= n then
			session.friends = n
			push(p)
		end
	end
end

local function checkPasses(player)
	for key, pass in Config.Passes do
		if pass.id ~= 0 then
			local ok, owns = pcall(function() return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id) end)
			if ok and owns and sessions[player] then sessions[player].passes[key] = true end
		end
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
	for key, pass in Config.Passes do
		if bought and pass.id ~= 0 and pass.id == id and sessions[player] then
			sessions[player].passes[key] = true
			push(player)
		end
	end
end)

function tag(player, data) -- title over the head, just above the Roblox name
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head then return end
	local title = Economy.Title(data.rebirths)
	local gui = head:FindFirstChild("FidgetTitle")
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "FidgetTitle"
		gui.Size = UDim2.fromScale(6, 0.9)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 3.1, 0)
		gui.MaxDistance = 70
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Title"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		label.TextStrokeColor3 = Color3.fromRGB(12, 10, 18)
		label.TextStrokeTransparency = 0
		label.Parent = gui
		gui.Parent = head
	end
	gui.Title.Text = title.name .. (data.rebirths > 0 and "  🔄" .. data.rebirths or "")
	gui.Title.TextColor3 = title.color
end

local function onCharacter(player, char)
	local data = DataService.Get(player)
	local hum = char:WaitForChild("Humanoid", 10)
	if not data or not hum then return end
	hum.WalkSpeed = Economy.WalkSpeed(data)
	char:WaitForChild("Head", 10)
	tag(player, data)
	local toy = Economy.FindToy(data, data.equipped)
	if toy then
		player:WaitForChild("Backpack", 10)
		task.wait(0.2) -- let the rig finish assembling before putting something in its hand
		if player.Character == char and DataService.Get(player) == data and Economy.FindToy(data, toy.id) then equip(player, data, toy) end
	end
end

local function onPlayer(player)
	if sessions[player] then return end
	local session = { tokens = 12, tokenTime = os.clock(), lastPlay = 0, lastSpin = 0, combo = 0, lastMake = 0, passes = {}, friends = 0, known = {}, step = 0 }
	sessions[player] = session
	local data, reason = DataService.Load(player)
	if not data then
		if reason ~= "left" and player.Parent then
			player:Kick(reason == "session_locked"
				and "Your data is still open on another server. Please rejoin in a minute."
				or "Couldn't load your data safely. Please rejoin.")
		end
		return
	end
	if not player.Parent then return DataService.Release(player) end
	checkPasses(player)
	if DataService.Get(player) ~= data then return end -- left while passes were checked

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins, rebirths = Instance.new("StringValue"), Instance.new("IntValue")
	coins.Name, rebirths.Name = "Coins", "Rebirths"
	coins.Parent, rebirths.Parent = stats, stats
	stats.Parent = player

	local env = envFor(player)
	Logic.RollQuests(data, env)
	local offline, away = Logic.Offline(data, env)
	Logic.RefreshOrders(data, env)
	Logic.PlayTime(data, 0, env)
	PlotService.Assign(player, data, session.passes.double)
	PlotService.Theme(player, data.theme)
	push(player)
	if offline > 0 then Net:FireClient(player, "Offline", offline, away) end
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end
	countFriends()
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end

Players.PlayerRemoving:Connect(function(player)
	TradeService.Left(player)
	PlotService.Release(player)
	DataService.Release(player)
	sessions[player] = nil
	countFriends()
end)

---------------------------------------------------------------- loops
task.spawn(function() -- factory income
	local last = os.clock()
	while true do
		task.wait(1)
		local now = os.clock()
		local dt = math.min(now - last, 5)
		last = now
		for _, player in Players:GetPlayers() do
			local data = DataService.Get(player)
			if data and player:FindFirstChild("leaderstats") then
				local env = envFor(player)
				local gained = Logic.Tick(data, dt, env)
				if gained > 0 then
					Net:FireClient(player, "Tick", data.coins, data.stats)
					player.leaderstats.Coins.Value = Economy.Format(data.coins)
				end
				local quests, orders = Logic.RollQuests(data, env), Logic.RefreshOrders(data, env)
				local free = Logic.PlayTime(data, dt, env)
				if quests or orders or free then push(player) end
			end
		end
	end
end)

local function startEvent()
	if event then return end
	local mine = Config.Events[rng:NextInteger(1, #Config.Events)]
	event = mine
	Shared:SetAttribute("EventEnds", workspace:GetServerTimeNow() + Config.EVENT_LENGTH)
	Shared:SetAttribute("Event", mine.id)
	task.delay(Config.EVENT_LENGTH, function()
		event = nil
		Shared:SetAttribute("Event", nil)
	end)
end

task.spawn(function() -- timed events
	while true do
		task.wait(Config.EVENT_EVERY)
		startEvent()
	end
end)

local spawnCapsule
task.spawn(function() -- party meter; it waits while an event is already on
	while true do
		task.wait(1)
		local goal = Config.PARTY_GOAL * math.max(1, #Players:GetPlayers())
		if party >= goal and not event then
			party = 0
			Net:FireAllClients("Shout", "Party Meter full! Catch the capsules!", Color3.fromRGB(255, 190, 60))
			startEvent()
			task.spawn(function()
				for _ = 1, Config.CAPSULE_RAIN + 2 * #Players:GetPlayers() do
					spawnCapsule()
					task.wait(0.25)
				end
			end)
		end
		party = math.min(party, goal)
		Shared:SetAttribute("Party", math.floor(party / goal * 100) / 100)
	end
end)

-- capsules: first player to touch one gets it
local capsules = Instance.new("Folder")
capsules.Name = "Capsules"
capsules.Parent = workspace

function spawnCapsule()
	local gold = rng:NextNumber() < Config.CAPSULE_GOLD
	local plaza = rng:NextNumber() < 0.4
	local x, z = rng:NextNumber(-9, 9), plaza and rng:NextNumber(-18, 18) or rng:NextNumber(48, 134)
	local c = Instance.new("Part")
	c.Name = "Capsule"
	c.Shape = Enum.PartType.Ball
	c.Size = Vector3.one * 2.4
	c.CFrame = CFrame.new(x, 2, z)
	c.Color = gold and Config.Finishes.golden.color or Config.Colors[rng:NextInteger(1, 8)].color
	if gold then c.Size *= 1.4 end
	c.Material = Enum.Material.Neon
	c.Anchored = true
	c.CanCollide = false
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(2.4, 2.4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromScale(1, 1)
	icon.BackgroundTransparency = 1
	icon.TextScaled = true
	icon.Text = gold and "⭐" or Config.Emoji.gift
	icon.Parent = gui
	gui.Parent = c
	local taken = false
	c.Touched:Connect(function(hit)
		local player = not taken and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
		local data = player and DataService.Get(player)
		local root = data and player.Character:FindFirstChild("HumanoidRootPart")
		-- a client can fake a touch, so the server checks where the player really is
		if not root or (root.CFrame.Position - c.CFrame.Position).Magnitude > 14 then return end
		taken = true
		c:Destroy()
		local _, res = Logic.Capsule(data, envFor(player), gold)
		push(player)
		Net:FireClient(player, "Capsule", res)
	end)
	c.Parent = capsules
end

task.spawn(function()
	while true do
		if #Players:GetPlayers() > 0 and #capsules:GetChildren() < Config.CAPSULE_MAX then spawnCapsule() end
		task.wait(Config.CAPSULE_EVERY)
	end
end)

local function setRow(face, i, value)
	face.SurfaceGui["Row" .. i].Text = value or ""
end

task.spawn(function() -- this server's board
	while true do
		local rows = {}
		for _, p in Players:GetPlayers() do
			local data = DataService.Get(p)
			if data then table.insert(rows, { p.DisplayName, data.rebirths, data.coins }) end
		end
		table.sort(rows, function(a, b)
			if a[2] == b[2] then return a[3] > b[3] end
			return a[2] > b[2]
		end)
		for i = 1, 10 do
			setRow(world.Boards.Rebirths, i, rows[i] and ("%d. %s   🔄%d   🪙%s"):format(i, rows[i][1], rows[i][2], Economy.Format(rows[i][3])))
		end
		task.wait(10)
	end
end)

task.spawn(function() -- all-time board
	if DataService.Mock then return setRow(world.Boards.Earned, 1, "Saving is off in this test") end
	local suffix = game:GetService("RunService"):IsStudio() and "_Studio" or ""
	local store = DataStoreService:GetOrderedDataStore(Config.BOARD_STORE .. suffix)
	local names = {}
	task.wait(15)
	while true do
		for _, p in Players:GetPlayers() do
			local data = DataService.Get(p)
			if data then
				-- ordered stores hold whole numbers only, so cap below 2^53
				pcall(store.SetAsync, store, tostring(p.UserId), math.floor(math.min(data.stats.earned, 9e15)))
			end
		end
		local ok, page = pcall(function() return store:GetSortedAsync(false, 10):GetCurrentPage() end)
		if ok then
			for i = 1, 10 do
				local entry = page[i]
				if entry then
					local id = tonumber(entry.key)
					if not names[id] then
						local fine, name = pcall(Players.GetNameFromUserIdAsync, Players, id)
						names[id] = fine and name or nil
					end
					setRow(world.Boards.Earned, i, ("%d. %s   🪙%s"):format(i, names[id] or "Player", Economy.Format(entry.value)))
				else
					setRow(world.Boards.Earned, i, nil)
				end
			end
		end
		task.wait(Config.BOARD_SECONDS)
	end
end)
