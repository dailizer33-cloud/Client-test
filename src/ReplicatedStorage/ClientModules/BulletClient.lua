--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Debris = game:GetService("Debris")

local Maid = require(script.Parent:WaitForChild("Maid"))
local ClientProtectionTelemetry = require(script.Parent:WaitForChild("ClientProtectionTelemetry"))
local localPlayer = Players.LocalPlayer

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Effects = ReplicatedStorage:WaitForChild("Effects")
local FireRequest = Remotes:WaitForChild("FireRequest")
local ShotConfirmed = Remotes:WaitForChild("ShotConfirmed")
local TracerTemplate = Effects:WaitForChild("BulletTracer")

assert(FireRequest:IsA("RemoteEvent"))
assert(ShotConfirmed:IsA("RemoteEvent"))
assert(TracerTemplate:IsA("BasePart"))

local BulletClient = {}
BulletClient.__index = BulletClient

local CLIENT_COOLDOWN = 0.15
local PROJECTILE_SPEED = 700
local MAX_DISTANCE = 1000
local MAX_PENDING_TIME = 2
local MAX_ACTIVE_BULLETS = 80

type Bullet = {
	part: BasePart,
	origin: Vector3,
	finish: Vector3,
	direction: Vector3,
	startedAt: number,
	travelTime: number,
	predicted: boolean,
}

local function finiteVector(value: Vector3): boolean
	return value.X == value.X and value.Y == value.Y and value.Z == value.Z
		and math.abs(value.X) < 1e6 and math.abs(value.Y) < 1e6 and math.abs(value.Z) < 1e6
end

local function emit(container: Instance)
	for _, item in container:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item:Emit(item:GetAttribute("EmitCount") or 1)
		end
	end
end

function BulletClient.new()
	local self = setmetatable({}, BulletClient)
	self._maid = Maid.new()
	self._bullets = {} :: {[string]: Bullet}
	self._lastFire = -math.huge
	self._count = 0

	self._maid:GiveTask(ShotConfirmed.OnClientEvent:Connect(function(data)
		self:_onConfirmed(data)
	end))

	self._maid:GiveTask(RunService.RenderStepped:Connect(function()
		self:_render()
	end))

	return self
end

function BulletClient:_remove(id: string)
	local bullet = self._bullets[id]
	if not bullet then return end
	if bullet.part.Parent then bullet.part:Destroy() end
	self._bullets[id] = nil
	self._count = math.max(0, self._count - 1)
end

function BulletClient:_spawn(id: string, origin: Vector3, finish: Vector3, predicted: boolean)
	if self._count >= MAX_ACTIVE_BULLETS then
		for oldId, oldBullet in pairs(self._bullets) do
			self:_remove(oldId)
			break
		end
	end

	local offset = finish - origin
	local distance = offset.Magnitude
	if distance <= 0.01 or distance > MAX_DISTANCE then return end

	local direction = offset.Unit
	local tracer = TracerTemplate:Clone()
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanTouch = false
	tracer.CanQuery = false
	tracer.Parent = workspace

	self._bullets[id] = {
		part = tracer,
		origin = origin,
		finish = finish,
		direction = direction,
		startedAt = os.clock(),
		travelTime = math.clamp(distance / PROJECTILE_SPEED, 0.035, 0.75),
		predicted = predicted,
	}
	self._count += 1
	Debris:AddItem(tracer, MAX_PENDING_TIME + 1)
end

function BulletClient:_render()
	local now = os.clock()
	for id, bullet in pairs(self._bullets) do
		if not bullet.part.Parent then
			self:_remove(id)
			continue
		end
		local elapsed = now - bullet.startedAt
		if bullet.predicted and elapsed > MAX_PENDING_TIME then
			ClientProtectionTelemetry.Report("prediction_timeout", {shotId = id})
			self:_remove(id)
			continue
		end
		local alpha = math.clamp(elapsed / bullet.travelTime, 0, 1)
		local position = bullet.origin:Lerp(bullet.finish, alpha)
		bullet.part.CFrame = CFrame.lookAt(position, position + bullet.direction)
		if alpha >= 1 and not bullet.predicted then self:_remove(id) end
	end
end

function BulletClient:_onConfirmed(data: any)
	if type(data) ~= "table" or type(data.shotId) ~= "string" then return end
	local id = data.shotId
	if data.accepted ~= true then
		ClientProtectionTelemetry.Report("prediction_rejected", {
			shotId = id,
			reason = type(data.reason) == "string" and data.reason or "unknown",
		})
		self:_remove(id)
		return
	end
	if typeof(data.origin) ~= "Vector3" or typeof(data.endPosition) ~= "Vector3" then
		ClientProtectionTelemetry.Report("server_payload_invalid", {detail = "missing_vector"})
		return
	end
	if not finiteVector(data.origin) or not finiteVector(data.endPosition) then
		ClientProtectionTelemetry.Report("server_payload_invalid", {detail = "non_finite_vector"})
		return
	end
	local existing = self._bullets[id]
	if data.shooterUserId == localPlayer.UserId then
		if existing then
			self:_remove(id)
		end
		return
	end
	if type(data.shooterUserId) ~= "number" then return end
	self:_spawn(id, data.origin, data.endPosition, false)
end

function BulletClient:Fire(origin: Vector3, direction: Vector3): boolean
	local now = os.clock()
	if now - self._lastFire < CLIENT_COOLDOWN then return false end
	if not finiteVector(origin) or not finiteVector(direction) or direction.Magnitude < 0.001 then return false end

	direction = direction.Unit
	self._lastFire = now
	local shotId = HttpService:GenerateGUID(false)
	self:_spawn(shotId, origin, origin + direction * MAX_DISTANCE, true)
	FireRequest:FireServer({shotId = shotId, origin = origin, direction = direction})
	return true
end

function BulletClient:Destroy()
	for id in pairs(self._bullets) do self:_remove(id) end
	ClientProtectionTelemetry.Report("client_cleanup", {detail = "bullet_client_destroy"})
	ClientProtectionTelemetry.Flush()
	self._maid:Destroy()
end

return BulletClient
