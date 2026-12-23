-- Blox Fruits Aim + ESP | Onyx v67
-- Delta/Fluxus/Codex compatible

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- Settings
local CONFIG = {
    ESP = {
        Enabled = true,
        BoxColor = Color3.fromRGB(0, 255, 120),
        FillTransparency = 0.75,
        NameTags = true,
        HealthBars = true,
        MaxDistance = 2000,
    },
    AIM = {
        Enabled = true,
        Keybind = Enum.KeyCode.E,       -- hold to aim
        FOV = 150,                       -- pixel radius
        Smoothness = 0.25,               -- 0 = instant, 1 = slow
        MaxDistance = 500,
        VisibleOnly = false,
        TargetPart = "HumanoidRootPart",
    }
}

-- ============ ESP ============
local espCache = {}

local function createESP(player)
    if player == LocalPlayer then return end
    if espCache[player] then return end

    local box = Drawing.new("Square")
    box.Color = CONFIG.ESP.BoxColor
    box.Thickness = 1
    box.Filled = false
    box.Transparency = 1

    local fill = Drawing.new("Square")
    fill.Color = CONFIG.ESP.BoxColor
    fill.Thickness = 1
    fill.Filled = true
    fill.Transparency = CONFIG.ESP.FillTransparency

    local nameTag = Drawing.new("Text")
    nameTag.Size = 14
    nameTag.Center = true
    nameTag.Outline = true
    nameTag.Color = Color3.fromRGB(255, 255, 255)
    nameTag.Font = 2

    local healthBar = Drawing.new("Square")
    healthBar.Thickness = 1
    healthBar.Filled = true
    healthBar.Color = Color3.fromRGB(0, 255, 0)

    espCache[player] = {
        box = box, fill = fill, nameTag = nameTag, healthBar = healthBar
    }
end

local function removeESP(player)
    local data = espCache[player]
    if not data then return end
    for _, obj in pairs(data) do
        if obj.Remove then obj:Remove() end
    end
    espCache[player] = nil
end

local function updateESP()
    for player, data in pairs(espCache) do
        local char = player.Character
        if not char or not char:FindFirstChild("HumanoidRootPart") then
            data.box.Visible = false
            data.fill.Visible = false
            data.nameTag.Visible = false
            data.healthBar.Visible = false
            continue
        end

        local root = char.HumanoidRootPart
        local head = char:FindFirstChild("Head")
        local hum = char:FindFirstChild("Humanoid")
        if not head or not hum then
            data.box.Visible = false
            data.fill.Visible = false
            data.nameTag.Visible = false
            data.healthBar.Visible = false
            continue
        end

        local dist = (root.Position - Camera.CFrame.Position).Magnitude
        if dist > CONFIG.ESP.MaxDistance then
            data.box.Visible = false
            data.fill.Visible = false
            data.nameTag.Visible = false
            data.healthBar.Visible = false
            continue
        end

        local headScreen, headOn = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.5, 0))
        local rootScreen, rootOn = Camera:WorldToViewportPoint(root.Position - Vector3.new(0, 2.5, 0))

        if not (headOn and rootOn) then
            data.box.Visible = false
            data.fill.Visible = false
            data.nameTag.Visible = false
            data.healthBar.Visible = false
            continue
        end

        local height = math.abs(headScreen.Y - rootScreen.Y)
        local width = height * 0.55
        local x = headScreen.X - width / 2
        local y = headScreen.Y

        data.box.Size = Vector2.new(width, height)
        data.box.Position = Vector2.new(x, y)
        data.box.Visible = CONFIG.ESP.Enabled

        data.fill.Size = Vector2.new(width, height)
        data.fill.Position = Vector2.new(x, y)
        data.fill.Visible = CONFIG.ESP.Enabled

        data.nameTag.Text = string.format("%s [%d]", player.Name, math.floor(dist))
        data.nameTag.Position = Vector2.new(x + width / 2, y - 18)
        data.nameTag.Visible = CONFIG.ESP.Enabled and CONFIG.ESP.NameTags

        local healthPct = hum.Health / hum.MaxHealth
        data.healthBar.Size = Vector2.new(2, height * healthPct)
        data.healthBar.Position = Vector2.new(x - 5, y + height - height * healthPct)
        data.healthBar.Color = Color3.fromRGB(255 * (1 - healthPct), 255 * healthPct, 0)
        data.healthBar.Visible = CONFIG.ESP.Enabled and CONFIG.ESP.HealthBars
    end
end

-- ============ AIM ============
local aimHeld = false

local function getBestTarget()
    local closest, closestDist = nil, CONFIG.AIM.FOV
    for _, player in pairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        local char = player.Character
        if not char then continue end
        local part = char:FindFirstChild(CONFIG.AIM.TargetPart) or char:FindFirstChild("Head")
        local hum = char:FindFirstChild("Humanoid")
        if not part or not hum or hum.Health <= 0 then continue end

        local dist = (part.Position - Camera.CFrame.Position).Magnitude
        if dist > CONFIG.AIM.MaxDistance then continue end

        if CONFIG.AIM.VisibleOnly then
            local ray = Ray.new(Camera.CFrame.Position, part.Position - Camera.CFrame.Position)
            local hit = Workspace:FindPartOnRayWithIgnoreList(ray, {LocalPlayer.Character, char})
            if hit then continue end
        end

        local screen, on = Camera:WorldToViewportPoint(part.Position)
        if not on then continue end

        local center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
        local delta = Vector2.new(screen.X, screen.Y) - center
        local distPx = delta.Magnitude
        if distPx < closestDist then
            closestDist = distPx
            closest = part
        end
    end
    return closest
end

local function aimAt(target)
    if not target then return end
    local targetPos = target.Position
    local current = Camera.CFrame.LookVector
    local desired = (targetPos - Camera.CFrame.Position).Unit
    local smooth = CONFIG.AIM.Smoothness
    local newDir = current:Lerp(desired, 1 - smooth)
    Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, Camera.CFrame.Position + newDir)
end

-- ============ Loop ============
RunService.RenderStepped:Connect(function()
    updateESP()

    if CONFIG.AIM.Enabled and aimHeld then
        local target = getBestTarget()
        if target then
            aimAt(target)
        end
    end
end)

Players.PlayerAdded:Connect(createESP)
Players.PlayerRemoving:Connect(removeESP)
for _, p in pairs(Players:GetPlayers()) do createESP(p) end

-- Keybind listener
game:GetService("UserInputService").InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == CONFIG.AIM.Keybind then aimHeld = true end
end)
game:GetService("UserInputService").InputEnded:Connect(function(input)
    if input.KeyCode == CONFIG.AIM.Keybind then aimHeld = false end
end)

print("[Onyx v67] Blox Fruits aim + esp loaded. Hold E to aim.")