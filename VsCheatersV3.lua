-- Rivals Ragebot | Xeno
-- TP + forced head lock + 0.02s fire + death jump spam
-- PC: Z | Mobile: button
-- Stronger aim: ignores look direction, always locks head even if target is behind

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local enabled = true
local toggleKey = Enum.KeyCode.Z
local behindOffset = 2.6
local heightOffset = 0.4
local fireInterval = 0.02

-- aim strength
local maxAimDistance = 450          -- how far it will still lock + shoot
local forceCameraEveryFrame = true  -- hard lock every Heartbeat
local silentExtra = true            -- also nudge camera origin slightly toward target for better hitreg

local lastFire = 0
local side = 1
local reloading = false
local isDead = false
local jumpSpamConn = nil

local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local function isAlive(char)
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health > 0
end

local function getClosest()
    local myChar = LocalPlayer.Character
    if not myChar or not myChar:FindFirstChild("HumanoidRootPart") then return nil end

    local myRoot = myChar.HumanoidRootPart
    local closest, closestDist = nil, math.huge

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character and isAlive(plr.Character) then
            if plr.Team == LocalPlayer.Team and LocalPlayer.Team ~= nil then
                continue
            end

            local root = plr.Character:FindFirstChild("HumanoidRootPart")
            local head = plr.Character:FindFirstChild("Head")
            if root and head then
                local dist = (root.Position - myRoot.Position).Magnitude
                if dist < closestDist and dist <= maxAimDistance then
                    closestDist = dist
                    closest = plr
                end
            end
        end
    end
    return closest
end

local function isReloading()
    local char = LocalPlayer.Character
    if not char then return false end
    local tool = char:FindFirstChildOfClass("Tool")
    if not tool then return false end

    for _, v in ipairs(tool:GetDescendants()) do
        local n = v.Name:lower()
        if v:IsA("BoolValue") and (n:find("reload") or n:find("reloading")) then
            if v.Value == true then return true end
        end
        if (v:IsA("NumberValue") or v:IsA("IntValue")) and n:find("ammo") then
            if v.Value <= 0 then return true end
        end
    end

    local ok, val = pcall(function()
        return tool:GetAttribute("Reloading") or tool:GetAttribute("IsReloading")
    end)
    if ok and val == true then return true end

    return false
end

local function fireOnce()
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
end

local function spamJump(state)
    if jumpSpamConn then
        jumpSpamConn:Disconnect()
        jumpSpamConn = nil
    end
    if not state then return end

    jumpSpamConn = RunService.Heartbeat:Connect(function()
        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
        task.wait(0.05)
        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
    end)
end

local function onCharacter(char)
    isDead = false
    spamJump(false)

    local hum = char:WaitForChild("Humanoid", 8)
    if not hum then return end

    hum.Died:Connect(function()
        isDead = true
        spamJump(true) -- start space spam on death
    end)

    -- also catch health-based death in case Died is delayed
    hum.HealthChanged:Connect(function(h)
        if h <= 0 and not isDead then
            isDead = true
            spamJump(true)
        elseif h > 0 and isDead then
            isDead = false
            spamJump(false)
        end
    end)
end

if LocalPlayer.Character then
    onCharacter(LocalPlayer.Character)
end
LocalPlayer.CharacterAdded:Connect(onCharacter)

local function updateButtonVisual(btn)
    if enabled then
        btn.BackgroundColor3 = Color3.fromRGB(40, 180, 80)
        btn.Text = "RAGE: ON"
    else
        btn.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
        btn.Text = "RAGE: OFF"
    end
end

if isMobile then
    local gui = Instance.new("ScreenGui")
    gui.Name = "RagebotToggle"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = PlayerGui

    local btn = Instance.new("TextButton")
    btn.Name = "Toggle"
    btn.Size = UDim2.new(0, 140, 0, 48)
    btn.Position = UDim2.new(1, -160, 0.5, -24)
    btn.BackgroundColor3 = Color3.fromRGB(40, 180, 80)
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 18
    btn.Text = "RAGE: ON"
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = btn

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(0, 0, 0)
    stroke.Thickness = 1.5
    stroke.Transparency = 0.4
    stroke.Parent = btn

    btn.MouseButton1Click:Connect(function()
        enabled = not enabled
        updateButtonVisual(btn)
        print("[Ragebot]", enabled and "ON" or "OFF")
    end)

    task.spawn(function()
        while gui.Parent do
            updateButtonVisual(btn)
            task.wait(0.25)
        end
    end)
end

RunService.Heartbeat:Connect(function()
    if not enabled or isDead then return end

    local target = getClosest()
    if not target or not target.Character then return end

    local myChar = LocalPlayer.Character
    if not myChar or not myChar:FindFirstChild("HumanoidRootPart") then return end

    local enemyRoot = target.Character:FindFirstChild("HumanoidRootPart")
    local enemyHead = target.Character:FindFirstChild("Head")
    if not enemyRoot or not enemyHead then return end

    local currentlyReloading = isReloading()
    if currentlyReloading and not reloading then
        side = -side
        reloading = true
    elseif not currentlyReloading then
        reloading = false
    end

    -- TP behind (or in front if flipped)
    local offsetZ = behindOffset * side
    myChar.HumanoidRootPart.CFrame = enemyRoot.CFrame * CFrame.new(0, heightOffset, offsetZ)

    -- hard head lock every frame — works even if you were looking the opposite way
    if forceCameraEveryFrame then
        local camPos = Camera.CFrame.Position
        if silentExtra then
            -- pull camera origin a bit closer / toward head for better bullet registration
            local toHead = (enemyHead.Position - camPos)
            if toHead.Magnitude > 1 then
                camPos = camPos + toHead.Unit * math.min(2.5, toHead.Magnitude * 0.15)
            end
        end
        Camera.CFrame = CFrame.lookAt(camPos, enemyHead.Position)
    end

    local now = tick()
    if now - lastFire >= fireInterval then
        lastFire = now
        fireOnce()
    end
end)

UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if input.KeyCode == toggleKey then
        enabled = not enabled
        print("[Ragebot]", enabled and "ON" or "OFF")
    end
end)

print("[Ragebot] loaded | Z / button | death = Space spam | hard head lock")
