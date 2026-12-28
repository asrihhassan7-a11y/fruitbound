-- The last state the server sent, plus the one function that sends requests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local AskRemote = Shared:WaitForChild("Ask")

local Store = {
	ready = false,
	data = {
		coins = 0, owned = { addins = {}, kinds = {} }, inv = { glue = 0, activator = 0, dyes = {} }, toys = {}, lines = {},
		upgrades = { luck = 0, sales = 0, play = 0, factory = 0, speed = 0, bag = 0 }, rebirths = 0, index = {},
		quests = { day = 0, list = {} }, ach = {}, daily = { day = 0, streak = 0 }, passes = {}, equipped = 0,
		settings = { sfx = true, music = true, effects = true },
		stats = { made = 0, plays = 0, sold = 0, earned = 0, fused = 0, rares = 0, levels = 0 },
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

return Store
