-- lune run tools/test_rules   ->  rules, hostile input, migration and pacing
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local process = require("@lune/process")
local Env = require("./env")
Env.fast = true

local passed, failed = 0, 0
local function check(name, ok, extra)
	if ok then passed += 1 else failed += 1; print("FAIL  " .. name .. (extra ~= nil and "  -> " .. tostring(extra) or "")) end
end
local function near(a, b) return math.abs(a - b) < 1e-6 end

---------------------------------------------------------------- rules
local g = Env.new()
local shared, server = Env.install(g.game, ".")
local Config, Economy, Logic = g.require(shared.Config), g.require(shared.Economy), g.require(server.Logic)
local function env(over)
	local e = { now = 1000 * 86400 + 50, rng = function() return 0.99 end, luck = 1, income = 1, play = 1 }
	for k, v in over or {} do e[k] = v end
	return e
end
local slime = { kind = "slime", opt = "Glossy", color = "bubblegum", addin = "none" }

do
	check("format", Economy.Format(999) == "999" and Economy.Format(1500) == "1.5K" and Economy.Format(12345678) == "12.3M", Economy.Format(12345678))
	check("format never rounds up", Economy.Format(999999) == "999K", Economy.Format(999999))
	check("format nan", Economy.Format(0 / 0) == "0")
	local total = 0
	for _, p in Economy.RarityOdds(3) do total += p end
	check("odds sum to 1", near(total, 1))
	check("luck helps", Economy.RarityOdds(3)[7] > 2 * Economy.RarityOdds(1)[7])
	local R, counts = g.env.Random.new(5), {}
	for _ = 1, 200000 do local r = Economy.RollRarity(1, R:NextNumber()); counts[r] = (counts[r] or 0) + 1 end
	check("rolled odds match shown odds", math.abs(counts[1] / 200000 - 0.6) < 0.01 and math.abs(counts[5] / 200000 - 0.009) < 0.002)

	local d = Logic.Default()
	check("first slime affordable", (Logic.Make(d, slime, env())))
	check("made is stored and discovered", #d.toys == 1 and d.stats.made == 1 and next(d.index) ~= nil)
	check("supplies used once", d.inv.glue == 0 and d.inv.dyes.bubblegum == 0)
	local before = d.coins
	check("cannot make without supplies", not Logic.Make(d, slime, env()) and d.coins == before)
	check("locked kind refused", not Logic.Make(d, { kind = "orb", opt = "Plasma", color = "bubblegum", addin = "none" }, env()))
	check("sell refuses factory toy", (function() Logic.Load(d, { line = 1, id = 1 }); return not Logic.Sell(d, { id = 1 }, env()) end)())
	Logic.Load(d, { line = 1, id = 0 })
	Logic.Lock(d, { id = 1 })
	check("sell refuses locked toy", not Logic.Sell(d, { id = 1 }, env()) and not Logic.SellAll(d, { max = 3 }, env()))
	Logic.Lock(d, { id = 1 })
	check("sell pays", (Logic.Sell(d, { id = 1 }, env())) and #d.toys == 0 and d.coins > before)
	check("double sell refused", not Logic.Sell(d, { id = 1 }, env()))
end

do -- hostile arguments never crash or change coins
	local bad = { 0 / 0, -1, 1e308, "x", true, {}, ("a"):rep(5000), 1.5, false }
	for _, name in { "Make", "CanMake", "Buy", "Sell", "SellAll", "Lock", "Fuse", "Load", "LevelLine", "Upgrade", "ClaimQuest", "ClaimAchievement", "ClaimGift", "Setting", "Redeem", "FillOrder", "SkipOrder", "Drink", "Theme", "Hatch", "EquipPet", "GoldPet", "ClaimFree" } do
		for _, v in bad do
			local d = Logic.Default()
			d.daily = { day = 1000, streak = 1 }
			local args = {}
			for _, k in { "id", "kind", "opt", "color", "addin", "what", "qty", "line", "slot", "key", "code", "max" } do args[k] = v end
			local fine, ok = pcall(Logic[name], d, args, env(), {})
			check(name .. " survives " .. tostring(v):sub(1, 12), fine and not ok and d.coins == Config.START_COINS, ok)
			fine = pcall(Logic[name], d, {}, env(), {})
			check(name .. " survives empty args", fine and d.coins == Config.START_COINS)
		end
	end
	local d = Logic.Default()
	d.coins = 1000
	Logic.Buy(d, { what = "ingredient", id = "glue", qty = -100 })
	check("negative quantity buys one", d.coins == 995 and d.inv.glue == 2)
	Logic.Buy(d, { what = "ingredient", id = "dyes", qty = 1 })
	check("cannot buy into dyes table", type(d.inv.dyes) == "table")
end

do -- fusing
	local d = Logic.Default()
	for i = 1, 4 do d.toys[i] = { id = i, kind = "slime", opt = "Glossy", color = i == 4 and "gold" or "lime", addin = "none", name = "t", rarity = 1, finish = "normal" } end
	d.toys[2].locked = true
	d.lines[1].toy = 3
	check("fuse protects locked and working toys", not Logic.Fuse(d, { id = 1 }) and #d.toys == 4)
	d.toys[2].locked = nil
	check("fuse uses two toys", (Logic.Fuse(d, { id = 1 })) and #d.toys == 2 and Economy.FindToy(d, 1).rarity == 2 and Economy.FindToy(d, 3) ~= nil)
	d.toys, d.lines[1].toy = {}, 0
	for i = 1, 3 do d.toys[i] = { id = i, kind = "slime", opt = "Glossy", color = "lime", addin = "none", name = "t", rarity = 1, finish = "normal", size = i == 3 and "giant" or nil } end
	check("fuse and orders never eat a giant", not Logic.Fuse(d, { id = 1 }) and Economy.OrderMatch({ toys = { d.toys[3] }, lines = {} }, { kind = "slime", rarity = 1 }) == nil)
	check("a giant itself can be fused up", (Logic.Fuse(d, { id = 3 })) and d.toys[1].size == "giant" and d.toys[1].rarity == 2)
end

do -- factory, rebirth, offline, gifts, quests, codes
	local d = Logic.Default()
	d.coins = 1e6
	for i = 1, 3 do table.insert(d.toys, { id = i, kind = "squishy", opt = "Bun", color = "lime", addin = "none", name = "t", rarity = i, finish = "normal" }) end
	Logic.BuyLine(d)
	Logic.Load(d, { line = 1, id = 1 })
	Logic.Load(d, { line = 2, id = 2 })
	Logic.Load(d, { line = 1, id = 2 })
	check("moving a toy swaps lines, never duplicates", d.lines[1].toy == 2 and d.lines[2].toy == 1)
	Logic.LoadBest(d)
	check("best toys loaded", d.lines[1].toy == 3 and d.lines[2].toy == 2)
	local coins = d.coins
	local ok, n = Logic.LevelLine(d, { line = 1, max = true })
	check("max level spends what it can", ok and n > 5 and d.coins >= 0 and d.coins < coins)
	local a = Logic.Tick(d, 1, env())
	check("rush doubles income", near(Logic.Tick(d, 1, env({ income = 2 })), a * 2))
	d.lastSeen = 1000
	local got, away = Logic.Offline(d, env({ now = 1000 + 1e7 }))
	check("offline is capped", away == Config.OFFLINE_CAP and got > 0)
	d.lastSeen = 5000
	check("clock going backwards pays nothing", Logic.Offline(d, env({ now = 4000 })) == 0)
	d.coins = 0
	check("rebirth needs coins", not Logic.Rebirth(d) and d.rebirths == 0)
	d.coins, d.upgrades.luck, d.upgrades.bag = Config.REBIRTH_COST, 5, 2
	check("rebirth resets and keeps", (Logic.Rebirth(d)) and d.rebirths == 1 and #d.toys == 3 and #d.lines == 1 and d.upgrades.luck == 0 and d.upgrades.bag == 2)

	check("gift day 1", (Logic.ClaimGift(d, {}, env())) and d.daily.streak == 1)
	check("gift once a day", not Logic.ClaimGift(d, {}, env()))
	Logic.ClaimGift(d, {}, env({ now = 1001 * 86400 }))
	check("streak grows", d.daily.streak == 2)
	Logic.ClaimGift(d, {}, env({ now = 1005 * 86400 }))
	check("missed day restarts", d.daily.streak == 1)
	d.daily = { day = 1005, streak = 6 }
	local gok, gift = Logic.ClaimGift(d, {}, env({ now = 1006 * 86400 }))
	check("day 7 epic toy", gok and gift.toy.rarity == 4)

	local seeded = g.env.Random.new(3)
	Logic.RollQuests(d, env({ rng = function() return seeded:NextNumber() end }))
	check("three different quests", #d.quests.list == 3)
	check("quest not finished", not Logic.ClaimQuest(d, { slot = 1 }, env()))
	local q = Config.QuestById[d.quests.list[1].id]
	d.stats[q.stat] += q.goal
	check("quest pays once", (Logic.ClaimQuest(d, { slot = 1 }, env())) and not Logic.ClaimQuest(d, { slot = 1 }, env()))
	local codes = { HI = { coins = 5, dyes = 1 }, OLD = { coins = 5, expires = 1 } }
	check("code works once", (Logic.Redeem(d, { code = " hi " }, env(), codes)) and not Logic.Redeem(d, { code = "HI" }, env(), codes))
	check("expired code", not Logic.Redeem(d, { code = "OLD" }, env(), codes))
end

do -- orders, potions, themes, rebirth-gated toys
	local R = g.env.Random.new(9)
	local e = env({ rng = function() return R:NextNumber() end })
	local d = Logic.Default()
	check("three orders appear", Logic.RefreshOrders(d, e) and #d.orders == 3 and not Logic.RefreshOrders(d, e))
	local o = d.orders[1]
	check("empty handed order refused", not Logic.FillOrder(d, { slot = 1 }, e))
	local function match(id, extra)
		local t = { id = id, kind = o.kind, opt = "x", color = o.color or "lime", addin = "none", name = "t", rarity = o.rarity, finish = "normal" }
		for k, v in extra or {} do t[k] = v end
		return t
	end
	d.toys = { match(1, { finish = "golden" }) }
	check("order never takes a golden toy", Economy.OrderMatch(d, o) == nil)
	d.toys = { match(1, { rarity = o.rarity + 1 }), match(2), match(3, { locked = true }) }
	d.lines[1].toy = 2
	check("order takes a free toy, not locked or working", Economy.OrderMatch(d, o).id == 1)
	d.lines[1].toy = 0
	check("order takes the cheapest toy", Economy.OrderMatch(d, o).id == 2)
	local coins = d.coins
	check("order pays more than selling", (Logic.FillOrder(d, { slot = 1 }, e)) and d.coins - coins > 25 and #d.toys == 2 and d.stats.orders == 1)
	check("filled order can't be filled again", not Logic.FillOrder(d, { slot = 1 }, e) and #d.toys == 2)
	check("no new order before the wait", not Logic.RefreshOrders(d, e))
	e.now += Config.ORDER_WAIT
	check("new order after the wait", Logic.RefreshOrders(d, e) and d.orders[1].kind ~= nil)

	d.potions.income = 9
	check("potion starts", (Logic.Drink(d, { id = "income" }, e)) and Economy.Boosts(d, nil, e.now).income == 2 and d.potions.income == 8)
	for _ = 1, 9 do Logic.Drink(d, { id = "income" }, e) end
	check("potions stack to an hour, extras kept", d.boosts.income == e.now + 3600 and d.potions.income == 3, d.potions.income)
	check("potion runs out", Economy.Boosts(d, nil, e.now + 3601).income == 1)
	check("friend bonus is capped", near(Economy.Boosts(d, nil, e.now + 3601, 40).income, 1.5))

	d.coins = 1e12
	check("rebirth toy locked even when rich", not Logic.Buy(d, { what = "kind", id = "worm" }) and d.coins == 1e12)
	check("rebirth theme locked even when rich", not Logic.Buy(d, { what = "theme", id = "lava" }) and not Logic.Theme(d, { id = "lava" }))
	d.rebirths = 1
	check("unlocks after rebirth", (Logic.Buy(d, { what = "kind", id = "worm" })) and (Logic.Buy(d, { what = "theme", id = "lava" })) and (Logic.Theme(d, { id = "lava" })) and d.theme == "lava")
end

do -- phone version keeps the body and eyes and stays small
	local T = g.require(shared.ToyBuilder)
	local worst, eyes = 0, true
	for _, k in Config.KindOrder do
		for _, opt in Config.Kinds[k].options do
			local m = T.Lite(T.Build({ kind = k, opt = opt, color = "lime", addin = Config.AddInById.rainbow.kinds[k] and "rainbow" or "none", rarity = 1, finish = "normal" }, true), 8)
			local n = 0
			for _, d in m:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
			worst = math.max(worst, n)
			if m.PrimaryPart == nil or (k == "squishy" and not m:FindFirstChild("Eye")) then eyes = false end
		end
	end
	check("light toys are small and whole", worst <= 11 and eyes, worst)
end

do -- pets
	local d, e = Logic.Default(), env()
	d.coins = 2999
	check("egg needs coins", not Logic.Hatch(d, { egg = "cozy" }, e) and d.coins == 2999)
	d.coins = 9000
	local ok, res = Logic.Hatch(d, { egg = "cozy", count = 3 }, e)
	check("hatch three", ok and #res.pets == 3 and d.coins == 0 and d.stats.hatched == 3 and d.pets.chick == 3)
	check("odd counts mean one", (function() d.coins = 3000 return (Logic.Hatch(d, { egg = "cozy", count = -5 }, env({ rng = function() return 0 end }))) and d.coins == 0 end)() and d.pets.kitty == 1)
	d.coins = 1e12
	check("rebirth egg locked even when rich", not Logic.Hatch(d, { egg = "cosmic" }, e) and d.coins == 1e12)
	check("first pets follow by themselves", #d.petsOn == 2 and near(Economy.PetBonus(d), 0.18), Economy.PetBonus(d))
	check("pets boost factory and taps, not luck", near(Economy.Boosts(d, nil, e.now).income, 1.18) and near(Economy.Boosts(d, nil, e.now).play, 1.18) and Economy.Boosts(d, nil, e.now).luck == 1)
	check("golden from three", (Logic.GoldPet(d, { id = "chick" })) and d.pets.chick == nil and d.pets["chick*"] == 1 and table.find(d.petsOn, "chick*") ~= nil and table.find(d.petsOn, "chick") == nil)
	check("golden is twice as good", near(Economy.PetBonus(d), 0.33))
	check("no golden from golden or from two", not Logic.GoldPet(d, { id = "chick*" }) and not Logic.GoldPet(d, { id = "kitty" }))
	check("can't equip a pet you don't own", not Logic.EquipPet(d, { id = "unicorn" }) and not Logic.EquipPet(d, { id = "kitty*" }))
	d.pets = { kitty = 1, puppy = 1, bunny = 1, frog = 9, tiger = 1 }
	Logic.BestPets(d)
	check("equip best", table.concat(d.petsOn, ",") == "tiger,frog,bunny", table.concat(d.petsOn, ","))
	check("only three follow", not Logic.EquipPet(d, { id = "kitty" }) and (Logic.EquipPet(d, { id = "frog" })) and (Logic.EquipPet(d, { id = "kitty" })) and #d.petsOn == 3)
	for id in Config.Eggs do
		local total = 0
		for _, x in Economy.EggOdds(id) do total += x.p end
		check("egg odds add up: " .. id, near(total, 1))
	end
	d.coins = 1e12
	Logic.Rebirth(d)
	check("pets survive rebirth", d.pets.tiger == 1 and #d.petsOn == 3)
end

do -- capsules, play-time gifts, likes
	local d, e = Logic.Default(), env()
	local coins = d.coins
	check("capsule pays", (Logic.Capsule(d, e)) and d.coins - coins == Config.CAPSULE_COINS and d.stats.capsules == 1)
	coins = d.coins
	Logic.Capsule(d, e, true)
	check("golden capsule pays 8x", d.coins - coins == Config.CAPSULE_COINS * Config.CAPSULE_GOLD_MULT)
	Logic.PlayTime(d, 0, e)
	check("play gift too early", not Logic.ClaimFree(d, { slot = 1 }, e))
	check("play gift becomes ready once", Logic.PlayTime(d, 180, e) and not Logic.PlayTime(d, 1, e))
	check("play gift opens once", (Logic.ClaimFree(d, { slot = 1 }, e)) and not Logic.ClaimFree(d, { slot = 1 }, e))
	Logic.PlayTime(d, 3600, e)
	local _, res = Logic.ClaimFree(d, { slot = 5 }, e)
	check("hour gift is a pet", res.pets ~= nil and d.pets[res.pets[1]] == 1)
	local tomorrow = env({ now = e.now + 86400 })
	check("yesterday's time doesn't count today", not Logic.ClaimFree(d, { slot = 2 }, tomorrow) and Logic.PlayTime(d, 1, tomorrow) and d.free.secs == 1)
	local o = Logic.Default()
	check("like once a day", (Logic.Like(d, o, 5, e)) and not Logic.Like(d, o, 5, e) and o.stats.likes == 1 and (Logic.Like(d, o, 5, tomorrow)))
	check("no liking yourself", not Logic.Like(d, d, 6, e))
end

do -- trading
	local function side(n, base)
		local d = Logic.Default()
		for i = 1, n do d.toys[i] = { id = i, kind = "cube", opt = "Dice", color = "sky", addin = "none", name = base .. i, rarity = i % 7 + 1, finish = "normal" } end
		d.nextId = n + 1
		return d
	end
	local a, b = side(4, "a"), side(3, "b")
	check("newcomer can't receive a locked toy type", not Logic.Trade({ data = a, offer = { 1 }, max = 30 }, { data = b, offer = {}, max = 30 }) and #a.toys == 4 and #b.toys == 3)
	a.owned.kinds.cube, b.owned.kinds.cube = true, true
	local function trade(x, y, mx, my) return Logic.Trade({ data = a, offer = x, max = mx or 30 }, { data = b, offer = y, max = my or 30 }) end
	local function total() return #a.toys + #b.toys end
	check("empty trade refused", not trade({}, {}))
	check("self trade refused", not Logic.Trade({ data = a, offer = { 1 }, max = 30 }, { data = a, offer = { 2 }, max = 30 }))
	check("same toy twice refused", not trade({ 1, 1 }, {}) and total() == 7)
	check("toy they don't own refused", not trade({ 99 }, { 1 }) and total() == 7)
	check("odd ids refused", not trade({ 0 / 0 }, { "x" }) and total() == 7)
	a.toys[1].locked = true
	check("locked toy refused", not trade({ 1 }, { 1 }) and total() == 7)
	a.toys[1].locked = nil
	a.lines[1].toy = 2
	check("working toy refused", not trade({ 2 }, { 1 }) and total() == 7)
	check("full toy box refused, nothing moves", not trade({}, { 1, 2 }, 5) and #a.toys == 4 and #b.toys == 3)
	local coins = a.coins + b.coins
	check("trade swaps", (trade({ 1, 3 }, { 2 })) and #a.toys == 3 and #b.toys == 4 and total() == 7)
	local seen, clash = {}, false
	for _, t in b.toys do if seen[t.id] then clash = true end; seen[t.id] = true end
	check("ids stay unique", not clash and b.nextId == 6)
	check("trading can't farm discovery coins", a.coins + b.coins == coins)
end

do -- a v1 "Squish Lab" save keeps everything
	local old = { version = 1, coins = 777, owned = { addins = { glitter = true } }, inv = { glue = 3, activator = 0, dyes = { gold = 2 } },
		toys = { { id = 4, kind = "spinner", opt = "Tri", color = "gold", addin = "stars", name = "Zoom" } }, nextId = 5, stats = { made = 4, plays = 90 } }
	local d = Logic.Reconcile(old)
	check("v1 save migrates", d.coins == 777 and d.toys[1].rarity == 1 and d.toys[1].finish == "normal" and d.owned.addins.glitter and d.inv.glue == 3
		and d.inv.dyes.gold == 2 and d.nextId == 5 and d.stats.made == 4 and d.stats.sold == 0 and #d.lines == 1 and d.index.spinner_1 and d.theme == "classic" and d.settings.trades and d.stats.orders == 0)
	check("migration grants no coins", Logic.Reconcile(d).coins == 777)
end

---------------------------------------------------------------- every toy builds
do
	local Toy = g.require(shared.ToyBuilder)
	local n, most = 0, 0
	for _, kind in Config.KindOrder do
		for _, opt in Config.Kinds[kind].options do
			for _, a in Config.AddIns do
				for finish in Config.Finishes do
					if a.kinds[kind] then
						local m = Toy.Build({ kind = kind, opt = opt, color = "sky", addin = a.id, rarity = 7, finish = finish })
						assert(m.PrimaryPart and m.PrimaryPart.Name == "Root")
						n += 1
						most = math.max(most, #m:GetDescendants())
					end
				end
			end
		end
	end
	check("all toy combinations build", n > 200)
	print(("toys: %d combinations, largest has %d instances"):format(n, most))
end

do -- sizes
	local Toy = g.require(shared.ToyBuilder)
	check("size rolls", Economy.RollSize(0.001) == "giant" and Economy.RollSize(0.01) == "big" and Economy.RollSize(0.5) == nil)
	local t = { id = 1, kind = "popit", opt = "Square", color = "lime", addin = "none", name = "t", rarity = 1, finish = "normal" }
	local plain = Economy.Value(t)
	t.size = "giant"
	check("giant is worth 5x", math.abs(Economy.Value(t) - plain * 5) <= 5 and Economy.FullName(t) == "Giant Common")
	local d = Logic.Default()
	d.toys = { t, { id = 2, kind = "slime", opt = "Glossy", color = "lime", addin = "none", name = "t", rarity = 1, finish = "normal" } }
	Logic.SellAll(d, { max = 3 }, env())
	check("sell all keeps giants", #d.toys == 1 and d.toys[1] == t)
	t.size = "enormous"
	Logic.Reconcile(d)
	check("unknown size removed", t.size == nil)
	for _, kind in Config.KindOrder do
		local toy = { kind = kind, opt = Config.Kinds[kind].options[1], color = "sky", addin = "none", rarity = 1, finish = "normal" }
		local m = Toy.Build(toy)
		local before = m.PrimaryPart.Size.X
		toy.size = "giant"
		check("giant " .. kind .. " grows, capped on belts", Toy.Grow(m, toy, 1.6) == 1.6 and math.abs(m.PrimaryPart.Size.X - before * 1.6) < 0.01)
	end
end

---------------------------------------------------------------- pacing: a simple active player
local function simulate(seed)
	local R = g.env.Random.new(seed)
	local d, e = Logic.Default(), env({ rng = function() return R:NextNumber() end })
	local t, marks, nextMake = 0, {}, 0
	local function mark(k) if not marks[k] then marks[k] = t end end
	local held
	while t < 6 * 3600 and d.rebirths < 3 do
		t += 1
		e.now += 1
		Logic.Tick(d, 1, e)
		local best
		for _, toy in d.toys do if not best or Economy.Value(toy) > Economy.Value(best) then best = toy end end
		held = best
		if held and t % 2 == 0 then Logic.Play(d, held, 5, e) end -- one tap every two seconds
		if e.now % 10 == 0 then -- fills every order it can and drinks every potion
			Logic.RefreshOrders(d, e)
			for i = 1, 3 do if Logic.FillOrder(d, { slot = i }, e) then mark("order") end end
			for _, id in Config.PotionOrder do Logic.Drink(d, { id = id }, e) end
			local b = Economy.Boosts(d, nil, e.now)
			e.luck, e.income, e.play = b.luck, b.income, b.play
		end
		if e.now % 20 == 0 then Logic.Capsule(d, e) end
		Logic.PlayTime(d, 1, e)
		if t % 30 == 0 then
			for i = 1, #Config.FreeGifts do Logic.ClaimFree(d, { slot = i }, e) end
			for i = #Config.EggOrder, 1, -1 do -- spends up to a fifth of its money on eggs
				local egg = Config.EggOrder[i]
				if d.coins > Config.Eggs[egg].price * 5 and Logic.Hatch(d, { egg = egg }, e) then mark(egg) break end
			end
			for _, pet in Config.Pets do Logic.GoldPet(d, { id = pet.id }) end
			Logic.BestPets(d)
		end
		if t >= nextMake then
			nextMake = t + 20
			if #d.toys >= Economy.MaxToys(d) - 1 then Logic.SellAll(d, { max = 3 }, e) end
			for i = #Config.KindOrder, 1, -1 do
				local id = Config.KindOrder[i]
				local k = Config.Kinds[id]
				if k.unlock > 0 and not d.owned.kinds[id] and d.coins > k.unlock + k.cost then Logic.Buy(d, { what = "kind", id = id }); mark(id) end
				if (k.unlock == 0 or d.owned.kinds[id]) and d.coins > k.cost * 1.5 + 20 then
					if id == "slime" then Logic.Buy(d, { what = "ingredient", id = "glue" }); Logic.Buy(d, { what = "ingredient", id = "activator" }) end
					Logic.Buy(d, { what = "dye", id = "lime" })
					if Logic.Make(d, { kind = id, opt = k.options[1], color = "lime", addin = "none" }, e) then break end
				end
			end
			if d.stats.made == 0 then Logic.Make(d, slime, e) end
			Logic.LoadBest(d)
		end
		if t % 5 == 0 then
			if Logic.Rebirth(d) then mark("rebirth" .. d.rebirths) end
			if Logic.BuyLine(d) then mark("line" .. #d.lines) end
			for i in d.lines do Logic.LevelLine(d, { line = i }) end
			for _, u in Config.UpgradeOrder do
				local c = Economy.UpgradeCost(u, d.upgrades[u])
				if c and d.coins > c * 4 then Logic.Upgrade(d, { id = u }) end
			end
		end
	end
	return marks
end

do -- median of several lucky and unlucky runs
	local runs, keys = {}, { "line2", "line3", "popit", "line4", "cube", "orb", "line5", "line6", "rebirth1", "rebirth2", "rebirth3", "cozy", "jungle", "cosmic" }
	for seed = 1, 15 do runs[seed] = simulate(seed * 977) end
	local mid, s = {}, {}
	for _, k in keys do
		local v = {}
		for _, r in runs do table.insert(v, r[k] or math.huge) end
		table.sort(v)
		mid[k] = v[8] / 60
		table.insert(s, ("%s %.0fm (%.0f-%.0f)"):format(k, mid[k], v[1] / 60, v[15] / 60))
	end
	print("pacing, near-perfect player: " .. table.concat(s, ", "))
	check("second line within 10 minutes", mid.line2 < 10, mid.line2)
	check("first rebirth takes 20 to 90 minutes", mid.rebirth1 > 20 and mid.rebirth1 < 90, mid.rebirth1)
	check("later rebirths take longer but stay reachable", mid.rebirth2 - mid.rebirth1 > 8 and mid.rebirth3 < 360, mid.rebirth3)
end

print(("%d passed, %d failed"):format(passed, failed))
process.exit(failed == 0 and 0 or 1)
