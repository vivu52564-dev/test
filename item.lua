local Players = game:GetService("Players")
local player = Players.LocalPlayer

local SHARED_HEAD_OFFSET = CFrame.new(-0.85, 0.7, 0.25)

local FAKE_ACCESSORIES = {
	{
		Name = "FairyAccessory_150381051",
		AssetId = 150381051,
		Color = Color3.fromRGB(245, 225, 255),
		Material = Enum.Material.Neon,
		AttachTo = "Head",
		Offset = SHARED_HEAD_OFFSET
	},
	{
		Name = "ExtraAccessory_128217885",
		AssetId = 128217885,
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.Neon,
		AttachTo = "Head",
		Offset = SHARED_HEAD_OFFSET
	},
	{
		Name = "ExtraAccessory_226189871",
		AssetId = 226189871,
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.Neon,
		AttachTo = "Head",
		Offset = SHARED_HEAD_OFFSET
	},
	{
		Name = "ExtraAccessory_141742418",
		AssetId = 141742418,
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.Neon,
		AttachTo = "Head",
		Offset = SHARED_HEAD_OFFSET
	},
	{
		Name = "HatAccessory_10159600649",
		AssetId = 10159600649,
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.Plastic,
		AttachTo = "Head",
		Offset = CFrame.new(0, 0.7, 0)
	}
}

local function weldParts(part0, part1, cframe)
	part1.CanCollide = false
	part1.CanTouch = false
	part1.CanQuery = false
	part1.Massless = true
	part1.CFrame = cframe

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = part1
end

local function fetchAccessoryAsset(assetId)
	local ok, objects = pcall(function()
		return game:GetObjects("rbxassetid://" .. tostring(assetId))
	end)
	if not ok or type(objects) ~= "table" then return nil end

	for _, obj in ipairs(objects) do
		if obj then
			if obj:IsA("Accessory") then
				return obj
			end
			local found = obj:FindFirstChildWhichIsA("Accessory", true)
			if found then
				return found
			end
		end
	end
	return nil
end

local function resolveTargetPart(character, cfg)
	return character:FindFirstChild(cfg.AttachTo)
		or (cfg.FallbackAttachTo and character:FindFirstChild(cfg.FallbackAttachTo))
		or character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:FindFirstChild("Head")
		or character:FindFirstChild("HumanoidRootPart")
end

local function applySingleAccessory(character, cfg)
	local old = character:FindFirstChild(cfg.Name)
	if old then
		old:Destroy()
	end

	local targetPart = resolveTargetPart(character, cfg)
	if not targetPart or not targetPart:IsA("BasePart") then return end

	local targetCFrame = targetPart.CFrame * (cfg.Offset or CFrame.new())
	local acc = fetchAccessoryAsset(cfg.AssetId)

	if acc then
		acc.Name = cfg.Name
		local handle = acc:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			weldParts(targetPart, handle, targetCFrame)
		end
		acc.Parent = character
		return
	end

	local part = Instance.new("Part")
	part.Name = cfg.Name
	part.Size = Vector3.new(1, 1, 1)
	part.Color = cfg.Color
	part.Material = cfg.Material
	part.Parent = character

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = "rbxassetid://" .. tostring(cfg.AssetId)
	mesh.Scale = Vector3.new(1, 1, 1)
	mesh.Parent = part

	weldParts(targetPart, part, targetCFrame)
end

local function applyAllAccessories(character)
	if not character:WaitForChild("Head", 5) then return end
	for _, cfg in ipairs(FAKE_ACCESSORIES) do
		task.spawn(applySingleAccessory, character, cfg)
	end
end

if player.Character then
	task.spawn(applyAllAccessories, player.Character)
end

player.CharacterAdded:Connect(function(newChar)
	task.spawn(applyAllAccessories, newChar)
end)
