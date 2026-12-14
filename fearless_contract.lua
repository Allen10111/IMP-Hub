-- Built by Olivia — https://discord.gg/ojailbreaks
-- Allen Scripts / Fearless Contract controllers. Loading this module does not enable a feature.
local M = {}
local Schema = {
    AimFov = {"number", 160, 20, 600}, AimRange = {"number", 1000, 25, 3000},
    AimResponseMs = {"number", 80, 0, 500}, AimPredictionMs = {"number", 0, 0, 250},
    AimPart = {"choice", "Head", {"Head", "Torso"}},
    AimOrigin = {"choice", "Center", {"Center", "Mouse"}},
    AimActivation = {"choice", "Right Mouse", {"Right Mouse", "Left Mouse", "Left Alt", "Always"}},
    AimTeamCheck = {"boolean", true}, AimWallCheck = {"boolean", true}, FovVisible = {"boolean", false},
    SilentChance = {"number", 100, 0, 100},
    ESPRange = {"number", 1500, 25, 5000}, ESPUpdateMs = {"number", 100, 50, 1000},
    ESPTeamCheck = {"boolean", true}, ESPNametags = {"boolean", true},
    ESPDistance = {"boolean", true}, ESPHealth = {"boolean", true},
    ESPHighlight = {"boolean", true}, ESPThroughWalls = {"boolean", true},
    ESPColor = {"color", "ff6969"}, ESPFillAlpha = {"number", 75, 0, 100},
    JumpVelocity = {"number", 55, 20, 150}, JumpCooldownMs = {"number", 150, 50, 1000},
}
M.Schema = Schema
local Policy = {}
M.Policy = Policy

function Policy.Normalize(key, value)
    local spec = Schema[key]
    if not spec then return nil, "Unknown setting: " .. tostring(key) end
    if spec[1] == "number" then
        value = tonumber(value)
        if not value or value ~= value or value == math.huge or value == -math.huge then return nil, "Invalid number" end
        return math.clamp(math.floor(value + 0.5), spec[3], spec[4])
    elseif spec[1] == "boolean" then
        if type(value) ~= "boolean" then return nil, "Expected a boolean" end
        return value
    elseif spec[1] == "choice" then
        for _, choice in ipairs(spec[3]) do if value == choice then return value end end
        return nil, "Invalid choice"
    elseif spec[1] == "color" then
        if typeof(value) == "Color3" then return value:ToHex() end
        if type(value) == "string" then
            local hex = value:gsub("^#", "")
            if #hex == 6 and hex:match("^%x+$") then return hex:lower() end
        end
        return nil, "Expected a colour"
    end
    return nil, "Unsupported setting"
end

function Policy.Gain(milliseconds, dt)
    if milliseconds <= 0 then return 1 end
    return 1 - math.exp(-math.clamp(dt, 0, 0.1) * 1000 / milliseconds)
end

function Policy.Eligible(candidate, config)
    return candidate.Alive == true and candidate.Distance >= 0 and candidate.Distance <= config.AimRange
        and candidate.Pixels >= 0 and candidate.Pixels <= config.AimFov
        and (not config.AimTeamCheck or not candidate.SameTeam)
end

function Policy.Chance(percent, roll) return percent >= 100 or percent > 0 and roll < percent / 100 end

function Policy.LookDelta(current, desired)
    local pitch = math.asin(math.clamp(desired.Y, -1, 1)) - math.asin(math.clamp(current.Y, -1, 1))
    local yaw = math.atan2(-desired.X, -desired.Z) - math.atan2(-current.X, -current.Z)
    return pitch, (yaw + math.pi) % (2 * math.pi) - math.pi
end

-- Only the inspected Weapon controller receives the substituted aim frame.
-- No remote calls are created or replayed, and no global raycast hook is installed.
function M.InstallSilent(native, weaponScript, callbacks)
    assert(type(native) == "table" and type(native.aimCFrame) == "function", "Native camera aim API is unavailable")
    assert(not table.isfrozen(native), "Native camera table is read-only")
    assert(weaponScript ~= nil and type(callbacks.Caller) == "function", "Weapon caller scope is unavailable")
    local original = native.aimCFrame
    local handle = {Destroyed = false, Redirects = 0}
    local wrapper
    wrapper = function(...)
        local base = original(...)
        if handle.Destroyed or typeof(base) ~= "CFrame" then return base end
        local enabledOK, enabled = pcall(callbacks.Enabled)
        if not enabledOK or not enabled then return base end
        local callerOK, caller = pcall(callbacks.Caller)
        if not callerOK or caller ~= weaponScript then return base end
        local chanceOK, chance = pcall(callbacks.Chance)
        if not chanceOK or not chance then return base end
        local ok, point = pcall(callbacks.Target, base.Position)
        if not ok or typeof(point) ~= "Vector3" or point.X ~= point.X or point.Y ~= point.Y or point.Z ~= point.Z
            or math.abs(point.X) > 1e8 or math.abs(point.Y) > 1e8 or math.abs(point.Z) > 1e8
            or (point - base.Position).Magnitude < 0.001 then return base end
        handle.Redirects = handle.Redirects + 1
        return CFrame.lookAt(base.Position, point)
    end
    function handle:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true
        if native.aimCFrame == wrapper then native.aimCFrame = original end
    end
    handle.Original = original
    native.aimCFrame = wrapper
    return handle
end

function M.Create(options)
    options = options or {}
    assert(game.GameId == 10768266283, "Open Fearless Contract first")
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS = game:GetService("UserInputService")
    local GuiService = game:GetService("GuiService")
    local HttpService = game:GetService("HttpService")
    local player = Players.LocalPlayer
    local env = type(getgenv) == "function" and getgenv() or _G
    local old = env.__ALLEN_FEARLESS_CONTRACT
    if old and type(old.Destroy) == "function" then old:Destroy() end
    local config = {}
    for key, spec in pairs(Schema) do config[key] = spec[2] end
    local app = {HubOnly = true, Destroyed = false, Config = config, Schema = Schema,
        Features = {aimbot = false, esp = false, silent = false, infjump = false},
        LastError = "", TargetName = "None", Jumps = 0, Redirects = 0}
    local connections, esp = {}, {}
    local native, weaponScript, silent, overlay, circle
    local espElapsed, lastJump = 0, -math.huge
    local renderName = "AllenFearlessContract_" .. HttpService:GenerateGUID(false)

    local function alive(p)
        local character = p.Character
        local h = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not character or not character.Parent or not h or h.Health <= 0 or not root
            or not root:IsA("BasePart") or p:GetAttribute("Alive") == false then return end
        return character, h, root
    end
    local function sameTeam(p)
        return player.Team ~= nil and p.Team ~= nil and player.Team == p.Team
    end
    local function inputBlocked()
        return UIS:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen
            or player:GetAttribute("TacticalMenuOpen") == true or player:GetAttribute("GamepadMenuOpen") == true
    end
    local function activationHeld()
        if config.AimActivation == "Always" then return true end
        if config.AimActivation == "Left Alt" then return UIS:IsKeyDown(Enum.KeyCode.LeftAlt) end
        return UIS:IsMouseButtonPressed(config.AimActivation == "Right Mouse" and Enum.UserInputType.MouseButton2 or Enum.UserInputType.MouseButton1)
    end
    local function screenOrigin(camera)
        if config.AimOrigin == "Mouse" then
            local inset = GuiService:GetGuiInset()
            return UIS:GetMouseLocation() - inset
        end
        return camera.ViewportSize * 0.5
    end
    local function aimPart(character)
        if config.AimPart == "Head" then return character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart") end
        return character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or character:FindFirstChild("HumanoidRootPart")
    end
    local function visible(character, point, origin)
        if not config.AimWallCheck then return true end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        local excluded = {workspace.CurrentCamera, character}
        if player.Character then excluded[#excluded + 1] = player.Character end
        params.FilterDescendantsInstances = excluded
        params.RespectCanCollide = true
        return workspace:Raycast(origin, point - origin, params) == nil
    end
    local function target(origin)
        local camera = workspace.CurrentCamera
        if not camera or not alive(player) or inputBlocked() then return end
        local candidates = {}
        local anchor = screenOrigin(camera)
        local now = workspace:GetServerTimeNow()
        local list = Players:GetPlayers()
        for i = 1, math.min(#list, 256) do
            local p = list[i]
            if p ~= player then
                local character = alive(p)
                local part = character and aimPart(character)
                local immune = character and character:GetAttribute("SpawnImmuneUntil")
                if part and part:IsA("BasePart") and (type(immune) ~= "number" or now >= immune) then
                    local point = part.Position + part.AssemblyLinearVelocity * (config.AimPredictionMs / 1000)
                    local projected, onScreen = camera:WorldToViewportPoint(point)
                    if onScreen and projected.Z > 0 then
                        local entry = {Alive = true, Distance = (point - origin).Magnitude,
                            Pixels = (Vector2.new(projected.X, projected.Y) - anchor).Magnitude,
                            SameTeam = sameTeam(p), Point = point, Character = character, Player = p}
                        if Policy.Eligible(entry, config) then candidates[#candidates + 1] = entry end
                    end
                end
            end
        end
        table.sort(candidates, function(a, b)
            if a.Pixels == b.Pixels then return a.Player.UserId < b.Player.UserId end
            return a.Pixels < b.Pixels
        end)
        for i = 1, math.min(#candidates, 16) do
            local entry = candidates[i]
            if visible(entry.Character, entry.Point, origin) then return entry end
        end
    end
    local function getNative()
        if native and weaponScript and weaponScript.Parent then return native, weaponScript end
        local scripts = player:FindFirstChild("PlayerScripts")
        local client = scripts and scripts:FindFirstChild("Client")
        local controllers = client and client:FindFirstChild("Controllers")
        local cameraModule = controllers and controllers:FindFirstChild("Camera")
        weaponScript = controllers and controllers:FindFirstChild("Weapon")
        assert(cameraModule and weaponScript, "Fearless Contract weapon controllers are not ready")
        native = require(cameraModule)
        assert(type(native) == "table" and type(native.aimCFrame) == "function", "Fearless Contract camera API changed")
        return native, weaponScript
    end
    local function clearESP()
        for p, entry in pairs(esp) do
            if entry.Highlight then entry.Highlight:Destroy() end
            if entry.Label then entry.Label:Destroy() end
            esp[p] = nil
        end
    end
    local function removeESP(p)
        local entry = esp[p]
        if not entry then return end
        if entry.Highlight then entry.Highlight:Destroy() end
        if entry.Label then entry.Label:Destroy() end
        esp[p] = nil
    end
    local function updateESP()
        local _, _, localRoot = alive(player)
        local camera = workspace.CurrentCamera
        local origin = localRoot and localRoot.Position or camera and camera.CFrame.Position
        if not origin then clearESP(); return end
        local seen = {}
        local colour = Color3.fromHex(config.ESPColor)
        local list = Players:GetPlayers()
        for i = 1, math.min(#list, 256) do
            local p = list[i]
            if p ~= player then
                local character, humanoid, root = alive(p)
                local distance = root and (root.Position - origin).Magnitude
                if character and distance <= config.ESPRange and (not config.ESPTeamCheck or not sameTeam(p)) then
                    seen[p] = true
                    local entry = esp[p]
                    if not entry or entry.Character ~= character then
                        removeESP(p)
                        entry = {Character = character}
                        esp[p] = entry
                    end
                    if config.ESPHighlight then
                        if not entry.Highlight then
                            entry.Highlight = Instance.new("Highlight")
                            entry.Highlight.Name = "AllenFearlessContractHighlight"
                            entry.Highlight.Adornee = character
                            entry.Highlight.Parent = options.Gui or player:FindFirstChildOfClass("PlayerGui")
                        end
                        entry.Highlight.FillColor = colour
                        entry.Highlight.OutlineColor = colour
                        entry.Highlight.FillTransparency = config.ESPFillAlpha / 100
                        entry.Highlight.DepthMode = config.ESPThroughWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
                    elseif entry.Highlight then entry.Highlight:Destroy(); entry.Highlight = nil end
                    if config.ESPNametags or config.ESPDistance or config.ESPHealth then
                        if not entry.Label then
                            local label = Instance.new("BillboardGui")
                            label.Name = "AllenFearlessContractTag"
                            label.Size = UDim2.fromOffset(230, 44)
                            label.StudsOffset = Vector3.new(0, 3.2, 0)
                            label.Parent = options.Gui or player:FindFirstChildOfClass("PlayerGui")
                            local text = Instance.new("TextLabel")
                            text.Name = "Info"; text.Size = UDim2.fromScale(1, 1)
                            text.BackgroundTransparency = 1; text.Font = Enum.Font.GothamMedium
                            text.TextSize = 13; text.TextStrokeTransparency = 0.2
                            text.Parent = label
                            entry.Label = label
                        end
                        entry.Label.Adornee = root
                        entry.Label.AlwaysOnTop = config.ESPThroughWalls
                        entry.Label.MaxDistance = config.ESPRange
                        local text = {}
                        if config.ESPNametags then text[#text + 1] = p.DisplayName end
                        if config.ESPDistance then text[#text + 1] = string.format("%.0f studs", distance) end
                        if config.ESPHealth then text[#text + 1] = string.format("%.0f HP", humanoid.Health) end
                        entry.Label.Info.Text = table.concat(text, " · ")
                        entry.Label.Info.TextColor3 = colour
                    elseif entry.Label then entry.Label:Destroy(); entry.Label = nil end
                end
            end
        end
        for p in pairs(esp) do if not seen[p] then removeESP(p) end end
    end
    local function updateCircle(camera)
        local shown = config.FovVisible and (app.Features.aimbot or app.Features.silent) and camera ~= nil
        if not shown then if circle then circle.Visible = false end; return end
        if not overlay then
            overlay = Instance.new("ScreenGui")
            overlay.Name = "AllenFearlessContractFOV"; overlay.ResetOnSpawn = false; overlay.IgnoreGuiInset = false
            overlay.DisplayOrder = 999990; overlay.Parent = player:FindFirstChildOfClass("PlayerGui")
            circle = Instance.new("Frame")
            circle.Name = "FOV"; circle.AnchorPoint = Vector2.new(0.5, 0.5)
            circle.BackgroundTransparency = 1; circle.BorderSizePixel = 0; circle.Parent = overlay
            local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(1, 0); corner.Parent = circle
            local stroke = Instance.new("UIStroke"); stroke.Color = Color3.fromRGB(225, 225, 235)
            stroke.Thickness = 1; stroke.Transparency = 0.2; stroke.Parent = circle
        end
        local point = screenOrigin(camera)
        circle.Position = UDim2.fromOffset(point.X, point.Y)
        circle.Size = UDim2.fromOffset(config.AimFov * 2, config.AimFov * 2)
        circle.Visible = true
    end

    function app:Set(key, value)
        if self.Destroyed then return false, "Unloaded" end
        local normalized, err = Policy.Normalize(key, value)
        if normalized == nil then return false, err end
        config[key] = normalized
        espElapsed = 1
        return true
    end
    function app:SetEnabled(feature, value)
        if self.Destroyed or self.Features[feature] == nil then return false, "Unknown feature" end
        value = value == true
        if self.Features[feature] == value then return true end
        if feature == "silent" and value then
            local ok, result = pcall(function()
                assert(type(getcallingscript) == "function", "Silent aim requires getcallingscript")
                local cameraAPI, weapon = getNative()
                return M.InstallSilent(cameraAPI, weapon, {
                    Caller = getcallingscript,
                    Enabled = function() return not self.Destroyed and self.Features.silent end,
                    Chance = function() return Policy.Chance(config.SilentChance, math.random()) end,
                    Target = function(origin) local selected = target(origin); return selected and selected.Point end,
                })
            end)
            if not ok then self.LastError = tostring(result); return false, self.LastError end
            silent = result
        elseif feature == "silent" and silent then
            self.Redirects = self.Redirects + silent.Redirects
            silent:Destroy(); silent = nil
        elseif feature == "esp" and not value then clearESP() end
        self.Features[feature] = value
        self.LastError = ""
        espElapsed = 1
        return true
    end
    function app:GetSnapshot()
        local count = 0
        for _ in pairs(esp) do count = count + 1 end
        return {Destroyed = self.Destroyed, Features = table.clone(self.Features), Target = self.TargetName,
            ESPCount = count, Jumps = self.Jumps, Redirects = self.Redirects + (silent and silent.Redirects or 0), Error = self.LastError}
    end
    function app:Destroy()
        if self.Destroyed then return end
        for feature in pairs(self.Features) do self:SetEnabled(feature, false) end
        self.Destroyed = true
        RunService:UnbindFromRenderStep(renderName)
        for _, connection in ipairs(connections) do connection:Disconnect() end
        table.clear(connections)
        clearESP()
        if overlay then overlay:Destroy(); overlay = nil; circle = nil end
        if env.__ALLEN_FEARLESS_CONTRACT == self then env.__ALLEN_FEARLESS_CONTRACT = nil end
    end
    connections[#connections + 1] = UIS.JumpRequest:Connect(function()
        if app.Destroyed or not app.Features.infjump or inputBlocked() then return end
        local _, humanoid, root = alive(player)
        if not root or root.Anchored or humanoid.Sit then return end
        local now = os.clock()
        if (now - lastJump) * 1000 < config.JumpCooldownMs then return end
        lastJump = now
        local velocity = root.AssemblyLinearVelocity
        -- Native movement disables Jumping while airborne. Enable it only for this request.
        local wasEnabled = humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping)
        if not wasEnabled then humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true) end
        local jumped, jumpError = pcall(humanoid.ChangeState, humanoid, Enum.HumanoidStateType.Jumping)
        if not wasEnabled then humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) end
        if not jumped then app.LastError = tostring(jumpError); return end
        root.AssemblyLinearVelocity = Vector3.new(velocity.X, config.JumpVelocity, velocity.Z)
        app.Jumps = app.Jumps + 1
    end)
    connections[#connections + 1] = player.CharacterAdded:Connect(function() lastJump = -math.huge; app.TargetName = "None"; clearESP() end)
    connections[#connections + 1] = Players.PlayerRemoving:Connect(removeESP)
    RunService:BindToRenderStep(renderName, Enum.RenderPriority.Camera.Value + 2, function(dt)
        if app.Destroyed then return end
        local ok, err = pcall(function()
            local camera = workspace.CurrentCamera
            updateCircle(camera)
            app.TargetName = "None"
            if app.Features.aimbot and camera and not inputBlocked() and activationHeld() then
                local cameraAPI = getNative()
                local base = cameraAPI.aimCFrame()
                local selected = target(base.Position)
                if selected and (selected.Point - base.Position).Magnitude > 0.001 then
                    app.TargetName = selected.Player.DisplayName
                    local pitch, yaw = Policy.LookDelta(base.LookVector, (selected.Point - base.Position).Unit)
                    local gain = Policy.Gain(config.AimResponseMs, dt)
                    local renderPitch, renderYaw = camera.CFrame:ToOrientation()
                    camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.fromOrientation(
                        math.clamp(renderPitch + pitch * gain, math.rad(-80), math.rad(80)), renderYaw + yaw * gain, 0)
                end
            end
            if app.Features.esp then
                espElapsed = espElapsed + dt
                if espElapsed * 1000 >= config.ESPUpdateMs then espElapsed = 0; updateESP() end
            end
        end)
        if not ok then
            app:SetEnabled("aimbot", false); app:SetEnabled("esp", false)
            app.LastError = tostring(err):sub(1, 180)
            if circle then circle.Visible = false end
        end
    end)
    env.__ALLEN_FEARLESS_CONTRACT = app
    return app
end

return M
