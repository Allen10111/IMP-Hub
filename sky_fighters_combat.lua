-- Sky Fighters native nearby attacks and local hitbox presentation. Hub controlled.
return function(mode)
    assert(game.GameId == 8366716517, "Open Sky Fighters")
    assert(mode == "aura" or mode == "hitboxes", "Unknown Sky Fighters combat mode")
    local Players = game:GetService("Players")
    local Run = game:GetService("RunService")
    local UIS = game:GetService("UserInputService")
    local RS = game:GetService("ReplicatedStorage")
    local LP = Players.LocalPlayer
    local env = getgenv()
    local key = "__ALLEN_SKY_" .. mode
    if env[key] and type(env[key].Destroy) == "function" then env[key]:Destroy() end
    local ranges = {
        AuraRadius = {10, 3, 30}, AttackIntervalMs = {250, 220, 2000},
        HitboxSize = {8, 2, 25}, HitboxTransparency = {.65, 0, 1}, HitboxRange = {150, 10, 500},
    }
    local booleans = {TeamCheck = true, LineOfSight = true, AutoFace = true}
    local config = type(env.__ALLEN_SKY_COMBAT_CONFIG) == "table" and env.__ALLEN_SKY_COMBAT_CONFIG or {}
    local function number(value)
        local n = tonumber(value)
        return n and n == n and n ~= math.huge and n ~= -math.huge and n or nil
    end
    for name, spec in pairs(ranges) do config[name] = math.clamp(number(config[name]) or spec[1], spec[2], spec[3]) end
    for name in pairs(booleans) do if type(config[name]) ~= "boolean" then config[name] = true end end
    env.__ALLEN_SKY_COMBAT_CONFIG = config
    local state = {
        HubOnly = true, Enabled = false, Destroyed = false, Config = config,
        Status = "Off", Actions = 0, Targets = 0, Modified = 0, Errors = 0,
    }
    local records, connections = {}, {}
    local heartbeat, pendingRelease, facing
    local nextAttack, elapsed = 0, 0
    local states, statesModule
    local function disconnect()
        if heartbeat then heartbeat:Disconnect(); heartbeat = nil end
        for _, connection in ipairs(connections) do connection:Disconnect() end
        table.clear(connections)
    end
    local function getStates()
        local modules = RS:FindFirstChild("Modules")
        local gameplay = modules and modules:FindFirstChild("Gameplay")
        local module = gameplay and gameplay:FindFirstChild("CharacterStateController")
        if not module then states, statesModule = nil, nil; return end
        if states and statesModule == module then return states end
        local ok, result = pcall(require, module)
        if ok and type(result) == "table" and type(result.HasAny) == "function" then
            states, statesModule = result, module
            return states
        end
    end
    local function live(character)
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if character and character.Parent and humanoid and humanoid.Health > 0
            and root and root:IsA("BasePart") and root.Parent then return humanoid, root end
    end
    local function eligible(player, native)
        if player == LP or player.Character == LP.Character then return end
        if config.TeamCheck and LP.Team and player.Team == LP.Team and not LP.Neutral and not player.Neutral then return end
        local character = player.Character
        local humanoid, root = live(character)
        if not root or character:FindFirstChildOfClass("ForceField")
            or native.HasAny(character, {"DamageImmune", "CombatDisabled", "Ragdolled", "CutsceneActive"}) then return end
        return character, humanoid, root
    end
    local function restorePart(part)
        local record = records[part]
        if not record then return end
        records[part] = nil
        for property, original in pairs(record.Original) do
            -- Another local feature may now own this property; keep its edit.
            local ok, current = pcall(function() return part[property] end)
            if ok and current == record.Written[property] then
                local restored, err = pcall(function() part[property] = original end)
                if not restored then state.LastError = tostring(err) end
            end
        end
    end
    local function restoreAll()
        local parts = {}
        for part in pairs(records) do parts[#parts + 1] = part end
        for _, part in ipairs(parts) do restorePart(part) end
        state.Modified = 0
    end
    local function restorePlayer(player)
        local parts = {}
        for part, record in pairs(records) do if record.Player == player then parts[#parts + 1] = part end end
        for _, part in ipairs(parts) do restorePart(part) end
    end
    local function setPart(player, character, part)
        local record = records[part]
        if not record then
            record = {Player = player, Character = character, Original = {}, Written = {}}
            records[part] = record
            state.Actions += 1
        end
        local values = {Size = Vector3.new(config.HitboxSize, config.HitboxSize, config.HitboxSize),
            CanCollide = false, Transparency = config.HitboxTransparency}
        for property, value in pairs(values) do
            local current = part[property]
            if record.Original[property] == nil or (record.Written[property] ~= nil and current ~= record.Written[property]) then
                -- If an external edit is reasserted over, retain it as the new restore baseline.
                record.Original[property] = current
            end
            record.Written[property] = value
            part[property] = value
            -- Engine properties may quantize numbers (notably Transparency) to float32.
            -- Compare future reads against the value actually stored, not the Lua input.
            record.Written[property] = part[property]
        end
    end
    local function releasePending()
        local lease = pendingRelease
        if not lease then return true end
        if not lease.Event.Parent or not lease.Tool.Parent then pendingRelease = nil; return true end
        local ok, err = pcall(lease.Event.Fire, lease.Event)
        if ok then pendingRelease = nil else state.LastError = tostring(err) end
        return ok
    end
    local function restoreFacing()
        local lease = facing
        facing = nil
        if not lease or not lease.Root.Parent then return end
        -- Restore only an untouched facing lease. Never move a character back to an old position.
        local ok, current = pcall(function() return lease.Root.CFrame end)
        if ok and current == lease.Applied then pcall(function() lease.Root.CFrame = lease.Before end) end
    end
    local function cleanup()
        releasePending()
        pendingRelease = nil
        restoreFacing()
        restoreAll()
        state.Targets = 0
    end
    local function ownBlocked(character, native)
        return UIS:GetFocusedTextBox() ~= nil
            or character:FindFirstChildOfClass("ForceField") ~= nil
            or character:GetAttribute("AbilityActivationLocked") == true
            or native.HasAny(character, {"CombatDisabled", "Busy", "Ragdolled", "Stunned", "Immobilized",
                "MovementInputDisabled", "CutsceneActive", "CameraControlDisabled"})
    end
    local function sight(character, root, otherCharacter, otherRoot)
        if not config.LineOfSight then return true end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {character, otherCharacter}
        return workspace:Raycast(root.Position, otherRoot.Position - root.Position, params) == nil
    end
    local sizes = {Fists = Vector3.new(6, 6, 6), Pole = Vector3.new(7.5, 6, 7.5)}
    local offset = CFrame.new(0, 1, -4)
    local function overlaps(root, size, character)
        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances = {character}
        for _, part in ipairs(workspace:GetPartBoundsInBox(root.CFrame * offset, size, params)) do
            if part:IsDescendantOf(character) then return true end
        end
        return false
    end
    local function equipped(character)
        for _, tool in ipairs(character:GetChildren()) do
            if tool:IsA("Tool") and sizes[tool.Name] then
                local begin = tool:FindFirstChild("HotbarActivated")
                local finish = tool:FindFirstChild("HotbarDeactivated")
                if begin and begin:IsA("BindableEvent") and finish and finish:IsA("BindableEvent") then
                    return tool, begin, finish
                end
            end
        end
    end
    local function auraStep(now, character, root, native)
        local full = env.__ALLEN_MATCH_combat
        if full and full.Enabled and not full.Destroyed then
            releasePending(); restoreFacing(); state.Status = "Full Auto Combat controls attacks"; return
        end
        if ownBlocked(character, native) then
            releasePending(); restoreFacing(); state.Status = "Waiting for native recovery / text input"; return
        end
        if not releasePending() then state.Status = "Waiting for native weapon release"; return end
        local tool, begin, finish = equipped(character)
        if not tool then restoreFacing(); state.Status = "Equip Fists or Pole"; return end
        if not tool.Enabled or tool:GetAttribute("OnCooldown") == true or tool:GetAttribute("CombatRulesBlocked") == true then
            state.Status = "Waiting for native weapon cooldown"; return
        end
        if now < nextAttack then return end
        local chosen, chosenCharacter, chosenRoot, best
        local count = 0
        for _, player in ipairs(Players:GetPlayers()) do
            local otherCharacter, _, otherRoot = eligible(player, native)
            if otherRoot then
                local distance = (otherRoot.Position - root.Position).Magnitude
                if distance <= config.AuraRadius and sight(character, root, otherCharacter, otherRoot) then
                    count += 1
                    if not best or distance < best then chosen, chosenCharacter, chosenRoot, best = player, otherCharacter, otherRoot, distance end
                end
            end
        end
        state.Targets = count
        if not chosenRoot then restoreFacing(); state.Status = "Waiting for nearby opponents"; return end
        local before = root.CFrame
        if config.AutoFace then
            local flat = Vector3.new(chosenRoot.Position.X - root.Position.X, 0, chosenRoot.Position.Z - root.Position.Z)
            if flat.Magnitude > .01 then
                local applied = CFrame.lookAt(root.Position, root.Position + flat.Unit)
                if not facing or facing.Root ~= root or before ~= facing.Applied then
                    facing = {Root = root, Before = before, Applied = applied}
                else facing.Applied = applied end
                root.CFrame = applied
            end
        end
        -- Radius is a target filter; native frontal overlap and server hit validation still apply.
        if not overlaps(root, sizes[tool.Name], chosenCharacter) then
            restoreFacing(); state.Status = "Target outside native weapon box"; return
        end
        if tool.Parent ~= character or not live(chosenCharacter) or ownBlocked(character, native)
            or tool:GetAttribute("OnCooldown") == true or tool:GetAttribute("CombatRulesBlocked") == true
            or not tool.Enabled or not sight(character, root, chosenCharacter, chosenRoot) then
            restoreFacing(); state.Status = "Attack conditions changed"; return
        end
        nextAttack = now + config.AttackIntervalMs / 1000
        pendingRelease = {Tool = tool, Event = finish}
        local ok, err = pcall(begin.Fire, begin)
        local released = releasePending()
        if not ok then restoreFacing(); error(err, 0) end
        if not released then error(state.LastError or "Native weapon release failed", 0) end
        state.Actions += 1
        state.Status = "Native attack requested · " .. chosen.Name
    end
    local function hitboxStep(character, root, native)
        if character:FindFirstChildOfClass("ForceField")
            or native.HasAny(character, {"CombatDisabled", "CutsceneActive"}) then
            restoreAll(); state.Targets = 0; state.Status = "Waiting for combat round"; return
        end
        local present, count = {}, 0
        for _, player in ipairs(Players:GetPlayers()) do
            local otherCharacter, _, otherRoot = eligible(player, native)
            if otherRoot and (otherRoot.Position - root.Position).Magnitude <= config.HitboxRange then
                setPart(player, otherCharacter, otherRoot)
                present[otherRoot], count = true, count + 1
            end
        end
        local stale = {}
        for part in pairs(records) do if not present[part] then stale[#stale + 1] = part end end
        for _, part in ipairs(stale) do restorePart(part) end
        state.Targets, state.Modified = count, count
        state.Status = tostring(count) .. " local hitboxes · server hit validation applies"
    end
    function state:SetOption(name, value)
        local spec = ranges[name]
        if spec then
            local n = number(value)
            if not n then return false, "Expected a finite number" end
            config[name] = math.clamp(n, spec[2], spec[3])
        elseif booleans[name] then
            if type(value) ~= "boolean" then return false, "Expected a boolean" end
            config[name] = value
            if name == "AutoFace" and not value and mode == "aura" then restoreFacing() end
        else return false, "Unknown Sky Fighters option" end
        return true
    end
    function state:Step(now)
        if not self.Enabled or self.Destroyed then return end
        local native = getStates()
        local character = LP.Character
        local _, root = live(character)
        if not native or not root then
            cleanup(); self.Status = not native and "Waiting for native combat state" or "Waiting for character"; return
        end
        if mode == "aura" then auraStep(now or os.clock(), character, root, native)
        else hitboxStep(character, root, native) end
    end
    function state:SetEnabled(enabled)
        self.Enabled = false
        disconnect()
        cleanup()
        elapsed, nextAttack = 0, 0
        if enabled ~= true or self.Destroyed then self.Status = "Off"; return end
        self.Enabled, self.Status = true, "Starting " .. mode
        connections[#connections + 1] = Players.PlayerRemoving:Connect(function(player)
            restorePlayer(player)
        end)
        local function characterChanged()
            cleanup()
            nextAttack = 0
        end
        connections[#connections + 1] = LP.CharacterAdded:Connect(characterChanged)
        connections[#connections + 1] = LP.CharacterRemoving:Connect(characterChanged)
        heartbeat = Run.Heartbeat:Connect(function(dt)
            elapsed += dt
            if elapsed < .1 then return end
            elapsed = 0
            local ok, err = xpcall(function() self:Step(os.clock()) end, debug.traceback)
            if not ok then
                self.Errors += 1
                self.LastError = tostring(err)
                self:SetEnabled(false)
                self.Status = "Stopped · " .. tostring(err):sub(1, 120)
            end
        end)
    end
    function state:GetSnapshot()
        local modified = 0
        for _ in pairs(records) do modified += 1 end
        return {Enabled = self.Enabled, Status = self.Status, Actions = self.Actions, Targets = self.Targets,
            Modified = modified, LastError = self.LastError, Errors = self.Errors}
    end
    function state:Destroy()
        if self.Destroyed then return end
        self:SetEnabled(false)
        self.Destroyed = true
        if env[key] == self then env[key] = nil end
    end
    env[key] = state
    return state
end
