-- Sky Fighters Aura options. Creating controls never enables gameplay.
return function(section, env, mode)
    mode = mode or "aura"
    assert(mode == "aura", "Unknown Sky Fighters control group")
    local specs = {
        AuraRadius = { 3, 30, 10 }, AttackIntervalMs = { 220, 2000, 250 },
        AuraReactionMs = { 1, 100, 5, true },
        TeamCheck = true, LineOfSight = true, AutoFace = true,
        AutoTiming = false, AdvancedPrediction = true,
    }
    local controls = {}
    -- The old body-expansion group and its cross-group registry are retired.
    env.__ALLEN_SKY_COMBAT_UI = nil
    local function number(value, spec, fallback)
        local n = tonumber(value)
        if not n or n ~= n or math.abs(n) == math.huge then return fallback end
        if spec[4] then n = math.floor(n + .5) end
        return math.clamp(n, spec[1], spec[2])
    end
    local function config()
        local c = env.__ALLEN_SKY_COMBAT_CONFIG
        if type(c) ~= "table" then c = {}; env.__ALLEN_SKY_COMBAT_CONFIG = c end
        c.HitboxSize, c.HitboxTransparency, c.HitboxRange = nil, nil, nil
        for key, spec in pairs(specs) do
            if type(spec) == "table" then c[key] = number(c[key], spec, spec[3])
            elseif type(c[key]) ~= "boolean" then c[key] = spec end
        end
        return c
    end
    local function sync()
        local c = config()
        for key in pairs(specs) do if controls[key] then controls[key].Set(c[key], true) end end
    end
    local function setOption(key, value)
        local c = config()
        local spec = specs[key]
        if type(spec) == "table" then value = number(value, spec, c[key])
        elseif type(value) ~= "boolean" then value = c[key] end
        local state = env.__ALLEN_SKY_aura
        if type(state) == "table" and not state.Destroyed and type(state.SetOption) == "function" then
            local ok, err = state:SetOption(key, value)
            if ok == false then sync(); return false, err end
        else
            c[key] = value
        end
        sync()
        return true
    end
    local initial = config()
    local function slider(key, name, suffix, decimals, tooltip)
        local spec = specs[key]
        controls[key] = section:AddSlider({ Name = name, Min = spec[1], Max = spec[2],
            Default = initial[key], Decimals = decimals, Suffix = suffix, Flag = "Allen.Sky." .. key,
            Tooltip = tooltip, Callback = function(value) setOption(key, value) end })
    end
    local function toggle(key, name, tooltip)
        -- The library defers callbacks for true defaults; initialize silently below instead.
        controls[key] = section:AddToggle({ Name = name, Default = false, Flag = "Allen.Sky." .. key, NoFastMenu = true,
            Tooltip = tooltip, Callback = function(value) setOption(key, value) end })
    end
    slider("AuraRadius", "Aura Radius", " studs", 1, "Looks for nearby opponents. Each style keeps its native attack box and server hit validation.")
    slider("AuraReactionMs", "Aura Reaction Interval", " ms", 0, "Time between local target and timing checks, on the next available frame. Native attack events can wake checks sooner. The minimum attack interval and native cooldowns remain active.")
    slider("AttackIntervalMs", "Minimum Attack Interval", " ms", 0, "Minimum time between attack requests, including Auto Timing. Equipped styles keep their native cooldowns.")
    toggle("AutoTiming", "Auto Timing", "Wait until the target is expected inside your style's native attack box when the swing connects. Uses attack windup and relative movement; keeps the minimum attack interval and native cooldowns.")
    toggle("AdvancedPrediction", "Advanced Prediction", "Refine Auto Timing with bounded acceleration from recent movement samples, alongside relative velocity. Applies only while Auto Timing is on.")
    toggle("LineOfSight", "Line of Sight", "Require a clear path to the target before attacking.")
    toggle("AutoFace", "Face Target", "Turn toward the nearby target without moving your character's position.")
    toggle("TeamCheck", "Team Check", "Skip players on your team when choosing a Kill Aura target.")
    controls.Sync = sync
    sync()
    return controls
end
