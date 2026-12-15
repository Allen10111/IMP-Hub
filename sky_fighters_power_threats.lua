-- Native pre-impact packets only. This module observes effects; it never sends combat remotes.
-- Supported: RulersHand/RulersAuthority throws, RefractionBeam windup, paired MagmaLeap warnings.
-- Unowned MoltenHurl visuals and post-hit/cosmetic effects are deliberately not predictors.
return function(ctx)
    local Players, LP = ctx.Players, ctx.LocalPlayer
    local RS, W = ctx.ReplicatedStorage, ctx.Workspace
    local now = ctx.Now or os.clock
    local records, seen, connections = {}, {}, {}
    local pendingRing, destroyed = nil, false
    local controller = {}

    local function child(parent, name)
        return parent and parent:FindFirstChild(name)
    end
    local gameplay = child(child(RS, "Modules"), "Gameplay")
    local powers = child(gameplay, "Powers")
    local function definition(name)
        local source = child(child(powers, name), "Definition")
        if source then
            local ok, value = pcall(require, source)
            if ok and type(value) == "table" then return value end
        end
        return {}
    end
    local prism, magma, shadow = definition("PrismWarden"), definition("Magmaborn"), definition("ShadowMonarch")
    local beam, leap = prism.Beam, magma.Leap

    local function finite(number)
        return type(number) == "number" and number == number and math.abs(number) < math.huge
    end
    local function vector(value)
        return typeof(value) == "Vector3" and finite(value.X) and finite(value.Y) and finite(value.Z)
            and math.abs(value.X) < 1e6 and math.abs(value.Y) < 1e6 and math.abs(value.Z) < 1e6
    end
    local function impactTime(at, duration)
        -- Beam/Magma packets have no server timestamp. Correct their receipt time
        -- with the measured one-way estimate; Ruler throws use native LaunchTime.
        local inbound = 0
        if ctx.IncomingDelay then
            local ok, value = pcall(ctx.IncomingDelay)
            if ok and finite(value) then inbound = math.clamp(value, 0, .25) end
        end
        return at + duration - inbound
    end
    local function rootOf(character)
        if typeof(character) ~= "Instance" or not character:IsA("Model") or not character:IsDescendantOf(W) then return end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        local root = character:FindFirstChild("HumanoidRootPart")
        if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then return root end
    end
    local function canAffect(owner, target)
        if not owner or not target or owner == target then return false end
        local sourcePlayer, targetPlayer = Players:GetPlayerFromCharacter(owner), Players:GetPlayerFromCharacter(target)
        if sourcePlayer and targetPlayer and sourcePlayer.Team ~= nil and sourcePlayer.Team == targetPlayer.Team
            and not sourcePlayer.Neutral and not targetPlayer.Neutral then return false end
        if ctx.CanAffectTarget then
            local ok, allowed = pcall(ctx.CanAffectTarget, owner, target)
            if not ok or allowed ~= true then return false end
        end
        return true
    end
    local function sourceRoot(owner)
        local root = rootOf(owner)
        if not root or owner == LP.Character or not canAffect(owner, LP.Character) then return end
        return root
    end
    local function interrupted(owner, flying)
        if not ctx.States or type(ctx.States.HasAny) ~= "function" then return false end
        local states = flying and {"Ragdolled", "Stunned"}
            or {"CombatDisabled", "Ragdolled", "Stunned", "Immobilized", "MovementInputDisabled"}
        local ok, blocked = pcall(ctx.States.HasAny, owner, states)
        return not ok or blocked == true
    end
    local function velocity(root)
        local value = root.AssemblyLinearVelocity
        return vector(value) and value.Magnitude <= 180 and value or Vector3.zero
    end
    local function characterOf(part)
        local model = part:FindFirstAncestorOfClass("Model")
        while model and not model:FindFirstChildOfClass("Humanoid") do
            model = model.Parent and model.Parent:FindFirstAncestorOfClass("Model")
        end
        return model
    end
    local function params(excluded, respect)
        local result = RaycastParams.new()
        result.FilterType = Enum.RaycastFilterType.Exclude
        result.FilterDescendantsInstances = excluded
        result.RespectCanCollide = respect
        return result
    end
    local function worldRay(origin, direction, owner)
        local excluded = {owner}
        local options = params(excluded, true)
        -- Native Beam excludes every humanoid model, including NPCs.
        for _ = 1, 24 do
            options.FilterDescendantsInstances = excluded
            local hit = W:Raycast(origin, direction, options)
            if not hit then return end
            local model = characterOf(hit.Instance)
            if not model then return hit end
            table.insert(excluded, model)
        end
        return false -- A crowded ambiguous ray does not prove an incoming hit.
    end
    local function sweep(origin, direction, radius, owner)
        if direction.Magnitude < .01 then return end
        local excluded, options = {owner}, params({owner}, false)
        -- Matches RulersHand's eight-pass native sphere sweep.
        for _ = 1, 8 do
            options.FilterDescendantsInstances = excluded
            local hit = W:Spherecast(origin, radius, direction, options)
            if not hit then return end
            local model = characterOf(hit.Instance)
            if model then
                if rootOf(model) and canAffect(owner, model) then return hit, model end
                table.insert(excluded, model)
            elseif hit.Instance.CanCollide and hit.Instance.Transparency < 1 then
                return hit
            else
                table.insert(excluded, hit.Instance)
            end
        end
        return false
    end
    local function overlap(cf, size)
        local options = OverlapParams.new()
        options.FilterType = Enum.RaycastFilterType.Include
        options.FilterDescendantsInstances = {LP.Character}
        return #W:GetPartBoundsInBox(cf, size, options) > 0
    end
    local function add(record)
        if #records >= 64 then table.remove(records, 1).Closed = true end
        record.Used, record.ItemAttempted, record.ItemAttempts, record.RetryAt = false, false, 0, 0
        records[#records + 1] = record
        if ctx.OnThreat then pcall(ctx.OnThreat) end
        return record
    end
    local function close(kind, owner)
        for _, record in ipairs(records) do
            if record.Kind == kind and record.Character == owner then record.Closed = true end
        end
    end

    local function receive(packet)
        if destroyed or type(packet) ~= "table" then pendingRing = nil; return end
        local at = now()
        local ring = pendingRing
        pendingRing = nil
        local power, effect = packet.PowerId, packet.EffectName
        if power == "Magmaborn" and effect == "LandingRing" and leap and vector(packet.Position)
            and finite(packet.FillTime) and math.abs(packet.FillTime - (leap.LaunchDelay + leap.FlightTime + .1)) < .05
            and finite(packet.Radius) and math.abs(packet.Radius - leap.ImpactRadius) < .05 then
            pendingRing = {Position = packet.Position, At = at, Duration = packet.FillTime}
        elseif power == "Magmaborn" and effect == "LimbTrails" and ring and at - ring.At <= .15
            and sourceRoot(packet.Target) and vector(packet.Origin)
            and finite(packet.Duration) and math.abs(packet.Duration - leap.FlightTime) < .05
            and finite(packet.Delay) and math.abs(packet.Delay - leap.LaunchDelay) < .05 then
            -- Server emits LandingRing then LimbTrails consecutively without yielding.
            -- Any intervening packet discards the unowned ring rather than guessing an owner.
            close("MagmaLeap", packet.Target)
            local impact = impactTime(ring.At, ring.Duration)
            add({Kind = "MagmaLeap", Power = power, Move = "MagmaLeap", Character = packet.Target,
                At = ring.At, ImpactAt = impact, Position = ring.Position,
                Expires = impact, Evidence = "Incoming Magma Leap"})
        elseif power == "Magmaborn" and effect == "LeapLand" then
            close("MagmaLeap", packet.Caster)
        elseif power == "PrismWarden" and effect == "BeamWindup" and beam and sourceRoot(packet.Target)
            and finite(packet.Duration) and math.abs(packet.Duration - beam.Windup) < .05
            and finite(packet.Charges) and packet.Charges % 1 == 0 and beam.Width[packet.Charges + 1] then
            close("RefractionBeam", packet.Target)
            local impact = impactTime(at, packet.Duration)
            add({Kind = "RefractionBeam", Power = power, Move = "RefractionBeam", Character = packet.Target,
                At = at, ImpactAt = impact, Expires = impact,
                Width = beam.Width[packet.Charges + 1], Evidence = "Incoming Refraction Beam"})
        elseif power == "PrismWarden" and effect == "Beam" then
            close("RefractionBeam", packet.Caster)
        elseif power == "ShadowMonarch" and (effect == "RulerRocks" or effect == "VoidDaggers") then
            if packet.Phase == "Shatter" or packet.Phase == "Drop" then
                for _, record in ipairs(records) do
                    if record.Kind == "RulersHand" and record.Id == packet.Id and record.Effect == effect
                        and (packet.Phase == "Shatter" and record.Index == packet.Index
                            or packet.Phase == "Drop" and finite(packet.From) and record.Index >= packet.From) then
                        record.Closed = true
                    end
                end
            elseif packet.Phase == "Throw" and type(packet.Id) == "string" and #packet.Id <= 128
                and finite(packet.Index) and packet.Index % 1 == 0 and sourceRoot(packet.Caster)
                and vector(packet.Start) and vector(packet.Direction) and math.abs(packet.Direction.Magnitude - 1) < .02
                and finite(packet.LaunchTime) then
                local config = effect == "VoidDaggers" and shadow.RulersAuthority or shadow.RulersHand
                local serverNow = W:GetServerTimeNow()
                if config and config.Offsets and packet.Index >= 1 and packet.Index <= #config.Offsets
                    and serverNow >= packet.LaunchTime - .05 and serverNow - packet.LaunchTime < config.Range / config.Speed then
                    local key = effect .. ":" .. packet.Id .. ":" .. packet.Index
                    if not seen[key] then
                        seen[key] = at + 2
                        local final = effect == "VoidDaggers" and packet.Index == #config.Offsets
                        add({Kind = "RulersHand", Power = power, Move = "RulersHand", Character = packet.Caster,
                            Id = packet.Id, Index = packet.Index, Effect = effect, At = at, Start = packet.Start,
                            Direction = packet.Direction, LaunchTime = packet.LaunchTime,
                            Speed = config.Speed, Lifetime = config.Range / config.Speed,
                            Radius = final and config.Final.HitRadius or config.HitRadius,
                            Expires = at + config.Range / config.Speed, Evidence = final and "Incoming final Void Dagger"
                                or effect == "VoidDaggers" and "Incoming Void Dagger" or "Incoming Ruler Rock"})
                    end
                end
            end
        end
    end

    local function prediction(record, root, ownerRoot, at, lead)
        if record.Kind == "RulersHand" then
            local elapsed = W:GetServerTimeNow() - record.LaunchTime
            if elapsed < 0 or elapsed >= record.Lifetime then return end
            local direction = record.Direction * record.Speed
            local position = record.Start + direction * elapsed
            -- Backdated throws may already have hit a wall/player before reaching this client.
            if elapsed > .002 and sweep(record.Start, position - record.Start, record.Radius, record.Character) ~= nil then return end
            local horizon = math.min(lead, record.Lifetime - elapsed)
            local relative = direction - velocity(root)
            if relative.Magnitude < .01 then return end
            local options = RaycastParams.new()
            options.FilterType = Enum.RaycastFilterType.Include
            options.FilterDescendantsInstances = {LP.Character}
            local hit = W:Spherecast(position, record.Radius, relative * horizon, options)
            if not hit then return end
            local eta = hit.Distance / relative.Magnitude
            if eta < 0 or eta > horizon then return end
            local obstruction, target = sweep(position, direction * eta, record.Radius, record.Character)
            if obstruction == false or obstruction and target ~= LP.Character then return end
            return eta
        end
        local eta = record.ImpactAt - at
        if eta < 0 or eta > lead then return end
        if record.Kind == "MagmaLeap" then
            if interrupted(record.Character, true) then return end
            local ownerPosition = ownerRoot.Position + velocity(ownerRoot) * eta
            local ownerOffset = ownerPosition - record.Position
            if Vector3.new(ownerOffset.X, 0, ownerOffset.Z).Magnitude > leap.LandTolerance then return end
            local offset = root.Position + velocity(root) * eta - record.Position
            if math.abs(offset.Y) <= 8 and Vector3.new(offset.X, 0, offset.Z).Magnitude <= leap.ImpactRadius then return eta end
        elseif record.Kind == "RefractionBeam" then
            if interrupted(record.Character, false) then return end
            local look = ownerRoot.CFrame.LookVector
            local flat = Vector3.new(look.X, 0, look.Z)
            if flat.Magnitude < .01 then return end
            flat = flat.Unit
            local origin = ownerRoot.Position + velocity(ownerRoot) * eta + Vector3.new(0, 1, 0)
            local hit = worldRay(origin, flat * beam.Length, record.Character)
            if hit == false then return end
            local length = hit and (hit.Position - origin).Magnitude or beam.Length
            if length < .01 then return end
            local cf = CFrame.lookAt(origin, origin + flat) * CFrame.new(0, 0, -length / 2)
            cf = cf - velocity(root) * eta
            if overlap(cf, Vector3.new(record.Width, beam.Height, length)) then return eta end
        end
    end

    function controller:Select(root, at, lead)
        if destroyed or not root or not LP.Character or not finite(lead) or lead <= 0 then return end
        lead = math.min(lead, .6) -- Native Flowstate protection window is .7 seconds.
        local selected, selectedRoot, bestEta
        for index = #records, 1, -1 do
            local record = records[index]
            local ownerRoot = sourceRoot(record.Character)
            if record.Closed or at > record.Expires or not ownerRoot then
                table.remove(records, index)
            elseif not record.Used and not record.ItemAttempted and (record.ItemAttempts or 0) < 2
                and at >= (record.RetryAt or 0) and (not ctx.Eligible or ctx.Eligible(record, at)) then
                local eta = prediction(record, root, ownerRoot, at, lead)
                if eta and (not bestEta or eta < bestEta) then selected, selectedRoot, bestEta = record, ownerRoot, eta end
            end
        end
        for key, expires in pairs(seen) do if at > expires then seen[key] = nil end end
        return selected, selectedRoot, bestEta
    end
    function controller:Destroy()
        if destroyed then return end
        destroyed, pendingRing = true, nil
        for _, connection in ipairs(connections) do connection:Disconnect() end
        table.clear(connections)
        table.clear(records)
        table.clear(seen)
    end
    local camera = child(child(child(RS, "Remotes"), "Gameplay"), "Camera")
    local replication = child(camera, "EffectReplication")
    if replication and replication:IsA("RemoteEvent") then
        connections[#connections + 1] = replication.OnClientEvent:Connect(receive)
    end
    return controller
end
