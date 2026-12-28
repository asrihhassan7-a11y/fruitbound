-- Every menu. Each panel builds its widgets once and `refresh` only updates them, so income
-- ticking in the background can never destroy a button mid-tap.
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")


local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local ToyBuilder = require(Shared:WaitForChild("ToyBuilder"))
local Store = require(script.Parent:WaitForChild("Store"))
local UI = require(script.Parent:WaitForChild("UI"))

local Panels = {}
local new, Format = UI.New, Economy.Format
local COIN = Config.Emoji.coin
local LEFT = Enum.TextXAlignment.Left

local function look(toy)
	return table.concat({ toy.kind, toy.opt, toy.color, toy.addin, toy.finish or "normal", toy.size or "", toy.rarity or 1 }, "/")
end

-- shows a toy in `holder`, rebuilding the 3D picture only when the look changed
local function showToy(holder, toy, props)
	local key = toy and look(toy) or ""
	if holder:GetAttribute("Look") == key then return end
	holder:SetAttribute("Look", key)
	local old = holder:FindFirstChild("Toy")
	if old then old:Destroy() end
	if toy then UI.Toy(holder, toy, props or { Size = UDim2.fromScale(1, 1), ZIndex = 2 }) end
end

local function afford(cost) return Store.data.coins >= cost end

-- "tap twice" guard for anything that can't be undone
local pending = { key = nil, t = 0 }
local function confirm(key, message)
	if pending.key == key and os.clock() - pending.t < 3 then
		pending.key = nil
		return true
	end
	pending.key, pending.t = key, os.clock()
	UI.Toast(message, UI.Purple)
	return false
end

---------------------------------------------------------------- reveal (new toy, fuse result)
local reveal = new("TextButton", { Name = "Reveal", Parent = UI.Top, Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.Ink, BackgroundTransparency = 0.25, Text = "", AutoButtonColor = false, Visible = false, ZIndex = 20 })
local revealBox = new("Frame", { Parent = reveal, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 540), BackgroundTransparency = 1, ZIndex = 21 })
local rays = new("Frame", { Parent = revealBox, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 21 })
for i = 1, 8 do
	new("Frame", { Name = "Ray", Parent = rays, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(46, 560), Rotation = i * 22.5, BorderSizePixel = 0, ZIndex = 21 },
		{ new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) }) }) })
end
local revealTitle = UI.Bright({ Parent = revealBox, Size = UDim2.new(1, 0, 0, 70), MaxSize = 58, ZIndex = 24 })
local revealToy = new("Frame", { Parent = revealBox, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 66), Size = UDim2.fromOffset(310, 290), BackgroundTransparency = 1, ZIndex = 23 })
local revealName = UI.Bright({ Parent = revealBox, Position = UDim2.fromOffset(0, 356), Size = UDim2.new(1, 0, 0, 40), MaxSize = 34, ZIndex = 24 })
local revealInfo = UI.Bright({ Parent = revealBox, Position = UDim2.fromOffset(0, 398), Size = UDim2.new(1, 0, 0, 32), MaxSize = 26, TextColor3 = Color3.fromRGB(255, 225, 90), ZIndex = 24 })
local revealed = nil

local climb = 0 -- which reveal is running; changing it stops the old one
local finish = nil -- set while the rarity is still climbing
local function closeReveal() reveal.Visible = false end
reveal.Activated:Connect(function()
	if finish then finish() else closeReveal() end -- the first tap skips the suspense
end)
local revealKeep = UI.Button({ Parent = revealBox, Text = "Keep & play", Color = UI.Green, Position = UDim2.new(0.5, -290, 1, -86), Size = UDim2.fromOffset(280, 78), ZIndex = 24, OnClick = closeReveal })
local revealUse = UI.Button({ Parent = revealBox, Text = "Put in factory", Color = UI.Orange, Position = UDim2.new(0.5, 10, 1, -86), Size = UDim2.fromOffset(280, 78), ZIndex = 24, OnClick = function()
	closeReveal()
	if not revealed then return UI.Open("pets") end
	-- an empty line first, otherwise the one running the least valuable toy
	local best, low = 1, math.huge
	for i, line in Store.data.lines do
		local t = Economy.FindToy(Store.data, line.toy)
		local v = t and Economy.Value(t) or -1
		if v < low then best, low = i, v end
	end
	if revealed and UI.Ask("Load", { line = best, id = revealed.id }) then
		UI.Toast("Now making them on Line " .. best .. "!", UI.Green)
		UI.Open("factory")
	end
end })

-- pets = list of pet keys; the best one gets the spotlight
function Panels.RevealPets(keys)
	climb += 1
	finish = nil
	revealKeep.Visible, revealUse.Visible, revealName.Visible, revealInfo.Visible = true, true, true, true
	local best, top = keys[1], -1
	for _, key in keys do
		local _, _, bonus = Economy.Pet(key)
		if bonus > top then best, top = key, bonus end
	end
	local pet, gold = Economy.Pet(best)
	local r, others = Config.Rarities[pet.rarity], {}
	local skipped = false
	for _, key in keys do
		if key == best and not skipped then skipped = true else table.insert(others, (Economy.Pet(key).name)) end
	end
	revealed = nil
	revealTitle.Text = (gold and "GOLDEN " or "") .. pet.name:upper() .. "!"
	revealTitle.TextColor3 = gold and Color3.fromRGB(255, 215, 80) or r.color:Lerp(UI.White, 0.25)
	revealName.Text = ("+%d%% factory and tap coins"):format(math.floor(top * 100 + 0.5))
	revealInfo.Text = #others > 0 and "Also hatched: " .. table.concat(others, ", ") or ""
	for _, ray in rays:GetChildren() do ray.BackgroundColor3 = r.color end
	rays.Visible = true
	showToy(revealToy, ToyBuilder.PetToy(pet.id, gold), { Size = UDim2.fromScale(1, 1), ZIndex = 23 })
	UI.Set(revealUse, "My pets", UI.Orange)
	reveal.Visible = true
	UI.Pop(revealBox, 0.5, "reveal")
	UI.Sound(pet.rarity >= 4 and "Rare" or "Make", 1.1)
	if pet.rarity >= 4 or gold then UI.Confetti(r.color, 50) end
end

function Panels.Reveal(result)
	UI.Set(revealUse, "Put in factory", UI.Orange)
	local toy = result.toy
	revealed = toy
	local r = Config.Rarities[toy.rarity]
	revealTitle.Text = Economy.FullName(toy):upper() .. "!"
	revealTitle.TextColor3 = r.color:Lerp(UI.White, 0.25)
	revealName.Text = toy.name
	revealInfo.Text = ("Worth %s%s"):format(COIN, Format(Economy.SellPrice(Store.data, toy, Store.data.passes.double)))
		.. (result.found > 0 and ("   •   New discovery! +%s%s"):format(COIN, Format(result.found)) or "")
	for _, ray in rays:GetChildren() do ray.BackgroundColor3 = r.color end
	showToy(revealToy, toy, { Size = UDim2.fromScale(1, 1), ZIndex = 23 })
	local picture = revealToy:FindFirstChild("Toy")
	climb += 1
	local mine, title, titleColor = climb, revealTitle.Text, revealTitle.TextColor3
	local function show(done)
		picture.ImageColor3 = done and UI.White or Color3.new(0, 0, 0)
		revealName.Visible, revealInfo.Visible = done, done
		revealKeep.Visible, revealUse.Visible = done, done
		rays.Visible = done and (toy.rarity >= 3 or Economy.IsSpecial(toy))
	end
	finish = function()
		finish = nil
		climb += 1
		revealTitle.Text, revealTitle.TextColor3 = title, titleColor
		show(true)
		UI.Pop(revealBox, 0.5, "reveal")
		UI.Sound(toy.rarity >= 4 and "Rare" or "Make", 1 + toy.rarity * 0.04)
		if toy.rarity >= 4 or Economy.IsSpecial(toy) then UI.Confetti(r.color, toy.rarity * 9) end
	end
	reveal.Visible = true
	if toy.rarity == 1 or GuiService.ReducedMotionEnabled then return finish() end
	-- the rarity climbs one step at a time over a black outline, so better toys keep you guessing longer
	show(false)
	task.spawn(function()
		for i = 1, toy.rarity do
			local step = Config.Rarities[i]
			revealTitle.Text = step.name:upper() .. "?"
			revealTitle.TextColor3 = step.color:Lerp(UI.White, 0.25)
			UI.Pop(revealToy, 0.8)
			UI.Sound("Pop", 0.7 + i * 0.15)
			task.wait(0.18 + i * 0.03)
			if climb ~= mine then return end
		end
		finish()
	end)
end

-- the toy on show turns slowly, so you can see all of it
RunService.RenderStepped:Connect(function(dt)
	if not reveal.Visible or GuiService.ReducedMotionEnabled then return end
	local picture = revealToy:FindFirstChild("Toy")
	local model = picture and picture:FindFirstChildOfClass("Model")
	if model and model.PrimaryPart then model:PivotTo(CFrame.Angles(0, dt * 1.1, 0) * model:GetPivot()) end
end)

---------------------------------------------------------------- mixing table
do
	local p = UI.Panel("mix", "Mixing Table", "craft", UI.Pink)
	local design = { kind = "slime", opt = "Glossy", color = "bubblegum", addin = "none" }
	local left = new("Frame", { Parent = p.body, Size = UDim2.new(0.36, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(255, 226, 242) }, { UI.Corner(18) })
	local stage = new("Frame", { Parent = left, Size = UDim2.new(1, 0, 1, -242), BackgroundTransparency = 1 })
	local odds = UI.Label({ Parent = left, Position = UDim2.new(0, 10, 1, -240), Size = UDim2.new(1, -20, 0, 76), MaxSize = 20, TextColor3 = UI.Purple, TextWrapped = true })
	local nameBox = new("TextBox", { Parent = left, Position = UDim2.new(0, 12, 1, -160), Size = UDim2.new(1, -24, 0, 60), PlaceholderText = "Name your toy...", PlaceholderColor3 = UI.Grey, Text = "", ClearTextOnFocus = false,
		FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"), TextSize = 24, TextColor3 = UI.Ink, BackgroundColor3 = UI.White, TextTruncate = Enum.TextTruncate.AtEnd }, { UI.Corner(14), UI.Stroke(UI.Grey, 2), UI.Pad(10, 4) })
	local go = UI.Button({ Parent = left, Text = "Mix!", MaxSize = 32, Color = UI.Green, Position = UDim2.new(0, 12, 1, -90), Size = UDim2.new(1, -24, 0, 80) })

	local list = UI.Scroll({ Parent = p.body, Position = UDim2.new(0.36, 10, 0, 0), Size = UDim2.new(0.64, -10, 1, 0) }, UI.List(8))
	local function section(order, title, w, h)
		UI.Label({ Parent = list, LayoutOrder = order * 2 - 1, Text = title, Size = UDim2.new(1, -12, 0, 30), MaxSize = 26, TextColor3 = UI.Purple, TextXAlignment = LEFT })
		return new("Frame", { Parent = list, LayoutOrder = order * 2, BackgroundTransparency = 1, Size = UDim2.new(1, -14, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, { UI.Grid(w, h, 14) })
	end
	local kinds, opts = section(1, "1. Toy", 174, 78), section(2, "2. Style", 126, 74)
	local colors, addins = section(3, "3. Color (uses 1 dye)", 80, 76), section(4, "4. Add-in (adds value)", 174, 78)

	local kindButtons, optButtons, colorButtons, addinButtons = {}, {}, {}, {}
	local function pick(field, value)
		design[field] = value
		if field == "kind" then
			design.opt = Config.Kinds[value].options[1]
			if not Config.AddInById[design.addin].kinds[value] then design.addin = "none" end
		end
		UI.Refresh()
		UI.Pop(stage, 0.9)
	end
	local function unlock(what, id, label, price, field)
		if not confirm(what .. id, ("Tap again to unlock %s for %s%s"):format(label, COIN, Format(price))) then return end
		if UI.Ask("Buy", { what = what, id = id }) then
			UI.Sound("Rare")
			UI.Toast("Unlocked " .. label .. "!", UI.Green)
			pick(field, id)
		end
	end
	for i, id in Config.KindOrder do
		local kind = Config.Kinds[id]
		kindButtons[id] = UI.Button({ Parent = kinds, LayoutOrder = i, OnClick = function()
			if Economy.KindOpen(Store.data, id) then pick("kind", id)
			elseif Store.data.rebirths < (kind.rebirths or 0) then UI.Toast(("%s unlocks at Rebirth %d"):format(kind.name, kind.rebirths))
			else unlock("kind", id, kind.name, kind.unlock, "kind") end
		end })
	end
	for i = 1, 4 do
		optButtons[i] = UI.Button({ Parent = opts, LayoutOrder = i, OnClick = function() pick("opt", Config.Kinds[design.kind].options[i]) end })
	end
	for i, c in Config.Colors do
		local b = UI.Button({ Parent = colors, LayoutOrder = i, Color = c.color, OnClick = function()
			pick("color", c.id)
			if (Store.data.inv.dyes[c.id] or 0) == 0 then UI.Toast("Buy " .. c.name .. " dye at the Color Shop") end
		end })
		colorButtons[c.id] = b
	end
	for i, a in Config.AddIns do
		addinButtons[a.id] = UI.Button({ Parent = addins, LayoutOrder = i, MaxSize = 23, OnClick = function()
			if a.price == 0 or Store.data.owned.addins[a.id] then pick("addin", a.id) else unlock("addin", a.id, a.name, a.price, "addin") end
		end })
	end

	-- "Make it" on a customer order opens the table with that toy already chosen
	function p.opened(order)
		if not order then return end
		design.kind, design.opt, design.addin = order.kind, Config.Kinds[order.kind].options[1], "none"
		design.color = order.color or design.color
	end
	function p.refresh(data)
		for id, b in kindButtons do
			local kind = Config.Kinds[id]
			local open = Economy.KindOpen(data, id)
			local early = data.rebirths < (kind.rebirths or 0)
			UI.Set(b, open and ("%s\n%s"):format(kind.name, kind.cost == 0 and "Free" or COIN .. Format(kind.cost)) or early and ("🔒 %s\nRebirth %d"):format(kind.name, kind.rebirths) or ("🔒 %s\n%s%s"):format(kind.name, COIN, Format(kind.unlock)),
				design.kind == id and UI.Pink or open and UI.Purple or UI.Grey)
		end
		for i, b in optButtons do
			local o = Config.Kinds[design.kind].options[i]
			b.Visible = o ~= nil
			UI.Set(b, o or "", design.opt == o and UI.Pink or UI.Purple)
		end
		for id, b in colorButtons do
			UI.Set(b, "x" .. (data.inv.dyes[id] or 0))
			b.UIStroke.Color = design.color == id and UI.Pink or UI.Ink
			b.UIStroke.Thickness = design.color == id and 6 or 2
			b.BackgroundTransparency = (data.inv.dyes[id] or 0) > 0 and 0 or 0.55
		end
		for id, b in addinButtons do
			local a = Config.AddInById[id]
			local open = a.price == 0 or data.owned.addins[id]
			b.Visible = a.kinds[design.kind] == true
			local bonus = a.mult > 1 and ("+%d%%"):format(math.floor((a.mult - 1) * 100 + 0.5)) or "Plain"
			UI.Set(b, open and ("%s\n%s"):format(a.name, bonus) or ("🔒 %s\n%s%s"):format(a.name, COIN, Format(a.price)), design.addin == id and UI.Pink or open and UI.Purple or UI.Grey)
		end
		local chance = Economy.RarityOdds(Economy.Luck(data, Store.Boosts().luck))
		local legend = chance[5] + chance[6] + chance[7]
		odds.Text = ("Rare %s  •  Epic %s\nLegendary+ %s\nBig %s  •  Giant %s"):format(Economy.Percent(chance[3]), Economy.Percent(chance[4]), Economy.Percent(legend), Economy.Percent(Config.Sizes.big.chance), Economy.Percent(Config.Sizes.giant.chance))
		showToy(stage, design)
		local slime = design.kind == "slime"
		local missing = (data.inv.dyes[design.color] or 0) < 1 and "Need " .. Config.ColorById[design.color].name .. " dye"
			or slime and data.inv.glue < 1 and "Need Glue" or slime and data.inv.activator < 1 and "Need Activator"
			or not afford(Config.Kinds[design.kind].cost) and "Need " .. COIN .. Format(Config.Kinds[design.kind].cost)
		UI.Set(go, missing or "Mix!", missing and UI.Grey or UI.Green)
	end

	local busy = false
	go.Activated:Connect(function()
		if busy then return end
		busy = true
		-- wobble the preview while the server rolls the result
		local started = os.clock()
		task.spawn(function()
			for i = 1, 5 do
				if not busy then break end
				UI.Pop(stage, i % 2 == 0 and 0.82 or 1.16)
				UI.Sound("Squish", 0.8 + i * 0.1)
				task.wait(0.16)
			end
		end)
		local res = UI.Ask("Make", { kind = design.kind, opt = design.opt, color = design.color, addin = design.addin, name = nameBox.Text })
		if res then task.wait(math.max(0, 0.8 - (os.clock() - started))) end
		busy = false
		if res then
			nameBox.Text = ""
			Panels.Reveal(res)
		end
	end)
end

---------------------------------------------------------------- supply shops
do
	local p = UI.Panel("shop", "Shop", "shop", UI.Blue)
	local list = UI.Scroll({ Parent = p.body, Size = UDim2.fromScale(1, 1) }, UI.Grid(292, 196, 14))
	local which, cards = nil, {}
	local function add(order, what, id, name, price, color, icon)
		local card = UI.Card({ Parent = list, LayoutOrder = order })
		local swatch = new("Frame", { Parent = card, Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(72, 80), BackgroundColor3 = color }, { UI.Corner(16), UI.Stroke(UI.Ink, 3) })
		if icon then UI.Icon(icon, { Parent = swatch, Size = UDim2.fromScale(1, 1) })
		else new("Frame", { Parent = swatch, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(12, 40), BackgroundColor3 = UI.White, BackgroundTransparency = 0.45 }, { UI.Corner(6) }) end
		UI.Label({ Parent = card, Position = UDim2.fromOffset(98, 14), Size = UDim2.new(1, -110, 0, 40), Text = name, MaxSize = 28, TextXAlignment = LEFT })
		local have = UI.Label({ Parent = card, Position = UDim2.fromOffset(98, 56), Size = UDim2.new(1, -110, 0, 32), MaxSize = 23, TextColor3 = UI.Purple, TextXAlignment = LEFT })
		local buttons = {}
		for i, qty in { 1, 5, 25 } do
			buttons[qty] = UI.Button({ Parent = card, Position = UDim2.fromOffset(10 + (i - 1) * 92, 108), Size = UDim2.fromOffset(84, 78), MaxSize = 22, OnClick = function()
				if UI.Ask("Buy", { what = what, id = id, qty = qty }) then UI.Sound("Coin", 1.2) end
			end })
		end
		table.insert(cards, function(data)
			local mult = what == "dye" and Config.ColorById[id].mult or 1
			have.Text = ("Have %d%s"):format(what == "dye" and (data.inv.dyes[id] or 0) or data.inv[id], mult > 1 and (" • x%.4g"):format(mult) or "")
			for qty, b in buttons do UI.Set(b, ("x%d\n%s%s"):format(qty, COIN, Format(price * qty)), afford(price * qty) and UI.Green or UI.Grey) end
		end)
	end
	function p.opened(id)
		if id == which then return end
		which, cards = id, {}
		UI.Clear(list)
		list.CanvasPosition = Vector2.zero
		if id == "color" then
			p.title.Text = "Color Shop"
			for i, c in Config.Colors do add(i, "dye", c.id, c.name, c.price, c.color) end
		else
			p.title.Text = Config.Ingredients[id].name .. " Shop"
			local ing = Config.Ingredients[id]
			add(1, "ingredient", id, ing.name, ing.price, Color3.fromRGB(225, 238, 255), ing.icon)
		end
	end
	function p.refresh(data) for _, fn in cards do fn(data) end end
end

---------------------------------------------------------------- toys: browse, play, fuse, sell, pick for a line
do
	local p = UI.Panel("toys", "My Toys", "toys", UI.Purple)
	local PAGE = 6
	local mode, pickLine, page, selected, shown = "play", nil, 1, nil, {}
	local grid = new("Frame", { Parent = p.body, Size = UDim2.new(0.64, -8, 1, -84), BackgroundTransparency = 1 },
		{ new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -8, 0.5, -6), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local empty = UI.Label({ Parent = p.body, Position = UDim2.fromScale(0.05, 0.3), Size = UDim2.new(0.54, 0, 0, 80), MaxSize = 30, TextColor3 = UI.Grey, TextWrapped = true, Text = "No toys yet! Mix your first one at the Mixing Table." })
	local foot = new("Frame", { Parent = p.body, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(0.64, -8, 0, 74), BackgroundTransparency = 1 })
	local side = UI.Card({ Parent = p.body, Position = UDim2.new(0.64, 6, 0, 0), Size = UDim2.new(0.36, -6, 1, 0) })

	local cards = {}
	for i = 1, PAGE do
		local card = new("TextButton", { Parent = grid, LayoutOrder = i, Text = "", BackgroundColor3 = UI.White, Visible = false }, { UI.Corner(16), UI.Stroke(UI.Grey, 4) })
		new("Frame", { Name = "Pic", Parent = card, Position = UDim2.fromOffset(6, 4), Size = UDim2.new(1, -12, 1, -62), BackgroundTransparency = 1 })
		UI.Label({ Name = "Title", Parent = card, Position = UDim2.new(0, 6, 1, -58), Size = UDim2.new(1, -12, 0, 28), MaxSize = 23, TextTruncate = Enum.TextTruncate.AtEnd })
		UI.Bright({ Name = "Price", Parent = card, Position = UDim2.new(0, 6, 1, -31), Size = UDim2.new(1, -12, 0, 26), MaxSize = 21 })
		UI.Bright({ Name = "Mark", Parent = card, Position = UDim2.fromOffset(6, 4), Size = UDim2.new(1, -12, 0, 26), MaxSize = 22, ZIndex = 4, TextXAlignment = LEFT })
		card.Activated:Connect(function()
			if shown[i] then
				selected = shown[i].id
				UI.Pop(card, 0.94)
				UI.Sound("Click")
				UI.Refresh()
			end
		end)
		cards[i] = card
	end
	local prev = UI.Button({ Parent = foot, Text = "<", MaxSize = 36, Color = UI.Blue, Size = UDim2.fromOffset(74, 74), OnClick = function() page -= 1; UI.Refresh() end })
	local pageLabel = UI.Label({ Parent = foot, Position = UDim2.fromOffset(78, 4), Size = UDim2.fromOffset(104, 66), MaxSize = 24, TextWrapped = true })
	local nextB = UI.Button({ Parent = foot, Text = ">", MaxSize = 36, Color = UI.Blue, Position = UDim2.fromOffset(186, 0), Size = UDim2.fromOffset(74, 74), OnClick = function() page += 1; UI.Refresh() end })
	local bulk = {}
	for i, text in { "Sell Common", "Sell to Uncommon", "Sell to Rare" } do
		bulk[i] = UI.Button({ Parent = foot, Text = text, MaxSize = 21, Color = Config.Rarities[i].color:Lerp(UI.Ink, 0.2), Position = UDim2.new((i - 1) / 3, 266 - (i - 1) * 88, 0, 0), Size = UDim2.new(1 / 3, -95, 1, 0), OnClick = function()
			if not confirm("bulk" .. i, ("Tap again to sell every toy up to %s. Locked, Golden, Galaxy, Big, Giant and factory toys stay."):format(Config.Rarities[i].name)) then return end
			local res = UI.Ask("SellAll", { max = i })
			if res then UI.Sound("Coin"); UI.Toast(("Sold %d toys for %s%s!"):format(res.count, COIN, Format(res.coins)), UI.Green) end
		end })
		bulk[i].Label.Position, bulk[i].Label.Size = UDim2.fromOffset(3, 4), UDim2.new(1, -6, 1, -16)
	end

	local pic = new("Frame", { Parent = side, Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 1, -264), BackgroundTransparency = 1 })
	local title = UI.Label({ Parent = side, Position = UDim2.new(0, 10, 1, -258), Size = UDim2.new(1, -20, 0, 32), MaxSize = 28 })
	local rarity = UI.Bright({ Parent = side, Position = UDim2.new(0, 10, 1, -226), Size = UDim2.new(1, -20, 0, 28), MaxSize = 24 })
	local info = UI.Label({ Parent = side, Position = UDim2.new(0, 10, 1, -198), Size = UDim2.new(1, -20, 0, 26), MaxSize = 21, TextColor3 = UI.Purple })
	local main = UI.Button({ Parent = side, Position = UDim2.new(0, 10, 1, -168), Size = UDim2.new(1, -20, 0, 76), MaxSize = 30, Color = UI.Green })
	local fuse = UI.Button({ Parent = side, Position = UDim2.new(0, 10, 1, -86), Size = UDim2.new(0.5, -15, 0, 76), MaxSize = 21, Color = UI.Pink })
	local lock = UI.Button({ Parent = side, Position = UDim2.new(0.5, 5, 1, -86), Size = UDim2.new(0.5, -15, 0, 76), MaxSize = 24, Color = UI.Blue })

	main.Activated:Connect(function()
		local toy = Economy.FindToy(Store.data, selected)
		if not toy then return end
		if mode == "pick" then
			if UI.Ask("Load", { line = pickLine, id = toy.id }) then UI.Sound("Make"); UI.Open("factory") end
		elseif mode == "sell" then
			if toy.rarity >= 3 and not confirm("sell" .. toy.id, "Tap again to sell " .. toy.name) then return end
			local res = UI.Ask("Sell", { id = toy.id })
			if res then UI.Sound("Coin"); UI.Toast(("Sold for %s%s!"):format(COIN, Format(res.coins)), UI.Green) end
		elseif UI.Ask("Equip", { id = toy.id }) then
			UI.Open(nil)
		end
	end)
	fuse.Activated:Connect(function()
		local toy = Economy.FindToy(Store.data, selected)
		if not toy or not confirm("fuse" .. toy.id, ("Tap again to fuse: uses up 2 other %s %ss"):format(Config.Rarities[toy.rarity].name, Config.Kinds[toy.kind].name)) then return end
		local res = UI.Ask("Fuse", { id = toy.id })
		if res then Panels.Reveal(res) end
	end)
	lock.Activated:Connect(function() if selected then UI.Ask("Lock", { id = selected }) end end)

	function p.opened(m, line)
		mode, pickLine, page, selected = m or "play", line, 1, nil
	end
	function p.refresh(data)
		p.title.Text = mode == "sell" and "Sell Stand" or mode == "pick" and "Pick a toy for Line " .. pickLine or "My Toys"
		local toys = table.clone(data.toys)
		table.sort(toys, function(a, b)
			local va, vb = Economy.Value(a), Economy.Value(b)
			if va == vb then return a.id > b.id end
			if mode == "sell" then return va < vb end
			return va > vb
		end)
		local pages = math.max(1, math.ceil(#toys / PAGE))
		page = math.clamp(page, 1, pages)
		pageLabel.Text = ("%d/%d\n🧸%d/%d"):format(page, pages, #toys, Economy.MaxToys(data, data.passes.bigbag))
		prev.Visible, nextB.Visible = page > 1, page < pages
		empty.Visible = #toys == 0
		for _, b in bulk do b.Visible = mode == "sell" and #toys > 0 end
		if not Economy.FindToy(data, selected) then selected = toys[1] and toys[1].id end
		for i, card in cards do
			local toy = toys[(page - 1) * PAGE + i]
			shown[i] = toy
			card.Visible = toy ~= nil
			showToy(card.Pic, toy)
			if toy then
				local r, line = Config.Rarities[toy.rarity], Economy.LineOf(data, toy.id)
				card.Title.Text = toy.name
				card.Price.Text = COIN .. Format(Economy.SellPrice(data, toy, data.passes.double))
				card.Price.TextColor3 = Color3.fromRGB(255, 220, 80)
				card.Mark.Text = (toy.locked and "🔒 " or "") .. (line and "🏭" .. line .. " " or "") .. (toy.size and Config.Sizes[toy.size].name:upper() .. "!" or "")
				card.UIStroke.Color = r.color
				card.UIStroke.Thickness = toy.id == selected and 8 or 4
				card.BackgroundColor3 = r.color:Lerp(UI.White, 0.82)
			end
		end
		local toy = Economy.FindToy(data, selected)
		side.Visible = toy ~= nil
		if not toy then return end
		local r, line = Config.Rarities[toy.rarity], Economy.LineOf(data, toy.id)
		showToy(pic, toy)
		title.Text = toy.name
		rarity.Text = Economy.FullName(toy)
		rarity.TextColor3 = r.color:Lerp(UI.White, 0.3)
		info.Text = ("Tap %s%s  •  Line %s%s/s"):format(COIN, Format(Economy.PlayReward(data, toy, 0, 1, data.passes.double)), COIN, Economy.FormatRate(Economy.LineRate(data, { level = 1 }, toy, data.passes.double)))
		if mode == "sell" then
			UI.Set(main, line and "Busy in factory" or toy.locked and "Locked" or "Sell " .. COIN .. Format(Economy.SellPrice(data, toy, data.passes.double)), (line or toy.locked) and UI.Grey or UI.Orange)
		else
			UI.Set(main, mode == "pick" and "Use on Line " .. pickLine or Config.Kinds[toy.kind].verb .. " it!", UI.Green)
		end
		local same = #Economy.Fuel(data, toy)
		local maxed = toy.rarity >= Config.FUSE_MAX
		UI.Set(fuse, maxed and "Max rarity" or ("Fuse 3\n%d/3 ready"):format(math.min(3, same + 1)), not maxed and same >= 2 and UI.Pink or UI.Grey)
		UI.Set(lock, toy.locked and "Unlock" or "Lock", UI.Blue)
	end
end

---------------------------------------------------------------- factory
do
	local p = UI.Panel("factory", "My Factory", "factory", UI.Orange)
	local total = UI.Label({ Parent = p.body, Position = UDim2.fromOffset(4, 14), Size = UDim2.new(1, -500, 0, 46), MaxSize = 32, TextColor3 = UI.Green, TextXAlignment = LEFT })
	UI.Button({ Parent = p.body, Text = "Use best toys", MaxSize = 24, Color = UI.Pink, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -310, 0, 0), Size = UDim2.fromOffset(180, 74), OnClick = function()
		if UI.Ask("LoadBest") then UI.Sound("Make") end
	end })
	UI.Button({ Parent = p.body, Text = "Style", MaxSize = 24, Color = UI.Purple, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -160, 0, 0), Size = UDim2.fromOffset(140, 74), OnClick = function() UI.Open("themes") end })
	UI.Button({ Parent = p.body, Text = "Go there", MaxSize = 24, Color = UI.Blue, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(150, 74), OnClick = function()
		if UI.Ask("Travel", { to = "home" }) then UI.Open(nil) end
	end })
	local list = UI.Scroll({ Parent = p.body, Position = UDim2.fromOffset(0, 82), Size = UDim2.new(1, 0, 1, -82) }, UI.List(12))
	local rows = {}
	for i = 1, Config.LINE_COUNT do
		local row = UI.Card({ Name = "Line" .. i, Parent = list, LayoutOrder = i, Size = UDim2.new(1, -14, 0, 98) })
		local pic = new("Frame", { Parent = row, Position = UDim2.fromOffset(8, 5), Size = UDim2.fromOffset(100, 88), BackgroundColor3 = UI.Pale }, { UI.Corner(14) })
		local name = UI.Label({ Parent = row, Position = UDim2.fromOffset(120, 10), Size = UDim2.new(1, -640, 0, 38), MaxSize = 28, TextXAlignment = LEFT })
		local rate = UI.Label({ Parent = row, Position = UDim2.fromOffset(120, 50), Size = UDim2.new(1, -640, 0, 34), MaxSize = 25, TextColor3 = UI.Green, TextXAlignment = LEFT })
		local function button(x, w, color, fn)
			return UI.Button({ Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -x, 0.5, 0), Size = UDim2.fromOffset(w, 78), MaxSize = 23, Color = color, OnClick = fn })
		end
		local pick = button(350, 150, UI.Purple, function() UI.Open("toys", "pick", i) end)
		local level = button(130, 210, UI.Green, function()
			if not Store.data.lines[i] then
				if UI.Ask("BuyLine") then UI.Sound("Rare"); UI.Toast("Line " .. i .. " is open! Pick a toy for it.", UI.Green) end
			elseif UI.Ask("LevelLine", { line = i }) then UI.Sound("Coin", 1.1) end
		end)
		local max = button(10, 110, UI.Orange, function() if UI.Ask("LevelLine", { line = i, max = true }) then UI.Sound("Coin", 1.4) end end)
		rows[i] = function(data)
			local line = data.lines[i]
			local nextUp = i == #data.lines + 1
			row.Visible = line ~= nil or nextUp
			if not row.Visible then return end
			local toy = line and Economy.FindToy(data, line.toy)
			showToy(pic, toy)
			pick.Visible, max.Visible = line ~= nil, line ~= nil
			if not line then
				name.Text, rate.Text = "Line " .. i, "Another machine!"
				UI.Set(level, "Unlock\n" .. COIN .. Format(Config.LinePrices[i]), afford(Config.LinePrices[i]) and UI.Green or UI.Grey)
				return
			end
			name.Text = ("Line %d  •  Lv %d"):format(i, line.level)
			rate.Text = toy and ("+%s%s/s"):format(COIN, Economy.FormatRate(Economy.LineRate(data, line, toy, data.passes.double))) or "Needs a toy!"
			rate.TextColor3 = toy and UI.Green or UI.Red
			UI.Set(pick, toy and "Change toy" or "Pick a toy", toy and UI.Purple or UI.Pink)
			local cost = Economy.LineCost(line.level)
			UI.Set(level, cost and ("Upgrade +%d%%\n%s%s"):format(math.floor((Config.LINE_GAIN - 1) * 100 + 0.5), COIN, Format(cost)) or "Max level", cost and afford(cost) and UI.Green or UI.Grey)
			UI.Set(max, "Max", cost and afford(cost) and UI.Orange or UI.Grey)
		end
	end
	function p.opened(focus) list.CanvasPosition = Vector2.new(0, focus and math.max(0, focus - 2) * 110 or 0) end
	function p.refresh(data)
		local boost = Store.Boosts().income
		total.Text = ("+%s%s/s"):format(COIN, Economy.FormatRate(Economy.Income(data, data.passes.double) * boost)) .. (boost > 1 and ("  (x%.3g boost)"):format(boost) or "")
		for _, fn in rows do fn(data) end
	end
end

---------------------------------------------------------------- upgrades + rebirth
do
	local p = UI.Panel("upgrades", "Upgrades", "upgrade", UI.Green)
	local list = UI.Scroll({ Parent = p.body, Size = UDim2.fromScale(1, 1) }, UI.Grid(445, 130, 14))
	local rows = {}
	for i, id in Config.UpgradeOrder do
		local u = Config.Upgrades[id]
		local card = UI.Card({ Name = id, Parent = list, LayoutOrder = i })
		UI.Icon(u.icon, { Parent = card, Position = UDim2.fromOffset(10, 14), Size = UDim2.fromOffset(62, 62) })
		UI.Label({ Parent = card, Position = UDim2.fromOffset(82, 12), Size = UDim2.fromOffset(196, 34), Text = u.name, MaxSize = 27, TextXAlignment = LEFT })
		UI.Label({ Parent = card, Position = UDim2.fromOffset(82, 46), Size = UDim2.fromOffset(196, 28), Text = u.desc, MaxSize = 21, TextColor3 = UI.Purple, TextXAlignment = LEFT })
		local bar = UI.Bar({ Parent = card, Position = UDim2.fromOffset(14, 88), Size = UDim2.fromOffset(264, 28), Color = UI.Pink })
		local buy = UI.Button({ Parent = card, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(140, 90), OnClick = function()
			if UI.Ask("Upgrade", { id = id }) then UI.Sound("Coin", 1.3) end
		end })
		rows[i] = function(data)
			local level = data.upgrades[id]
			local cost = Economy.UpgradeCost(id, level)
			UI.SetBar(bar, level / u.max, ("%d / %d"):format(level, u.max))
			UI.Set(buy, cost and "Buy\n" .. COIN .. Format(cost) or "Max!", cost and afford(cost) and UI.Green or UI.Grey)
		end
	end
	function p.refresh(data) for _, fn in rows do fn(data) end end
end

do
	local p = UI.Panel("rebirth", "Rebirth", "rebirth", UI.Blue)
	local big = UI.Label({ Parent = p.body, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 62), MaxSize = 50, TextColor3 = UI.Blue })
	local function column(x, title, color, text)
		local c = UI.Card({ Parent = p.body, Position = UDim2.new(x, x == 0 and 0 or 7, 0, 76), Size = UDim2.new(0.5, -7, 1, -236) })
		UI.Label({ Parent = c, Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 0, 36), Text = title, MaxSize = 30, TextColor3 = color })
		return UI.Label({ Parent = c, Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 1, -58), Text = text, MaxSize = 25, TextWrapped = true })
	end
	local gain = column(0, "You get", UI.Green, "")
	column(0.5, "You restart", UI.Red, "Coins, machines and upgrades.\n\nYou KEEP all toys, unlocks, dyes, Toy Box upgrades and discoveries.")
	local bar = UI.Bar({ Parent = p.body, Position = UDim2.new(0, 0, 1, -146), Size = UDim2.new(1, 0, 0, 44), Color = UI.Orange })
	local go = UI.Button({ Parent = p.body, Position = UDim2.new(0.5, -190, 1, -90), Size = UDim2.fromOffset(380, 84), MaxSize = 34, OnClick = function()
		if not afford(Economy.RebirthCost(Store.data.rebirths)) then return UI.Toast("Keep earning! You're not there yet.") end
		if not confirm("rebirth", "Tap again to rebirth. Coins, machines and upgrades restart!") then return end
		local res = UI.Ask("Rebirth")
		if res then
			UI.Sound("Rare")
			UI.Open(nil)
			UI.Confetti(UI.Blue, 60)
			UI.Toast(("Rebirth %d! You now earn x%d."):format(res, res + 1), UI.Green)
		end
	end })
	function p.refresh(data)
		local cost = Economy.RebirthCost(data.rebirths)
		big.Text = ("Coins x%d  →  x%d"):format(data.rebirths + 1, data.rebirths + 2)
		gain.Text = ("x%d coins from everything, forever\n+10%% luck%s"):format(data.rebirths + 2, data.rebirths < Config.REMOTE_SHOP_REBIRTHS and "\nUse every shop from anywhere!" or "")
		UI.SetBar(bar, data.coins / cost, ("%s%s / %s"):format(COIN, Format(data.coins), Format(cost)))
		UI.Set(go, "Rebirth!", afford(cost) and UI.Green or UI.Grey)
	end
end

---------------------------------------------------------------- factory looks
do
	local p = UI.Panel("themes", "Factory Style", "color", UI.Purple)
	local list = UI.Scroll({ Parent = p.body, Size = UDim2.fromScale(1, 1) }, UI.Grid(292, 176, 14))
	local rows = {}
	for i, t in Config.Themes do
		local card = UI.Card({ Parent = list, LayoutOrder = i })
		for c, color in { t.main or UI.Pink, t.floor or UI.Cream, t.accent or UI.White } do
			new("Frame", { Parent = card, Position = UDim2.fromOffset(12 + (c - 1) * 44, 12), Size = UDim2.fromOffset(38, 48), BackgroundColor3 = color }, { UI.Corner(10), UI.Stroke(UI.Ink, 2) })
		end
		UI.Label({ Parent = card, Position = UDim2.fromOffset(148, 14), Size = UDim2.fromOffset(134, 46), Text = t.name, MaxSize = 25, TextWrapped = true })
		local b = UI.Button({ Parent = card, Position = UDim2.fromOffset(12, 84), Size = UDim2.new(1, -24, 0, 80), OnClick = function()
			local data = Store.data
			if t.price == 0 or data.owned.themes[t.id] then
				if UI.Ask("Theme", { id = t.id }) then UI.Toast("Your factory looks great!", UI.Green) end
			elseif data.rebirths < (t.rebirths or 0) then UI.Toast(("%s unlocks at Rebirth %d"):format(t.name, t.rebirths))
			elseif confirm("theme" .. t.id, ("Tap again to unlock %s for %s%s"):format(t.name, COIN, Format(t.price))) and UI.Ask("Buy", { what = "theme", id = t.id }) then
				UI.Sound("Rare")
				UI.Ask("Theme", { id = t.id })
			end
		end })
		rows[i] = function(data)
			local owned = t.price == 0 or data.owned.themes[t.id]
			local early = data.rebirths < (t.rebirths or 0)
			UI.Set(b, data.theme == t.id and "Using" or owned and "Use" or early and "🔒 Rebirth " .. t.rebirths or "🔒 " .. COIN .. Format(t.price),
				data.theme == t.id and UI.Pink or owned and UI.Purple or not early and afford(t.price) and UI.Green or UI.Grey)
		end
	end
	function p.refresh(data) for _, fn in rows do fn(data) end end
end

---------------------------------------------------------------- customer orders + potions
do
	local p = UI.Panel("orders", "Customer Orders", "gift", UI.Purple)
	local top = new("Frame", { Parent = p.body, Size = UDim2.new(1, 0, 1, -128), BackgroundTransparency = 1 })
	local cards = {}
	for i = 1, Config.ORDER_COUNT do
		local card = UI.Card({ Parent = top, Position = UDim2.new((i - 1) / 3, 3, 0, 3), Size = UDim2.new(1 / 3, -12, 1, -6) })
		local who = UI.Label({ Parent = card, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 32), MaxSize = 26, TextColor3 = UI.Purple })
		local pic = new("Frame", { Parent = card, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 42), Size = UDim2.new(1, -40, 1, -218), BackgroundTransparency = 1 })
		local want = UI.Label({ Parent = card, Position = UDim2.new(0, 10, 1, -174), Size = UDim2.new(1, -20, 0, 50), MaxSize = 24, TextWrapped = true })
		local pay = UI.Bright({ Parent = card, Position = UDim2.new(0, 10, 1, -122), Size = UDim2.new(1, -20, 0, 32), MaxSize = 27, TextColor3 = Color3.fromRGB(255, 220, 80) })
		local go = UI.Button({ Parent = card, Position = UDim2.new(0, 10, 1, -86), Size = UDim2.new(1, -112, 0, 78), OnClick = function()
			local order = Store.data.orders[i]
			if not order or order.ready then return end
			if not Economy.OrderMatch(Store.data, order) then return UI.Open("mix", order) end
			local res = UI.Ask("FillOrder", { slot = i })
			if res then
				UI.Sound("Rare")
				UI.Confetti(UI.Orange, 14)
				UI.Toast(("+%s%s"):format(COIN, Format(res.coins)) .. (res.potion and " and a " .. Config.Potions[res.potion].name .. "!" or "!"), UI.Green)
			end
		end })
		local skip = UI.Button({ Parent = card, Text = "Skip", MaxSize = 22, Color = UI.Grey, Position = UDim2.new(1, -94, 1, -86), Size = UDim2.fromOffset(84, 78), OnClick = function()
			if confirm("skip" .. i, "Tap again to skip this order") then UI.Ask("SkipOrder", { slot = i }) end
		end })
		cards[i] = function(data)
			local order = data.orders[i]
			local waiting = not order or order.ready
			go.Visible, skip.Visible, pay.Visible = not waiting, not waiting, not waiting
			if waiting then
				who.Text = "Next customer"
				want.Text = ("Arriving in %ds"):format(math.max(0, math.ceil((order and order.ready or 0) - workspace:GetServerTimeNow())))
				showToy(pic, nil)
				return
			end
			local color = order.color and Config.ColorById[order.color]
			who.Text = order.who .. " wants"
			want.Text = ("%s%s %s"):format(Config.Rarities[order.rarity].name, order.rarity < #Config.Rarities and "+" or "", (color and color.name .. " " or "") .. Config.Kinds[order.kind].name)
			pay.Text = COIN .. Format(Economy.OrderReward(data, order, data.passes.double))
			showToy(pic, { kind = order.kind, opt = Config.Kinds[order.kind].options[1], color = order.color or "snow", addin = "none", rarity = 1, finish = "normal" })
			local have = Economy.OrderMatch(data, order)
			UI.Set(go, have and "Give toy" or "Make it", have and UI.Green or UI.Blue)
		end
	end
	local shelf = new("Frame", { Parent = p.body, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 120), BackgroundTransparency = 1 })
	for i, id in Config.PotionOrder do
		local potion = Config.Potions[id]
		local card = UI.Card({ Parent = shelf, Position = UDim2.new((i - 1) / 3, 3, 0, 6), Size = UDim2.new(1 / 3, -12, 1, -12), BackgroundColor3 = potion.color:Lerp(UI.White, 0.78) })
		local title = UI.Label({ Parent = card, Position = UDim2.fromOffset(12, 14), Size = UDim2.new(1, -122, 0, 32), MaxSize = 24, TextXAlignment = LEFT })
		local note = UI.Label({ Parent = card, Position = UDim2.fromOffset(12, 52), Size = UDim2.new(1, -122, 0, 30), MaxSize = 22, TextColor3 = UI.Purple, TextXAlignment = LEFT })
		local drink = UI.Button({ Parent = card, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(96, 84), OnClick = function()
			if UI.Ask("Drink", { id = id }) then UI.Sound("Stretch", 1.4); UI.Toast(potion.name .. "! " .. potion.desc .. " for 10 minutes", potion.color:Lerp(UI.Ink, 0.3)) end
		end })
		cards[#cards + 1] = function(data)
			local left = (data.boosts[id] or 0) - workspace:GetServerTimeNow()
			title.Text = potion.name
			note.Text = left > 0 and ("%d:%02d left"):format(left // 60, left % 60) or potion.desc
			UI.Set(drink, "Drink\nx" .. data.potions[id], data.potions[id] > 0 and UI.Green or UI.Grey)
		end
	end
	function p.refresh(data) for _, fn in cards do fn(data) end end
end
function Panels.OrderReady(data)
	for _, o in data.orders do
		if not o.ready and Economy.OrderMatch(data, o) then return true end
	end
	return false
end

---------------------------------------------------------------- pets
do
	local p = UI.Panel("pets", "Pets", "pet", UI.Blue)
	local list = UI.Scroll({ Parent = p.body, Size = UDim2.fromScale(1, 1) }, UI.List(10))
	local eggs = new("Frame", { Parent = list, LayoutOrder = 1, Size = UDim2.new(1, -14, 0, 226), BackgroundTransparency = 1 })
	local rows = {}
	for i, id in Config.EggOrder do
		local egg = Config.Eggs[id]
		local card = UI.Card({ Parent = eggs, Position = UDim2.new((i - 1) / 3, 3, 0, 3), Size = UDim2.new(1 / 3, -10, 1, -6), BackgroundColor3 = egg.color:Lerp(UI.White, 0.7) })
		UI.Label({ Parent = card, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 30), Text = egg.name, MaxSize = 26 })
		local pic = new("Frame", { Parent = card, Position = UDim2.fromOffset(4, 38), Size = UDim2.fromOffset(104, 96), BackgroundTransparency = 1 })
		showToy(pic, ToyBuilder.EggToy(id))
		local odds = {}
		for _, e in Economy.EggOdds(id) do table.insert(odds, ("%s %s"):format(e.pet.name, Economy.Percent(e.p))) end
		UI.Label({ Parent = card, Position = UDim2.fromOffset(112, 36), Size = UDim2.new(1, -120, 0, 98), Text = table.concat(odds, "\n"), MaxSize = 22, TextColor3 = UI.Purple })
		local function buy(count)
			return function()
				local data = Store.data
				if data.rebirths < (egg.rebirths or 0) then return UI.Toast(("%s unlocks at Rebirth %d"):format(egg.name, egg.rebirths)) end
				local res = UI.Ask("Hatch", { egg = id, count = count })
				if res then Panels.RevealPets(res.pets) end
			end
		end
		local one = UI.Button({ Parent = card, Position = UDim2.new(0, 8, 1, -84), Size = UDim2.new(0.62, -10, 0, 76), OnClick = buy(1) })
		local three = UI.Button({ Parent = card, Position = UDim2.new(0.62, 4, 1, -84), Size = UDim2.new(0.38, -12, 0, 76), OnClick = buy(3) })
		table.insert(rows, function(data)
			local early = data.rebirths < (egg.rebirths or 0)
			UI.Set(one, early and "🔒 Rebirth " .. egg.rebirths or "Hatch\n" .. COIN .. Format(egg.price), not early and afford(egg.price) and UI.Green or UI.Grey)
			UI.Set(three, "x3", not early and afford(egg.price * 3) and UI.Green or UI.Grey)
		end)
	end
	local bar = new("Frame", { Parent = list, LayoutOrder = 2, Size = UDim2.new(1, -14, 0, 76), BackgroundTransparency = 1 })
	local note = UI.Label({ Parent = bar, Position = UDim2.fromOffset(6, 16), Size = UDim2.new(1, -230, 0, 44), MaxSize = 27, TextColor3 = UI.Green, TextXAlignment = LEFT })
	local bestB = UI.Button({ Parent = bar, Text = "Equip best", Color = UI.Pink, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(200, 76), OnClick = function() UI.Ask("BestPets") end })
	local grid = new("Frame", { Parent = list, LayoutOrder = 3, BackgroundTransparency = 1, Size = UDim2.new(1, -14, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, { UI.Grid(292, 178, 12) })
	-- strongest first; golden twins sit next to their normal pet
	local order = {}
	for _, pet in Config.Pets do
		for _, key in { pet.id, pet.id .. "*" } do table.insert(order, key) end
	end
	for i, key in order do
		local pet, gold, bonus = Economy.Pet(key)
		local card = nil
		table.insert(rows, function(data)
			local n = data.pets[key] or 0
			if n < 1 then
				if card then card.Visible = false end
				return
			end
			if not card then -- built the first time you own it
				card = UI.Card({ Parent = grid, LayoutOrder = -i, BackgroundColor3 = (gold and Color3.fromRGB(255, 205, 60) or Config.Rarities[pet.rarity].color):Lerp(UI.White, 0.75) })
				local pic = new("Frame", { Parent = card, Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(100, 88), BackgroundTransparency = 1 })
				showToy(pic, ToyBuilder.PetToy(pet.id, gold))
				UI.Label({ Name = "Title", Parent = card, Position = UDim2.fromOffset(106, 14), Size = UDim2.new(1, -114, 0, 34), MaxSize = 24 })
				UI.Label({ Parent = card, Position = UDim2.fromOffset(106, 50), Size = UDim2.new(1, -114, 0, 32), Text = ("+%d%%"):format(math.floor(bonus * 100 + 0.5)), MaxSize = 26, TextColor3 = UI.Green })
				UI.Button({ Name = "Use", Parent = card, Position = UDim2.new(0, 8, 1, -84), Size = UDim2.new(gold and 1 or 0.5, gold and -16 or -12, 0, 76), OnClick = function() UI.Ask("EquipPet", { id = key }) end })
				if not gold then
					UI.Button({ Name = "Gold", Parent = card, Position = UDim2.new(0.5, 4, 1, -84), Size = UDim2.new(0.5, -12, 0, 76), OnClick = function()
						local res = UI.Ask("GoldPet", { id = key })
						if res then Panels.RevealPets(res.pets) end
					end })
				end
			end
			card.Visible = true
			card.Title.Text = (gold and "Gold " or "") .. pet.name .. (n > 1 and " x" .. n or "")
			local on = table.find(data.petsOn, key) ~= nil
			UI.Set(card.Use, on and "Following" or "Equip", on and UI.Pink or UI.Purple)
			if not gold then UI.Set(card.Gold, ("Gold\n%d/%d"):format(math.min(n, Config.PET_MERGE), Config.PET_MERGE), n >= Config.PET_MERGE and UI.Orange or UI.Grey) end
		end)
	end
	function p.refresh(data)
		local any = next(data.pets) ~= nil
		bestB.Visible = any
		note.Text = any and ("%d/%d following  •  +%d%% coins"):format(#data.petsOn, Config.PET_SLOTS, math.floor(Economy.PetBonus(data) * 100 + 0.5)) or "Hatch an egg! Pets follow you and boost your coins."
		for _, fn in rows do fn(data) end
	end
end

---------------------------------------------------------------- play-time gifts
local function playedToday(data) return data.free.secs + (os.clock() - (Store.at or os.clock())) end
function Panels.FreeReady(data)
	for i, g in Config.FreeGifts do
		if data.free.secs >= g.min * 60 and not data.free.got[tostring(i)] then return true end
	end
	return false
end
do
	local p = UI.Panel("free", "Play Gifts", "clock", UI.Orange)
	UI.Label({ Parent = p.body, Size = UDim2.new(1, 0, 0, 40), Text = "Free gifts for playing today. New ones every day!", MaxSize = 27, TextColor3 = UI.Purple })
	local cells = {}
	for i, g in Config.FreeGifts do
		local card = UI.Card({ Parent = p.body, Position = UDim2.new((i - 1) / #Config.FreeGifts, 4, 0, 52), Size = UDim2.new(1 / #Config.FreeGifts, -12, 1, -58) })
		UI.Bright({ Parent = card, Position = UDim2.fromOffset(4, 10), Size = UDim2.new(1, -8, 0, 32), Text = g.min .. " min", MaxSize = 27 })
		UI.Icon(g.coins and "coin" or g.egg and "pet" or Config.Potions[g.potion].icon, { Parent = card, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(84, 84) })
		local label = UI.Label({ Parent = card, Position = UDim2.new(0, 6, 1, -156), Size = UDim2.new(1, -12, 0, 58), MaxSize = 23, TextWrapped = true })
		local b = UI.Button({ Parent = card, Position = UDim2.new(0, 8, 1, -90), Size = UDim2.new(1, -16, 0, 80), OnClick = function()
			local res = UI.Ask("ClaimFree", { slot = i })
			if not res then return end
			UI.Sound("Rare")
			if res.pets then Panels.RevealPets(res.pets) else UI.Toast(res.coins and ("+%s%s!"):format(COIN, Format(res.coins)) or "You got a " .. res.text .. "!", UI.Green) end
		end })
		cells[i] = function(data)
			local left = g.min * 60 - playedToday(data)
			local got = data.free.got[tostring(i)]
			label.Text = g.coins and COIN .. Format(Economy.Treat(data, g.coins, g.seconds, data.passes.double)) or g.text
			UI.Set(b, got and "✔ Got it" or data.free.secs >= g.min * 60 and "Open!" or ("%d:%02d"):format(math.max(left, 0) // 60, math.max(left, 0) % 60), not got and data.free.secs >= g.min * 60 and UI.Green or UI.Grey)
			card.BackgroundColor3 = got and Color3.fromRGB(190, 235, 200) or UI.Pale
		end
	end
	function p.refresh(data) for _, fn in cells do fn(data) end end
end

---------------------------------------------------------------- trading
do
	local p = UI.Panel("trade", "Trade", "toys", UI.Blue)
	local trade = nil

	local lobby = UI.Scroll({ Parent = p.body, Size = UDim2.fromScale(1, 1) }, UI.List(10))
	local alone = UI.Label({ Parent = p.body, Position = UDim2.fromScale(0.1, 0.35), Size = UDim2.new(0.8, 0, 0, 80), MaxSize = 30, TextWrapped = true, TextColor3 = UI.Grey, Text = "Nobody else is here right now. Invite a friend: you both earn +10% factory income!" })
	local names = ""
	local function lobbyRefresh()
		local list, key = {}, ""
		for _, q in Players:GetPlayers() do
			if q ~= Players.LocalPlayer then table.insert(list, q); key ..= q.UserId .. "," end
		end
		alone.Visible = #list == 0
		if key == names then return end
		names = key
		UI.Clear(lobby)
		for i, q in list do
			local row = UI.Card({ Parent = lobby, LayoutOrder = i, Size = UDim2.new(1, -14, 0, 92) })
			UI.Label({ Parent = row, Position = UDim2.fromOffset(18, 22), Size = UDim2.new(1, -230, 0, 46), Text = q.DisplayName, MaxSize = 32, TextXAlignment = LEFT })
			UI.Button({ Parent = row, Text = "Ask to trade", MaxSize = 24, Color = UI.Green, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(190, 78), OnClick = function()
				local res = UI.Ask("TradeRequest", { id = q.UserId })
				if res then UI.Toast(res, UI.Green) end
			end })
		end
	end

	local room = new("Frame", { Parent = p.body, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
	-- a small toy card; set(toy, marked) updates it
	local function tile(parent, order, onClick)
		local b = new("TextButton", { Parent = parent, LayoutOrder = order, Text = "", BackgroundColor3 = UI.Pale }, { UI.Corner(12), UI.Stroke(UI.Grey, 3) })
		local pic = new("Frame", { Parent = b, Size = UDim2.new(1, 0, 1, -26), BackgroundTransparency = 1 })
		local value = UI.Bright({ Parent = b, Position = UDim2.new(0, 2, 1, -28), Size = UDim2.new(1, -4, 0, 26), MaxSize = 20, TextColor3 = Color3.fromRGB(255, 220, 80) })
		local mine = nil
		if onClick then b.Activated:Connect(function() if mine then onClick(mine) end end) end
		return function(toy, marked)
			mine = toy
			showToy(pic, toy)
			value.Text = toy and COIN .. Format(Economy.Value(toy)) or ""
			b.UIStroke.Color = toy and Config.Rarities[toy.rarity].color or UI.Grey
			b.UIStroke.Thickness = marked and 7 or 3
			b.BackgroundColor3 = toy and Config.Rarities[toy.rarity].color:Lerp(UI.White, 0.8) or UI.Pale
		end, b
	end
	local function toggle(toy) if UI.Ask("TradeOffer", { id = toy.id }) then UI.Sound("Click") end end
	local function side(x, onClick)
		local head = UI.Label({ Parent = room, Position = UDim2.new(x, 6, 0, 0), Size = UDim2.new(0.5, -12, 0, 30), MaxSize = 25 })
		local box = new("Frame", { Parent = room, Position = UDim2.new(x, 4, 0, 34), Size = UDim2.new(0.5, -10, 0, 206), BackgroundTransparency = 1 },
			{ new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -8, 0.5, -6), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder }) })
		local slots = {}
		for i = 1, Config.TRADE_SLOTS do slots[i] = tile(box, i, onClick) end
		return head, slots
	end
	local myHead, mySlots = side(0, toggle)
	local theirHead, theirSlots = side(0.5)
	local bag = UI.Scroll({ Parent = room, Position = UDim2.fromOffset(0, 252), Size = UDim2.new(1, -216, 1, -252) }, UI.Grid(98, 92, 10))
	local bagTiles = {}
	local ready = UI.Button({ Parent = room, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 254), Size = UDim2.fromOffset(204, 88), MaxSize = 28, OnClick = function() UI.Ask("TradeReady") end })
	UI.Button({ Parent = room, Text = "Cancel", Color = UI.Red, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 350), Size = UDim2.fromOffset(204, 82), OnClick = function() UI.Ask("TradeCancel") end })

	function p.refresh(data)
		room.Visible, lobby.Visible = trade ~= nil, trade == nil
		alone.Visible = false
		p.title.Text = trade and "Trading with " .. trade.with or "Trade"
		if not trade then return lobbyRefresh() end
		myHead.Text = "You give" .. (trade.ready and "  ✔ Ready" or "")
		theirHead.Text = "You get" .. (trade.theirReady and "  ✔ Ready" or "")
		myHead.TextColor3 = trade.ready and UI.Green or UI.Ink
		theirHead.TextColor3 = trade.theirReady and UI.Green or UI.Ink
		local offered = {}
		for i = 1, Config.TRADE_SLOTS do
			mySlots[i](trade.mine[i])
			theirSlots[i](trade.theirs[i])
			if trade.mine[i] then offered[trade.mine[i].id] = true end
		end
		local free = {}
		for _, toy in data.toys do
			if not toy.locked and not Economy.LineOf(data, toy.id) then table.insert(free, toy) end
		end
		table.sort(free, function(a, b)
			local va, vb = Economy.Value(a), Economy.Value(b)
			if va == vb then return a.id < b.id end
			return va > vb
		end)
		for i = 1, math.max(#free, #bagTiles) do
			if not bagTiles[i] then
				local set, b = tile(bag, i, toggle)
				bagTiles[i] = { set = set, button = b }
			end
			bagTiles[i].button.Visible = free[i] ~= nil
			if free[i] then bagTiles[i].set(free[i], offered[free[i].id]) end
		end
		UI.Set(ready, trade.ready and "Not ready" or "Ready!", trade.ready and UI.Grey or UI.Green)
	end
	-- closing the window ends the trade, so nobody is left waiting
	function p.closed() if trade then task.spawn(UI.Ask, "TradeCancel") end end

	function Panels.Trade(offer, message, good)
		local started = offer and not trade
		trade = offer
		if started then UI.Open("trade") else UI.Refresh() end
		if message then UI.Toast(message, good and UI.Green or UI.Red) end
		if good then UI.Sound("Rare"); UI.Confetti(UI.Blue, 30) end
	end
end

---------------------------------------------------------------- goals
do
	local p = UI.Panel("goals", "Goals", "trophy", UI.Orange)
	local list = UI.Scroll({ Parent = p.body, Size = UDim2.fromScale(1, 1) }, UI.List(10))
	local rows = {}
	local function row(order, onClaim)
		local card = UI.Card({ Parent = list, LayoutOrder = order, Size = UDim2.new(1, -14, 0, 94) })
		local title = UI.Label({ Parent = card, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -230, 0, 34), MaxSize = 27, TextXAlignment = LEFT })
		local bar = UI.Bar({ Parent = card, Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -230, 0, 32), Color = UI.Orange })
		local claim = UI.Button({ Parent = card, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(184, 76), OnClick = function()
			local res = onClaim()
			if res then UI.Sound("Rare"); UI.Toast(("+%s%s!"):format(COIN, Format(res.coins)), UI.Green) end
		end })
		return function(text, value, goal, reward, done)
			title.Text = text
			UI.SetBar(bar, value / goal, ("%s / %s"):format(Format(math.min(value, goal)), Format(goal)))
			UI.Set(claim, done and "Done!" or (value >= goal and "Claim\n" or "") .. COIN .. Format(reward), not done and value >= goal and UI.Green or UI.Grey)
		end
	end
	local header = UI.Label({ Parent = list, LayoutOrder = 0, Size = UDim2.new(1, -14, 0, 34), MaxSize = 28, TextColor3 = UI.Purple, TextXAlignment = LEFT })
	for i = 1, Config.QuestCount do
		local set = row(i, function() return UI.Ask("ClaimQuest", { slot = i }) end)
		table.insert(rows, function(data)
			local entry = data.quests.list[i]
			local q = entry and Config.QuestById[entry.id]
			if q then set(q.text, data.stats[q.stat] - entry.base, q.goal, Economy.QuestReward(data, data.passes.double), entry.claimed) end
		end)
	end
	UI.Label({ Parent = list, LayoutOrder = 10, Size = UDim2.new(1, -14, 0, 34), Text = "Milestones", MaxSize = 28, TextColor3 = UI.Purple, TextXAlignment = LEFT })
	for i, a in Config.Achievements do
		local set = row(10 + i, function() return UI.Ask("ClaimAchievement", { id = a.id }) end)
		table.insert(rows, function(data)
			local tier = (data.ach[a.id] or 0) + 1
			local done = tier > #a.tiers
			tier = math.min(tier, #a.tiers)
			set(a.text:format(Format(a.tiers[tier])), data.stats[a.stat], a.tiers[tier], Economy.AchievementReward(tier), done)
		end)
	end
	function p.refresh(data)
		local left = 86400 - workspace:GetServerTimeNow() % 86400
		header.Text = ("Today's quests  •  new in %dh %dm"):format(left // 3600, left % 3600 // 60)
		for _, fn in rows do fn(data) end
	end
end

function Panels.GoalsReady(data)
	for _, e in data.quests.list do
		local q = Config.QuestById[e.id]
		if q and not e.claimed and data.stats[q.stat] - e.base >= q.goal then return true end
	end
	for _, a in Config.Achievements do
		local need = a.tiers[(data.ach[a.id] or 0) + 1]
		if need and data.stats[a.stat] >= need then return true end
	end
	return false
end

---------------------------------------------------------------- daily gift
local function today() return workspace:GetServerTimeNow() // 86400 end
function Panels.GiftReady(data)
	local _, ready = Economy.GiftStreak(data, today())
	return ready
end
do
	local p = UI.Panel("gift", "Daily Gift", "gift", UI.Red)
	local note = UI.Label({ Parent = p.body, Size = UDim2.new(1, 0, 0, 42), MaxSize = 27, TextColor3 = UI.Purple })
	local grid = new("Frame", { Parent = p.body, Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 1, -148), BackgroundTransparency = 1 },
		{ new("UIGridLayout", { CellSize = UDim2.new(1 / #Config.Gifts, -10, 1, 0), CellPadding = UDim2.fromOffset(11, 0), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local cells = {}
	for i, g in Config.Gifts do
		local c = UI.Card({ Parent = grid, LayoutOrder = i })
		UI.Bright({ Parent = c, Position = UDim2.fromOffset(4, 10), Size = UDim2.new(1, -8, 0, 32), Text = "Day " .. i, MaxSize = 25 })
		UI.Icon(g.coins and "coin" or g.dyes and "color" or g.kit and "glue" or "toys", { Parent = c, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(74, 74) })
		local text = UI.Bright({ Parent = c, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -8), Size = UDim2.new(1, -8, 0, 56), MaxSize = 22, TextWrapped = true })
		cells[i] = { card = c, text = text, gift = g }
	end
	local go = UI.Button({ Parent = p.body, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.fromOffset(380, 84), MaxSize = 34, OnClick = function()
		local res = UI.Ask("ClaimGift")
		if not res then return end
		UI.Sound("Rare")
		if res.toy then Panels.Reveal(res) else UI.Toast(res.coins and ("+%s%s!"):format(COIN, Format(res.coins)) or "You got " .. res.text .. "!", UI.Green) end
	end })
	function p.refresh(data)
		local streak, ready = Economy.GiftStreak(data, today())
		local slot = (streak - 1) % #Config.Gifts + 1
		note.Text = ready and "Come back every day. Day 7 is an Epic toy!" or ("Day %d claimed! Come back tomorrow."):format(slot)
		for i, c in cells do
			local got = i < slot or (i == slot and not ready)
			c.text.Text = got and "✔ Got it" or c.gift.coins and COIN .. Format(Economy.GiftCoins(data, c.gift, data.passes.double)) or c.gift.text
			c.card.BackgroundColor3 = got and Color3.fromRGB(190, 235, 200) or i == slot and Color3.fromRGB(255, 214, 120) or UI.Pale
			c.card.UIStroke.Color = i == slot and ready and UI.Orange or Color3.fromRGB(215, 200, 230)
		end
		UI.Set(go, ready and "Claim!" or "Tomorrow", ready and UI.Green or UI.Grey)
	end
end

---------------------------------------------------------------- toy book
do
	local p = UI.Panel("book", "Toy Book", "book", UI.Purple)
	local note = UI.Label({ Parent = p.body, Size = UDim2.new(1, 0, 0, 40), MaxSize = 26, TextColor3 = UI.Purple })
	local table_ = new("Frame", { Parent = p.body, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 1, -48), BackgroundTransparency = 1 })
	local cols, rows = #Config.Rarities + 1, #Config.KindOrder + 1
	local function cell(c, r, props)
		local f = new("Frame", { Parent = table_, Position = UDim2.fromScale(c / cols, r / rows), Size = UDim2.new(1 / cols, -8, 1 / rows, -8), BackgroundColor3 = UI.Pale }, { UI.Corner(12) })
		for k, v in props or {} do f[k] = v end
		return f
	end
	local cells = {}
	for r, rare in Config.Rarities do
		UI.Bright({ Parent = cell(r, 0, { BackgroundColor3 = rare.color }), Size = UDim2.fromScale(1, 1), Text = rare.name, MaxSize = 20 })
	end
	for k, id in Config.KindOrder do
		UI.Label({ Parent = cell(0, k), Size = UDim2.new(1, -8, 1, 0), Position = UDim2.fromOffset(4, 0), Text = Config.Kinds[id].name, MaxSize = 22 })
		for r, rare in Config.Rarities do
			local f = cell(r, k)
			local l = UI.Bright({ Parent = f, Size = UDim2.new(1, -4, 1, -4), Position = UDim2.fromOffset(2, 2), MaxSize = 21 })
			cells[id .. "_" .. r] = function(have)
				f.BackgroundColor3 = have and rare.color:Lerp(UI.White, 0.35) or UI.Pale
				showToy(f, have and { kind = id, opt = Config.Kinds[id].options[1], color = "bubblegum", addin = "none", rarity = 1, finish = "normal" } or nil)
				l.Text = have and "" or "+" .. COIN .. Format(Config.IndexReward[r])
			end
		end
	end
	function p.refresh(data)
		local n = Economy.IndexCount(data)
		note.Text = ("Found %d of %d  •  Factory bonus +%d%%"):format(n, #Config.Rarities * #Config.KindOrder, n * Config.INDEX_BONUS * 100)
		for key, fn in cells do fn(data.index[key] == true) end
	end
end

---------------------------------------------------------------- settings, codes, passes
do
	local p = UI.Panel("settings", "Settings", "settings", UI.Grey)
	local list = UI.Scroll({ Parent = p.body, Size = UDim2.fromScale(1, 1) }, UI.List(12))
	local toggles = {}
	for i, s in { { "sfx", "Sound effects" }, { "music", "Music" }, { "effects", "Fancy effects (turn off if laggy)" }, { "trades", "Trade requests" } } do
		local card = UI.Card({ Parent = list, LayoutOrder = i, Size = UDim2.new(1, -14, 0, 90) })
		UI.Label({ Parent = card, Position = UDim2.fromOffset(18, 22), Size = UDim2.new(1, -210, 0, 44), Text = s[2], MaxSize = 30, TextXAlignment = LEFT })
		local b = UI.Button({ Parent = card, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(160, 76), OnClick = function() UI.Ask("Setting", { key = s[1] }) end })
		toggles[i] = function(data) UI.Set(b, data.settings[s[1]] and "On" or "Off", data.settings[s[1]] and UI.Green or UI.Grey) end
		card.Visible = s[1] ~= "music" or Config.Sounds.Music ~= ""
	end
	local codes = UI.Card({ Parent = list, LayoutOrder = 5, Size = UDim2.new(1, -14, 0, 94) })
	local box = new("TextBox", { Parent = codes, Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -210, 0, 74), PlaceholderText = "Enter a code...", PlaceholderColor3 = UI.Grey, Text = "", ClearTextOnFocus = false, FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"), TextSize = 28, TextColor3 = UI.Ink, BackgroundColor3 = UI.Pale }, { UI.Corner(14), UI.Pad(10, 4) })
	UI.Button({ Parent = codes, Text = "Redeem", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(170, 76), Color = UI.Pink, OnClick = function()
		local res = UI.Ask("Redeem", { code = box.Text })
		if res then box.Text = ""; UI.Sound("Rare"); UI.Toast(res.text, UI.Green) end
	end })
	local order = 6
	for key, pass in Config.Passes do
		if pass.id ~= 0 then
			order += 1
			local card = UI.Card({ Parent = list, LayoutOrder = order, Size = UDim2.new(1, -14, 0, 94) })
			UI.Icon(pass.icon, { Parent = card, Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(64, 64) })
			UI.Label({ Parent = card, Position = UDim2.fromOffset(92, 10), Size = UDim2.new(1, -290, 0, 38), Text = pass.name, MaxSize = 29, TextXAlignment = LEFT })
			UI.Label({ Parent = card, Position = UDim2.fromOffset(92, 50), Size = UDim2.new(1, -290, 0, 30), Text = pass.desc, MaxSize = 22, TextColor3 = UI.Purple, TextXAlignment = LEFT })
			local price = "Buy"
			local b = UI.Button({ Parent = card, Text = price, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(180, 76), Color = UI.Green, OnClick = function()
				if not Store.data.passes[key] then MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, pass.id) end
			end })
			table.insert(toggles, function(data) UI.Set(b, data.passes[key] and "Owned" or price, data.passes[key] and UI.Grey or UI.Green) end)
			task.spawn(function() -- the live price, never a typed one
				local ok, product = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, pass.id, Enum.InfoType.GamePass)
				if ok and product.PriceInRobux then price = "R$ " .. product.PriceInRobux; UI.Refresh() end
			end)
		end
	end
	function p.refresh(data) for _, fn in toggles do fn(data) end end
end

RunService.RenderStepped:Connect(function(dt)
	if reveal.Visible and rays.Visible then rays.Rotation = (rays.Rotation + dt * 22) % 360 end
end)

return Panels
