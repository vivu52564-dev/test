local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local HEADLESS_MESH_ID = "rbxassetid://134082579"
local K_MESH_ID = "rbxassetid://101851696"
local K_TEXTURE_ID = "rbxassetid://101851254"
local K_COLOR = Color3.fromRGB(38, 65, 68)

local R15_LEG_SCALE = Vector3.new(0.85, 0.85, 0.85)
local R15_LEG_OFFSET = CFrame.new(0, -0.35, 0)

local function applyHeadless(character)
	local head = character:FindFirstChild("Head") or character:WaitForChild("Head", 5)
	if not head or not head:IsA("BasePart") then return end

	for _, child in ipairs(head:GetChildren()) do
		if child:IsA("Decal") then
			child.Transparency = 1
		end
	end

	local mesh = head:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = HEADLESS_MESH_ID
		mesh.TextureId = ""
		mesh.Scale = Vector3.new(1, 1, 1)
	else
		head.Transparency = 1
	end
end

local function applyKorblox(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
	if not humanoid then return end

	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		local rLeg = character:FindFirstChild("Right Leg") or character:WaitForChild("Right Leg", 5)
		if not rLeg or not rLeg:IsA("BasePart") then return end

		for _, v in ipairs(character:GetChildren()) do
			if v:IsA("CharacterMesh") and v.BodyPart == Enum.BodyPart.RightLeg then
				v:Destroy()
			end
		end

		local mesh = rLeg:FindFirstChild("KorbloxMesh")
		if not mesh then
			mesh = Instance.new("SpecialMesh")
			mesh.Name = "KorbloxMesh"
			mesh.Parent = rLeg
		end
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = K_MESH_ID
		mesh.TextureId = K_TEXTURE_ID
		mesh.Scale = Vector3.new(1, 1, 1)

		rLeg.Color = K_COLOR
		rLeg.Transparency = 0
		rLeg.Material = Enum.Material.Plastic
	else
		local upperLeg = character:FindFirstChild("RightUpperLeg") or character:WaitForChild("RightUpperLeg", 5)
		if not upperLeg or not upperLeg:IsA("BasePart") then return end

		for _, name in ipairs({ "RightUpperLeg", "RightLowerLeg", "RightFoot" }) do
			local p = character:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				p.Transparency = 1
			end
		end

		if not character:FindFirstChild("KorbloxR15Visual") then
			local visual = Instance.new("Part")
			visual.Name = "KorbloxR15Visual"
			visual.Size = Vector3.new(0.8, 1.5, 0.8)
			visual.Color = K_COLOR
			visual.Material = Enum.Material.Plastic
			visual.Transparency = 0
			visual.CanCollide = false
			visual.CanTouch = false
			visual.CanQuery = false
			visual.Massless = true
			visual.Parent = character

			local mesh = Instance.new("SpecialMesh")
			mesh.Name = "KorbloxMesh"
			mesh.MeshType = Enum.MeshType.FileMesh
			mesh.MeshId = K_MESH_ID
			mesh.TextureId = K_TEXTURE_ID
			mesh.Scale = R15_LEG_SCALE
			mesh.Parent = visual

			visual.CFrame = upperLeg.CFrame * R15_LEG_OFFSET

			local weld = Instance.new("WeldConstraint")
			weld.Part0 = upperLeg
			weld.Part1 = visual
			weld.Parent = visual
		end
	end
end

local function activate(character)
	if not character then return end
	task.spawn(applyHeadless, character)
	task.spawn(applyKorblox, character)
end

local currentChar = player.Character or player.CharacterAdded:Wait()
activate(currentChar)

player.CharacterAdded:Connect(activate)

RunService.RenderStepped:Connect(function()
	local char = player.Character
	if not char then return end

	local head = char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local face = head:FindFirstChild("face")
		if face and face:IsA("Decal") then
			face.Transparency = 1
		end
		local mesh = head:FindFirstChildOfClass("SpecialMesh")
		if mesh then
			if mesh.MeshId ~= HEADLESS_MESH_ID then
				mesh.MeshType = Enum.MeshType.FileMesh
				mesh.MeshId = HEADLESS_MESH_ID
				mesh.TextureId = ""
			end
		else
			head.Transparency = 1
		end
	end

	local rLeg = char:FindFirstChild("Right Leg")
	if rLeg and rLeg:IsA("BasePart") then
		if rLeg.Color ~= K_COLOR then
			rLeg.Color = K_COLOR
		end
		rLeg.Transparency = 0
	end

	if char:FindFirstChild("KorbloxR15Visual") then
		for _, name in ipairs({ "RightUpperLeg", "RightLowerLeg", "RightFoot" }) do
			local p = char:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				p.Transparency = 1
			end
		end
	end
end)
