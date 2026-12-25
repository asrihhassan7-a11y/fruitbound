-- Squish Lab DataService (ModuleScript: ServerScriptService.SquishLabServer.DataService)
-- Session-locked saving with UpdateAsync. Never hands out fresh data when a load fails.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("SquishLab"):WaitForChild("Config"))

local DataService = {}
DataService.BeforeSave = nil -- optional function(player, data), runs synchronously before each save

local JOB_ID = (game.JobId ~= "" and game.JobId) or ("studio-" .. HttpService:GenerateGUID(false))
local LOCK_STALE_SECONDS = 180
local LOAD_LOCK_RETRIES = 6

local store = (not Config.MOCK_DATA) and DataStoreService:GetDataStore(Config.DATASTORE_NAME) or nil
local mockStore = {}
local profiles = {} -- [Player] = { key, data, saving, released }

local function deepCopy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in t do c[k] = deepCopy(v) end
	return c
end

local function defaultData()
	return {
		version = 1,
		coins = Config.START_COINS,
		owned = { addins = {} },
		inv = deepCopy(Config.START_INV),
		toys = {},
		nextId = 1,
		stats = { made = 0, plays = 0 },
	}
end

-- Fill missing fields only; never re-grants anything.
local function reconcile(data)
	local def = defaultData()
	for k, v in def do
		if data[k] == nil then
			data[k] = v
		elseif type(v) == "table" and type(data[k]) == "table" and k ~= "toys" then
			for k2, v2 in v do
				if data[k][k2] == nil then data[k][k2] = v2 end
			end
		end
	end
	return data
end

local function withRetries(label, fn)
	local lastErr
	for attempt = 1, 4 do
		local ok, result = pcall(fn)
		if ok then return true, result end
		lastErr = result
		warn(("[SquishLab] %s failed (attempt %d): %s"):format(label, attempt, tostring(result)))
		task.wait(attempt * 2)
	end
	return false, lastErr
end

local function releaseLockOnly(key)
	withRetries("ReleaseLock", function()
		return store:UpdateAsync(key, function(old)
			if type(old) == "table" and type(old.lock) == "table" and old.lock.job == JOB_ID then
				old.lock = nil
				return old
			end
			return nil
		end)
	end)
end

-- Returns data or nil, reason ("load_failed" | "session_locked" | "left")
function DataService.Load(player)
	local key = "player_" .. player.UserId
	if Config.MOCK_DATA then
		local data = reconcile(deepCopy(mockStore[key] or defaultData()))
		profiles[player] = { key = key, data = data }
		return data
	end

	for _ = 1, LOAD_LOCK_RETRIES do
		local blocked = false
		local ok, result = withRetries("Load", function()
			return store:UpdateAsync(key, function(old)
				blocked = false
				local data = (type(old) == "table") and old or defaultData()
				local lock = data.lock
				if type(lock) == "table" and lock.job ~= JOB_ID
					and (os.time() - (tonumber(lock.t) or 0)) < LOCK_STALE_SECONDS then
					blocked = true
					return nil -- another server holds this session; do not write
				end
				data.lock = { job = JOB_ID, t = os.time() }
				return data
			end)
		end)

		if not player.Parent then
			if ok and not blocked then releaseLockOnly(key) end
			return nil, "left"
		end
		if not ok then return nil, "load_failed" end
		if not blocked and type(result) == "table" then
			local data = reconcile(result)
			data.lock = nil
			profiles[player] = { key = key, data = data }
			return data
		end
		task.wait(5)
	end
	return nil, "session_locked"
end

function DataService.Get(player)
	local p = profiles[player]
	return p and not p.released and p.data or nil
end

local function writeProfile(player, profile, release)
	while profile.saving do task.wait(0.1) end
	profile.saving = true
	if DataService.BeforeSave then
		local ok, err = pcall(DataService.BeforeSave, player, profile.data)
		if not ok then warn("[SquishLab] BeforeSave error: " .. tostring(err)) end
	end
	local snapshot = deepCopy(profile.data)

	if Config.MOCK_DATA then
		mockStore[profile.key] = snapshot
		profile.saving = false
		return true
	end

	local lostLock = false
	local ok = withRetries("Save", function()
		return store:UpdateAsync(profile.key, function(old)
			lostLock = false
			if type(old) == "table" and type(old.lock) == "table" and old.lock.job ~= JOB_ID then
				lostLock = true
				return nil -- another server took over; never overwrite its data
			end
			snapshot.lock = (not release) and { job = JOB_ID, t = os.time() } or nil
			return snapshot
		end)
	end)
	profile.saving = false
	if lostLock then warn("[SquishLab] Session lock lost for " .. profile.key .. "; save skipped") end
	return ok and not lostLock
end

function DataService.Save(player)
	local profile = profiles[player]
	if not profile or profile.released then return false end
	return writeProfile(player, profile, false)
end

function DataService.Release(player)
	local profile = profiles[player]
	if not profile or profile.released then return end
	profile.released = true -- stops autosave and Get()
	writeProfile(player, profile, true)
	profiles[player] = nil
end

task.spawn(function()
	while true do
		task.wait(Config.AUTOSAVE_SECONDS)
		for player, profile in profiles do
			if not profile.released then
				task.spawn(writeProfile, player, profile, false)
			end
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for player, profile in profiles do
		if not profile.released then
			pending += 1
			task.spawn(function()
				DataService.Release(player)
				pending -= 1
			end)
		end
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do task.wait(0.1) end
end)

return DataService
