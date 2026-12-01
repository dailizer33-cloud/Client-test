-- Client-test | Delta Android Tablet Touch Panel V2
-- Standalone LocalScript for Delta. Does not call game-specific remotes.
-- FIRE delegates to the currently equipped Tool:Activate(), which triggers the
-- existing ClientWeapon.client.lua -> BulletClient flow in this demo.
-- RELOAD is enabled only when the equipped Tool contains a BindableEvent named "Reload".

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer
if not player then return end

local env = (type(getgenv) == "function" and getgenv()) or _G
local STATE_KEY = "__CLIENT_TEST_DELTA_TOUCH_PANEL_V2"

-- Re-execution replaces the previous panel rather than stacking another one.
local previous = env[STATE_KEY]
if type(previous) == "table" and type(previous.Stop) == "function" then
    pcall(previous.Stop)
end

local state = {
    alive = true,
    locked = false,
    minimized = false,
    crosshairVisible = true,
    crosshairSize = 18,
    activeTool = nil,
    lastFire = 0,
    connections = {},
    gui = nil,
}
env[STATE_KEY] = state

local GREEN = Color3.fromRGB(80, 255, 90)
local ORANGE = Color3.fromRGB(255, 145, 35)
local YELLOW = Color3.fromRGB(255, 235, 55)
local WHITE = Color3.fromRGB(255, 255, 255)
local DARK = Color3.fromRGB(22, 28, 22)

local function track(connection)
    table.insert(state.connections, connection)
    return connection
end

local function disconnectAll()
    for i = #state.connections, 1, -1 do
        local connection = state.connections[i]
        if connection and connection.Connected then
            connection:Disconnect()
        end
        state.connections[i] = nil
    end
end

local function make(className, props, parent)
    local object = Instance.new(className)
    for key, value in pairs(props or {}) do
        object[key] = value
    end
    object.Parent = parent
    return object
end

local function styleFrame(frame, strokeColor, radius)
    make("UICorner", {CornerRadius = UDim.new(0, radius or 10)}, frame)
    make("UIStroke", {Color = strokeColor or GREEN, Thickness = 2, Transparency = 0.05}, frame)
end

local function styleText(object, color)
    object.Font = Enum.Font.GothamBold
    object.TextColor3 = color or WHITE
    object.TextStrokeColor3 = Color3.new(0, 0, 0)
    object.TextStrokeTransparency = 0.15
    object.TextScaled = true
    object.BackgroundTransparency = 1
end

local function button(parent, label, color, size, position)
    local item = make("TextButton", {
        Name = label:gsub("%W", "") .. "Button",
        Size = size,
        Position = position,
        Text = label,
        AutoButtonColor = true,
        BackgroundColor3 = DARK,
        BorderSizePixel = 0,
    }, parent)
    styleText(item)
    styleFrame(item, color, 9)
    return item
end

local gui = make("ScreenGui", {
    Name = "ClientTestDeltaTouchPanelV2",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 9999,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, nil)
state.gui = gui

local parentOk = pcall(function()
    gui.Parent = CoreGui
end)
if not parentOk or not gui.Parent then
    local playerGui = player:WaitForChild("PlayerGui")
    gui.Parent = playerGui
end

local panel = make("Frame", {
    Name = "Panel",
    Size = UDim2.fromOffset(320, 244),
    Position = UDim2.new(0.5, -160, 0.58, -122),
    BackgroundColor3 = Color3.fromRGB(16, 22, 16),
    BorderSizePixel = 0,
    Active = true,
}, gui)
styleFrame(panel, GREEN, 12)

local header = make("Frame", {
    Name = "Header",
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundColor3 = Color3.fromRGB(30, 42, 24),
    BorderSizePixel = 0,
    Active = true,
}, panel)
make("UICorner", {CornerRadius = UDim.new(0, 10)}, header)

local title = make("TextLabel", {
    Size = UDim2.new(1, -142, 1, 0),
    Position = UDim2.fromOffset(10, 0),
    Text = "CLIENT TEST  V2",
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)
styleText(title, YELLOW)

local lockButton = button(header, "LOCK", YELLOW, UDim2.fromOffset(58, 28), UDim2.new(1, -128, 0, 5))
local minimizeButton = button(header, "_", ORANGE, UDim2.fromOffset(28, 28), UDim2.new(1, -64, 0, 5))
local closeButton = button(header, "X", ORANGE, UDim2.fromOffset(28, 28), UDim2.new(1, -32, 0, 5))

local weaponLabel = make("TextLabel", {
    Size = UDim2.new(1, -24, 0, 27),
    Position = UDim2.fromOffset(12, 47),
    Text = "WEAPON: NONE",
    TextXAlignment = Enum.TextXAlignment.Left,
}, panel)
styleText(weaponLabel, WHITE)

local statusLabel = make("TextLabel", {
    Size = UDim2.new(1, -24, 0, 22),
    Position = UDim2.fromOffset(12, 75),
    Text = "STATUS: WAITING",
    TextXAlignment = Enum.TextXAlignment.Left,
}, panel)
styleText(statusLabel, GREEN)

local fireButton = button(panel, "FIRE", GREEN, UDim2.fromOffset(142, 62), UDim2.fromOffset(12, 106))
fireButton.TextSize = 26

local reloadButton = button(panel, "RELOAD", ORANGE, UDim2.fromOffset(142, 28), UDim2.fromOffset(166, 106))
local crosshairButton = button(panel, "CROSSHAIR ON", YELLOW, UDim2.fromOffset(142, 28), UDim2.fromOffset(166, 140))
local smallerButton = button(panel, "SIZE -", GREEN, UDim2.fromOffset(66, 26), UDim2.fromOffset(166, 174))
local largerButton = button(panel, "SIZE +", GREEN, UDim2.fromOffset(66, 26), UDim2.fromOffset(242, 174))

local stopButton = button(panel, "STOP ALL", ORANGE, UDim2.fromOffset(142, 28), UDim2.fromOffset(12, 184))
local dragHint = make("TextLabel", {
    Size = UDim2.fromOffset(142, 22),
    Position = UDim2.fromOffset(166, 207),
    Text = "DRAG HEADER",
}, panel)
styleText(dragHint, YELLOW)

local launcher = button(gui, "OPEN", GREEN, UDim2.fromOffset(76, 42), UDim2.new(0, 16, 0.72, 0))
launcher.Name = "FloatingOpen"
launcher.Visible = false

local crosshair = make("Frame", {
    Name = "Crosshair",
    Size = UDim2.fromOffset(state.crosshairSize, state.crosshairSize),
    Position = UDim2.new(0.5, -state.crosshairSize / 2, 0.5, -state.crosshairSize / 2),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
}, gui)

local function makeCrosshairBar(size, position)
    local bar = make("Frame", {
        Size = size,
        Position = position,
        BackgroundColor3 = YELLOW,
        BorderSizePixel = 0,
    }, crosshair)
    make("UIStroke", {Color = Color3.new(0, 0, 0), Thickness = 1}, bar)
end
makeCrosshairBar(UDim2.fromOffset(2, state.crosshairSize), UDim2.new(0.5, -1, 0, 0))
makeCrosshairBar(UDim2.fromOffset(state.crosshairSize, 2), UDim2.new(0, 0, 0.5, -1))

local function setStatus(message, color)
    if state.alive and statusLabel.Parent then
        statusLabel.Text = "STATUS: " .. message
        statusLabel.TextColor3 = color or GREEN
    end
end

local function equippedTool()
    local character = player.Character
    if not character then return nil end
    return character:FindFirstChildOfClass("Tool")
end

local function findReloadEvent(tool)
    if not tool then return nil end
    local candidate = tool:FindFirstChild("Reload", true)
    if candidate and candidate:IsA("BindableEvent") then
        return candidate
    end
    return nil
end

local function refreshTool()
    if not state.alive then return end
    local tool = equippedTool()
    state.activeTool = tool
    if tool then
        weaponLabel.Text = "WEAPON: " .. tool.Name
        local reloadEvent = findReloadEvent(tool)
        reloadButton.Active = reloadEvent ~= nil
        reloadButton.TextTransparency = reloadEvent and 0 or 0.45
        if reloadEvent then
            setStatus("READY", GREEN)
        else
            setStatus("READY | NO RELOAD HOOK", YELLOW)
        end
    else
        weaponLabel.Text = "WEAPON: NONE"
        reloadButton.Active = false
        reloadButton.TextTransparency = 0.55
        setStatus("NO EQUIPPED TOOL", ORANGE)
    end
end

local function fire()
    if not state.alive then return end
    local tool = equippedTool()
    if not tool then
        setStatus("NO EQUIPPED TOOL", ORANGE)
        return
    end
    local now = os.clock()
    if now - state.lastFire < 0.16 then
        setStatus("COOLDOWN", YELLOW)
        return
    end
    state.lastFire = now
    local ok = pcall(function()
        tool:Activate()
    end)
    if ok then
        setStatus("FIRE SENT", GREEN)
    else
        setStatus("FIRE ERROR", ORANGE)
    end
end

local function reload()
    local tool = equippedTool()
    local event = findReloadEvent(tool)
    if not event then
        setStatus("RELOAD NOT SUPPORTED", YELLOW)
        return
    end
    local ok = pcall(function()
        event:Fire()
    end)
    setStatus(ok and "RELOAD SIGNAL SENT" or "RELOAD ERROR", ok and GREEN or ORANGE)
end

local function setCrosshairSize(value)
    state.crosshairSize = math.clamp(value, 10, 36)
    crosshair.Size = UDim2.fromOffset(state.crosshairSize, state.crosshairSize)
    crosshair.Position = UDim2.new(0.5, -state.crosshairSize / 2, 0.5, -state.crosshairSize / 2)
    for _, child in ipairs(crosshair:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    makeCrosshairBar(UDim2.fromOffset(2, state.crosshairSize), UDim2.new(0.5, -1, 0, 0))
    makeCrosshairBar(UDim2.fromOffset(state.crosshairSize, 2), UDim2.new(0, 0, 0.5, -1))
end

local function clampPanelPosition(x, y)
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
    return UDim2.fromOffset(
        math.clamp(x, 0, math.max(0, viewport.X - panel.AbsoluteSize.X)),
        math.clamp(y, 0, math.max(0, viewport.Y - panel.AbsoluteSize.Y))
    )
end

local dragging = false
local dragInput = nil
local dragStart = nil
local startPosition = nil

track(header.InputBegan:Connect(function(input)
    if state.locked then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragInput = input
        dragStart = input.Position
        startPosition = panel.Position
    end
end))

track(UserInputService.InputChanged:Connect(function(input)
    if not dragging or state.locked or not dragStart or not startPosition then return end
    if input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - dragStart
        panel.Position = clampPanelPosition(startPosition.X.Offset + delta.X, startPosition.Y.Offset + delta.Y)
    end
end))

track(UserInputService.InputEnded:Connect(function(input)
    if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
        dragInput = nil
    end
end))

track(lockButton.Activated:Connect(function()
    state.locked = not state.locked
    lockButton.Text = state.locked and "LOCKED" or "LOCK"
    lockButton.TextColor3 = state.locked and ORANGE or WHITE
    setStatus(state.locked and "POSITION LOCKED" or "POSITION UNLOCKED", YELLOW)
end))

track(minimizeButton.Activated:Connect(function()
    panel.Visible = false
    launcher.Visible = true
    state.minimized = true
end))

track(closeButton.Activated:Connect(function()
    panel.Visible = false
    launcher.Visible = true
    state.minimized = true
end))

track(launcher.Activated:Connect(function()
    panel.Visible = true
    launcher.Visible = false
    state.minimized = false
end))

track(fireButton.Activated:Connect(fire))
track(reloadButton.Activated:Connect(reload))

track(crosshairButton.Activated:Connect(function()
    state.crosshairVisible = not state.crosshairVisible
    crosshair.Visible = state.crosshairVisible
    crosshairButton.Text = state.crosshairVisible and "CROSSHAIR ON" or "CROSSHAIR OFF"
end))

track(smallerButton.Activated:Connect(function()
    setCrosshairSize(state.crosshairSize - 2)
end))
track(largerButton.Activated:Connect(function()
    setCrosshairSize(state.crosshairSize + 2)
end))

track(stopButton.Activated:Connect(function()
    if type(state.Stop) == "function" then state.Stop() end
end))

track(player.CharacterAdded:Connect(function(character)
    task.defer(function()
        if not state.alive then return end
        character:WaitForChild("Humanoid", 8)
        refreshTool()
    end)
end))

track(RunService.Heartbeat:Connect(function()
    if not state.alive then return end
    local tool = equippedTool()
    if tool ~= state.activeTool then refreshTool() end
end))

function state.Stop()
    if not state.alive then return end
    state.alive = false
    disconnectAll()
    if state.gui then
        pcall(function() state.gui:Destroy() end)
        state.gui = nil
    end
    if env[STATE_KEY] == state then env[STATE_KEY] = nil end
end

refreshTool()
setStatus("READY", GREEN)
