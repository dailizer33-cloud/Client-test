--!strict

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

local HitboxCollisionLogger = {}

local STORE_NAME = "HitboxCollisionLogs_v1"
local LOG_KEY_PREFIX = "utc_"
local MAX_QUEUE = 250
local BATCH_SIZE = 25
local FLUSH_INTERVAL = 15
local MAX_ENTRIES_PER_BUCKET = 1000
local CLOSE_FLUSH_SECONDS = 8

local store = DataStoreService:GetDataStore(STORE_NAME)
local queue: {{[string]: any}} = {}
local flushing = false
local shuttingDown = false

local function utcBucketKey(timestamp: number): string
	return LOG_KEY_PREFIX .. os.date("!%Y%m%d%H", timestamp)
end

local function copyBatch(): {{[string]: any}}
	local batch = {}
	local count = math.min(#queue, BATCH_SIZE)
	for index = 1, count do
		table.insert(batch, queue[index])
	end
	for _ = 1, count do
		table.remove(queue, 1)
	end
	return batch
end

local function requeue(batch: {{[string]: any}})
	for index = #batch, 1, -1 do
		table.insert(queue, 1, batch[index])
	end
	while #queue > MAX_QUEUE do
		table.remove(queue)
	end
end

local function flush()
	if flushing or #queue == 0 then
		return
	end

	flushing = true
	local batch = copyBatch()
	local bucket = utcBucketKey(os.time())

	local success, errorMessage = pcall(function()
		store:UpdateAsync(bucket, function(previousValue)
			local entries: {{[string]: any}} = {}

			if type(previousValue) == "string" then
				local decodedSuccess, decoded = pcall(function()
					return HttpService:JSONDecode(previousValue)
				end)
				if decodedSuccess and type(decoded) == "table" then
					entries = decoded
				end
			elseif type(previousValue) == "table" then
				entries = previousValue
			end

			for _, entry in batch do
				table.insert(entries, entry)
			end

			while #entries > MAX_ENTRIES_PER_BUCKET do
				table.remove(entries, 1)
			end

			return HttpService:JSONEncode(entries)
		end)
	end)

	if not success then
		warn(("[HitboxCollisionLogger] DataStore flush failed: %s"):format(tostring(errorMessage)))
		requeue(batch)
	end

	flushing = false
end

function HitboxCollisionLogger.Log(entry: {[string]: any})
	if shuttingDown or type(entry) ~= "table" then
		return
	end

	if type(entry.eventId) ~= "string" or #entry.eventId == 0 then
		entry.eventId = HttpService:GenerateGUID(false)
	end

	entry.timestamp = tonumber(entry.timestamp) or os.time()
	table.insert(queue, entry)

	while #queue > MAX_QUEUE do
		warn("[HitboxCollisionLogger] Queue full; dropping oldest event")
		table.remove(queue, 1)
	end

	if #queue >= BATCH_SIZE then
		task.spawn(flush)
	end
end

task.spawn(function()
	while not shuttingDown do
		task.wait(FLUSH_INTERVAL)
		flush()
	end
end)

game:BindToClose(function()
	shuttingDown = true
	local deadline = os.clock() + CLOSE_FLUSH_SECONDS

	while #queue > 0 and os.clock() < deadline do
		flush()
		if #queue > 0 then
			task.wait(0.25)
		end
	end

	if #queue > 0 then
		warn(("[HitboxCollisionLogger] Shutdown with %d events still queued"):format(#queue))
	end
end)

return HitboxCollisionLogger
