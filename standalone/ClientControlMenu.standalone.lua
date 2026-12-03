--[[
	ClientControlMenu — standalone (Delta / Tablet friendly)
	loadstring(game:HttpGet("https://raw.githubusercontent.com/dailizer33-cloud/Client-test/main/standalone/ClientControlMenu.standalone.lua"))()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
if not player then
	warn("[ClientControlMenu] No LocalPlayer")
	return
end

local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
if not playerGui then
	warn("[ClientControlMenu] No PlayerGui")
	return
end

do
	local old = playerGui:FindFirstChild("ClientControlMenuStandalone")
	if old then
		old:Destroy()
	end
end

local Maid = {}
Maid.__index = Maid
function Maid.new()
	return setmetatable({ _tasks = {} }, Maid)
end
function Maid:GiveTask(taskObject)
	table.insert(self._tasks, taskObject)
	return taskObject
end
function Maid:Destroy()
	for i = #self._tasks, 1, -1 do
		local t = self._tasks[i]
		local ty = typeof(t)
		if ty == "RBXScriptConnection" then
			if t.Connected then
				t:Disconnect()
			end
		elseif ty == "Instance" then
			t:Destroy()
		elseif type(t) == "function" then
			pcall(t)
		end
		self._tasks[i] = nil
	end
end

local maid = Maid.new()

local visualizer = {
	SetSnapshot = function() end,
	Clear = function() end,
	Destroy = function() end,
}
pcall(function()
	local modules = ReplicatedStorage:FindFirstChild("ClientModules")
	local visMod = modules and modules:FindFirstChild("HitboxDebugVisualizer")
	if visMod and visMod:IsA("ModuleScript") then
		local ok, result = pcall(require, visMod)
		if ok and type(result) == "table" and type(result.new) == "function" then
			visualizer = result.new()
		end
	end
end)

local debugRequest = nil
local debugSnapshot = nil
pcall(function()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local req = remotes:FindFirstChild("DebugHitboxRequest")
		local snap = remotes:FindFirstChild("DebugHitboxSnapshot")
		if req and req:IsA("RemoteEvent") then
			debugRequest = req
		end
		if snap and snap:IsA("RemoteEvent") then
			debugSnapshot = snap
		end
	end
end)

local KNOWN_WEAPONS = {
	Blaster = { cooldown = 0.2, damage = 20, maxRange = 300 },
	Rifle = { cooldown = 0.4, damage = 35, maxRange = 500 },
}

local THEME = {
	bg = Color3.fromRGB(22, 24, 30),
	panel = Color3.fromRGB(32, 35, 44),
	header = Color3.fromRGB(40, 44, 56),
	accent = Color3.fromRGB(70, 130, 220),
	success = Color3.fromRGB(45, 150, 90),
	warn = Color3.fromRGB(200, 140, 50),
	danger = Color3.fromRGB(180, 60, 70),
	muted = Color3.fromRGB(140, 145, 160),
	text = Color3.fromRGB(235, 238, 245),
	textDim = Color3.fromRGB(170, 175, 190),
	border = Color3.fromRGB(55, 60, 75),
}

local PAGE = { Dashboard = "Dashboard", Controls = "Controls", Debug = "Debug" }

local isTouch = UserInputService.TouchEnabled
local menuOpen = false
local debugEnabled = false
local debugPending = false
local hitboxCount = 0
local debugAvailable = debugRequest ~= nil and debugSnapshot ~= nil

local gui
local mainFrame
local contentScroll
local pageFrames = {}
local tabButtons = {}
local statusLabel
local debugToggleBtn
local weaponNameLabel
local weaponDetailLabel
local debugStatusLabel
local debugHintLabel
local openHint
local topOpenBtn

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
	return c
end

local function padding(parent, t, b, l, r)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, t)
	p.PaddingBottom = UDim.new(0, b)
	p.PaddingLeft = UDim.new(0, l)
	p.PaddingRight = UDim.new(0, r)
	p.Parent = parent
	return p
end

local function makeLabel(parent, text, size, color, bold)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextWrapped = true
	label.Size = UDim2.new(1, 0, 0, size + 8)
	label.Parent = parent
	return label
end

local function updateWeaponStatus()
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local name = "—"
	local info = "ไม่มี Tool ติดตัว"
	if tool then
		name = tool.Name
		local config = KNOWN_WEAPONS[tool.Name]
		if config then
			info = string.format("Damage %.0f  ·  Cooldown %.2fs  ·  Range %.0f", config.damage, config.cooldown, config.maxRange)
		else
			info = "อาวุธนี้ไม่อยู่ในรายการ Server (จะถูกปฏิเสธ)"
		end
	end
	if weaponNameLabel then
		weaponNameLabel.Text = "อาวุธปัจจุบัน: " .. name
	end
	if weaponDetailLabel then
		weaponDetailLabel.Text = info
	end
end

local function setDebugButtonVisual()
	if not debugToggleBtn then
		return
	end
	if not debugAvailable then
		debugToggleBtn.Text = "Debug Remote ไม่พร้อม"
		debugToggleBtn.BackgroundColor3 = THEME.danger
		debugToggleBtn.Active = false
		debugToggleBtn.AutoButtonColor = false
		if debugStatusLabel then
			debugStatusLabel.Text = "สถานะ: ไม่มี DebugHitboxRequest/Snapshot"
			debugStatusLabel.TextColor3 = THEME.danger
		end
		return
	end
	if debugPending then
		debugToggleBtn.Text = "กำลังตรวจสอบ..."
		debugToggleBtn.BackgroundColor3 = THEME.warn
		debugToggleBtn.Active = false
		debugToggleBtn.AutoButtonColor = false
	elseif debugEnabled then
		debugToggleBtn.Text = "Hitbox Debug: เปิด"
		debugToggleBtn.BackgroundColor3 = THEME.success
		debugToggleBtn.Active = true
		debugToggleBtn.AutoButtonColor = true
	else
		debugToggleBtn.Text = "Hitbox Debug: ปิด"
		debugToggleBtn.BackgroundColor3 = Color3.fromRGB(70, 74, 88)
		debugToggleBtn.Active = true
		debugToggleBtn.AutoButtonColor = true
	end
	if debugStatusLabel then
		if debugPending then
			debugStatusLabel.Text = "สถานะ: รอการตอบกลับจาก Server"
			debugStatusLabel.TextColor3 = THEME.warn
		elseif debugEnabled then
			debugStatusLabel.Text = string.format("สถานะ: เปิด (hitboxes: %d)", hitboxCount)
			debugStatusLabel.TextColor3 = THEME.success
		else
			debugStatusLabel.Text = "สถานะ: ปิด"
			debugStatusLabel.TextColor3 = THEME.textDim
		end
	end
end

local function showPage(name)
	for pageName, frame in pairs(pageFrames) do
		frame.Visible = pageName == name
	end
	for pageName, btn in pairs(tabButtons) do
		if pageName == name then
			btn.BackgroundColor3 = THEME.accent
			btn.TextColor3 = THEME.text
		else
			btn.BackgroundColor3 = THEME.panel
			btn.TextColor3 = THEME.textDim
		end
	end
	if contentScroll then
		contentScroll.CanvasPosition = Vector2.zero
	end
end

local function setMenuOpen(open)
	menuOpen = open
	if mainFrame then
		mainFrame.Visible = open
	end
	if statusLabel then
		statusLabel.Text = open and "เมนูเปิด" or "เมนูปิด — แตะปุ่มเปิดเมนู"
	end
	if topOpenBtn then
		topOpenBtn.Text = open and "ปิดเมนู" or "เปิดเมนู Controls"
		topOpenBtn.BackgroundColor3 = open and THEME.danger or THEME.accent
	end
	if openHint then
		openHint.Text = open and "ปิด (M)" or "เมนู (M)"
	end
end

local function requestDebugToggle()
	if not debugAvailable or not debugRequest or debugPending then
		return
	end
	debugPending = true
	setDebugButtonVisual()
	pcall(function()
		debugRequest:FireServer(not debugEnabled)
	end)
	task.delay(3, function()
		if debugPending then
			debugPending = false
			setDebugButtonVisual()
			if debugHintLabel then
				debugHintLabel.Text = "หมดเวลารอ Server — สิทธิ์อาจไม่ผ่าน หรือยังไม่มี DebugHitbox.server"
				debugHintLabel.TextColor3 = THEME.danger
			end
		end
	end)
end

local function getInset()
	local ok, top = pcall(function()
		return GuiService:GetGuiInset()
	end)
	if ok and top then
		return top
	end
	return Vector2.new(0, 36)
end

local function buildUI()
	gui = Instance.new("ScreenGui")
	gui.Name = "ClientControlMenuStandalone"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 1000
	gui.IgnoreGuiInset = true
	gui.Parent = playerGui
	maid:GiveTask(gui)

	local inset = getInset()
	local topPad = math.max(inset.Y, 24) + 8

	topOpenBtn = Instance.new("TextButton")
	topOpenBtn.Name = "TabletOpenButton"
	topOpenBtn.Size = UDim2.new(0, 220, 0, 52)
	topOpenBtn.Position = UDim2.new(0.5, -110, 0, topPad)
	topOpenBtn.BackgroundColor3 = THEME.accent
	topOpenBtn.TextColor3 = THEME.text
	topOpenBtn.TextSize = 18
	topOpenBtn.Font = Enum.Font.GothamBold
	topOpenBtn.Text = "เปิดเมนู Controls"
	topOpenBtn.AutoButtonColor = true
	topOpenBtn.ZIndex = 20
	topOpenBtn.Parent = gui
	corner(topOpenBtn, 12)
	local topStroke = Instance.new("UIStroke")
	topStroke.Color = Color3.fromRGB(255, 255, 255)
	topStroke.Thickness = 1.5
	topStroke.Transparency = 0.4
	topStroke.Parent = topOpenBtn
	maid:GiveTask(topOpenBtn.Activated:Connect(function()
		setMenuOpen(not menuOpen)
	end))

	openHint = Instance.new("TextButton")
	openHint.Name = "OpenHint"
	openHint.Size = UDim2.fromOffset(140, 44)
	openHint.Position = UDim2.new(1, -152, 1, -60)
	openHint.BackgroundColor3 = THEME.header
	openHint.TextColor3 = THEME.text
	openHint.TextSize = 15
	openHint.Font = Enum.Font.GothamSemibold
	openHint.Text = "เมนู (M)"
	openHint.ZIndex = 20
	openHint.Parent = gui
	corner(openHint, 10)
	maid:GiveTask(openHint.Activated:Connect(function()
		setMenuOpen(not menuOpen)
	end))

	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
	local panelW = math.clamp(math.floor(vp.X * 0.88), 300, 400)
	local panelH = math.clamp(math.floor(vp.Y * 0.72), 360, 520)

	mainFrame = Instance.new("Frame")
	mainFrame.Name = "Main"
	mainFrame.Size = UDim2.fromOffset(panelW, panelH)
	mainFrame.Position = UDim2.new(0.5, -math.floor(panelW / 2), 0.5, -math.floor(panelH / 2) + 10)
	mainFrame.BackgroundColor3 = THEME.bg
	mainFrame.BorderSizePixel = 0
	mainFrame.Visible = false
	mainFrame.ZIndex = 10
	mainFrame.Parent = gui
	corner(mainFrame, 14)

	local stroke = Instance.new("UIStroke")
	stroke.Color = THEME.border
	stroke.Thickness = 1.5
	stroke.Parent = mainFrame

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 52)
	header.BackgroundColor3 = THEME.header
	header.BorderSizePixel = 0
	header.Parent = mainFrame
	corner(header, 14)

	local headerCover = Instance.new("Frame")
	headerCover.Size = UDim2.new(1, 0, 0, 16)
	headerCover.Position = UDim2.new(0, 0, 1, -16)
	headerCover.BackgroundColor3 = THEME.header
	headerCover.BorderSizePixel = 0
	headerCover.Parent = header

	local title = makeLabel(header, "Client Controls", 18, THEME.text, true)
	title.Position = UDim2.fromOffset(16, 14)
	title.Size = UDim2.new(1, -70, 0, 26)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(40, 40)
	closeBtn.Position = UDim2.new(1, -48, 0, 6)
	closeBtn.BackgroundColor3 = Color3.fromRGB(55, 58, 70)
	closeBtn.Text = "X"
	closeBtn.TextColor3 = THEME.text
	closeBtn.TextSize = 18
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Parent = header
	corner(closeBtn, 8)
	maid:GiveTask(closeBtn.Activated:Connect(function()
		setMenuOpen(false)
	end))

	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -16, 0, 40)
	tabBar.Position = UDim2.fromOffset(8, 60)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = mainFrame

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabBar

	local function makeTab(name)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0, math.floor((panelW - 28) / 3) - 4, 1, 0)
		btn.BackgroundColor3 = THEME.panel
		btn.Text = name
		btn.TextColor3 = THEME.textDim
		btn.TextSize = 14
		btn.Font = Enum.Font.GothamSemibold
		btn.Parent = tabBar
		corner(btn, 8)
		tabButtons[name] = btn
		maid:GiveTask(btn.Activated:Connect(function()
			showPage(name)
		end))
	end
	makeTab(PAGE.Dashboard)
	makeTab(PAGE.Controls)
	makeTab(PAGE.Debug)

	contentScroll = Instance.new("ScrollingFrame")
	contentScroll.Size = UDim2.new(1, -16, 1, -118)
	contentScroll.Position = UDim2.fromOffset(8, 108)
	contentScroll.BackgroundTransparency = 1
	contentScroll.BorderSizePixel = 0
	contentScroll.ScrollBarThickness = 6
	contentScroll.ScrollBarImageColor3 = THEME.muted
	contentScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	contentScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	contentScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	contentScroll.Active = true
	contentScroll.ScrollingEnabled = true
	contentScroll.Parent = mainFrame
	padding(contentScroll, 4, 16, 0, 4)

	local function makePage(name)
		local page = Instance.new("Frame")
		page.Name = name
		page.Size = UDim2.new(1, 0, 0, 0)
		page.AutomaticSize = Enum.AutomaticSize.Y
		page.BackgroundTransparency = 1
		page.Visible = false
		page.Parent = contentScroll
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 10)
		layout.Parent = page
		pageFrames[name] = page
		return page
	end

	local dash = makePage(PAGE.Dashboard)
	makeLabel(dash, "ภาพรวม", 16, THEME.text, true)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = THEME.panel
	card.BorderSizePixel = 0
	card.Parent = dash
	corner(card, 8)
	padding(card, 12, 12, 12, 12)
	local cardLayout = Instance.new("UIListLayout")
	cardLayout.Padding = UDim.new(0, 6)
	cardLayout.Parent = card
	weaponNameLabel = makeLabel(card, "อาวุธปัจจุบัน: —", 15, THEME.text, true)
	weaponDetailLabel = makeLabel(card, "ไม่มี Tool ติดตัว", 13, THEME.textDim, false)
	statusLabel = makeLabel(card, "เมนูปิด — แตะปุ่มเปิดเมนู", 13, THEME.muted, false)
	local mode = makeLabel(card, debugAvailable and "โหมด: เชื่อม Debug Remote แล้ว" or "โหมด: Standalone (ไม่มี Debug Remote)", 12, THEME.muted, false)
	mode.TextColor3 = debugAvailable and THEME.success or THEME.warn
	makeLabel(card, isTouch and "อุปกรณ์: Touch / Tablet" or "อุปกรณ์: ไม่ใช่ Touch", 12, THEME.muted, false)

	makeLabel(dash, "หมายเหตุ", 14, THEME.text, true)
	local note = makeLabel(dash, "แตะปุ่มฟ้าด้านบนหรือปุ่มมุมขวาล่างเพื่อเปิด/ปิด เนื้อหาเลื่อนได้ด้วยนิ้ว", 12, THEME.textDim, false)
	note.Size = UDim2.new(1, 0, 0, 48)

	local controls = makePage(PAGE.Controls)
	makeLabel(controls, "การควบคุม", 16, THEME.text, true)
	local cCard = Instance.new("Frame")
	cCard.Size = UDim2.new(1, 0, 0, 0)
	cCard.AutomaticSize = Enum.AutomaticSize.Y
	cCard.BackgroundColor3 = THEME.panel
	cCard.BorderSizePixel = 0
	cCard.Parent = controls
	corner(cCard, 8)
	padding(cCard, 12, 12, 12, 12)
	local cLayout = Instance.new("UIListLayout")
	cLayout.Padding = UDim.new(0, 8)
	cLayout.Parent = cCard
	makeLabel(cCard, "• ปุ่มฟ้าด้านบน = เปิด/ปิดเมนู (แนะนำบนแท็บเล็ต)", 13, THEME.text, false)
	makeLabel(cCard, "• ปุ่มมุมขวาล่าง = ทางเลือกสำรอง", 13, THEME.text, false)
	makeLabel(cCard, "• คีย์ M ใช้ได้เมื่อมีคีย์บอร์ด", 13, THEME.text, false)
	makeLabel(cCard, "• Dashboard แสดง Tool ที่ถืออยู่จริง", 13, THEME.text, false)
	makeLabel(cCard, "• Debug ใช้ได้เมื่อมี Remote + Admin ฝั่ง Server", 13, THEME.text, false)

	local debugPage = makePage(PAGE.Debug)
	makeLabel(debugPage, "เครื่องมือ Debug", 16, THEME.text, true)
	local dCard = Instance.new("Frame")
	dCard.Size = UDim2.new(1, 0, 0, 0)
	dCard.AutomaticSize = Enum.AutomaticSize.Y
	dCard.BackgroundColor3 = THEME.panel
	dCard.BorderSizePixel = 0
	dCard.Parent = debugPage
	corner(dCard, 8)
	padding(dCard, 12, 12, 12, 12)
	local dLayout = Instance.new("UIListLayout")
	dLayout.Padding = UDim.new(0, 10)
	dLayout.Parent = dCard
	debugStatusLabel = makeLabel(dCard, "สถานะ: ปิด", 14, THEME.textDim, true)
	debugToggleBtn = Instance.new("TextButton")
	debugToggleBtn.Size = UDim2.new(1, 0, 0, 48)
	debugToggleBtn.BackgroundColor3 = Color3.fromRGB(70, 74, 88)
	debugToggleBtn.Text = "Hitbox Debug: ปิด"
	debugToggleBtn.TextColor3 = THEME.text
	debugToggleBtn.TextSize = 16
	debugToggleBtn.Font = Enum.Font.GothamSemibold
	debugToggleBtn.Parent = dCard
	corner(debugToggleBtn, 10)
	maid:GiveTask(debugToggleBtn.Activated:Connect(requestDebugToggle))
	debugHintLabel = makeLabel(dCard, debugAvailable and "รอ snapshot จาก Server เท่านั้น" or "ยังไม่พบ Remotes.DebugHitbox* — ใช้เมนูดูสถานะอาวุธได้ตามปกติ", 12, THEME.muted, false)
	debugHintLabel.Size = UDim2.new(1, 0, 0, 48)

	showPage(PAGE.Dashboard)
	setDebugButtonVisual()
	updateWeaponStatus()

	if isTouch then
		setMenuOpen(true)
	else
		setMenuOpen(false)
	end
end

local function bindCharacter(character)
	updateWeaponStatus()
	maid:GiveTask(character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			updateWeaponStatus()
		end
	end))
	maid:GiveTask(character.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then
			updateWeaponStatus()
		end
	end))
end

if debugSnapshot then
	maid:GiveTask(debugSnapshot.OnClientEvent:Connect(function(data)
		if type(data) ~= "table" then
			return
		end
		debugPending = false
		debugEnabled = data.enabled == true
		hitboxCount = type(data.hitboxes) == "table" and #data.hitboxes or 0
		setDebugButtonVisual()
		if debugHintLabel then
			debugHintLabel.Text = debugEnabled and "ได้รับ snapshot จาก Server แล้ว" or "Server ยืนยันสถานะปิด (หรือไม่มีสิทธิ์ Admin)"
			debugHintLabel.TextColor3 = debugEnabled and THEME.success or THEME.muted
		end
		pcall(function()
			visualizer:SetSnapshot(data)
		end)
	end))
end

maid:GiveTask(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.M then
		setMenuOpen(not menuOpen)
	end
end))

if player.Character then
	bindCharacter(player.Character)
end
maid:GiveTask(player.CharacterAdded:Connect(bindCharacter))

local okBuild, buildErr = pcall(buildUI)
if not okBuild then
	warn("[ClientControlMenu] buildUI failed:", buildErr)
	return
end

print("[ClientControlMenu] ready | Touch=", isTouch, "| DebugRemote=", debugAvailable)
print("[ClientControlMenu] บนแท็บเล็ต: แตะปุ่มฟ้าด้านบน หรือเมนูเปิดให้อัตโนมัติแล้ว")
