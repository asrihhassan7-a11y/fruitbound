-- Every rule that changes player data. Synchronous and all-or-nothing: no yields, no Roblox
-- services, so nothing can happen between a check and the write, and it can be unit tested.
-- Each function returns ok, resultOrMessage.
-- env = { now, rng() -> [0,1), luck, income, play (event multipliers), double, bigbag (passes) }
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))

local Logic = {}

local function copy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in t do c[k] = copy(v) end
	return c
end
Logic.Copy = copy

local function need(cost) return ("You need %s coins"):format(Economy.Format(cost)) end

local function earn(data, amount)
	data.coins += amount
	data.stats.earned += amount
end
Logic.Earn = earn

---------------------------------------------------------------- data shape
function Logic.Default()
	local upgrades = {}
	for _, id in Config.UpgradeOrder do upgrades[id] = 0 end
	return {
		version = Config.VERSION,
		coins = Config.START_COINS,
		owned = { addins = {}, kinds = {}, themes = {} },
		inv = copy(Config.START_INV),
		toys = {},
		nextId = 1,
		equipped = 0,
		lines = { { level = 1, toy = 0 } },
		upgrades = upgrades,
		rebirths = 0,
		index = {},
		quests = { day = 0, list = {} },
		ach = {},
		daily = { day = 0, streak = 0 },
		codes = {},
		orders = {},
		potions = { luck = 1, income = 0, play = 0 },
		boosts = { luck = 0, income = 0, play = 0 },
		theme = "classic",
		pets = {},
		petsOn = {},
		free = { day = 0, secs = 0, got = {} },
		liked = { day = 0, ids = {} },
		settings = { sfx = true, music = true, effects = true, trades = true },
		lastSeen = 0,
		stats = { made = 0, plays = 0, sold = 0, earned = 0, fused = 0, rares = 0, levels = 0, orders = 0, trades = 0, hatched = 0, capsules = 0, likes = 0, big = 0 },
	}
end

-- Fill missing fields and upgrade v1 saves. Never re-grants anything a player already spent.
function Logic.Reconcile(data)
	for k, v in Logic.Default() do
		if data[k] == nil then
			data[k] = v
		elseif type(v) == "table" and type(data[k]) == "table" and k ~= "toys" and k ~= "lines" then
			for k2, v2 in v do
				if data[k][k2] == nil then data[k][k2] = v2 end
			end
		end
	end
	for _, toy in data.toys do
		toy.rarity = toy.rarity or 1
		toy.finish = toy.finish or "normal"
		if not Config.Sizes[toy.size] then toy.size = nil end
		data.index[toy.kind .. "_" .. toy.rarity] = true
	end
	data.version = Config.VERSION
	return data
end

local function discover(data, toy)
	local key = toy.kind .. "_" .. toy.rarity
	if data.index[key] then return 0 end
	data.index[key] = true
	local reward = Config.IndexReward[toy.rarity]
	earn(data, reward)
	return reward
end

local function addToy(data, toy)
	toy.id = data.nextId
	data.nextId += 1
	table.insert(data.toys, toy)
	return discover(data, toy)
end

---------------------------------------------------------------- crafting + shops
function Logic.CanMake(data, args, env)
	local kind = Config.Kinds[args.kind]
	if not kind then return false, "Unknown toy" end
	if not Economy.KindOpen(data, args.kind) then return false, "Unlock " .. kind.name .. " first" end
	if not table.find(kind.options, args.opt) then return false, "Pick a style" end
	local color = Config.ColorById[args.color]
	if not color then return false, "Pick a color" end
	if (data.inv.dyes[args.color] or 0) < 1 then return false, "Buy " .. color.name .. " dye at the Color Shop" end
	local addin = Config.AddInById[args.addin]
	if not addin or not addin.kinds[args.kind] then return false, "That add-in doesn't fit this toy" end
	if addin.price > 0 and not data.owned.addins[args.addin] then return false, "Unlock that add-in first" end
	if args.kind == "slime" then
		if data.inv.glue < 1 then return false, "You need Glue (Glue Shop)" end
		if data.inv.activator < 1 then return false, "You need Activator (Activator Shop)" end
	end
	if #data.toys >= Economy.MaxToys(data, env.bigbag) then return false, "Toy box full! Sell or fuse some toys" end
	if data.coins < kind.cost then return false, need(kind.cost) end
	return true
end

-- `name` must already be filtered, or nil for the default name
function Logic.Make(data, args, env, name)
	local ok, why = Logic.CanMake(data, args, env)
	if not ok then return false, why end
	local kind, color = Config.Kinds[args.kind], Config.ColorById[args.color]
	data.coins -= kind.cost
	data.inv.dyes[args.color] -= 1
	if args.kind == "slime" then
		data.inv.glue -= 1
		data.inv.activator -= 1
	end
	local toy = {
		kind = args.kind, opt = args.opt, color = args.color, addin = args.addin,
		name = name or ("%s %s"):format(color.name, kind.name),
		rarity = Economy.RollRarity(Economy.Luck(data, env.luck), env.rng()),
		finish = Economy.RollFinish(env.rng()),
		size = Economy.RollSize(env.rng()),
	}
	local found = addToy(data, toy)
	data.stats.made += 1
	if toy.rarity >= 3 then data.stats.rares += 1 end
	if toy.size then data.stats.big += 1 end
	return true, { toy = toy, found = found }
end

function Logic.Buy(data, args)
	local list, owned, item
	if args.what == "addin" then
		item, owned = Config.AddInById[args.id], data.owned.addins
	elseif args.what == "kind" then
		local kind = Config.Kinds[args.id]
		item, owned = kind and { price = kind.unlock, rebirths = kind.rebirths }, data.owned.kinds
	elseif args.what == "theme" then
		item, owned = Config.ThemeById[args.id], data.owned.themes
	end
	if owned then
		if not item then return false, "Unknown item" end
		if item.price == 0 or owned[args.id] then return true end
		if data.rebirths < (item.rebirths or 0) then return false, ("Reach Rebirth %d first"):format(item.rebirths) end
		if data.coins < item.price then return false, need(item.price) end
		data.coins -= item.price
		owned[args.id] = true
		return true
	end
	local qty = args.qty == 25 and 25 or args.qty == 5 and 5 or 1
	if args.what == "dye" then item, list = Config.ColorById[args.id], data.inv.dyes
	elseif args.what == "ingredient" then item, list = Config.Ingredients[args.id], data.inv end
	if not item then return false, "Unknown item" end
	local cost = item.price * qty
	if data.coins < cost then return false, need(cost) end
	data.coins -= cost
	list[args.id] = (list[args.id] or 0) + qty
	return true
end

---------------------------------------------------------------- toys
function Logic.Sell(data, args, env)
	local toy, i = Economy.FindToy(data, args.id)
	if not toy then return false, "Toy not found" end
	if toy.locked then return false, "Unlock this toy first" end
	if Economy.LineOf(data, toy.id) then return false, "This toy is running a machine" end
	local value = Economy.SellPrice(data, toy, env.double)
	table.remove(data.toys, i)
	earn(data, value)
	data.stats.sold += 1
	return true, { coins = value, count = 1 }
end

-- sells every toy up to a rarity, skipping locked toys and factory blueprints
function Logic.SellAll(data, args, env)
	local max = args.max
	if max ~= 1 and max ~= 2 and max ~= 3 then return false, "Pick a rarity" end
	local total, count, keep = 0, 0, {}
	for _, toy in data.toys do
		if toy.rarity <= max and not Economy.IsSpecial(toy) and not toy.locked and not Economy.LineOf(data, toy.id) then
			total += Economy.SellPrice(data, toy, env.double)
			count += 1
		else
			table.insert(keep, toy)
		end
	end
	if count == 0 then return false, "Nothing to sell" end
	data.toys = keep
	earn(data, total)
	data.stats.sold += count
	return true, { coins = total, count = count }
end

function Logic.Lock(data, args)
	local toy = Economy.FindToy(data, args.id)
	if not toy then return false, "Toy not found" end
	toy.locked = not toy.locked or nil
	return true
end

-- the two cheapest matching toys are used up; the chosen toy moves up one rarity
function Logic.Fuse(data, args)
	local toy = Economy.FindToy(data, args.id)
	if not toy then return false, "Toy not found" end
	if toy.rarity >= Config.FUSE_MAX then return false, "This toy can't go higher" end
	local fuel = Economy.Fuel(data, toy)
	local want = Config.FUSE_COUNT - 1
	if #fuel < want then
		return false, ("Needs %d more %s %s"):format(want - #fuel, Config.Rarities[toy.rarity].name, Config.Kinds[toy.kind].name)
	end
	table.sort(fuel, function(a, b)
		local va, vb = Economy.Value(a), Economy.Value(b)
		if va == vb then return a.id < b.id end
		return va < vb
	end)
	for i = 1, want do table.remove(data.toys, table.find(data.toys, fuel[i])) end
	toy.rarity += 1
	data.stats.fused += 1
	return true, { toy = toy, found = discover(data, toy) }
end

---------------------------------------------------------------- factory
function Logic.Load(data, args)
	local line = type(args.line) == "number" and data.lines[args.line]
	if not line then return false, "Unlock this line first" end
	if args.id == 0 then line.toy = 0 return true end
	if not Economy.FindToy(data, args.id) then return false, "Toy not found" end
	local current = Economy.LineOf(data, args.id)
	if current then data.lines[current].toy = line.toy end -- already running elsewhere: swap
	line.toy = args.id
	return true
end

function Logic.LoadBest(data)
	local best = table.clone(data.toys)
	if #best == 0 then return false, "Make a toy first" end
	table.sort(best, function(a, b)
		local va, vb = Economy.Value(a), Economy.Value(b)
		if va == vb then return a.id < b.id end
		return va > vb
	end)
	local order = {}
	for i in data.lines do order[i] = i end
	table.sort(order, function(a, b)
		if data.lines[a].level == data.lines[b].level then return a < b end
		return data.lines[a].level > data.lines[b].level
	end)
	for rank, i in order do data.lines[i].toy = best[rank] and best[rank].id or 0 end
	return true
end

function Logic.BuyLine(data)
	local price = Config.LinePrices[#data.lines + 1]
	if not price then return false, "All lines unlocked" end
	if data.coins < price then return false, need(price) end
	data.coins -= price
	table.insert(data.lines, { level = 1, toy = 0 })
	return true
end

function Logic.LevelLine(data, args)
	local line = type(args.line) == "number" and data.lines[args.line]
	if not line then return false, "Unlock this line first" end
	local done = 0
	for _ = 1, args.max == true and Config.LINE_MAX_LEVEL or 1 do
		local cost = Economy.LineCost(line.level)
		if not cost then
			if done == 0 then return false, "Max level!" end
			break
		end
		if data.coins < cost then
			if done == 0 then return false, need(cost) end
			break
		end
		data.coins -= cost
		line.level += 1
		done += 1
	end
	data.stats.levels += done
	return true, done
end

function Logic.Upgrade(data, args)
	if type(args.id) ~= "string" or not Config.Upgrades[args.id] then return false, "Unknown upgrade" end
	local cost = Economy.UpgradeCost(args.id, data.upgrades[args.id])
	if not cost then return false, "Max level!" end
	if data.coins < cost then return false, need(cost) end
	data.coins -= cost
	data.upgrades[args.id] += 1
	return true
end

-- resets coins, lines and upgrades; keeps toys, unlocks, supplies and the index
function Logic.Rebirth(data)
	local cost = Economy.RebirthCost(data.rebirths)
	if data.coins < cost then return false, need(cost) end
	local default = Logic.Default()
	local first = data.lines[1].toy
	data.coins = Config.START_COINS
	data.lines = { { level = 1, toy = first } }
	for id in data.upgrades do
		if id ~= "bag" then data.upgrades[id] = default.upgrades[id] or 0 end
	end
	data.rebirths += 1
	return true, data.rebirths
end

function Logic.Tick(data, seconds, env)
	local amount = Economy.Income(data, env.double) * (env.income or 1) * seconds
	if amount > 0 then earn(data, amount) end
	return amount
end

function Logic.Play(data, toy, combo, env)
	local reward = Economy.PlayReward(data, toy, combo, env.play, env.double)
	earn(data, reward)
	data.stats.plays += 1
	return reward
end

function Logic.Offline(data, env)
	local away = data.lastSeen > 0 and math.clamp(env.now - data.lastSeen, 0, Config.OFFLINE_CAP) or 0
	data.lastSeen = env.now
	if away < 60 then return 0, 0 end
	local amount = math.floor(Economy.Income(data, env.double) * Config.OFFLINE_RATE * away)
	if amount > 0 then earn(data, amount) end
	return amount, away
end

---------------------------------------------------------------- goals
function Logic.RollQuests(data, env)
	local day = env.now // 86400
	if data.quests.day == day then return false end
	local pool, list = {}, {}
	for _, q in Config.Quests do table.insert(pool, q) end
	while #list < Config.QuestCount and #pool > 0 do
		local q = table.remove(pool, math.floor(env.rng() * #pool) + 1)
		local clash = false
		for _, have in list do
			if Config.QuestById[have.id].stat == q.stat then clash = true end
		end
		if not clash then table.insert(list, { id = q.id, base = data.stats[q.stat] }) end
	end
	data.quests = { day = day, list = list }
	return true
end

function Logic.ClaimQuest(data, args, env)
	local entry = type(args.slot) == "number" and data.quests.list[args.slot]
	local quest = entry and Config.QuestById[entry.id]
	if not quest then return false, "Quest not found" end
	if entry.claimed then return false, "Already claimed" end
	if data.stats[quest.stat] - entry.base < quest.goal then return false, "Not finished yet" end
	entry.claimed = true
	local reward = Economy.QuestReward(data, env.double)
	earn(data, reward)
	return true, { coins = reward }
end

function Logic.ClaimAchievement(data, args)
	for _, a in Config.Achievements do
		if a.id == args.id then
			local tier = (data.ach[a.id] or 0) + 1
			if not a.tiers[tier] then return false, "All done!" end
			if data.stats[a.stat] < a.tiers[tier] then return false, "Not finished yet" end
			data.ach[a.id] = tier
			local reward = Economy.AchievementReward(tier)
			earn(data, reward)
			return true, { coins = reward }
		end
	end
	return false, "Unknown goal"
end

function Logic.ClaimGift(data, _, env)
	local day = env.now // 86400
	local streak, ready = Economy.GiftStreak(data, day)
	if not ready then return false, "Come back tomorrow!" end
	local gift = Config.Gifts[(streak - 1) % #Config.Gifts + 1]
	if gift.toy and #data.toys >= Economy.MaxToys(data, env.bigbag) then
		return false, "Make room in your toy box first"
	end
	data.daily = { day = day, streak = streak }
	if gift.coins then
		local coins = Economy.GiftCoins(data, gift, env.double)
		earn(data, coins)
		return true, { coins = coins }
	elseif gift.dyes then
		for _ = 1, gift.dyes do
			local c = Config.Colors[math.floor(env.rng() * #Config.Colors) + 1]
			data.inv.dyes[c.id] = (data.inv.dyes[c.id] or 0) + 1
		end
	elseif gift.kit then
		data.inv.glue += gift.kit
		data.inv.activator += gift.kit
	elseif gift.toy then
		local kinds = {}
		for _, k in Config.KindOrder do
			if Economy.KindOpen(data, k) then table.insert(kinds, k) end
		end
		local kind = kinds[#kinds] -- the best toy they can make
		local toy = { kind = kind, opt = Config.Kinds[kind].options[1], color = "gold", addin = "none",
			name = "Gift " .. Config.Kinds[kind].name, rarity = gift.toy, finish = "normal" }
		return true, { toy = toy, found = addToy(data, toy) }
	end
	return true, { text = gift.text }
end

function Logic.Redeem(data, args, env, codes)
	if type(args.code) ~= "string" or #args.code > 24 then return false, "That code isn't valid" end
	local id = args.code:upper():gsub("%s", "")
	local code = codes[id]
	if not code or (code.expires and env.now > code.expires) then return false, "That code isn't valid" end
	if data.codes[id] then return false, "Already used" end
	data.codes[id] = true
	for what, qty in code do
		if what == "coins" then earn(data, qty)
		elseif what == "glue" or what == "activator" then data.inv[what] += qty
		elseif what == "dyes" then
			for _, c in Config.Colors do data.inv.dyes[c.id] = (data.inv.dyes[c.id] or 0) + qty end
		end
	end
	return true, { coins = code.coins or 0, text = "Code redeemed!" }
end

---------------------------------------------------------------- orders, potions, themes
local function newOrder(data, env)
	local kinds = {}
	for _, k in Config.KindOrder do
		if Economy.KindOpen(data, k) then table.insert(kinds, k) end
	end
	-- only the newest three toys, so orders stay worth doing as the player grows
	local kind = kinds[#kinds - math.floor(env.rng() * math.min(3, #kinds))]
	local roll, rarity = env.rng(), 1
	for i, p in Config.OrderRarity do
		roll -= p
		if roll < 0 then rarity = i break end
	end
	return {
		who = Config.Customers[math.floor(env.rng() * #Config.Customers) + 1],
		kind = kind, rarity = rarity,
		color = env.rng() < 0.4 and Config.Colors[math.floor(env.rng() * 8) + 1].id or nil,
	}
end

-- fills empty slots whose wait is over; returns true when something changed
function Logic.RefreshOrders(data, env)
	local changed = false
	for i = 1, Config.ORDER_COUNT do
		local o = data.orders[i]
		if not o or (o.ready and env.now >= o.ready) then
			data.orders[i] = newOrder(data, env)
			changed = true
		end
	end
	return changed
end

function Logic.FillOrder(data, args, env)
	local order = type(args.slot) == "number" and data.orders[args.slot]
	if not order or order.ready then return false, "Order not found" end
	local toy = Economy.OrderMatch(data, order)
	if not toy then return false, "You don't have a spare toy that matches" end
	local reward = Economy.OrderReward(data, order, env.double)
	table.remove(data.toys, table.find(data.toys, toy))
	earn(data, reward)
	data.stats.orders += 1
	local potion
	if env.rng() < Config.ORDER_POTION then
		potion = Config.PotionOrder[math.floor(env.rng() * #Config.PotionOrder) + 1]
		data.potions[potion] += 1
	end
	data.orders[args.slot] = { ready = env.now + Config.ORDER_WAIT }
	return true, { coins = reward, potion = potion }
end

function Logic.SkipOrder(data, args, env)
	local order = type(args.slot) == "number" and data.orders[args.slot]
	if not order or order.ready then return false, "Order not found" end
	data.orders[args.slot] = { ready = env.now + Config.ORDER_SKIP_WAIT }
	return true
end

function Logic.Drink(data, args, env)
	if type(args.id) ~= "string" or not Config.Potions[args.id] then return false, "Unknown potion" end
	if data.potions[args.id] < 1 then return false, "Fill customer orders to find potions" end
	local ends = math.max(data.boosts[args.id], env.now) + Config.POTION_SECONDS
	if ends > env.now + Config.POTION_MAX then return false, "That's plenty for now!" end
	data.potions[args.id] -= 1
	data.boosts[args.id] = ends
	return true
end

function Logic.Theme(data, args)
	local theme = Config.ThemeById[args.id]
	if not theme then return false, "Unknown theme" end
	if theme.price > 0 and not data.owned.themes[args.id] then return false, "Unlock this theme first" end
	data.theme = args.id
	return true
end

---------------------------------------------------------------- pets
local function hatch(data, egg, env)
	local roll, list = env.rng(), Economy.EggOdds(egg)
	local pet = list[1].pet
	for _, e in list do
		roll -= e.p
		if roll < 0 then pet = e.pet break end
	end
	data.pets[pet.id] = (data.pets[pet.id] or 0) + 1
	data.stats.hatched += 1
	if #data.petsOn < Config.PET_SLOTS and not table.find(data.petsOn, pet.id) then table.insert(data.petsOn, pet.id) end
	return pet.id
end

function Logic.Hatch(data, args, env)
	local egg = type(args.egg) == "string" and Config.Eggs[args.egg]
	if not egg then return false, "Unknown egg" end
	if data.rebirths < (egg.rebirths or 0) then return false, ("Reach Rebirth %d first"):format(egg.rebirths) end
	local count = args.count == 3 and 3 or 1
	if data.coins < egg.price * count then return false, need(egg.price * count) end
	data.coins -= egg.price * count
	local got = {}
	for i = 1, count do got[i] = hatch(data, args.egg, env) end
	return true, { pets = got }
end

function Logic.EquipPet(data, args)
	if not Economy.Pet(args.id) or (data.pets[args.id] or 0) < 1 then return false, "Pet not found" end
	local at = table.find(data.petsOn, args.id)
	if at then
		table.remove(data.petsOn, at)
	else
		if #data.petsOn >= Config.PET_SLOTS then return false, ("Only %d pets can follow you"):format(Config.PET_SLOTS) end
		table.insert(data.petsOn, args.id)
	end
	return true
end

function Logic.BestPets(data)
	local keys = {}
	for key, n in data.pets do
		if n > 0 and Economy.Pet(key) then table.insert(keys, key) end
	end
	table.sort(keys, function(a, b)
		local _, _, x = Economy.Pet(a)
		local _, _, y = Economy.Pet(b)
		if x == y then return a < b end
		return x > y
	end)
	data.petsOn = {}
	for i = 1, math.min(#keys, Config.PET_SLOTS) do data.petsOn[i] = keys[i] end
	return true
end

function Logic.GoldPet(data, args)
	local pet, gold = Economy.Pet(args.id)
	if not pet then return false, "Pet not found" end
	if gold then return false, "Already golden" end
	if (data.pets[pet.id] or 0) < Config.PET_MERGE then return false, ("You need %d of the same pet"):format(Config.PET_MERGE) end
	local key, left = pet.id .. "*", data.pets[pet.id] - Config.PET_MERGE
	data.pets[pet.id] = left > 0 and left or nil
	data.pets[key] = (data.pets[key] or 0) + 1
	local at = table.find(data.petsOn, pet.id)
	if at and left == 0 then
		table.remove(data.petsOn, at)
		if not table.find(data.petsOn, key) then table.insert(data.petsOn, key) end
	end
	return true, { pets = { key } }
end

---------------------------------------------------------------- capsules, play-time gifts, likes
function Logic.Capsule(data, env, gold)
	local coins = Economy.Treat(data, Config.CAPSULE_COINS, Config.CAPSULE_SECONDS, env.double) * (gold and Config.CAPSULE_GOLD_MULT or 1)
	earn(data, coins)
	data.stats.capsules += 1
	local potion
	if env.rng() < Config.CAPSULE_POTION then
		potion = Config.PotionOrder[math.floor(env.rng() * #Config.PotionOrder) + 1]
		data.potions[potion] += 1
	end
	return true, { coins = coins, potion = potion, gold = gold }
end

-- returns true when a gift just became ready or a new day started
function Logic.PlayTime(data, seconds, env)
	local day, changed = env.now // 86400, false
	if data.free.day ~= day then
		data.free = { day = day, secs = 0, got = {} }
		changed = true
	end
	local before = data.free.secs
	data.free.secs += seconds
	for _, g in Config.FreeGifts do
		if before < g.min * 60 and data.free.secs >= g.min * 60 then changed = true end
	end
	return changed
end

function Logic.ClaimFree(data, args, env)
	local gift = type(args.slot) == "number" and Config.FreeGifts[args.slot]
	if not gift then return false, "Unknown gift" end
	local key = tostring(args.slot) -- text keys: a list with gaps doesn't survive saving
	if data.free.day ~= env.now // 86400 or data.free.secs < gift.min * 60 then return false, "Keep playing to open this one" end
	if data.free.got[key] then return false, "Already opened today" end
	data.free.got[key] = true
	if gift.coins then
		local coins = Economy.Treat(data, gift.coins, gift.seconds, env.double)
		earn(data, coins)
		return true, { coins = coins }
	elseif gift.potion then
		data.potions[gift.potion] += 1
		return true, { text = gift.text }
	end
	return true, { pets = { hatch(data, gift.egg, env) } }
end

function Logic.Like(data, owner, ownerId, env)
	if data == owner then return false, "That's your own factory!" end
	local day, key = env.now // 86400, tostring(ownerId)
	if data.liked.day ~= day then data.liked = { day = day, ids = {} } end
	if data.liked.ids[key] then return false, "You already liked this factory today" end
	data.liked.ids[key] = true
	owner.stats.likes += 1
	for _, d in { data, owner } do earn(d, Economy.Treat(d, Config.LIKE_COINS, Config.LIKE_SECONDS)) end
	return true
end

---------------------------------------------------------------- trading
function Logic.CanOffer(data, id)
	local toy = Economy.FindToy(data, id)
	if not toy then return false, "Toy not found" end
	if toy.locked then return false, "Unlock this toy first" end
	if Economy.LineOf(data, toy.id) then return false, "This toy is running a machine" end
	return true
end

-- otherwise one gift from a veteran would skip the whole game for a new player
function Logic.CanReceive(data, toy)
	if Economy.KindOpen(data, toy.kind) then return true end
	return false, ("%s must be unlocked by both players"):format(Config.Kinds[toy.kind].name)
end

-- a, b = { data, offer = { toy ids }, max = toy box size }. Everything is checked for both sides
-- before anything moves, so a trade either happens completely or not at all.
function Logic.Trade(a, b)
	if a.data == b.data then return false, "You can't trade with yourself" end
	if #a.offer + #b.offer == 0 then return false, "Nothing to trade" end
	for _, side in { a, b } do
		local seen = {}
		if #side.offer > Config.TRADE_SLOTS then return false, "Too many toys" end
		for _, id in side.offer do
			local ok, why = Logic.CanOffer(side.data, id)
			if seen[id] or not ok then return false, why or "Toy added twice" end
			seen[id] = true
		end
	end
	if #a.data.toys - #a.offer + #b.offer > a.max or #b.data.toys - #b.offer + #a.offer > b.max then return false, "Someone's toy box is full" end
	for _, way in { { a, b }, { b, a } } do
		for _, id in way[1].offer do
			local ok, why = Logic.CanReceive(way[2].data, Economy.FindToy(way[1].data, id))
			if not ok then return false, why end
		end
	end
	local function take(side)
		local out = {}
		for _, id in side.offer do
			local toy, i = Economy.FindToy(side.data, id)
			table.remove(side.data.toys, i)
			table.insert(out, toy)
		end
		return out
	end
	local fromA, fromB = take(a), take(b)
	for _, move in { { b.data, fromA }, { a.data, fromB } } do
		for _, toy in move[2] do
			local data = move[1]
			toy.id = data.nextId
			data.nextId += 1
			table.insert(data.toys, toy)
			data.index[toy.kind .. "_" .. toy.rarity] = true -- counts as found, but pays no discovery coins
		end
	end
	a.data.stats.trades += 1
	b.data.stats.trades += 1
	return true
end

function Logic.Setting(data, args)
	if type(args.key) ~= "string" or type(data.settings[args.key]) ~= "boolean" then return false, "Unknown setting" end
	data.settings[args.key] = not data.settings[args.key]
	return true
end

return Logic
