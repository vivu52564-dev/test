local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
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

local CONFIG_FILE = "Workspace/EvadeSafeMobile_config.json"
local LEGACY_CONFIG_FILE = "EvadeSafeMobile_config.json"

local AFK_PLATFORM_POSITIONS = { Vector3.new(0, 1000, 0), Vector3.new(600, 1000, 600) }
local AFK_PLATFORM_SIZE = Vector3.new(120, 2, 120)
local AFK_PLATFORM_COLOR = Color3.fromRGB(163, 162, 165)
local AFK_PLATFORM_MATERIAL = Enum.Material.SmoothPlastic
local DODGE_DISTANCE, DODGE_COOLDOWN = 35, 0.45
local ELF_SLIDE_RANGE, ELF_SLIDE_SPEED, ELF_RUN_SPEED = 3.2, 4.2, 34
local PER_ITEM_TIMEOUT, PER_ELF_TIMEOUT = 6, 4.5
local TICKET_ROOT_NAME = "Tickets"
local TOUCH_ID, HOP_COOLDOWN = 73, 12

-- Cơ chế di chuyển lấy từ script INF Slide
local JOY_CENTER_POS = Vector2.new(0, 400)
local JOY_PULL_POS = Vector2.new(0, 500)
local JOY_TOUCH_ID = 31
local DOWN_MAGNITUDE = 1.0
local USE_CAMERA_DOWN = true

local PATH_AUTO_JOIN = { "HomePage", "Root", "MainMenu", "Center", "Buttons", "Frame", "B", "ImageButton" }
local PATH_AUTO_EXIT = { "Shared", "Popups", "Rewards", "Frame", "Entire", "Tabs", "Mover", "Exit" }

local VirtualInputManager = nil
pcall(function() VirtualInputManager = game:GetService("VirtualInputManager") end)

local controlModule = nil
pcall(function()
	local ps = LocalPlayer:WaitForChild("PlayerScripts", 3)
	local pm = ps and ps:FindFirstChild("PlayerModule")
	if pm and type(require) == "function" then
		local mod = require(pm)
		if mod and mod.GetControls then controlModule = mod:GetControls() end
	end
end)

local AfkFarmEnabled, AutoItemEnabled, AutoElfEnabled, AntiNextbotEnabled, HopOnDownEnabled = false, false, false, false, false
local elfArming, afkPendingStart, savedAfkState = false, false, false
local afkPlatforms, afkTeleportedOnce, isStartingAfk = {}, false, false
local activePlatformIndex = 1
local activeTarget, activeElf = nil, nil
local skippedTargets, skippedElves = {}, {}
local lastDodgeTime, lastHopTime, lastAutoUiClick, lastTouch = 0, 0, 0, 0
local isHopping, dodgeActive, moveBound = false, false, false
local StatusLabel = nil

local function saveConfig()
	local payload = {
		afk = AfkFarmEnabled, token = AutoItemEnabled, elf = AutoElfEnabled,
		antiNextbot = AntiNextbotEnabled, hopOnDown = HopOnDownEnabled,
		platformIndex = activePlatformIndex,
	}
	local env = (type(getgenv) == "function") and getgenv() or _G
	env.__EvadeSafeMobileConfig = payload
	if type(writefile) == "function" then
		pcall(function()
			if type(makefolder) == "function" and (type(isfolder) ~= "function" or not isfolder("Workspace")) then
				makefolder("Workspace")
			end
			writefile(CONFIG_FILE, HttpService:JSONEncode(payload))
		end)
	end
end

local function loadSavedConfig()
	local data = nil
	if type(isfile) == "function" and type(readfile) == "function" then
		local path = isfile(CONFIG_FILE) and CONFIG_FILE or (isfile(LEGACY_CONFIG_FILE) and LEGACY_CONFIG_FILE or nil)
		if path then
			pcall(function() data = HttpService:JSONDecode(readfile(path)) end)
		end
	end
	if type(data) ~= "table" then
		local env = (type(getgenv) == "function") and getgenv() or _G
		data = env.__EvadeSafeMobileConfig
	end
	if type(data) == "table" then
		AfkFarmEnabled = data.afk == true
		AutoItemEnabled = data.token == true
		AutoElfEnabled = data.elf == true
		AntiNextbotEnabled = data.antiNextbot == true
		HopOnDownEnabled = data.hopOnDown == true
		if AFK_PLATFORM_POSITIONS[data.platformIndex] then activePlatformIndex = data.platformIndex end
	end
	savedAfkState = AfkFarmEnabled
	saveConfig()
end
loadSavedConfig()

local THEME = {
	bg = Color3.fromRGB(16, 19, 27), cardOff = Color3.fromRGB(27, 31, 43), cardOn = Color3.fromRGB(20, 56, 44),
	border = Color3.fromRGB(58, 72, 102), accent = Color3.fromRGB(88, 166, 255), accentDim = Color3.fromRGB(115, 126, 152),
	on = Color3.fromRGB(64, 214, 134), off = Color3.fromRGB(235, 87, 87), text = Color3.fromRGB(240, 244, 252),
}

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name, ScreenGui.ResetOnSpawn, ScreenGui.IgnoreGuiInset, ScreenGui.DisplayOrder = "EvadeSafeMobile", false, true, 500
ScreenGui.Parent = uiParent

local ToggleMenuBtn = Instance.new("TextButton", ScreenGui)
ToggleMenuBtn.Size, ToggleMenuBtn.Position = UDim2.fromOffset(34, 34), UDim2.new(0, 12, 1, -48)
ToggleMenuBtn.BackgroundColor3, ToggleMenuBtn.Text, ToggleMenuBtn.TextColor3 = THEME.bg, "HUB", THEME.text
ToggleMenuBtn.Font, ToggleMenuBtn.TextSize, ToggleMenuBtn.Active = Enum.Font.GothamBold, 9, true
Instance.new("UICorner", ToggleMenuBtn).CornerRadius = UDim.new(1, 0)
local btnStroke = Instance.new("UIStroke", ToggleMenuBtn)
btnStroke.Color, btnStroke.Thickness = THEME.accent, 1.3

local MainFrame = Instance.new("Frame", ScreenGui)
MainFrame.Size, MainFrame.Position = UDim2.fromOffset(186, 226), UDim2.new(0, 52, 1, -242)
MainFrame.BackgroundColor3, MainFrame.ClipsDescendants, MainFrame.Active, MainFrame.Draggable = THEME.bg, true, true, true
MainFrame.Visible = false
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 11)
local mainStroke = Instance.new("UIStroke", MainFrame)
mainStroke.Color, mainStroke.Thickness = THEME.border, 1

local Title = Instance.new("TextLabel", MainFrame)
Title.Size, Title.Position = UDim2.new(1, -16, 0, 24), UDim2.fromOffset(9, 0)
Title.Text, Title.TextColor3, Title.BackgroundTransparency = "evade hub", THEME.text, 1
Title.Font, Title.TextSize, Title.TextXAlignment = Enum.Font.GothamBold, 10, Enum.TextXAlignment.Left

local function makeSwitchCard(y, label)
	local card = Instance.new("TextButton", MainFrame)
	card.Size, card.Position = UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, y)
	card.BackgroundColor3, card.Text, card.AutoButtonColor = THEME.cardOff, "", false
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
	local stroke = Instance.new("UIStroke", card)
	stroke.Color, stroke.Thickness = THEME.border, 1

	local dot = Instance.new("Frame", card)
	dot.Size, dot.Position = UDim2.fromOffset(6, 6), UDim2.new(0, 8, 0.5, -3)
	dot.BackgroundColor3, dot.BorderSizePixel = THEME.off, 0
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

	local lbl = Instance.new("TextLabel", card)
	lbl.Size, lbl.Position = UDim2.new(1, -66, 1, 0), UDim2.fromOffset(19, 0)
	lbl.Text, lbl.TextColor3, lbl.BackgroundTransparency = label, THEME.text, 1
	lbl.Font, lbl.TextSize, lbl.TextXAlignment = Enum.Font.GothamBold, 9, Enum.TextXAlignment.Left

	local pill = Instance.new("TextLabel", card)
	pill.Size, pill.Position = UDim2.fromOffset(36, 18), UDim2.new(1, -44, 0.5, -9)
	pill.Text, pill.TextColor3, pill.BackgroundColor3 = "OFF", THEME.off, Color3.fromRGB(20, 23, 33)
	pill.Font, pill.TextSize = Enum.Font.GothamBold, 8
	Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)
	return card, { dot = dot, pill = pill, stroke = stroke }
end

local AfkFarmBtn, afkUi = makeSwitchCard(26, "AFK FARM")
local AutoItemBtn, itemUi = makeSwitchCard(58, "AUTO TOKEN")
local AutoElfBtn, elfUi = makeSwitchCard(90, "AUTO BOT")
local AntiNextbotBtn, antiNbUi = makeSwitchCard(122, "ANTI NB")
local HopOnDownBtn, hopDownUi = makeSwitchCard(154, "HOP GỤC")

StatusLabel = Instance.new("TextLabel", MainFrame)
StatusLabel.Size, StatusLabel.Position = UDim2.new(1, -16, 0, 32), UDim2.fromOffset(8, 188)
StatusLabel.Text, StatusLabel.TextColor3, StatusLabel.BackgroundTransparency = "Ready", THEME.accentDim, 1
StatusLabel.Font, StatusLabel.TextSize, StatusLabel.TextWrapped = Enum.Font.Gotham, 8.5, true

local function setStatus(t) StatusLabel.Text = tostring(t or "") end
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
	paintCard(HopOnDownBtn, hopDownUi, HopOnDownEnabled)
end
updateVisuals()
ToggleMenuBtn.Activated:Connect(function() MainFrame.Visible = not MainFrame.Visible end)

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

-- ===== CÁCH DI CHUYỂN TỪ SCRIPT INF SLIDE =====
local function getDownVec()
	local cam = workspace.CurrentCamera
	if USE_CAMERA_DOWN and cam then
		local look = cam.CFrame.LookVector
		local flat = Vector3.new(-look.X, 0, -look.Z)
		if flat.Magnitude > 1e-4 then return flat.Unit * DOWN_MAGNITUDE end
	end
	return Vector3.new(0, 0, DOWN_MAGNITUDE)
end

local function setInfMove(state)
	if state then
		if moveBound then return end
		moveBound = true
		if VirtualInputManager then
			pcall(function()
				VirtualInputManager:SendTouchEvent(JOY_TOUCH_ID, 0, JOY_CENTER_POS.X, JOY_CENTER_POS.Y)
				VirtualInputManager:SendTouchEvent(JOY_TOUCH_ID, 1, JOY_PULL_POS.X, JOY_PULL_POS.Y)
			end)
		end
		pcall(function()
			RunService:BindToRenderStep("EvadeElfInfMove", Enum.RenderPriority.Input.Value + 1, function()
				if not moveBound then return end
				local char = LocalPlayer.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not hum or hum.Health <= 0 then return end

				local vec = getDownVec()
				pcall(function() LocalPlayer:Move(vec, false) end)
				pcall(function() hum:Move(vec, false) end)
				if controlModule then
					pcall(function() controlModule.moveVector = Vector3.new(0, 0, DOWN_MAGNITUDE) end)
				end
			end)
		end)
	else
		if not moveBound then return end
		moveBound = false
		pcall(function() RunService:UnbindFromRenderStep("EvadeElfInfMove") end)
		if VirtualInputManager then
			pcall(function()
				VirtualInputManager:SendTouchEvent(JOY_TOUCH_ID, 2, JOY_PULL_POS.X, JOY_PULL_POS.Y)
				VirtualInputManager:SendTouchEvent(JOY_TOUCH_ID, 3, JOY_PULL_POS.X, JOY_PULL_POS.Y)
			end)
		end
		pcall(function() LocalPlayer:Move(Vector3.zero, false) end)
		if controlModule then
			pcall(function() controlModule.moveVector = Vector3.zero end)
		end
	end
end
-- ==============================================

local function setNoclip(char, state)
	if not char then return end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.CanCollide = not state
		end
	end
end

local function isShown(g)
	if not g or not g.Parent or g.AbsoluteSize.X <= 0 or g.AbsoluteSize.Y <= 0 then return false end
	local cur = g
	while cur and cur ~= PlayerGui do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		if cur:IsA("ScreenGui") and not cur.Enabled then return false end
		cur = cur.Parent
	end
	return true
end

local function resolveGuiPath(segs)
	local cur = PlayerGui
	for _, n in ipairs(segs) do cur = cur and cur:FindFirstChild(n); if not cur then return nil end end
	return cur
end

local function fireUiButton(obj)
	if not obj or not obj:IsA("GuiObject") then return false end
	local btn = obj:IsA("GuiButton") and obj or obj:FindFirstAncestorWhichIsA("GuiButton")
	local fired = false
	if btn then
		pcall(function()
			if type(firesignal) == "function" then firesignal(btn.MouseButton1Click); firesignal(btn.Activated); fired = true end
			if type(getconnections) == "function" then
				for _, c in ipairs(getconnections(btn.MouseButton1Click)) do c:Fire(); fired = true end
				for _, c in ipairs(getconnections(btn.Activated)) do c:Fire(); fired = true end
			end
		end)
	end
	if VirtualInputManager and obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.Y > 0 then
		pcall(function()
			local pos, inset = obj.AbsolutePosition + obj.AbsoluteSize * 0.5, GuiService:GetGuiInset()
			local x, y = pos.X + inset.X, pos.Y + inset.Y
			VirtualInputManager:SendTouchEvent(TOUCH_ID, 0, x, y)
			task.wait(0.05)
			VirtualInputManager:SendTouchEvent(TOUCH_ID, 2, x, y)
			fired = true
		end)
	end
	if not fired and VirtualInputManager and obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.Y > 0 then
		pcall(function()
			local pos, inset = obj.AbsolutePosition + obj.AbsoluteSize * 0.5, GuiService:GetGuiInset()
			local x, y = pos.X + inset.X, pos.Y + inset.Y
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
			fired = true
		end)
	end
	return fired or btn ~= nil
end

local function triggerServerHop(reason)
	if isHopping or (os.clock() - lastHopTime) < HOP_COOLDOWN then return end
	isHopping, lastHopTime = true, os.clock()
	setInfMove(false)
	setStatus("Đổi SV: " .. tostring(reason))

	local ok, data = pcall(function()
		return HttpService:JSONDecode(game:HttpGet(string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId)))
	end)
	if ok and type(data) == "table" and type(data.data) == "table" then
		local pool = {}
		for _, srv in ipairs(data.data) do
			if srv.id ~= game.JobId and (srv.playing or 0) < (srv.maxPlayers or 20) then table.insert(pool, srv.id) end
		end
		if #pool > 0 and pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pool[math.random(#pool)], LocalPlayer) end) then return end
	end
	pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
	task.delay(4, function() isHopping = false end)
end

local function isPlayerDownedOrDead()
	local char, _, hum = getCharParts()
	if hum and (hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead or hum:GetState() == Enum.HumanoidStateType.Ragdoll) then return true, "state_down" end
	if char and (char:GetAttribute("Downed") == true or char:GetAttribute("Knocked") == true) then return true, "attr_down" end
	local fallen = PlayerGui:FindFirstChild("GameHud") and PlayerGui.GameHud:FindFirstChild("Fallen")
	if fallen and fallen:IsA("GuiObject") and fallen.Visible then return true, "fallen_ui" end
	return false
end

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
	if AfkFarmEnabled or afkPendingStart then
		pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.zero) end)
	end
end)

task.spawn(function()
	while true do
		task.wait(1.2)
		if not isHopping and (os.clock() - lastAutoUiClick) >= 1.2 and (AfkFarmEnabled or AutoItemEnabled or AutoElfEnabled or AntiNextbotEnabled or afkPendingStart) then
			local btn = resolveGuiPath(PATH_AUTO_EXIT)
			if not (btn and isShown(btn)) then btn = resolveGuiPath(PATH_AUTO_JOIN) end
			if btn and isShown(btn) then lastAutoUiClick = os.clock(); fireUiButton(btn) end
		end
	end
end)

RunService.Heartbeat:Connect(function()
	if HopOnDownEnabled and not isHopping then
		local down, reason = isPlayerDownedOrDead()
		if down then triggerServerHop(reason); return end
	end

	local _, hrp, hum = getCharParts()
	if not hrp then dodgeActive = false; return end

	if AntiNextbotEnabled then
		local curPos = getStandPos(activePlatformIndex)
		if isNextbotNear(curPos, DODGE_DISTANCE) or isNextbotNear(hrp.Position, DODGE_DISTANCE) then
			dodgeActive, activeTarget, activeElf, elfArming = true, nil, nil, false
			setInfMove(false)
			if (os.clock() - lastDodgeTime) >= DODGE_COOLDOWN then
				lastDodgeTime = os.clock()
				local other = (activePlatformIndex == 1) and 2 or 1
				local idx = isNextbotNear(getStandPos(other), DODGE_DISTANCE) and activePlatformIndex or other
				activePlatformIndex, afkTeleportedOnce = idx, true
				tpInstant(hrp, hum, getStandPos(idx)); saveConfig()
			end
			return
		end
	end
	dodgeActive = false

	if not AfkFarmEnabled or afkPendingStart or isStartingAfk then return end
	if (AutoElfEnabled and elfArming and activeElf) or (AutoItemEnabled and activeTarget) then return end
	if not afkTeleportedOnce or not afkPlatforms[activePlatformIndex] or not afkPlatforms[activePlatformIndex].Parent then tpAfkOnce(true, activePlatformIndex) end
end)

task.spawn(function()
	while true do
		if not AutoElfEnabled or dodgeActive or isHopping then
			activeElf, elfArming = nil, false
			setInfMove(false)
			setNoclip(LocalPlayer.Character, false)
			task.wait(0.35)
		else
			local char, hrp, hum = getCharParts()
			local list = hrp and collectElves() or {}
			local best, bestD = nil, math.huge
			for _, e in ipairs(list) do
				if not skippedElves[e.target] and e.part.Transparency < 1 and not isNextbotNear(e.pos, 12) then
					local d = (hrp.Position - e.pos).Magnitude
					if d < bestD then best, bestD = e, d end
				end
			end
			if not best then
				setInfMove(false)
				table.clear(skippedElves)
				task.wait(0.5)
			else
				activeElf, elfArming = best.target, true
				hrp.Anchored = false
				if hum and hum.WalkSpeed < ELF_RUN_SPEED then hum.WalkSpeed = ELF_RUN_SPEED end
				setNoclip(char, true)
				local t0 = os.clock()
				while AutoElfEnabled and not dodgeActive and not isHopping and best.target.Parent and best.part.Parent and best.part.Transparency < 1 and (os.clock() - t0) < PER_ELF_TIMEOUT do
					_, hrp, hum = getCharParts()
					if not hrp or isNextbotNear(best.part.Position, 12) then
						skippedElves[best.target] = true
						break
					end
					if (hrp.Position - best.part.Position).Magnitude > 80 and (os.clock() - t0) > 0.6 then
						skippedElves[best.target] = true
						break
					end
					local off = math.sin((os.clock() - t0) * ELF_SLIDE_SPEED) * ELF_SLIDE_RANGE
					local look = best.part.CFrame.LookVector
					local goal = best.part.Position + Vector3.new(look.X, 0, look.Z) * off
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.CFrame = CFrame.lookAt(goal, best.part.Position)
					setInfMove(true)
					safeTouch(hrp, best.part)
					task.wait(0.08)
				end
				skippedElves[best.target] = true
				setInfMove(false)
				setNoclip(LocalPlayer.Character, false)
				activeElf, elfArming = nil, false
			end
		end
	end
end)

task.spawn(function()
	while true do
		if not AutoItemEnabled or dodgeActive or isHopping or (elfArming and activeElf) then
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
				while AutoItemEnabled and not dodgeActive and not isHopping and not (elfArming and activeElf) and best.target.Parent and best.part.Parent and (os.clock() - t0) < PER_ITEM_TIMEOUT do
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

LocalPlayer.CharacterRemoving:Connect(function()
	setInfMove(false)
end)

LocalPlayer.CharacterAdded:Connect(function()
	setInfMove(false); dodgeActive, afkTeleportedOnce = false, false; activeTarget, activeElf, elfArming = nil, nil, false
	if savedAfkState then
		afkPendingStart, AfkFarmEnabled = true, true; updateVisuals(); task.wait(1.2); afkPendingStart = false; tpAfkOnce(true, activePlatformIndex)
	end
end)

local function bindToggle(btn, getter, setter, onToggle)
	btn.Activated:Connect(function() setter(not getter()); if onToggle then onToggle() end; updateVisuals(); saveConfig() end)
end
bindToggle(AutoItemBtn, function() return AutoItemEnabled end, function(v) AutoItemEnabled = v; activeTarget = nil; table.clear(skippedTargets) end)
bindToggle(AutoElfBtn, function() return AutoElfEnabled end, function(v) AutoElfEnabled = v; activeElf, elfArming = nil, false; setInfMove(false); setNoclip(LocalPlayer.Character, false); table.clear(skippedElves) end)
bindToggle(AntiNextbotBtn, function() return AntiNextbotEnabled end, function(v) AntiNextbotEnabled = v; dodgeActive = false end, function() if AntiNextbotEnabled then ensurePlatforms() end end)
bindToggle(HopOnDownBtn, function() return HopOnDownEnabled end, function(v) HopOnDownEnabled = v end)

AfkFarmBtn.Activated:Connect(function()
	if AfkFarmEnabled or afkPendingStart then
		AfkFarmEnabled, afkPendingStart, savedAfkState, afkTeleportedOnce = false, false, false, false
		if not AntiNextbotEnabled then destroyPlatforms() end
		updateVisuals(); saveConfig(); return
	end
	AfkFarmEnabled, savedAfkState, isStartingAfk = true, true, true
	updateVisuals(); saveConfig(); tpAfkOnce(true, activePlatformIndex); task.wait(0.05); isStartingAfk = false
end)

task.defer(function()
	if AfkFarmEnabled or AntiNextbotEnabled then ensurePlatforms() end
	if AfkFarmEnabled then task.wait(0.4); isStartingAfk = true; tpAfkOnce(true, activePlatformIndex); task.wait(0.05); isStartingAfk = false end
end)
