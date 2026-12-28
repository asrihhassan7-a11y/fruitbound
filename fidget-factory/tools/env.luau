-- A small stand-in for the Roblox engine, on top of Lune's real instance database, so the game's
-- own scripts can be run (and wrong property or enum names caught) without Studio.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local ltask = require("@lune/task")

local Env = { errors = {}, funnel = {} }
local Instance = roblox.Instance

---------------------------------------------------------------- signals
local function signal()
	local s = { handlers = {} }
	function s.Connect(_, fn)
		s.handlers[fn] = true
		return { Disconnect = function() s.handlers[fn] = nil end }
	end
	function s.Once(_, fn)
		local c
		c = s:Connect(function(...) c.Disconnect(); fn(...) end)
		return c
	end
	function s.Fire(_, ...)
		for fn in table.clone(s.handlers) do
			local args = table.pack(...)
			ltask.spawn(function()
				local ok, err = xpcall(fn, function(e) return debug.traceback(tostring(e)) end, table.unpack(args, 1, args.n))
				if not ok then table.insert(Env.errors, tostring(err)) end
			end)
		end
	end
	return s
end
Env.signal = signal

-- per-instance Lua state, keyed by a hidden attribute because Lune makes a new handle per access
local store, nextId = {}, 0
local function bag(inst)
	local id = inst:GetAttribute("__id")
	if not id or store[id] == nil or store[id].inst ~= inst then
		nextId += 1
		id = nextId
		inst:SetAttribute("__id", id)
		store[id] = { inst = inst }
	end
	return store[id]
end
Env.bag = bag
local function sig(inst, name)
	local b = bag(inst)
	b[name] = b[name] or signal()
	return b[name]
end
Env.sig = sig

local function signalsOn(class, names)
	for _, n in names do
		roblox.implementProperty(class, n, function(i) return sig(i, n) end, function() error(n .. " is read only") end)
	end
end
signalsOn("Instance", { "ChildAdded", "Destroying", "AncestryChanged" })
signalsOn("GuiButton", { "Activated" })
signalsOn("BasePart", { "Touched" })
signalsOn("Tool", { "Activated", "Deactivated" })
signalsOn("ProximityPrompt", { "Triggered" })
signalsOn("Players", { "PlayerAdded", "PlayerRemoving" })
signalsOn("Player", { "CharacterAdded" })
signalsOn("RunService", { "RenderStepped" })
signalsOn("LogService", { "MessageOut" })
signalsOn("UserInputService", { "InputBegan" })
signalsOn("MarketplaceService", { "PromptGamePassPurchaseFinished" })
signalsOn("RemoteEvent", { "OnServerEvent", "OnClientEvent" })

local function prop(class, name, default)
	roblox.implementProperty(class, name, function(i)
		local v = bag(i)["p_" .. name]
		if v == nil and type(default) == "function" then return default(i) end
		if v == nil then return default end
		return v
	end, function(i, v) bag(i)["p_" .. name] = v end)
end
Env.prop = prop
Env.screen = { X = 1280, Y = 660 }
prop("RemoteFunction", "OnServerInvoke", nil)
prop("UserInputService", "x_TouchEnabled", false)
prop("BasePart", "x_AssemblyLinearVelocity", roblox.Vector3.zero)
prop("Player", "Character", nil)
prop("Player", "x_DisplayName", function(i) return i.Name end)
prop("Player", "UserId", 0)
prop("Players", "LocalPlayer", nil)
prop("GuiService", "SelectedObject", nil)
prop("GuiService", "x_ReducedMotionEnabled", false)
prop("ScreenGui", "x_AbsoluteSize", function() return Env.screen end)
prop("Workspace", "CurrentCamera", nil)
prop("Sound", "x_IsPlaying", false)
prop("ViewportFrame", "CurrentCamera", nil)

local method = roblox.implementMethod
Env.log = {}
method("LogService", "GetLogHistory", function() return Env.log end)
method("Instance", "WaitForChild", function(i, name, timeout)
	local waited = 0
	while not i:FindFirstChild(name) do
		waited += ltask.wait(0.02)
		if timeout and waited > math.min(timeout, 1) then return nil end -- as in Roblox
		if waited > 5 then error("WaitForChild never found " .. name .. " in " .. i:GetFullName()) end
	end
	return i:FindFirstChild(name)
end)
method("Instance", "GetPropertyChangedSignal", function(i, n) return sig(i, "prop_" .. n) end)
method("Instance", "GetAttributeChangedSignal", function(i, n) return sig(i, "attr_" .. n) end)
method("ParticleEmitter", "Emit", function() end)
method("SoundService", "PlayLocalSound", function() end)
method("RunService", "IsStudio", function() return true end)
method("DataModel", "BindToClose", function(_, fn) Env.close = fn end)
method("HttpService", "GenerateGUID", function() return "guid" end)
method("Workspace", "GetServerTimeNow", function() return os.time() end)
method("UserInputService", "GetLastInputType", function() return roblox.Enum.UserInputType.Touch end)
method("Humanoid", "EquipTool", function(h, tool) tool.Parent = h.Parent end)
method("Players", "GetPlayers", function(i)
	local list = {}
	for _, c in i:GetChildren() do if c:IsA("Player") then table.insert(list, c) end end
	return list
end)
method("Players", "GetNameFromUserIdAsync", function(_, id) return "Name" .. id end)
method("StarterGui", "SetCoreGuiEnabled", function(_, kind, on) Env.core = Env.core or {}; Env.core[kind.Name] = on end)
method("Humanoid", "ChangeState", function() end)
method("Players", "GetPlayerFromCharacter", function(i, char)
	for _, c in i:GetChildren() do if c:IsA("Player") and c.Character == char then return c end end
	return nil
end)
method("Players", "GetPlayerByUserId", function(i, id)
	for _, c in i:GetChildren() do if c:IsA("Player") and c.UserId == id then return c end end
	return nil
end)
method("Player", "IsFriendsWithAsync", function(_, id) return id == 777 end)
method("AnalyticsService", "LogOnboardingFunnelStepEvent", function(_, _, step, name) table.insert(Env.funnel, step .. " " .. name) end)
method("Player", "Kick", function(p, why) bag(p).kicked = why end)
method("RemoteEvent", "FireClient", function(r, player, ...) Env.toClient(r, player, ...) end)
method("RemoteEvent", "FireAllClients", function(r, ...) Env.toClient(r, nil, ...) end)
method("RemoteEvent", "FireServer", function(r, ...) sig(r, "OnServerEvent"):Fire(Env.player, ...) end)
method("RemoteFunction", "InvokeServer", function(r, ...) return r.OnServerInvoke(Env.player, ...) end)
method("TextService", "FilterStringAsync", function(_, text)
	ltask.wait(Env.filterDelay or 0) -- yields, like the real one
	return { GetNonChatStringForBroadcastAsync = function() return text end }
end)
Env.toClient = function(r, player, ...)
	if player == nil or player == Env.player then sig(r, "OnClientEvent"):Fire(...) end
end
-- tweens jump to their goal, which still type checks every property
method("TweenService", "Create", function(_, target, _, goal)
	local done = signal()
	return { Completed = done, Play = function()
		for k, v in goal do target[k] = v end
		done:Fire(roblox.Enum.PlaybackState.Completed)
	end }
end)

local function pivotOf(m) return m.PrimaryPart and m.PrimaryPart.CFrame or roblox.CFrame.new() end
method("PVInstance", "GetPivot", pivotOf)
method("PVInstance", "PivotTo", function(m, cf)
	local from = pivotOf(m):Inverse()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then d.CFrame = cf * (from * d.CFrame) end
	end
end)

method("Model", "ScaleTo", function(m, s)
	local at = pivotOf(m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = at:Inverse() * d.CFrame
			d.CFrame = at * (rel.Rotation + rel.Position * s)
			d.Size *= s
		elseif d:IsA("Weld") then
			d.C0 = d.C0.Rotation + d.C0.Position * s
			d.C1 = d.C1.Rotation + d.C1.Position * s
		end
	end
end)

---------------------------------------------------------------- data stores
Env.stores = {}
Env.failStores = 0 -- next N calls error
local function deep(t) if type(t) ~= "table" then return t end local c = {} for k, v in t do c[k] = deep(v) end return c end
method("DataStoreService", "GetDataStore", function(_, name)
	local s = Env.stores[name] or {}
	Env.stores[name] = s
	local function gate() if Env.failStores > 0 then Env.failStores -= 1; error("simulated outage") end end
	return {
		GetAsync = function(_, k) gate(); return deep(s[k]) end,
		UpdateAsync = function(_, k, fn)
			gate()
			ltask.wait(Env.storeDelay or 0)
			local v = fn(deep(s[k]))
			if v ~= nil then s[k] = deep(v) end
			return deep(v)
		end,
	}
end)
method("DataStoreService", "GetOrderedDataStore", function()
	local s = {}
	return {
		SetAsync = function(_, k, v) assert(v == math.floor(v), "ordered stores need integers"); s[k] = v end,
		GetSortedAsync = function()
			local page = {}
			for k, v in s do table.insert(page, { key = k, value = v }) end
			return { GetCurrentPage = function() return page end }
		end,
	}
end)

---------------------------------------------------------------- globals + module loading
local function newRandom(seed)
	local state = (seed or os.time()) % 2147483647
	if state <= 0 then state = 1 end
	local r = {}
	function r.NextNumber(_, a, b)
		state = state * 48271 % 2147483647
		local v = state / 2147483647
		return a and a + (b - a) * v or v
	end
	function r.NextInteger(_, a, b) return a + math.floor(r:NextNumber() * (b - a + 1)) end
	return r
end

function Env.new()
	local game = Instance.new("DataModel")
	local workspace = game:GetService("Workspace")
	local loaded, sources = {}, {}
	local env = { game = game, workspace = workspace, Random = { new = newRandom }, warn = function(...) table.insert(Env.warnings, table.concat({ ... }, " ")) end }
	Env.warnings = {}
	for _, n in { "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "Enum", "Instance", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint", "Rect", "Font" } do env[n] = roblox[n] end
	env.TweenInfo = { new = function(t, style, dir) assert(type(t) == "number"); return { t, style, dir } end }
	env.typeof = function(v) return type(v) == "userdata" and (pcall(function() return v.ClassName end) and "Instance") or type(v) end
	env.task = {
		wait = function(t) return ltask.wait(Env.fast and (t or 0) < 100 and math.min(t or 0, 0.02) or t) end,
		spawn = function(f, ...)
			return ltask.spawn(function(...)
				local ok, err = xpcall(f, function(e) return debug.traceback(tostring(e)) end, ...)
				if not ok then table.insert(Env.errors, tostring(err)) end
			end, ...)
		end,
		delay = function(t, f, ...) return ltask.delay(t, f, ...) end,
	}
	local function run(inst, name)
		local scope = table.clone(env)
		scope.script = inst
		-- Lune knows these properties but has no value for them, so scripts read a stand-in instead
		local source = inst.Source:gsub("game%.JobId", '""')
		for _, n in { "AbsoluteSize", "DisplayName", "IsPlaying", "ReducedMotionEnabled", "TouchEnabled", "AssemblyLinearVelocity" } do source = source:gsub("%." .. n .. "%f[%W]", ".x_" .. n) end
		local fn = luau.load(source, { debugName = name or inst.Name, environment = scope, injectGlobals = true })
		return fn()
	end
	env.require = function(inst)
		local key = inst:GetFullName()
		if loaded[key] == nil then loaded[key] = run(inst) end
		return loaded[key]
	end
	return { game = game, workspace = workspace, env = env, run = run, require = env.require }
end

-- creates the script tree from /src; shared by the build and the tests
function Env.install(game, root)
	local function make(class, name, parent, file)
		local i = Instance.new(class)
		i.Name = name
		if file then i.Source = fs.readFile(root .. "/src/" .. file) end
		i.Parent = parent
		return i
	end
	local shared = make("Folder", "FidgetFactory", game:GetService("ReplicatedStorage"))
	for _, n in { "Config", "Economy", "ToyBuilder" } do make("ModuleScript", n, shared, "shared/" .. n .. ".luau") end
	local server = make("Folder", "FidgetServer", game:GetService("ServerScriptService"))
	for _, n in { "Codes", "Logic", "DataService", "PlotService", "TradeService", "WorldBuilder" } do make("ModuleScript", n, server, "server/" .. n .. ".luau") end
	local main = make("Script", "Main", server, "server/Main.server.luau")
	local starter = game:GetService("StarterPlayer")
	local scripts = starter:FindFirstChildOfClass("StarterPlayerScripts") or make("StarterPlayerScripts", "StarterPlayerScripts", starter)
	local client = make("LocalScript", "FidgetClient", scripts, "client/Client.client.luau")
	for _, n in { "Store", "UI", "Panels", "ToyPlay", "Sky", "Customers", "Showcase" } do make("ModuleScript", n, client, "client/" .. n .. ".luau") end
	make("Script", "TestReport", server, "server/TestReport.server.luau")
	make("LocalScript", "FidgetTestReport", scripts, "client/TestReport.client.luau")
	return shared, server, main, client
end

return Env
