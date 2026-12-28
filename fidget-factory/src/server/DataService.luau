-- Session-locked saving with UpdateAsync. Never hands out fresh data when a load fails.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("FidgetFactory"):WaitForChild("Config"))
local Logic = require(script.Parent:WaitForChild("Logic"))

local DataService = {}

local JOB_ID = (game.JobId ~= "" and game.JobId) or ("studio-" .. HttpService:GenerateGUID(false))
local LOCK_STALE_SECONDS = 180
local LOAD_LOCK_RETRIES = 6

local profiles = {} -- [Player] = { key, data, saving, released }
local releasing = {} -- [key] = true while a leaving player's last save is in flight
local mockStore = {}
local store = nil
DataService.Mock = false

-- Studio uses its own store, so test sessions can never touch live saves. If Studio has no
-- API access the game still runs, with saves kept only until you press Stop.
do
	local studio = RunService:IsStudio()
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(Config.DATASTORE_NAME .. (studio and "_Studio" or ""))
		if studio then store:GetAsync("probe") end
	end)
	if not ok and studio then
		DataService.Mock = true
		warn("[FidgetFactory] Studio can't reach DataStores, so this test won't save. To test saving: Game Settings > Security > Enable Studio Access to API Services. " .. tostring(err))
	end
end

local function withRetries(label, fn)
	local lastErr
	for attempt = 1, 4 do
		local ok, result = pcall(fn)
		if ok then return true, result end
		lastErr = result
		warn(("[FidgetFactory] %s failed (attempt %d): %s"):format(label, attempt, tostring(result)))
		if attempt < 4 then task.wait(attempt * 2) end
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
	-- a quick rejoin to the same server must wait for the previous session's final save
	while releasing[key] do task.wait(0.1) end
	if DataService.Mock then
		local data = Logic.Reconcile(Logic.Copy(mockStore[key] or Logic.Default()))
		profiles[player] = { key = key, data = data }
		return data
	end

	for _ = 1, LOAD_LOCK_RETRIES do
		local blocked = false
		local ok, result = withRetries("Load", function()
			return store:UpdateAsync(key, function(old)
				blocked = false
				local data = (type(old) == "table") and old or Logic.Default()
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
			local data = Logic.Reconcile(result)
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
	-- an autosave that queued behind the final save must not write (and re-lock) afterwards
	if profile.released and not release then return false end
	profile.saving = true
	profile.data.lastSeen = os.time()
	local snapshot = Logic.Copy(profile.data)

	if DataService.Mock then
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
	if lostLock then
		warn("[FidgetFactory] Session lock lost for " .. profile.key .. "; save skipped")
		profile.released = true -- playing on would only create progress that can't be saved
		if player.Parent then player:Kick("Your data was opened on another server. Please rejoin.") end
	end
	return ok and not lostLock
end

function DataService.Save(player)
	local profile = profiles[player]
	return profile ~= nil and not profile.released and writeProfile(player, profile, false)
end

function DataService.Release(player)
	local profile = profiles[player]
	-- shutdown and PlayerRemoving both land here; the first one owns the save
	if not profile or releasing[profile.key] then return end
	if not profile.released then
		profile.released = true -- stops autosave and Get()
		releasing[profile.key] = true
		writeProfile(player, profile, true)
		releasing[profile.key] = nil
	end
	profiles[player] = nil
end

task.spawn(function()
	while true do
		task.wait(Config.AUTOSAVE_SECONDS)
		local i = 0
		for player, profile in profiles do
			if not profile.released then
				i += 1
				task.delay(i, function() -- staggered so a full server never bursts
					if not profile.released then writeProfile(player, profile, false) end
				end)
			end
		end
	end
end)

game:BindToClose(function()
	for player in table.clone(profiles) do task.spawn(DataService.Release, player) end
	local start = os.clock()
	while (next(profiles) or next(releasing)) and os.clock() - start < 25 do task.wait(0.1) end
end)

return DataService
