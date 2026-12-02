--!strict

local HitboxDebugVisualizer = {}
HitboxDebugVisualizer.__index = HitboxDebugVisualizer

export type HitboxDebugVisualizer = {
	SetSnapshot: (self: HitboxDebugVisualizer, data: any) -> (),
	Clear: (self: HitboxDebugVisualizer) -> (),
	Destroy: (self: HitboxDebugVisualizer) -> (),
}

type VisualEntry = {parts: {BasePart}}

local COLORS = {
	Box = Color3.fromRGB(80, 180, 255),
	Sphere = Color3.fromRGB(100, 255, 150),
	Capsule = Color3.fromRGB(255, 190, 70),
}

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function makePart(name: string, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.ForceField
	part.Color = color
	part.Transparency = 0.72
	return part
end

local function clampRadius(value: any): number
	if type(value) ~= "number" or not finite(value) then
		return 1
	end
	return math.clamp(value, 0.05, 100)
end

local function clampHeight(value: any, radius: number): number
	if type(value) ~= "number" or not finite(value) then
		return radius * 2
	end
	return math.max(value, radius * 2)
end

local function makeBox(cframe: CFrame, size: Vector3): {BasePart}
	local part = makePart("DebugBox", COLORS.Box)
	part.Shape = Enum.PartType.Block
	part.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	part.CFrame = cframe
	part.Parent = workspace
	return {part}
end

local function makeSphere(cframe: CFrame, radius: number): {BasePart}
	local part = makePart("DebugSphere", COLORS.Sphere)
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * radius * 2
	part.CFrame = cframe
	part.Parent = workspace
	return {part}
end

local function makeCapsule(cframe: CFrame, radius: number, height: number): {BasePart}
	local parts = {}
	local bodyHeight = math.max(height - radius * 2, 0.05)

	local body = makePart("DebugCapsuleBody", COLORS.Capsule)
	body.Shape = Enum.PartType.Cylinder
	body.Size = Vector3.new(radius * 2, bodyHeight, radius * 2)
	body.CFrame = cframe
	body.Parent = workspace
	table.insert(parts, body)

	for name, offset in pairs({
		DebugCapsuleTop = bodyHeight * 0.5,
		DebugCapsuleBottom = -bodyHeight * 0.5,
	}) do
		local cap = makePart(name, COLORS.Capsule)
		cap.Shape = Enum.PartType.Ball
		cap.Size = Vector3.one * radius * 2
		cap.CFrame = cframe * CFrame.new(0, offset, 0)
		cap.Parent = workspace
		table.insert(parts, cap)
	end

	return parts
end

function HitboxDebugVisualizer.new(): HitboxDebugVisualizer
	return setmetatable({
		_entries = {} :: {[string]: VisualEntry},
	}, HitboxDebugVisualizer)
end

function HitboxDebugVisualizer:_clearEntry(id: string)
	local entry = self._entries[id]
	if not entry then return end
	for _, part in entry.parts do
		if part.Parent then part:Destroy() end
	end
	self._entries[id] = nil
end

function HitboxDebugVisualizer:Clear()
	for id in pairs(self._entries) do
		self:_clearEntry(id)
	end
end

function HitboxDebugVisualizer:SetSnapshot(data: any)
	if type(data) ~= "table" then return end
	self:Clear()
	if data.enabled ~= true or type(data.hitboxes) ~= "table" then return end

	for _, hitbox in data.hitboxes do
		if type(hitbox) ~= "table" or type(hitbox.id) ~= "string" or typeof(hitbox.cframe) ~= "CFrame" then
			continue
		end

		local parts: {BasePart}?
		if hitbox.shape == "Sphere" then
			parts = makeSphere(hitbox.cframe, clampRadius(hitbox.radius))
		elseif hitbox.shape == "Capsule" then
			local radius = clampRadius(hitbox.radius)
			parts = makeCapsule(hitbox.cframe, radius, clampHeight(hitbox.height, radius))
		elseif hitbox.shape == "Box" then
			local size = typeof(hitbox.size) == "Vector3" and hitbox.size or Vector3.one
			parts = makeBox(hitbox.cframe, size)
		end

		if parts then
			self._entries[hitbox.id] = {parts = parts}
		end
	end
end

function HitboxDebugVisualizer:Destroy()
	self:Clear()
end

return HitboxDebugVisualizer
