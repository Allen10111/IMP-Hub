-- Built by Olivia — https://discord.gg/ojailbreaks
-- Client fixture: real CFrame math, fake characters/events/render loop; no live player movement.
return function(engineSource, interfaceSource)
    local passed = 0
    local function check(value, message)
        assert(value, "Sword flick fixture: " .. message)
        passed = passed + 1
    end
    local function near(a, b) return math.abs(a - b) < 0.0001 end
    local function same(a, b)
        local _, angle = a:ToObjectSpace(b):ToAxisAngle()
        return (a.Position - b.Position).Magnitude < 0.0001 and math.abs(angle) < 0.0001
    end
    local function signal()
        local entries = {}
        return {
            Connect = function(_, callback)
                local item = {callback = callback, live = true}
                entries[#entries + 1] = item
                return {Disconnect = function() item.live = false end}
            end,
            Fire = function(_, ...)
                for _, item in ipairs(table.clone(entries)) do if item.live then item.callback(...) end end
            end,
        }
    end
    local function makeCharacter()
        local c = {Parent = {}, ChildAdded = signal(), ChildRemoved = signal()}
        local h = {Parent = c, Health = 100, AutoRotate = true, Sit = false, Died = signal(), IsA = function() return false end}
        local transform = CFrame.new(10, 3, 20) * CFrame.Angles(0, 0.2, 0)
        local r = setmetatable({Parent = c, Anchored = false, IsA = function(_, name) return name == "BasePart" end}, {
            __index = function(_, key) if key == "CFrame" then return transform elseif key == "Position" then return transform.Position end end,
            __newindex = function(t, key, value) if key == "CFrame" then transform = value else rawset(t, key, value) end end,
        })
        local tool = {Parent = c, Name = "8-Bit Sword", Activated = signal(), Unequipped = signal(), Destroying = signal(),
            IsA = function(_, name) return name == "Tool" end, GetAttribute = function() return nil end, FindFirstChild = function() return nil end}
        function c:GetChildren() return {tool, r, h} end
        function c:FindFirstChildOfClass(name) if name == "Humanoid" then return h end end
        function c:FindFirstChild(name) if name == "HumanoidRootPart" then return r end end
        return c, h, r, tool
    end
    local c, h, r, tool = makeCharacter()
    local player = {Character = c, CameraMode = Enum.CameraMode.Classic, CharacterAdded = signal(), CharacterRemoving = signal(), FindFirstChildOfClass = function() return nil end}
    local fakeInput = {MouseBehavior = Enum.MouseBehavior.LockCenter}
    local fakeSettings = {RotationType = Enum.RotationType.CameraRelative}
    local bindings = {}
    local runService = {}
    function runService:BindToRenderStep(name, priority, callback) bindings[name] = {priority = priority, callback = callback} end
    function runService:UnbindFromRenderStep(name) bindings[name] = nil end
    local function tick(dt)
        local ordered = {}
        for name, entry in pairs(bindings) do ordered[#ordered + 1] = {name = name, entry = entry} end
        table.sort(ordered, function(a, b) return a.entry.priority < b.entry.priority end)
        for _, item in ipairs(ordered) do if bindings[item.name] == item.entry then item.entry.callback(dt) end end
    end
    local folder = Instance.new("Folder")
    local camera = Instance.new("Camera")
    camera.Parent = folder
    camera.CFrame = CFrame.new(10, 5, 28) * CFrame.Angles(-0.2, 0.3, 0)
    camera.Focus = CFrame.new(10, 5, 20)
    local cameraBase, rootBase = camera.CFrame, r.CFrame
    local fakeWorkspace = {CurrentCamera = camera}
    local fakeEnv = {}
    local fakeGame = {}
    function fakeGame:GetService(name)
        if name == "Players" then return {LocalPlayer = player} end
        if name == "RunService" then return runService end
        if name == "HttpService" then return game:GetService("HttpService") end
        if name == "UserInputService" then return fakeInput end
        error("Unexpected service: " .. name)
    end
    local scope = setmetatable({game = fakeGame, workspace = fakeWorkspace, getgenv = function() return fakeEnv end,
        UserSettings = function() return {GetService = function() return fakeSettings end} end}, {__index = getfenv()})
    local engine
    local ok, result = xpcall(function()
        engine = setfenv(assert(loadstring(engineSource, "SwordFlickFixture/Engine")), scope)()
        check(not engine.Enabled and engine.Angle == 45 and engine.DurationMs == 240, "starts OFF with expected defaults")
        tool.Activated:Fire()
        check(not engine:GetSnapshot().Flicking, "OFF ignores activation")
        engine:SetEnabled(true)
        check(engine:GetSnapshot().ShiftLocked, "third-person shift lock is recognized")
        fakeInput.MouseBehavior = Enum.MouseBehavior.Default
        tool.Activated:Fire()
        check(not engine:GetSnapshot().Flicking and engine.Flicks == 0, "unlocked activation ignored")
        fakeInput.MouseBehavior = Enum.MouseBehavior.LockCenter
        fakeSettings.RotationType = Enum.RotationType.MovementRelative
        tool.Activated:Fire()
        check(not engine:GetSnapshot().Flicking, "centre-locked cursor alone is insufficient")
        fakeSettings.RotationType = Enum.RotationType.CameraRelative
        player.CameraMode = Enum.CameraMode.LockFirstPerson
        tool.Activated:Fire()
        check(not engine:GetSnapshot().Flicking, "forced first person ignored")
        player.CameraMode = Enum.CameraMode.Classic
        camera.CFrame = camera.Focus * CFrame.new(0, 0, 0.5)
        tool.Activated:Fire()
        check(not engine:GetSnapshot().Flicking, "zoomed first person ignored")
        camera.CFrame = cameraBase
        tool.Activated:Fire()
        check(not h.AutoRotate, "owns rotation only during a flick")
        tool.Activated:Fire()
        check(engine.Flicks == 1, "double activation does not stack")
        tick(0.06)
        check(same(r.CFrame.Rotation, CFrame.Angles(0, math.rad(45), 0) * rootBase.Rotation), "left endpoint is 45 degrees")
        local pivot = CFrame.new(camera.Focus.Position)
        check(same(camera.CFrame, pivot * CFrame.Angles(0, math.rad(45), 0) * pivot:Inverse() * cameraBase), "camera matches character yaw")
        check(near(camera.CFrame.LookVector.Y, cameraBase.LookVector.Y), "camera pitch preserved")
        tick(0.12)
        check(same(r.CFrame.Rotation, CFrame.Angles(0, math.rad(-45), 0) * rootBase.Rotation), "right endpoint is minus 45 degrees")
        local moved = r.Position + Vector3.new(4, 0, 0)
        r.CFrame = CFrame.new(moved) * r.CFrame.Rotation
        tick(0.06)
        check(not engine:GetSnapshot().Flicking and h.AutoRotate and next(bindings) == nil, "completion restores rotation and unbinds")
        check((r.Position - moved).Magnitude < 0.0001, "movement is preserved at completion")
        check(same(camera.CFrame, cameraBase), "camera returns without drift")
        tool.Activated:Fire(); tick(0.06)
        fakeInput.MouseBehavior = Enum.MouseBehavior.Default; tick(0.01)
        check(not engine:GetSnapshot().Flicking and h.AutoRotate and same(camera.CFrame, cameraBase), "unlocking shift lock cancels and restores")
        fakeInput.MouseBehavior = Enum.MouseBehavior.LockCenter
        engine:SetDurationMs(120)
        tool.Activated:Fire(); tick(0.03); tick(0.06); tick(0.03)
        check(not engine:GetSnapshot().Flicking and engine:GetSnapshot().DurationMs == 120 and near(engine:GetSnapshot().Duration, 0.12), "120 ms duration completes in 120 ms")
        engine:SetDurationMs(240); engine:SetAngle(30)
        tool.Activated:Fire(); tick(0.06)
        check(same(r.CFrame.Rotation, CFrame.Angles(0, math.rad(30), 0) * rootBase.Rotation), "custom angle reaches left endpoint")
        engine:SetAngle(75); tick(0.12)
        check(same(r.CFrame.Rotation, CFrame.Angles(0, math.rad(-30), 0) * rootBase.Rotation), "angle changes wait for the next activation")
        tick(0.06)
        tool.Activated:Fire(); tick(0.06)
        check(same(r.CFrame.Rotation, CFrame.Angles(0, math.rad(75), 0) * rootBase.Rotation), "next activation uses the new angle")
        engine:SetEnabled(false)
        check(not engine:GetSnapshot().Flicking and h.AutoRotate and same(camera.CFrame, cameraBase), "OFF cancels and restores")
        check(not engine:SetAngle(0/0) and not engine:SetDurationMs(math.huge) and not engine:SetDurationMs(0/0), "nonfinite settings rejected")
        engine:SetAngle(500); engine:SetDurationMs(5000)
        check(engine.Angle == 180 and engine.DurationMs == 2000, "settings clamped to upper bounds")
        engine:SetAngle(0); engine:SetDurationMs(0)
        check(engine.Angle == 1 and engine.DurationMs == 1, "settings clamped to lower bounds")
        engine:SetDurationMs(240.4)
        check(engine.DurationMs == 240, "duration uses whole milliseconds")
        engine:SetAngle(45); engine:SetDurationMs(1); engine:SetEnabled(true)
        tool.Activated:Fire(); tick(1/60)
        check(engine:GetSnapshot().Flicking and same(r.CFrame.Rotation, CFrame.Angles(0, math.rad(45), 0) * rootBase.Rotation), "1 ms still renders the left endpoint")
        tick(1/60)
        check(engine:GetSnapshot().Flicking and same(r.CFrame.Rotation, CFrame.Angles(0, math.rad(-45), 0) * rootBase.Rotation), "1 ms still renders the right endpoint")
        tick(1/60)
        check(not engine:GetSnapshot().Flicking and h.AutoRotate and same(camera.CFrame, cameraBase), "1 ms returns to centre and restores")
        engine:SetAngle(45); engine:SetDurationMs(240); engine:SetEnabled(true)
        tool.Activated:Fire(); tick(0.03); engine:SetDurationMs(120); tick(0.03); tick(0.08); tick(0)
        check(not engine:GetSnapshot().Flicking, "millisecond changes apply during a flick")
        engine:SetDurationMs(240)
        tool.Activated:Fire(); tick(0.06); tool.Unequipped:Fire()
        check(not engine:GetSnapshot().Flicking and h.AutoRotate and next(bindings) == nil, "unequip cancels")
        h.AutoRotate = false
        tool.Activated:Fire(); tick(0.06); engine:SetEnabled(false)
        check(not h.AutoRotate, "pre-existing AutoRotate=false preserved")
        h.AutoRotate = true
        engine:SetEnabled(true); tool.Activated:Fire(); tick(0.06)
        h.Health = 0; h.Died:Fire()
        check(not engine:GetSnapshot().Flicking and next(bindings) == nil, "death cancels")
        player.CharacterRemoving:Fire(c); player.Character = nil
        c, h, r, tool = makeCharacter(); player.Character = c; player.CharacterAdded:Fire(c)
        tool.Activated:Fire(); tick(0.06)
        check(engine:GetSnapshot().Flicking, "new character swords are rebound")
        engine:SetEnabled(false); engine:SetEnabled(true)
        local customSword = {Parent = c, Name = "Custom Gear 702", IsA = function(_, name) return name == "Tool" end,
            FindFirstChild = function() return nil end, Activated = signal(), Unequipped = signal(), Destroying = signal()}
        c.ChildAdded:Fire(customSword); customSword.Activated:Fire()
        check(engine:GetSnapshot().Flicking, "unrecognized custom sword names activate")
        tick(0.06); customSword.Unequipped:Fire()
        check(not engine:GetSnapshot().Flicking and h.AutoRotate, "custom sword unequip cancels")
        c.ChildRemoved:Fire(customSword); customSword.Parent = nil
        customSword.Activated:Fire()
        check(not engine:GetSnapshot().Flicking, "removed custom sword is disconnected")
        for _ = 1, 20 do tool.Activated:Fire(); tick(0.06); tick(0.12); tick(0.06) end
        check(same(camera.CFrame, cameraBase) and next(bindings) == nil, "repeated activations do not accumulate yaw")
        tool.Activated:Fire(); tick(0.06); fakeWorkspace.CurrentCamera = nil; tick(0.01)
        check(not engine:GetSnapshot().Flicking and h.AutoRotate, "camera replacement cancels")
        fakeWorkspace.CurrentCamera = camera
        local unloads, tabNames = {}, {}
        local function control(cfg)
            local value = cfg.Default
            return {Set = function(_, v, silent) value = v; if not silent then cfg.Callback(v) end end, Get = function() return value end}
        end
        local section = {AddToggle = function(_, cfg) return control(cfg) end, AddSlider = function(_, cfg) return control(cfg) end, AddStat = function() end}
        local page = {RightCol = {Frame = {}}, LeftCol = {Frame = {}}, Column = function() return {CreateSection = function() return section end} end}
        local ui = {Gui = {Parent = {}}, CreateTab = function(_, cfg) tabNames[#tabNames + 1] = cfg.Name; return page end}
        local library = {OnUnload = function(_, fn) unloads[#unloads + 1] = fn end}
        local attach = assert(loadstring(interfaceSource, "SwordFlickFixture/Interface"))()
        local staleDestroyed = false
        local acceptedStale = pcall(attach, ui, library, {Destroy = function() staleDestroyed = true end})
        check(not acceptedStale and staleDestroyed and #tabNames == 0, "stale engines rejected before controls are created")
        local panel = attach(ui, library, engine)
        check(tabNames[1] == "Universal" and not engine.Enabled, "Universal UI starts OFF")
        panel.DurationSlider:Set(150); panel.AngleSlider:Set(60); panel.Toggle:Set(true)
        check(engine.Enabled and engine.DurationMs == 150 and engine.Angle == 60, "millisecond and angle controls update the engine")
        tool.Activated:Fire(); tick(0.01)
        for _, fn in ipairs(unloads) do fn() end
        check(engine.Destroyed and not engine:GetSnapshot().Flicking and next(bindings) == nil and h.AutoRotate, "hub unload restores and disconnects")
        check(fakeEnv.__ALLEN_SWORD_FLICK == nil, "unload removes the controller handle")
        return passed
    end, debug.traceback)
    if engine then engine:Destroy() end
    folder:Destroy()
    assert(ok, result)
    return {Passed = result, Isolated = true}
end
