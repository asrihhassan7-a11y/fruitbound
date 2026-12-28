-- Player to player trades. Any change to either offer cancels both "ready"s, and the swap itself
-- (Logic.Trade) re-checks everything at the moment it happens.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local Logic = require(script.Parent:WaitForChild("Logic"))

local TradeService = {}
local requests = {} -- [target] = { [from] = expires }
local trades = {} -- [player] = trade; trade = { players = {a, b}, offers = {[p] = {ids}}, ready = {[p] = bool}, token }
local hooks -- { get(player) -> data, send(player, ...), done(a, b), max(player, data) }

function TradeService.Setup(h) hooks = h end

local function other(trade, player) return trade.players[1] == player and trade.players[2] or trade.players[1] end

local function toysOf(player, ids)
	local data, out = hooks.get(player), {}
	for _, id in ids do
		local toy = data and Economy.FindToy(data, id)
		if toy then table.insert(out, toy) end
	end
	return out
end

local function sync(trade)
	for _, p in trade.players do
		local o = other(trade, p)
		hooks.send(p, "Trade", {
			with = o.DisplayName, mine = toysOf(p, trade.offers[p]), theirs = toysOf(o, trade.offers[o]),
			ready = trade.ready[p] == true, theirReady = trade.ready[o] == true,
		})
	end
end

local function close(trade, message, good)
	trade.token += 1
	for _, p in trade.players do
		trades[p] = nil
		if p.Parent then hooks.send(p, "Trade", nil, message, good) end
	end
end

function TradeService.Request(player, data, args)
	local target = type(args.id) == "number" and Players:GetPlayerByUserId(args.id)
	if not target or target == player then return false, "Player not found" end
	local theirs = hooks.get(target)
	if not theirs then return false, "They're still loading" end
	if not data.settings.trades then return false, "Turn on trade requests in Settings first" end
	if not theirs.settings.trades then return false, target.DisplayName .. " has trades turned off" end
	if trades[player] or trades[target] then return false, "Someone is already trading" end
	local now = os.clock()
	local mine = requests[player]
	if mine and (mine[target] or 0) > now then -- they already asked: start
		requests[player] = nil
		local trade = { players = { player, target }, offers = { [player] = {}, [target] = {} }, ready = {}, token = 0 }
		trades[player], trades[target] = trade, trade
		sync(trade)
		return true, "Trading with " .. target.DisplayName
	end
	requests[target] = requests[target] or {}
	if (requests[target][player] or 0) > now then return false, "Already asked. Wait a moment" end
	requests[target][player] = now + Config.TRADE_TIMEOUT
	hooks.send(target, "TradeAsk", player.UserId, player.DisplayName)
	return true, "Asked " .. target.DisplayName .. " to trade"
end

function TradeService.Offer(player, data, args)
	local trade = trades[player]
	if not trade then return false, "No trade open" end
	local list = trade.offers[player]
	local at = table.find(list, args.id)
	if at then
		table.remove(list, at)
	else
		if #list >= Config.TRADE_SLOTS then return false, ("Up to %d toys"):format(Config.TRADE_SLOTS) end
		local ok, why = Logic.CanOffer(data, args.id)
		if ok then
			local theirs = hooks.get(other(trade, player))
			if not theirs then return false, "They left" end
			ok, why = Logic.CanReceive(theirs, (Economy.FindToy(data, args.id)))
		end
		if not ok then return false, why end
		table.insert(list, args.id)
	end
	trade.ready = {}
	trade.token += 1
	sync(trade)
	return true
end

function TradeService.Ready(player)
	local trade = trades[player]
	if not trade then return false, "No trade open" end
	trade.ready[player] = not trade.ready[player] or nil
	trade.token += 1
	sync(trade)
	local o = other(trade, player)
	if not (trade.ready[player] and trade.ready[o]) then return true end
	local token = trade.token
	for _, p in trade.players do hooks.send(p, "TradeCount", Config.TRADE_COUNTDOWN) end
	task.delay(Config.TRADE_COUNTDOWN, function()
		if trade.token ~= token then return end -- something changed or it was cancelled
		local a, b = hooks.get(player), hooks.get(o)
		if not a or not b then return close(trade, "Trade cancelled", false) end
		local ok, why = Logic.Trade({ data = a, offer = trade.offers[player], max = hooks.max(player, a) },
			{ data = b, offer = trade.offers[o], max = hooks.max(o, b) })
		close(trade, ok and "Trade complete!" or why, ok)
		if ok then hooks.done(player, o) end
	end)
	return true
end

function TradeService.Cancel(player)
	local trade = trades[player]
	if trade then close(trade, "Trade cancelled", false) end
	return true
end

function TradeService.Left(player)
	TradeService.Cancel(player)
	requests[player] = nil
	for _, from in requests do from[player] = nil end
end

return TradeService
