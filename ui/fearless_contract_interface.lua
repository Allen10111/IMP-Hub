-- Built by Olivia — https://discord.gg/ojailbreaks
return function(app, library, root)
    local ui = library:CreateWindow({Title = "Allen Scripts Hub", Subtitle = "Allen10111 · Fearless Contract",
        Logo = false, Art = false, MenuArt = false, OpenControl = "Button", TopButtons = {"bell", "settings"},
        ToggleKey = Enum.KeyCode.RightShift, LoaderSound = false, NotifySound = false, Blur = false,
        TeleportUrl = "https://raw.githubusercontent.com/Allen10111/allen-scripts/main/allen_scripts_hub.lua",
        ExecuteOnTeleport = false})
    ui.Gui.Name = "AllenScripts_FearlessContract"
    ui.Gui.DisplayOrder = 1000020
    app.Interface, app.InterfaceLibrary, app.Gui = ui, library, ui.Gui
    app.AutoDetectedGame = "Fearless Contract"
    local tabs, controls = {}, {Features = {}, Options = {}}
    app.GameTabs, app.InterfaceControls = tabs, controls
    local env = type(getgenv) == "function" and getgenv() or _G
    local coreDestroy = app.Destroy
    local unloading = false
    local function cleanup()
        coreDestroy(app)
        if env.__ALLEN_GENERAL_HUB == app then env.__ALLEN_GENERAL_HUB = nil end
    end
    function app:Destroy()
        if unloading then return end
        unloading = true
        cleanup()
        library:Unload()
    end
    library:OnUnload(function() unloading = true; cleanup() end)
    local function section(page, name, icon)
        local tab = tabs[page]
        if not tab then
            tab = ui:CreateTab({Name = ({Aim="Aim Assist",Visuals="ESP",Utility="Tools"})[page] or page, Icon = icon})
            tabs[page] = tab
            tab.RightCol.Frame.Visible = false
            tab.LeftCol.Frame.Size = UDim2.new(1, 0, 0, 0)
        end
        return tab:Column("left"):CreateSection({Name = name, Icon = icon})
    end
    local function setting(target, key, name, description)
        local spec = app.Schema[key]
        local cfg = {Name = name, Description = description, Tooltip = description,
            Default = app.Config[key], Flag = "Allen.Fearless.Option." .. key, NoFastMenu = true}
        cfg.Callback = function(value)
            local ok, err = app:Set(key, value)
            if not ok then ui:Notify({Title = name, Text = tostring(err), Type = "warning", Sound = false}) end
        end
        local control
        if spec[1] == "boolean" then
            -- Avoid deferred default callbacks overwriting settings restored after creation.
            local initial = cfg.Default
            cfg.Default = false
            control = target:AddToggle(cfg)
            control:Set(initial, true)
        elseif spec[1] == "choice" then cfg.Options = spec[3]; control = target:AddDropdown(cfg)
        elseif spec[1] == "color" then cfg.Default = Color3.fromHex(app.Config[key]); control = target:AddColorPicker(cfg)
        else
            cfg.Min, cfg.Max, cfg.Decimals = spec[3], spec[4], 0
            cfg.Suffix = key:find("Ms$") and " ms" or (key == "AimFov" and " px")
                or key:find("Range$") and " studs" or (key == "SilentChance" or key == "ESPFillAlpha") and "%" or ""
            control = target:AddSlider(cfg)
        end
        controls.Options[key] = control
        return control
    end
    local function feature(target, key, name, description)
        local control
        control = target:AddToggle({Name = name, Description = description, Default = false,
            Flag = "Allen.Fearless.Feature." .. key, NoFastMenu = true, Callback = function(value)
                local ok, err = app:SetEnabled(key, value)
                if not ok then
                    control:Set(false, true)
                    ui:Notify({Title = name, Text = tostring(err), Type = "warning", Sound = false})
                end
            end})
        controls.Features[key] = control
    end
    local aim = section("Aim", "Aimbot", "crosshair")
    feature(aim, "aimbot", "Aimbot", "Turns the camera toward the nearest eligible target in the aim circle.")
    setting(aim, "AimActivation", "Aim Activation", "Choose a held input, or Always for continuous tracking.")
    setting(aim, "AimResponseMs", "Aim Response", "Lower is faster. 0 ms snaps immediately.")
    setting(aim, "AimPart", "Aimbot Target Region", "Select head, torso, arms, legs or root. Mesh limbs use the game's native hit regions.")
    aim:AddStat({Name = "Current target", Get = function() return app:GetSnapshot().Target end})
    aim:AddStat({Name = "Aimbot status", Get = function() return app:GetSnapshot().AimStatus end})
    local silent = section("Aim", "Silent Aim", "focus")
    feature(silent, "silent", "Silent Aim", "Redirects native gun aiming without turning the visible camera.")
    setting(silent, "SilentChance", "Redirect Chance", "Chance per native weapon aim request; 0% passes through unchanged.")
    setting(silent, "SilentPart", "Silent Aim Target Region", "Independent body-region selection for silent aim.")
    silent:AddStat({Name = "Silent aim status", Get = function() return app:GetSnapshot().SilentStatus end})
    silent:AddStat({Name = "Redirected requests", Get = function() return tostring(app:GetSnapshot().Redirects) end})
    local targeting = section("Aim", "Shared Targeting", "scan")
    setting(targeting, "AimFov", "Aim Radius", "Maximum distance from the chosen aim origin in screen pixels.")
    setting(targeting, "AimRange", "Aim Range", "Maximum target distance in studs.")
    setting(targeting, "AimOrigin", "Aim Origin", "Centre crosshair or the current mouse position.")
    setting(targeting, "AimTeamCheck", "Ignore Teammates", "Skip players on your team.")
    setting(targeting, "AimWallCheck", "Visibility Check", "Require a clear client-side ray to the target.")
    setting(targeting, "AimPredictionMs", "Movement Lead", "Optional linear lead based on target velocity. 0 ms disables it.")
    setting(targeting, "FovVisible", "Show Aim Circle", "Display the aim radius while an aim feature is enabled.")
    local weapons = section("Weapons", "Weapon Controls", "swords")
    feature(weapons, "norecoil", "No Recoil", "Suppress native camera kick. Switch OFF to restore normal recoil.")
    feature(weapons, "nospread", "No Spread (Local)", "Remove the local spread calculation. The server still decides hit accuracy.")
    feature(weapons, "autoreload", "Auto Reload", "Use the native reload handler when ammunition reaches the threshold.")
    setting(weapons, "ReloadThreshold", "Reload At", "Reload when this many rounds or fewer remain. 0 means empty.")
    setting(weapons, "ReloadDelayMs", "Reload Delay", "Delay after reaching the ammunition threshold.")
    weapons:AddStat({Name = "Ammunition", Get = function() return app:GetSnapshot().Ammo end})
    weapons:AddStat({Name = "Reload requests", Get = function() return tostring(app:GetSnapshot().Reloads) end})
    local visuals = section("ESP", "Player ESP", "eye")
    feature(visuals, "esp", "ESP", "Local player highlights and configurable nametags.")
    setting(visuals, "ESPRange", "ESP Range", "Maximum display distance in studs.")
    setting(visuals, "ESPTeamCheck", "Ignore Teammates", "Hide your own team from ESP.")
    setting(visuals, "ESPHighlight", "Highlights", "Outline and fill eligible character models.")
    setting(visuals, "ESPThroughWalls", "Through Walls", "Draw highlights and labels over obstructing geometry.")
    setting(visuals, "ESPNametags", "Player Names", "Include display names in labels.")
    setting(visuals, "ESPDistance", "Distance", "Include distance in studs.")
    setting(visuals, "ESPHealth", "Health", "Include current humanoid health.")
    setting(visuals, "ESPColor", "ESP Colour", "Colour for highlights and label text.")
    setting(visuals, "ESPFillAlpha", "Fill Transparency", "100% removes the fill while preserving the outline.")
    setting(visuals, "ESPUpdateMs", "Refresh Interval", "Time between ESP updates; lower refreshes more often.")
    visuals:AddStat({Name = "Displayed players", Get = function() return tostring(app:GetSnapshot().ESPCount) end})
    local movement = section("Movement", "Infinite Jump", "footprints")
    feature(movement, "infjump", "Infinite Jump", "Jump again in mid-air using the normal jump button.")
    setting(movement, "JumpVelocity", "Jump Velocity", "Upward velocity applied on each accepted jump request.")
    setting(movement, "JumpCooldownMs", "Jump Interval", "Minimum time between accepted jump requests.")
    movement:AddStat({Name = "Accepted jumps", Get = function() return tostring(app:GetSnapshot().Jumps) end})
    local profile = ui:GetProfileTab():Column("right"):CreateSection({Name = "Allen Scripts Hub", Icon = "sparkles"})
    profile:AddLabel("Allen Scripts Hub · Fearless Contract")
    profile:AddLabel("Built by Olivia — https://discord.gg/ojailbreaks")
    profile:AddStat({Name = "Status", Get = function() local s = app:GetSnapshot(); return s.Error ~= "" and s.Error or "Ready · features start OFF" end})
    profile:AddButton({Name = "Unload Allen Scripts Hub", NoConfig = true, Callback = function() app:Destroy() end})
    local function optionalTab(path, label, assign)
        task.spawn(function()
            local ok, result = pcall(function()
                local source = game:HttpGet(root .. path)
                if app.Destroyed then return end
                return assert(loadstring(source, "AllenScripts/" .. label))()(ui, library)
            end)
            if ok and result and assign then assign(result)
            elseif not ok and not app.Destroyed then warn("[Allen Scripts Hub " .. label .. "] " .. tostring(result)) end
        end)
    end
    optionalTab("ui/universal_tab.lua", "Universal", function(panel) app.Universal = panel; tabs.Universal = panel.Tab end)
    optionalTab("ui/script_users.lua", "ScriptUsers")
    ui:AddSettingsTab()
    ui.Watermark.Visible = true
    app.SelectTab = function(_, name) if tabs[name] then ui:SelectTab(tabs[name]) end end
    ui:SelectTab(tabs.Aim)
    return ui
end
