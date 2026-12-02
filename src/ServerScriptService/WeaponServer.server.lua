--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HitboxCollisionLogger = require(script.Parent:WaitForChild("HitboxCollisionLogger"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireRequest = Remotes:WaitForChild("FireRequest")
local ShotConfirmed = Remotes:WaitForChild("ShotConfirmed")

assert(FireRequest:IsA("RemoteEvent"))
assert(ShotConfirmed:IsA("RemoteEvent"))

local WEAPONS = {
	Blaster = {maxRange = 300, damage = 20, cooldown = 0.2},
	Rifle = {maxRange = 500, damage = 35, cooldown = 0.4},
}

local state: {[Player]: {lastShot: number, count: number, windowStart: number}} = {}
local WINDOW = 2
local MAX_REQUESTS = 30

local function reject(player: Player, shotId: string, reason: string)
	ShotConfirmed:FireClient(player, {shotId = shotId, accepted = false, reason = reason})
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

FireRequest.OnServerEvent:Connect(function(player: Player, data: any)
	if type(data) ~= "table" or type(data.shotId) ~= "string" then return end
	local shotId = data.shotId
	if #shotId == 0 or #shotId > 80 or typeof(data.origin) ~= "Vector3" or typeof(data.direction) ~= "Vector3" then
		reject(player, shotId, "invalid_payload")
		return
	end
	if not finiteVector(data.origin) or not finiteVector(data.direction) or data.direction.Magnitude < 0.001 then
		reject(player, shotId, "invalid_vector")
		return
	end

	local now = os.clock()
	local info = state[player] or {lastShot = -math.huge, count = 0, windowStart = now}
	state[player] = info
	if now - info.windowStart >= WINDOW then info.windowStart = now; info.count = 0 end
	info.count += 1
	if info.count > MAX_REQUESTS then reject(player, shotId, "rate_limited"); return end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not character or not humanoid or humanoid.Health <= 0 or not tool then reject(player, shotId, "invalid_character"); return end
	local config = WEAPONS[tool.Name]
	if not config then reject(player, shotId, "invalid_weapon"); return end
	if now - info.lastShot < config.cooldown then reject(player, shotId, "cooldown"); return end
	info.lastShot = now

	local origin = muzzle(character, tool)
	if not origin or (data.origin - origin).Magnitude > 8 then reject(player, shotId, "origin_mismatch"); return end
	local direction = data.direction.Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {character}
	params.IgnoreWater = true
	local result = workspace:Raycast(origin, direction * config.maxRange, params)
	local finish = result and result.Position or origin + direction * config.maxRange
	ShotConfirmed:FireAllClients({shotId = shotId, shooterUserId = player.UserId, accepted = true, origin = origin, direction = direction, endPosition = finish, hitNormal = result and result.Normal or nil})

	if result then
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		local targetHumanoid = model and model:FindFirstChildOfClass("Humanoid")
		if targetHumanoid and model ~= character and targetHumanoid.Health > 0 then
			local targetPlayer = Players:GetPlayerFromCharacter(model)
			local hitboxId = result.Instance:GetAttribute("HitboxId")
			if type(hitboxId) ~= "string" or #hitboxId == 0 then
				hitboxId = result.Instance.Name
			end

			local shape = result.Instance:GetAttribute("DebugShape")
			if type(shape) ~= "string" then
				shape = "Unknown"
			end

			HitboxCollisionLogger.Log({
				eventId = data.shotId,
				timestamp = os.time(),
				shooterUserId = player.UserId,
				targetUserId = targetPlayer and targetPlayer.UserId or nil,
				targetModel = model.Name,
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
	end
end)

Players.PlayerRemoving:Connect(function(player) state[player] = nil end)
