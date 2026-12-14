-- Built by Olivia — https://discord.gg/ojailbreaks
-- Isolated client fixture; fake players, render loop and camera API; no live weapon or remote use.
return function(engineSource, interfaceSource)
    local M = assert(loadstring(engineSource, "FearlessFixture/Module"))()
    local P = M.Policy
    local passed = 0
    local function check(value, text) assert(value, "Fearless Contract fixture: " .. text); passed = passed + 1 end
    local function near(a, b) return math.abs(a - b) < 0.0001 end
    local config = {}
    for key, spec in pairs(M.Schema) do
        local value = P.Normalize(key, spec[2])
        check(value ~= nil, "default accepted: " .. key)
        config[key] = value
    end
    check(P.Normalize("AimFov", 99999) == 600, "radius upper bound")
    check(P.Normalize("JumpCooldownMs", 0) == 50, "jump cooldown lower bound")
    check(P.Normalize("AimResponseMs", 0) == 0, "instant aim allowed")
    check(P.Normalize("AimFov", 0/0) == nil and P.Normalize("AimFov", math.huge) == nil, "nonfinite input rejected")
    check(P.Normalize("AimPart", "Missing") == nil and P.Normalize("AimTeamCheck", "true") == nil, "invalid choices and boolean rejected")
    check(P.Normalize("Missing", 1) == nil, "unknown setting rejected")
    check(P.Normalize("ESPColor", "#A0B0C0") == "a0b0c0" and P.Normalize("ESPColor", "invalid") == nil, "colour validation")
    check(P.Normalize("ESPColor", Color3.fromRGB(255, 0, 0)) == "ff0000", "colour picker input")
    local candidate = {Alive = true, Distance = 50, Pixels = 20, SameTeam = false}
    check(P.Eligible(candidate, config), "eligible enemy accepted")
    candidate.SameTeam = true; check(not P.Eligible(candidate, config), "teammate excluded")
    config.AimTeamCheck = false; check(P.Eligible(candidate, config), "team filter configurable")
    candidate.Distance = 10000; check(not P.Eligible(candidate, config), "range enforced")
    candidate.Distance = 50; candidate.Pixels = 900; check(not P.Eligible(candidate, config), "radius enforced")
    candidate.Pixels = 20; candidate.Alive = false; check(not P.Eligible(candidate, config), "dead target excluded")
    check(P.Gain(0, 0.016) == 1 and P.Gain(80, 0) == 0, "response boundaries")
    local one, two = P.Gain(80, 1/30), P.Gain(80, 1/60)
    check(near(one, 1 - (1 - two)^2), "response independent of frame interval")
    check(not P.Chance(0, 0) and P.Chance(100, 0.999), "chance endpoints")
    check(P.Chance(50, 0.49) and not P.Chance(50, 0.5), "chance threshold")
    local pitch, yaw = P.LookDelta(Vector3.new(0, 0, -1), Vector3.new(1, 0, 0))
    check(near(pitch, 0) and near(yaw, -math.pi/2), "horizontal aim delta")
    local base = CFrame.new(0, 2, 0)
    local weapon, unrelated = {}, {}
    local enabled, caller, chance, point = false, weapon, true, Vector3.new(10, 2, -50)
    local originalCalls, targetCalls = 0, 0
    local native = {aimCFrame = function(...) originalCalls = originalCalls + 1; return base end}
    local original = native.aimCFrame
    local callbacks = {Enabled = function() return enabled end, Caller = function() return caller end,
        Chance = function() return chance end, Target = function() targetCalls = targetCalls + 1; return point end}
    local handle = M.InstallSilent(native, weapon, callbacks)
    check(native.aimCFrame() == base and targetCalls == 0, "OFF preserves native camera calls")
    enabled = true; caller = unrelated
    check(native.aimCFrame() == base, "unrelated caller passes through")
    caller = weapon; chance = false
    check(native.aimCFrame() == base, "failed chance passes through")
    chance = true
    local redirected = native.aimCFrame()
    check((redirected.Position - base.Position).Magnitude < 0.0001, "silent aim preserves shot origin")
    check(redirected.LookVector:Dot((point - base.Position).Unit) > 0.9999 and handle.Redirects == 1, "native aim direction redirected")
    point = nil; check(native.aimCFrame() == base, "lost target passes through")
    point = Vector3.new(0/0, 0, 0); check(native.aimCFrame() == base, "nonfinite target rejected")
    callbacks.Target = function() error("fixture target failure") end
    check(native.aimCFrame() == base, "target failure preserves firing path")
    callbacks.Caller = function() error("fixture caller failure") end
    check(native.aimCFrame() == base, "caller failure preserves firing path")
    handle:Destroy(); handle:Destroy()
    check(native.aimCFrame == original and originalCalls >= 8, "OFF restores the original native function")
    local frozen = table.freeze({aimCFrame = original})
    check(not pcall(M.InstallSilent, frozen, weapon, callbacks), "read-only API rejected")

    local function signal()
        local entries = {}
        return {Connect = function(_, fn)
            local record = {Live = true, Fn = fn}; entries[#entries + 1] = record
            return {Disconnect = function() record.Live = false end}
        end, Fire = function(_, ...)
            for _, record in ipairs(table.clone(entries)) do if record.Live then record.Fn(...) end end
        end, Count = function() local n = 0; for _, record in ipairs(entries) do if record.Live then n = n + 1 end end; return n end}
    end
    local folder = Instance.new("Folder")
    local hostGui = Instance.new("ScreenGui"); hostGui.Parent = folder
    local function character(x, name)
        local model = Instance.new("Model"); model.Name = name; model.Parent = folder
        local h = Instance.new("Humanoid"); h.Parent = model
        local root = Instance.new("Part"); root.Name = "HumanoidRootPart"; root.Position = Vector3.new(x, 0, -50); root.Parent = model
        local head = Instance.new("Part"); head.Name = "Head"; head.Position = Vector3.new(x, 2, -50); head.Parent = model
        return model, h, root
    end
    local localCharacter, localHumanoid, localRoot = character(0, "Local")
    localRoot.Position = Vector3.new(0, 0, 0)
    local enemyCharacter = character(1, "Enemy")
    local friendCharacter = character(0.1, "Friend")
    local localTeam, enemyTeam = {}, {}
    local scripts = Instance.new("Folder")
    local client = Instance.new("Folder"); client.Name = "Client"; client.Parent = scripts
    local controllers = Instance.new("Folder"); controllers.Name = "Controllers"; controllers.Parent = client
    local cameraModule = Instance.new("ModuleScript"); cameraModule.Name = "Camera"; cameraModule.Parent = controllers
    local weaponModule = Instance.new("ModuleScript"); weaponModule.Name = "Weapon"; weaponModule.Parent = controllers
    local localPlayer = {Character = localCharacter, Team = localTeam, UserId = 1, DisplayName = "Local", CharacterAdded = signal()}
    function localPlayer:GetAttribute() return nil end
    function localPlayer:FindFirstChild(name) if name == "PlayerScripts" then return scripts end end
    function localPlayer:FindFirstChildOfClass(name) if name == "PlayerGui" then return hostGui end end
    local enemy = {Character = enemyCharacter, Team = enemyTeam, UserId = 2, DisplayName = "Enemy", GetAttribute = function() return nil end}
    local friend = {Character = friendCharacter, Team = localTeam, UserId = 3, DisplayName = "Friend", GetAttribute = function() return nil end}
    local players = {LocalPlayer = localPlayer, PlayerRemoving = signal(), GetPlayers = function() return {localPlayer, enemy, friend} end}
    local input = {JumpRequest = signal(), GetFocusedTextBox = function() return nil end, IsMouseButtonPressed = function() return false end,
        IsKeyDown = function() return false end, GetMouseLocation = function() return Vector2.new(400, 300) end}
    local bindings = {}
    local runService = {BindToRenderStep = function(_, name, _, fn) bindings[name] = fn end, UnbindFromRenderStep = function(_, name) bindings[name] = nil end}
    local fakeCamera = {CFrame = CFrame.new(0, 2, 0), ViewportSize = Vector2.new(800, 600)}
    function fakeCamera:WorldToViewportPoint(v)
        local q = self.CFrame:PointToObjectSpace(v)
        local projected = Vector3.new(400 + q.X * 5, 300 - q.Y * 5, -q.Z)
        return projected, projected.Z > 0 and projected.X >= 0 and projected.X <= 800 and projected.Y >= 0 and projected.Y <= 600
    end
    local blocked = false
    local fakeWorld = {CurrentCamera = fakeCamera, GetServerTimeNow = function() return 100 end,
        Raycast = function() return blocked and {} or nil end}
    local nativeCamera = {aimCFrame = function() return fakeCamera.CFrame end}
    local nativeOriginal = nativeCamera.aimCFrame
    local fakeEnv = {}
    local services = {Players = players, RunService = runService, UserInputService = input,
        GuiService = {MenuIsOpen = false, GetGuiInset = function() return Vector2.zero end}, HttpService = game:GetService("HttpService")}
    local fakeGame = {GameId = 10768266283, GetService = function(_, name) return assert(services[name], name) end}
    local scope = setmetatable({game = fakeGame, workspace = fakeWorld, getgenv = function() return fakeEnv end,
        require = function(mod) assert(mod == cameraModule); return nativeCamera end,
        RaycastParams = {new = function() return {} end},
        getcallingscript = function() return weaponModule end}, {__index = getfenv()})
    local app
    local ok, result = xpcall(function()
        local isolated = setfenv(assert(loadstring(engineSource, "FearlessFixture/Engine")), scope)()
        app = isolated.Create({Gui = hostGui})
        check(not app.Features.aimbot and not app.Features.esp and not app.Features.silent and not app.Features.infjump, "all four features start OFF")
        check(not app:Set("Unknown", true), "controller rejects unknown settings")
        local function step(dt) for _, fn in pairs(bindings) do fn(dt) end end
        app:Set("AimActivation", "Always"); app:Set("AimResponseMs", 0)
        app:SetEnabled("aimbot", true); step(0.016)
        check(app.TargetName == "Enemy" and fakeCamera.CFrame.LookVector.X > 0, "camera aim chooses the eligible enemy")
        blocked = true; fakeCamera.CFrame = base; step(0.016)
        check(app.TargetName == "None" and fakeCamera.CFrame == base, "visibility check rejects a blocked target")
        app:Set("AimWallCheck", false); step(0.016)
        check(app.TargetName == "Enemy", "visibility check configurable")
        blocked = false; app:SetEnabled("aimbot", false)
        app:SetEnabled("silent", true); fakeCamera.CFrame = base
        local silentResult = nativeCamera.aimCFrame()
        check(silentResult.LookVector.X > 0 and fakeCamera.CFrame == base, "silent native adapter leaves the visible camera unchanged")
        app:SetEnabled("silent", false)
        check(nativeCamera.aimCFrame == nativeOriginal and app:GetSnapshot().Redirects == 1, "silent OFF restores native API")
        app:SetEnabled("esp", true); step(0.2)
        check(app:GetSnapshot().ESPCount == 1, "ESP excludes teammates")
        app:Set("ESPTeamCheck", false); step(0.2)
        check(app:GetSnapshot().ESPCount == 2, "ESP team filter configurable")
        app:SetEnabled("esp", false)
        check(app:GetSnapshot().ESPCount == 0, "ESP OFF clears owned objects")
        input.JumpRequest:Fire(); check(app.Jumps == 0, "jump OFF ignores requests")
        localHumanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
        app:SetEnabled("infjump", true); input.JumpRequest:Fire()
        check(app.Jumps == 1 and near(localRoot.AssemblyLinearVelocity.Y, 55), "air-jump velocity applied")
        check(not localHumanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping), "native jump-disabled flag restored")
        input.JumpRequest:Fire(); check(app.Jumps == 1, "duplicate jump requests throttled")
        app:SetEnabled("infjump", false)
        app:Destroy(); app:Destroy()
        check(next(bindings) == nil and input.JumpRequest:Count() == 0 and players.PlayerRemoving:Count() == 0, "unload disconnects producers")
        check(fakeEnv.__ALLEN_FEARLESS_CONTRACT == nil and nativeCamera.aimCFrame == nativeOriginal, "unload releases controller and native API")
        return passed
    end, debug.traceback)
    if app then app:Destroy() end
    folder:Destroy(); scripts:Destroy()
    assert(ok, result)
    return {Passed = result, Isolated = true}
end
