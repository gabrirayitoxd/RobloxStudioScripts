-- Rivals Triggerbot + ESP (Luau)
-- Trigger: fires ONLY while right-click is held AND an enemy HEAD is on the exact center of the screen.
-- ESP: 2D boxes + name + distance on enemies (Drawing API).
-- Execute in your executor while in a Rivals server.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- ── config ──────────────────────────────────────────────────────────────
local MAX_DISTANCE   = 400        -- studs (shared)
local FIRE_COOLDOWN  = 0.08       -- seconds
local CENTER_RADIUS  = 10         -- pixels from exact screen center (smaller = stricter)
local TEAM_CHECK     = true

-- ESP
local ESP_ENABLED    = true
local ESP_MAX_DIST   = 400
local BOX_COLOR      = Color3.fromRGB(255, 60, 60)
local BOX_THICKNESS  = 1.5
local SHOW_NAME      = true
local SHOW_DISTANCE  = true
local SHOW_HEALTH    = true

-- ── state ───────────────────────────────────────────────────────────────
local lastFire = 0
local drawings = {} -- [player] = { box, name, dist, health }

local function isEnemy(player)
    if player == LocalPlayer then return false end
    local char = player.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end

    if TEAM_CHECK and player.Team and LocalPlayer.Team and player.Team == LocalPlayer.Team then
        return false
    end
    return true
end

local function clearDrawings(player)
    local d = drawings[player]
    if not d then return end
    for _, obj in pairs(d) do
        if obj and obj.Remove then
            pcall(function() obj:Remove() end)
        end
    end
    drawings[player] = nil
end

local function ensureDrawings(player)
    if drawings[player] then return drawings[player] end
    local d = {}
    d.box = Drawing.new("Square")
    d.box.Visible = false
    d.box.Color = BOX_COLOR
    d.box.Thickness = BOX_THICKNESS
    d.box.Filled = false
    d.box.Transparency = 1

    d.name = Drawing.new("Text")
    d.name.Visible = false
    d.name.Color = BOX_COLOR
    d.name.Size = 13
    d.name.Center = true
    d.name.Outline = true
    d.name.Font = 2

    d.dist = Drawing.new("Text")
    d.dist.Visible = false
    d.dist.Color = Color3.fromRGB(200, 200, 200)
    d.dist.Size = 12
    d.dist.Center = true
    d.dist.Outline = true
    d.dist.Font = 2

    d.health = Drawing.new("Text")
    d.health.Visible = false
    d.health.Color = Color3.fromRGB(80, 255, 80)
    d.health.Size = 12
    d.health.Center = true
    d.health.Outline = true
    d.health.Font = 2

    drawings[player] = d
    return d
end

local function updateESP()
    if not ESP_ENABLED then
        for player in pairs(drawings) do
            clearDrawings(player)
        end
        return
    end

    local center = Camera.ViewportSize / 2
    local camPos = Camera.CFrame.Position

    for _, player in ipairs(Players:GetPlayers()) do
        if not isEnemy(player) then
            clearDrawings(player)
            continue
        end

        local char = player.Character
        local head = char and char:FindFirstChild("Head")
        local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
        local hum = char and char:FindFirstChildOfClass("Humanoid")

        if not (head and root and hum) then
            clearDrawings(player)
            continue
        end

        local worldDist = (head.Position - camPos).Magnitude
        if worldDist > ESP_MAX_DIST then
            clearDrawings(player)
            continue
        end

        local topPos, onScreenTop = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.8, 0))
        local bottomPos, onScreenBot = Camera:WorldToViewportPoint(root.Position - Vector3.new(0, 2.5, 0))

        if not (onScreenTop or onScreenBot) then
            clearDrawings(player)
            continue
        end

        local height = math.abs(topPos.Y - bottomPos.Y)
        local width = height * 0.55
        local x = topPos.X - width / 2
        local y = topPos.Y

        local d = ensureDrawings(player)

        d.box.Size = Vector2.new(width, height)
        d.box.Position = Vector2.new(x, y)
        d.box.Visible = true

        if SHOW_NAME then
            d.name.Text = player.Name
            d.name.Position = Vector2.new(topPos.X, y - 16)
            d.name.Visible = true
        else
            d.name.Visible = false
        end

        if SHOW_DISTANCE then
            d.dist.Text = string.format("[%d]", math.floor(worldDist))
            d.dist.Position = Vector2.new(topPos.X, y + height + 2)
            d.dist.Visible = true
        else
            d.dist.Visible = false
        end

        if SHOW_HEALTH then
            local hp = math.floor(hum.Health)
            d.health.Text = tostring(hp)
            d.health.Color = Color3.fromRGB(
                math.clamp(255 - (hp / hum.MaxHealth) * 175, 80, 255),
                math.clamp((hp / hum.MaxHealth) * 255, 60, 255),
                60
            )
            d.health.Position = Vector2.new(x + width + 4, y + height * 0.35)
            d.health.Visible = true
        else
            d.health.Visible = false
        end
    end

    -- cleanup for players who left
    for player in pairs(drawings) do
        if not player.Parent or not isEnemy(player) then
            clearDrawings(player)
        end
    end
end

local function enemyHeadOnCenter()
    local center = Camera.ViewportSize / 2
    local bestDist = CENTER_RADIUS

    for _, player in ipairs(Players:GetPlayers()) do
        if isEnemy(player) then
            local head = player.Character and player.Character:FindFirstChild("Head")
            if head then
                local screenPos, onScreen = Camera:WorldToViewportPoint(head.Position)
                if onScreen then
                    local dist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
                    local worldDist = (head.Position - Camera.CFrame.Position).Magnitude
                    if dist <= bestDist and worldDist <= MAX_DISTANCE then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function fire()
    local char = LocalPlayer.Character
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if tool then
        tool:Activate()
    else
        mouse1click()
    end
end

-- ── loops ───────────────────────────────────────────────────────────────
RunService.RenderStepped:Connect(function()
    updateESP()

    -- hard gate: must be holding right mouse
    if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
        return
    end

    if enemyHeadOnCenter() then
        local now = tick()
        if now - lastFire >= FIRE_COOLDOWN then
            fire()
            lastFire = now
        end
    end
end)

Players.PlayerRemoving:Connect(function(player)
    clearDrawings(player)
end)

print("[Rivals Trigger + ESP] ready — head only trigger | hold RMB + head on center")
