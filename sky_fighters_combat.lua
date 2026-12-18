-- Sky Fighters native fighting-style aura. Attack dimensions remain server controlled.
return function(mode, predictionFactory)
    assert(game.GameId == 8366716517, "Open Sky Fighters")
    local env = getgenv()
    -- Retire the previous enemy-body expander before accepting any mode.
    local retired = env.__ALLEN_SKY_hitboxes
    if type(retired) == "table" and type(retired.Destroy) == "function" then retired:Destroy() end
    if env.__ALLEN_SKY_hitboxes == retired then env.__ALLEN_SKY_hitboxes = nil end
    assert(mode == "aura", "Sky Fighters attack hitbox dimensions are controlled by the server")
    local Players = game:GetService("Players")
    local Run = game:GetService("RunService")
    local UIS = game:GetService("UserInputService")
    local RS = game:GetService("ReplicatedStorage")
    local LP = Players.LocalPlayer
    local key = "__ALLEN_SKY_aura"
    if env[key] and type(env[key].Destroy) == "function" then env[key]:Destroy() end
    local ranges = {
        AuraRadius = {10, 3, 30}, AttackIntervalMs = {250, 220, 2000}, AuraReactionMs = {5, 1, 100},
    }
    local booleans = {TeamCheck = true, LineOfSight = true, AutoFace = true,
        AutoTiming = false, AdvancedPrediction = true}
    local config = type(env.__ALLEN_SKY_COMBAT_CONFIG) == "table" and env.__ALLEN_SKY_COMBAT_CONFIG or {}
    config.HitboxSize, config.HitboxTransparency, config.HitboxRange = nil, nil, nil
    local function number(value)
        local n = tonumber(value)
        return n and n == n and n ~= math.huge and n ~= -math.huge and n or nil
    end
    for name, spec in pairs(ranges) do
        local value = number(config[name]) or spec[1]
        if name == "AuraReactionMs" then value = math.floor(value + .5) end
        config[name] = math.clamp(value, spec[2], spec[3])
    end
    for name, default in pairs(booleans) do if type(config[name]) ~= "boolean" then config[name] = default end end
    env.__ALLEN_SKY_COMBAT_CONFIG = config
    local state = {
        HubOnly = true, Enabled = false, Destroyed = false, Config = config,
        Status = "Off", Actions = 0, Targets = 0, Errors = 0,
    }
    local connections = {}
    local characterConnections, toolConnections = {}, {}
    local heartbeat, pendingRelease, facing
    local facingUntil = 0
    local nextAttack, elapsed = 0, 0
    local states, statesModule
    local predictor = type(predictionFactory) == "function" and predictionFactory() or nil
    local motionSamples = setmetatable({}, {__mode = "k"})
    local timingCache = {}
    local pingMs, nextPing, pingReady = 100, 0, false
    local stepping, generation, queuedGeneration = false, 0, nil
    local wake
    local function disconnectCharacter()
        for _, connection in ipairs(characterConnections) do connection:Disconnect() end
        table.clear(characterConnections)
        for tool, list in pairs(toolConnections) do
            for _, connection in ipairs(list) do connection:Disconnect() end
            toolConnections[tool] = nil
        end
    end
    local function clearPrediction()
        if predictor then predictor:Clear() end
        table.clear(motionSamples)
        for _, cache in pairs(timingCache) do
            for _, track in pairs(cache.Tracks) do pcall(track.Destroy, track) end
        end
        table.clear(timingCache)
        state.EstimatedContactMs, state.EstimatedLatencyMs, state.PredictionFitted = nil, nil, nil
    end
    local function disconnect()
        if heartbeat then heartbeat:Disconnect(); heartbeat = nil end
        disconnectCharacter()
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
        facingUntil = 0
        if not lease or not lease.Root.Parent then return end
        -- Restore only an untouched facing lease. Never move a character back to an old position.
        local ok, current = pcall(function() return lease.Root.CFrame end)
        if ok and current == lease.Applied then pcall(function() lease.Root.CFrame = lease.Before end) end
    end
    local function cleanup()
        releasePending()
        pendingRelease = nil
        restoreFacing()
        state.Targets, state.Style = 0, nil
        clearPrediction()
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
    -- Sizes and offsets mirror the native server definitions; they are eligibility checks.
    local profiles = {
        Fists = {Power = "Fists", Move = "Fists", Size = Vector3.new(6, 6, 6)},
        Pole = {Power = "Pole", Move = "Pole", Size = Vector3.new(7.5, 6, 7.5)},
        Katana = {Power = "Styles", Move = "Katana", Size = Vector3.new(6, 6, 6)},
        Scythe = {Power = "Styles", Move = "Scythe", Size = Vector3.new(6, 6, 6)},
        Striker = {Power = "Styles", Move = "Striker", Size = Vector3.new(6, 6, 6), Legacy = true},
        Gun = {Power = "Styles", Move = "Gun", Size = Vector3.new(6, 6, 6)},
    }
    local offset = CFrame.new(0, 1, -4)
    local function definition(profile)
        local modules = RS:FindFirstChild("Modules")
        local gameplay = modules and modules:FindFirstChild("Gameplay")
        local powers = gameplay and gameplay:FindFirstChild("Powers")
        local power = powers and powers:FindFirstChild(profile.Power)
        local moves = power and power:FindFirstChild("Moves")
        local move = moves and moves:FindFirstChild(profile.Move)
        local activation = move and move:FindFirstChild("Activation")
        local template = move and move:FindFirstChild("Tool")
        if not activation or not activation:IsA("ModuleScript") or not template or not template:IsA("Tool") then return end
        if not profile.Legacy then
            local client, server = move:FindFirstChild("Client"), move:FindFirstChild("Server")
            if not client or not client:IsA("ModuleScript") or not server or not server:IsA("ModuleScript") then return end
        end
        return move
    end
    local function toolProfile(tool)
        if tool:GetAttribute("IsWeapon") == false then return end
        local powerId, moveId = tool:GetAttribute("PowerId"), tool:GetAttribute("MoveId")
        local profile
        if powerId == nil and moveId == nil then
            -- Older native tools have no metadata. Their names must still resolve to a real definition.
            profile = profiles[tool.Name]
        elseif type(powerId) == "string" and type(moveId) == "string" then
            local candidate = profiles[moveId]
            if candidate and candidate.Power == powerId and candidate.Move == moveId then profile = candidate end
        end
        if profile and definition(profile) then return profile end
    end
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
            if tool:IsA("Tool") then
                local profile = toolProfile(tool)
                local begin = tool:FindFirstChild("HotbarActivated")
                local finish = tool:FindFirstChild("HotbarDeactivated")
                if profile and begin and begin:IsA("BindableEvent") and finish and finish:IsA("BindableEvent") then
                    return tool, begin, finish, profile
                end
            end
        end
    end
    local timerContacts = {.3166666626930237, .28333333134651184, .38333332538604736}
    local bodyNames = {HumanoidRootPart = true, Head = true, Torso = true, UpperTorso = true, LowerTorso = true,
        ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true,
        LeftUpperArm = true, LeftLowerArm = true, LeftHand = true, RightUpperArm = true,
        RightLowerArm = true, RightHand = true, LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
        RightUpperLeg = true, RightLowerLeg = true, RightFoot = true}
    local function swingMultiplier(character, profile)
        if profile.Move == "Pole" then return 1 end
        local total, count = 0, 0
        for _, value in ipairs(character:GetChildren()) do
            if value.Name == "SwingSpeedMultiplier" and value:IsA("NumberValue") then
                local n = number(value.Value)
                if not n then return end
                total += n; count += 1
            end
        end
        local result = count > 0 and total / count or 1
        return profile.Legacy and result > 0 and result or not profile.Legacy and math.max(.1, result) or nil
    end
    local function updatePing(now)
        if now < nextPing then return end
        nextPing = now + .5
        local ok, value = pcall(function() return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() end)
        local measured = ok and number(value)
        local source = "Data Ping"
        local failure = ok and "Invalid Data Ping value" or tostring(value)
        if not measured or measured < 0 or measured > 1000 then
            local fallbackOK, oneWay = pcall(function() return LP:GetNetworkPing() end)
            oneWay = fallbackOK and number(oneWay)
            measured = oneWay and oneWay >= 0 and oneWay <= .5 and oneWay * 2000 or nil
            source = "Network ping estimate"
        end
        if measured then
            pingMs = pingReady and pingMs * .7 + measured * .3 or measured
            pingReady = true
            state.LatencySource = source
            if source == "Data Ping" then state.PingReadError = nil
            else state.PingReadError = failure:sub(1, 160) end
        else
            state.LatencySource = pingReady and "Last measured ping" or "Default estimate"
            state.PingReadError = failure:sub(1, 160)
        end
        state.PingMs = pingMs
    end
    local function contactEnvelope(character, profile, now)
        local multiplier = swingMultiplier(character, profile)
        if not multiplier then return nil, "Invalid native swing multiplier" end
        local contacts = {}
        if profile.Move == "Gun" or profile.Move == "Scythe" or profile.Move == "Katana" then
            -- These clients use a wall-clock timer. Visual animation multipliers
            -- on Gun/Scythe do not change the native Hit timer.
            for _, contact in ipairs(timerContacts) do contacts[#contacts + 1] = contact / (.8 * multiplier) end
        else
            local humanoid = character:FindFirstChildOfClass("Humanoid")
            local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
            local move = definition(profile)
            local assets = move and move:FindFirstChild("Assets")
            local animations = assets and assets:FindFirstChild("Animations")
            if not animator or not animations then return nil, "Waiting for native attack animations" end
            local cache = timingCache[profile.Move]
            if cache and (cache.Animator ~= animator or cache.Animations ~= animations) then
                for _, track in pairs(cache.Tracks) do pcall(track.Destroy, track) end
                timingCache[profile.Move] = nil; cache = nil
            end
            if not cache then
                cache = {Animator = animator, Animations = animations, Tracks = {}}
                timingCache[profile.Move] = cache
            end
            for index = 1, profile.Move == "Pole" and 2 or 3 do
                local track = cache.Tracks[index]
                if not track then
                    local animation = animations:FindFirstChild("M" .. index)
                    if not animation then return nil, "Native attack animation missing" end
                    local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
                    if not ok then return nil, "Native attack timing unavailable" end
                    track = loaded; cache.Tracks[index] = track
                end
                -- These owned query tracks never play. Wait for loading before
                -- deciding a missing marker should use Striker's native fallback.
                local ok, marker = pcall(track.GetTimeOfKeyframe, track, "Start")
                local contact = ok and number(marker)
                if not contact or contact <= 0 then
                    if profile.Legacy and track.Length > 0 then contact = timerContacts[index]
                    else return nil, "Loading native attack timing" end
                end
                local speed = profile.Move == "Pole" and multiplier or .8 * multiplier
                contacts[#contacts + 1] = contact / speed
            end
        end
        -- Server-confirmed styles travel Begin -> Start -> Hit. Legacy Striker
        -- activates on the server, where its marker/timer resolves contact. These are bounded latency
        -- estimates; the server's private hitbox lead is not reproduced here.
        local delay = math.min(.3, pingMs / 1000 * (profile.Legacy and .5 or 1.5))
        local uncertainty = math.min(.04, pingMs / 1000 * .2)
        local envelope = {}
        for _, contact in ipairs(contacts) do
            if contact + delay + uncertainty > 1.2 then return nil, "Native contact exceeds prediction horizon" end
            envelope[#envelope + 1] = math.max(0, contact + delay - uncertainty)
            envelope[#envelope + 1] = contact + delay + uncertainty
        end
        state.EstimatedLatencyMs = delay * 1000
        return envelope
    end
    local function predictedOpportunity(character, root, otherCharacter, otherRoot, profile, contacts)
        if not predictor or not motionSamples[root] or not motionSamples[otherRoot] then return end
        local parts = {}
        for _, part in ipairs(otherCharacter:GetChildren()) do
            if part:IsA("BasePart") and bodyNames[part.Name] and part.CanQuery ~= false then
                parts[#parts + 1] = {CFrame = part.CFrame, Size = part.Size}
                if #parts >= 21 then break end
            end
        end
        local clearPath
        if config.LineOfSight then
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = {character, otherCharacter}
            params.RespectCanCollide = true
            clearPath = function(ownPosition, targetPosition)
                local function clear(a, b)
                    return (b - a).Magnitude < .01 or workspace:Raycast(a, b - a, params) == nil
                end
                return clear(root.Position, ownPosition) and clear(otherRoot.Position, targetPosition)
                    and clear(ownPosition, targetPosition)
            end
        end
        return predictor:Evaluate({Own = motionSamples[root], Target = motionSamples[otherRoot],
            CFrame = root.CFrame, Size = profile.Size, Parts = parts, Contacts = contacts,
            AutoFace = config.AutoFace, Advanced = config.AdvancedPrediction, ClearPath = clearPath})
    end
    local function auraStep(now, character, root, native)
        if facingUntil > 0 and now >= facingUntil then restoreFacing() end
        local full = env.__ALLEN_MATCH_combat
        if full and full.Enabled and not full.Destroyed then
            releasePending(); restoreFacing(); state.Status = "Full Auto Combat controls attacks"; return
        end
        if ownBlocked(character, native) then
            releasePending()
            -- A normal post-activation Busy state must not undo the requested
            -- forecast facing before contact. Input focus and real interruptions
            -- release it immediately, as do stop/respawn/option changes.
            local interrupted = UIS:GetFocusedTextBox() ~= nil
                or native.HasAny(character, {"Ragdolled", "Stunned", "Immobilized", "CutsceneActive", "CameraControlDisabled"})
            if interrupted or not config.AutoTiming or now >= facingUntil then restoreFacing() end
            state.Status = "Waiting for native recovery / text input"; return
        end
        if not releasePending() then state.Status = "Waiting for native weapon release"; return end
        local tool, begin, finish, profile = equipped(character)
        state.Style = profile and profile.Move or nil
        if not tool then restoreFacing(); state.Status = "Equip a supported fighting style"; return end
        if not tool.Enabled or tool:GetAttribute("OnCooldown") == true or tool:GetAttribute("CombatRulesBlocked") == true then
            state.Status = "Waiting for native weapon cooldown"; return
        end
        if now < nextAttack then return end
        local contacts
        if config.AutoTiming then
            if not predictor then restoreFacing(); state.Status = "Prediction module unavailable"; return end
            local reason
            contacts, reason = contactEnvelope(character, profile, now)
            if not contacts then restoreFacing(); state.Status = reason; return end
        end
        local chosen, chosenCharacter, chosenRoot, best, chosenForecast
        local count = 0
        for _, player in ipairs(Players:GetPlayers()) do
            local otherCharacter, _, otherRoot = eligible(player, native)
            if otherRoot then
                local distance = (otherRoot.Position - root.Position).Magnitude
                if distance <= config.AuraRadius and sight(character, root, otherCharacter, otherRoot) then
                    count += 1
                    local forecast = config.AutoTiming and predictedOpportunity(character, root, otherCharacter, otherRoot, profile, contacts)
                    local score = forecast and forecast.Score or distance
                    if (not config.AutoTiming or forecast) and (not best or score < best) then
                        chosen, chosenCharacter, chosenRoot, best = player, otherCharacter, otherRoot, score
                        chosenForecast = forecast
                    end
                end
            end
        end
        state.Targets = count
        if not chosenRoot then
            restoreFacing(); state.EstimatedContactMs, state.PredictionFitted = nil, nil
            state.Status = config.AutoTiming and count > 0 and "Waiting for predicted attack contact" or "Waiting for nearby opponents"
            return
        end
        local before = root.CFrame
        if config.AutoFace then
            local flat = chosenForecast and chosenForecast.Facing.LookVector
                or Vector3.new(chosenRoot.Position.X - root.Position.X, 0, chosenRoot.Position.Z - root.Position.Z)
            if flat.Magnitude > .01 then
                local applied = CFrame.lookAt(root.Position, root.Position + flat.Unit)
                if not facing or facing.Root ~= root or before ~= facing.Applied then
                    facing = {Root = root, Before = before, Applied = applied}
                else facing.Applied = applied end
                root.CFrame = applied
            end
        end
        -- Radius is a target filter; native frontal overlap and server hit validation still apply.
        if not config.AutoTiming and not overlaps(root, profile.Size, chosenCharacter) then
            restoreFacing(); state.Status = "Target outside native weapon box"; return
        end
        if tool.Parent ~= character or not live(chosenCharacter) or ownBlocked(character, native)
            or tool:GetAttribute("OnCooldown") == true or tool:GetAttribute("CombatRulesBlocked") == true
            or not tool.Enabled or not sight(character, root, chosenCharacter, chosenRoot) then
            restoreFacing(); state.Status = "Attack conditions changed"; return
        end
        if config.AutoTiming then
            chosenForecast = predictedOpportunity(character, root, chosenCharacter, chosenRoot, profile, contacts)
            if not chosenForecast then restoreFacing(); state.Status = "Predicted contact changed"; return end
            state.EstimatedContactMs, state.PredictionFitted = chosenForecast.ContactMs, chosenForecast.Fitted
        end
        nextAttack = now + config.AttackIntervalMs / 1000
        if config.AutoTiming and facing then
            local last = 0
            for _, contact in ipairs(contacts) do last = math.max(last, contact) end
            facingUntil = now + last
        end
        pendingRelease = {Tool = tool, Event = finish}
        local ok, err = pcall(begin.Fire, begin)
        local released = releasePending()
        if not ok then restoreFacing(); error(err, 0) end
        if not released then error(state.LastError or "Native weapon release failed", 0) end
        state.Actions += 1
        state.Status = profile.Move .. (config.AutoTiming and " predicted attack · " or " attack requested · ") .. chosen.Name
    end
    function state:SetOption(name, value)
        local spec = ranges[name]
        if spec then
            local n = number(value)
            if not n then return false, "Expected a finite number" end
            config[name] = math.clamp(n, spec[2], spec[3])
            if name == "AuraReactionMs" then config[name] = math.floor(config[name] + .5) end
        elseif booleans[name] ~= nil then
            if type(value) ~= "boolean" then return false, "Expected a boolean" end
            config[name] = value
            if name == "AutoFace" and not value and mode == "aura" then restoreFacing() end
            if name == "AutoTiming" or name == "AdvancedPrediction" then clearPrediction(); restoreFacing() end
        else return false, "Unknown Sky Fighters option" end
        return true
    end
    local function stepBody(now)
        local native = getStates()
        local character = LP.Character
        local _, root = live(character)
        if not native or not root then
            cleanup(); state.Status = not native and "Waiting for native combat state" or "Waiting for character"; return
        end
        now = now or os.clock()
        updatePing(now)
        if config.AutoTiming and predictor then
            table.clear(motionSamples)
            motionSamples[root] = predictor:Observe(root, now)
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= LP then
                    local _, otherRoot = live(player.Character)
                    if otherRoot and (otherRoot.Position - root.Position).Magnitude <= config.AuraRadius + 8 then
                        motionSamples[otherRoot] = predictor:Observe(otherRoot, now)
                    end
                end
            end
        end
        auraStep(now, character, root, native)
    end
    function state:Step(now)
        if not self.Enabled or self.Destroyed or stepping then return end
        stepping = true
        local ok, err = xpcall(function() stepBody(now) end, debug.traceback)
        stepping = false
        if not ok then error(err, 0) end
    end
    local function safeStep(now)
        local ok, err = xpcall(function() state:Step(now) end, debug.traceback)
        if not ok then
            state.Errors += 1
            state.LastError = tostring(err)
            state:SetEnabled(false)
            state.Status = "Stopped · " .. tostring(err):sub(1, 120)
        end
    end
    wake = function()
        if not state.Enabled or state.Destroyed or queuedGeneration == generation then return end
        local current = generation
        queuedGeneration = current
        task.defer(function()
            if generation ~= current then return end
            queuedGeneration = nil
            if state.Enabled and not state.Destroyed then safeStep(os.clock()) end
        end)
    end
    local function bindCharacter(character)
        disconnectCharacter()
        if not character then return end
        local function connect(signal, list)
            if signal and type(signal.Connect) == "function" then list[#list + 1] = signal:Connect(wake) end
        end
        local function watchTool(tool)
            if not tool:IsA("Tool") or toolConnections[tool] then return end
            local list = {}
            toolConnections[tool] = list
            connect(tool:GetPropertyChangedSignal("Enabled"), list)
            if type(tool.GetAttributeChangedSignal) == "function" then
                for _, name in ipairs({"OnCooldown", "CombatRulesBlocked", "PowerId", "MoveId"}) do
                    connect(tool:GetAttributeChangedSignal(name), list)
                end
            end
            for _, name in ipairs({"HotbarActivated", "HotbarDeactivated"}) do
                local event = tool:FindFirstChild(name)
                if event and event:IsA("BindableEvent") then connect(event.Event, list) end
            end
        end
        local function childAdded(child)
            watchTool(child)
            if child.Name == "States" then
                connect(child.ChildAdded, characterConnections)
                connect(child.ChildRemoved, characterConnections)
                connect(child.DescendantAdded, characterConnections)
                connect(child.DescendantRemoving, characterConnections)
            end
            wake()
        end
        characterConnections[#characterConnections + 1] = character.ChildAdded:Connect(childAdded)
        characterConnections[#characterConnections + 1] = character.ChildRemoved:Connect(function(child)
            local list = toolConnections[child]
            if list then for _, connection in ipairs(list) do connection:Disconnect() end; toolConnections[child] = nil end
            wake()
        end)
        connect(character.AttributeChanged, characterConnections)
        for _, child in ipairs(character:GetChildren()) do childAdded(child) end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if humanoid then connect(humanoid.HealthChanged, characterConnections); connect(humanoid.Died, characterConnections) end
    end
    function state:SetEnabled(enabled)
        generation += 1
        queuedGeneration = nil
        self.Enabled = false
        disconnect()
        cleanup()
        elapsed, nextAttack, nextPing = 0, 0, 0
        if enabled ~= true or self.Destroyed then self.Status = "Off"; return end
        self.Enabled, self.Status = true, "Starting " .. mode
        local function characterChanged(character)
            cleanup()
            nextAttack = 0
            bindCharacter(character)
            wake()
        end
        connections[#connections + 1] = LP.CharacterAdded:Connect(characterChanged)
        connections[#connections + 1] = LP.CharacterRemoving:Connect(function()
            cleanup(); disconnectCharacter(); nextAttack = 0
        end)
        bindCharacter(LP.Character)
        heartbeat = Run.Heartbeat:Connect(function(dt)
            elapsed += dt
            if elapsed < config.AuraReactionMs / 1000 then return end
            elapsed = 0
            safeStep(os.clock())
        end)
    end
    function state:GetSnapshot()
        return {Enabled = self.Enabled, Status = self.Status, Actions = self.Actions, Targets = self.Targets,
            Style = self.Style, LastError = self.LastError, Errors = self.Errors,
            AutoTiming = config.AutoTiming, AdvancedPrediction = config.AdvancedPrediction,
            AuraReactionMs = config.AuraReactionMs, PingMs = self.PingMs,
            LatencySource = self.LatencySource, PingReadError = self.PingReadError,
            EstimatedContactMs = self.EstimatedContactMs, EstimatedLatencyMs = self.EstimatedLatencyMs,
            PredictionFitted = self.PredictionFitted}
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
