--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local HitboxCollisionLogger = require(script.Parent:WaitForChild("HitboxCollisionLogger"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireRequest = Remotes:WaitForChild("FireRequest")
local ShotConfirmed = Remotes:WaitForChild("ShotConfirmed")

assert(FireRequest:IsA("RemoteEvent"))
assert(ShotConfirmed:IsA("RemoteEvent"))

local fireRequest = FireRequest :: RemoteEvent
local shotConfirmed = ShotConfirmed :: RemoteEvent

local WEAPONS = {
	Blaster = {maxRange = 300, damage = 20, cooldown = 0.2},
	Rifle = {maxRange = 500, damage = 35, cooldown = 0.4},
}

type ShotSource = "client" | "test_harness"
type ShotInput = {
	shotId: string,
	clientOrigin: Vector3?,
	direction: Vector3,
	source: ShotSource,
}

type ShotResult = {
	accepted: boolean,
	shotId: string,
	reason: string?,
	origin: Vector3?,
	direction: Vector3?,
	endPosition: Vector3?,
	hitNormal: Vector3?,
}

type PlayerState = {
	lastShot: number,
	count: number,
	windowStart: number,
}

local state: {[Player]: PlayerState} = {}
local WINDOW = 2
local MAX_REQUESTS = 30

local function rejectResult(shotId: string, reason: string): ShotResult
	return {
		accepted = false,
		shotId = shotId,
		reason = reason,
	}
end

local function finiteVector(value: Vector3): boolean
	return value.X == value.X and value.Y == value.Y and value.Z == value.Z
		and math.abs(value.X) < 1e6 and math.abs(value.Y) < 1e6 and math.abs(value.Z) < 1e6
end

local function muzzle(character: Model, tool: Tool): Vector3?
	local item = tool:FindFirstChild("Muzzle", true)
	if item and item:IsA("Attachment") then return item.WorldPosition end
	if item and item:IsA("BasePart") then return item.Position end
	local handle = tool:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then return handle.Position end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then return root.Position end
	return nil
end

local function getState(player: Player, now: number): PlayerState
	local info = state[player]
	if not info then
		info = {lastShot = -math.huge, count = 0, windowStart = now}
		state[player] = info
	end

	if now - info.windowStart >= WINDOW then
		info.windowStart = now
		info.count = 0
	end
	return info
end

local function logHit(
	player: Player,
	character: Model,
	tool: Tool,
	result: RaycastResult,
	config: {maxRange: number, damage: number},
	shotId: string,
	source: ShotSource,
	origin: Vector3
)
	local targetModel = result.Instance:FindFirstAncestorOfClass("Model")
	local targetHumanoid = targetModel and targetModel:FindFirstChildOfClass("Humanoid")
	if not targetModel or not targetHumanoid or targetModel == character or targetHumanoid.Health <= 0 then
		return
	end

	local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
	local hitboxId = result.Instance:GetAttribute("HitboxId")
	if type(hitboxId) ~= "string" or #hitboxId == 0 then
		hitboxId = result.Instance.Name
	end

	local shape = result.Instance:GetAttribute("DebugShape")
	if type(shape) ~= "string" then
		shape = "Unknown"
	end

	HitboxCollisionLogger.Log({
		eventId = HttpService:GenerateGUID(false),
		timestamp = os.time(),
		source = source == "test_harness" and "server_test_harness" or "server_fire_request",
		shotId = shotId,
		shooterUserId = player.UserId,
		targetUserId = targetPlayer and targetPlayer.UserId or nil,
		targetModel = targetModel.Name,
		weapon = tool.Name,
		hitboxId = hitboxId,
		shape = shape,
		hitPart = result.Instance.Name,
		position = {
			x = result.Position.X,
			y = result.Position.Y,
			z = result.Position.Z,
		},
		distance = (result.Position - origin).Magnitude,
		damage = config.damage,
	})

	targetHumanoid:TakeDamage(config.damage)
end

local function processServerShot(player: Player, input: ShotInput): ShotResult
	local shotId = input.shotId
	if input.source ~= "client" and input.source ~= "test_harness" then
		return rejectResult(shotId, "invalid_source")
	end

	if type(shotId) ~= "string" or #shotId == 0 or #shotId > 80 then
		return rejectResult(shotId, "invalid_shot_id")
	end

	if typeof(input.direction) ~= "Vector3"
		or not finiteVector(input.direction)
		or input.direction.Magnitude < 0.001 then
		return rejectResult(shotId, "invalid_vector")
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not character or not humanoid or humanoid.Health <= 0 or not tool then
		return rejectResult(shotId, "invalid_character")
	end

	local config = WEAPONS[tool.Name]
	if not config then
		return rejectResult(shotId, "invalid_weapon")
	end

	local now = os.clock()
	local info = getState(player, now)
	info.count += 1
	if info.count > MAX_REQUESTS then
		return rejectResult(shotId, "rate_limited")
	end

	if now - info.lastShot < config.cooldown then
		return rejectResult(shotId, "cooldown")
	end

	local serverOrigin = muzzle(character, tool)
	if not serverOrigin then
		return rejectResult(shotId, "missing_muzzle")
	end

	if input.source == "client" then
		if input.clientOrigin == nil
			or typeof(input.clientOrigin) ~= "Vector3"
			or not finiteVector(input.clientOrigin) then
			return rejectResult(shotId, "invalid_client_origin")
		end
		if (input.clientOrigin - serverOrigin).Magnitude > 8 then
			return rejectResult(shotId, "origin_mismatch")
		end
	end

	info.lastShot = now
	local direction = input.direction.Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {character}
	params.IgnoreWater = true

	local raycastResult = workspace:Raycast(serverOrigin, direction * config.maxRange, params)
	local endPosition = raycastResult and raycastResult.Position
		or serverOrigin + direction * config.maxRange

	if raycastResult then
		logHit(player, character, tool, raycastResult, config, shotId, input.source, serverOrigin)
	end

	return {
		accepted = true,
		shotId = shotId,
		origin = serverOrigin,
		direction = direction,
		endPosition = endPosition,
		hitNormal = raycastResult and raycastResult.Normal or nil,
	}
end

local processFunction = ServerScriptService:FindFirstChild("ProcessServerShot")
if processFunction and not processFunction:IsA("BindableFunction") then
	processFunction:Destroy()
	processFunction = nil
end
if not processFunction then
	processFunction = Instance.new("BindableFunction")
	processFunction.Name = "ProcessServerShot"
	processFunction.Parent = ServerScriptService
end

local processBindable = processFunction :: BindableFunction
processBindable.OnInvoke = function(player: Player, input: any): ShotResult
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return rejectResult("", "invalid_player")
	end
	if type(input) ~= "table"
		or type(input.shotId) ~= "string"
		or typeof(input.direction) ~= "Vector3"
		or (input.source ~= "client" and input.source ~= "test_harness") then
		local invalidShotId = type(input) == "table" and input.shotId or ""
		return rejectResult(invalidShotId, "invalid_internal_input")
	end

	return processServerShot(player, {
		shotId = input.shotId,
		clientOrigin = input.clientOrigin,
		direction = input.direction,
		source = input.source,
	})
end

fireRequest.OnServerEvent:Connect(function(player: Player, data: any)
	if type(data) ~= "table" then return end

	local shotId = type(data.shotId) == "string" and data.shotId or ""
	local result = processServerShot(player, {
		shotId = shotId,
		clientOrigin = data.origin,
		direction = data.direction,
		source = "client",
	})

	if not result.accepted then
		shotConfirmed:FireClient(player, {
			shotId = result.shotId,
			accepted = false,
			reason = result.reason,
		})
		return
	end

	shotConfirmed:FireAllClients({
		shotId = result.shotId,
		shooterUserId = player.UserId,
		accepted = true,
		origin = result.origin,
		direction = result.direction,
		endPosition = result.endPosition,
		hitNormal = result.hitNormal,
	})
end)

Players.PlayerRemoving:Connect(function(player)
	state[player] = nil
end)
