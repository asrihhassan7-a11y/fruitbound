-- Fidget Factory: all content and tuning lives here. The server decides everything from this
-- table; the client only displays it.
local Config = {}

Config.VERSION = 2
-- Same store name as v1 so existing players keep their toys and coins.
Config.DATASTORE_NAME = "SquishLab_Players_v1"
Config.BOARD_STORE = "FidgetFactory_Earned_v1"
Config.AUTOSAVE_SECONDS = 60
Config.BOARD_SECONDS = 120
Config.START_COINS = 30
Config.START_INV = { glue = 1, activator = 1, dyes = { bubblegum = 1 } } -- enough for a first slime
Config.SHOP_RANGE = 18 -- studs; stand actions only work near the stand
Config.REMOTE_SHOP_REBIRTHS = 1 -- from this many rebirths, stands work from anywhere
Config.BASE_TOYS = 30
Config.BIG_BAG_BONUS = 30
Config.NAME_MAX = 20
Config.PLAY_COOLDOWN = 0.25 -- seconds between rewarded plays
Config.CRAFT_COOLDOWN = 1.2
Config.COMBO_WINDOW = 1.5
Config.COMBO_MAX = 50
Config.OFFLINE_CAP = 4 * 3600
Config.OFFLINE_RATE = 0.3
Config.LINE_COUNT = 6
Config.LINE_MAX_LEVEL = 50
Config.LINE_VALUE = 0.04 -- share of a toy's value a level 1 line earns per second
Config.PLAY_VALUE = 0.03 -- share of a toy's value one tap earns

-- Game pass ids. 0 = hidden everywhere until you create the pass and paste its id.
Config.Passes = {
	double = { id = 0, name = "2x Coins", desc = "Double coins from everything, forever", icon = "coin" },
	bigbag = { id = 0, name = "Big Toy Box", desc = "+30 toy storage", icon = "toys" },
}

-- These ship with the Roblox client, so nothing needs uploading. Swap in your own ids any time.
Config.Sounds = {
	Squish = "rbxasset://sounds/splat.wav",
	Stretch = "rbxasset://sounds/swoosh.wav",
	Spin = "rbxasset://sounds/clickfast.wav",
	Pop = "rbxasset://sounds/snap.mp3",
	Make = "rbxasset://sounds/electronicpingshort.wav",
	Rare = "rbxasset://sounds/victory.wav",
	Coin = "rbxasset://sounds/electronicpingshort.wav",
	Click = "rbxasset://sounds/clickfast.wav",
	Music = "", -- paste a music id you have permission to use
}

-- Upload the PNGs in /icons, then paste the ids here. "" shows the emoji instead.
Config.Icons = {
	activator = "", book = "", coin = "", color = "", craft = "", gift = "", glue = "",
	plus = "", premium = "", sell = "", settings = "", shop = "", toys = "", trophy = "",
	factory = "", upgrade = "", rebirth = "", home = "", pet = "", clock = "", star = "",
}
Config.Emoji = {
	activator = "⚗️", book = "📖", coin = "🪙", color = "🎨", craft = "🧪", gift = "🎁", glue = "🧴",
	plus = "➕", premium = "💎", sell = "💰", settings = "⚙️", shop = "🛒", toys = "🧸", trophy = "🏆",
	factory = "🏭", rebirth = "🔄", upgrade = "🚀", home = "🏠", pet = "🐾", heart = "❤️", clock = "⏰", lock = "🔒", star = "⭐", fuse = "✨",
}

---------------------------------------------------------------- toys
Config.KindOrder = { "slime", "squishy", "spinner", "popit", "cube", "orb", "worm", "slinky" }
Config.Kinds = {
	slime = { name = "Slime", cost = 0, sell = 25, unlock = 0, options = { "Glossy", "Clear", "Matte", "Glow" }, verb = "Squish" },
	squishy = { name = "Squishy", cost = 25, sell = 45, unlock = 0, options = { "Bun", "Block", "Mochi", "Kitty" }, verb = "Squish" },
	spinner = { name = "Spinner", cost = 45, sell = 70, unlock = 0, options = { "Duo", "Tri", "Quad", "Star" }, verb = "Spin" },
	popit = { name = "Pop It", cost = 180, sell = 240, unlock = 5000, options = { "Square", "Round", "Tall" }, verb = "Pop" },
	cube = { name = "Fidget Cube", cost = 900, sell = 1100, unlock = 250000, options = { "Classic", "Dice", "Puzzle" }, verb = "Click" },
	orb = { name = "Plasma Orb", cost = 5500, sell = 6500, unlock = 15000000, options = { "Plasma", "Saturn", "Atom" }, verb = "Charge" },
	-- `rebirths` = how many rebirths before the unlock can even be bought
	worm = { name = "Worm", cost = 36000, sell = 42000, unlock = 400000000, rebirths = 1, options = { "Wiggly", "Curly", "Striped" }, verb = "Stretch" },
	slinky = { name = "Springy", cost = 220000, sell = 260000, unlock = 8000000000, rebirths = 2, options = { "Arch", "Tower", "Twist" }, verb = "Bounce" },
}

Config.Ingredients = {
	glue = { name = "Glue", price = 5, icon = "glue", order = 1 },
	activator = { name = "Activator", price = 8, icon = "activator", order = 2 },
}

-- every toy uses one dye; pricier dyes raise the toy's value by `mult`
Config.Colors = {
	{ id = "bubblegum", name = "Bubblegum", color = Color3.fromRGB(255, 120, 190), price = 4, mult = 1 },
	{ id = "lime", name = "Lime", color = Color3.fromRGB(140, 230, 80), price = 4, mult = 1 },
	{ id = "sky", name = "Sky", color = Color3.fromRGB(90, 180, 255), price = 4, mult = 1 },
	{ id = "lemon", name = "Lemon", color = Color3.fromRGB(255, 225, 70), price = 4, mult = 1 },
	{ id = "grape", name = "Grape", color = Color3.fromRGB(160, 100, 240), price = 4, mult = 1 },
	{ id = "snow", name = "Snow", color = Color3.fromRGB(245, 245, 250), price = 4, mult = 1 },
	{ id = "peach", name = "Peach", color = Color3.fromRGB(255, 170, 120), price = 8, mult = 1.1 },
	{ id = "mint", name = "Mint", color = Color3.fromRGB(120, 240, 200), price = 8, mult = 1.1 },
	{ id = "cherry", name = "Cherry", color = Color3.fromRGB(230, 40, 70), price = 15, mult = 1.2 },
	{ id = "ocean", name = "Ocean", color = Color3.fromRGB(30, 90, 200), price = 15, mult = 1.2 },
	{ id = "midnight", name = "Midnight", color = Color3.fromRGB(45, 38, 80), price = 60, mult = 1.35 },
	{ id = "gold", name = "Gold", color = Color3.fromRGB(255, 190, 40), price = 200, mult = 1.5 },
}

-- kinds = which toys can use it; unlocked once, kept forever
Config.AddIns = {
	{ id = "none", name = "None", price = 0, mult = 1, kinds = { slime = true, squishy = true, spinner = true, popit = true, cube = true, orb = true, worm = true, slinky = true } },
	{ id = "glitter", name = "Glitter", price = 60, mult = 1.15, kinds = { slime = true, squishy = true, popit = true, orb = true, worm = true, slinky = true } },
	{ id = "foam", name = "Foam Beads", price = 120, mult = 1.2, kinds = { slime = true } },
	{ id = "sprinkles", name = "Sprinkles", price = 120, mult = 1.2, kinds = { slime = true, squishy = true, worm = true } },
	{ id = "led", name = "LED Lights", price = 600, mult = 1.35, kinds = { spinner = true, popit = true, cube = true, slinky = true } },
	{ id = "stars", name = "Star Sparkle", price = 3000, mult = 1.4, kinds = { slime = true, squishy = true, spinner = true, cube = true, orb = true, worm = true, slinky = true } },
	{ id = "rainbow", name = "Rainbow", price = 25000, mult = 1.6, kinds = { squishy = true, spinner = true, popit = true, cube = true, orb = true, worm = true, slinky = true } },
}

-- weight = base odds, mult = value multiplier. Luck scales Rare and above.
Config.Rarities = {
	{ name = "Common", weight = 6000, mult = 1, color = Color3.fromRGB(170, 175, 190) },
	{ name = "Uncommon", weight = 2500, mult = 1.5, color = Color3.fromRGB(90, 205, 100) },
	{ name = "Rare", weight = 1000, mult = 3, color = Color3.fromRGB(70, 155, 255) },
	{ name = "Epic", weight = 390, mult = 8, color = Color3.fromRGB(175, 90, 245) },
	{ name = "Legendary", weight = 90, mult = 30, color = Color3.fromRGB(255, 170, 40) },
	{ name = "Mythic", weight = 18, mult = 120, color = Color3.fromRGB(255, 70, 110) },
	{ name = "Secret", weight = 2, mult = 600, color = Color3.fromRGB(60, 235, 225) },
}
Config.FUSE_COUNT = 3
Config.FUSE_MAX = 6 -- fusing can reach Mythic; Secret only comes from crafting

Config.Finishes = {
	normal = { name = "", chance = 0, mult = 1 },
	golden = { name = "Golden", chance = 0.04, mult = 3, color = Color3.fromRGB(255, 200, 60) },
	galaxy = { name = "Galaxy", chance = 0.005, mult = 10, color = Color3.fromRGB(95, 60, 210) },
}

-- a lucky mix can also come out oversized: worth more, and really bigger in your hand and on the belt
Config.Sizes = {
	giant = { name = "Giant", chance = 0.004, mult = 5, scale = 2.4 },
	big = { name = "Big", chance = 0.05, mult = 1.5, scale = 1.5 },
}

---------------------------------------------------------------- factory + upgrades
Config.LinePrices = { 0, 750, 15000, 300000, 6000000, 100000000 }
Config.LINE_COST = 60
Config.LINE_COST_GROWTH = 1.42
Config.LINE_GAIN = 1.14

Config.UpgradeOrder = { "luck", "sales", "play", "factory", "speed", "bag" }
Config.Upgrades = {
	luck = { name = "Lucky Mixer", desc = "+8% luck", icon = "star", max = 25, cost = 200, growth = 1.65 },
	sales = { name = "Sales Pitch", desc = "+5% sell price", icon = "sell", max = 25, cost = 150, growth = 1.55 },
	play = { name = "Fast Fingers", desc = "+20% tap coins", icon = "toys", max = 25, cost = 100, growth = 1.5 },
	factory = { name = "Better Motors", desc = "+10% factory", icon = "factory", max = 25, cost = 300, growth = 1.65 },
	speed = { name = "Speedy Shoes", desc = "+1.5 walk speed", icon = "upgrade", max = 10, cost = 250, growth = 2 },
	bag = { name = "Toy Box", desc = "+5 toy storage", icon = "plus", max = 10, cost = 400, growth = 2.2 },
}

Config.REBIRTH_COST = 250000000
Config.REBIRTH_GROWTH = 800
Config.INDEX_BONUS = 0.01 -- factory income per discovered entry
Config.IndexReward = { 25, 60, 200, 1000, 6000, 30000, 200000 } -- by rarity

---------------------------------------------------------------- goals
Config.QuestCount = 3
Config.Quests = {
	{ id = "make8", stat = "made", goal = 8, text = "Make 8 toys" },
	{ id = "make15", stat = "made", goal = 15, text = "Make 15 toys" },
	{ id = "play150", stat = "plays", goal = 150, text = "Play with toys 150 times" },
	{ id = "play300", stat = "plays", goal = 300, text = "Play with toys 300 times" },
	{ id = "sell6", stat = "sold", goal = 6, text = "Sell 6 toys" },
	{ id = "rare2", stat = "rares", goal = 2, text = "Make 2 Rare or better toys" },
	{ id = "fuse1", stat = "fused", goal = 1, text = "Fuse toys once" },
	{ id = "order3", stat = "orders", goal = 3, text = "Fill 3 customer orders" },
	{ id = "order6", stat = "orders", goal = 6, text = "Fill 6 customer orders" },
	{ id = "hatch3", stat = "hatched", goal = 3, text = "Hatch 3 pets" },
	{ id = "capsule10", stat = "capsules", goal = 10, text = "Grab 10 capsules" },
	{ id = "level10", stat = "levels", goal = 10, text = "Upgrade machines 10 times" },
}
Config.Achievements = {
	{ id = "made", stat = "made", text = "Make %s toys", tiers = { 5, 25, 100, 500, 2500 } },
	{ id = "plays", stat = "plays", text = "Play %s times", tiers = { 100, 1000, 5000, 25000, 100000 } },
	{ id = "sold", stat = "sold", text = "Sell %s toys", tiers = { 5, 50, 250, 1000, 5000 } },
	{ id = "earned", stat = "earned", text = "Earn %s coins", tiers = { 1e3, 1e5, 1e7, 1e9, 1e12 } },
	{ id = "rares", stat = "rares", text = "Make %s Rare+ toys", tiers = { 1, 10, 50, 250, 1000 } },
	{ id = "big", stat = "big", text = "Make %s Big or Giant toys", tiers = { 1, 10, 50, 200, 800 } },
	{ id = "orders", stat = "orders", text = "Fill %s orders", tiers = { 1, 15, 75, 300, 1000 } },
	{ id = "hatched", stat = "hatched", text = "Hatch %s pets", tiers = { 1, 30, 150, 600, 3000 } },
	{ id = "capsules", stat = "capsules", text = "Grab %s capsules", tiers = { 10, 100, 500, 2000, 10000 } },
	{ id = "fused", stat = "fused", text = "Fuse %s times", tiers = { 1, 10, 50, 200, 1000 } },
}
Config.AchievementCoins = { 100, 1000, 15000, 250000, 5000000 }
Config.QUEST_COINS = 150
Config.QUEST_SECONDS = 120 -- plus this many seconds of factory income

-- a day is a UTC day; missing one restarts the streak
Config.Gifts = {
	{ text = "Coins", coins = 100, seconds = 120 },
	{ text = "5 Dyes", dyes = 5 },
	{ text = "Coins", coins = 300, seconds = 300 },
	{ text = "Slime Kit", kit = 5 },
	{ text = "Coins", coins = 800, seconds = 600 },
	{ text = "Big Coins", coins = 1500, seconds = 1200 },
	{ text = "Epic Toy", toy = 4 },
}

---------------------------------------------------------------- customer orders + potions
Config.ORDER_COUNT = 3
Config.ORDER_WAIT = 120 -- seconds until a filled order is replaced
Config.ORDER_SKIP_WAIT = 150
Config.ORDER_MULT = 4 -- an order pays this many times a matching toy's value
Config.ORDER_SECONDS = 15 -- plus this much factory income
Config.ORDER_POTION = 0.15 -- chance of a potion on top
Config.OrderRarity = { 0.55, 0.3, 0.15 } -- Common, Uncommon, Rare
Config.Customers = { "Pip", "Mochi", "Bubbles", "Waffles", "Biscuit", "Noodle", "Pickle", "Sprout", "Doodle", "Peanut", "Jelly", "Marble" }

Config.POTION_SECONDS = 600
Config.POTION_MAX = 3600 -- stacked time per potion
Config.PotionOrder = { "luck", "income", "play" }
Config.Potions = {
	luck = { name = "Lucky Potion", desc = "1.5x luck", mult = 1.5, icon = "star", color = Color3.fromRGB(80, 200, 110) },
	income = { name = "Turbo Potion", desc = "2x factory", mult = 2, icon = "factory", color = Color3.fromRGB(255, 140, 60) },
	play = { name = "Tickle Potion", desc = "2x tap coins", mult = 2, icon = "toys", color = Color3.fromRGB(220, 90, 220) },
}
Config.FRIEND_BONUS = 0.1 -- factory income per friend in the server
Config.FRIEND_MAX = 5

Config.TRADE_SLOTS = 6
Config.TRADE_COUNTDOWN = 3
Config.TRADE_TIMEOUT = 20 -- seconds a request stays open

---------------------------------------------------------------- pets (coins only, never Robux; odds are shown)
Config.PET_SLOTS = 3
Config.PET_MERGE = 3 -- this many of one pet make its golden version
Config.PET_GOLD = 2 -- golden pets give this many times the bonus
Config.EggOrder = { "cozy", "jungle", "cosmic" }
Config.Eggs = {
	cozy = { name = "Cozy Egg", price = 3000, color = Color3.fromRGB(255, 190, 215), spots = Color3.fromRGB(255, 120, 170) },
	jungle = { name = "Jungle Egg", price = 1500000, color = Color3.fromRGB(150, 225, 130), spots = Color3.fromRGB(60, 150, 80) },
	cosmic = { name = "Cosmic Egg", price = 500000000, rebirths = 1, color = Color3.fromRGB(110, 80, 200), spots = Color3.fromRGB(120, 235, 255) },
}
-- bonus is added to factory income and tap coins; rarity only picks the color
Config.Pets = {
	{ id = "kitty", name = "Kitty", egg = "cozy", weight = 50, bonus = 0.03, rarity = 1, ears = "point", color = Color3.fromRGB(255, 175, 95) },
	{ id = "puppy", name = "Puppy", egg = "cozy", weight = 30, bonus = 0.05, rarity = 2, ears = "flop", color = Color3.fromRGB(200, 145, 100) },
	{ id = "bunny", name = "Bunny", egg = "cozy", weight = 15, bonus = 0.08, rarity = 3, ears = "long", color = Color3.fromRGB(255, 240, 245) },
	{ id = "chick", name = "Chick", egg = "cozy", weight = 5, bonus = 0.15, rarity = 5, ears = "tuft", color = Color3.fromRGB(255, 225, 80) },
	{ id = "frog", name = "Frog", egg = "jungle", weight = 50, bonus = 0.12, rarity = 1, ears = "round", color = Color3.fromRGB(110, 210, 95) },
	{ id = "panda", name = "Panda", egg = "jungle", weight = 30, bonus = 0.17, rarity = 2, ears = "round", dark = true, color = Color3.fromRGB(250, 250, 250) },
	{ id = "tiger", name = "Tiger", egg = "jungle", weight = 15, bonus = 0.25, rarity = 3, ears = "point", stripes = true, color = Color3.fromRGB(255, 150, 50) },
	{ id = "parrot", name = "Parrot", egg = "jungle", weight = 5, bonus = 0.4, rarity = 5, ears = "tuft", wings = true, color = Color3.fromRGB(240, 70, 80) },
	{ id = "alien", name = "Alien", egg = "cosmic", weight = 50, bonus = 0.3, rarity = 1, ears = "bulb", color = Color3.fromRGB(140, 245, 160) },
	{ id = "robot", name = "Robot", egg = "cosmic", weight = 30, bonus = 0.4, rarity = 2, ears = "bulb", box = true, color = Color3.fromRGB(175, 190, 215) },
	{ id = "dragon", name = "Dragon", egg = "cosmic", weight = 15, bonus = 0.6, rarity = 4, ears = "point", wings = true, color = Color3.fromRGB(150, 85, 230) },
	{ id = "unicorn", name = "Unicorn", egg = "cosmic", weight = 5, bonus = 1, rarity = 6, ears = "horn", wings = true, color = Color3.fromRGB(255, 215, 245) },
}

---------------------------------------------------------------- capsules on the plaza, play-time gifts, likes
Config.CAPSULE_MAX = 6
Config.CAPSULE_EVERY = 15
Config.CAPSULE_COINS = 10
Config.CAPSULE_SECONDS = 3
Config.CAPSULE_POTION = 0.05
Config.CAPSULE_GOLD = 0.06 -- chance of a golden one
Config.CAPSULE_GOLD_MULT = 8
Config.CAPSULE_RAIN = 6 -- a full Party Meter drops this many, plus two per player
Config.FreeGifts = { -- minutes played today
	{ min = 3, text = "Coins", coins = 50, seconds = 45 },
	{ min = 10, text = "Tickle Potion", potion = "play" },
	{ min = 20, text = "Big Coins", coins = 500, seconds = 150 },
	{ min = 35, text = "Lucky Potion", potion = "luck" },
	{ min = 60, text = "Jungle Pet", egg = "jungle" },
}
Config.LIKE_COINS, Config.LIKE_SECONDS = 25, 10 -- both players get this, once per factory per day

---------------------------------------------------------------- factory looks (main = nil keeps the plot's own color)
Config.Themes = {
	{ id = "classic", name = "Classic", price = 0 },
	{ id = "candy", name = "Candy Shop", price = 25000, main = Color3.fromRGB(255, 125, 185), floor = Color3.fromRGB(255, 240, 248), accent = Color3.fromRGB(130, 220, 235) },
	{ id = "ocean", name = "Deep Ocean", price = 400000, main = Color3.fromRGB(45, 120, 210), floor = Color3.fromRGB(205, 238, 255), accent = Color3.fromRGB(95, 230, 215) },
	{ id = "jungle", name = "Jungle", price = 5000000, main = Color3.fromRGB(70, 150, 80), floor = Color3.fromRGB(232, 244, 205), accent = Color3.fromRGB(185, 125, 70) },
	{ id = "lava", name = "Lava Works", price = 100000000, rebirths = 1, main = Color3.fromRGB(70, 50, 60), floor = Color3.fromRGB(110, 85, 92), accent = Color3.fromRGB(255, 105, 40), glow = true },
	{ id = "space", name = "Space Station", price = 5000000000, rebirths = 2, main = Color3.fromRGB(50, 45, 95), floor = Color3.fromRGB(80, 75, 130), accent = Color3.fromRGB(175, 115, 255), glow = true },
	{ id = "royal", name = "Royal Gold", price = 500000000000, rebirths = 3, main = Color3.fromRGB(250, 190, 50), floor = Color3.fromRGB(255, 248, 225), accent = Color3.fromRGB(150, 60, 170), glow = true },
}

-- Badge ids. 0 = skipped until you create the badge.
Config.Badges = { firstToy = 0, legendary = 0, mythic = 0, secret = 0, rebirth = 0, trade = 0 }

Config.EVENT_EVERY = 480
Config.EVENT_LENGTH = 90
-- Party Meter: everyone's taps and new toys fill it together; full = an extra event right away
Config.PARTY_GOAL = 600 -- per player in the server
Config.GiantSpinner = Vector3.new(0, 13.5, 34)
Config.PARTY_SPIN = 3 -- one push of the giant spinner
Config.SPIN_COOLDOWN = 0.6
Config.PARTY_MAKE = 10 -- a new toy counts as this many taps
Config.Events = {
	{ id = "rush", name = "Rush Hour", text = "Factories earn 2x!", income = 2, color = Color3.fromRGB(255, 130, 60) },
	{ id = "lucky", name = "Lucky Mix", text = "2x luck at the Mixing Table!", luck = 2, color = Color3.fromRGB(80, 210, 110) },
	{ id = "frenzy", name = "Fidget Frenzy", text = "Playing earns 3x!", play = 3, color = Color3.fromRGB(225, 90, 230) },
}

---------------------------------------------------------------- world
Config.Shops = {
	{ id = "glue", name = "Glue Shop", icon = "glue", color = Color3.fromRGB(95, 185, 255) },
	{ id = "activator", name = "Activator Shop", icon = "activator", color = Color3.fromRGB(125, 215, 95) },
	{ id = "color", name = "Color Shop", icon = "color", color = Color3.fromRGB(255, 195, 70) },
	{ id = "mix", name = "Mixing Table", icon = "craft", color = Color3.fromRGB(255, 105, 180) },
	{ id = "orders", name = "Order Desk", icon = "book", color = Color3.fromRGB(150, 115, 245) },
	{ id = "sell", name = "Sell Stand", icon = "sell", color = Color3.fromRGB(255, 150, 60) },
	{ id = "pets", name = "Pet Eggs", icon = "pet", color = Color3.fromRGB(90, 210, 200) },
}
Config.SHOP_ROW = CFrame.new(0, 0, -36) -- row centre; stands face +Z, toward spawn
Config.SHOP_SPACING = 14.6
Config.PLOT_COUNT = 8

-- how a held toy sits relative to the invisible grip part
-- shown over every player's head; the last one whose `rebirths` is reached counts
Config.Titles = {
	{ rebirths = 0, name = "Toy Rookie", color = Color3.fromRGB(235, 235, 245) },
	{ rebirths = 1, name = "Toy Maker", color = Color3.fromRGB(130, 230, 130) },
	{ rebirths = 2, name = "Toy Expert", color = Color3.fromRGB(110, 190, 255) },
	{ rebirths = 3, name = "Toy Master", color = Color3.fromRGB(200, 140, 255) },
	{ rebirths = 5, name = "Toy Legend", color = Color3.fromRGB(255, 185, 60) },
	{ rebirths = 8, name = "Toy King", color = Color3.fromRGB(255, 105, 130) },
}
Config.HoldOffset = {
	slime = CFrame.new(0, 0.2, -0.9),
	squishy = CFrame.new(0, 0.2, -0.9),
	spinner = CFrame.new(0, 0.3, -1.1) * CFrame.Angles(0, math.rad(90), 0),
	popit = CFrame.new(0, 0.4, -0.9),
	cube = CFrame.new(0, 0.3, -1),
	orb = CFrame.new(0, 0.8, -1.2),
	worm = CFrame.new(0, 0.3, -1),
	slinky = CFrame.new(0, 0.3, -1.1),
}

---------------------------------------------------------------- lookups + self check
Config.ColorById, Config.AddInById, Config.EventById, Config.QuestById, Config.ThemeById, Config.PetById = {}, {}, {}, {}, {}, {}
for _, c in Config.Colors do Config.ColorById[c.id] = c end
for _, a in Config.AddIns do Config.AddInById[a.id] = a end
for _, e in Config.Events do Config.EventById[e.id] = e end
for _, t in Config.Themes do Config.ThemeById[t.id] = t end
for _, p in Config.Pets do
	assert(Config.Eggs[p.egg], "Unknown egg: " .. p.egg)
	Config.PetById[p.id] = p
end
for _, q in Config.Quests do Config.QuestById[q.id] = q end

function Config.ShopCFrame(id)
	for i, shop in Config.Shops do
		if shop.id == id then
			return Config.SHOP_ROW * CFrame.new((i - (#Config.Shops + 1) / 2) * Config.SHOP_SPACING, 0, 0)
		end
	end
	return nil
end

assert(#Config.LinePrices == Config.LINE_COUNT, "LinePrices must match LINE_COUNT")
assert(#Config.IndexReward == #Config.Rarities, "IndexReward must match Rarities")
for _, k in Config.KindOrder do assert(Config.Kinds[k] and Config.HoldOffset[k], "Missing kind data: " .. k) end
for _, u in Config.UpgradeOrder do assert(Config.Upgrades[u], "Missing upgrade: " .. u) end
for _, a in Config.Achievements do assert(#a.tiers == #Config.AchievementCoins, "Achievement tiers: " .. a.id) end

return Config
