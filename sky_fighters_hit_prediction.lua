-- Bounded motion fitting and oriented-box forecasts. No input or combat requests.
return function()
    local api = {}
    local histories = setmetatable({}, {__mode = "k"})
    local zero = Vector3.zero
    local function finite(n)
        return type(n) == "number" and n == n and math.abs(n) < math.huge
    end
    local function vector(v)
        return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z)
            and math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)) < 1e6
    end
    local function limit(v, maximum)
        return v.Magnitude > maximum and v.Unit * maximum or v
    end
    local function transform(cf)
        return typeof(cf) == "CFrame" and vector(cf.Position) and vector(cf.RightVector)
            and vector(cf.UpVector) and vector(cf.LookVector)
            and math.abs(cf.RightVector.Magnitude - 1) < .01
            and math.abs(cf.UpVector.Magnitude - 1) < .01 and math.abs(cf.LookVector.Magnitude - 1) < .01
    end
    function api:Observe(root, now)
        local position, velocity = root.Position, root.AssemblyLinearVelocity
        if not finite(now) or not vector(position) or not vector(velocity) or velocity.Magnitude > 180 then
            histories[root] = nil
            return nil
        end
        local history = histories[root]
        if not history then history = {}; histories[root] = history end
        if history.BlockedUntil and now < history.BlockedUntil then return nil end
        history.BlockedUntil = nil
        local previous = history[#history]
        if previous then
            local dt = now - previous.Time
            if dt < 0 or dt > .35 or (position - previous.Position).Magnitude > 6 + 180 * math.max(0, dt) then
                table.clear(history)
                history.BlockedUntil = now + .12
                return nil
            elseif dt < 1 / 60 then
                -- Fast reaction checks reuse the fit while their current position
                -- stays fresh. They must not shrink eight samples below 40 ms.
                local cached = history.Cached
                local advancedVelocity = cached and cached.Fitted
                    and cached.FittedVelocity + cached.Acceleration * dt or nil
                local fitted = advancedVelocity and advancedVelocity.Magnitude <= 180
                    and (advancedVelocity - velocity).Magnitude <= 45 or false
                return {Position = position, Velocity = velocity,
                    Acceleration = fitted and cached.Acceleration or zero,
                    FittedVelocity = fitted and advancedVelocity or nil, Fitted = fitted}
            end
        end
        history[#history + 1] = {Time = now, Position = position}
        while #history > 8 or (#history > 1 and now - history[1].Time > .25) do table.remove(history, 1) end
        local sample = {Position = position, Velocity = velocity, Acceleration = zero, Fitted = false}
        history.Cached = sample
        if #history < 3 or now - history[1].Time < .04 then return sample end
        -- Weighted least squares: p(t)-p(0) = velocity*t + .5*acceleration*t^2.
        -- Anchoring the fit at the current replicated position prevents intercept drift.
        local s2, s3, s4, y1, y2 = 0, 0, 0, zero, zero
        for _, point in ipairs(history) do
            local t = point.Time - now
            local weight = 1 / (1 + 8 * math.abs(t))
            local displacement = point.Position - position
            s2 += weight * t * t
            s3 += weight * t * t * t
            s4 += weight * t * t * t * t
            y1 += displacement * (weight * t)
            y2 += displacement * (weight * t * t)
        end
        local determinant = s2 * s4 - s3 * s3
        if determinant <= 1e-12 then return sample end
        local fittedVelocity = (y1 * s4 - y2 * s3) / determinant
        local acceleration = (y2 * s2 - y1 * s3) * (2 / determinant)
        if not vector(fittedVelocity) or not vector(acceleration) or fittedVelocity.Magnitude > 180
            or (fittedVelocity - velocity).Magnitude > 45 then return sample end
        sample.FittedVelocity = fittedVelocity * .65 + velocity * .35
        sample.Acceleration = limit(acceleration, 100)
        sample.Fitted = true
        return sample
    end
    function api:Forecast(sample, time, advanced)
        if not sample or not finite(time) or time < 0 or time > 1.2 then return end
        local v = advanced and sample.Fitted and sample.FittedVelocity or sample.Velocity
        local a = advanced and sample.Fitted and sample.Acceleration or zero
        if not vector(sample.Position) or not vector(v) or not vector(a) then return end
        local delta = v * time + a * (.5 * time * time)
        if not vector(delta) or delta.Magnitude > 180 * time + .01 then return end
        return sample.Position + delta
    end
    function api:Overlap(a, aSize, b, bSize)
        if not transform(a) or not transform(b) or not vector(aSize) or not vector(bSize) or math.min(aSize.X, aSize.Y, aSize.Z,
            bSize.X, bSize.Y, bSize.Z) <= 0 then return false end
        local axesA = {a.RightVector, a.UpVector, a.LookVector}
        local axesB = {b.RightVector, b.UpVector, b.LookVector}
        local halfA, halfB = aSize / 2, bSize / 2
        local sizesA, sizesB = {halfA.X, halfA.Y, halfA.Z}, {halfB.X, halfB.Y, halfB.Z}
        local delta, margin = b.Position - a.Position, math.huge
        local axes = {axesA[1], axesA[2], axesA[3], axesB[1], axesB[2], axesB[3]}
        for _, x in ipairs(axesA) do for _, y in ipairs(axesB) do axes[#axes + 1] = x:Cross(y) end end
        for _, candidate in ipairs(axes) do
            if candidate.Magnitude > 1e-5 then
                local axis = candidate.Unit
                local radiusA, radiusB = 0, 0
                for index = 1, 3 do
                    radiusA += sizesA[index] * math.abs(axesA[index]:Dot(axis))
                    radiusB += sizesB[index] * math.abs(axesB[index]:Dot(axis))
                end
                local penetration = radiusA + radiusB - math.abs(delta:Dot(axis))
                if penetration < .05 then return false end
                margin = math.min(margin, penetration)
            end
        end
        return true, margin
    end
    function api:Evaluate(args)
        if not transform(args.CFrame) then return end
        local contacts = args.Contacts
        if type(contacts) ~= "table" or #contacts == 0 or #contacts > 8 then return end
        local first, last = math.huge, 0
        for _, contact in ipairs(contacts) do
            if not finite(contact) or contact < 0 or contact > 1.2 then return end
            first, last = math.min(first, contact), math.max(last, contact)
        end
        local middle = (first + last) / 2
        local ownMid = self:Forecast(args.Own, middle, args.Advanced)
        local targetMid = self:Forecast(args.Target, middle, args.Advanced)
        if not ownMid or not targetMid then return end
        local facing = args.CFrame
        if args.AutoFace then
            local flat = Vector3.new(targetMid.X - ownMid.X, 0, targetMid.Z - ownMid.Z)
            if flat.Magnitude <= .01 then return end
            facing = CFrame.lookAt(args.Own.Position, args.Own.Position + flat.Unit)
        end
        local samples, worstMargin = {}, math.huge
        for _, contact in ipairs(contacts) do samples[#samples + 1] = contact end
        -- Inspect the interval too: a fast crossing between combo contact times must
        -- not make an uncertain private combo look like a guaranteed opportunity.
        for t = first, last, .04 do samples[#samples + 1] = t end
        for _, contact in ipairs(samples) do
            local ownPosition = self:Forecast(args.Own, contact, args.Advanced)
            local targetPosition = self:Forecast(args.Target, contact, args.Advanced)
            if not ownPosition or not targetPosition then return end
            if args.ClearPath and not args.ClearPath(ownPosition, targetPosition) then return end
            local attack = (facing + (ownPosition - args.Own.Position)) * CFrame.new(0, 1, -4)
            local delta, hit, bestMargin = targetPosition - args.Target.Position, false, 0
            for _, part in ipairs(args.Parts or {}) do
                local overlaps, margin = self:Overlap(attack, args.Size, part.CFrame + delta, part.Size)
                if overlaps then hit = true; bestMargin = math.max(bestMargin, margin) end
            end
            if not hit then return end
            worstMargin = math.min(worstMargin, bestMargin)
        end
        if not finite(worstMargin) then return end
        return {Facing = facing, ContactMs = middle * 1000, Margin = worstMargin,
            Score = (targetMid - ownMid).Magnitude + 1 / (worstMargin + .1),
            Fitted = args.Advanced and args.Own.Fitted and args.Target.Fitted or false}
    end
    function api:Clear()
        table.clear(histories)
    end
    return api
end
