-- Sky Fighters combat options. Creating controls never enables either feature.
return function(section, env, mode)
    assert(mode == "aura" or mode == "hitboxes", "Unknown Sky Fighters control group")
    local specs = {
        AuraRadius = { 3, 30, 10 }, AttackIntervalMs = { 220, 2000, 250 },
        HitboxSize = { 2, 25, 8 }, HitboxTransparency = { 0, 1, .65 }, HitboxRange = { 10, 500, 150 },
        TeamCheck = true, LineOfSight = true, AutoFace = true,
    }
    local controls = {}
    local function number(value, spec, fallback)
        local n = tonumber(value)
        if not n or n ~= n or math.abs(n) == math.huge then return fallback end
        return math.clamp(n, spec[1], spec[2])
    end
    local function config()
        local c = env.__ALLEN_SKY_COMBAT_CONFIG
        if type(c) ~= "table" then c = {}; env.__ALLEN_SKY_COMBAT_CONFIG = c end
        for key, spec in pairs(specs) do
            if type(spec) == "table" then c[key] = number(c[key], spec, spec[3])
            elseif type(c[key]) ~= "boolean" then c[key] = spec end
        end
        return c
    end
    -- Weak values synchronize shared options without polling or retaining old windows.
    local registry = env.__ALLEN_SKY_COMBAT_UI
    if type(registry) ~= "table" then
        registry = setmetatable({}, { __mode = "v" })
        env.__ALLEN_SKY_COMBAT_UI = registry
    end
    local function syncGroup(group, c)
        for key in pairs(specs) do
            if group[key] then group[key].Set(key == "HitboxTransparency" and c[key] * 100 or c[key], true) end
        end
    end
    local function sync()
        local c = config()
        for _, group in pairs(registry) do if type(group) == "table" then syncGroup(group, c) end end
    end
    local function setOption(key, value)
        local c = config()
        local spec = specs[key]
        if type(spec) == "table" then value = number(value, spec, c[key])
        elseif type(value) ~= "boolean" then value = c[key] end
        local state = env["__ALLEN_SKY_" .. mode]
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
    local function slider(key, name, suffix, decimals, tooltip, scale)
        scale = scale or 1
        local spec = specs[key]
        controls[key] = section:AddSlider({ Name = name, Min = spec[1] * scale, Max = spec[2] * scale,
            Default = initial[key] * scale, Decimals = decimals, Suffix = suffix, NoConfig = true,
            Tooltip = tooltip, Callback = function(value) setOption(key, value / scale) end })
    end
    local function toggle(key, name, tooltip)
        -- The library defers callbacks for true defaults; initialize silently below instead.
        controls[key] = section:AddToggle({ Name = name, Default = false, NoConfig = true, NoFastMenu = true,
            Tooltip = tooltip, Callback = function(value) setOption(key, value) end })
    end
    if mode == "aura" then
        slider("AuraRadius", "Aura Radius", " studs", 1, "Looks for nearby opponents. Native melee overlap and server hit validation still apply.")
        slider("AttackIntervalMs", "Attack Interval", " ms", 0, "Minimum time between equipped Fists / Pole attack requests. Native cooldowns remain active.")
        toggle("LineOfSight", "Line of Sight", "Require a clear path to the target before attacking.")
        toggle("AutoFace", "Face Target", "Turn toward the nearby target without moving your character's position.")
    else
        slider("HitboxSize", "Hitbox Size", " studs", 1, "Local size of eligible opponents' root parts. Server hit validation still applies.")
        slider("HitboxTransparency", "Hitbox Transparency", "%", 0, "0% is visible; 100% is invisible. Original appearance returns when disabled.", 100)
        slider("HitboxRange", "Hitbox Range", " studs", 0, "Only expand eligible opponents within this distance.")
    end
    toggle("TeamCheck", "Team Check", "Skip players on your team for both Kill Aura and Hitbox Expander.")
    local nextId = (tonumber(registry.NextId) or 0) + 1
    registry.NextId, registry[nextId] = nextId, controls
    controls.Sync = sync
    sync()
    return controls
end
