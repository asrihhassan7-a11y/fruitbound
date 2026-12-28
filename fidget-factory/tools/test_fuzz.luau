-- lune run tools/test_fuzz [seed]   ->  two robots press everything at random; the save must stay healthy
local process = require("@lune/process")
local serde = require("@lune/serde")
local Env = require("./env")
Env.fast = true
local g = Env.new()
local shared, server = Env.install(g.game, ".")
local Config, Economy, Logic = g.require(shared.Config), g.require(shared.Economy), g.require(server.Logic)
local seed = tonumber(process.args[1]) or 1
local R = g.env.Random.new(seed)
local function int(a, b) return math.floor(a + R:NextNumber() * (b - a + 1)) end
local function pick(list) return list[int(1, #list)] end
local function ids(list) local out = {} for _, x in list do table.insert(out, x.id) end return out end

local colors, addins, themes = ids(Config.Colors), ids(Config.AddIns), ids(Config.Themes)
local ingredients, eggs, pets = {}, Config.EggOrder, ids(Config.Pets)
for id in Config.Ingredients do table.insert(ingredients, id) end
local STEPS = 40000
local now = 2000 * 86400
local e = { now = now, rng = function() return R:NextNumber() end, luck = 1, income = 1, play = 1 }

local function plain(v, path) -- only what a data store can hold
	local t = type(v)
	if t == "number" then return v == v and math.abs(v) ~= math.huge or false, path end
	if t == "string" or t == "boolean" then return true end
	if t ~= "table" then return false, path end
	local n, text = 0, false
	for k, x in v do
		if type(k) == "string" then text = true else n += 1 end
		local ok, where = plain(x, path .. "." .. tostring(k))
		if not ok then return false, where end
	end
	if n > 0 and (text or n ~= #v) then return false, path .. " (gaps or mixed keys)" end
	return true
end

local function broken(d)
	local ok, where = plain(d, "data")
	if not ok then return "can't be saved: " .. where end
	if d.coins < 0 then return "negative coins" end
	local seen, used = {}, {}
	for _, t in d.toys do
		if seen[t.id] then return "two toys share an id" end
		if t.id >= d.nextId then return "toy id from the future" end
		if not Config.Rarities[t.rarity] or not Config.Kinds[t.kind] then return "impossible toy" end
		seen[t.id] = true
	end
	if #d.toys > Economy.MaxToys(d) then return "toy box over the limit" end
	if #d.lines < 1 or #d.lines > Config.LINE_COUNT then return "line count" end
	for _, l in d.lines do
		if l.toy ~= 0 then
			if not seen[l.toy] then return "machine runs a toy that is gone" end
			if used[l.toy] then return "one toy in two machines" end
			used[l.toy] = true
		end
		if l.level < 1 or l.level > Config.LINE_MAX_LEVEL then return "line level" end
	end
	local on = {}
	if #d.petsOn > Config.PET_SLOTS then return "too many pets out" end
	for _, key in d.petsOn do
		if (d.pets[key] or 0) < 1 or on[key] then return "pet out that isn't owned" end
		on[key] = true
	end
	for _, n in d.pets do if n < 1 then return "zero pets stored" end end
	for _, n in { d.inv.glue, d.inv.activator, d.potions.luck, d.potions.income, d.potions.play } do if n < 0 then return "negative supplies" end end
	for _, n in d.inv.dyes do if n < 0 then return "negative dye" end end
	for id, n in d.upgrades do if n > Config.Upgrades[id].max then return "upgrade over max" end end
	return nil
end

local function toyId(d) return #d.toys > 0 and R:NextNumber() < 0.95 and pick(d.toys).id or int(-1, 50) end
local actions = {
	Make = function() local k = pick(Config.KindOrder) return { kind = k, opt = pick(Config.Kinds[k].options), color = pick(colors), addin = pick(addins) } end,
	Buy = function() local w = pick({ "addin", "kind", "theme", "dye", "dye", "ingredient", "ingredient" })
		return { what = w, id = pick(w == "addin" and addins or w == "kind" and Config.KindOrder or w == "theme" and themes or w == "dye" and colors or ingredients), qty = pick({ 1, 5, 25 }) } end,
	Sell = function(d) return { id = toyId(d) } end,
	SellAll = function() return { max = int(1, 3) } end,
	Lock = function(d) return { id = toyId(d) } end,
	Fuse = function(d) return { id = toyId(d) } end,
	Load = function(d) return { line = int(0, 7), id = R:NextNumber() < 0.2 and 0 or toyId(d) } end,
	LoadBest = function() return {} end, BuyLine = function() return {} end,
	LevelLine = function() return { line = int(0, 7), max = R:NextNumber() < 0.5 } end,
	Upgrade = function() return { id = pick(Config.UpgradeOrder) } end,
	ClaimQuest = function() return { slot = int(0, 4) } end,
	ClaimAchievement = function() return { id = pick(ids(Config.Achievements)) } end,
	ClaimGift = function() return {} end,
	FillOrder = function() return { slot = int(0, 4) } end, SkipOrder = function() return { slot = int(0, 4) } end,
	Drink = function() return { id = pick(Config.PotionOrder) } end,
	Theme = function() return { id = pick(themes) } end,
	Hatch = function() return { egg = pick(eggs), count = pick({ 1, 3 }) } end,
	EquipPet = function() return { id = pick(pets) .. pick({ "", "*" }) } end, BestPets = function() return {} end,
	GoldPet = function() return { id = pick(pets) } end,
	ClaimFree = function() return { slot = int(0, 6) } end,
	Rebirth = function() return {} end,
}
local names = {}
for n in actions do table.insert(names, n) end
table.sort(names)

local function run()
	local players = { Logic.Default(), Logic.Default() }
	local worked, trades = {}, 0
	for step = 1, STEPS do
		local d = pick(players)
		e.now += int(0, 40)
		if R:NextNumber() < 0.0005 then e.now += 86400 end
		if R:NextNumber() < 0.002 then d.coins += 10 ^ int(3, 12) end -- so the late game gets tested too
		Logic.RollQuests(d, e)
		Logic.RefreshOrders(d, e)
		Logic.PlayTime(d, int(0, 60), e)
		Logic.Tick(d, 1, e)
		if #d.toys > 0 then Logic.Play(d, pick(d.toys), int(0, 25), e) end
		if R:NextNumber() < 0.03 then Logic.Capsule(d, e, R:NextNumber() < 0.1) end
		local name = R:NextNumber() < 0.3 and "Make" or pick(names)
		if name == "Make" then for _, id in { "glue", "activator" } do d.inv[id] += 1 end end
		if name == "SellAll" and R:NextNumber() < 0.9 then name = "Fuse" end
		local before = R:NextNumber() < 0.15 and serde.encode("json", d) or nil
		local ok, why
		if R:NextNumber() < 0.05 then
			name = "Trade"
			before = nil
			local offers, count = { {}, {} }, 0
			for i, p in players do
				count += #p.toys
				for _ = 1, int(0, 3) do if #p.toys > 0 then table.insert(offers[i], pick(p.toys).id) end end
			end
			ok = Logic.Trade({ data = players[1], offer = offers[1], max = Economy.MaxToys(players[1]) }, { data = players[2], offer = offers[2], max = Economy.MaxToys(players[2]) })
			if ok then trades += 1 end
			if #players[1].toys + #players[2].toys ~= count then return "trade made or lost a toy", step end
		else
			ok, why = Logic[name](d, actions[name](d), e)
		end
		if ok then worked[name] = (worked[name] or 0) + 1 end
		if before and not ok and serde.encode("json", d) ~= before then
			-- table order can differ after decoding, so compare field by field
			local a, b = serde.decode("json", before), serde.decode("json", serde.encode("json", d))
			local function same(x, y)
				if type(x) ~= "table" or type(y) ~= "table" then return x == y end
				for k, v in x do if not same(v, y[k]) then return false end end
				for k in y do if x[k] == nil then return false end end
				return true
			end
			if not same(a, b) then return "refused action changed the save: " .. name .. " (" .. tostring(why) .. ")", step end
		end
		for _, p in players do
			local bad = broken(p)
			if bad then return bad .. " after " .. name, step end
		end
		if step % 4000 == 0 then -- leave and rejoin
			for i, p in players do
				players[i] = Logic.Reconcile(serde.decode("json", serde.encode("json", p)))
				Logic.Offline(players[i], e)
			end
		end
	end
	local never = {}
	for _, n in names do if not worked[n] then table.insert(never, n) end end
	return nil, trades, never, players
end

local bad, info, never, players = run()
if bad then
	print(("FAIL  seed %d, step %d: %s"):format(seed, info, bad))
	process.exit(1)
end
print(("seed %d: %d actions fine, %d trades, rebirths %d and %d%s"):format(seed, STEPS, info, players[1].rebirths, players[2].rebirths, #never > 0 and ", never worked: " .. table.concat(never, " ") or ""))
