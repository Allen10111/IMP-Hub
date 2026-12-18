-- Aimlock options, including any keyboard/mouse/controller button supported by Roblox.
return function(section,env)
 local defaults={Range=100,FOV=150,Smoothing=0,TargetPart="Head",BindMode="Toggle",BindKey="MouseButton2",TeamCheck=false,WallCheck=true,Highlight=true}
 local c=env.__ALLEN_INK_AIMLOCK_CONFIG
 if type(c)~="table"then c={}env.__ALLEN_INK_AIMLOCK_CONFIG=c end
 for k,v in pairs(defaults)do if c[k]==nil then c[k]=v end end
 env.__ALLEN_INK_AIMLOCK_BIND_ACTIVE=false
 local controls={}
 local function sync()
  for k in pairs(defaults)do if controls[k]then controls[k].Set(c[k],true)end end
  if controls.BindKey and controls.BindKey.GetMode()~=c.BindMode then controls.BindKey.SetMode(c.BindMode)end
 end
 local function set(key,value)
  if key=="BindKey"then value=typeof(value)=="EnumItem"and value.Name or value or"None"end
  local state=env.__ALLEN_INK_AIMLOCK
  if state and not state.Destroyed then local ok=state:SetOption(key,value)if ok==false then sync();return end else c[key]=value end
  sync()
 end
 local function slider(key,name,min,max,suffix,tip)
  controls[key]=section:AddSlider({Name=name,Min=min,Max=max,Default=c[key],Decimals=0,Suffix=suffix,Flag="Allen.InkAimlock."..key,Tooltip=tip,Callback=function(v)set(key,v)end})
 end
 local function dropdown(key,name,options,tip)
  controls[key]=section:AddDropdown({Name=name,Options=options,Default=c[key],Flag="Allen.InkAimlock."..key,Tooltip=tip,Callback=function(v)set(key,v)end})
 end
 local function toggle(key,name,tip)
  controls[key]=section:AddToggle({Name=name,Default=c[key],NoFastMenu=true,Flag="Allen.InkAimlock."..key,Tooltip=tip,Callback=function(v)set(key,v)end})
 end
 controls.BindKey=section:AddKeybind({Name="Aimlock Keybind",Default=c.BindKey,Mode=c.BindMode,Flag="Allen.InkAimlock.Binding",
  Tooltip="Click, then press a keyboard key, mouse button or controller button. Backspace clears the bind; Escape cancels. Right-click changes activation mode.",
  ChangedCallback=function(key)set("BindKey",key)end,
  ModeCallback=function(mode)set("BindMode",mode)end,
  Callback=function(active)
   env.__ALLEN_INK_AIMLOCK_BIND_ACTIVE=active==true
   local state=env.__ALLEN_INK_AIMLOCK
   if state and not state.Destroyed then state:SetBindActive(active)end
  end,
 })
 dropdown("BindMode","Aim Activation",{"Toggle","Hold","Always"},"Press once to lock and again to unlock. Hold and Always are optional modes.")
 dropdown("TargetPart","Aim Target",{"Head","Chest","Body Center"},"Choose where the camera aims on the player.")
 slider("Range","Max Target Distance",1,500," studs","Aiming pauses outside this distance, but keeps the same locked player.")
 slider("FOV","Aim Area",30,400," px","Area around the screen center used to choose the initial target.")
 slider("Smoothing","Aim Smoothness",0,100,"%","0 snaps directly to the target. Higher values turn more gradually.")
 toggle("Highlight","Highlight Locked Player","Show the locked player outline and tint. Disable to reduce visual effects.")
 toggle("WallCheck","Aimlock Wall Check","Pause aiming behind walls without switching to another player.")
 toggle("TeamCheck","Aimlock Team Check","Skip players on the same non-neutral team.")
 section:AddStat({Name="Aimlock Status",Interval=.25,Get=function()
  local state=env.__ALLEN_INK_AIMLOCK
  return state and not state.Destroyed and state.Status or"Off"
 end})
 controls.Sync=sync;sync();return controls
end
