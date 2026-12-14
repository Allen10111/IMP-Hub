-- Timing-only PNG sprite-atlas player. Frame is zero-based; Elapsed is loop phase in seconds.
-- The owner supplies one shared heartbeat and pauses hidden images with Step(dt, false).
return function(image, spec)
    spec = spec or {}
    local function finite(value)
        return type(value) == "number" and value == value and value > -math.huge and value < math.huge
    end
    local function integer(value, fallback, maximum)
        return finite(value) and math.clamp(math.floor(value), 1, maximum) or fallback
    end
    local width = integer(spec.Width, 128, 16384)
    local height = integer(spec.Height, 128, 16384)
    local count = integer(spec.Frames, 1, 4096)
    local columns = integer(spec.Columns, 1, 4096)
    local gutter = finite(spec.Gutter) and math.clamp(math.floor(spec.Gutter), 0, 64) or 0
    local strideX, strideY = width + gutter * 2, height + gutter * 2
    local ends, total = {}, 0
    for i = 1, count do
        local duration = type(spec.Delays) == "table" and spec.Delays[i] or nil
        -- Bound malformed timing without allowing zero-duration frames or an infinite timeline.
        duration = finite(duration) and duration > 0 and math.clamp(duration, 0.001, 60) or 0.08
        total += duration
        ends[i] = total
    end
    local player = { Frame = 0, Elapsed = 0, FrameCount = count, Speed = 1, TotalDuration = total }
    image.ImageRectSize = Vector2.new(width, height)
    image.ImageRectOffset = Vector2.new(gutter, gutter)

    local function apply(frame)
        image.ImageRectOffset = Vector2.new((frame % columns) * strideX + gutter, math.floor(frame / columns) * strideY + gutter)
    end
    function player:Reset()
        self.Frame, self.Elapsed = 0, 0
        apply(0)
        return self
    end
    function player:SetSpeed(multiplier)
        self.Speed = finite(multiplier) and math.clamp(multiplier, 0.1, 4) or 1
        return self
    end
    function player:Step(dt, active)
        if not active or not finite(dt) or dt <= 0 then return self.Frame end
        -- Modulo before multiplying also handles very large finite dt without overflowing.
        local advance = (dt % (total / self.Speed)) * self.Speed
        self.Elapsed = (self.Elapsed + advance) % total
        local low, high = 1, count
        while low < high do
            local mid = math.floor((low + high) / 2)
            if self.Elapsed < ends[mid] then high = mid else low = mid + 1 end
        end
        local frame = low - 1
        if frame ~= self.Frame then self.Frame = frame apply(frame) end
        return self.Frame
    end
    return player
end
