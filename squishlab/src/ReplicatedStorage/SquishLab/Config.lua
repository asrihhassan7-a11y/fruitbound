-- Squish Lab shared config (ModuleScript: ReplicatedStorage.SquishLab.Config)
local Config = {}

Config.MOCK_DATA = false -- true ONLY for a Studio test without API access, then back to false
Config.DATASTORE_NAME = "SquishLab_Players_v1"
Config.AUTOSAVE_SECONDS = 60
Config.START_COINS = 30
Config.START_INV = { glue = 1, activator = 1, dyes = { bubblegum = 1 } } -- enough for a first slime
Config.SHOP_RANGE = 16 -- studs; shop actions only work near the stand
Config.MAX_TOYS = 30
Config.NAME_MAX = 20
Config.PLAY_COOLDOWN = 0.25 -- seconds between rewarded plays

-- Optional sound ids, e.g. "rbxassetid://123". Leave "" for silence.
Config.Sounds = { Squish = "", Stretch = "", Spin = "", Make = "", Coin = "" }

Config.KindOrder = { "slime", "squishy", "spinner" }
Config.Kinds = {
	slime = { name = "Slime", cost = 0, sell = 25, reward = 1, options = { "Glossy", "Clear", "Matte", "Glow" } },
	squishy = { name = "Squishy", cost = 20, sell = 40, reward = 2, options = { "Bun", "Block", "Mochi" } },
	spinner = { name = "Hand Spinner", cost = 35, sell = 60, reward = 2, options = { "Duo", "Tri", "Quad" } },
}

Config.Ingredients = {
	glue = { name = "Glue", price = 5, icon = "🧴" },
	activator = { name = "Activator", price = 8, icon = "⚗️" },
}

-- every toy uses 1 dye bottle of its color, bought at the Color Shop for `price`
Config.Colors = {
	{ id = "bubblegum", name = "Bubblegum", color = Color3.fromRGB(255, 120, 190), price = 4 },
	{ id = "lime", name = "Lime", color = Color3.fromRGB(140, 230, 80), price = 4 },
	{ id = "sky", name = "Sky", color = Color3.fromRGB(90, 180, 255), price = 4 },
	{ id = "lemon", name = "Lemon", color = Color3.fromRGB(255, 225, 70), price = 4 },
	{ id = "grape", name = "Grape", color = Color3.fromRGB(160, 100, 240), price = 4 },
	{ id = "snow", name = "Snow", color = Color3.fromRGB(245, 245, 250), price = 4 },
	{ id = "peach", name = "Peach", color = Color3.fromRGB(255, 170, 120), price = 8 },
	{ id = "mint", name = "Mint", color = Color3.fromRGB(120, 240, 200), price = 8 },
	{ id = "cherry", name = "Cherry", color = Color3.fromRGB(230, 40, 70), price = 12 },
	{ id = "ocean", name = "Ocean", color = Color3.fromRGB(30, 90, 200), price = 12 },
	{ id = "midnight", name = "Midnight", color = Color3.fromRGB(35, 30, 60), price = 20 },
	{ id = "gold", name = "Gold", color = Color3.fromRGB(255, 190, 40), price = 30 },
}

-- kinds = which toys can use it
Config.AddIns = {
	{ id = "none", name = "None", price = 0, kinds = { slime = true, squishy = true, spinner = true } },
	{ id = "glitter", name = "Glitter", price = 30, kinds = { slime = true, squishy = true } },
	{ id = "foam", name = "Foam Beads", price = 40, kinds = { slime = true } },
	{ id = "sprinkles", name = "Sprinkles", price = 40, kinds = { slime = true, squishy = true } },
	{ id = "stars", name = "Star Sparkle", price = 75, kinds = { slime = true, squishy = true, spinner = true } },
	{ id = "led", name = "LED Lights", price = 60, kinds = { spinner = true } },
	{ id = "rainbow", name = "Rainbow", price = 120, kinds = { squishy = true, spinner = true } },
}

-- how the toy sits relative to the invisible grip part
Config.HoldOffset = {
	slime = CFrame.new(0, 0.2, -0.9),
	squishy = CFrame.new(0, 0.2, -0.9),
	spinner = CFrame.new(0, 0.3, -1.1) * CFrame.Angles(0, math.rad(90), 0),
}

-- world stands (built by the server in a row near spawn)
Config.Shops = {
	{ id = "glue", name = "🧴 Glue Shop", color = Color3.fromRGB(120, 200, 255) },
	{ id = "activator", name = "⚗️ Activator Shop", color = Color3.fromRGB(150, 230, 120) },
	{ id = "color", name = "🎨 Color Shop", color = Color3.fromRGB(255, 200, 80) },
	{ id = "mix", name = "🧪 Mixing Table", color = Color3.fromRGB(255, 120, 190) },
	{ id = "sell", name = "💰 Sell Stand", color = Color3.fromRGB(255, 170, 60) },
}
Config.SHOP_ROW = CFrame.new(0, 0, -36) -- center of the row; stands face +Z (toward spawn)
Config.SHOP_SPACING = 18

Config.ColorById, Config.AddInById = {}, {}
for _, c in Config.Colors do Config.ColorById[c.id] = c end
for _, a in Config.AddIns do Config.AddInById[a.id] = a end

function Config.Reward(toy)
	local r = Config.Kinds[toy.kind].reward
	if toy.addin ~= "none" then r += 1 end
	local c = Config.ColorById[toy.color]
	if c and c.price >= 12 then r += 1 end
	return r
end

function Config.SellValue(toy)
	local c = Config.ColorById[toy.color]
	local v = Config.Kinds[toy.kind].sell + math.floor((c and c.price or 0) * 1.5)
	if toy.addin ~= "none" then v += 10 end
	return v
end

function Config.ShopCFrame(id)
	for i, shop in Config.Shops do
		if shop.id == id then
			return Config.SHOP_ROW * CFrame.new((i - (#Config.Shops + 1) / 2) * Config.SHOP_SPACING, 0, 0)
		end
	end
end

return Config
