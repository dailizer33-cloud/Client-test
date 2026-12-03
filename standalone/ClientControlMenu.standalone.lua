--!strict
--[[
	ClientControlMenu — standalone (รันบน Roblox โดยตรง)
	วางเป็น LocalScript ใน StarterPlayerScripts หรือรันผ่าน loadstring

	- ไม่บังคับ Rojo / ClientModules
	- เมนู Dashboard / Controls / Debug ใช้งานได้ทันที
	- Debug เชื่อม Remote ถ้ามี (DebugHitboxRequest / DebugHitboxSnapshot)
	- ถ้าไม่มี Server debug จะแจ้งในหน้า Debug โดยไม่ค้าง WaitForChild
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
if not player then
	return
end
local playerGui = player:WaitForChild("PlayerGui")

-- Minimal Maid (embedded)
local Maid = {}
Maid.__index = Maid
function Maid.new()
	return setmetatable({ _tasks = {} }, Maid)
end
function Maid:GiveTask(taskObject: any)
	table.insert(self._tasks, taskObject)
	return taskObject
end
function Maid:Destroy()
	for i = #self._tasks, 1, -1 do
		local t = self._tasks[i]
		if typeof(t) == "RBXScriptConnection" then
			if t.Connected then
				t:Disconnect()
			end
		elseif typeof(t) == "Instance" then
			t:Destroy()
		elseif type(t) == "function" then
			t()
		end
		self._tasks[i] = nil
	end
end

-- Optional visualizer (no-op if module missing)
local visualizer = {
	SetSnapshot = function(_self: any, _data: any) end,
	Clear = function(_self: any) end,
	Destroy = function(_self: any) end,
}
do
	local modules = ReplicatedStorage:FindFirstChild("ClientModules")
	local visMod = modules and modules:FindFirstChild("HitboxDebugVisualizer")
	if visMod and visMod:IsA("ModuleScript") then
		local ok, result = pcall(require, visMod)
		if ok and type(result) == "table" and type(result.new) == "function" then
			visualizer = result.new()
		end
	end
end

-- Optional debug remotes (do not block)
local debugRequest: RemoteEvent? = nil
local debugSnapshot: RemoteEvent? = nil
do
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
end

local KNOWN_WEAPONS: {[string]: {cooldown: number, damage: number, maxRange: number}} = {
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

local maid = Maid.new()
local menuOpen = false
local debugEnabled = false
local debugPending = false
local hitboxCount = 0
local debugAvailable = debugRequest ~= nil and debugSnapshot ~= nil

local gui: ScreenGui
local mainFrame: Frame
local contentScroll: ScrollingFrame
local pageFrames: {[string]: Frame} = {}
local tabButtons: {[string]: TextButton} = {}
local statusLabel: TextLabel
local debugToggleBtn: TextButton
local weaponNameLabel: TextLabel
local weaponDetailLabel: TextLabel
local debugStatusLabel: TextLabel
local debugHintLabel: TextLabel

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
end

local function padding(parent: Instance, t: number, b: number, l: number, r: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, t)
	p.PaddingBottom = UDim.new(0, b)
	p.PaddingLeft = UDim.new(0, l)
	p.PaddingRight = UDim.new(0, r)
	p.Parent = parent
end

local function makeLabel(parent: Instance, text: string, size: number, color: Color3, bold: boolean?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextWrapped = true
	label.Size = UDim2.new(1, 0, 0, size + 6)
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

local function showPage(name: string)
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

local function setMenuOpen(open: boolean)
	menuOpen = open
	if mainFrame then
		mainFrame.Visible = open
	end
	if statusLabel then
		statusLabel.Text = open and "เมนูเปิด (กด M เพื่อปิด)" or "เมนูปิด (กด M เพื่อเปิด)"
	end
end

local function requestDebugToggle()
	if not debugAvailable or not debugRequest or debugPending then
		return
	end
	debugPending = true
	setDebugButtonVisual()
	debugRequest:FireServer(not debugEnabled)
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

local function buildUI()
	local existing = playerGui:FindFirstChild("ClientControlMenuStandalone")
	if existing then
		existing:Destroy()
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "ClientControlMenuStandalone"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 120
	gui.Parent = playerGui
	maid:GiveTask(gui)

	local openHint = Instance.new("TextButton")
	openHint.Name = "OpenHint"
	openHint.Size = UDim2.fromOffset(160, 36)
	openHint.Position = UDim2.new(1, -176, 1, -52)
	openHint.BackgroundColor3 = THEME.header
	openHint.TextColor3 = THEME.text
	openHint.TextSize = 14
	openHint.Font = Enum.Font.GothamSemibold
	openHint.Text = "เมนู (M)"
	openHint.Parent = gui
	corner(openHint, 8)
	maid:GiveTask(openHint.Activated:Connect(function()
		setMenuOpen(not menuOpen)
	end))

	mainFrame = Instance.new("Frame")
	mainFrame.Name = "Main"
	mainFrame.Size = UDim2.fromOffset(340, 420)
	mainFrame.Position = UDim2.new(0.5, -170, 0.5, -210)
	mainFrame.BackgroundColor3 = THEME.bg
	mainFrame.BorderSizePixel = 0
	mainFrame.Visible = false
	mainFrame.Parent = gui
	corner(mainFrame, 12)

	local stroke = Instance.new("UIStroke")
	stroke.Color = THEME.border
	stroke.Thickness = 1
	stroke.Parent = mainFrame

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundColor3 = THEME.header
	header.BorderSizePixel = 0
	header.Parent = mainFrame
	corner(header, 12)

	local headerCover = Instance.new("Frame")
	headerCover.Size = UDim2.new(1, 0, 0, 14)
	headerCover.Position = UDim2.new(0, 0, 1, -14)
	headerCover.BackgroundColor3 = THEME.header
	headerCover.BorderSizePixel = 0
	headerCover.Parent = header

	local title = makeLabel(header, "Client Controls (Standalone)", 16, THEME.text, true)
	title.Position = UDim2.fromOffset(16, 12)
	title.Size = UDim2.new(1, -60, 0, 24)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.Position = UDim2.new(1, -40, 0, 8)
	closeBtn.BackgroundColor3 = Color3.fromRGB(55, 58, 70)
	closeBtn.Text = "✕"
	closeBtn.TextColor3 = THEME.text
	closeBtn.TextSize = 16
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Parent = header
	corner(closeBtn, 6)
	maid:GiveTask(closeBtn.Activated:Connect(function()
		setMenuOpen(false)
	end))

	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -16, 0, 36)
	tabBar.Position = UDim2.fromOffset(8, 56)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = mainFrame

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabBar

	local function makeTab(name: string)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0, 100, 1, 0)
		btn.BackgroundColor3 = THEME.panel
		btn.Text = name
		btn.TextColor3 = THEME.textDim
		btn.TextSize = 13
		btn.Font = Enum.Font.GothamSemibold
		btn.Parent = tabBar
		corner(btn, 6)
		tabButtons[name] = btn
		maid:GiveTask(btn.Activated:Connect(function()
			showPage(name)
		end))
	end
	makeTab(PAGE.Dashboard)
	makeTab(PAGE.Controls)
	makeTab(PAGE.Debug)

	contentScroll = Instance.new("ScrollingFrame")
	contentScroll.Size = UDim2.new(1, -16, 1, -110)
	contentScroll.Position = UDim2.fromOffset(8, 98)
	contentScroll.BackgroundTransparency = 1
	contentScroll.BorderSizePixel = 0
	contentScroll.ScrollBarThickness = 4
	contentScroll.ScrollBarImageColor3 = THEME.muted
	contentScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	contentScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	contentScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	contentScroll.Parent = mainFrame
	padding(contentScroll, 4, 12, 0, 4)

	local function makePage(name: string): Frame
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
	statusLabel = makeLabel(card, "เมนูปิด (กด M เพื่อเปิด)", 13, THEME.muted, false)
	local mode = makeLabel(card, debugAvailable and "โหมด: เชื่อม Debug Remote แล้ว" or "โหมด: Standalone (ไม่มี Debug Remote)", 12, THEME.muted, false)
	mode.TextColor3 = debugAvailable and THEME.success or THEME.warn

	makeLabel(dash, "หมายเหตุ", 14, THEME.text, true)
	local note = makeLabel(dash, "ไฟล์นี้รันแยกจาก Rojo ได้ เมนูและสถานะอาวุธใช้ได้ทันที ส่วน Hitbox Debug ต้องมี Server สร้าง Remote", 12, THEME.textDim, false)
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
	makeLabel(cCard, "• กด M หรือปุ่มมุมขวาล่างเพื่อเปิด/ปิด", 13, THEME.text, false)
	makeLabel(cCard, "• Dashboard แสดง Tool ที่ถืออยู่จริง", 13, THEME.text, false)
	makeLabel(cCard, "• Debug ทำงานเมื่อมี Remote + Admin ฝั่ง Server", 13, THEME.text, false)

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
	debugToggleBtn.Size = UDim2.new(1, 0, 0, 40)
	debugToggleBtn.BackgroundColor3 = Color3.fromRGB(70, 74, 88)
	debugToggleBtn.Text = "Hitbox Debug: ปิด"
	debugToggleBtn.TextColor3 = THEME.text
	debugToggleBtn.TextSize = 15
	debugToggleBtn.Font = Enum.Font.GothamSemibold
	debugToggleBtn.Parent = dCard
	corner(debugToggleBtn, 8)
	maid:GiveTask(debugToggleBtn.Activated:Connect(requestDebugToggle))
	debugHintLabel = makeLabel(dCard, debugAvailable and "รอ snapshot จาก Server เท่านั้น" or "ยังไม่พบ Remotes.DebugHitbox* — วาง DebugHitbox.server.lua เพื่อเปิดใช้", 12, THEME.muted, false)
	debugHintLabel.Size = UDim2.new(1, 0, 0, 48)

	showPage(PAGE.Dashboard)
	setDebugButtonVisual()
	updateWeaponStatus()
end

local function bindCharacter(character: Model)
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
	maid:GiveTask(debugSnapshot.OnClientEvent:Connect(function(data: any)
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
		visualizer:SetSnapshot(data)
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

buildUI()
setMenuOpen(false)

local host = script
if typeof(host) == "Instance" then
	maid:GiveTask(host.Destroying:Connect(function()
		visualizer:Destroy()
		maid:Destroy()
	end))
end

print("[ClientControlMenu Standalone] ready — กด M เพื่อเปิดเมนู")
