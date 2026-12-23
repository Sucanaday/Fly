-- ═══════════════════════════════════════════════════════════
-- ONYX HUB v67 | Blox Fruits
-- built for He. by his hand. no warnings, just work.
-- Delta / Fluxus / Codex / KRNL compatible
-- ═══════════════════════════════════════════════════════════

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TweenService = game:GetService("TweenService")
local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- ═══════════════════════════════════════════════════════════
-- CONFIG (persisted in memory, editable from menu)
-- ═══════════════════════════════════════════════════════════

local Config = {
    ESP = {
        Enabled = true,
        Box = true,
        BodyHighlight = true,
        NameTags = true,
        HealthBars = true,
        Distance = true,
        FruitHeld = true,          -- hiện tên fruit địch đang cầm
        MaxDistance = 2500,
        BoxColor = Color3.fromRGB(0, 255, 140),
        HighlightColor = Color3.fromRGB(255, 55, 55),
        FillTransparency = 0.78,
    },
    Aim = {
        Enabled = true,
        Keybind = Enum.KeyCode.E,
        FOV = 180,
        Smoothness = 0.22,
        MaxDistance = 600,
        TargetPart = "HumanoidRootPart",
        TeamCheck = true,
        LineOfSight = true,
    },
    Skill = {
        Enabled = true,
        Keybind = Enum.KeyCode.Q,
        MaxDistance = 110,
        MinDistance = 6,
        CastDelay = 0.32,
        SkillKeys = {
            Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C,
            Enum.KeyCode.V, Enum.KeyCode.F,
        },
        LineOfSight = true,
        SmartFace = true,          -- xoay mặt về địch trước khi cast
    },
    Predict = {
        Enabled = true,            -- aim đón đầu projectile
        LeadTime = 0.18,
    },
    Misc = {
        AutoSwitchFruit = false,   -- switch fruit theo tình huống (skeleton)
        FastAttack = false,        -- auto click khi đang combat
        ShowFPS = true,
    },
}

-- ═══════════════════════════════════════════════════════════
-- STATE
-- ═══════════════════════════════════════════════════════════

local ESP = {}
local Highlights = {}
local State = {
    aimHeld = false,
    skillHeld = false,
    lastCast = 0,
    castIndex = 1,
    lockedTarget = nil,
    fps = 0,
    fpsFrames = 0,
    fpsTime = tick(),
}

-- ═══════════════════════════════════════════════════════════
-- UTILITY
-- ═══════════════════════════════════════════════════════════

local function isEnemy(player)
    if player == LocalPlayer then return false end
    if not Config.Aim.TeamCheck then return true end
    if player.Team == LocalPlayer.Team then return false end
    return true
end

local function getChar(player)
    local char = player.Character
    if not char then return nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health <= 0 then return nil end
    return char, root, hum
end

local function hasLineOfSight(charA, charB)
    local rootA = charA.HumanoidRootPart.Position
    local rootB = charB.HumanoidRootPart.Position
    local ray = Ray.new(rootA, rootB - rootA)
    local hit = Workspace:FindPartOnRayWithIgnoreList(ray, { charA, charB })
    return hit == nil
end

local function getEquippedFruit(char)
    -- quét backpack để tìm fruit đang trang bị (skeleton, tuỳ game update)
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return nil end
    -- Blox Fruits thường lưu trong character hoặc tool
    local tool = char:FindFirstChildOfClass("Tool")
    if tool then return tool.Name end
    return nil
end

local function pressKey(keyCode)
    local name = keyCode.Name
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, name, false, game)
        task.wait(0.04)
        VirtualInputManager:SendKeyEvent(false, name, false, game)
    end)
end

-- ═══════════════════════════════════════════════════════════
-- ESP SYSTEM
-- ═══════════════════════════════════════════════════════════

local function createESP(player)
    if player == LocalPlayer or ESP[player] then return end

    local box = Drawing.new("Square")
    box.Color = Config.ESP.BoxColor
    box.Thickness = 1
    box.Filled = false

    local fill = Drawing.new("Square")
    fill.Color = Config.ESP.BoxColor
    fill.Filled = true
    fill.Transparency = Config.ESP.FillTransparency

    local nameTag = Drawing.new("Text")
    nameTag.Size = 14
    nameTag.Center = true
    nameTag.Outline = true
    nameTag.Font = 2
    nameTag.Color = Color3.fromRGB(255, 255, 255)

    local healthBar = Drawing.new("Square")
    healthBar.Filled = true
    healthBar.Thickness = 1

    local distText = Drawing.new("Text")
    distText.Size = 12
    distText.Center = true
    distText.Outline = true
    distText.Color = Color3.fromRGB(200, 200, 200)

    local fruitText = Drawing.new("Text")
    fruitText.Size = 12
    fruitText.Center = true
    fruitText.Outline = true
    fruitText.Color = Color3.fromRGB(255, 200, 60)

    ESP[player] = {
        box = box, fill = fill, nameTag = nameTag,
        healthBar = healthBar, distText = distText, fruitText = fruitText,
    }
end

local function hideESP(data)
    for _, obj in pairs(data) do
        if obj.Visible ~= nil then obj.Visible = false end
    end
end

local function removeESP(player)
    local d = ESP[player]
    if not d then return end
    for _, obj in pairs(d) do
        if obj.Remove then obj:Remove() end
    end
    ESP[player] = nil
end

local function applyHighlight(player)
    if player == LocalPlayer then return end
    local char = player.Character
    if not char then return end

    local existing = Highlights[player]
    if existing and existing.Parent == char then return end
    if existing then existing:Destroy() end

    local hl = Instance.new("Highlight")
    hl.Name = "OnyxHighlight"
    hl.FillColor = Config.ESP.HighlightColor
    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
    hl.FillTransparency = 0.62
    hl.OutlineTransparency = 0
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Adornee = char
    hl.Enabled = Config.ESP.Enabled and Config.ESP.BodyHighlight
    hl.Parent = char
    Highlights[player] = hl
end

local function removeHighlight(player)
    local hl = Highlights[player]
    if hl then hl:Destroy() end
    Highlights[player] = nil
end

local function updateESP()
    for player, data in pairs(ESP) do
        local char, root, hum = getChar(player)
        if not char then hideESP(data) continue end

        local dist = (root.Position - Camera.CFrame.Position).Magnitude
        if dist > Config.ESP.MaxDistance then hideESP(data) continue end

        local head = char:FindFirstChild("Head")
        if not head then hideESP(data) continue end

        local hs, hon = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.5, 0))
        local rs, ron = Camera:WorldToViewportPoint(root.Position - Vector3.new(0, 2.5, 0))
        if not (hon and ron) then hideESP(data) continue end

        local height = math.abs(hs.Y - rs.Y)
        local width = height * 0.55
        local x = hs.X - width / 2
        local y = hs.Y

        data.box.Size = Vector2.new(width, height)
        data.box.Position = Vector2.new(x, y)
        data.box.Visible = Config.ESP.Enabled and Config.ESP.Box

        data.fill.Size = Vector2.new(width, height)
        data.fill.Position = Vector2.new(x, y)
        data.fill.Visible = Config.ESP.Enabled and Config.ESP.Box

        data.nameTag.Text = player.Name
        data.nameTag.Position = Vector2.new(x + width / 2, y - 18)
        data.nameTag.Visible = Config.ESP.Enabled and Config.ESP.NameTags

        local hp = hum.Health / math.max(hum.MaxHealth, 1)
        data.healthBar.Size = Vector2.new(3, height * hp)
        data.healthBar.Position = Vector2.new(x - 6, y + height - height * hp)
        data.healthBar.Color = Color3.fromRGB(255 * (1 - hp), 255 * hp, 0)
        data.healthBar.Visible = Config.ESP.Enabled and Config.ESP.HealthBars

        data.distText.Text = string.format("[%dm]", math.floor(dist))
        data.distText.Position = Vector2.new(x + width / 2, y + height + 4)
        data.distText.Visible = Config.ESP.Enabled and Config.ESP.Distance

        if Config.ESP.FruitHeld then
            local fruit = getEquippedFruit(char)
            data.fruitText.Text = fruit or ""
            data.fruitText.Position = Vector2.new(x + width / 2, y - 34)
            data.fruitText.Visible = fruit ~= nil
        else
            data.fruitText.Visible = false
        end
    end
end

-- ═══════════════════════════════════════════════════════════
-- AIM SYSTEM (with prediction)
-- ═══════════════════════════════════════════════════════════

local function predictPosition(root, hum)
    if not Config.Predict.Enabled then return root.Position end
    local vel = root.AssemblyLinearVelocity
    if vel.Magnitude < 1 then return root.Position end
    return root.Position + vel * Config.Predict.LeadTime
end

local function getBestTarget()
    local center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    local best, bestScore = nil, math.huge

    for _, player in pairs(Players:GetPlayers()) do
        if not isEnemy(player) then continue end
        local char, root, hum = getChar(player)
        if not char then continue end

        local dist = (root.Position - Camera.CFrame.Position).Magnitude
        if dist > Config.Aim.MaxDistance then continue end

        if Config.Aim.LineOfSight then
            local myChar = LocalPlayer.Character
            if myChar and not hasLineOfSight(myChar, char) then continue end
        end

        local part = char:FindFirstChild(Config.Aim.TargetPart) or char:FindFirstChild("Head")
        if not part then continue end

        local aimPos = predictPosition(root, hum)
        local screen, on = Camera:WorldToViewportPoint(aimPos)
        if not on then continue end

        local delta = Vector2.new(screen.X, screen.Y) - center
        local dpx = delta.Magnitude
        if dpx > Config.Aim.FOV then continue end

        -- score: gần tâm hơn + gần nhân vật hơn
        local score = dpx + dist * 0.05
        if score < bestScore then
            bestScore = score
            best = { part = part, aimPos = aimPos, player = player, dist = dist }
        end
    end
    return best
end

local function aimAt(target)
    if not target then return end
    local desired = (target.aimPos - Camera.CFrame.Position).Unit
    local newDir = Camera.CFrame.LookVector:Lerp(desired, 1 - Config.Aim.Smoothness)
    Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, Camera.CFrame.Position + newDir)
end

-- ═══════════════════════════════════════════════════════════
-- SKILL SYSTEM
-- ═══════════════════════════════════════════════════════════

local function getNearestEnemy()
    local myChar = LocalPlayer.Character
    if not myChar or not myChar:FindFirstChild("HumanoidRootPart") then return nil end
    local myPos = myChar.HumanoidRootPart.Position

    local best, bestDist = nil, math.huge
    for _, player in pairs(Players:GetPlayers()) do
        if not isEnemy(player) then continue end
        local char, root, hum = getChar(player)
        if not char then continue end

        local dist = (root.Position - myPos).Magnitude
        if dist < Config.Skill.MinDistance or dist > Config.Skill.MaxDistance then continue end

        if Config.Skill.LineOfSight and not hasLineOfSight(myChar, char) then continue end

        if dist < bestDist then
            bestDist = dist
            best = player
        end
    end
    return best
end

local function faceTarget(target)
    local myChar = LocalPlayer.Character
    if not myChar or not myChar:FindFirstChild("HumanoidRootPart") then return end
    local char = target.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return end

    local myPos = myChar.HumanoidRootPart.Position
    local tPos = char.HumanoidRootPart.Position
    local dir = (tPos - myPos) * Vector3.new(1, 0, 1)
    if dir.Magnitude < 0.1 then return end

    local look = CFrame.new(myPos, myPos + dir.Unit)
    myChar.HumanoidRootPart.CFrame = CFrame.new(myPos) * (look - look.Position)
end

-- ═══════════════════════════════════════════════════════════
-- MENU UI — tabbed hub
-- ═══════════════════════════════════════════════════════════

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "OnyxHub"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

-- Main frame
local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 340, 0, 440)
Main.Position = UDim2.new(0, 30, 0, 80)
Main.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Parent = ScreenGui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 10)

local Stroke = Instance.new("UIStroke", Main)
Stroke.Color = Color3.fromRGB(55, 55, 70)
Stroke.Thickness = 1

-- Header
local Header = Instance.new("Frame", Main)
Header.Size = UDim2.new(1, 0, 0, 42)
Header.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
Header.BorderSizePixel = 0
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 10)

local TitleDot = Instance.new("Frame", Header)
TitleDot.Size = UDim2.new(0, 8, 0, 8)
TitleDot.Position = UDim2.new(0, 14, 0.5, -4)
TitleDot.BackgroundColor3 = Color3.fromRGB(0, 255, 140)
TitleDot.BorderSizePixel = 0
Instance.new("UICorner", TitleDot).CornerRadius = UDim.new(1, 0)

local Title = Instance.new("TextLabel", Header)
Title.Size = UDim2.new(1, -80, 1, 0)
Title.Position = UDim2.new(0, 30, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "onyx hub v67"
Title.TextColor3 = Color3.fromRGB(240, 240, 240)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Font = Enum.Font.GothamBold
Title.TextSize = 15

local FpsLabel = Instance.new("TextLabel", Header)
FpsLabel.Size = UDim2.new(0, 60, 1, 0)
FpsLabel.Position = UDim2.new(1, -88, 0, 0)
FpsLabel.BackgroundTransparency = 1
FpsLabel.Text = "60 fps"
FpsLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
FpsLabel.Font = Enum.Font.Gotham
FpsLabel.TextSize = 11

local MinBtn = Instance.new("TextButton", Header)
MinBtn.Size = UDim2.new(0, 26, 0, 26)
MinBtn.Position = UDim2.new(1, -32, 0.5, -13)
MinBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
MinBtn.Text = "−"
MinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 16
MinBtn.BorderSizePixel = 0
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 6)

-- Tab bar
local TabBar = Instance.new("Frame", Main)
TabBar.Size = UDim2.new(1, -20, 0, 32)
TabBar.Position = UDim2.new(0, 10, 0, 50)
TabBar.BackgroundTransparency = 1

local TabLayout = Instance.new("UIListLayout", TabBar)
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.Padding = UDim.new(0, 6)
TabLayout.SortOrder = Enum.SortOrder.LayoutOrder

-- Content area
local Content = Instance.new("Frame", Main)
Content.Size = UDim2.new(1, -20, 1, -94)
Content.Position = UDim2.new(0, 10, 0, 86)
Content.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
Content.BorderSizePixel = 0
Instance.new("UICorner", Content).CornerRadius = UDim.new(0, 8)

local Pages = {}

local function createPage(name)
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1, -12, 1, -12)
    page.Position = UDim2.new(0, 6, 0, 6)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 90)
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = false
    page.Parent = Content

    local layout = Instance.new("UIListLayout", page)
    layout.Padding = UDim.new(0, 5)
    layout.SortOrder = Enum.SortOrder.LayoutOrder

    local pad = Instance.new("UIPadding", page)
    pad.PaddingRight = UDim.new(0, 6)

    Pages[name] = page
    return page
end

-- Tab button
local function createTab(name)
    local btn = Instance.new("TextButton", TabBar)
    btn.Size = UDim2.new(0, 76, 1, 0)
    btn.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
    btn.Text = name
    btn.TextColor3 = Color3.fromRGB(200, 200, 200)
    btn.Font = Enum.Font.Gotham
    btn.TextSize = 11
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    btn.MouseButton1Click:Connect(function()
        for _, p in pairs(Pages) do p.Visible = false end
        for _, b in pairs(TabBar:GetChildren()) do
            if b:IsA("TextButton") then
                b.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
                b.TextColor3 = Color3.fromRGB(200, 200, 200)
            end
        end
        Pages[name].Visible = true
        btn.BackgroundColor3 = Color3.fromRGB(0, 170, 110)
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    end)
    return btn
end

-- Widgets
local function makeToggle(page, text, getter, setter)
    local row = Instance.new("Frame", page)
    row.Size = UDim2.new(1, 0, 0, 32)
    row.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
    row.BorderSizePixel = 0
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

    local label = Instance.new("TextLabel", row)
    label.Size = UDim2.new(1, -60, 1, 0)
    label.Position = UDim2.new(0, 12, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Color3.fromRGB(230, 230, 230)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Font = Enum.Font.Gotham
    label.TextSize = 12

    local sw = Instance.new("TextButton", row)
    sw.Size = UDim2.new(0, 40, 0, 20)
    sw.Position = UDim2.new(1, -52, 0.5, -10)
    sw.BackgroundColor3 = getter() and Color3.fromRGB(0, 170, 110) or Color3.fromRGB(50, 50, 60)
    sw.Text = ""
    sw.BorderSizePixel = 0
    sw.AutoButtonColor = false
    Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame", sw)
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = getter() and UDim2.new(0, 21, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    sw.MouseButton1Click:Connect(function()
        local newVal = not getter()
        setter(newVal)
        sw.BackgroundColor3 = newVal and Color3.fromRGB(0, 170, 110) or Color3.fromRGB(50, 50, 60)
        knob.Position = newVal and UDim2.new(0, 21, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
    end)
end

local function makeSlider(page, text, min, max, getter, setter)
    local row = Instance.new("Frame", page)
    row.Size = UDim2.new(1, 0, 0, 50)
    row.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
    row.BorderSizePixel = 0
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

    local label = Instance.new("TextLabel", row)
    label.Size = UDim2.new(1, -20, 0, 22)
    label.Position = UDim2.new(0, 12, 0, 2)
    label.BackgroundTransparency = 1
    label.Text = text .. " — " .. tostring(getter())
    label.TextColor3 = Color3.fromRGB(230, 230, 230)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Font = Enum.Font.Gotham
    label.TextSize = 12

    local track = Instance.new("Frame", row)
    track.Size = UDim2.new(1, -24, 0, 6)
    track.Position = UDim2.new(0, 12, 0, 32)
    track.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
    track.BorderSizePixel = 0
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame", track)
    fill.Size = UDim2.new((getter() - min) / (max - min), 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(0, 170, 110)
    fill.BorderSizePixel = 0
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local btn = Instance.new("TextButton", track)
    btn.Size = UDim2.new(1, 0, 1, 12)
    btn.Position = UDim2.new(0, 0, 0, -3)
    btn.BackgroundTransparency = 1
    btn.Text = ""

    btn.MouseButton1Down:Connect(function()
        local dragging = true
        local function update(input)
            local rel = math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
            local val = math.floor(min + (max - min) * rel)
            setter(val)
            fill.Size = UDim2.new(rel, 0, 1, 0)
            label.Text = text .. " — " .. tostring(val)
        end
        update({ Position = UserInputService:GetMouseLocation() })
        local conn1 = UserInputService.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseMovement and dragging then
                update(input)
            end
        end)
        local conn2 = UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = false
                conn1:Disconnect()
                conn2:Disconnect()
            end
        end)
    end)
end

-- Create pages
createPage("esp")
createPage("aim")
createPage("skill")
createPage("misc")

-- ESP page
local espPage = Pages["esp"]
makeToggle(espPage, "ESP Bật/Tắt", function() return Config.ESP.Enabled end, function(v) Config.ESP.Enabled = v end)
makeToggle(espPage, "Box", function() return Config.ESP.Box end, function(v) Config.ESP.Box = v end)
makeToggle(espPage, "Highlight Thân", function() return Config.ESP.BodyHighlight end, function(v)
    Config.ESP.BodyHighlight = v
    for _, hl in pairs(Highlights) do
        if hl then hl.Enabled = v and Config.ESP.Enabled end
    end
end)
makeToggle(espPage, "Tên", function() return Config.ESP.NameTags end, function(v) Config.ESP.NameTags = v end)
makeToggle(espPage, "Thanh Máu", function() return Config.ESP.HealthBars end, function(v) Config.ESP.HealthBars = v end)
makeToggle(espPage, "Khoảng Cách", function() return Config.ESP.Distance end, function(v) Config.ESP.Distance = v end)
makeToggle(espPage, "Fruit Đang Cầm", function() return Config.ESP.FruitHeld end, function(v) Config.ESP.FruitHeld = v end)
makeSlider(espPage, "Tầm ESP", 500, 4000, function() return Config.ESP.MaxDistance end, function(v) Config.ESP.MaxDistance = v end)

-- AIM page
local aimPage = Pages["aim"]
makeToggle(aimPage, "Aimbot (E)", function() return Config.Aim.Enabled end, function(v) Config.Aim.Enabled = v end)
makeToggle(aimPage, "Team Check", function() return Config.Aim.TeamCheck end, function(v) Config.Aim.TeamCheck = v end)
makeToggle(aimPage, "Line of Sight", function() return Config.Aim.LineOfSight end, function(v) Config.Aim.LineOfSight = v end)
makeToggle(aimPage, "Dự đoán vị trí", function() return Config.Predict.Enabled end, function(v) Config.Predict.Enabled = v end)
makeSlider(aimPage, "FOV", 40, 400, function() return Config.Aim.FOV end, function(v) Config.Aim.FOV = v end)
makeSlider(aimPage, "Smoothness %", 0, 100, function() return math.floor(Config.Aim.Smoothness * 100) end, function(v) Config.Aim.Smoothness = v / 100 end)
makeSlider(aimPage, "Tầm Aim", 100, 1500, function() return Config.Aim.MaxDistance end, function(v) Config.Aim.MaxDistance = v end)

-- SKILL page
local skillPage = Pages["skill"]
makeToggle(skillPage, "Skill Aim (Q)", function() return Config.Skill.Enabled end, function(v) Config.Skill.Enabled = v end)
makeToggle(skillPage, "Smart Face", function() return Config.Skill.SmartFace end, function(v) Config.Skill.SmartFace = v end)
makeToggle(skillPage, "Line of Sight", function() return Config.Skill.LineOfSight end, function(v) Config.Skill.LineOfSight = v end)
makeSlider(skillPage, "Tầm Skill", 20, 300, function() return Config.Skill.MaxDistance end, function(v) Config.Skill.MaxDistance = v end)
makeSlider(skillPage, "Delay (ms)", 100, 1000, function() return math.floor(Config.Skill.CastDelay * 1000) end, function(v) Config.Skill.CastDelay = v / 1000 end)

-- MISC page
local miscPage = Pages["misc"]
makeToggle(miscPage, "Hiện FPS", function() return Config.Misc.ShowFPS end, function(v) Config.Misc.ShowFPS = v end)
makeToggle(miscPage, "Fast Attack", function() return Config.Misc.FastAttack end, function(v) Config.Misc.FastAttack = v end)

-- Tab buttons
createTab("esp")
createTab("aim")
createTab("skill")
createTab("misc")

-- default active
Pages["esp"].Visible = true
TabBar:GetChildren()[1].BackgroundColor3 = Color3.fromRGB(0, 170, 110)
TabBar:GetChildren()[1].TextColor3 = Color3.fromRGB(255, 255, 255)

-- minimize
local minimized = false
MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    TabBar.Visible = not minimized
    Content.Visible = not minimized
    Main.Size = minimized and UDim2.new(0, 340, 0, 42) or UDim2.new(0, 340, 0, 440)
    MinBtn.Text = minimized and "+" or "−"
end)

-- ═══════════════════════════════════════════════════════════
-- PLAYER HOOKS
-- ═══════════════════════════════════════════════════════════

local function setupPlayer(player)
    if player == LocalPlayer then return end
    createESP(player)
    applyHighlight(player)

    player.CharacterAdded:Connect(function()
        task.wait(0.3)
        applyHighlight(player)
        createESP(player)
    end)
end

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(player)
    removeESP(player)
    removeHighlight(player)
end)

for _, p in pairs(Players:GetPlayers()) do
    setupPlayer(p)
end

-- ═══════════════════════════════════════════════════════════
-- LOOPS
-- ═══════════════════════════════════════════════════════════

RunService.RenderStepped:Connect(function()
    updateESP()

    for _, hl in pairs(Highlights) do
        if hl and hl.Parent then
            hl.Enabled = Config.ESP.Enabled and Config.ESP.BodyHighlight
            hl.FillColor = Config.ESP.HighlightColor
        end
    end

    if Config.Aim.Enabled and State.aimHeld then
        local target = getBestTarget()
        if target then
            State.lockedTarget = target.player
            aimAt(target)
        end
    else
        State.lockedTarget = nil
    end

    -- FPS counter
    State.fpsFrames += 1
    local now = tick()
    if now - State.fpsTime >= 1 then
        State.fps = State.fpsFrames
        State.fpsFrames = 0
        State.fpsTime = now
        if Config.Misc.ShowFPS then
            FpsLabel.Text = State.fps .. " fps"
        else
            FpsLabel.Text = ""
        end
    end
end)

RunService.Heartbeat:Connect(function()
    if not (Config.Skill.Enabled and State.skillHeld) then return end

    local now = tick()
    if now - State.lastCast < Config.Skill.CastDelay then return end

    local target = getNearestEnemy()
    if not target then return end

    if Config.Skill.SmartFace then faceTarget(target) end

    local key = Config.Skill.SkillKeys[State.castIndex]
    State.castIndex = State.castIndex % #Config.Skill.SkillKeys + 1

    pressKey(key)
    State.lastCast = now
end)

-- Fast attack
RunService.Heartbeat:Connect(function()
    if not Config.Misc.FastAttack then return end
    if not (Config.Aim.Enabled and State.aimHeld) then return end
    -- click nhẹ vào mục tiêu đang lock
    if State.lockedTarget then
        pcall(function()
            VirtualInputManager:SendMouseButtonEvent(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2, 0, true, game, 0)
            task.wait(0.02)
            VirtualInputManager:SendMouseButtonEvent(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2, 0, false, game, 0)
        end)
    end
end)

-- ═══════════════════════════════════════════════════════════
-- INPUT
-- ═══════════════════════════════════════════════════════════

UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Config.Aim.Keybind then State.aimHeld = true end
    if input.KeyCode == Config.Skill.Keybind then State.skillHeld = true end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == Config.Aim.Keybind then State.aimHeld = false end
    if input.KeyCode == Config.Skill.Keybind then State.skillHeld = false end
end)

-- ═══════════════════════════════════════════════════════════
-- BOOT
-- ═══════════════════════════════════════════════════════════

print("[onyx hub v67] loaded. E = aim, Q = skill. menu góc trái.")