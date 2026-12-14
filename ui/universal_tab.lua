-- Built by Olivia — https://discord.gg/ojailbreaks
-- Shared by the normal hub and dedicated game interfaces.
return function(ui, library, providedController)
    local controller = providedController
    if not controller then
        local source = game:HttpGet("https://raw.githubusercontent.com/Allen10111/allen-scripts/main/universal_sword_flick.lua?t=" .. tostring(os.time()))
        controller = assert(loadstring(source, "AllenScripts/SwordFlick"))()
    end
    if not ui.Gui.Parent then controller:Destroy(); return end
    controller:SetEnabled(false)
    local state = {Controller = controller, Destroyed = false}
    function state:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true
        controller:Destroy()
    end
    library:OnUnload(function() state:Destroy() end)
    local tab = ui:CreateTab({Name = "Universal", Icon = "globe"})
    tab.RightCol.Frame.Visible = false
    tab.LeftCol.Frame.Size = UDim2.new(1, 0, 0, 0)
    state.Tab = tab
    local section = tab:Column("left"):CreateSection({Name = "Sword Flick", Icon = "swords"})
    state.Toggle = section:AddToggle({
        Name = "Sword Flick", Description = "On sword activation: character + camera left, right, then centre.",
        Tooltip = "Works with any equipped Tool, including custom-named swords. Stops on unequip or OFF.",
        Default = false, NoConfig = true, NoFastMenu = true,
        Callback = function(value)
            if not state.Destroyed then controller:SetEnabled(value) end
        end,
    })
    state.DurationSlider = section:AddSlider({
        Name = "Flick Duration", Min = 60, Max = 2000, Default = controller.DurationMs,
        Decimals = 0, Suffix = " ms", NoConfig = true,
        Tooltip = "Total time for left, right, then centre. Lower is faster. Default: 240 ms.",
        Callback = function(value)
            if not state.Destroyed then controller:SetDurationMs(value) end
        end,
    })
    state.AngleSlider = section:AddSlider({
        Name = "Flick Angle", Min = 1, Max = 180, Default = controller.Angle,
        Decimals = 0, Suffix = "°", NoConfig = true,
        Tooltip = "Degrees to each side of the starting heading. Applies to the next activation.",
        Callback = function(value)
            if not state.Destroyed then controller:SetAngle(value) end
        end,
    })
    section:AddStat({Name = "Flick status", Get = function()
        local snapshot = controller:GetSnapshot()
        return string.format("%s · %.0f° · %d ms", snapshot.Status, snapshot.Angle, snapshot.DurationMs)
    end})
    return state
end
