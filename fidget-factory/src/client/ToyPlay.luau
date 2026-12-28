-- Everything that moves in the world: held toys, other players' toys, factory belts, the statue.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local ToyBuilder = require(Shared:WaitForChild("ToyBuilder"))
local Store = require(script.Parent:WaitForChild("Store"))
local UI = require(script.Parent:WaitForChild("UI"))

local ToyPlay = {}
local player = Players.LocalPlayer
local Net = Shared:WaitForChild("Net")

local function info(t, style, dir) return TweenInfo.new(t, Enum.EasingStyle[style], Enum.EasingDirection[dir or "Out"]) end
local SQUASH, STRETCH, SNAP, WOBBLE = info(0.07, "Quad"), info(0.14, "Quad"), info(0.7, "Elastic"), info(0.9, "Elastic")

local function burst(root, n)
	local e = root and root:FindFirstChild("Burst")
	if e and Store.data.settings.effects then e:Emit(n) end
end

---------------------------------------------------------------- one toy's reaction, for any root part
function ToyPlay.Press(root, kind)
	local mesh = root:FindFirstChild("Squish")
	if kind == "slinky" or kind == "worm" then -- a wave runs down the coils or segments
		local i = 0
		for _, c in root.Parent:GetChildren() do
			if c.Name == "Coil" or c.Name == "Segment" then
				i += 1
				local base = c:GetAttribute("Base") or c.Size
				c:SetAttribute("Base", base)
				task.delay(i * 0.03, function()
					if not c.Parent then return end
					c.Size = kind == "slinky" and Vector3.new(base.X, base.Y * 1.35, base.Z * 1.35) or base * 1.3
					TweenService:Create(c, SNAP, { Size = base }):Play()
				end)
			end
		end
	end
	if kind == "popit" then
		local ready = {}
		for _, b in root.Parent:GetChildren() do
			if b.Name == "Bubble" and not b:GetAttribute("Popped") then table.insert(ready, b) end
		end
		local b = #ready > 0 and ready[math.random(#ready)]
		if b then
			b:SetAttribute("Popped", true)
			local base = b:GetAttribute("Base") or b.Size -- giant toys have giant bubbles
			b:SetAttribute("Base", base)
			TweenService:Create(b, SQUASH, { Size = base * 0.62 }):Play()
			UI.Sound("Pop", 1.4 - #ready * 0.05)
		end
		if #ready <= 1 then -- sheet finished: every bubble springs back
			task.delay(0.15, function()
				for _, c in root.Parent and root.Parent:GetChildren() or {} do
					if c:GetAttribute("Popped") then
						c:SetAttribute("Popped", nil)
						TweenService:Create(c, SNAP, { Size = c:GetAttribute("Base") }):Play()
					end
				end
				burst(root, 14)
			end)
		end
		return
	end
	if mesh then
		local to = kind == "cube" and Vector3.new(1.1, 0.88, 1.1) or kind == "orb" and Vector3.one * 1.18 or Vector3.new(1.35, 0.55, 1.35)
		TweenService:Create(mesh, SQUASH, { Scale = to }):Play()
	end
	burst(root, 6)
	UI.Sound(kind == "cube" and "Click" or (kind == "slinky" or kind == "worm") and "Stretch" or kind == "orb" and "Coin" or "Squish", 0.9 + math.random() * 0.3)
end

function ToyPlay.Release(root, stretch)
	local mesh = root:FindFirstChild("Squish")
	if not mesh then return end
	if stretch then
		local t = TweenService:Create(mesh, STRETCH, { Scale = Vector3.new(0.65, 1.9, 0.65) })
		t.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed then TweenService:Create(mesh, WOBBLE, { Scale = Vector3.one }):Play() end
		end)
		t:Play()
		burst(root, 10)
	else
		TweenService:Create(mesh, SNAP, { Scale = Vector3.one }):Play()
	end
end

---------------------------------------------------------------- held tools
local spinners = {} -- [tool] = { weld, base, angle, speed }

local function rootOf(tool)
	local handle = tool:FindFirstChild("Handle")
	local weld = handle and handle:FindFirstChild("ToyWeld")
	return weld and weld.Part1, weld
end

local function spin(tool, amount)
	local root, weld = rootOf(tool)
	if not root then return 0 end
	local s = spinners[tool]
	if not s then
		s = { weld = weld, base = weld.C0, angle = 0, speed = 0 }
		spinners[tool] = s
	end
	s.speed = math.min(s.speed + amount, 70)
	burst(root, 3)
	return s.speed
end

local lastSend = 0
local function hookTool(tool)
	if not tool:IsA("Tool") or tool:GetAttribute("Hooked") or not tool:GetAttribute("ToyId") then return end
	tool:SetAttribute("Hooked", true) -- client side only; the server never sees it
	local kind = tool:GetAttribute("Kind")
	local pressedAt = 0
	tool.Activated:Connect(function()
		pressedAt = os.clock()
		local root = rootOf(tool)
		if not root then return end
		if kind == "spinner" then UI.Sound("Spin", 0.8 + spin(tool, 14) / 80) else ToyPlay.Press(root, kind) end
		if os.clock() - lastSend >= Config.PLAY_COOLDOWN then
			lastSend = os.clock()
			Net:FireServer("Play")
		end
	end)
	tool.Deactivated:Connect(function()
		local root = rootOf(tool)
		if not root or kind == "spinner" then return end
		local stretch = kind == "slime" and os.clock() - pressedAt > 0.3
		if stretch then UI.Sound("Stretch") end
		ToyPlay.Release(root, stretch)
	end)
end

local function hookCharacter(char)
	for _, c in char:GetChildren() do hookTool(c) end
	char.ChildAdded:Connect(hookTool)
end

function ToyPlay.OtherPlayed(other, kind)
	local char = typeof(other) == "Instance" and other.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	local root = tool and rootOf(tool)
	local mine = player.Character
	if not root or not mine or (root.CFrame.Position - mine:GetPivot().Position).Magnitude > 60 then return end
	if kind == "spinner" then
		spin(tool, 14)
	else
		ToyPlay.Press(root, kind)
		task.delay(0.12, function() if root.Parent then ToyPlay.Release(root, false) end end)
	end
end

---------------------------------------------------------------- factory belts
-- Each line shows a fixed handful of toys looping along the belt, so nothing is created or
-- destroyed while running. Money comes from the server; this is only the picture.
local PER_LINE, TRAVEL = 4, 22
local PHONE = game:GetService("UserInputService").TouchEnabled -- also true on touch laptops; they just get the light version
local MAX_ITEMS = PHONE and 36 or 72
local lines = {} -- [line model] = { items, key, cf, plot }
local belts = Instance.new("Folder")
belts.Name = "FidgetBelts"
belts.Parent = workspace

local function clearLine(line)
	for _, item in line.items do item.model:Destroy() end
	line.items = {}
end

local function buildLine(model, line)
	clearLine(line)
	local kind = model:GetAttribute("Kind")
	if not kind then return end
	local toy = { kind = kind, opt = model:GetAttribute("Opt"), color = model:GetAttribute("Color"), addin = model:GetAttribute("AddIn"),
		finish = model:GetAttribute("Finish"), size = model:GetAttribute("Size"), rarity = model:GetAttribute("Rarity") }
	local template = ToyBuilder.Lite(ToyBuilder.Build(toy, true), PHONE and 8 or 20)
	for _, d in template:GetDescendants() do
		if d:IsA("Weld") then d:Destroy() end -- anchored copies move as one through PivotTo
	end
	local scale = ToyBuilder.Grow(template, toy, 1.6) -- belts are close together
	local lift = kind == "spinner" and 2.1 or (kind == "orb" or kind == "slinky") and 1.3 or 1
	for i = 1, PER_LINE do
		local m = i == PER_LINE and template or template:Clone()
		m.Parent = belts
		line.items[i] = { model = m, offset = (i - 1) / PER_LINE, lift = lift * scale, turn = m:GetPivot().Rotation, last = 0 }
	end
end

local function watchLine(model, plot)
	-- streaming can deliver a line without its parts yet; the belt is read lazily in step()
	local line = { items = {}, plot = plot, dirty = true }
	lines[model] = line
	task.spawn(function() -- only the owner gets the "Manage" prompt
		local prompt = model:WaitForChild("Bin"):WaitForChild("ProximityPrompt")
		local function own() prompt.MaxActivationDistance = plot:GetAttribute("OwnerId") == player.UserId and 9 or 0 end
		plot:GetAttributeChangedSignal("OwnerId"):Connect(own)
		own()
	end)
	for _, name in { "Kind", "Opt", "Color", "AddIn", "Finish", "Size", "Rarity" } do
		model:GetAttributeChangedSignal(name):Connect(function() line.dirty = true end)
	end
	model.Destroying:Connect(function() clearLine(line); lines[model] = nil end)
end

local function coinPuff(model, at)
	local rate = model:GetAttribute("Rate") or 0
	if rate <= 0 or not Store.data.settings.effects then return end
	local gui = UI.New("BillboardGui", { Size = UDim2.fromScale(4, 1.4), StudsOffsetWorldSpace = Vector3.new(0, 2, 0), MaxDistance = 60, LightInfluence = 0, Adornee = at, Parent = at })
	local l = UI.New("TextLabel", { Parent = gui, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"), TextScaled = true, Text = "🪙", TextColor3 = Color3.fromRGB(255, 215, 60) })
	TweenService:Create(gui, info(0.8, "Quad"), { StudsOffsetWorldSpace = Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(l, info(0.8, "Quad", "In"), { TextTransparency = 1 }):Play()
	task.delay(0.85, gui.Destroy, gui)
end

local function stepBelts(now)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye, budget = cam.CFrame.Position, MAX_ITEMS
	local range = Store.data.settings.effects and (PHONE and 75 or 110) or 45
	for model, line in lines do
		local belt = model:FindFirstChild("Belt")
		local close = belt and model:GetAttribute("Kind") and (belt.CFrame.Position - eye).Magnitude < range and budget >= PER_LINE
		if not close then
			if #line.items > 0 then clearLine(line) end
			line.dirty = true
			continue
		end
		if line.dirty then
			line.dirty = false
			buildLine(model, line)
		end
		budget -= PER_LINE
		local base = belt.CFrame * CFrame.new(0, 0.4, 0)
		for _, item in line.items do
			local t = (now * 0.13 + item.offset) % 1
			local drop = t > 0.93 and (t - 0.93) / 0.07 or 0 -- falls into the bin at the end
			item.model:PivotTo(base * CFrame.new(0, item.lift - drop * 1.4, 11 - t * TRAVEL - drop * 2) * item.turn)
			if t < item.last and line.plot:GetAttribute("OwnerId") == player.UserId then
				local bin = model:FindFirstChild("Bin")
				if bin then coinPuff(model, bin) end
			end
			item.last = t
		end
	end
end

---------------------------------------------------------------- pets
-- Drawn only on each client, from the "Pets" attribute the server sets on every player.
local pets = {} -- [player] = { key, models, at }
local SPOTS = { Vector3.new(-3, 0, 3.4), Vector3.new(3, 0, 3.4), Vector3.new(0, 0, 5.2) }

local function clearPets(entry)
	for _, m in entry.models do m:Destroy() end
	entry.models, entry.key = {}, ""
end

local function stepPets(now, dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	for p, entry in pets do
		if not p.Parent then
			clearPets(entry)
			pets[p] = nil
		end
	end
	for _, p in Players:GetPlayers() do
		local entry = pets[p]
		if not entry then
			entry = { key = "", models = {}, at = {} }
			pets[p] = entry
		end
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local range = p == player and 400 or Store.data.settings.effects and (PHONE and 45 or 80) or 0
		local key = root and (root.CFrame.Position - cam.CFrame.Position).Magnitude < range and p:GetAttribute("Pets") or ""
		if key ~= entry.key then
			clearPets(entry)
			entry.key = key
			for id in key:gmatch("[^,]+") do
				local gold = id:sub(-1) == "*"
				if PHONE and p ~= player and #entry.models >= 1 then break end -- one pet each for other players
				local m = ToyBuilder.Lite(ToyBuilder.Build(ToyBuilder.PetToy(gold and id:sub(1, -2) or id, gold), true), PHONE and p ~= player and 8 or 24)
				for _, d in m:GetDescendants() do
					if d:IsA("Weld") then d:Destroy() end
				end
				m.Parent = belts
				table.insert(entry.models, m)
			end
			entry.at = {}
		end
		for i, m in entry.models do
			local flat = CFrame.new(root.CFrame.Position) * CFrame.Angles(0, select(2, root.CFrame:ToOrientation()), 0)
			local goal = flat * CFrame.new(SPOTS[i] or SPOTS[1])
			local at = entry.at[i]
			-- far behind (teleport, respawn): jump there instead of flying across the map
			if not at or (at.Position - goal.Position).Magnitude > 40 then at = goal end
			local moving = math.min((at.Position - goal.Position).Magnitude, 2) / 2
			at = at:Lerp(goal, 1 - math.exp(-7 * dt))
			entry.at[i] = at
			m:PivotTo(at * CFrame.new(0, -1.75 + math.abs(math.sin(now * (3 + moving * 8) + i)) * (0.2 + moving * 0.7), 0))
		end
	end
end

---------------------------------------------------------------- giant spinner
local giantSpeed = 0.9
function ToyPlay.PushGiant(by)
	giantSpeed = math.min(giantSpeed + 2.5, 22)
	local cam = workspace.CurrentCamera
	if by == player or cam and (cam.CFrame.Position - Config.GiantSpinner).Magnitude < 70 then UI.Sound("Spin", 0.7 + giantSpeed / 40) end
end

---------------------------------------------------------------- start
function ToyPlay.Start()
	if player.Character then hookCharacter(player.Character) end
	player.CharacterAdded:Connect(hookCharacter)

	local world = workspace:WaitForChild("World")
	local function plotAdded(plot)
		task.spawn(function() -- "Like" shows on other players' factories, never on yours or an empty one
			local prompt = plot:WaitForChild("Entry"):WaitForChild("ProximityPrompt")
			local function show()
				local id = plot:GetAttribute("OwnerId")
				prompt.MaxActivationDistance = id and id ~= player.UserId and 9 or 0
			end
			plot:GetAttributeChangedSignal("OwnerId"):Connect(show)
			show()
		end)
		local folder = plot:WaitForChild("Lines", 30)
		if not folder then return end
		for _, l in folder:GetChildren() do watchLine(l, plot) end
		folder.ChildAdded:Connect(function(l) watchLine(l, plot) end)
	end
	local plots = world:WaitForChild("Plots")
	for _, p in plots:GetChildren() do task.spawn(plotAdded, p) end
	plots.ChildAdded:Connect(plotAdded)

	local scenery = world:WaitForChild("Scenery")
	local capsules = workspace:WaitForChild("Capsules")
	task.spawn(function() -- trampoline: your own character is simulated on your device, so the bounce is too
		local tramp = scenery:WaitForChild("Trampoline")
		local last = 0
		tramp:WaitForChild("Pad").Touched:Connect(function(hit)
			local char = player.Character
			local root = char and hit:IsDescendantOf(char) and char:FindFirstChild("HumanoidRootPart")
			local hum = root and char:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or os.clock() - last < 0.35 then return end
			last = os.clock()
			local v = root.AssemblyLinearVelocity
			hum:ChangeState(Enum.HumanoidStateType.Freefall) -- "Jumping" would overwrite the speed set below with a normal jump
			root.AssemblyLinearVelocity = Vector3.new(v.X, 85, v.Z)
			UI.Sound("Pop", 0.8 + math.random() * 0.5)
			local near, best = nil, math.huge
			for _, b in tramp:GetChildren() do
				local d = b.Name == "Bubble" and (b.CFrame.Position - root.CFrame.Position).Magnitude or math.huge
				if d < best then near, best = b, d end
			end
			if near then
				near.Size = Vector3.one * 1.8
				TweenService:Create(near, SNAP, { Size = Vector3.one * 3.6 }):Play()
			end
		end)
	end)

	local frame = 0
	RunService.RenderStepped:Connect(function(dt)
		frame += 1
		for tool, s in spinners do
			if not tool.Parent then
				spinners[tool] = nil
			elseif s.speed > 0.05 then
				s.speed *= math.exp(-0.45 * dt)
				s.angle = (s.angle + s.speed * dt) % (math.pi * 2)
				s.weld.C0 = s.base * CFrame.Angles(s.angle, 0, 0)
			end
		end
		if not PHONE or frame % 2 == 0 then stepBelts(os.clock()) end
		stepPets(os.clock(), dt)
		local now = os.clock()
		for _, c in capsules:GetChildren() do
			local at = c.CFrame.Position
			local born = c:GetAttribute("Seen")
			if not born then
				born = now
				c:SetAttribute("Seen", now) -- client side only
			end
			local left = math.max(0, 1 - (now - born) / 0.8) -- new ones drop out of the sky
			c.CFrame = CFrame.new(at.X, 2.2 + left * left * 32 + math.sin(now * 2.5 + at.Z) * 0.4, at.Z)
		end
		local giant = scenery:FindFirstChild("GiantSpinner")
		giantSpeed = 0.9 + (giantSpeed - 0.9) * math.exp(-0.35 * dt)
		if giant and giant.PrimaryPart then giant:PivotTo(giant:GetPivot() * CFrame.Angles(dt * giantSpeed, 0, 0)) end
	end)
end

return ToyPlay
