-- Allen Scripts Hub: Basically FNF: Remix. Native lane input, hub controls only.
assert(game.GameId==2443177453,"Open Basically FNF: Remix")
assert(type(getfenv)=="function" and debug and type(debug.getupvalues)=="function","Executor requires getfenv and debug.getupvalues")
local env=getgenv()
if env.__BFNF_AUTOPLAY then env.__BFNF_AUTOPLAY:Destroy() end
local presets={Legit={Accuracy=95,MissChance=3},Blatant={Accuracy=100,MissChance=0}}
local function percent(value,fallback)
    local number=tonumber(value)
    if not number or number~=number or number==math.huge or number==-math.huge then return fallback end
    return math.clamp(number,0,100)
end
local config=type(env.__BFNF_AUTOPLAY_CONFIG)=="table" and env.__BFNF_AUTOPLAY_CONFIG or {}
if config.Mode~="Legit" and config.Mode~="Blatant" and config.Mode~="Custom" then config.Mode="Legit" end
local defaults=presets[config.Mode] or presets.Legit
config.Accuracy=percent(config.Accuracy,defaults.Accuracy)
config.MissChance=percent(config.MissChance,defaults.MissChance)
env.__BFNF_AUTOPLAY_CONFIG=config
local LP=game:GetService("Players").LocalPlayer
local main=LP:WaitForChild("PlayerGui"):WaitForChild("Main",10)
assert(main and main:FindFirstChild("FNFMain"),"Note engine not ready")
local song=main.FNFMain.Modules.songPlay
local module=require(song)
local function up(fn) return debug.getupvalues(fn) end
local function settingsOf(fn)
    local ok,scope=pcall(getfenv,fn)
    local globals=ok and type(scope)=="table" and scope._G
    return type(globals)=="table" and type(globals.Settings)=="table" and globals.Settings or nil
end
local native,engine
local inputModules=song:FindFirstChild("Input")
local noteModules=song:FindFirstChild("Notes")
if song:FindFirstChild("Core") and inputModules and inputModules:FindFirstChild("Controls")
    and noteModules and noteModules:FindFirstChild("Hit") and noteModules:FindFirstChild("Skins") then
    -- The current game exports its input handlers from separate modules.
    local core=require(song.Core)
    local controls=require(inputModules.Controls)
    local hit=require(noteModules.Hit)
    local skins=require(noteModules.Skins)
    assert(type(core)=="table" and type(controls)=="table" and type(hit)=="table" and type(skins)=="table","Unsupported modular note engine")
    native={KeyPress=controls.KeyPress,KeyLift=controls.KeyLift,NoteInput=hit.NoteInput}
    assert(type(native.KeyPress)=="function" and type(native.KeyLift)=="function" and type(native.NoteInput)=="function","Modular input handlers unavailable")
    local p,l,n=up(native.KeyPress),up(native.KeyLift),up(native.NoteInput)
    assert(type(core.State)=="table" and type(core.State.Playing)=="boolean"
        and type(core.LaneNotes)=="table" and type(core.holding)=="table" and type(core.animHolding)=="table"
        and type(controls.LaneMap)=="table" and type(skins.NoteKeys)=="table"
        and p[1]==core.State and p[2]==controls.LaneMap and type(p[3])=="table"
        and p[4]==core.holding and p[6]==native.NoteInput
        and l[1]==core.State and l[2]==controls.LaneMap and l[3]==p[3]
        and l[4]==core.holding and l[5]==core.animHolding and l[6]==skins.NoteKeys
        and n[4]==core.State and n[5]==core.LaneNotes,"Unsupported modular input layout")
    engine={Kind="modular",Down=p[3],Holding=core.holding,AnimHolding=core.animHolding,NoteKeys=skins.NoteKeys,LateWindow=.06525,HoldEnd=.5}
    function engine.Read()
        local s=core.State
        local speed=tonumber(s.CurrentSongSpeed)
        return s.Playing,s.CurrentSide,core.LaneNotes[s.CurrentSide],speed and math.clamp(speed,.8,5)*11,settingsOf(native.NoteInput)
    end
    function engine.Key(lane)
        for _,index in ipairs({lane,lane+4})do
            local binding=core.State.CInputs and core.State.CInputs[index]
            local ok,key=pcall(function()return typeof(binding)=="EnumItem" and binding or Enum.KeyCode[binding]end)
            if ok and key and controls.LaneMap[key]==lane then return key end
        end
    end
    function engine.CanLift(h,lane)
        return core.State.Playing and core.State.CurrentSide==h.Side and controls.LaneMap[h.Input.KeyCode]==lane
    end
else
    native=getfenv(module.PlaySong)
    assert(type(native)=="table" and type(native.KeyPress)=="function" and type(native.KeyLift)=="function" and type(native.NoteInput)=="function","Native input handlers unavailable: unsupported game version")
    local p,n,l=up(native.KeyPress),up(native.NoteInput),up(native.KeyLift)
    assert(type(p[3])=="function" and type(p[5])=="table" and typeof(n[3])=="Instance"
        and type(n[5])=="table" and type(n[6])=="table"
        and type(l[3])=="table" and type(l[4])=="table" and type(l[5])=="table","Unsupported note engine layout")
    engine={Kind="legacy",Down=l[3],Holding=l[4],NoteKeys=l[5],LateWindow=.11,HoldEnd=.5}
    function engine.Read()
        local press,noteUp=up(native.KeyPress),up(native.NoteInput)
        local speed=tonumber(noteUp[4])
        return press[1],press[8],noteUp[5][press[8]],speed and speed*5.5,settingsOf(native.NoteInput)
    end
    function engine.Key(lane)
        local keys=up(up(native.KeyPress)[3])[1]
        local binding=keys and keys[lane]
        return binding and Enum.KeyCode[binding]
    end
    function engine.CanLift(h)
        local lift=up(native.KeyLift)
        return lift[1] and lift[6]==h.Side
    end
end
assert(settingsOf(native.NoteInput),"Native note settings unavailable")
local state={HubOnly=true,Enabled=false,Destroyed=false,Config=config,Held={},Seen=setmetatable({},{__mode="k"}),Decisions=setmetatable({},{__mode="k"}),Hits=0,Holds=0,Skipped=0,Errors=0,Status="Off"}
local random=Random.new()
function state:SetMode(mode)
    if mode~="Custom" and not presets[mode] then return false,"Unknown play mode" end
    config.Mode=mode
    if presets[mode] then
        config.Accuracy=presets[mode].Accuracy
        config.MissChance=presets[mode].MissChance
    end
    return true
end
function state:SetOption(key,value)
    if key=="Mode" then return self:SetMode(value) end
    if key~="Accuracy" and key~="MissChance" then return false,"Unknown autoplay option" end
    local number=percent(value,nil)
    if not number then return false,"Expected a finite percentage" end
    config[key]=number
    config.Mode="Custom"
    return true
end
function state:Plan(note)
    local plan=self.Decisions[note]
    if plan then return plan end
    local miss=config.MissChance>=100 or (config.MissChance>0 and random:NextNumber()<config.MissChance/100)
    local range=(1-config.Accuracy/100)*engine.LateWindow*.8
    plan={Miss=miss,Target=not miss and range>0 and (random:NextNumber()*2-1)*range or 0}
    self.Decisions[note]=plan
    if miss then self.Skipped+=1 end
    return plan
end
local activity,lastActivity
local function findActivity()
    assert(type(getgc)=="function","Anti AFK needs getgc support")
    local afk=LP.PlayerScripts:FindFirstChild("AfkSys")
    local remote=game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
    remote=remote and remote:FindFirstChild("AFKEvent")
    assert(afk and remote,"Native AFK interface unavailable")
    local found
    for _,fn in ipairs(getgc())do
        if type(fn)=="function"then
            local ok,e=pcall(getfenv,fn)
            if ok and e.script==afk and debug.info(fn,"n")=="updateActivity"then
                local values=up(fn);local hasRemote,hasClock,hasFlag=false,false,false
                for _,v in pairs(values)do
                    if v==remote then hasRemote=true elseif type(v)=="number"then hasClock=true elseif type(v)=="boolean"then hasFlag=true end
                end
                if hasRemote and hasClock and hasFlag then assert(not found or found==fn,"Ambiguous AFK handler");found=fn end
            end
        end
    end
    assert(found,"Native AFK activity handler unavailable")
    return found
end
local function call(fn,...)
    local getid=getthreadidentity or getidentity
    local setid=setthreadidentity or setidentity
    local id=getid and getid()
    if setid and id then setid(2) end
    local ok,err=pcall(fn,...)
    if setid and id then setid(id) end
    if not ok then error(err,0) end
end
function state:ReleaseLane(lane)
    local h=self.Held[lane]
    if h then
        self.Held[lane]=nil
        if engine.CanLift(h,lane) then
            local ok,err=pcall(call,native.KeyLift,h.Input,false)
            if ok and not engine.Down[h.Input.KeyCode] and not engine.Holding[lane] then return end
            if not ok then self.LastError=tostring(err) end
        end
        -- KeyLift may ignore ended songs or fail after partially handling input.
        engine.Down[h.Input.KeyCode]=nil
        engine.Holding[lane]=false
        if engine.AnimHolding then engine.AnimHolding[lane]=false end
        local skin=engine.NoteKeys[h.Side] and engine.NoteKeys[h.Side][lane]
        if skin then call(skin.Release,skin) end
    end
end
function state:Release()
    for lane=1,4 do local ok,err=pcall(self.ReleaseLane,self,lane);if not ok then self.LastError=tostring(err) end end
end
function state:SetEnabled(value)
    if value==true and not self.Destroyed then activity=findActivity();activity();lastActivity=os.clock()end
    self:Release();self.Enabled=value==true and not self.Destroyed
    self.Status=self.Enabled and "Waiting for song" or "Off"
end
function state:GetSnapshot()
    return {Enabled=self.Enabled,Status=self.Status,Hits=self.Hits,Holds=self.Holds,Skipped=self.Skipped,Errors=self.Errors,LastError=self.LastError,Engine=engine.Kind,
        Mode=config.Mode,Accuracy=config.Accuracy,MissChance=config.MissChance}
end
function state:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true
    if self.Connection then self.Connection:Disconnect() end
    if env.__BFNF_AUTOPLAY==self then env.__BFNF_AUTOPLAY=nil end
end
function state:Step(dt)
    if activity and os.clock()-(lastActivity or 0)>=20 then activity();lastActivity=os.clock()end
    local active,side,lanes,speed,settings=engine.Read()
    if not active or not main.MatchFrame.Visible or not LP:FindFirstChild("CurrentMatch") then
        self:Release();self.Status="Waiting for song";return
    end
    local direction=settings and settings.Direction
    if not lanes or not speed or speed<=0 or (direction~=1 and direction~=-1) then self:Release();self.Status="Waiting for lanes";return end
    local now=os.clock()
    self.Status="Playing · native lanes"
    for lane=1,4 do
        local data=lanes[lane]
        local h=self.Held[lane]
        if h then
            local hold=data and data.holding
            if h.Side~=side or not hold or not hold.Parent then
                if h.Side~=side or now>=h.ReleaseAt then self:ReleaseLane(lane) end
            elseif math.abs(hold.Size.Y.Scale)+hold.Position.Y.Scale*direction<=engine.HoldEnd then
                self:ReleaseLane(lane)
            end
        end
        if data then
            local idx=data.index
            local note=data.notes[idx]
            while note and not note.Parent do idx+=1;note=data.notes[idx]end
            -- Mirror the native closest-note choice without modifying its index.
            local nextNote=data.notes[idx+1]
            if nextNote and nextNote.Parent and (not note or not note.Parent or math.abs(nextNote.Position.Y.Scale)<math.abs(note.Position.Y.Scale)) then note=nextNote end
            if note and note.Parent and not self.Seen[note] then
                local timeLeft=note.Position.Y.Scale*direction/speed
                -- Decide once near the native window. Keep plans across OFF/ON and option changes;
                -- weak note keys naturally retire old charts without rerolling a live skipped note.
                local plan=timeLeft<=engine.LateWindow and timeLeft>=-engine.LateWindow and self:Plan(note)
                -- Accuracy controls timing precision, not a fabricated final score. A missed
                -- head receives no input; the game's own miss/hold tracking handles its result.
                local threshold=plan and math.min(plan.Target+math.min(dt*0.5,0.012),engine.LateWindow)
                if plan and not plan.Miss and timeLeft<=threshold and timeLeft>=-engine.LateWindow then
                    if self.Held[lane] and not data.holding then self:ReleaseLane(lane) end
                    if not self.Held[lane] then
                        local key=engine.Key(lane)
                        assert(key,"Lane keybinding unavailable")
                        if not engine.Down[key] and not engine.Holding[lane] then
                            local input={UserInputType=Enum.UserInputType.Keyboard,KeyCode=key}
                            -- Track ownership before native input can partially succeed and throw.
                            self.Held[lane]={Input=input,Side=side,ReleaseAt=now+0.025}
                            call(native.KeyPress,input,false)
                            if engine.Down[key] then
                                self.Seen[note]=true
                                if not note.Parent then self.Hits+=1;if data.holding then self.Holds+=1 end end
                            else
                                self.Held[lane]=nil
                            end
                        end
                    end
                end
            end
        end
    end
end
state.Connection=game:GetService("RunService").RenderStepped:Connect(function(dt)
    if not state.Enabled or state.Destroyed then return end
    local ok,err=pcall(state.Step,state,dt)
    if not ok then
        state.Errors+=1;state.LastError=tostring(err);state:Release()
        state.Enabled=false;state.Status="Stopped: "..tostring(err):sub(1,100)
        warn("[BFNF Autoplay] "..tostring(err))
    end
end)
env.__BFNF_AUTOPLAY=state
return state
