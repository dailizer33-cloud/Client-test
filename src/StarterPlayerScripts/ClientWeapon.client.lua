--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local BulletClient = require(ReplicatedStorage:WaitForChild("ClientModules"):WaitForChild("BulletClient"))

local bullets = BulletClient.new()
local toolConnection: RBXScriptConnection? = nil
local characterConnection: RBXScriptConnection? = nil
local activeTool: Tool? = nil

local function disconnectTool()
	if toolConnection then toolConnection:Disconnect() end
	toolConnection = nil
	activeTool = nil
end

local function originFrom(tool: Tool): Vector3?
	local muzzle = tool:FindFirstChild("Muzzle", true)
	if muzzle and muzzle:IsA("Attachment") then return muzzle.WorldPosition end
	if muzzle and muzzle:IsA("BasePart") then return muzzle.Position end
	local handle = tool:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then return handle.Position end
	return nil
end

local function fire(tool: Tool)
	if tool ~= activeTool or not camera then return end
	local origin = originFrom(tool)
	if not origin then return end
	local viewport = camera.ViewportSize
	local ray = camera:ViewportPointToRay(viewport.X / 2, viewport.Y / 2)
	local direction = (ray.Origin + ray.Direction * 1000 - origin)
	if direction.Magnitude > 0.001 then bullets:Fire(origin, direction.Unit) end
end

local function connectTool(tool: Tool)
	disconnectTool()
	activeTool = tool
	toolConnection = tool.Activated:Connect(function() fire(tool) end)
end

local function inspect(character: Model)
	disconnectTool()
	local tool = character:FindFirstChildOfClass("Tool")
	if tool then connectTool(tool) end
	if characterConnection then characterConnection:Disconnect() end
	characterConnection = character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then connectTool(child) end
	end)
end

if player.Character then inspect(player.Character) end
player.CharacterAdded:Connect(inspect)

script.Destroying:Connect(function()
	disconnectTool()
	if characterConnection then characterConnection:Disconnect() end
	bullets:Destroy()
end)
