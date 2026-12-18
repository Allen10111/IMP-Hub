-- Ink Game Auto Dash frame timing. Uses the hub's normal saved config.
return function(section,env,hub)
 local phases={"PreSimulation","PostSimulation","PreRender","Heartbeat"}
 local allowed={}for _,v in ipairs(phases)do allowed[v]=true end
 local c=env.__ALLEN_INK_DASH_CONFIG
 if type(c)~="table"then c={}env.__ALLEN_INK_DASH_CONFIG=c end
 if not allowed[c.UpdatePhase]then c.UpdatePhase="PreRender"end
 local controls={}
 controls.UpdatePhase=section:AddDropdown({
  Name="Auto Dash Update Timing",Options=phases,Default=c.UpdatePhase,
  Flag="Allen.InkDash.UpdatePhase",
  Tooltip="Choose when Auto Dash checks threats each frame. The native dash cooldown stays the same.",
  Callback=function(value)
   if not allowed[value]then return end
   local state=hub and hub.Controllers and hub.Controllers.dodge or env.__INK_GAME_AUTO_DODGE
   if state and not state.Destroyed and type(state.SetOption)=="function"then
    local ok=state:SetOption("UpdatePhase",value)
    if ok==false then
     if controls.UpdatePhase then controls.UpdatePhase.Set(c.UpdatePhase,true)end
     return
    end
   end
   c.UpdatePhase=value
  end,
 })
 section:AddLabel("PreSimulation: Before physics.\nPostSimulation: Just after physics.\nPreRender: Before the frame is drawn.\nHeartbeat: General updates after physics.")
 controls.Sync=function()controls.UpdatePhase.Set(c.UpdatePhase,true)end
 return controls
end
