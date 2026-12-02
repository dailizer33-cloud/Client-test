--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local HitboxCollisionLogger = require(script.Parent:WaitForChild("HitboxCollisionLogger"))

local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
end

local remote = remotesFolder:FindFirstChild("ClientProtectionEvent")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "ClientProtectionEvent"
	remote.Parent = remotesFolder
end
assert(remote:IsA("RemoteEvent"))
local protectionEvent = remote :: RemoteEvent

local ALLOWED_KINDS: {[string]: boolean} = {
	prediction_timeout = true,
	prediction_rejected = true,
	server_payload_invalid = true,
	local_validation_failed = true,
	client_cleanup = true,
}

local WINDOW_SECONDS = 10
local MAX_EVENTS_PER_WINDOW = 12
local MAX_EVENTS_PER_PACKET = 5
type PlayerState = {windowStart: number, count: number}
local states: {[Player]: PlayerState} = {}

local function limitedString(value: any, maxLength: number): string?
	if type(value) ~= "string" then return nil end
	return string.sub(value, 1, maxLength)
end

local function sanitizeContext(context: any): {[string]: any}
	local result: {[string]: any} = {}
	if type(context) ~= "table" then return result end
	local shotId = limitedString(context.shotId, 80)
	local reason = limitedString(context.reason, 80)
	local detail = limitedString(context.detail, 120)
	if shotId then result.shotId = shotId end
	if reason then result.reason = reason end
	if detail then result.detail = detail end
	return result
end

protectionEvent.OnServerEvent:Connect(function(player: Player, payload: any)
	if type(payload) ~= "table" or type(payload.events) ~= "table" then return end

	local now = os.clock()
	local state = states[player] or {windowStart = now, count = 0}
	states[player] = state
	if now - state.windowStart >= WINDOW_SECONDS then
		state.windowStart = now
		state.count = 0
	end

	local accepted = 0
	for index = 1, math.min(#payload.events, MAX_EVENTS_PER_PACKET) do
		if state.count >= MAX_EVENTS_PER_WINDOW then break end
		local event = payload.events[index]
		if type(event) == "table" and type(event.kind) == "string" and ALLOWED_KINDS[event.kind] then
			state.count += 1
			accepted += 1
			HitboxCollisionLogger.Log({
				eventId = HttpService:GenerateGUID(false),
				timestamp = os.time(),
				source = "client_telemetry",
				playerUserId = player.UserId,
				kind = event.kind,
				clientTime = type(event.clientTime) == "number" and event.clientTime or nil,
				sessionId = limitedString(payload.sessionId, 80),
				context = sanitizeContext(event.context),
			})
		end
	end

	if accepted == 0 and #payload.events > 0 then
		warn(("[ClientProtectionReceiver] No valid telemetry accepted from %s"):format(player.Name))
	end
end)

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)
