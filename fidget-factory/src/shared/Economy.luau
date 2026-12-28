-- Pure formulas shared by the server (to decide) and the client (to display).
local Config = require(script.Parent:WaitForChild("Config"))
local Economy = {}

local SUFFIX = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc" }

function Economy.Format(n)
	n = tonumber(n) or 0
	if n ~= n or n < 0 then return "0" end
	if n < 1000 then return tostring(math.floor(n)) end
	local i = 1
	while n >= 1000 and i < #SUFFIX do n /= 1000; i += 1 end
	if n >= 1000 then return string.format("%.2e", n) .. SUFFIX[i] end
	local places = n < 10 and 100 or n < 100 and 10 or 1
	return tostring(math.floor(n * places + 1e-6) / places) .. SUFFIX[i] -- floors, so it never overstates
end

function Economy.FormatRate(n)
	if n > 0 and n < 100 then return string.format("%.1f", n) end
	return Economy.Format(n)
end

function Economy.Value(toy)
	local color, addin = Config.ColorById[toy.color], Config.AddInById[toy.addin]
	local v = Config.Kinds[toy.kind].sell
		* (color and color.mult or 1) * (addin and addin.mult or 1)
		* (Config.Rarities[toy.rarity] or Config.Rarities[1]).mult
		* (Config.Finishes[toy.finish] or Config.Finishes.normal).mult
		* (Config.Sizes[toy.size] and Config.Sizes[toy.size].mult or 1)
	return math.floor(v)
end

function Economy.RarityOdds(luck)
	local total, odds = 0, {}
	for i, r in Config.Rarities do
		odds[i] = r.weight * (i >= 3 and luck or 1)
		total += odds[i]
	end
	for i in odds do odds[i] /= total end
	return odds
end

function Economy.RollRarity(luck, roll)
	for i, p in Economy.RarityOdds(luck) do
		roll -= p
		if roll < 0 then return i end
	end
	return 1
end

function Economy.RollFinish(roll)
	if roll < Config.Finishes.galaxy.chance then return "galaxy" end
	if roll < Config.Finishes.galaxy.chance + Config.Finishes.golden.chance then return "golden" end
	return "normal"
end

-- nil means the normal size
function Economy.RollSize(roll)
	if roll < Config.Sizes.giant.chance then return "giant" end
	if roll < Config.Sizes.giant.chance + Config.Sizes.big.chance then return "big" end
	return nil
end

-- anything a player would hate to sell or fuse by accident
function Economy.IsSpecial(toy) return toy.finish ~= "normal" or toy.size ~= nil end

function Economy.Percent(p)
	p *= 100
	if p >= 10 then return string.format("%.0f%%", p) elseif p >= 1 then return string.format("%.1f%%", p) end
	return string.format("%.3g%%", p)
end

function Economy.RebirthMult(data) return 1 + data.rebirths end

function Economy.Luck(data, eventLuck)
	return (1 + 0.08 * data.upgrades.luck + 0.1 * data.rebirths) * (eventLuck or 1)
end

function Economy.IndexCount(data)
	local n = 0
	for _ in data.index do n += 1 end
	return n
end

function Economy.SellPrice(data, toy, double)
	return math.floor(Economy.Value(toy) * Economy.RebirthMult(data) * (1 + 0.05 * data.upgrades.sales) * (double and 2 or 1))
end

function Economy.PlayReward(data, toy, combo, eventPlay, double)
	return math.max(1, math.floor(Economy.Value(toy) * Config.PLAY_VALUE * Economy.RebirthMult(data)
		* (1 + 0.2 * data.upgrades.play) * (1 + 0.02 * combo) * (eventPlay or 1) * (double and 2 or 1)))
end

function Economy.LineMult(level) return Config.LINE_GAIN ^ (level - 1) end

function Economy.LineCost(level)
	if level >= Config.LINE_MAX_LEVEL then return nil end
	return math.floor(Config.LINE_COST * Config.LINE_COST_GROWTH ^ (level - 1))
end

function Economy.FactoryMult(data, double)
	return Economy.RebirthMult(data) * (1 + 0.1 * data.upgrades.factory)
		* (1 + Config.INDEX_BONUS * Economy.IndexCount(data)) * (double and 2 or 1)
end

function Economy.LineRate(data, line, toy, double)
	if not toy then return 0 end
	return Economy.Value(toy) * Config.LINE_VALUE * Economy.LineMult(line.level) * Economy.FactoryMult(data, double)
end

function Economy.FindToy(data, id)
	if type(id) ~= "number" then return nil end
	for i, t in data.toys do
		if t.id == id then return t, i end
	end
	return nil
end

function Economy.LineOf(data, id)
	for i, l in data.lines do
		if l.toy == id then return i end
	end
	return nil
end

function Economy.Income(data, double)
	local total = 0
	for _, line in data.lines do
		total += Economy.LineRate(data, line, Economy.FindToy(data, line.toy), double)
	end
	return total
end

function Economy.UpgradeCost(id, level)
	local u = Config.Upgrades[id]
	if level >= u.max then return nil end
	return math.floor(u.cost * u.growth ^ level)
end

function Economy.RebirthCost(rebirths) return Config.REBIRTH_COST * Config.REBIRTH_GROWTH ^ rebirths end

function Economy.MaxToys(data, bigbag)
	return Config.BASE_TOYS + 5 * data.upgrades.bag + (bigbag and Config.BIG_BAG_BONUS or 0)
end

function Economy.WalkSpeed(data) return 18 + 1.5 * data.upgrades.speed end

function Economy.QuestReward(data, double)
	return math.floor(Config.QUEST_COINS * Economy.RebirthMult(data) + Config.QUEST_SECONDS * Economy.Income(data, double))
end

function Economy.AchievementReward(tier) return Config.AchievementCoins[tier] end

-- pets are stored as counts: data.pets["kitty"] = 4, golden ones under "kitty*"
function Economy.Pet(key)
	if type(key) ~= "string" then return nil end
	local gold = key:sub(-1) == "*"
	local pet = Config.PetById[gold and key:sub(1, -2) or key]
	if not pet then return nil end
	return pet, gold, pet.bonus * (gold and Config.PET_GOLD or 1)
end

function Economy.PetBonus(data)
	local total = 0
	for _, key in data.petsOn do
		local _, _, bonus = Economy.Pet(key)
		total += bonus or 0
	end
	return total
end

function Economy.EggOdds(egg)
	local list, total = {}, 0
	for _, p in Config.Pets do
		if p.egg == egg then
			total += p.weight
			table.insert(list, { pet = p, p = p.weight })
		end
	end
	for _, e in list do e.p /= total end
	return list
end

-- a small reward that grows with the player
function Economy.Treat(data, coins, seconds, double)
	return math.floor(coins * Economy.RebirthMult(data) + seconds * Economy.Income(data, double))
end

-- every multiplier on top of the factory in one place: event, potions, friends, pets
function Economy.Boosts(data, event, now, friends)
	local function potion(id) return (data.boosts[id] or 0) > now and Config.Potions[id].mult or 1 end
	local pets = 1 + Economy.PetBonus(data)
	return {
		luck = potion("luck") * (event and event.luck or 1),
		income = potion("income") * (event and event.income or 1) * (1 + Config.FRIEND_BONUS * math.min(friends or 0, Config.FRIEND_MAX)) * pets,
		play = potion("play") * (event and event.play or 1) * pets,
	}
end

function Economy.OrderReward(data, order, double)
	local value = Economy.Value({ kind = order.kind, color = order.color or "lime", addin = "none", rarity = order.rarity, finish = "normal" })
	return math.floor(value * Config.ORDER_MULT * Economy.RebirthMult(data) * (double and 2 or 1) + Config.ORDER_SECONDS * Economy.Income(data, double))
end

-- toys that fusing `toy` may use up; never special, locked or working ones
function Economy.Fuel(data, toy)
	local fuel = {}
	for _, t in data.toys do
		if t ~= toy and t.kind == toy.kind and t.rarity == toy.rarity and not t.locked and not Economy.IsSpecial(t) and not Economy.LineOf(data, t.id) then
			table.insert(fuel, t)
		end
	end
	return fuel
end

function Economy.FitsOrder(data, order, toy)
	return toy.kind == order.kind and toy.rarity >= order.rarity and (not order.color or toy.color == order.color)
		and not toy.locked and not Economy.IsSpecial(toy) and not Economy.LineOf(data, toy.id)
end

-- cheapest toy that would fill the order
function Economy.OrderMatch(data, order)
	local best
	for _, toy in data.toys do
		if Economy.FitsOrder(data, order, toy) and (not best or Economy.Value(toy) < Economy.Value(best)) then best = toy end
	end
	return best
end

function Economy.KindOpen(data, id)
	local kind = Config.Kinds[id]
	return kind ~= nil and (kind.unlock == 0 or data.owned.kinds[id] == true)
end

-- streak the player would be on if they claimed now
function Economy.GiftStreak(data, day)
	if data.daily.day == day then return data.daily.streak, false end
	return data.daily.day == day - 1 and data.daily.streak + 1 or 1, true
end

function Economy.GiftCoins(data, gift, double)
	return math.floor(gift.coins * Economy.RebirthMult(data) + gift.seconds * Economy.Income(data, double))
end

-- how a toy looks, as one short text that fits in an attribute
function Economy.Look(toy)
	return table.concat({ toy.kind, toy.opt, toy.color, toy.addin, toy.finish or "normal", toy.size or "", toy.rarity or 1 }, "/")
end
function Economy.ReadLook(key)
	local p = key:split("/")
	if #p ~= 7 or not Config.Kinds[p[1]] or not Config.Rarities[tonumber(p[7])] then return nil end
	return { kind = p[1], opt = p[2], color = p[3], addin = p[4], finish = p[5], size = p[6] ~= "" and p[6] or nil, rarity = tonumber(p[7]) }
end

function Economy.BestToy(data)
	local best
	for _, t in data.toys do
		if not best or Economy.Value(t) > Economy.Value(best) then best = t end
	end
	return best
end

function Economy.Title(rebirths)
	local best = Config.Titles[1]
	for _, t in Config.Titles do
		if rebirths >= t.rebirths then best = t end
	end
	return best
end

function Economy.FullName(toy)
	local finish = Config.Finishes[toy.finish]
	local size = Config.Sizes[toy.size]
	return (size and size.name .. " " or "") .. (finish and finish.name ~= "" and finish.name .. " " or "") .. Config.Rarities[toy.rarity].name
end

return Economy
