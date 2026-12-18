-- Basically FNF playback controls. Options remain available before Auto Play starts.
return function(section, env, library)
    local presets = {
        Legit = { Accuracy = 95, MissChance = 3 },
        Blatant = { Accuracy = 100, MissChance = 0 },
    }
    local controls = {}
    local function percent(value, fallback)
        local n = tonumber(value)
        if not n or n ~= n or math.abs(n) == math.huge then return fallback end
        return math.clamp(n, 0, 100)
    end
    local function config()
        local c = env.__BFNF_AUTOPLAY_CONFIG
        if type(c) ~= "table" then c = {}; env.__BFNF_AUTOPLAY_CONFIG = c end
        if not presets[c.Mode] and c.Mode ~= "Custom" then c.Mode = "Legit" end
        local defaults = presets[c.Mode] or presets.Legit
        c.Accuracy = percent(c.Accuracy, defaults.Accuracy)
        c.MissChance = percent(c.MissChance, defaults.MissChance)
        return c
    end
    local function sync()
        local c = config()
        if controls.Mode then controls.Mode.Set(c.Mode, true) end
        if controls.Accuracy then controls.Accuracy.Set(c.Accuracy, true) end
        if controls.MissChance then controls.MissChance.Set(c.MissChance, true) end
    end
    local function controller()
        local state = env.__BFNF_AUTOPLAY
        return type(state) == "table" and not state.Destroyed and state or nil
    end
    local function setMode(mode)
        local state = controller()
        if state and type(state.SetMode) == "function" then
            state:SetMode(mode)
        else
            local c = config()
            c.Mode = mode
            local preset = presets[mode]
            if preset then c.Accuracy, c.MissChance = preset.Accuracy, preset.MissChance end
        end
        sync()
    end
    local function setOption(key, value)
        local c = config()
        value = percent(value, c[key])
        local state = controller()
        if state and type(state.SetOption) == "function" then
            state:SetOption(key, value)
        else
            c[key], c.Mode = value, "Custom"
        end
        sync()
    end
    local initial = config()
    controls.Mode = section:AddDropdown({
        Name = "Play Style", Options = { "Legit", "Blatant", "Custom" }, Default = initial.Mode, NoConfig = true,
        Tooltip = "Legit: 95% timing accuracy, 3% misses. Blatant: centered timing, no intentional misses. Custom keeps your sliders.",
        Callback = setMode,
    })
    controls.Accuracy = section:AddSlider({
        Name = "Timing Accuracy", Min = 0, Max = 100, Default = initial.Accuracy, Decimals = 1, Suffix = "%", NoConfig = true,
        Tooltip = "Higher values press closer to the note center. Lower values vary early/late timing. This is not an exact final-score percentage.",
        Callback = function(value) setOption("Accuracy", value) end,
    })
    controls.MissChance = section:AddSlider({
        Name = "Miss Chance", Min = 0, Max = 100, Default = initial.MissChance, Decimals = 1, Suffix = "%", NoConfig = true,
        Tooltip = "Chance to intentionally skip each new note. 0% skips none; 100% skips every note. Skipped holds miss their head too.",
        Callback = function(value) setOption("MissChance", value) end,
    })
    if library then
        library:RegisterFunction("Allen.BFNF.Options", function()
            local c=config(); return {Mode=c.Mode,Accuracy=c.Accuracy,MissChance=c.MissChance}
        end, function(data)
            if type(data)~="table" or (not presets[data.Mode] and data.Mode~="Custom") then return end
            setMode(data.Mode)
            if data.Mode=="Custom" then setOption("Accuracy",data.Accuracy);setOption("MissChance",data.MissChance) end
        end)
    end
    sync()
    return controls
end
