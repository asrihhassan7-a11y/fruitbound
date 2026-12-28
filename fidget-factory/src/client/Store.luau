-- The last state the server sent, plus the one function that sends requests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local AskRemote = Shared:WaitForChild("Ask")

local Store = {
	ready = false,
	data = {
		coins = 0, owned = { addins = {}, kinds = {}, themes = {} }, inv = { glue = 0, activator = 0, dyes = {} }, toys = {}, lines = {},
		upgrades = { luck = 0, sales = 0, play = 0, factory = 0, speed = 0, bag = 0 }, rebirths = 0, index = {},
		quests = { day = 0, list = {} }, ach = {}, daily = { day = 0, streak = 0 }, passes = {}, equipped = 0,
		settings = { sfx = true, music = true, effects = true, trades = true }, orders = {}, theme = "classic", friends = 0, pets = {}, petsOn = {}, free = { day = 0, secs = 0, got = {} },
		potions = { luck = 0, income = 0, play = 0 }, boosts = { luck = 0, income = 0, play = 0 },
		stats = { made = 0, plays = 0, sold = 0, earned = 0, fused = 0, rares = 0, levels = 0, orders = 0, trades = 0, hatched = 0, capsules = 0, likes = 0, big = 0 },
	},
}
local listeners = {}

function Store.OnChange(fn) table.insert(listeners, fn) end
function Store.Changed() for _, fn in listeners do fn(Store.data) end end

function Store.Ask(action, args)
	local fine, ok, res = pcall(AskRemote.InvokeServer, AskRemote, action, args or {})
	if not fine then return false, "Connection hiccup, try again" end
	return ok, res
end

function Store.Event()
	local id = Shared:GetAttribute("Event")
	return id, Shared:GetAttribute("EventEnds") or 0
end

-- same formula the server uses, so what you see is what you get
function Store.Boosts()
	return Economy.Boosts(Store.data, Config.EventById[Store.Event() or ""], workspace:GetServerTimeNow(), Store.data.friends)
end

return Store
