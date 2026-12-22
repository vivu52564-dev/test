local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local function getUiParent()
	if type(gethui) == "function" then
		local ok, res = pcall(gethui)
		if ok and typeof(res) == "Instance" then return res end
	end
	return PlayerGui
end

local uiParent = getUiParent()
for _, parent in ipairs({ PlayerGui, uiParent }) do
	pcall(function()
		local old = parent and parent:FindFirstChild("EvadeSafeMobile")
		if old then old:Destroy() end
	end)
end

local CONFIG_FOLDER = "Workspace"
local CONFIG_FILE = CONFIG_FOLDER .. "/EvadeSafeMobile_config.json"
local LEGACY_CONFIG_FILE = "EvadeSafeMobile_config.json"

local AFK_PLATFORM_POSITIONS = {
	Vector3.new(0, 1000, 0),
	Vector3.new(600, 1000, 600),
}
local AFK_PLATFORM_SIZE = Vector3.new(120, 2, 120)
local AFK_PLATFORM_COLOR = Color3.fromRGB(163, 162, 165) -- Xam mac dinh Roblox
local AFK_PLATFORM_MATERIAL = Enum.Material.SmoothPlastic
local DODGE_DISTANCE = 35
local DODGE_COOLDOWN = 0.45
local ELF_SLIDE_RANGE = 3.2
local ELF_SLIDE_SPEED = 4.2
local ELF_RUN_SPEED = 34
local PER_ITEM_TIMEOUT = 6
local PER_ELF_TIMEOUT = 12
local TICKET_ROOT_NAME = "Tickets"

local VirtualInputManager = nil
pcall(function() VirtualInputManager = game:GetService("VirtualInputManager") end)
local isHoldingElfW = false

local AfkFarmEnabled, AutoItemEnabled, AutoElfEnabled, AntiNextbotEnabled = false, false, false, false
local elfArming, afkPendingStart, savedAfkState = false, false, false
local afkPlatforms, afkTeleportedOnce, isStartingAfk = {}, false, false
local activePlatformIndex = 1
local activeTarget, activeElf = nil, nil
local skippedTargets, skippedElves = {}, {}
local lastDodgeTime = 0
local dodgeActive = false

local function getFallbackStore()
	local env = (type(getgenv) == "function") and getgenv() or _G
	env.__EvadeSafeMobileConfig = env.__EvadeSafeMobileConfig or {}
	return env.__EvadeSafeMobileConfig
end

local function ensureConfigFolder()
	if type(makefolder) == "function" then
		pcall(function()
			if type(isfolder) == "function" then
				if not isfolder(CONFIG_FOLDER) then makefolder(CONFIG_FOLDER) end
			else
				makefolder(CONFIG_FOLDER)
			end
		end)
	end
end

local function readJsonFile(path)
	if type(isfile) == "function" and type(readfile) == "function" then
		local ok, decoded = pcall(function()
			if not isfile(path) then return nil end
			return HttpService:JSONDecode(readfile(path))
		end)
		if ok and type(decoded) == "table" then return decoded end
	end
	return nil
end

local function writeConfigPayload(payload)
	local encoded = HttpService:JSONEncode(payload)
	ensureConfigFolder()
	if type(writefile) == "function" then
		local wrote = pcall(function() writefile(CONFIG_FILE, encoded) end)
		if not wrote then
			pcall(function() writefile(LEGACY_CONFIG_FILE, encoded) end)
		end
	end
end

local function loadSavedConfig()
	local data = readJsonFile(CONFIG_FILE) or readJsonFile(LEGACY_CONFIG_FILE)
	if type(data) ~= "table" then
		data = getFallbackStore()
	end
	AfkFarmEnabled = data.afk == true
	AutoItemEnabled = data.token == true
	AutoElfEnabled = data.elf == true
	AntiNextbotEnabled = data.antiNextbot == true
	if type(data.platformIndex) == "number" and AFK_PLATFORM_POSITIONS[data.platformIndex] then
		activePlatformIndex = data.platformIndex
	end
	savedAfkState = AfkFarmEnabled

	if type(isfile) ~= "function" or (not isfile(CONFIG_FILE) and not isfile(LEGACY_CONFIG_FILE)) then
		writeConfigPayload({
			afk = AfkFarmEnabled,
			token = AutoItemEnabled,
			elf = AutoElfEnabled,
			antiNextbot = AntiNextbotEnabled,
			platformIndex = activePlatformIndex,
		})
	end
end

local function saveConfig()
	local payload = {
		afk = AfkFarmEnabled,
		token = AutoItemEnabled,
		elf = AutoElfEnabled,
		antiNextbot = AntiNextbotEnabled,
		platformIndex = activePlatformIndex,
	}
	local store = getFallbackStore()
	store.afk, store.token, store.elf, store.antiNextbot, store.platformIndex =
		payload.afk, payload.token, payload.elf, payload.antiNextbot, payload.platformIndex
	writeConfigPayload(payload)
end

loadSavedConfig()

local THEME = {
	bg = Color3.fromRGB(16, 19, 27),
	cardOff = Color3.fromRGB(27, 31, 43),
	cardOn = Color3.fromRGB(20, 56, 44),
	border = Color3.fromRGB(58, 72, 102),
	accent = Color3.fromRGB(88, 166, 255),
	accentDim = Color3.fromRGB(115, 126, 152),
	on = Color3.fromRGB(64, 214, 134),
	off = Color3.fromRGB(235, 87, 87),
	text = Color3.fromRGB(240, 244, 252),
}

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "EvadeSafeMobile"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 500
ScreenGui.Parent = uiParent

local ToggleMenuBtn = Instance.new("TextButton")
ToggleMenuBtn.Size = UDim2.fromOffset(46, 46)
ToggleMenuBtn.Position = UDim2.fromOffset(16, 190)
ToggleMenuBtn.BackgroundColor3 = THEME.bg
ToggleMenuBtn.Text = "HUB"
ToggleMenuBtn.TextColor3 = THEME.text
ToggleMenuBtn.Font = Enum.Font.GothamBold
ToggleMenuBtn.TextSize = 11
ToggleMenuBtn.Active = true
ToggleMenuBtn.Parent = ScreenGui
Instance.new("UICorner", ToggleMenuBtn).CornerRadius = UDim.new(1, 0)
local btnStroke = Instance.new("UIStroke", ToggleMenuBtn)
btnStroke.Color = THEME.accent
btnStroke.Thickness = 1.6

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.fromOffset(228, 250)
MainFrame.Position = UDim2.fromOffset(74, 190)
MainFrame.BackgroundColor3 = THEME.bg
MainFrame.ClipsDescendants = true
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 14)
local mainStroke = Instance.new("UIStroke", MainFrame)
mainStroke.Color = THEME.border
mainStroke.Thickness = 1.2

local Title = Instance.new("TextLabel", MainFrame)
Title.Size = UDim2.new(1, -24, 0, 38)
Title.Position = UDim2.fromOffset(14, 0)
Title.Text = "faim token ( evade )"
Title.TextColor3 = THEME.text
Title.BackgroundTransparency = 1
Title.Font = Enum.Font.GothamBold
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left

local function makeSwitchCard(y, label)
	local card = Instance.new("TextButton", MainFrame)
	card.Size = UDim2.new(1, -24, 0, 38)
	card.Position = UDim2.fromOffset(12, y)
	card.BackgroundColor3 = THEME.cardOff
	card.Text = ""
	card.AutoButtonColor = false
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)
	local stroke = Instance.new("UIStroke", card)
	stroke.Color = THEME.border
	stroke.Thickness = 1

	local dot = Instance.new("Frame", card)
	dot.Size = UDim2.fromOffset(8, 8)
	dot.Position = UDim2.new(0, 12, 0.5, -4)
	dot.BackgroundColor3 = THEME.off
	dot.BorderSizePixel = 0
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

	local lbl = Instance.new("TextLabel", card)
	lbl.Size = UDim2.new(1, -96, 1, 0)
	lbl.Position = UDim2.fromOffset(28, 0)
	lbl.Text = label
	lbl.TextColor3 = THEME.text
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left

	local pill = Instance.new("TextLabel", card)
	pill.Size = UDim2.fromOffset(48, 22)
	pill.Position = UDim2.new(1, -58, 0.5, -11)
	pill.Text = "OFF"
	pill.TextColor3 = THEME.off
	pill.BackgroundColor3 = Color3.fromRGB(20, 23, 33)
	pill.Font = Enum.Font.GothamBold
	pill.TextSize = 10
	Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)

	return card, { dot = dot, pill = pill, stroke = stroke }
end

local AfkFarmBtn, afkUi = makeSwitchCard(48, "AFK FARM")
local AutoItemBtn, itemUi = makeSwitchCard(92, "AUTO TOKEN")
local AutoElfBtn, elfUi = makeSwitchCard(136, "AUTO CAUGHT BOT")
local AntiNextbotBtn, antiNbUi = makeSwitchCard(180, "ANTI NEXTBOT")

local MadeLabel = Instance.new("TextLabel", MainFrame)
MadeLabel.Size = UDim2.new(1, -24, 0, 16)
MadeLabel.Position = UDim2.fromOffset(12, 226)
MadeLabel.Text = "made:vivu52564"
MadeLabel.TextColor3 = THEME.accentDim
MadeLabel.BackgroundTransparency = 1
MadeLabel.Font = Enum.Font.Gotham
MadeLabel.TextSize = 10

local function paintCard(card, ui, on)
	card.BackgroundColor3 = on and THEME.cardOn or THEME.cardOff
	ui.dot.BackgroundColor3 = on and THEME.on or THEME.off
	ui.pill.Text = on and "ON" or "OFF"
	ui.pill.TextColor3 = on and THEME.on or THEME.off
	ui.stroke.Color = on and THEME.on or THEME.border
end

local function updateVisuals()
	paintCard(AfkFarmBtn, afkUi, AfkFarmEnabled)
	paintCard(AutoItemBtn, itemUi, AutoItemEnabled)
	paintCard(AutoElfBtn, elfUi, AutoElfEnabled)
	paintCard(AntiNextbotBtn, antiNbUi, AntiNextbotEnabled)
end
updateVisuals()

ToggleMenuBtn.Activated:Connect(function()
	MainFrame.Visible = not MainFrame.Visible
end)

local function getCharParts()
	local char = LocalPlayer.Character
	if not char then return nil, nil, nil end
	return char, char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
end

local function destroyPlatforms()
	for idx, p in pairs(afkPlatforms) do
		if p and p.Parent then pcall(function() p:Destroy() end) end
		afkPlatforms[idx] = nil
	end
	for _, o in ipairs(workspace:GetChildren()) do
		if string.sub(o.Name, 1, 16) == "EvadeAfkPlatform" then
			pcall(function() o:Destroy() end)
		end
	end
end

local function ensurePlatforms()
	for i, pos in ipairs(AFK_PLATFORM_POSITIONS) do
		local cur = afkPlatforms[i]
		if not cur or not cur.Parent then
			local p = Instance.new("Part")
			p.Name = "EvadeAfkPlatform_" .. i
			p.Size, p.Position = AFK_PLATFORM_SIZE, pos
			p.Anchored, p.CanCollide = true, true
			p.Material, p.Transparency = AFK_PLATFORM_MATERIAL, 0
			p.Color = AFK_PLATFORM_COLOR
			p.Parent = workspace
			afkPlatforms[i] = p
		end
	end
end

local function getStandPos(index)
	ensurePlatforms()
	local pos = AFK_PLATFORM_POSITIONS[index] or AFK_PLATFORM_POSITIONS[1]
	return pos + Vector3.new(0, AFK_PLATFORM_SIZE.Y * 0.5 + 3.2, 0)
end

local function tpInstant(hrp, hum, pos)
	if not hrp then return end
	if hum then hum.PlatformStand, hum.Sit = false, false end
	hrp.Anchored = false
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = CFrame.new(pos)
end

local function tpAfkOnce(force, index)
	local _, hrp, hum = getCharParts()
	if not hrp then return end
	local idx = index or activePlatformIndex
	local stand = getStandPos(idx)
	if not force and afkTeleportedOnce and (hrp.Position - stand).Magnitude <= 22 then return end
	activePlatformIndex = idx
	afkTeleportedOnce = true
	tpInstant(hrp, hum, stand)
end

local function setHoldW(state)
	if not VirtualInputManager or state == isHoldingElfW then return end
	isHoldingElfW = state
	pcall(function() VirtualInputManager:SendKeyEvent(state, Enum.KeyCode.W, false, game) end)
end

local function setNoclip(char, state)
	if not char then return end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.CanCollide = not state
		end
	end
end

-- === Auto Join Game / Exit ===
local function isShown(g)
	if g.AbsoluteSize.X <= 0 or g.AbsoluteSize.Y <= 0 then return false end
	local cur = g
	while cur and cur ~= PlayerGui do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		if cur:IsA("ScreenGui") and not cur.Enabled then return false end
		cur = cur.Parent
	end
	return true
end

local function textMatchesExitOrPlay(t)
	local s = string.lower(tostring(t or ""))
	return string.find(s, "exit", 1, true) ~= nil
		or string.find(s, "play", 1, true) ~= nil
		or string.find(s, "join", 1, true) ~= nil
		or string.find(s, "again", 1, true) ~= nil
end

local function matchesExitBtn(g)
	if textMatchesExitOrPlay(g.Name) then return true end
	if (g:IsA("TextButton") or g:IsA("TextLabel")) and textMatchesExitOrPlay(g.Text) then return true end
	for _, d in ipairs(g:GetDescendants()) do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and textMatchesExitOrPlay(d.Text) then
			return true
		end
	end
	return false
end

local lastGuiScan = 0
local cachedExitBtn = nil

local function findExitButton()
	local now = os.clock()
	if (now - lastGuiScan) < 0.6 then
		return (cachedExitBtn and cachedExitBtn.Parent) and cachedExitBtn or nil
	end
	lastGuiScan = now
	cachedExitBtn = nil

	for _, g in ipairs(PlayerGui:GetDescendants()) do
		if not g:IsDescendantOf(ScreenGui) then
			if (g:IsA("TextButton") or g:IsA("ImageButton")) and isShown(g) and matchesExitBtn(g) then
				cachedExitBtn = g
				return g
			elseif (g:IsA("TextLabel") or g:IsA("TextButton")) and textMatchesExitOrPlay(g.Text) and isShown(g) then
				local cur = g
				while cur and cur ~= PlayerGui do
					if cur:IsA("TextButton") or cur:IsA("ImageButton") then
						cachedExitBtn = cur
						return cur
					end
					cur = cur.Parent
				end
			end
		end
	end
	return nil
end

local function pressButton(btn)
	if not btn or not btn.Parent then return end
	pcall(function()
		if type(firesignal) == "function" then
			firesignal(btn.MouseButton1Click)
			firesignal(btn.Activated)
		end
	end)
	pcall(function()
		if type(getconnections) == "function" then
			for _, c in ipairs(getconnections(btn.MouseButton1Click)) do c:Fire() end
			for _, c in ipairs(getconnections(btn.Activated)) do c:Fire() end
		end
	end)
	if VirtualInputManager then
		pcall(function()
			local pos = btn.AbsolutePosition + btn.AbsoluteSize / 2
			local inset = GuiService:GetGuiInset()
			local x, y = pos.X + inset.X, pos.Y + inset.Y
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
			task.wait(0.06)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
		end)
	end
	cachedExitBtn = nil
	lastGuiScan = 0
end

task.spawn(function()
	while true do
		task.wait(1.5)
		if AfkFarmEnabled or AutoItemEnabled or AutoElfEnabled or AntiNextbotEnabled or afkPendingStart then
			local btn = findExitButton()
			if btn then
				pressButton(btn)
				task.wait(1.2)
			end
		end
	end
end)

local function isElfModel(m)
	return string.find(string.lower(m.Name), "elf", 1, true) ~= nil
end

local nbRoots, lastNbScan = {}, 0
local function scanNextbots()
	local now = os.clock()
	if now - lastNbScan > 0.4 then
		lastNbScan = now
		table.clear(nbRoots)

		local realNames = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			realNames[plr.Name] = true
		end

		local folders = {
			workspace:FindFirstChild("Players"),
			workspace:FindFirstChild("NPCs"),
			workspace:FindFirstChild("Nextbots"),
		}
		for _, folder in ipairs(folders) do
			if folder then
				for _, m in ipairs(folder:GetChildren()) do
					if m:IsA("Model") and not realNames[m.Name] and not isElfModel(m) then
						local r = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")
						if r then table.insert(nbRoots, r) end
					end
				end
			end
		end
	end
end

local function isNextbotNear(pos, radius)
	local maxDist = radius or 12
	scanNextbots()
	for _, r in ipairs(nbRoots) do
		if r.Parent and (r.Position - pos).Magnitude <= maxDist then
			return true
		end
	end
	return false
end

local function getTicketFolder()
	local fx = workspace:FindFirstChild("Effects")
	return fx and fx:FindFirstChild(TICKET_ROOT_NAME)
end

local function collectTickets()
	local folder = getTicketFolder()
	local list = {}
	if not folder then return list end
	for _, d in ipairs(folder:GetChildren()) do
		local part = d:IsA("BasePart") and d or d:FindFirstChildWhichIsA("BasePart", true)
		if part then
			table.insert(list, { target = d, part = part, pos = part.Position })
		end
	end
	return list
end

local function collectElves()
	local folder = workspace:FindFirstChild("Players")
	local list = {}
	if not folder then return list end
	for _, m in ipairs(folder:GetChildren()) do
		if m:IsA("Model") and isElfModel(m) then
			local r = m:FindFirstChild("HumanoidRootPart")
			if r then table.insert(list, { target = m, part = r, pos = r.Position }) end
		end
	end
	return list
end

local lastTouch = 0
local function safeTouch(hrp, part)
	if not hrp or not part or not part.Parent then return end
	if os.clock() - lastTouch < 0.25 then return end
	lastTouch = os.clock()
	if type(firetouchinterest) == "function" then
		pcall(function()
			firetouchinterest(hrp, part, 0)
			firetouchinterest(hrp, part, 1)
		end)
	end
end

LocalPlayer.Idled:Connect(function()
	if not (AfkFarmEnabled or afkPendingStart) then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new(0, 0))
	end)
end)

-- ANTI NEXTBOT: doi qua lai giua 2 mat phang den khi bot bien mat/roi khoi tam
RunService.Heartbeat:Connect(function()
	local _, hrp, hum = getCharParts()
	if not hrp then
		dodgeActive = false
		return
	end

	if AntiNextbotEnabled then
		local curPos = getStandPos(activePlatformIndex)
		local botNearCurrent = isNextbotNear(curPos, DODGE_DISTANCE) or isNextbotNear(hrp.Position, DODGE_DISTANCE)
		if botNearCurrent then
			dodgeActive = true
			activeTarget, activeElf, elfArming = nil, nil, false
			setHoldW(false)
			if (os.clock() - lastDodgeTime) >= DODGE_COOLDOWN then
				lastDodgeTime = os.clock()
				local otherIndex = (activePlatformIndex == 1) and 2 or 1
				local otherPos = getStandPos(otherIndex)
				local targetIndex = isNextbotNear(otherPos, DODGE_DISTANCE) and activePlatformIndex or otherIndex
				activePlatformIndex = targetIndex
				afkTeleportedOnce = true
				tpInstant(hrp, hum, getStandPos(targetIndex))
				saveConfig()
			end
			return
		else
			dodgeActive = false
		end
	else
		dodgeActive = false
	end

	if not AfkFarmEnabled or afkPendingStart or isStartingAfk then return end
	if (AutoElfEnabled and elfArming and activeElf) or (AutoItemEnabled and activeTarget) then return end
	if not afkTeleportedOnce or not afkPlatforms[activePlatformIndex] or not afkPlatforms[activePlatformIndex].Parent then
		tpAfkOnce(true, activePlatformIndex)
	end
end)

-- Loop Auto Elf
task.spawn(function()
	while true do
		if not AutoElfEnabled or dodgeActive then
			activeElf, elfArming = nil, false
			setHoldW(false)
			setNoclip(LocalPlayer.Character, false)
			task.wait(0.35)
		else
			local char, hrp, hum = getCharParts()
			local list = hrp and collectElves() or {}
			local best, bestD = nil, math.huge
			for _, e in ipairs(list) do
				if not skippedElves[e.target] and not isNextbotNear(e.pos, 12) then
					local d = (hrp.Position - e.pos).Magnitude
					if d < bestD then best, bestD = e, d end
				end
			end
			if not best then
				table.clear(skippedElves)
				task.wait(0.5)
			else
				activeElf, elfArming = best.target, true
				hrp.Anchored = false
				if hum and hum.WalkSpeed < ELF_RUN_SPEED then hum.WalkSpeed = ELF_RUN_SPEED end
				setNoclip(char, true)
				local t0 = os.clock()
				while AutoElfEnabled and not dodgeActive and best.target.Parent and best.part.Parent and (os.clock() - t0) < PER_ELF_TIMEOUT do
					_, hrp, hum = getCharParts()
					if not hrp or isNextbotNear(best.part.Position, 12) then
						skippedElves[best.target] = true
						break
					end
					local off = math.sin((os.clock() - t0) * ELF_SLIDE_SPEED) * ELF_SLIDE_RANGE
					local look = best.part.CFrame.LookVector
					local goal = best.part.Position + Vector3.new(look.X, 0, look.Z) * off
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.CFrame = CFrame.lookAt(goal, best.part.Position)
					setHoldW(true)
					safeTouch(hrp, best.part)
					task.wait(0.08)
				end
				setHoldW(false)
				setNoclip(LocalPlayer.Character, false)
				activeElf, elfArming = nil, false
			end
		end
	end
end)

-- Loop Auto Token
task.spawn(function()
	while true do
		if not AutoItemEnabled or dodgeActive or (elfArming and activeElf) then
			activeTarget = nil
			task.wait(0.35)
		else
			local _, hrp, hum = getCharParts()
			local list = hrp and collectTickets() or {}
			local best, bestD = nil, math.huge
			for _, e in ipairs(list) do
				if not skippedTargets[e.target] and not isNextbotNear(e.pos, 12) then
					local d = (hrp.Position - e.pos).Magnitude
					if d < bestD then best, bestD = e, d end
				end
			end
			if not best then
				table.clear(skippedTargets)
				if AfkFarmEnabled and not afkPendingStart then tpAfkOnce(false, activePlatformIndex) end
				task.wait(0.7)
			else
				activeTarget = best.target
				local t0 = os.clock()
				while AutoItemEnabled and not dodgeActive and not (elfArming and activeElf) and best.target.Parent and best.part.Parent and (os.clock() - t0) < PER_ITEM_TIMEOUT do
					_, hrp, hum = getCharParts()
					if not hrp or isNextbotNear(best.part.Position, 12) then
						skippedTargets[best.target] = true
						break
					end
					tpInstant(hrp, hum, best.part.Position + Vector3.new(0, 1.5, 0))
					safeTouch(hrp, best.part)
					task.wait(0.25)
				end
				activeTarget = nil
			end
		end
	end
end)

LocalPlayer.CharacterAdded:Connect(function()
	setHoldW(false)
	dodgeActive = false
	afkTeleportedOnce = false
	activeTarget, activeElf, elfArming = nil, nil, false
	if savedAfkState then
		afkPendingStart, AfkFarmEnabled = true, true
		updateVisuals()
		task.wait(1.2)
		afkPendingStart = false
		tpAfkOnce(true, activePlatformIndex)
	end
end)

AutoItemBtn.Activated:Connect(function()
	AutoItemEnabled = not AutoItemEnabled
	activeTarget = nil
	table.clear(skippedTargets)
	updateVisuals()
	saveConfig()
end)

AutoElfBtn.Activated:Connect(function()
	AutoElfEnabled = not AutoElfEnabled
	activeElf, elfArming = nil, false
	setHoldW(false)
	setNoclip(LocalPlayer.Character, false)
	table.clear(skippedElves)
	updateVisuals()
	saveConfig()
end)

AntiNextbotBtn.Activated:Connect(function()
	AntiNextbotEnabled = not AntiNextbotEnabled
	dodgeActive = false
	if AntiNextbotEnabled then ensurePlatforms() end
	updateVisuals()
	saveConfig()
end)

AfkFarmBtn.Activated:Connect(function()
	if AfkFarmEnabled or afkPendingStart then
		AfkFarmEnabled, afkPendingStart, savedAfkState = false, false, false
		afkTeleportedOnce = false
		if not AntiNextbotEnabled then destroyPlatforms() end
		updateVisuals()
		saveConfig()
		return
	end
	AfkFarmEnabled, savedAfkState = true, true
	updateVisuals()
	saveConfig()
	isStartingAfk = true
	tpAfkOnce(true, activePlatformIndex)
	task.wait(0.05)
	isStartingAfk = false
end)

-- Tu dong kich hoat lai theo cau hinh da luu khi chay script
task.defer(function()
	if AfkFarmEnabled or AntiNextbotEnabled then
		ensurePlatforms()
	end
	if AfkFarmEnabled then
		task.wait(0.4)
		isStartingAfk = true
		tpAfkOnce(true, activePlatformIndex)
		task.wait(0.05)
		isStartingAfk = false
	end
end)
