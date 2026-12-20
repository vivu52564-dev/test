local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local function getUiParent()
    if type(gethui) == "function" then
        local ok, res = pcall(gethui)
        if ok and typeof(res) == "Instance" then
            return res
        end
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

local AFK_HEIGHT_OFFSET = 100
local AFK_FLY_SPEED = 450 -- Toc do luot len troi (studs/giay)
local ELF_SLIDE_RANGE = 3.2
local ELF_SLIDE_SPEED = 4.2
local ELF_RUN_SPEED = 34
local ELF_LOCK_INTERVAL = 0.05
local PER_ITEM_TIMEOUT = 6
local PER_ELF_TIMEOUT = 12
local RECENT_ITEM_WINDOW = 25
local TICKET_ROOT_NAME = "Tickets"

local VirtualInputManager = nil
pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)
local isHoldingElfW = false

local AfkFarmEnabled = false
local AutoItemEnabled = false
local AutoElfEnabled = false
local elfArming = false
local noItemTimer = 0
local pausedNoItems = false
local afkPendingStart = false
local lastItemCount = 0
local lastElfCount = 0

local afkLockedCFrame = nil
local afkLockedRound = 0
local afkTeleportedOnce = false
local isStartingAfk = false
local activeAfkTween = nil

local savedAfkState = false
local savedCollectState = false
local savedElfState = false

local wasInRound = false
local roundId = 0
local roundStartedAt = 0

local HUB_WIDTH = 228
local FULL_HEIGHT = 206
local HEADER_HEIGHT = 40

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
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = uiParent

-- Nut noi HUB
local ToggleMenuBtn = Instance.new("TextButton")
ToggleMenuBtn.Name = "HubToggleBtn"
ToggleMenuBtn.Size = UDim2.fromOffset(46, 46)
ToggleMenuBtn.Position = UDim2.fromOffset(16, 190)
ToggleMenuBtn.BackgroundColor3 = THEME.bg
ToggleMenuBtn.BackgroundTransparency = 0.05
ToggleMenuBtn.Text = "HUB"
ToggleMenuBtn.TextColor3 = THEME.text
ToggleMenuBtn.Font = Enum.Font.GothamBold
ToggleMenuBtn.TextSize = 11
ToggleMenuBtn.Active = true
ToggleMenuBtn.AutoButtonColor = false
ToggleMenuBtn.ZIndex = 100
ToggleMenuBtn.Parent = ScreenGui
Instance.new("UICorner", ToggleMenuBtn).CornerRadius = UDim.new(1, 0)

local btnStroke = Instance.new("UIStroke")
btnStroke.Color = THEME.accent
btnStroke.Thickness = 1.6
btnStroke.Parent = ToggleMenuBtn

-- Khung chinh
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(HUB_WIDTH, FULL_HEIGHT)
MainFrame.Position = UDim2.fromOffset(74, 190)
MainFrame.BackgroundColor3 = THEME.bg
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.ClipsDescendants = true
MainFrame.Visible = true
MainFrame.ZIndex = 90
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 14)

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = THEME.border
mainStroke.Thickness = 1.2
mainStroke.Transparency = 0.25
mainStroke.Parent = MainFrame

local mainGrad = Instance.new("UIGradient")
mainGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 29, 42)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(13, 15, 22)),
})
mainGrad.Rotation = 135
mainGrad.Parent = MainFrame

-- Header
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, HEADER_HEIGHT)
Header.BackgroundColor3 = THEME.bg
Header.BackgroundTransparency = 0.25
Header.BorderSizePixel = 0
Header.Active = true
Header.ZIndex = 92
Header.Parent = MainFrame

local headerLine = Instance.new("Frame")
headerLine.Size = UDim2.new(1, -24, 0, 1)
headerLine.Position = UDim2.new(0, 12, 1, -1)
headerLine.BackgroundColor3 = THEME.border
headerLine.BackgroundTransparency = 0.5
headerLine.BorderSizePixel = 0
headerLine.ZIndex = 93
headerLine.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -28, 1, 0)
Title.Position = UDim2.new(0, 14, 0, 0)
Title.Text = "faim token ( evade)"
Title.TextColor3 = THEME.text
Title.BackgroundTransparency = 1
Title.Font = Enum.Font.GothamBold
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.TextTruncate = Enum.TextTruncate.AtEnd
Title.Active = true
Title.ZIndex = 93
Title.Parent = Header

local function clampFrameToViewport(frameObj)
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local maxX = math.max(8, vp.X - frameObj.AbsoluteSize.X - 8)
    local maxY = math.max(8, vp.Y - frameObj.AbsoluteSize.Y - 8)
    frameObj.Position = UDim2.fromOffset(
        math.clamp(frameObj.Position.X.Offset, 8, maxX),
        math.clamp(frameObj.Position.Y.Offset, 8, maxY)
    )
end

local function attachDragOnly(handleObj, targetObj, threshold)
    local activeInput = nil
    local dragStart = Vector2.zero
    local originPos = Vector2.zero
    local dragged = false
    local moveThreshold = threshold or 10

    handleObj.InputBegan:Connect(function(input)
        if activeInput then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            activeInput = input
            dragStart = input.Position
            originPos = Vector2.new(targetObj.Position.X.Offset, targetObj.Position.Y.Offset)
            dragged = false
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if input ~= activeInput then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            if delta.Magnitude > moveThreshold then
                dragged = true
            end
            if dragged then
                local cam = workspace.CurrentCamera
                local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
                local maxX = math.max(8, vp.X - targetObj.AbsoluteSize.X - 8)
                local maxY = math.max(8, vp.Y - targetObj.AbsoluteSize.Y - 8)
                targetObj.Position = UDim2.fromOffset(
                    math.clamp(originPos.X + delta.X, 8, maxX),
                    math.clamp(originPos.Y + delta.Y, 8, maxY)
                )
            end
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input == activeInput then
            activeInput = nil
            task.delay(0.06, function()
                dragged = false
            end)
        end
    end)

    return function()
        return dragged
    end
end

local isToggleDragging = attachDragOnly(ToggleMenuBtn, ToggleMenuBtn, 14)
attachDragOnly(Header, MainFrame, 8)
attachDragOnly(Title, MainFrame, 8)

local function setHubVisible(state)
    MainFrame.Visible = state
    if state then
        clampFrameToViewport(MainFrame)
        btnStroke.Color = THEME.accent
    else
        btnStroke.Color = THEME.accentDim
    end
end

ToggleMenuBtn.Activated:Connect(function()
    if isToggleDragging() then return end
    setHubVisible(not MainFrame.Visible)
end)

-- The nut trang thai
local function makeSwitchCard(yOffset, titleText)
    local card = Instance.new("TextButton")
    card.Size = UDim2.new(1, -24, 0, 38)
    card.Position = UDim2.new(0, 12, 0, yOffset)
    card.BackgroundColor3 = THEME.cardOff
    card.Text = ""
    card.AutoButtonColor = false
    card.ZIndex = 93
    card.Parent = MainFrame
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)

    local stroke = Instance.new("UIStroke")
    stroke.Color = THEME.border
    stroke.Thickness = 1
    stroke.Transparency = 0.55
    stroke.Parent = card

    local dot = Instance.new("Frame")
    dot.Size = UDim2.fromOffset(8, 8)
    dot.Position = UDim2.new(0, 12, 0.5, -4)
    dot.BackgroundColor3 = THEME.off
    dot.BorderSizePixel = 0
    dot.ZIndex = 94
    dot.Parent = card
    Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -96, 1, 0)
    lbl.Position = UDim2.new(0, 28, 0, 0)
    lbl.Text = titleText
    lbl.TextColor3 = THEME.text
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 94
    lbl.Parent = card

    local pill = Instance.new("TextLabel")
    pill.Size = UDim2.fromOffset(48, 22)
    pill.Position = UDim2.new(1, -58, 0.5, -11)
    pill.Text = "OFF"
    pill.TextColor3 = THEME.off
    pill.BackgroundColor3 = Color3.fromRGB(20, 23, 33)
    pill.Font = Enum.Font.GothamBold
    pill.TextSize = 10
    pill.ZIndex = 94
    pill.Parent = card
    Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)

    return card, { dot = dot, pill = pill, stroke = stroke }
end

local AfkFarmBtn, afkUi = makeSwitchCard(48, "AFK FARM")
local AutoItemBtn, itemUi = makeSwitchCard(92, "AUTO TOKEN")
local AutoElfBtn, elfUi = makeSwitchCard(136, "AUTO CAUGHT BOT")

local MadeLabel = Instance.new("TextLabel")
MadeLabel.Size = UDim2.new(1, -24, 0, 16)
MadeLabel.Position = UDim2.new(0, 12, 0, 182)
MadeLabel.Text = "made:vivu52564"
MadeLabel.TextColor3 = THEME.accentDim
MadeLabel.BackgroundTransparency = 1
MadeLabel.Font = Enum.Font.Gotham
MadeLabel.TextSize = 10
MadeLabel.TextXAlignment = Enum.TextXAlignment.Center
MadeLabel.ZIndex = 94
MadeLabel.Parent = MainFrame

local function paintCard(card, ui, enabled)
    card.BackgroundColor3 = enabled and THEME.cardOn or THEME.cardOff
    ui.dot.BackgroundColor3 = enabled and THEME.on or THEME.off
    ui.pill.Text = enabled and "ON" or "OFF"
    ui.pill.TextColor3 = enabled and THEME.on or THEME.off
    ui.stroke.Color = enabled and THEME.on or THEME.border
    ui.stroke.Transparency = enabled and 0.35 or 0.55
end

local function updateButtonVisuals()
    paintCard(AfkFarmBtn, afkUi, AfkFarmEnabled)
    paintCard(AutoItemBtn, itemUi, AutoItemEnabled)
    paintCard(AutoElfBtn, elfUi, AutoElfEnabled)
end
updateButtonVisuals()

local function getCharacterAndParts()
    local char = LocalPlayer.Character
    if not char then return nil, nil, nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    return char, hrp, hum
end

local function getHrp()
    local _, hrp = getCharacterAndParts()
    return hrp
end

local function cancelAfkTween()
    if activeAfkTween then
        pcall(function() activeAfkTween:Cancel() end)
        activeAfkTween = nil
    end
end

-- Noclip nhe: chi tat va cham tren cac bo phan co the (tru HRP) khi farm Elf
local savedPartCollide = {}
local noclipActive = false

local function setElfNoclip(char, enabled)
    if not char then return end
    if enabled then
        noclipActive = true
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                if savedPartCollide[part] == nil then
                    savedPartCollide[part] = part.CanCollide
                end
                part.CanCollide = false
            end
        end
    elseif noclipActive then
        noclipActive = false
        for part, orig in pairs(savedPartCollide) do
            if part and part.Parent then
                pcall(function() part.CanCollide = orig end)
            end
            savedPartCollide[part] = nil
        end
    end
end

local function setElfHoldW(active)
    if active then
        if VirtualInputManager and not isHoldingElfW then
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.W, false, game)
            end)
        end
        isHoldingElfW = true
    elseif isHoldingElfW then
        isHoldingElfW = false
        if VirtualInputManager then
            pcall(function()
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.W, false, game)
            end)
        end
    end
end

local function unanchorForMove(char, hrp, hum)
    cancelAfkTween()
    if hrp then hrp.Anchored = false end
    if hum then
        hum.PlatformStand = false
        hum.Sit = false
        if hum.WalkSpeed < ELF_RUN_SPEED then
            hum.WalkSpeed = ELF_RUN_SPEED
        end
    end
    setElfNoclip(char, true)
end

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

local function matchesPlay(g)
    local rawList = { g.Name }
    if g:IsA("TextButton") or g:IsA("TextLabel") then
        table.insert(rawList, g.Text)
    end
    for _, d in ipairs(g:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            table.insert(rawList, d.Text)
        end
    end
    for _, t in ipairs(rawList) do
        local s = string.lower(tostring(t or ""))
        if string.find(s, "next", 1, true)
            or string.find(s, "play", 1, true)
            or string.find(s, "join", 1, true)
            or string.find(s, "again", 1, true) then
            return true
        end
    end
    return false
end

local function textMatches(t)
    local s = string.lower(tostring(t or ""))
    return string.find(s, "next", 1, true) ~= nil
        or string.find(s, "play", 1, true) ~= nil
        or string.find(s, "join", 1, true) ~= nil
        or string.find(s, "again", 1, true) ~= nil
end

local lastGuiScan = 0
local cachedPlayBtn = nil
local cachedIntermission = false

local function refreshGuiCache()
    local now = os.clock()
    if (now - lastGuiScan) < 0.4 then return end
    lastGuiScan = now

    local playBtn = nil
    local intermission = false

    for _, g in ipairs(PlayerGui:GetDescendants()) do
        if not g:IsDescendantOf(ScreenGui) then
            if not playBtn and (g:IsA("TextButton") or g:IsA("ImageButton")) and isShown(g) and matchesPlay(g) then
                playBtn = g
            elseif not playBtn and (g:IsA("TextLabel") or g:IsA("TextButton")) and textMatches(g.Text) and isShown(g) then
                local cur = g
                while cur and cur ~= PlayerGui do
                    if cur:IsA("TextButton") or cur:IsA("ImageButton") then
                        playBtn = cur
                        break
                    end
                    cur = cur.Parent
                end
            end

            if g:IsA("TextLabel") and isShown(g) then
                local txt = string.lower(g.Text or "")
                if string.find(txt, "intermission", 1, true) then
                    intermission = true
                end
            end
        end
    end

    cachedPlayBtn = playBtn
    cachedIntermission = intermission
end

local function findPlayButton()
    refreshGuiCache()
    if cachedPlayBtn and cachedPlayBtn.Parent then
        return cachedPlayBtn
    end
    return nil
end

local function getRoundState()
    local hrp = getHrp()
    if not hrp then return false end
    refreshGuiCache()
    if findPlayButton() then return false end
    if cachedIntermission or workspace:GetAttribute("Intermission") == true then
        return false
    end
    return true
end

-- Luot toc do cao len troi theo round, sau do khoa cung CFrame + Anchored o Heartbeat
local function ensureAfkAnchor(hrp)
    if not hrp then return nil end
    if afkLockedCFrame and afkLockedRound == roundId and roundId > 0 then
        return afkLockedCFrame
    end
    local p = hrp.Position
    afkLockedCFrame = CFrame.new(p.X, p.Y + AFK_HEIGHT_OFFSET, p.Z)
    afkLockedRound = roundId
    return afkLockedCFrame
end

local function lockAfkOnly(hrp)
    if not hrp or not afkLockedCFrame then return end
    local _, _, hum = getCharacterAndParts()
    if hum then
        hum.PlatformStand = false
        hum.Sit = false
    end
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    if (hrp.Position - afkLockedCFrame.Position).Magnitude > 2 then
        hrp.CFrame = afkLockedCFrame
    end
    if not hrp.Anchored then
        hrp.Anchored = true
    end
end

local function startAfkFarmNow(hrp, forceFly)
    if not hrp or isStartingAfk then return end
    if afkPendingStart or not getRoundState() then return end
    if AutoElfEnabled and elfArming then return end

    isStartingAfk = true
    cancelAfkTween()
    setElfHoldW(false)
    setElfNoclip(hrp.Parent, false)

    local targetCf = ensureAfkAnchor(hrp)
    if targetCf and (forceFly or not afkTeleportedOnce) then
        local dist = (hrp.Position - targetCf.Position).Magnitude
        if dist > 2 then
            local duration = math.clamp(dist / AFK_FLY_SPEED, 0.08, 1.5)
            hrp.Anchored = false
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero

            local tween = TweenService:Create(
                hrp,
                TweenInfo.new(duration, Enum.EasingStyle.Linear),
                { CFrame = targetCf }
            )
            activeAfkTween = tween
            tween:Play()

            local completed = false
            local conn
            conn = tween.Completed:Connect(function()
                completed = true
                if conn then conn:Disconnect() end
            end)

            while not completed do
                if not AfkFarmEnabled or afkPendingStart or not getRoundState()
                    or (AutoElfEnabled and elfArming and activeElf)
                    or (AutoItemEnabled and activeTarget) then
                    cancelAfkTween()
                    isStartingAfk = false
                    return
                end
                if not hrp or not hrp.Parent then
                    cancelAfkTween()
                    isStartingAfk = false
                    return
                end
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
                task.wait()
            end
            activeAfkTween = nil
        end
        afkTeleportedOnce = true
    end

    if AfkFarmEnabled and not afkPendingStart and getRoundState() and not (AutoElfEnabled and elfArming) then
        lockAfkOnly(hrp)
    end
    isStartingAfk = false
end

local function getTicketFolder()
    local effects = workspace:FindFirstChild("Effects")
    return effects and effects:FindFirstChild(TICKET_ROOT_NAME)
end

local function resolveTicketAnchor(inst)
    if not inst or not inst.Parent then return nil, nil end
    local tickets = getTicketFolder()
    if not tickets or not inst:IsDescendantOf(tickets) then return nil, nil end

    local cur = inst
    local best = nil
    while cur and cur ~= tickets do
        if cur:IsA("Model") or string.find(string.lower(cur.Name), "sun: tier", 1, true) then
            best = cur
        end
        cur = cur.Parent
    end

    local target = best or inst
    if target:IsA("BasePart") then return target, target end
    if target:IsA("Model") then
        local part = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true) or (inst:IsA("BasePart") and inst or nil)
        return target, part
    end
    local part = target:FindFirstChildWhichIsA("BasePart", true) or (inst:IsA("BasePart") and inst or nil)
    return target, part
end

local function getTicketPosition(target, part)
    if target and target.Parent and target:IsA("Model") then
        local ok, cf = pcall(function() return target:GetPivot() end)
        if ok then return cf.Position end
    end
    if part and part.Parent and part:IsA("BasePart") then return part.Position end
    if target and target.Parent and target:IsA("BasePart") then return target.Position end
    return nil
end

local summonedSpawnTime = {}
local skippedTargets = {}
local skippedElves = {}
local activeTarget = nil
local activeElf = nil
local activeElfRoot = nil

local function clearRoundItemCache()
    table.clear(summonedSpawnTime)
    table.clear(skippedTargets)
    table.clear(skippedElves)
    activeTarget = nil
    activeElf = nil
    activeElfRoot = nil
    elfArming = false
    setElfHoldW(false)
    setElfNoclip(LocalPlayer.Character, false)
end

workspace.DescendantAdded:Connect(function(d)
    if not wasInRound then return end
    task.defer(function()
        local target = resolveTicketAnchor(d)
        if target and not summonedSpawnTime[target] then
            summonedSpawnTime[target] = os.clock()
        end
    end)
end)

local function collectTicketEntries()
    local entries, seen = {}, {}
    local now = os.clock()
    local tickets = getTicketFolder()
    if not tickets then return entries end

    for _, d in ipairs(tickets:GetDescendants()) do
        local nameLower = string.lower(d.Name)
        if d.Name == "default" or string.find(nameLower, "startier", 1, true) or string.find(nameLower, "sun: tier", 1, true) then
            local target, part = resolveTicketAnchor(d)
            if target and part and not seen[target] then
                seen[target] = true
                local pos = getTicketPosition(target, part)
                if pos then
                    local spTime = summonedSpawnTime[target] or (roundStartedAt > 0 and roundStartedAt or now)
                    summonedSpawnTime[target] = spTime
                    table.insert(entries, { target = target, part = part, pos = pos, spawnTime = spTime })
                end
            end
        end
    end

    table.sort(entries, function(a, b)
        if a.spawnTime ~= b.spawnTime then return a.spawnTime > b.spawnTime end
        return a.target:GetDebugId() < b.target:GetDebugId()
    end)
    return entries
end

local function isValidPos(v)
    return typeof(v) == "Vector3" and v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 50000
end

local cachedNextbotRoots = {}
local lastNbScan = 0

local function isNextbotNear(position)
    local now = os.clock()
    if (now - lastNbScan) > 1.2 then
        lastNbScan = now
        table.clear(cachedNextbotRoots)
        for _, v in ipairs(workspace:GetDescendants()) do
            if v:IsA("Model") and v:GetAttribute("Nextbot") == true then
                local root = v:FindFirstChild("HumanoidRootPart") or v:FindFirstChildWhichIsA("BasePart")
                if root then table.insert(cachedNextbotRoots, root) end
            end
        end
    end
    for _, root in ipairs(cachedNextbotRoots) do
        if root and root.Parent and isValidPos(root.Position) and (position - root.Position).Magnitude <= 12 then
            return true
        end
    end
    return false
end

local function getElfRoot(child)
    if not child or not child.Parent or not child:IsA("Model") then return nil end
    if string.lower(child.Name) ~= "elf" and not string.find(string.lower(child.Name), "elf", 1, true) then return nil end
    if child:GetAttribute("Nextbot") == true then return nil end
    local root = child:FindFirstChild("HumanoidRootPart")
    if root and root:IsA("BasePart") and isValidPos(root.Position) then return root end
    return nil
end

local function collectElfEntries()
    local entries = {}
    local playersFolder = workspace:FindFirstChild("Players")
    if not playersFolder then return entries end
    for _, child in ipairs(playersFolder:GetChildren()) do
        local root = getElfRoot(child)
        if root then
            table.insert(entries, { target = child, part = root, pos = root.Position })
        end
    end
    return entries
end

local function bindPlayersFolder(folder)
    if not folder then return end
    folder.ChildAdded:Connect(function(child)
        if not AutoElfEnabled then return end
        task.defer(function()
            local root = child:WaitForChild("HumanoidRootPart", 2)
            if AutoElfEnabled and root and root:IsA("BasePart") and getElfRoot(child) then
                table.clear(skippedElves)
                elfArming = true
            end
        end)
    end)
end

local playersFolderRef = workspace:FindFirstChild("Players")
if playersFolderRef then
    bindPlayersFolder(playersFolderRef)
else
    task.spawn(function()
        local f = workspace:WaitForChild("Players", 30)
        bindPlayersFolder(f)
    end)
end

-- Truot qua lai tu truoc ra sau quanh Elf (nhin thang vao Elf)
local function getElfSlideCFrame(root, elapsed)
    if not root or not root.Parent or not root:IsA("BasePart") then return nil end
    local cf = root.CFrame
    local basePos = cf.Position
    if not isValidPos(basePos) then return nil end
    local forward = cf.LookVector
    local flatForward = Vector3.new(forward.X, 0, forward.Z)
    flatForward = flatForward.Magnitude < 0.05 and Vector3.new(0, 0, -1) or flatForward.Unit
    local slideOffset = math.sin((elapsed or os.clock()) * ELF_SLIDE_SPEED) * ELF_SLIDE_RANGE
    local targetPos = basePos + flatForward * slideOffset
    return CFrame.lookAt(targetPos, Vector3.new(basePos.X, targetPos.Y, basePos.Z))
end

local function getClosestSafeEntry(hrp, entries, skipped)
    local now = os.clock()
    local best, bestScore = nil, math.huge
    for _, entry in ipairs(entries) do
        local target, part = entry.target, entry.part
        if target and target.Parent and part and part.Parent and not (skipped and skipped[target]) then
            local pos = getTicketPosition(target, part)
            if pos and isValidPos(pos) and not isNextbotNear(pos) then
                local dst = (hrp.Position - pos).Magnitude
                local age = math.max(0, now - (entry.spawnTime or now))
                local recentBonus = (age <= RECENT_ITEM_WINDOW) and (-50000 + age * 100) or 50000
                local score = recentBonus + dst
                if score < bestScore then
                    best, bestScore = entry, score
                end
            end
        end
    end
    return best
end

local function getClosestSafeElf(hrp, entries, skipped)
    local best, bestDist = nil, math.huge
    for _, entry in ipairs(entries) do
        local target, root = entry.target, entry.part
        if target and target.Parent and root and root.Parent and not (skipped and skipped[target]) then
            local pos = root.Position
            if isValidPos(pos) and not isNextbotNear(pos) then
                local dist = (hrp.Position - pos).Magnitude
                if dist < bestDist then
                    best, bestDist = entry, dist
                end
            end
        end
    end
    return best
end

local function teleportTo(hrp, pos, duration)
    local tween = TweenService:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = CFrame.new(pos) })
    tween:Play()
    tween.Completed:Wait()
end

local function tryCollectTarget(hrp, target, part)
    if not hrp or not target or not target.Parent then return end
    local isElf = string.find(string.lower(target.Name), "elf", 1, true) ~= nil
    if type(firetouchinterest) == "function" then
        local touchTargets = {}
        if part and part:IsA("BasePart") then table.insert(touchTargets, part) end
        for _, d in ipairs(target:GetDescendants()) do
            if d:IsA("BasePart") and #touchTargets < (isElf and 16 or 8) then
                table.insert(touchTargets, d)
            end
        end
        for _, p in ipairs(touchTargets) do
            pcall(function()
                firetouchinterest(hrp, p, 0)
                task.wait(0.02)
                firetouchinterest(hrp, p, 1)
            end)
        end
    end
    for _, d in ipairs(target:GetDescendants()) do
        if d:IsA("ProximityPrompt") and type(fireproximityprompt) == "function" then
            pcall(function() fireproximityprompt(d) end)
        elseif d:IsA("ClickDetector") and type(fireclickdetector) == "function" then
            pcall(function() fireclickdetector(d) end)
        end
    end
    if not isElf then
        local evF = ReplicatedStorage:FindFirstChild("Events")
        local colF = evF and evF:FindFirstChild("Collectibles")
        local invF = colF and colF:FindFirstChild("Invoke")
        if invF then
            local collectId = (target.Parent and target.Parent:GetAttribute("Id")) or target:GetAttribute("Id")
            if collectId then
                pcall(function() invF:InvokeServer(LocalPlayer, collectId, "Collect") end)
            end
        end
    end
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
    cachedPlayBtn = nil
    lastGuiScan = 0
end

pcall(function()
    if type(getconnections) == "function" then
        for _, c in ipairs(getconnections(LocalPlayer.Idled)) do
            pcall(function() c:Disable() end)
        end
    end
end)

LocalPlayer.Idled:Connect(function()
    if not (AfkFarmEnabled or afkPendingStart) then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(0, 0))
    end)
end)

task.spawn(function()
    while true do
        task.wait(55)
        if AfkFarmEnabled or afkPendingStart then
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new(0, 0))
            end)
        end
    end
end)

task.spawn(function()
    while true do
        task.wait(1.5)
        if AfkFarmEnabled or afkPendingStart then
            local btn = findPlayButton()
            if btn then
                pressButton(btn)
                task.wait(1.5)
            end
        end
    end
end)

task.spawn(function()
    while true do
        local inRound = getRoundState()
        if inRound and not wasInRound then
            wasInRound = true
            roundId = roundId + 1
            roundStartedAt = os.clock()
            cancelAfkTween()
            afkLockedCFrame = nil
            afkLockedRound = 0
            afkTeleportedOnce = false
            clearRoundItemCache()
        elseif not inRound then
            wasInRound = false
            roundStartedAt = 0
            cancelAfkTween()
            afkLockedCFrame = nil
            afkLockedRound = 0
            afkTeleportedOnce = false
            clearRoundItemCache()
            lastItemCount, lastElfCount, noItemTimer = 0, 0, 0
            local hrp = getHrp()
            if hrp and hrp.Anchored then hrp.Anchored = false end
            task.wait(0.8)
            continue
        end

        local entries = collectTicketEntries()
        local elves = collectElfEntries()
        lastItemCount, lastElfCount = #entries, #elves

        if #elves == 0 then
            elfArming, activeElf, activeElfRoot = false, nil, nil
            setElfHoldW(false)
            setElfNoclip(LocalPlayer.Character, false)
        end

        if #entries == 0 and #elves == 0 then
            noItemTimer = noItemTimer + 1
        else
            pausedNoItems = false
            noItemTimer = 0
        end
        task.wait(1)
    end
end)

-- Duy tri noclip nhe moi Stepped khi dang truot qua Elf
RunService.Stepped:Connect(function()
    if AutoElfEnabled and elfArming and activeElf then
        setElfNoclip(LocalPlayer.Character, true)
    elseif noclipActive then
        setElfNoclip(LocalPlayer.Character, false)
    end
end)

-- Khoa cung AFK FARM tren cao o Heartbeat (sau khi luot len xong, nhuong cho AUTO CAUGHT BOT va AUTO TOKEN)
RunService.Heartbeat:Connect(function()
    if not AfkFarmEnabled or afkPendingStart or isStartingAfk then return end
    if AutoElfEnabled and elfArming and activeElf then return end
    if AutoItemEnabled and activeTarget then return end
    if not getRoundState() then return end

    local _, hrp = getCharacterAndParts()
    if not hrp then return end

    if not afkTeleportedOnce then
        task.spawn(function()
            startAfkFarmNow(hrp, true)
        end)
        return
    end
    lockAfkOnly(hrp)
end)

-- Quan ly muc tieu Elf: truot truoc -> sau + giu phim W lien tuc
task.spawn(function()
    while true do
        if not AutoElfEnabled then
            setElfHoldW(false)
            activeElf, activeElfRoot, elfArming = nil, nil, false
            setElfNoclip(LocalPlayer.Character, false)
            task.wait(0.4)
        else
            local inRound = getRoundState()
            local char, hrp, hum = getCharacterAndParts()
            local elves = inRound and hrp and collectElfEntries() or {}
            if #elves == 0 then
                setElfHoldW(false)
                activeElf, activeElfRoot, elfArming = nil, nil, false
                setElfNoclip(char, false)
                table.clear(skippedElves)
                task.wait(0.6)
            else
                local entry = getClosestSafeElf(hrp, elves, skippedElves)
                if not entry then
                    table.clear(skippedElves)
                    entry = getClosestSafeElf(hrp, elves, skippedElves)
                end
                if entry and entry.target and entry.target.Parent and entry.part and entry.part.Parent then
                    local elfModel, root = entry.target, entry.part
                    activeElf, activeElfRoot, elfArming = elfModel, root, true
                    unanchorForMove(char, hrp, hum)

                    local startClock = os.clock()
                    local lastTouchClock = 0

                    while AutoElfEnabled do
                        local stillInRound = getRoundState()
                        char, hrp, hum = getCharacterAndParts()
                        if not stillInRound or not hrp or not hum or not getElfRoot(elfModel) or not root.Parent then
                            break
                        end

                        unanchorForMove(char, hrp, hum)

                        if isNextbotNear(root.Position) then
                            skippedElves[elfModel] = true
                            break
                        end
                        if (os.clock() - startClock) >= PER_ELF_TIMEOUT then
                            skippedElves[elfModel] = true
                            break
                        end

                        local slideCf = getElfSlideCFrame(root, os.clock() - startClock)
                        if slideCf then
                            hrp.AssemblyLinearVelocity = Vector3.zero
                            hrp.AssemblyAngularVelocity = Vector3.zero
                            hrp.CFrame = slideCf
                        end

                        setElfHoldW(true)

                        if (os.clock() - lastTouchClock) >= 0.3 then
                            lastTouchClock = os.clock()
                            tryCollectTarget(hrp, elfModel, root)
                        end
                        task.wait(ELF_LOCK_INTERVAL)
                    end

                    setElfHoldW(false)
                    activeElf, activeElfRoot, elfArming = nil, nil, false
                    setElfNoclip(LocalPlayer.Character, false)
                else
                    task.wait(0.4)
                end
            end
        end
    end
end)

task.spawn(function()
    while true do
        if not AutoItemEnabled then
            activeTarget = nil
            task.wait(0.4)
        elseif elfArming and activeElf then
            activeTarget = nil
            task.wait(0.25)
        else
            local inRound = getRoundState()
            local hrp = getHrp()
            if not inRound or not hrp then
                activeTarget = nil
                task.wait(0.6)
            else
                local entries = collectTicketEntries()
                if #entries == 0 then
                    activeTarget = nil
                    table.clear(skippedTargets)
                    if AfkFarmEnabled and not afkPendingStart then
                        if not afkTeleportedOnce then
                            startAfkFarmNow(hrp, true)
                        else
                            lockAfkOnly(hrp)
                        end
                    end
                    task.wait(0.8)
                else
                    local entry = nil
                    local newestEntry = entries[1]
                    if activeTarget and activeTarget.Parent and not skippedTargets[activeTarget] then
                        for _, e in ipairs(entries) do
                            if e.target == activeTarget then
                                entry = (newestEntry and newestEntry.target ~= activeTarget and (newestEntry.spawnTime - e.spawnTime) > 3) and newestEntry or e
                                break
                            end
                        end
                    end
                    if not entry then
                        entry = getClosestSafeEntry(hrp, entries, skippedTargets) or (function() table.clear(skippedTargets); return getClosestSafeEntry(hrp, entries, skippedTargets) end)()
                    end
                    activeTarget = entry and entry.target or nil
                    if entry and entry.target and entry.target.Parent then
                        local target, part = entry.target, entry.part
                        local startClock, collected = os.clock(), false
                        cancelAfkTween()
                        hrp.Anchored = false
                        while AutoItemEnabled and not (elfArming and activeElf) do
                            local stillInRound = getRoundState()
                            hrp = getHrp()
                            if not stillInRound or not hrp then break end
                            if not target.Parent or not (part and part.Parent) then collected = true; break end
                            local pos = getTicketPosition(target, part)
                            if not pos then collected = true; break end
                            if isNextbotNear(pos) then skippedTargets[target] = true; break end
                            if (os.clock() - startClock) >= PER_ITEM_TIMEOUT then skippedTargets[target] = true; break end
                            teleportTo(hrp, pos + Vector3.new(0, 1.5, 0), 0.15)
                            tryCollectTarget(hrp, target, part)
                            task.wait(0.2)
                        end
                        activeTarget = nil
                        if collected then
                            summonedSpawnTime[target] = nil
                        end
                    else
                        task.wait(0.4)
                    end
                end
            end
        end
    end
end)

local function setupCharacter(char)
    table.clear(savedPartCollide)
    noclipActive = false
    pcall(function()
        char:GetAttributeChangedSignal("Downed"):Connect(function()
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp and (AutoItemEnabled or (AutoElfEnabled and elfArming and activeElf)) then hrp.Anchored = false end
        end)
    end)
end

LocalPlayer.CharacterAdded:Connect(function(char)
    cancelAfkTween()
    setElfHoldW(false)
    setupCharacter(char)
    afkLockedCFrame, afkLockedRound, afkTeleportedOnce = nil, 0, false
    activeTarget, activeElf, activeElfRoot, elfArming = nil, nil, nil, false
    if savedAfkState then
        afkPendingStart, AfkFarmEnabled = true, true
        updateButtonVisuals()
    end
end)

if LocalPlayer.Character then setupCharacter(LocalPlayer.Character) end

AutoItemBtn.Activated:Connect(function()
    AutoItemEnabled = not AutoItemEnabled
    savedCollectState = AutoItemEnabled
    activeTarget = nil
    table.clear(skippedTargets)
    updateButtonVisuals()
    local hrp = getHrp()
    if AutoItemEnabled and hrp and not (elfArming and activeElf) then
        cancelAfkTween()
        hrp.Anchored = false
    end
end)

AutoElfBtn.Activated:Connect(function()
    AutoElfEnabled = not AutoElfEnabled
    savedElfState = AutoElfEnabled
    activeElf, activeElfRoot, elfArming = nil, nil, false
    setElfHoldW(false)
    setElfNoclip(LocalPlayer.Character, false)
    table.clear(skippedElves)
    updateButtonVisuals()
end)

AfkFarmBtn.Activated:Connect(function()
    if AfkFarmEnabled or afkPendingStart then
        cancelAfkTween()
        AfkFarmEnabled, afkPendingStart, savedAfkState = false, false, false
        afkLockedCFrame, afkLockedRound, afkTeleportedOnce = nil, 0, false
        setElfHoldW(false)
        setElfNoclip(LocalPlayer.Character, false)
        updateButtonVisuals()
        local h0 = getHrp()
        if h0 then h0.Anchored = false end
        return
    end
    local hrp = getHrp()
    local playBtn = findPlayButton()
    local inRound = getRoundState()
    if not hrp or playBtn or not inRound then
        afkPendingStart, AfkFarmEnabled, savedAfkState, pausedNoItems = true, true, true, true
        updateButtonVisuals()
        if playBtn then
            pressButton(playBtn)
        end
        return
    end
    AfkFarmEnabled, savedAfkState = true, true
    if lastItemCount == 0 and lastElfCount == 0 then pausedNoItems = true end
    updateButtonVisuals()
    task.spawn(function()
        startAfkFarmNow(hrp, true)
    end)
end)

task.spawn(function()
    while true do
        task.wait(1)
        if afkPendingStart then
            local hrp = getHrp()
            local inRound = getRoundState()
            if hrp and inRound then
                task.wait(2.5)
                hrp = getHrp()
                if afkPendingStart and hrp and getRoundState() then
                    afkPendingStart, AfkFarmEnabled = false, true
                    updateButtonVisuals()
                    startAfkFarmNow(hrp, true)
                end
            end
        end
    end
end)
