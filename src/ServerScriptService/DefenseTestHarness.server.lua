--!strict

--[=[
	Studio-only server defense test harness.

	Prerequisite:
	WeaponServer.server.lua must expose a BindableFunction named
	"ProcessServerShot" under ServerScriptService. That function must:
	- validate source == "test_harness"
	- calculate the real muzzle/origin on Server
	- apply cooldown/rate limits
	- raycast and apply damage on Server
	- log the result with source = "server_test_harness"

	Usage from the Studio server command bar:
	local command = game.ServerScriptService:WaitForChild("DefenseTestCommand")
	command:Fire({action = "start", shooterUserId = 123456789})
	command:Fire({action = "stop"})

	Only models inside workspace.DefenseTestTargets are eligible targets.
	Players are never selected as targets by this harness.
]=]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")

if not RunService:IsStudio() then
	return
end

-- Replace with the developer/test account UserIds.
local ADMIN_USER_IDS: {[number]: boolean} = {
	[123456789] = true,
}

local TARGET_FOLDER_NAME = "DefenseTestTargets"
local COMMAND_NAME = "DefenseTestCommand"
local PROCESSOR_NAME = "ProcessServerShot"
local SHOT_INTERVAL = 0.25
local MAX_SHOTS_PER_RUN = 100
local TARGET_MAX_DISTANCE = 500

local processorObject = ServerScriptService:WaitForChild(PROCESSOR_NAME, 10)
if not processorObject or not processorObject:IsA("BindableFunction") then
	warn(("[DefenseTestHarness] Missing ServerScriptService.%s BindableFunction; harness disabled"):format(PROCESSOR_NAME))
	return
end
local processServerShot = processorObject :: BindableFunction

local commandObject = ServerScriptService:FindFirstChild(COMMAND_NAME)
if not commandObject then
	commandObject = Instance.new("BindableEvent")
	commandObject.Name = COMMAND_NAME
	commandObject.Parent = ServerScriptService
end
if not commandObject:IsA("BindableEvent") then
	warn(("[DefenseTestHarness] %s must be a BindableEvent; harness disabled"):format(COMMAND_NAME))
	return
end
local command = commandObject :: BindableEvent

local targetFolder = workspace:FindFirstChild(TARGET_FOLDER_NAME)
if not targetFolder then
	targetFolder = Instance.new("Folder")
	targetFolder.Name = TARGET_FOLDER_NAME
	targetFolder.Parent = workspace
	warn(("[DefenseTestHarness] Created empty workspace.%s; add NPC dummies before starting"):format(TARGET_FOLDER_NAME))
end

local running = false
local runToken = 0
local shooter: Player? = nil
local shotsFired = 0

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then return root end
	if model.PrimaryPart then return model.PrimaryPart end
	return model:FindFirstChildWhichIsA("BasePart")
end

local function isEligibleTarget(model: Instance): boolean
	if not model:IsA("Model") then return false end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = getRoot(model)
	return humanoid ~= nil and humanoid.Health > 0 and root ~= nil
end

local function getTargetFor(shooterPlayer: Player): Model?
	local character = shooterPlayer.Character
	local shooterRoot = character and getRoot(character)
	if not shooterRoot then return nil end

	local nearest: Model? = nil
	local nearestDistance = TARGET_MAX_DISTANCE
	for _, candidate in targetFolder:GetChildren() do
		if isEligibleTarget(candidate) then
			local model = candidate :: Model
			local root = getRoot(model)
			if root then
				local distance = (root.Position - shooterRoot.Position).Magnitude
				if distance <= nearestDistance then
					nearestDistance = distance
					nearest = model
				end
			end
		end
	end
	return nearest
end

local function stop(reason: string)
	running = false
	runToken += 1
	shooter = nil
	shotsFired = 0
	print(("[DefenseTestHarness] stopped: %s"):format(reason))
end

local function resolveShooter(userId: any): Player?
	if type(userId) ~= "number" or not ADMIN_USER_IDS[userId] then
		return nil
	end

	local player = Players:GetPlayerByUserId(userId)
	if not player or not ADMIN_USER_IDS[player.UserId] then
		return nil
	end
	return player
end

local function start(userId: any)
	local selected = resolveShooter(userId)
	if not selected then
		warn("[DefenseTestHarness] start rejected: shooterUserId is not an online allowlisted developer")
		return
	end

	if running then
		stop("restarted")
	end

	running = true
	runToken += 1
	local token = runToken
	shooter = selected
	shotsFired = 0
	print(("[DefenseTestHarness] started for %s; max shots=%d"):format(selected.Name, MAX_SHOTS_PER_RUN))

	task.spawn(function()
		while running and runToken == token and shotsFired < MAX_SHOTS_PER_RUN do
			local activeShooter = shooter
			if not activeShooter or not activeShooter.Parent then
				stop("shooter_left")
				break
			end

			local character = activeShooter.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not character or not humanoid or humanoid.Health <= 0 then
				stop("shooter_invalid")
				break
			end

			local target = getTargetFor(activeShooter)
			local targetRoot = target and getRoot(target)
			local shooterRoot = getRoot(character)
			if targetRoot and shooterRoot then
				local offset = targetRoot.Position - shooterRoot.Position
				if offset.Magnitude > 0.001 then
					local result = processServerShot:Invoke(activeShooter, {
						shotId = "studio-test-" .. HttpService:GenerateGUID(false),
						clientOrigin = nil,
						direction = offset.Unit,
						source = "test_harness",
					})
					shotsFired += 1
					if type(result) == "table" and result.accepted ~= true then
						print(("[DefenseTestHarness] shot %d rejected: %s"):format(shotsFired, tostring(result.reason)))
					end
				end
			end

			task.wait(SHOT_INTERVAL)
		end

		if running and runToken == token then
			stop("shot_limit_reached")
		end
	end)
end

command.Event:Connect(function(request: any)
	if type(request) ~= "table" or type(request.action) ~= "string" then
		warn("[DefenseTestHarness] invalid command")
		return
	end

	if request.action == "start" then
		start(request.shooterUserId)
	elseif request.action == "stop" then
		stop("manual")
	else
		warn(("[DefenseTestHarness] unknown action: %s"):format(request.action))
	end
end)

Players.PlayerRemoving:Connect(function(player)
	if shooter == player then
		stop("shooter_left")
	end
end)

game:BindToClose(function()
	stop("server_closing")
end)

print("[DefenseTestHarness] ready; use ServerScriptService.DefenseTestCommand from the Studio server command bar")
