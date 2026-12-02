--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local reportRemote = remotes:WaitForChild("ClientProtectionEvent")
assert(reportRemote:IsA("RemoteEvent"))

local ClientProtectionTelemetry = {}
local queue: {{[string]: any}} = {}
local sessionId = HttpService:GenerateGUID(false)
local lastWindow = os.clock()
local reportsInWindow = 0

local MAX_QUEUE = 20
local MAX_BATCH = 5
local WINDOW_SECONDS = 10
local MAX_REPORTS_PER_WINDOW = 6
local ALLOWED_KINDS: {[string]: boolean} = {
	prediction_timeout = true,
	prediction_rejected = true,
	server_payload_invalid = true,
	local_validation_failed = true,
	client_cleanup = true,
}

local function safeString(value: any, maxLength: number): string?
	if type(value) ~= "string" then return nil end
	return string.sub(value, 1, maxLength)
end

local function sanitizeContext(context: any): {[string]: any}
	local result: {[string]: any} = {}
	if type(context) ~= "table" then return result end

	local shotId = safeString(context.shotId, 80)
	local reason = safeString(context.reason, 80)
	local detail = safeString(context.detail, 120)
	if shotId then result.shotId = shotId end
	if reason then result.reason = reason end
	if detail then result.detail = detail end
	return result
end

local function flush()
	if #queue == 0 or not reportRemote.Parent then return end
	local batch = {}
	local count = math.min(#queue, MAX_BATCH)
	for _ = 1, count do
		table.insert(batch, table.remove(queue, 1))
	end

	reportRemote:FireServer({
		sessionId = sessionId,
		events = batch,
	})
end

function ClientProtectionTelemetry.Report(kind: string, context: any?)
	if not ALLOWED_KINDS[kind] then return end

	local now = os.clock()
	if now - lastWindow >= WINDOW_SECONDS then
		lastWindow = now
		reportsInWindow = 0
	end
	if reportsInWindow >= MAX_REPORTS_PER_WINDOW then return end
	reportsInWindow += 1

	table.insert(queue, {
		kind = kind,
		clientTime = now,
		context = sanitizeContext(context),
	})
	while #queue > MAX_QUEUE do table.remove(queue, 1) end
	if #queue >= MAX_BATCH then flush() end
end

function ClientProtectionTelemetry.Flush()
	flush()
end

function ClientProtectionTelemetry.Destroy()
	flush()
	table.clear(queue)
end

return ClientProtectionTelemetry
