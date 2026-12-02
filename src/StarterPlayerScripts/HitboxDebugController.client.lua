--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local request = remotes:WaitForChild("DebugHitboxRequest")
local snapshot = remotes:WaitForChild("DebugHitboxSnapshot")
local Visualizer = require(ReplicatedStorage:WaitForChild("ClientModules"):WaitForChild("HitboxDebugVisualizer"))

assert(request:IsA("RemoteEvent"))
assert(snapshot:IsA("RemoteEvent"))

local visualizer = Visualizer.new()
local enabled = false

local gui = Instance.new("ScreenGui")
gui.Name = "HitboxDebugGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.Parent = playerGui

local button = Instance.new("TextButton")
button.Name = "HitboxToggle"
button.Size = UDim2.fromOffset(190, 46)
button.Position = UDim2.new(1, -210, 1, -110)
button.BackgroundColor3 = Color3.fromRGB(70, 70, 80)
button.TextColor3 = Color3.new(1, 1, 1)
button.TextSize = 16
button.Font = Enum.Font.GothamSemibold
button.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = button

local function updateButton()
	button.Text = enabled and "Hitbox Debug: ON" or "Hitbox Debug: OFF"
	button.BackgroundColor3 = enabled and Color3.fromRGB(45, 140, 80) or Color3.fromRGB(70, 70, 80)
end

button.Activated:Connect(function()
	enabled = not enabled
	updateButton()
	request:FireServer(enabled)
	if not enabled then visualizer:Clear() end
end)

snapshot.OnClientEvent:Connect(function(data: any)
	if type(data) ~= "table" then return end
	enabled = data.enabled == true
	updateButton()
	visualizer:SetSnapshot(data)
end)

script.Destroying:Connect(function()
	visualizer:Destroy()
	if gui.Parent then gui:Destroy() end
end)

updateButton()
