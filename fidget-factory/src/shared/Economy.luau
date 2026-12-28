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

-- streak the player would be on if they claimed now
function Economy.GiftStreak(data, day)
	if data.daily.day == day then return data.daily.streak, false end
	return data.daily.day == day - 1 and data.daily.streak + 1 or 1, true
end

function Economy.GiftCoins(data, gift, double)
	return math.floor(gift.coins * Economy.RebirthMult(data) + gift.seconds * Economy.Income(data, double))
end

function Economy.FullName(toy)
	local finish = Config.Finishes[toy.finish]
	return (finish and finish.name ~= "" and finish.name .. " " or "") .. Config.Rarities[toy.rarity].name
end

return Economy
