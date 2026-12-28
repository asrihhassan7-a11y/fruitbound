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
	for _, name in { "Make", "CanMake", "Buy", "Sell", "SellAll", "Lock", "Fuse", "Load", "LevelLine", "Upgrade", "ClaimQuest", "ClaimAchievement", "ClaimGift", "Setting", "Redeem" } do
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

do -- a v1 "Squish Lab" save keeps everything
	local old = { version = 1, coins = 777, owned = { addins = { glitter = true } }, inv = { glue = 3, activator = 0, dyes = { gold = 2 } },
		toys = { { id = 4, kind = "spinner", opt = "Tri", color = "gold", addin = "stars", name = "Zoom" } }, nextId = 5, stats = { made = 4, plays = 90 } }
	local d = Logic.Reconcile(old)
	check("v1 save migrates", d.coins == 777 and d.toys[1].rarity == 1 and d.toys[1].finish == "normal" and d.owned.addins.glitter and d.inv.glue == 3
		and d.inv.dyes.gold == 2 and d.nextId == 5 and d.stats.made == 4 and d.stats.sold == 0 and #d.lines == 1 and d.index.spinner_1)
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
	local runs, keys = {}, { "line2", "line3", "popit", "line4", "cube", "orb", "line5", "line6", "rebirth1", "rebirth2", "rebirth3" }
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
