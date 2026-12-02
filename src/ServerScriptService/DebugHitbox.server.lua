--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ADMIN_USER_IDS: {[number]: boolean} = {
	[123456789] = true, -- เปลี่ยนเป็น UserId ของผู้พัฒนา
}

local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
end

local request = remotesFolder:FindFirstChild("DebugHitboxRequest")
if not request then
	request = Instance.new("RemoteEvent")
	request.Name = "DebugHitboxRequest"
	request.Parent = remotesFolder
end

local snapshot = remotesFolder:FindFirstChild("DebugHitboxSnapshot")
if not snapshot then
	snapshot = Instance.new("RemoteEvent")
	snapshot.Name = "DebugHitboxSnapshot"
	snapshot.Parent = remotesFolder
end

assert(request:IsA("RemoteEvent"))
assert(snapshot:IsA("RemoteEvent"))

local debugRequest = request :: RemoteEvent
local debugSnapshot = snapshot :: RemoteEvent
local enabledByPlayer: {[Player]: boolean} = {}
local snapshotInterval = 0.1

local function isAdmin(player: Player): boolean
	return ADMIN_USER_IDS[player.UserId] == true
end

local function finiteNumber(value: any, fallback: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	return value
end

local function safeSize(value: any, fallback: Vector3): Vector3
	if typeof(value) ~= "Vector3" then
		return fallback
	end
	return Vector3.new(
		math.clamp(finiteNumber(value.X, fallback.X), 0.05, 200),
		math.clamp(finiteNumber(value.Y, fallback.Y), 0.05, 200),
		math.clamp(finiteNumber(value.Z, fallback.Z), 0.05, 200)
	)
end

local function createEntry(part: BasePart, index: number): {[string]: any}
	local shape = part:GetAttribute("DebugShape")
	if shape ~= "Sphere" and shape ~= "Capsule" and shape ~= "Box" then
		shape = "Box"
	end

	local id = part:GetAttribute("HitboxId")
	if type(id) ~= "string" or #id == 0 or #id > 100 then
		id = string.format("hitbox_%d", index)
	end

	local entry: {[string]: any} = {
		id = id,
		shape = shape,
		cframe = part.CFrame,
	}

	if shape == "Sphere" then
		entry.radius = math.clamp(finiteNumber(part:GetAttribute("Radius"), part.Size.X * 0.5), 0.05, 100)
	elseif shape == "Capsule" then
		entry.radius = math.clamp(finiteNumber(part:GetAttribute("Radius"), math.min(part.Size.X, part.Size.Z) * 0.5), 0.05, 100)
		entry.height = math.max(finiteNumber(part:GetAttribute("Height"), part.Size.Y), entry.radius * 2)
	else
		entry.size = safeSize(part.Size, Vector3.one)
	end

	return entry
end

local function collectHitboxes(): {[number]: {[string]: any}}
	local result = {}
	local folder = workspace:FindFirstChild("ServerHitboxes")
	if not folder then
		return result
	end

	local index = 0
	for _, object in folder:GetChildren() do
		if object:IsA("BasePart") then
			index += 1
			table.insert(result, createEntry(object, index))
		end
	end

	return result
end

local function sendSnapshot(player: Player)
	if not isAdmin(player) then
		return
	end

	local enabled = enabledByPlayer[player] == true
	debugSnapshot:FireClient(player, {
		enabled = enabled,
		hitboxes = enabled and collectHitboxes() or {},
	})
end

debugRequest.OnServerEvent:Connect(function(player: Player, requestedState: any)
	if not isAdmin(player) or type(requestedState) ~= "boolean" then
		return
	end

	enabledByPlayer[player] = requestedState
	sendSnapshot(player)
end)

task.spawn(function()
	while true do
		task.wait(snapshotInterval)
		for player, enabled in pairs(enabledByPlayer) do
			if enabled and player.Parent then
				sendSnapshot(player)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	enabledByPlayer[player] = nil
end)
