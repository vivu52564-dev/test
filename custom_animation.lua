local Players = game:GetService("Players")
local player = Players.LocalPlayer

local PART_IDS = {
	110496664617589,
	90916296030693,
	95582795932509,
	108026096443023,
	133236049565999,
}

local CUSTOM_PACK_DATA = {
	name = "Custom Animation Pack - 42247150176607",
	id = 42247150176607,
	bundledItems = {
		["1"] = {85172099818789},
		["2"] = {124988819613327},
		["3"] = {124242847545277},
		["4"] = {116343198036897},
		["5"] = {82543840872740},
		["6"] = {81130977190069},
		["7"] = {86967055554090}
	}
}

local AnimationCache = {}

local function applyBodyIds(character)
	if not character then return end
	if not character:WaitForChild("Humanoid", 10) then return end

	for _, id in ipairs(PART_IDS) do
		local ok, objects = pcall(function()
			return game:GetObjects("rbxassetid://" .. tostring(id))
		end)

		if ok and objects then
			for _, obj in ipairs(objects) do
				if obj:IsA("CharacterMesh") then
					for _, old in ipairs(character:GetChildren()) do
						if old:IsA("CharacterMesh") and old.BodyPart == obj.BodyPart then
							old:Destroy()
						end
					end
					obj.Parent = character

				elseif obj:IsA("Folder") or obj:IsA("Model") then
					for _, child in ipairs(obj:GetDescendants()) do
						if child:IsA("CharacterMesh") then
							for _, old in ipairs(character:GetChildren()) do
								if old:IsA("CharacterMesh") and old.BodyPart == child.BodyPart then
									old:Destroy()
								end
							end
							child.Parent = character
						elseif child:IsA("MeshPart") then
							local targetPart = character:FindFirstChild(child.Name)
							if targetPart and targetPart:IsA("MeshPart") then
								targetPart:ApplyMesh(child)
							end
						end
					end
				end
			end
		else
			warn("Khong tai duoc ID body:", id)
		end
	end
end

local function resolveAnimationMappings(bundledItems)
	local mappings = {}
	for _, assetIds in pairs(bundledItems or {}) do
		for _, assetId in pairs(assetIds) do
			local success, objects = pcall(function()
				return game:GetObjects("rbxassetid://" .. tostring(assetId))
			end)
			if success and objects then
				local function searchTree(parent, parentPath)
					for _, child in ipairs(parent:GetChildren()) do
						if child:IsA("Animation") then
							local animationPath = parentPath .. "." .. child.Name
							local pathParts = animationPath:split(".")
							local weightVals = {}
							for _, wChild in ipairs(child:GetChildren()) do
								if wChild:IsA("NumberValue") and wChild.Name == "Weight" then
									table.insert(weightVals, wChild.Value)
								end
							end
							table.insert(mappings, {
								category = pathParts[#pathParts - 1],
								name = pathParts[#pathParts],
								animationId = child.AnimationId,
								weights = weightVals
							})
						elseif #child:GetChildren() > 0 then
							searchTree(child, parentPath .. "." .. child.Name)
						end
					end
				end

				for _, obj in ipairs(objects) do
					searchTree(obj, obj.Name)
					obj.Parent = workspace
					task.delay(1, function()
						if obj then obj:Destroy() end
					end)
				end
			end
		end
	end
	return mappings
end

local function applyAnimationToObject(animObj, animId, weights)
	if not animObj or not animObj:IsA("Animation") then return end
	animObj.AnimationId = animId
	if weights ~= nil then
		for _, child in ipairs(animObj:GetChildren()) do
			if child:IsA("NumberValue") and child.Name == "Weight" then
				child:Destroy()
			end
		end
		for _, wVal in ipairs(weights) do
			local w = Instance.new("NumberValue")
			w.Name = "Weight"
			w.Value = wVal
			w.Parent = animObj
		end
	end
end

local function applyAnimation(animationData, targetChar)
	local character = targetChar or player.Character or player.CharacterAdded:Wait()
	local humanoid = character:FindFirstChild("Humanoid") or character:WaitForChild("Humanoid", 5)
	local animate = character:FindFirstChild("Animate") or character:WaitForChild("Animate", 5)
	if not animate or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end

	local bundledItems = animationData.bundledItems
	if not bundledItems then return end

	for _, track in ipairs(humanoid:GetPlayingAnimationTracks()) do
		track:Stop()
	end

	local cacheKey = tostring(animationData.id)
	local mappings = AnimationCache[cacheKey]
	if not mappings or #mappings == 0 then
		mappings = resolveAnimationMappings(bundledItems)
		if #mappings > 0 then
			AnimationCache[cacheKey] = mappings
		end
	end
	if #mappings == 0 then return end

	local mappingMap = {}
	for _, m in ipairs(mappings) do
		if m.category and m.name then
			local cat = m.category:lower()
			if not mappingMap[cat] then
				mappingMap[cat] = { folderName = m.category, items = {} }
			end
			mappingMap[cat].items[m.name:lower()] = m
		end
	end

	for _, data in pairs(mappingMap) do
		local categoryFolder = animate:FindFirstChild(data.folderName)
		if categoryFolder then
			local sourceByName = {}
			for name, m in pairs(data.items) do
				sourceByName[name] = m
			end

			for _, animObj in ipairs(categoryFolder:GetChildren()) do
				if animObj:IsA("Animation") then
					local lowerName = animObj.Name:lower()
					local m = sourceByName[lowerName]
					if m then
						sourceByName[lowerName] = nil
						applyAnimationToObject(animObj, m.animationId, m.weights)
						if animObj.Name ~= m.name then
							animObj.Name = m.name
						end
					else
						animObj:Destroy()
					end
				end
			end

			for _, m in pairs(sourceByName) do
				local animObj = Instance.new("Animation")
				animObj.Name = m.name
				applyAnimationToObject(animObj, m.animationId, m.weights)
				animObj.Parent = categoryFolder
			end
		end
	end

	if humanoid.MoveDirection.Magnitude == 0 then
		animate.Disabled = true
		animate.Disabled = false
	end
end

local handledCharacters = setmetatable({}, { __mode = "k" })

local function onCharacterAdded(character)
	if not character or handledCharacters[character] then return end
	handledCharacters[character] = true

	task.spawn(function()
		character:WaitForChild("Humanoid", 10)
		if not player:HasAppearanceLoaded() then
			player.CharacterAppearanceLoaded:Wait()
		end
		character:WaitForChild("Animate", 10)
		character:WaitForChild("HumanoidRootPart", 10)

		applyBodyIds(character)
		applyAnimation(CUSTOM_PACK_DATA, character)
	end)
end

if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

player.CharacterAdded:Connect(onCharacterAdded)
