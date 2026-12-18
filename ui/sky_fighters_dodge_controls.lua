-- Sky Fighters Dodge options. Creating controls never enables gameplay.
return function(section, env)
    local controls = {}
    local function milliseconds(value, fallback)
        local n = tonumber(value)
        if not n or n ~= n or math.abs(n) == math.huge then return fallback end
        return math.clamp(math.floor(n + .5), 1, 100)
    end
    local function config()
        local c = env.__ALLEN_SKY_COMBAT_CONFIG
        if type(c) ~= "table" then c = {}; env.__ALLEN_SKY_COMBAT_CONFIG = c end
        c.DodgeReactionMs = milliseconds(c.DodgeReactionMs, 5)
        return c
    end
    local function sync()
        controls.DodgeReactionMs.Set(config().DodgeReactionMs, true)
    end
    local function setOption(value)
        local c = config()
        local previous = c.DodgeReactionMs
        value = milliseconds(value, previous)
        local targets, seen = {}, {}
        local function include(state)
            if type(state) == "table" and not state.Destroyed and not seen[state]
                and type(state.SetOption) == "function" then
                seen[state] = true
                targets[#targets + 1] = state
            end
        end
        local full = env.__ALLEN_MATCH_combat
        if type(full) == "table" and full.Enabled then include(full) end
        include(env.__ALLEN_MATCH_dodgeitem)
        include(env.__ALLEN_MATCH_dodge)
        for _, state in ipairs(targets) do
            local called, accepted, err = pcall(state.SetOption, state, "DodgeReactionMs", value)
            if not called or accepted == false then
                -- Match controllers share this table; retain the previous setting
                -- if any current controller rejects the option.
                c.DodgeReactionMs = previous
                sync()
                return false, called and err or accepted
            end
        end
        c.DodgeReactionMs = value
        sync()
        return true
    end
    controls.DodgeReactionMs = section:AddSlider({
        Name = "Dodge Reaction Interval", Min = 1, Max = 100,
        Default = config().DodgeReactionMs, Decimals = 0, Suffix = " ms", Flag = "Allen.Sky." .. "DodgeReactionMs",
        Tooltip = "Time between local threat checks, on the next available frame. Native attack and power events can wake checks sooner. Native Dodge cooldowns and state restrictions remain active.",
        Callback = setOption,
    })
    controls.Sync = sync
    sync()
    return controls
end
