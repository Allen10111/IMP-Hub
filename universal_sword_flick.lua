-- Built by Olivia — https://discord.gg/ojailbreaks
-- Allen Scripts / headless sword-activation character and camera yaw.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local settingsAvailable, userGameSettings = pcall(function()
    return UserSettings():GetService("UserGameSettings")
end)
local player = Players.LocalPlayer
local env = type(getgenv) == "function" and getgenv() or _G
local previous = env.__ALLEN_SWORD_FLICK
if previous and type(previous.Destroy) == "function" then previous:Destroy() end

local State = {HubOnly = true, Enabled = false, Destroyed = false, DurationMs = 240, Angle = 45, Status = "Off", Flicks = 0}
local binding = "AllenSwordFlick_" .. HttpService:GenerateGUID(false)
local beforeBinding, afterBinding = binding .. "_Before", binding .. "_After"
local active, character = nil, nil
local connections, characterConnections, tools = {}, {}, {}

local function disconnect(list)
    for _, connection in ipairs(list) do connection:Disconnect() end
    table.clear(list)
end

local function clearLegacy(container)
    if not container then return end
    for _, tool in ipairs(container:GetChildren()) do
        if tool:IsA("Tool") then
            local old = tool:FindFirstChild("__OliviaSwordFlick")
            if old then old:Destroy() end
        end
    end
end
clearLegacy(player.Character)
clearLegacy(player:FindFirstChildOfClass("Backpack"))

local function shiftLocked()
    local camera = workspace.CurrentCamera
    -- LockCenter also occurs in first person; it is not sufficient by itself.
    return settingsAvailable and userGameSettings ~= nil and camera ~= nil
        and player.CameraMode ~= Enum.CameraMode.LockFirstPerson
        and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
        and userGameSettings.RotationType == Enum.RotationType.CameraRelative
        and (camera.CFrame.Position - camera.Focus.Position).Magnitude > 1
end

local function clearCameraOffset(flick)
    if flick.lastApplied and flick.camera.Parent and flick.camera.CFrame == flick.lastApplied then
        flick.camera.CFrame = flick.cleanCamera
    end
    flick.lastApplied, flick.cleanCamera = nil, nil
end

local function stopFlick()
    local flick = active
    if not flick then return end
    active = nil
    RunService:UnbindFromRenderStep(beforeBinding)
    RunService:UnbindFromRenderStep(afterBinding)
    if flick.died then flick.died:Disconnect() end
    clearCameraOffset(flick)
    if flick.root.Parent == flick.character and flick.humanoid.Health > 0 then
        flick.root.CFrame = CFrame.new(flick.root.Position) * flick.rotation
    end
    if flick.humanoid.Parent then flick.humanoid.AutoRotate = flick.autoRotate end
    State.Status = State.Enabled and "Ready · activate a sword" or "Off"
end

local function valid(flick)
    return State.Enabled and not State.Destroyed and player.Character == flick.character
        and flick.tool.Parent == flick.character and flick.character.Parent ~= nil
        and flick.root.Parent == flick.character and not flick.root.Anchored
        and flick.humanoid.Parent == flick.character and flick.humanoid.Health > 0 and not flick.humanoid.Sit
        and workspace.CurrentCamera == flick.camera
        and flick.camera.CameraType ~= Enum.CameraType.Scriptable
        and shiftLocked()
end

local function smoothstep(t) return t * t * (3 - 2 * t) end
local function angleAt(progress, angle)
    if progress < 0.25 then return angle * smoothstep(progress / 0.25) end
    if progress < 0.75 then return angle - 2 * angle * smoothstep((progress - 0.25) / 0.5) end
    return -angle * (1 - smoothstep((progress - 0.75) / 0.25))
end

local function activate(tool)
    if active or not State.Enabled or State.Destroyed then return end
    if not shiftLocked() then State.Status = "Enable shift lock"; return end
    local c = player.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    local r = c and c:FindFirstChild("HumanoidRootPart")
    local camera = workspace.CurrentCamera
    if not c or tool.Parent ~= c or not h or h.Health <= 0 or h.Sit
        or not r or not r:IsA("BasePart") or r.Anchored
        or not camera or camera.CameraType == Enum.CameraType.Scriptable then return end
    local flick = {character = c, humanoid = h, root = r, camera = camera, tool = tool,
        rotation = r.CFrame.Rotation, autoRotate = h.AutoRotate, progress = 0, targetProgress = 0, boundary = 1, angle = 0,
        amplitude = math.rad(State.Angle)}
    active = flick
    State.Flicks = State.Flicks + 1
    State.Status = "Flicking"
    h.AutoRotate = false
    flick.died = h.Died:Connect(stopFlick)
    RunService:BindToRenderStep(beforeBinding, Enum.RenderPriority.Camera.Value - 1, function(dt)
        if active ~= flick then return end
        clearCameraOffset(flick)
        if not valid(flick) then stopFlick(); return end
        -- Integrate time so changing duration mid-flick never jumps the phase backwards.
        flick.targetProgress = math.min(1, flick.targetProgress + math.clamp(dt, 0, 1) * 1000 / State.DurationMs)
        -- Even a sub-frame request must show left and right before returning to centre.
        local boundary = flick.boundary == 1 and 0.25 or flick.boundary == 2 and 0.75 or 1
        flick.progress = math.min(flick.targetProgress, boundary)
        if flick.progress >= boundary then flick.boundary = flick.boundary + 1 end
        if flick.progress >= 1 then stopFlick(); return end
        flick.angle = angleAt(flick.progress, flick.amplitude)
        flick.root.CFrame = CFrame.new(flick.root.Position) * CFrame.Angles(0, flick.angle, 0) * flick.rotation
    end)
    RunService:BindToRenderStep(afterBinding, Enum.RenderPriority.Camera.Value + 1, function()
        if active ~= flick then return end
        if not valid(flick) then stopFlick(); return end
        flick.cleanCamera = camera.CFrame
        local pivot = CFrame.new(camera.Focus.Position)
        camera.CFrame = pivot * CFrame.Angles(0, flick.angle, 0) * pivot:Inverse() * flick.cleanCamera
        flick.lastApplied = camera.CFrame
    end)
end

local function unbindTool(tool)
    local list = tools[tool]
    if list then disconnect(list); tools[tool] = nil end
    if active and active.tool == tool then stopFlick() end
end

local function bindTool(tool)
    -- Tool has no universal sword-type marker; bind activation without name assumptions.
    if tools[tool] or not tool:IsA("Tool") then return end
    local old = tool:FindFirstChild("__OliviaSwordFlick")
    if old then old:Destroy() end
    tools[tool] = {
        tool.Activated:Connect(function() activate(tool) end),
        tool.Unequipped:Connect(function() if active and active.tool == tool then stopFlick() end end),
        tool.Destroying:Connect(function() unbindTool(tool) end),
    }
end

local function watchCharacter(c)
    stopFlick()
    disconnect(characterConnections)
    for tool in pairs(tools) do unbindTool(tool) end
    character = c
    if not State.Enabled or not c then return end
    clearLegacy(c)
    characterConnections = {
        c.ChildAdded:Connect(bindTool),
        c.ChildRemoved:Connect(unbindTool),
    }
    for _, tool in ipairs(c:GetChildren()) do bindTool(tool) end
    State.Status = "Ready · activate a sword"
end

function State:SetDurationMs(value)
    value = tonumber(value)
    if self.Destroyed or not value or value ~= value or value == math.huge or value == -math.huge then return false end
    self.DurationMs = math.clamp(math.floor(value + 0.5), 1, 2000)
    return true
end

function State:SetAngle(value)
    value = tonumber(value)
    if self.Destroyed or not value or value ~= value or value == math.huge or value == -math.huge then return false end
    self.Angle = math.clamp(value, 1, 180)
    return true
end

function State:SetEnabled(value)
    if self.Destroyed then return end
    value = value == true
    if self.Enabled == value then return end
    self.Enabled = value
    watchCharacter(value and player.Character or nil)
    self.Status = value and (character and "Ready · activate a sword" or "Waiting for character") or "Off"
end

function State:GetSnapshot()
    local locked = shiftLocked()
    local status = self.Enabled and not active and (locked and "Ready · activate a sword" or "Enable shift lock") or self.Status
    return {Enabled = self.Enabled, Status = status, ShiftLocked = locked, DurationMs = self.DurationMs, Angle = self.Angle,
        Duration = self.DurationMs / 1000, Flicks = self.Flicks, Flicking = active ~= nil}
end

function State:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false)
    self.Destroyed = true
    disconnect(connections)
    if env.__ALLEN_SWORD_FLICK == self then env.__ALLEN_SWORD_FLICK = nil end
end

connections = {
    player.CharacterAdded:Connect(function(c) if State.Enabled then watchCharacter(c) end end),
    player.CharacterRemoving:Connect(function(c) if character == c then watchCharacter(nil) end end),
}
env.__ALLEN_SWORD_FLICK = State
return State
