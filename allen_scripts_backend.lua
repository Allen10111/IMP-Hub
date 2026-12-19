-- Allen Scripts Hub general hub. All features start OFF.
local SOURCES={
ErrorNotifications=[====[
-- Report detected feature failures once per attempt, with bounded notification frequency.
return function(hub,ui)
 local seen,observed={},{}
 local function attempt(feature)return(hub.FeatureAttempts or{})[feature.Id]or 0 end
 local function notify(feature,code,message)
  if hub.Destroyed then return end
  local id=feature.Id or feature.Name or"hub"
  local n=attempt(feature)
  local old=seen[id]
  local text=tostring(message)
  if old and old.Attempt==n then
   if old.Code==code and(old.Message==text or code=="ASH-START-001")then return end
   if os.clock()-old.At<10 and not(code=="ASH-START-001"and old.Code=="ASH-START-003")then return end
  end
  seen[id]={Attempt=n,Code=code,Message=text,At=os.clock()}
  pcall(function()ui:Notify({Title=(feature.Name or"Allen Scripts Hub").." · "..code,
   Text=text:gsub("%s+"," "):sub(1,220),Type="error",Sound=false})end)
 end
 hub.OnFeatureError=notify
 local reporter={}
 function reporter:Observe(feature,q,current)
  if hub.Destroyed or hub.Busy[feature.Id]then return end
  local n=attempt(feature)
  local recorded=(hub.FeatureErrors or{})[feature.Id]
  if not q.Enabled and recorded and recorded.Attempt==n and recorded.Code:match("^ASH%-START")then return end
  local message=q.SnapshotError or q.Error or q.LastError
  if not message and type(current)=="table"then message=current.LastError or current.Error end
  if message==""or message=="None"or message==false then message=nil end
  if not message then
   local status=tostring(q.Status or"")
   local lower=status:lower()
   if lower:match("^stopped")or lower:match("^error")or lower:match("^failed")then message=status end
  end
  if not message then observed[feature.Id]=nil;return end
  local code=q.SnapshotError and"ASH-STATE-001"or"ASH-RUN-001"
  local signature=tostring(n).."|"..code.."|"..tostring(message)
  if observed[feature.Id]==signature then return end
  observed[feature.Id]=signature
  hub:ReportFeatureError(feature,code,message)
 end
 return reporter
end
]====],
StarESP=[====[
local KIND="Star"
-- Native Ink Game collectible ESP; bounded Effects-only tracking and persistent visuals.
assert(game.GameId==7008097940,"Open Ink Game")
local E=getgenv()
local star=KIND=="Star"
local key=star and "__ALLEN_STAR_ESP"or"__ALLEN_ORNAMENT_ESP"
if E[key]then E[key]:Destroy()end
local P=game:GetService("Players").LocalPlayer
local Run=game:GetService("RunService")
local S={Version=4,HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Count=0,Errors=0,Recoveries=0}
local records,order,connections,scopeConnections={},{},{},{}
local scope,host
local seed={}local seedIndex=1 local cursor=1 local elapsed=.25 local updating=false
local color=star and Color3.fromRGB(255,225,80)or Color3.fromRGB(255,150,190)
local function disconnect(list)for _,c in ipairs(list)do c:Disconnect()end table.clear(list)end
local function visuals(r)
 if r.Gui then r.Gui:Destroy()end
 if r.Box then r.Box:Destroy()end
 r.Gui,r.Box,r.Text=nil,nil,nil
 if r.Active then S.Count=math.max(0,S.Count-1);r.Active=false end
end
local function remove(model)
 local r=records[model]if not r then return end
 visuals(r);r.Model=nil;records[model]=nil
end
local function clearScope()
 disconnect(scopeConnections)
 for model in pairs(records)do remove(model)end
 table.clear(order);table.clear(seed);seedIndex=1;cursor=1;scope=nil;S.Count=0;updating=false
end
local function eligible(model)
 if not(model:IsA("Model")or model:IsA("BasePart"))then return false end
 if not model.Name:match("^Dropped")or model.Name:sub(-7)=="_Client"then return false end
 local kind=model:GetAttribute("Name")
 -- The native event uses the exact ornament identity "Star".
 -- "Star_Smaller" is a regular star-shaped ornament, regardless of progress.
 local isStar=kind=="Star"or(kind==nil and model.Name=="DroppedStar")
 return star==isStar
end
local function track(model)
 if not S.Enabled or records[model]or model.Parent~=scope then return end
 if not(model:IsA("Model")or model:IsA("BasePart"))or not model.Name:match("^Dropped")or model.Name:sub(-7)=="_Client"then return end
 if #order>=256 then
  local compact={}for _,r in ipairs(order)do if r.Model then compact[#compact+1]=r end end
  order=compact
  if #order>=256 then S.LimitReached=true;return end
 end
 local r={Model=model};records[model]=r;order[#order+1]=r
end
local function bindScope()
 local found=workspace:FindFirstChild("Effects")
 if found==scope then return end
 clearScope();scope=found
 if not found then return end
 scopeConnections[#scopeConnections+1]=found.ChildAdded:Connect(track)
 scopeConnections[#scopeConnections+1]=found.ChildRemoved:Connect(remove)
 seed=found:GetChildren();seedIndex=1;elapsed=.25
end
local function ensureHost()
 local gui=P:FindFirstChildOfClass("PlayerGui")
 if not gui then return false end
 if host and host.Parent==gui then return true end
 if host then host:Destroy();S.Recoveries+=1 end
 for _,r in pairs(records)do visuals(r)end
 host=Instance.new("ScreenGui");host.Name=star and"AllenStarESP"or"AllenOrnamentESP"
 host.ResetOnSpawn=false;host.IgnoreGuiInset=true;host.Parent=gui
 elapsed=.25;return true
end
local function update(r,own)
 local model=r.Model
 if not model then return end
 if model.Parent~=scope then remove(model);return end
 if not eligible(model)then visuals(r);return end
 local prompt=r.Prompt
 if not prompt or not prompt:IsDescendantOf(model)then
  prompt=model:FindFirstChildWhichIsA("ProximityPrompt",true);r.Prompt=prompt
 end
 local part=prompt and prompt.Parent
 if part and part:IsA("Attachment")then part=part.Parent end
 local active=prompt and prompt.Enabled and prompt.ObjectText=="Pickup Ornament"
  and part and part:IsA("BasePart")
 active=active==true
 if r.Gui and(not r.Gui.Parent or not r.Box.Parent or not r.Text.Parent)then visuals(r);S.Recoveries+=1 end
 if active and not r.Gui then
  local gui=Instance.new("BillboardGui");gui.Name=KIND.."Marker";gui.ResetOnSpawn=false
  gui.AlwaysOnTop=true;gui.Size=UDim2.fromOffset(180,28);gui.StudsOffset=Vector3.new(0,2,0)
  gui.MaxDistance=10000;gui.Parent=host
  local text=Instance.new("TextLabel");text.Size=UDim2.fromScale(1,1)
  text.BackgroundTransparency=1;text.TextColor3=color;text.TextStrokeTransparency=.15
  text.Font=Enum.Font.GothamBold;text.TextSize=14;text.Parent=gui
  local box=Instance.new("SelectionBox");box.Name=KIND.."Outline"
  box.Color3=color;box.SurfaceTransparency=1;box.LineThickness=.035;box.Parent=host
  r.Gui,r.Text,r.Box=gui,text,box
 end
 if r.Active~=active then S.Count=math.max(0,S.Count+(active and 1 or(r.Active and -1 or 0)));r.Active=active end
 if r.Gui then
  r.Gui.Enabled=active;r.Box.Visible=active
  if active then
   if r.Gui.Adornee~=part then r.Gui.Adornee=part;r.Box.Adornee=part end
   local distance=own and math.floor((own.Position-part.Position).Magnitude)
   local label=distance and(KIND.." · "..distance.." studs")or KIND
   if r.Text.Text~=label then r.Text.Text=label end
  else r.Gui.Adornee=nil;r.Box.Adornee=nil end
 end
end
local function tick(dt)
 bindScope()
 if not ensureHost()then S.Status="Waiting for PlayerGui";return end
 local deadline=os.clock()+.00075 local work=0
 while seedIndex<=#seed and work<32 and(work==0 or os.clock()<deadline)do
  local model=seed[seedIndex];seed[seedIndex]=false;seedIndex+=1;work+=1
  if model then track(model)end
 end
 if seedIndex>#seed then table.clear(seed);seedIndex=1 end
 elapsed+=dt
 if not updating and elapsed>=.25 then elapsed=0;cursor=1;updating=true end
 if updating then
  local own=P.Character and P.Character:FindFirstChild("HumanoidRootPart")
  while cursor<=#order and work<32 and(work==0 or os.clock()<deadline)do
   local r=order[cursor];cursor+=1;work+=1;update(r,own)
  end
  if cursor>#order then updating=false end
 end
 S.Status=S.Count.." collectible "..(star and"stars"or"ornaments").." marked"..(S.LimitReached and" · tracking limit reached"or"")
end
function S:SetEnabled(value)
 value=value==true and not self.Destroyed
 if value==self.Enabled then return end
 self.Enabled=false;disconnect(connections);clearScope()
 if host then host:Destroy();host=nil end
 self.Enabled=value
 if not value then self.Status="Off";return end
 elapsed=.25;self.LimitReached=false
 connections[#connections+1]=P.CharacterAdded:Connect(function()elapsed=.25 end)
 connections[#connections+1]=Run.Heartbeat:Connect(function(dt)
  if not self.Enabled or self.Destroyed then return end
  local ok,err=xpcall(tick,debug.traceback,dt)
  if not ok then self.Errors+=1;self.LastError=tostring(err);self:SetEnabled(false);self.Status="Stopped · "..tostring(err):sub(1,100)end
 end)
 self.Status="Finding collectible "..(star and"stars"or"ornaments")
end
function S:GetSnapshot()return{Version=self.Version,Enabled=self.Enabled,Status=self.Status,Count=self.Count,Errors=self.Errors,LastError=self.LastError,Recoveries=self.Recoveries}end
function S:Destroy()
 if self.Destroyed then return end
 self:SetEnabled(false);self.Destroyed=true
 if E[key]==self then E[key]=nil end
end
E[key]=S
return S
]====],
InkAntiLag=[====[
-- Ink Game reversible visual optimization with bounded apply/restore work.
assert(game.GameId==7008097940,"Open Ink Game")
local E=getgenv()local key="__ALLEN_INK_ANTI_LAG"
if E[key]then E[key]:Destroy()end
local Run=game:GetService("RunService")
local Lighting=game:GetService("Lighting")
local S={Version=2,HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Count=0,Restoring=false}
local leases=setmetatable({},{__mode="k"})
local work,addedWorld,addedLight
local stack={}local pending={}local queued=setmetatable({},{__mode="k"})
local head,tail=1,0 local rescan=false local started=false
local previous=E.__ALLEN_INK_ANTI_LAG_RESTORING
local function disconnectAdded()
 if addedWorld then addedWorld:Disconnect();addedWorld=nil end
 if addedLight then addedLight:Disconnect();addedLight=nil end
 table.clear(stack);table.clear(pending);table.clear(queued)
 head,tail=1,0;rescan=false;started=false
end
local function stopWork()
 if work then work:Disconnect();work=nil end
end
local function set(obj,property,value)
 local ok,before=pcall(function()return obj[property]end)
 if not ok or before==value then return end
 local record=leases[obj]
 if not record then record={}leases[obj]=record end
 if record[property]then return end
 if pcall(function()obj[property]=value end)then
  record[property]={Before=before,Applied=value};S.Count+=1
 end
end
local function apply(obj)
 if obj:IsA("BasePart")then set(obj,"CastShadow",false)
 elseif obj:IsA("ParticleEmitter")or obj:IsA("Trail")or obj:IsA("Beam")or obj:IsA("Light")or obj:IsA("PostEffect")then
  set(obj,"Enabled",false)
 end
end
local function enqueue(obj)
 if not S.Enabled or queued[obj]then return end
 -- Descendant storms cannot grow an unlimited queue.
 if tail-head+1>=4096 then rescan=true;return end
 queued[obj]=true;tail+=1;pending[tail]=obj
end
local function begin()
 started=true
 stack[1]={Items={workspace,Lighting},Index=1}
 set(Lighting,"GlobalShadows",false)
 addedWorld=workspace.DescendantAdded:Connect(enqueue)
 addedLight=Lighting.DescendantAdded:Connect(enqueue)
end
local function restoreOne()
 local obj,properties=next(leases)
 if not obj then return false end
 leases[obj]=nil
 for property,record in pairs(properties)do
  pcall(function()
   -- Preserve a newer setting written by the game.
   if obj[property]==record.Applied then obj[property]=record.Before end
  end)
  S.Count=math.max(0,S.Count-1)
 end
 return true
end
local function scanOne()
 if head<=tail then
  local obj=pending[head];pending[head]=nil;head+=1
  if head>tail then head,tail=1,0 end
  queued[obj]=nil
  if obj and obj.Parent then pcall(apply,obj)end
  return true
 end
 local frame=stack[#stack]
 if not frame then
  if rescan then rescan=false;stack[1]={Items={workspace,Lighting},Index=1};return true end
  return false
 end
 local obj=frame.Items[frame.Index]
 if not obj then table.remove(stack);return true end
 frame.Items[frame.Index]=false;frame.Index+=1
 if obj==workspace or obj==Lighting or obj.Parent then
  pcall(apply,obj)
  local ok,children=pcall(function()return obj:GetChildren()end)
  if ok and #children>0 then stack[#stack+1]={Items=children,Index=1}end
 end
 return true
end
local function tick()
 if previous then
  if previous.Restoring then return end
  previous=nil
 end
 local deadline=os.clock()+.001
 local n=0
 while n<100 and(n==0 or os.clock()<deadline)do
  n+=1
  if S.Restoring then
   if not restoreOne()then
    S.Restoring=false;S.Count=0
    if E.__ALLEN_INK_ANTI_LAG_RESTORING==S then E.__ALLEN_INK_ANTI_LAG_RESTORING=nil end
    if not S.Enabled or S.Destroyed then S.Status="Off · visuals restored";stopWork();return end
   end
  elseif S.Enabled and not S.Destroyed then
   if not started then begin()end
   if not scanOne()then break end
  else stopWork();return end
 end
 S.Status=S.Restoring and("Restoring · "..S.Count.." settings remaining")
  or((#stack>0 or head<=tail)and "Optimizing · "or "Active · ")..S.Count.." visual settings reduced"
end
local function ensureWork()
 if not work then work=Run.Heartbeat:Connect(tick)end
end
function S:SetEnabled(value)
 value=value==true and not self.Destroyed
 if value==self.Enabled then return end
 self.Enabled=value
 if not value then
  disconnectAdded();self.Restoring=true
  E.__ALLEN_INK_ANTI_LAG_RESTORING=self
  self.Status="Restoring visuals"
 else self.Status=self.Restoring and "Waiting for restoration"or "Optimizing visuals"end
 ensureWork()
end
function S:GetSnapshot()return{Enabled=self.Enabled,Status=self.Status,Count=self.Count,Restoring=self.Restoring}end
function S:Destroy()
 if self.Destroyed then return end
 self:SetEnabled(false);self.Destroyed=true
 if E[key]==self then E[key]=nil end
end
E[key]=S
return S
]====],
AllenInterface=[======[
--[[
    MoroElite UI Library  v2.0
    Executor UI library for Roblox (Luau).
    local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/Morozhka144/GUI2222/main/MoroElite.lua"))()
]]

local cloneref = cloneref or function(x) return x end
local function S(n) return cloneref(game:GetService(n)) end

local Players = S("Players")
local UIS = S("UserInputService")
local RunService = S("RunService")
local TweenService = S("TweenService")
local HttpService = S("HttpService")
local TeleportService = S("TeleportService")
local GuiService = S("GuiService")
local Lighting = S("Lighting")
local Stats = S("Stats")
local LocalPlayer = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
if genv.AllenScriptsMoroElite and genv.AllenScriptsMoroElite.Unload then
    pcall(function() genv.AllenScriptsMoroElite:Unload() end)
end

----------------------------------------------------------------------
-- Library state
----------------------------------------------------------------------
local Library = {
    Version = "2.2.0-themes",
    Folder = "AllenScriptsUI",
    SoundNames = { "Soft", "Payment", "Tuntun", "Voiced", "Litvin", "Vibe", "Warn", "Error" },
    SoundFiles = {
        Soft = "soft.mp3", Payment = "payment.mp3", Tuntun = "tuntun.mp3", Voiced = "voiced.mp3", Litvin = "Litvin.mp3",
        Vibe = "vibe.mp3", Warn = "Warn.mp3", Error = "Error.mp3",
    },
    -- character art: PNGs in the repo's Art/ folder, kept in sync with MoroLumina/Art (like the sounds). This list
    -- sets the order and names; other pictures in Art/ are added after it. These are trimmed to the figure and
    -- 1000 px tall, so they show at about the same scale; Ratio = width / height (read from the PNG when missing).
    Art = {
        { Name = "Alya", Image = "alya.png", Ratio = 0.565 },
        { Name = "Alya (Hoodie)", Image = "alya_hoodie.png", Ratio = 0.495 },
        { Name = "Alya (Cat)", Image = "alya_cat.png", Ratio = 0.563 },
        { Name = "Reze", Image = "reze.png", Ratio = 0.486 },
        { Name = "Reze (Peace)", Image = "reze_peace.png", Ratio = 0.38 },
        { Name = "Reze (Gym)", Image = "reze_gym.png", Ratio = 0.405 },
        { Name = "Makima", Image = "makima.png", Ratio = 0.493 },
        { Name = "Marin", Image = "marin.png", Ratio = 0.486 },
        { Name = "Marin2", Image = "marin2.png", Ratio = 0.486 },
        { Name = "Yuki", Image = "yuki.png", Ratio = 0.586 },
        { Name = "Hinata", Image = "hinata.png", Ratio = 0.561 },
        { Name = "Kaguya", Image = "kaguya.png", Ratio = 0.53 },
        { Name = "Sakura", Image = "sakura.png", Ratio = 0.651 },
        { Name = "Frieren", Image = "frieren.png", Ratio = 0.407 },
        { Name = "Neko", Image = "neko.png", Ratio = 0.5 },
        { Name = "Kitty", Image = "kitty.png", Ratio = 0.484 },
        { Name = "Miku", Image = "miku.png", Ratio = 0.639 },
        { Name = "Cat Cap", Image = "cat_cap.png", Ratio = 0.467 },
        { Name = "Shh", Image = "shh.png", Ratio = 0.483 },
        { Name = "Mitsuri & Shinobu", Image = "maids.png", Ratio = 0.691 },
    },
    -- art over the window (a character lying on its top edge): PNGs in the repo's MenuArt/ folder, synced like Art/
    MenuArt = {
        { Name = "Alya", Image = "alya.png", Ratio = 3.827 },
        { Name = "Makima", Image = "makima.png", Ratio = 1.856, Scale = 0.6, Sink = -0.15 },
        { Name = "Mai", Image = "mai.png", Ratio = 4.347, Sink = 0.21 }, -- hair and skirt hang below the line she lies on
        { Name = "Pinky", Image = "pinky.png", Ratio = 2.813 },
    },
    LucideUrls = {
        "https://raw.githubusercontent.com/Morozhka144/GUI2222/refs/heads/main/lucide-roblox.luau",
        "https://github.com/latte-soft/lucide-roblox/releases/latest/download/lucide-roblox.luau",
    },
}

local DEFAULT_FONT = "rbxasset://fonts/families/BuilderSans.json"
local FONT = DEFAULT_FONT -- the menu font family; Library:SetFont changes it
local IMG_GLOW = "rbxassetid://8992230677"

local rgb = Color3.fromRGB
local Theme = {
    Bg = rgb(0, 0, 0),
    Side = rgb(7, 7, 7),
    Card = rgb(13, 13, 13),
    Field = rgb(21, 21, 21),
    FieldHover = rgb(30, 30, 30),
    Popup = rgb(15, 15, 15),
    Off = rgb(42, 42, 42),
    Text = rgb(240, 240, 240),
    Sub = rgb(152, 152, 152),
    Dim = rgb(98, 98, 98),
    Accent = rgb(240, 240, 240),
    Good = rgb(60, 220, 130),
    Warn = rgb(255, 186, 60),
    Bad = rgb(255, 77, 95),
    Info = rgb(70, 160, 255),
}
Library.Theme = Theme

-- Classic and Helluva Boss include their original accent; other palettes retain custom accents.
local THEME_KEYS = { "Bg", "Side", "Card", "Field", "FieldHover", "Popup", "Off", "Text", "Sub", "Dim" }
local function pal(t)
    local out = { Name = t[1] }
    for i, k in ipairs(THEME_KEYS) do out[k] = rgb(t[i + 1][1], t[i + 1][2], t[i + 1][3]) end
    return out
end
Library.Themes = {
    pal({ "Classic", { 0, 0, 0 }, { 7, 7, 7 }, { 13, 13, 13 }, { 21, 21, 21 }, { 30, 30, 30 }, { 15, 15, 15 }, { 42, 42, 42 }, { 240, 240, 240 }, { 152, 152, 152 }, { 98, 98, 98 } }),
    pal({ "Helluva Boss", { 14, 9, 18 }, { 22, 11, 23 }, { 31, 17, 30 }, { 43, 23, 39 }, { 58, 30, 48 }, { 35, 18, 33 }, { 74, 44, 61 }, { 255, 242, 230 }, { 199, 164, 181 }, { 151, 116, 139 } }),
    pal({ "Midnight", { 10, 10, 14 }, { 14, 14, 19 }, { 19, 19, 26 }, { 26, 26, 35 }, { 34, 34, 46 }, { 21, 21, 29 }, { 46, 46, 60 }, { 242, 242, 250 }, { 156, 156, 178 }, { 100, 100, 122 } }),
    pal({ "Abyss", { 4, 4, 6 }, { 8, 8, 10 }, { 13, 13, 16 }, { 20, 20, 24 }, { 28, 28, 34 }, { 15, 15, 18 }, { 40, 40, 48 }, { 240, 240, 245 }, { 150, 150, 160 }, { 95, 95, 105 } }),
    pal({ "Graphite", { 18, 18, 18 }, { 23, 23, 23 }, { 29, 29, 29 }, { 38, 38, 38 }, { 48, 48, 48 }, { 32, 32, 32 }, { 60, 60, 60 }, { 238, 238, 238 }, { 160, 160, 160 }, { 108, 108, 108 } }),
    pal({ "Ocean", { 8, 13, 24 }, { 11, 18, 32 }, { 15, 24, 42 }, { 21, 33, 56 }, { 28, 43, 72 }, { 17, 27, 47 }, { 38, 55, 86 }, { 232, 240, 255 }, { 140, 160, 195 }, { 88, 106, 140 } }),
    pal({ "Sakura", { 20, 10, 16 }, { 26, 13, 21 }, { 34, 18, 28 }, { 45, 24, 37 }, { 58, 31, 48 }, { 38, 20, 31 }, { 75, 42, 62 }, { 252, 236, 244 }, { 196, 150, 175 }, { 135, 96, 118 } }),
    pal({ "Forest", { 9, 15, 12 }, { 12, 20, 16 }, { 16, 27, 21 }, { 22, 36, 29 }, { 29, 47, 38 }, { 18, 30, 24 }, { 40, 62, 50 }, { 234, 246, 238 }, { 148, 178, 160 }, { 96, 122, 106 } }),
    pal({ "Crimson", { 16, 8, 9 }, { 21, 10, 12 }, { 28, 14, 16 }, { 38, 19, 22 }, { 50, 25, 29 }, { 31, 15, 18 }, { 66, 34, 38 }, { 250, 236, 238 }, { 190, 150, 155 }, { 130, 96, 100 } }),
    pal({ "Mocha", { 17, 13, 11 }, { 22, 17, 14 }, { 30, 23, 19 }, { 40, 31, 26 }, { 52, 40, 34 }, { 33, 26, 21 }, { 70, 55, 46 }, { 245, 236, 228 }, { 186, 165, 150 }, { 128, 110, 98 } }),
    pal({ "Nord", { 36, 41, 51 }, { 41, 46, 57 }, { 46, 52, 64 }, { 59, 66, 82 }, { 67, 76, 94 }, { 48, 54, 67 }, { 76, 86, 106 }, { 236, 239, 244 }, { 180, 188, 204 }, { 128, 138, 158 } }),
    pal({ "Dracula", { 30, 31, 41 }, { 34, 35, 46 }, { 40, 42, 54 }, { 52, 55, 70 }, { 62, 65, 82 }, { 44, 46, 59 }, { 68, 71, 90 }, { 248, 248, 242 }, { 180, 182, 200 }, { 120, 124, 150 } }),
}
Library.ThemeAccents = {
    Classic = { "White", rgb(240, 240, 240) },
    ["Helluva Boss"] = { "Hellfire", rgb(242, 64, 82) },
}
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local IS_MOBILE = UIS.TouchEnabled and not UIS.KeyboardEnabled

Library.Accents = {
    { "Hellfire", rgb(242, 64, 82) }, { "Stolas", rgb(157, 127, 239) }, { "Loona", rgb(170, 208, 233) }, { "I.M.P. Gold", rgb(248, 190, 103) },
    { "Emerald", rgb(46, 204, 113) }, { "Cyan", rgb(0, 210, 230) }, { "Purple", rgb(140, 100, 255) },
    { "Crimson", rgb(225, 35, 70) }, { "Ocean", rgb(40, 120, 255) }, { "Gold", rgb(255, 196, 50) },
    { "Orange", rgb(255, 140, 40) }, { "Pink", rgb(255, 110, 185) }, { "Magenta", rgb(240, 40, 210) },
    { "Lime", rgb(160, 240, 50) }, { "Teal", rgb(20, 190, 170) }, { "Rose", rgb(255, 90, 125) },
    { "Indigo", rgb(95, 90, 240) }, { "Sky", rgb(90, 190, 255) }, { "Ruby", rgb(224, 17, 95) },
    { "Mint", rgb(110, 240, 190) }, { "Lavender", rgb(185, 160, 255) }, { "Coral", rgb(255, 115, 90) },
    { "Snow", rgb(236, 240, 250) }, { "Violet", rgb(150, 60, 240) }, { "Blossom", rgb(236, 146, 168) }, { "White", rgb(240, 240, 240) },
}

local function initState()
    Library.Flags = {}
    Library._PendingConfig = {}
    Library._AutomaticJSON = nil
    Library.AutoSaveError = nil
    Library.AutoSaved, Library.AutoLoaded, Library.AutomaticEnabled = false, false, false
    Library.Window = nil
    Library._Binds = {}
    Library._Conns = {}
    Library._AccentObjs = {}
    Library._AccentGrads = {}
    Library._AccentFns = {}
    Library._FlagTaken = {}
    Library._FastToggles, Library._FastToggleOrder = {}, {}
    Library._FastButtons, Library._FastButtonOrder = {}, {}
    Library._FastChanged = {}
    Library._OnUnload = {}
    Library._History = {}
    Library._Scale = 1
    Library._ThemePrefs = nil
    Library._Listening = nil
    Library._soundCache = {}
    Library._queued = false
    Library._antiAfk, Library._antiLag = nil, nil
    Library._artMissing, Library._artIds = {}, {}
    -- look knobs (Customization tab): animation speed, corner roundness, text size, second gradient color
    Library._AnimSpeed, Library._Round, Library._TextScale, Library._Accent2 = 1, 1, 1, nil
end
initState()

----------------------------------------------------------------------
-- Utilities
----------------------------------------------------------------------
local function connect(sig, fn)
    local c = sig:Connect(fn)
    table.insert(Library._Conns, c)
    return c
end

local function call(f, ...)
    if f then
        local ok, e = pcall(f, ...)
        if not ok then warn("[MoroElite] callback error: " .. tostring(e)) end
    end
end

local EASE = Enum.EasingStyle.Quint
local function tween(o, props, t, style, dir)
    local tw = TweenService:Create(o, TweenInfo.new((t or 0.2) / Library._AnimSpeed, style or EASE, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

-- a delay that matches tween(): scales with the animation speed setting
local function dly(t) return t / Library._AnimSpeed end

local function F(w) return Font.new(FONT, Enum.FontWeight[w or "Medium"]) end

local function new(class, props, kids)
    local o = Instance.new(class)
    if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
    if o:IsA("GuiButton") then o.AutoButtonColor = false end
    if class == "TextLabel" or class == "TextButton" or class == "TextBox" then
        o.FontFace = F("Medium")
        o.TextSize = 14
        o.TextColor3 = Theme.Text
        if class ~= "TextBox" then o.BackgroundTransparency = 1 end
    elseif class == "ImageLabel" or class == "ImageButton" then
        o.BackgroundTransparency = 1
    elseif class == "ScrollingFrame" then
        o.BackgroundTransparency = 1
        o.ScrollBarThickness = 2
        o.ScrollBarImageColor3 = Theme.Accent
        o.ScrollBarImageTransparency = 0.3
        o.CanvasSize = UDim2.new()
        o.ScrollingDirection = Enum.ScrollingDirection.Y
    elseif class == "UIListLayout" then
        o.SortOrder = Enum.SortOrder.LayoutOrder
    end
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then parent = v
        elseif k == "W" then o.FontFace = F(v)
        else o[k] = v end
    end
    -- text objects default to transparent, but a given background color means "show it"
    if (class == "TextButton" or class == "TextLabel") and props and props.BackgroundColor3 and props.BackgroundTransparency == nil then
        o.BackgroundTransparency = 0
    end
    -- text size setting: remember the designed size so it can be rescaled later
    if class == "TextLabel" or class == "TextButton" or class == "TextBox" then
        o:SetAttribute("TS0", o.TextSize)
        if Library._TextScale ~= 1 then o.TextSize = math.floor(o.TextSize * Library._TextScale + 0.5) end
    end
    for _, c in ipairs(kids or {}) do c.Parent = o end
    if parent then o.Parent = parent end
    return o
end

-- R0 keeps the designed radius so the roundness setting can rescale every corner later
local function corner(r)
    if r == "full" then return new("UICorner", { CornerRadius = UDim.new(1, 0) }) end
    local c = new("UICorner", { CornerRadius = UDim.new(0, r * Library._Round) })
    c:SetAttribute("R0", r)
    return c
end
local function stroke(c, tr, th) return new("UIStroke", { Color = c or WHITE, Transparency = tr or 0.92, Thickness = th or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end
local function pad(l, t, r, b) return new("UIPadding", { PaddingLeft = UDim.new(0, l or 0), PaddingTop = UDim.new(0, t or 0), PaddingRight = UDim.new(0, r or 0), PaddingBottom = UDim.new(0, b or 0) }) end
local function vlist(p) return new("UIListLayout", { Padding = UDim.new(0, p or 0) }) end
local function hlist(p, halign)
    return new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, p or 0), VerticalAlignment = Enum.VerticalAlignment.Center, HorizontalAlignment = halign or Enum.HorizontalAlignment.Left })
end

-- second gradient stop: only Gradient Accent sets one, otherwise accent "gradients" are a flat accent
local function accent2()
    return Library._Accent2 or Theme.Accent
end
local function trackAccent(o, prop)
    table.insert(Library._AccentObjs, { o, prop })
    o[prop] = Theme.Accent
    return o
end
local function trackGrad(g)
    table.insert(Library._AccentGrads, g)
    g.Color = ColorSequence.new(Theme.Accent, accent2())
    return g
end
local function onAccent(fn)
    table.insert(Library._AccentFns, fn)
    fn()
end
local function contrast(c)
    return (0.299 * c.R + 0.587 * c.G + 0.114 * c.B) > 0.62 and rgb(16, 16, 22) or WHITE
end

----------------------------------------------------------------------
-- Fonts: every font family built into Roblox. Switching preloads only the chosen family (in the weights the
-- menu uses) and then re-fonts the menu a few hundred objects per frame, so there is no hitch.
----------------------------------------------------------------------
function Library:GetFonts()
    if self._fonts then return self._fonts end
    local list, seen = {}, {}
    for _, item in ipairs(Enum.Font:GetEnumItems()) do
        local ok, f = pcall(Font.fromEnum, item)
        local name = ok and f and f.Family:match("([^/]+)%.json$")
        if name and not seen[f.Family] then
            seen[f.Family] = true
            table.insert(list, { Name = name, Family = f.Family })
        end
    end
    table.sort(list, function(a, b) return a.Name:lower() < b.Name:lower() end)
    self._fonts = list
    return list
end
function Library:FontNames()
    local t = {}
    for _, f in ipairs(self:GetFonts()) do table.insert(t, f.Name) end
    return t
end
local function fontFamily(name)
    for _, f in ipairs(Library:GetFonts()) do if f.Name == name or f.Family == name then return f.Family end end
end
function Library:GetFont() return FONT:match("([^/]+)%.json$") end

function Library:SetFont(name)
    local family = fontFamily(name)
    if not family or family == FONT then return end
    FONT = family -- everything created from now on uses it
    self._fontToken = (self._fontToken or 0) + 1
    local token = self._fontToken
    task.spawn(function()
        -- load the new family first, so the menu never flashes in a fallback font
        local probes = {}
        for _, w in ipairs({ "Regular", "Medium", "SemiBold", "Bold", "Heavy" }) do
            table.insert(probes, new("TextLabel", { Text = "Aa", FontFace = Font.new(family, Enum.FontWeight[w]) }))
        end
        pcall(function() S("ContentProvider"):PreloadAsync(probes) end)
        for _, p in ipairs(probes) do p:Destroy() end
        local win = self.Window
        if token ~= self._fontToken or not win or not win.Gui then return end
        local n = 0
        for _, d in ipairs(win.Gui:GetDescendants()) do
            if token ~= self._fontToken then return end
            if (d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox")) and not d:GetAttribute("OwnFont") then
                local ff = d.FontFace
                d.FontFace = Font.new(family, ff.Weight, ff.Style)
                n += 1
                if n % 300 == 0 then task.wait() end
            end
        end
    end)
end

function Library:SetAccent(c)
    Theme.Accent = c
    local objs = self._AccentObjs
    for i = #objs, 1, -1 do
        local e = objs[i]
        if e[1].Parent == nil then table.remove(objs, i) else e[1][e[2]] = c end
    end
    local seq = ColorSequence.new(c, accent2())
    local gs = self._AccentGrads
    for i = #gs, 1, -1 do
        if gs[i].Parent == nil then table.remove(gs, i) else gs[i].Color = seq end
    end
    for _, f in ipairs(self._AccentFns) do pcall(f) end
end

-- functions callable both as obj.Fn(x) and obj:Fn(x)
local function API(obj, fns)
    for k, f in pairs(fns) do
        obj[k] = function(a, ...)
            if a == obj then return f(...) end
            return f(a, ...)
        end
    end
    return obj
end

local function effScale()
    local w = Library.Window
    if w and w.AnimScale then return Library._Scale * w.AnimScale.Scale end
    return Library._Scale
end

-- pointer position in the same space as GuiObject.AbsolutePosition (mouse and touch alike)
local function ptr(i)
    if i then return Vector2.new(i.Position.X, i.Position.Y) end
    return UIS:GetMouseLocation() - GuiService:GetGuiInset()
end
local function isPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function isMove(i)
    return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch
end
local function inside(g, p)
    local ap, as = g.AbsolutePosition, g.AbsoluteSize
    return p.X >= ap.X and p.X <= ap.X + as.X and p.Y >= ap.Y and p.Y <= ap.Y + as.Y
end

local activeDrag = nil
local function dragRegion(gui, fn, onStart, onEnd)
    local owner = nil -- the touch InputObject, or "mouse"
    connect(gui.InputBegan, function(i)
        if not isPress(i) or i.UserInputState ~= Enum.UserInputState.Begin or activeDrag then return end
        owner = i.UserInputType == Enum.UserInputType.Touch and i or "mouse"
        activeDrag = owner
        if onStart then onStart() end
        fn(ptr(i))
    end)
    connect(UIS.InputChanged, function(i)
        if not owner then return end
        if (owner == "mouse" and i.UserInputType == Enum.UserInputType.MouseMovement) or i == owner then fn(ptr(i)) end
    end)
    connect(UIS.InputEnded, function(i)
        if not owner then return end
        if (owner == "mouse" and i.UserInputType == Enum.UserInputType.MouseButton1) or i == owner then
            owner = nil
            activeDrag = nil
            if onEnd then onEnd() end
        end
    end)
end

-- smooth drag of target by handle
local function dragify(handle, target, canDrag, onStart)
    local dragging, sp, st
    connect(handle.InputBegan, function(i)
        if isPress(i) and (not canDrag or canDrag()) then
            dragging, sp, st = true, ptr(i), target.Position
            if onStart then onStart() end
        end
    end)
    connect(UIS.InputChanged, function(i)
        if dragging and isMove(i) then
            local d = ptr(i) - sp
            tween(target, { Position = UDim2.new(st.X.Scale, st.X.Offset + d.X, st.Y.Scale, st.Y.Offset + d.Y) }, 0.12, Enum.EasingStyle.Quad)
        end
    end)
    connect(UIS.InputEnded, function(i)
        if dragging and isPress(i) then dragging = false end
    end)
end

local function ripple(btn, pos, color)
    local s = effScale()
    local rel = (pos - btn.AbsolutePosition) / s
    local c = new("Frame", {
        Parent = btn, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(rel.X, rel.Y),
        Size = UDim2.fromOffset(0, 0), BackgroundColor3 = color or WHITE, BackgroundTransparency = 0.82, ZIndex = 8,
    }, { corner("full") })
    local d = math.max(btn.AbsoluteSize.X, btn.AbsoluteSize.Y) / s * 2.2
    tween(c, { Size = UDim2.fromOffset(d, d), BackgroundTransparency = 1 }, 0.6, Enum.EasingStyle.Quart)
    task.delay(0.62, function() c:Destroy() end)
end

local function glow(parent, color, spread, transparency, z)
    return new("ImageLabel", {
        Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, spread, 1, spread),
        Image = IMG_GLOW, ImageColor3 = color or Theme.Accent, ImageTransparency = transparency or 1, ZIndex = z or 0,
    })
end
local function shadow(parent, spread, transparency)
    return new("ImageLabel", {
        Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, spread, 1, spread),
        Image = IMG_GLOW, ImageColor3 = BLACK, ImageTransparency = transparency or 0.4, ZIndex = 0,
    })
end

-- Base64
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function b64enc(data)
    return ((data:gsub(".", function(x)
        local r, b = "", x:byte()
        for i = 8, 1, -1 do r = r .. (b % 2 ^ i - b % 2 ^ (i - 1) > 0 and "1" or "0") end
        return r
    end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
        if #x < 6 then return "" end
        local c = 0
        for i = 1, 6 do c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0) end
        return B64:sub(c + 1, c + 1)
    end) .. ({ "", "==", "=" })[#data % 3 + 1])
end
local function b64dec(data)
    data = data:gsub("[^" .. B64 .. "=]", "")
    return (data:gsub(".", function(x)
        if x == "=" then return "" end
        local r, f = "", (B64:find(x, 1, true) - 1)
        for i = 6, 1, -1 do r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0") end
        return r
    end):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
        if #x ~= 8 then return "" end
        local c = 0
        for i = 1, 8 do c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0) end
        return string.char(c)
    end))
end

-- File system
local FS = {}
function FS.isfile(p) local ok, r = pcall(isfile, p) return ok and r == true end
function FS.isfolder(p) local ok, r = pcall(isfolder, p) return ok and r == true end
function FS.read(p) local ok, r = pcall(readfile, p) if ok then return r end return nil end
function FS.write(p, c) return (pcall(writefile, p, c)) end
function FS.del(p) return (pcall(delfile, p)) end
function FS.list(p) local ok, r = pcall(listfiles, p) if ok and type(r) == "table" then return r end return {} end
function FS.mkdirs(path)
    local cur = ""
    for part in path:gmatch("[^/]+") do
        cur = cur == "" and part or (cur .. "/" .. part)
        if not FS.isfolder(cur) then pcall(makefolder, cur) end
    end
end

local function rawGet(url)
    local ok, r = pcall(function() return game:HttpGet(url) end)
    if ok and type(r) == "string" then return r end
    local req = request or http_request or (syn and syn.request)
    if req then
        local ok2, res = pcall(req, { Url = url, Method = "GET" })
        if ok2 and res and (res.StatusCode == 200 or res.Success) then return res.Body end
    end
    return nil
end

-- one request at a time: a burst of parallel downloads right at startup crashes mobile executors
local httpBusy = false
local function httpGet(url)
    local t0 = os.clock()
    while httpBusy and os.clock() - t0 < 30 do task.wait(0.05) end
    httpBusy = true
    local body = rawGet(url)
    httpBusy = false
    return body
end

----------------------------------------------------------------------
-- Lucide icons
----------------------------------------------------------------------
local Icons = { Lib = nil, Tried = false }
local ICON_ALIAS = { home = "house", ["alert-triangle"] = "triangle-alert", ["check-circle"] = "circle-check", ["x-circle"] = "circle-x" }

function Icons.Load()
    if Icons.Tried then return end
    Icons.Tried=true
    local f=loadstring([=====[
--!nolint
--!nocheck
--!optimize 2
--!native

--[[
    lucide-roblox - Library to Use the Lucide Icon Set (https://lucide.dev) in Roblox
    MIT License | Copyright (c) 2023 Latte Softworks <https://latte.to>

    Package Version: 0.1.3
    Lucide Version: 0.363.0
]]

local a local b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r,s,t,u={function()local b,c,d=a(1)local e return(function(...)export type
Asset={IconName:string,Id:number,Url:string,ImageRectSize:Vector2,ImageRectOffset:Vector2}local f,g,h=d(c.Icons),d(c.
VersionInfo),typeof or type local function i(j:string,k:{any},l:{[number]:{string}})for m,n in l do local o,p,q=n[1],n[2
],k[m]local r=h(q)if r~=p then error(j..': Argument '..m..' ('..o..'): expected type `'..p..'`, got `'..r..'`',3)end end
end local function j(k:string):string return string.match(string.lower(k),'^%s*(.*)%s*$')::string end local function k(l
:Instance,m:{[string]:any}):Instance if m then for n,o in m do if n~='Parent'then l[n]=o end end if m.Parent then l.
Parent=m.Parent end end return l end local l={PackageVersion=g.PackageVersion,LucideVersion=g.LucideVersion}do local m:{
string},n,o={},next(f)o=o or{}for p in o do table.insert(m,p)end table.sort(m)table.freeze(m)l.IconNames=m end function
l.GetAsset(m:string,n:number?):Asset local o=if n==nil then 256 else n i('Lucide.GetAsset',{m,o},{[1]={'iconName',
'string'},[2]={'iconSize','number'}})local p=j(m)if o<0 then o=-o end local q=if o<=48 then'48px'else'256px'local r=f[q]
if not r then error[[Lucide.GetAsset: Internal error: Failed to find icon index for specified size]]end local s=r[p]if
not s then error('Lucide.GetAsset: Failed to find icon by the name of "'..p..'" (@'..q..'), perhaps a spelling mistake?'
,2)end local t,u,v=s[1],s[2],s[3]if type(t)~='number'or type(u)~='table'or type(v)~='table'then error
[[Lucide.GetAsset: Internal error: Invalid auto-generated asset entry]]end local w,x,y='rbxassetid://'..t,Vector2 .new(u
[1],u[2]),Vector2 .new(v[1],v[2])local z:Asset={IconName=p,Id=t,Url=w,ImageRectSize=x,ImageRectOffset=y}return z end
function l.GetAllAssets(m:number?):{Asset}local n=if m==nil then 256 else m i('Lucide.GetAllAssets',{n},{[1]={
'inputSize','number'}})local o={}for p,q in l.IconNames do local r=l.GetAsset(q,n)if r then table.insert(o,r)end end
return o end function l.ImageLabel(m:string,n:number?,o:{[string]:any}?):ImageLabel local p,q=if n==nil then 256 else n,
if o==nil then{}else o i('Lucide.ImageLabel',{m,n,o},{[1]={'iconName','string'},[2]={'imageSize','number'},[3]={
'propertyOverrides','table'}})local r=l.GetAsset(m,p)local s=k(Instance.new'ImageLabel',{Name=r.IconName,Size=UDim2 .
fromOffset(p,p),BackgroundColor3=Color3 .new(0,0,0),BackgroundTransparency=1,BorderSizePixel=0,Image=r.Url,ImageRectSize
=r.ImageRectSize,ImageRectOffset=r.ImageRectOffset,ImageColor3=Color3 .new(1,1,1),ScaleType=Enum.ScaleType.Fit})k(s,q)
return s end table.freeze(l)return l end)()end,function()local b,c,d=a(2)local e return(function(...)return{['48px']={
rewind={16898613699,{48,48},{563,967}},fuel={16898613353,{48,48},{196,967}},['square-arrow-out-up-right']={16898613777,{
48,48},{967,514}},['table-cells-split']={16898613777,{48,48},{771,955}},gavel={16898613353,{48,48},{967,808}},['dna-off'
]={16898613044,{48,48},{453,967}},['refresh-ccw-dot']={16898613699,{48,48},{869,404}},bean={16898612629,{48,48},{967,906
}},['arrow-up-right-from-circle']={16898612629,{48,48},{563,967}},['table-columns-split']={16898613777,{48,48},{967,808}
},bolt={16898612819,{48,48},{306,820}},['square-asterisk']={16898613777,{48,48},{710,771}},feather={16898613353,{48,48},
{771,98}},['align-horizontal-distribute-center']={16898612629,{48,48},{771,355}},['align-center']={16898612629,{48,48},{
0,869}},['grip-vertical']={16898613509,{48,48},{0,869}},['person-standing']={16898613699,{48,48},{563,771}},[
'badge-swiss-franc']={16898612629,{48,48},{771,857}},['between-horizontal-end']={16898612819,{48,48},{771,306}},[
'rotate-cw']={16898613699,{48,48},{869,453}},framer={16898613353,{48,48},{661,967}},['bus-front']={16898612819,{48,48},{
869,612}},['shield-ellipsis']={16898613777,{48,48},{771,306}},['file-lock-2']={16898613353,{48,48},{257,918}},[
'between-vertical-end']={16898612819,{48,48},{257,820}},['globe-lock']={16898613509,{48,48},{820,514}},['toggle-left']={
16898613869,{48,48},{869,49}},['concierge-bell']={16898613044,{48,48},{869,147}},video={16898613869,{48,48},{355,967}},[
'arrow-left-square']={16898612629,{48,48},{196,820}},['file-down']={16898613353,{48,48},{98,820}},['picture-in-picture']
={16898613699,{48,48},{257,869}},['messages-square']={16898613613,{48,48},{306,869}},grab={16898613509,{48,48},{514,820}
},['phone-call']={16898613699,{48,48},{514,820}},['chevron-up-circle']={16898612819,{48,48},{820,808}},['server-crash']=
{16898613699,{48,48},{918,955}},['heading-3']={16898613509,{48,48},{869,306}},squircle={16898613777,{48,48},{820,759}},[
'wifi-off']={16898613869,{48,48},{918,759}},['sun-medium']={16898613777,{48,48},{661,967}},ungroup={16898613869,{48,48},
{257,967}},['cloud-download']={16898613044,{48,48},{612,820}},['sigma-square']={16898613777,{48,48},{869,514}},[
'folder-plus']={16898613353,{48,48},{661,918}},['hard-drive-download']={16898613509,{48,48},{918,0}},['scatter-chart']={
16898613699,{48,48},{196,967}},pointer={16898613699,{48,48},{661,771}},ligature={16898613509,{48,48},{612,967}},[
'chevrons-up-down']={16898612819,{48,48},{918,759}},['iteration-cw']={16898613509,{48,48},{869,147}},['rail-symbol']={
16898613699,{48,48},{967,514}},['square-stack']={16898613777,{48,48},{453,869}},parentheses={16898613613,{48,48},{869,
906}},['book-up-2']={16898612819,{48,48},{306,869}},flame={16898613353,{48,48},{967,306}},['chevrons-up']={16898612819,{
48,48},{869,808}},['chevron-right-square']={16898612819,{48,48},{918,710}},['square-mouse-pointer']={16898613777,{48,48}
,{869,661}},superscript={16898613777,{48,48},{918,759}},signal={16898613777,{48,48},{918,0}},['file-warning']={
16898613353,{48,48},{967,514}},hexagon={16898613509,{48,48},{967,0}},['navigation-2-off']={16898613613,{48,48},{918,612}
},unlock={16898613869,{48,48},{771,710}},['arrows-up-from-line']={16898612629,{48,48},{918,404}},['square-gantt-chart']=
{16898613777,{48,48},{453,820}},['square-chevron-left']={16898613777,{48,48},{967,49}},scaling={16898613699,{48,48},{967
,661}},['inspection-panel']={16898613509,{48,48},{563,918}},['arrow-left-from-line']={16898612629,{48,48},{869,147}},
ship={16898613777,{48,48},{771,98}},['ticket-percent']={16898613869,{48,48},{257,869}},['arrow-right-square']={
16898612629,{48,48},{869,404}},['calendar-clock']={16898612819,{48,48},{918,98}},x={16898613869,{48,48},{869,906}},
voicemail={16898613869,{48,48},{869,710}},presentation={16898613699,{48,48},{771,196}},['tree-palm']={16898613869,{48,48
},{820,612}},popsicle={16898613699,{48,48},{563,869}},['captions-off']={16898612819,{48,48},{661,869}},[
'align-vertical-justify-center']={16898612629,{48,48},{49,869}},theater={16898613869,{48,48},{98,771}},tent={16898613869
,{48,48},{49,771}},['repeat-1']={16898613699,{48,48},{918,612}},stethoscope={16898613777,{48,48},{147,967}},[
'screen-share-off']={16898613699,{48,48},{771,906}},['arrow-big-up']={16898612629,{48,48},{918,306}},['volume-x']={
16898613869,{48,48},{710,869}},['mouse-pointer-click']={16898613613,{48,48},{771,710}},['square-m']={16898613777,{48,48}
,{306,967}},['hard-drive']={16898613509,{48,48},{820,98}},['package-minus']={16898613613,{48,48},{771,808}},cloud={
16898613044,{48,48},{918,306}},['mouse-pointer-square-dashed']={16898613613,{48,48},{710,771}},['flip-horizontal']={
16898613353,{48,48},{306,967}},['alert-circle']={16898612629,{48,48},{869,0}},unplug={16898613869,{48,48},{710,771}},[
'badge-cent']={16898612629,{48,48},{612,967}},['check-square-2']={16898612819,{48,48},{820,759}},['monitor-check']={
16898613613,{48,48},{196,771}},trello={16898613869,{48,48},{612,820}},['paintbrush-2']={16898613613,{48,48},{967,404}},[
'bar-chart-horizontal']={16898612629,{48,48},{710,967}},['book-plus']={16898612819,{48,48},{771,404}},torus={16898613869
,{48,48},{147,771}},['panel-right-close']={16898613613,{48,48},{453,967}},['heart-handshake']={16898613509,{48,48},{869,
563}},trees={16898613869,{48,48},{661,771}},ham={16898613509,{48,48},{355,771}},text={16898613869,{48,48},{771,98}},[
'nut-off']={16898613613,{48,48},{98,967}},['bean-off']={16898612629,{48,48},{869,955}},rat={16898613699,{48,48},{869,612
}},['separator-horizontal']={16898613699,{48,48},{918,906}},['square-arrow-up-right']={16898613777,{48,48},{820,661}},[
'signal-zero']={16898613777,{48,48},{514,869}},citrus={16898613044,{48,48},{306,820}},['phone-missed']={16898613699,{48,
48},{771,98}},['user-round-check']={16898613869,{48,48},{869,404}},['battery-medium']={16898612629,{48,48},{869,906}},[
'square-minus']={16898613777,{48,48},{918,612}},hotel={16898613509,{48,48},{98,869}},['folder-output']={16898613353,{48,
48},{771,808}},['ice-cream']={16898613509,{48,48},{869,355}},menu={16898613613,{48,48},{49,820}},['arrow-up-left-square'
]={16898612629,{48,48},{710,820}},lightbulb={16898613509,{48,48},{918,196}},['badge-help']={16898612629,{48,48},{147,967
}},angry={16898612629,{48,48},{257,918}},outdent={16898613613,{48,48},{918,661}},['circle-dot-dashed']={16898613044,{48,
48},{771,514}},speech={16898613777,{48,48},{820,147}},['cake-slice']={16898612819,{48,48},{661,820}},['git-graph']={
16898613509,{48,48},{0,771}},armchair={16898612629,{48,48},{820,147}},['qr-code']={16898613699,{48,48},{967,257}},copy={
16898613044,{48,48},{918,612}},goal={16898613509,{48,48},{563,771}},['trending-down']={16898613869,{48,48},{563,869}},
haze={16898613509,{48,48},{98,820}},nfc={16898613613,{48,48},{612,918}},['receipt-russian-ruble']={16898613699,{48,48},{
514,967}},disc={16898613044,{48,48},{661,967}},['notebook-tabs']={16898613613,{48,48},{967,98}},['panels-left-bottom']={
16898613613,{48,48},{820,906}},videotape={16898613869,{48,48},{967,612}},['sun-moon']={16898613777,{48,48},{967,196}},
calendar={16898612819,{48,48},{355,918}},['minus-circle']={16898613613,{48,48},{869,98}},sunset={16898613777,{48,48},{
967,710}},['navigation-2']={16898613613,{48,48},{869,661}},['message-square-heart']={16898613613,{48,48},{771,147}},[
'rectangle-ellipsis']={16898613699,{48,48},{820,196}},['badge-plus']={16898612629,{48,48},{918,710}},['indian-rupee']={
16898613509,{48,48},{710,771}},['monitor-dot']={16898613613,{48,48},{147,820}},delete={16898613044,{48,48},{661,918}},[
'clipboard-pen-line']={16898613044,{48,48},{918,0}},['folder-search']={16898613353,{48,48},{918,196}},[
'utensils-crossed']={16898613869,{48,48},{918,147}},dices={16898613044,{48,48},{918,710}},reply={16898613699,{48,48},{
612,918}},['flask-round']={16898613353,{48,48},{404,869}},pause={16898613699,{48,48},{0,771}},shrub={16898613777,{48,48}
,{306,820}},flag={16898613353,{48,48},{98,918}},underline={16898613869,{48,48},{820,404}},[
'align-horizontal-distribute-end']={16898612629,{48,48},{355,771}},newspaper={16898613613,{48,48},{661,869}},table={
16898613777,{48,48},{820,955}},['move-vertical']={16898613613,{48,48},{820,453}},['file-pen-line']={16898613353,{48,48},
{612,820}},['badge-russian-ruble']={16898612629,{48,48},{820,808}},radius={16898613699,{48,48},{257,967}},['loader-2']={
16898613509,{48,48},{820,857}},pilcrow={16898613699,{48,48},{612,771}},['scan-face']={16898613699,{48,48},{820,808}},
spade={16898613777,{48,48},{514,918}},['book-user']={16898612819,{48,48},{918,514}},['flip-vertical']={16898613353,{48,
48},{918,612}},['square-arrow-down']={16898613777,{48,48},{453,771}},['circle-plus']={16898613044,{48,48},{869,0}},view=
{16898613869,{48,48},{918,661}},cctv={16898612819,{48,48},{355,967}},['more-horizontal']={16898613613,{48,48},{257,967}}
,['file-key-2']={16898613353,{48,48},{404,771}},['pause-octagon']={16898613699,{48,48},{771,0}},[
'circle-arrow-out-down-left']={16898612819,{48,48},{771,955}},volume={16898613869,{48,48},{661,918}},facebook={
16898613353,{48,48},{563,771}},['octagon-alert']={16898613613,{48,48},{918,404}},['panel-bottom-dashed']={16898613613,{
48,48},{918,710}},['book-a']={16898612819,{48,48},{820,563}},['align-end-vertical']={16898612629,{48,48},{820,306}},[
'user-x-2']={16898613869,{48,48},{771,759}},chrome={16898612819,{48,48},{820,857}},['receipt-japanese-yen']={16898613699
,{48,48},{612,869}},rabbit={16898613699,{48,48},{869,355}},['scissors-square']={16898613699,{48,48},{869,808}},[
'check-square']={16898612819,{48,48},{771,808}},['train-front-tunnel']={16898613869,{48,48},{771,404}},[
'panel-left-dashed']={16898613613,{48,48},{661,967}},fish={16898613353,{48,48},{869,147}},slack={16898613777,{48,48},{0,
918}},sliders={16898613777,{48,48},{404,771}},['message-circle-warning']={16898613613,{48,48},{771,612}},map={
16898613613,{48,48},{306,771}},route={16898613699,{48,48},{404,918}},['arrow-up-left']={16898612629,{48,48},{661,869}},
award={16898612629,{48,48},{918,661}},['message-square-plus']={16898613613,{48,48},{49,869}},['unfold-horizontal']={
16898613869,{48,48},{355,869}},['area-chart']={16898612629,{48,48},{869,98}},['music-4']={16898613613,{48,48},{306,967}}
,['shield-x']={16898613777,{48,48},{514,820}},['plane-landing']={16898613699,{48,48},{771,147}},['disc-3']={16898613044,
{48,48},{771,857}},['columns-4']={16898613044,{48,48},{710,771}},['archive-x']={16898612629,{48,48},{967,0}},[
'square-dashed-kanban']={16898613777,{48,48},{98,918}},['users-2']={16898613869,{48,48},{612,918}},['shield-off']={
16898613777,{48,48},{820,514}},compass={16898613044,{48,48},{514,967}},vegan={16898613869,{48,48},{967,355}},[
'message-circle-plus']={16898613613,{48,48},{257,869}},['stop-circle']={16898613777,{48,48},{453,918}},nut={16898613613,
{48,48},{967,355}},search={16898613699,{48,48},{918,857}},files={16898613353,{48,48},{771,710}},['send-to-back']={
16898613699,{48,48},{820,955}},['alarm-clock']={16898612629,{48,48},{257,820}},['shopping-basket']={16898613777,{48,48},
{0,869}},send={16898613699,{48,48},{967,857}},['chevron-left-square']={16898612819,{48,48},{453,918}},['terminal-square'
]={16898613869,{48,48},{0,820}},wifi={16898613869,{48,48},{869,808}},['skip-back']={16898613777,{48,48},{147,771}},[
'wrap-text']={16898613869,{48,48},{869,857}},['file-scan']={16898613353,{48,48},{820,147}},['message-square-dashed']={
16898613613,{48,48},{918,0}},trophy={16898613869,{48,48},{820,147}},umbrella={16898613869,{48,48},{869,355}},touchpad={
16898613869,{48,48},{49,869}},['clipboard-copy']={16898613044,{48,48},{820,563}},pentagon={16898613699,{48,48},{771,306}
},['arrow-up-from-line']={16898612629,{48,48},{820,710}},['circle-chevron-up']={16898613044,{48,48},{771,0}},worm={
16898613869,{48,48},{918,808}},['lamp-desk']={16898613509,{48,48},{355,918}},['circle-arrow-up']={16898612819,{48,48},{
967,857}},zap={16898613869,{48,48},{918,906}},boxes={16898612819,{48,48},{196,771}},['swiss-franc']={16898613777,{48,48}
,{820,857}},['move-left']={16898613613,{48,48},{98,918}},['chevron-up']={16898612819,{48,48},{710,918}},instagram={
16898613509,{48,48},{514,967}},['pen-tool']={16898613699,{48,48},{820,0}},['pencil-ruler']={16898613699,{48,48},{0,820}}
,['grid-2x2']={16898613509,{48,48},{771,98}},['arrow-big-down-dash']={16898612629,{48,48},{771,196}},['clipboard-edit']=
{16898613044,{48,48},{771,612}},mic={16898613613,{48,48},{820,612}},['file-minus-2']={16898613353,{48,48},{869,563}},
gitlab={16898613509,{48,48},{820,257}},['rotate-3d']={16898613699,{48,48},{147,918}},['spell-check']={16898613777,{48,48
},{196,771}},popcorn={16898613699,{48,48},{612,820}},blocks={16898612819,{48,48},{49,820}},['washing-machine']={
16898613869,{48,48},{918,710}},siren={16898613777,{48,48},{771,147}},['cloud-sun']={16898613044,{48,48},{0,967}},circle=
{16898613044,{48,48},{771,355}},['shield-alert']={16898613777,{48,48},{49,771}},rainbow={16898613699,{48,48},{918,563}},
['separator-vertical']={16898613699,{48,48},{869,955}},ampersands={16898612629,{48,48},{355,820}},['user-search']={
16898613869,{48,48},{918,612}},fence={16898613353,{48,48},{98,771}},['square-user-round']={16898613777,{48,48},{355,967}
},sunrise={16898613777,{48,48},{453,967}},strikethrough={16898613777,{48,48},{869,759}},['calendar-days']={16898612819,{
48,48},{869,147}},['dollar-sign']={16898613044,{48,48},{820,857}},['message-square-quote']={16898613613,{48,48},{0,918}}
,['list-minus']={16898613509,{48,48},{820,808}},['cloud-hail']={16898613044,{48,48},{967,0}},upload={16898613869,{48,48}
,{612,869}},['app-window-mac']={16898612629,{48,48},{661,771}},ellipsis={16898613353,{48,48},{771,49}},['copy-check']={
16898613044,{48,48},{453,820}},history={16898613509,{48,48},{869,98}},satellite={16898613699,{48,48},{147,967}},[
'bookmark-plus']={16898612819,{48,48},{612,820}},['folder-key']={16898613353,{48,48},{355,967}},['lamp-ceiling']={
16898613509,{48,48},{404,869}},['circle-power']={16898613044,{48,48},{820,49}},hourglass={16898613509,{48,48},{49,918}},
keyboard={16898613509,{48,48},{453,820}},triangle={16898613869,{48,48},{869,98}},['layers-2']={16898613509,{48,48},{196,
869}},['battery-full']={16898612629,{48,48},{967,808}},['user-minus']={16898613869,{48,48},{49,967}},['x-octagon']={
16898613869,{48,48},{967,808}},['folder-tree']={16898613353,{48,48},{967,404}},command={16898613044,{48,48},{563,918}},[
'badge-dollar-sign']={16898612629,{48,48},{918,196}},['align-start-vertical']={16898612629,{48,48},{820,98}},[
'chevrons-down']={16898612819,{48,48},{967,196}},['bluetooth-off']={16898612819,{48,48},{869,257}},cannabis={16898612819
,{48,48},{710,820}},book={16898612819,{48,48},{820,612}},hammer={16898613509,{48,48},{306,820}},['circle-minus']={
16898613044,{48,48},{771,306}},['audio-waveform']={16898612629,{48,48},{967,612}},['moon-star']={16898613613,{48,48},{
355,869}},['arrow-right']={16898612629,{48,48},{453,820}},sparkle={16898613777,{48,48},{967,0}},wand={16898613869,{48,48
},{404,967}},['calendar-minus-2']={16898612819,{48,48},{147,869}},['copy-minus']={16898613044,{48,48},{404,869}},[
'folder-input']={16898613353,{48,48},{453,869}},['book-image']={16898612819,{48,48},{771,147}},shirt={16898613777,{48,48
},{98,771}},['server-off']={16898613699,{48,48},{967,955}},['move-up']={16898613613,{48,48},{869,404}},['plug-2']={
16898613699,{48,48},{869,306}},radio={16898613699,{48,48},{306,918}},brackets={16898612819,{48,48},{98,869}},[
'calendar-heart']={16898612819,{48,48},{196,820}},['list-ordered']={16898613509,{48,48},{710,918}},['mic-off']={
16898613613,{48,48},{918,514}},['arrow-big-left']={16898612629,{48,48},{98,869}},['square-split-horizontal']={
16898613777,{48,48},{918,404}},['tree-deciduous']={16898613869,{48,48},{869,563}},['sun-snow']={16898613777,{48,48},{196
,967}},['user-2']={16898613869,{48,48},{514,967}},['help-circle']={16898613509,{48,48},{563,869}},['clock-2']={
16898613044,{48,48},{771,404}},['calendar-fold']={16898612819,{48,48},{820,196}},['fish-off']={16898613353,{48,48},{967,
49}},baby={16898612629,{48,48},{771,808}},leaf={16898613509,{48,48},{918,661}},['fold-vertical']={16898613353,{48,48},{
661,869}},hop={16898613509,{48,48},{196,771}},paperclip={16898613613,{48,48},{918,857}},cigarette={16898612819,{48,48},{
967,759}},minus={16898613613,{48,48},{771,196}},['smile-plus']={16898613777,{48,48},{918,514}},['chevron-right-circle']=
{16898612819,{48,48},{967,661}},['star-off']={16898613777,{48,48},{612,967}},['git-pull-request-closed']={16898613509,{
48,48},{771,514}},['badge-check']={16898612629,{48,48},{967,147}},['test-tube-2']={16898613869,{48,48},{771,306}},[
'kanban-square']={16898613509,{48,48},{98,918}},['plug-zap']={16898613699,{48,48},{771,404}},['heading-4']={16898613509,
{48,48},{820,355}},['git-pull-request-create']={16898613509,{48,48},{820,0}},['replace-all']={16898613699,{48,48},{771,
759}},['receipt-swiss-franc']={16898613699,{48,48},{967,49}},['square-dashed-bottom-code']={16898613777,{48,48},{196,820
}},['clock-7']={16898613044,{48,48},{918,514}},['scan-text']={16898613699,{48,48},{661,967}},['shower-head']={
16898613777,{48,48},{771,355}},['equal-not']={16898613353,{48,48},{49,771}},['move-down']={16898613613,{48,48},{196,820}
},['ticket-slash']={16898613869,{48,48},{820,563}},ruler={16898613699,{48,48},{710,869}},['circle-user-round']={
16898613044,{48,48},{0,869}},subscript={16898613777,{48,48},{820,808}},['alarm-minus']={16898612629,{48,48},{820,514}},[
'layout-grid']={16898613509,{48,48},{918,404}},cog={16898613044,{48,48},{918,563}},dog={16898613044,{48,48},{869,808}},
swords={16898613777,{48,48},{967,759}},['panel-right-dashed']={16898613613,{48,48},{967,710}},['ship-wheel']={
16898613777,{48,48},{820,49}},bot={16898612819,{48,48},{869,98}},['trash-2']={16898613869,{48,48},{257,918}},[
'chevron-down-square']={16898612819,{48,48},{918,196}},dot={16898613044,{48,48},{918,808}},['file-symlink']={16898613353
,{48,48},{967,257}},['clipboard-paste']={16898613044,{48,48},{514,869}},plug={16898613699,{48,48},{404,771}},[
'book-heart']={16898612819,{48,48},{820,98}},['circle-parking']={16898613044,{48,48},{820,514}},['volume-1']={
16898613869,{48,48},{820,759}},['circle-chevron-right']={16898612819,{48,48},{967,955}},speaker={16898613777,{48,48},{
869,98}},timer={16898613869,{48,48},{918,0}},forward={16898613353,{48,48},{771,857}},['file-up']={16898613353,{48,48},{
453,771}},['between-vertical-start']={16898612819,{48,48},{820,514}},database={16898613044,{48,48},{710,869}},[
'panel-right']={16898613613,{48,48},{820,857}},['log-out']={16898613509,{48,48},{820,955}},['git-branch-plus']={
16898613353,{48,48},{967,857}},['clipboard-minus']={16898613044,{48,48},{563,820}},['file-text']={16898613353,{48,48},{
869,355}},['arrow-right-circle']={16898612629,{48,48},{49,967}},['table-rows-split']={16898613777,{48,48},{869,906}},
watch={16898613869,{48,48},{869,759}},['cloud-upload']={16898613044,{48,48},{967,257}},banknote={16898612629,{48,48},{
453,967}},['folder-up']={16898613353,{48,48},{918,453}},['list-checks']={16898613509,{48,48},{404,967}},bug={16898612819
,{48,48},{257,967}},['circle-chevron-left']={16898612819,{48,48},{918,955}},['arrow-down']={16898612629,{48,48},{967,49}
},['arrow-up-down']={16898612629,{48,48},{918,612}},['file-audio']={16898613353,{48,48},{771,355}},['whole-word']={
16898613869,{48,48},{967,710}},monitor={16898613613,{48,48},{404,820}},['flag-off']={16898613353,{48,48},{820,196}},[
'align-right']={16898612629,{48,48},{918,0}},['circle-stop']={16898613044,{48,48},{49,820}},infinity={16898613509,{48,48
},{661,820}},['arrow-big-down']={16898612629,{48,48},{196,771}},['circle-parking-off']={16898613044,{48,48},{257,820}},[
'calendar-x-2']={16898612819,{48,48},{453,820}},['user-plus']={16898613869,{48,48},{918,355}},['move-diagonal-2']={
16898613613,{48,48},{967,49}},['gallery-horizontal-end']={16898613353,{48,48},{967,710}},['panel-top-dashed']={
16898613613,{48,48},{710,967}},['tram-front']={16898613869,{48,48},{306,869}},podcast={16898613699,{48,48},{820,612}},[
'image-minus']={16898613509,{48,48},{771,453}},['flip-vertical-2']={16898613353,{48,48},{967,563}},github={16898613509,{
48,48},{0,820}},pocket={16898613699,{48,48},{869,563}},printer={16898613699,{48,48},{196,771}},['megaphone-off']={
16898613613,{48,48},{514,820}},['file-bar-chart-2']={16898613353,{48,48},{869,514}},['arrow-big-right']={16898612629,{48
,48},{0,967}},replace={16898613699,{48,48},{710,820}},['toy-brick']={16898613869,{48,48},{918,257}},[
'square-chevron-down']={16898613777,{48,48},{514,967}},['dice-1']={16898613044,{48,48},{147,967}},['scan-search']={
16898613699,{48,48},{710,918}},['sticky-note']={16898613777,{48,48},{918,453}},['shield-check']={16898613777,{48,48},{
820,257}},['hand-metal']={16898613509,{48,48},{771,612}},['x-circle']={16898613869,{48,48},{771,955}},['spell-check-2']=
{16898613777,{48,48},{771,196}},['minus-square']={16898613613,{48,48},{820,147}},['box-select']={16898612819,{48,48},{
820,147}},sprout={16898613777,{48,48},{918,306}},waypoints={16898613869,{48,48},{771,857}},['ice-cream-cone']={
16898613509,{48,48},{918,306}},['text-quote']={16898613869,{48,48},{514,820}},wind={16898613869,{48,48},{820,857}},[
'layout-panel-left']={16898613509,{48,48},{453,869}},['circle-percent']={16898613044,{48,48},{563,771}},[
'circle-arrow-out-down-right']={16898612819,{48,48},{967,808}},['square-x']={16898613777,{48,48},{918,661}},italic={
16898613509,{48,48},{967,49}},['step-forward']={16898613777,{48,48},{196,918}},['a-arrow-down']={16898612629,{48,48},{
771,0}},container={16898613044,{48,48},{967,306}},sticker={16898613777,{48,48},{967,404}},['parking-circle-off']={
16898613613,{48,48},{820,955}},import={16898613509,{48,48},{967,514}},vault={16898613869,{48,48},{98,967}},[
'square-terminal']={16898613777,{48,48},{404,918}},['file-music']={16898613353,{48,48},{771,661}},beef={16898612819,{48,
48},{0,771}},['route-off']={16898613699,{48,48},{453,869}},['timer-reset']={16898613869,{48,48},{514,869}},[
'monitor-stop']={16898613613,{48,48},{820,404}},smile={16898613777,{48,48},{869,563}},['signpost-big']={16898613777,{48,
48},{869,49}},['folder-lock']={16898613353,{48,48},{967,612}},['square-percent']={16898613777,{48,48},{661,869}},[
'navigation-off']={16898613613,{48,48},{820,710}},['arrow-left']={16898612629,{48,48},{98,918}},['car-taxi-front']={
16898612819,{48,48},{967,98}},laugh={16898613509,{48,48},{869,196}},['x-square']={16898613869,{48,48},{918,857}},[
'step-back']={16898613777,{48,48},{918,196}},equal={16898613353,{48,48},{0,820}},megaphone={16898613613,{48,48},{869,0}}
,['calendar-x']={16898612819,{48,48},{404,869}},egg={16898613353,{48,48},{514,771}},['video-off']={16898613869,{48,48},{
404,918}},['japanese-yen']={16898613509,{48,48},{820,196}},library={16898613509,{48,48},{710,869}},['file-terminal']={
16898613353,{48,48},{918,306}},quote={16898613699,{48,48},{918,306}},accessibility={16898612629,{48,48},{257,771}},[
'square-library']={16898613777,{48,48},{355,918}},salad={16898613699,{48,48},{967,147}},['tally-2']={16898613869,{48,48}
,{771,0}},sheet={16898613777,{48,48},{820,0}},['circle-check-big']={16898612819,{48,48},{918,906}},['map-pinned']={
16898613613,{48,48},{771,306}},['corner-down-left']={16898613044,{48,48},{771,759}},dribbble={16898613044,{48,48},{918,
857}},['pilcrow-square']={16898613699,{48,48},{771,612}},['lamp-wall-up']={16898613509,{48,48},{918,612}},['book-dashed'
]={16898612819,{48,48},{514,869}},['unfold-vertical']={16898613869,{48,48},{306,918}},['tree-pine']={16898613869,{48,48}
,{771,661}},['receipt-indian-rupee']={16898613699,{48,48},{661,820}},['check-circle-2']={16898612819,{48,48},{918,661}},
['flask-conical']={16898613353,{48,48},{453,820}},['package-search']={16898613613,{48,48},{612,967}},columns={
16898613044,{48,48},{661,820}},['folder-sync']={16898613353,{48,48},{147,967}},fingerprint={16898613353,{48,48},{563,918
}},['arrow-up-narrow-wide']={16898612629,{48,48},{612,918}},frame={16898613353,{48,48},{710,918}},['clock-12']={
16898613044,{48,48},{820,355}},images={16898613509,{48,48},{257,967}},lollipop={16898613509,{48,48},{967,857}},[
'folder-root']={16898613353,{48,48},{612,967}},['arrow-left-circle']={16898612629,{48,48},{918,98}},['lamp-floor']={
16898613509,{48,48},{306,967}},image={16898613509,{48,48},{306,918}},['baggage-claim']={16898612629,{48,48},{967,196}},
bike={16898612819,{48,48},{771,563}},option={16898613613,{48,48},{355,967}},['scroll-text']={16898613699,{48,48},{967,
759}},['toggle-right']={16898613869,{48,48},{820,98}},['ferris-wheel']={16898613353,{48,48},{49,820}},['camera-off']={
16898612819,{48,48},{306,967}},['function-square']={16898613353,{48,48},{453,967}},group={16898613509,{48,48},{820,306}}
,codesandbox={16898613044,{48,48},{257,967}},['message-circle-question']={16898613613,{48,48},{869,514}},['tent-tree']={
16898613869,{48,48},{771,49}},['rectangle-horizontal']={16898613699,{48,48},{196,820}},subtitles={16898613777,{48,48},{
771,857}},mail={16898613613,{48,48},{820,0}},['brain-cog']={16898612819,{48,48},{0,967}},['hand-platter']={16898613509,{
48,48},{612,771}},club={16898613044,{48,48},{771,453}},twitch={16898613869,{48,48},{49,918}},pipette={16898613699,{48,48
},{869,49}},user={16898613869,{48,48},{661,869}},['align-vertical-space-around']={16898612629,{48,48},{869,306}},[
'test-tubes']={16898613869,{48,48},{820,514}},wheat={16898613869,{48,48},{453,967}},['axis-3d']={16898612629,{48,48},{
820,759}},folders={16898613353,{48,48},{967,661}},diff={16898613044,{48,48},{869,759}},puzzle={16898613699,{48,48},{49,
918}},['package-2']={16898613613,{48,48},{869,710}},indent={16898613509,{48,48},{771,710}},tangent={16898613869,{48,48},
{771,514}},['power-circle']={16898613699,{48,48},{967,0}},['badge-pound-sterling']={16898612629,{48,48},{869,759}},[
'mail-minus']={16898613509,{48,48},{967,955}},['circle-slash']={16898613044,{48,48},{98,771}},['app-window']={
16898612629,{48,48},{612,820}},['move-down-right']={16898613613,{48,48},{820,196}},['parking-square-off']={16898613613,{
48,48},{869,955}},['clipboard-pen']={16898613044,{48,48},{869,49}},['notepad-text']={16898613613,{48,48},{147,918}},[
'signal-low']={16898613777,{48,48},{612,771}},home={16898613509,{48,48},{820,147}},list={16898613509,{48,48},{869,808}},
plus={16898613699,{48,48},{257,918}},['square-arrow-right']={16898613777,{48,48},{918,563}},[
'scissors-square-dashed-bottom']={16898613699,{48,48},{918,759}},['remove-formatting']={16898613699,{48,48},{967,563}},[
'bookmark-check']={16898612819,{48,48},{771,661}},['send-horizontal']={16898613699,{48,48},{869,906}},[
'chevrons-left-right']={16898612819,{48,48},{196,967}},['folder-kanban']={16898613353,{48,48},{404,918}},['a-arrow-up']=
{16898612629,{48,48},{0,771}},['list-restart']={16898613509,{48,48},{967,196}},['cloud-moon']={16898613044,{48,48},{820,
147}},['book-audio']={16898612819,{48,48},{771,612}},['vibrate-off']={16898613869,{48,48},{869,453}},['mail-check']={
16898613509,{48,48},{918,955}},['panel-top-inactive']={16898613613,{48,48},{967,759}},['file-type-2']={16898613353,{48,
48},{820,404}},['file-code']={16898613353,{48,48},{869,49}},donut={16898613044,{48,48},{771,906}},['list-todo']={
16898613509,{48,48},{967,453}},dna={16898613044,{48,48},{967,710}},['monitor-down']={16898613613,{48,48},{98,869}},[
'cassette-tape']={16898612819,{48,48},{918,404}},['battery-low']={16898612629,{48,48},{918,857}},flashlight={16898613353
,{48,48},{869,404}},wine={16898613869,{48,48},{710,967}},signpost={16898613777,{48,48},{820,98}},['creative-commons']={
16898613044,{48,48},{147,918}},['globe-2']={16898613509,{48,48},{257,820}},landmark={16898613509,{48,48},{771,759}},[
'map-pin']={16898613613,{48,48},{820,257}},['clipboard-x']={16898613044,{48,48},{98,820}},loader={16898613509,{48,48},{
710,967}},bold={16898612819,{48,48},{355,771}},['dice-2']={16898613044,{48,48},{967,404}},['file-type']={16898613353,{48
,48},{771,453}},utensils={16898613869,{48,48},{869,196}},beer={16898612819,{48,48},{257,771}},['file-video-2']={
16898613353,{48,48},{404,820}},['chef-hat']={16898612819,{48,48},{661,918}},rocket={16898613699,{48,48},{918,147}},bird=
{16898612819,{48,48},{869,0}},['file-x']={16898613353,{48,48},{869,612}},['move-diagonal']={16898613613,{48,48},{918,98}
},['folder-minus']={16898613353,{48,48},{918,661}},['door-closed']={16898613044,{48,48},{710,967}},[
'bluetooth-connected']={16898612819,{48,48},{0,869}},['layout-template']={16898613509,{48,48},{355,967}},['air-vent']={
16898612629,{48,48},{820,0}},['rows-2']={16898613699,{48,48},{967,612}},['pen-square']={16898613699,{48,48},{514,771}},[
'panel-bottom-close']={16898613613,{48,48},{967,661}},['hand-heart']={16898613509,{48,48},{869,514}},['file-code-2']={
16898613353,{48,48},{918,0}},['arrow-down-wide-narrow']={16898612629,{48,48},{563,918}},['clock-10']={16898613044,{48,48
},{918,257}},drumstick={16898613044,{48,48},{869,955}},['disc-2']={16898613044,{48,48},{820,808}},['skip-forward']={
16898613777,{48,48},{98,820}},skull={16898613777,{48,48},{49,869}},['chevron-left']={16898612819,{48,48},{404,967}},[
'split-square-vertical']={16898613777,{48,48},{49,918}},snowflake={16898613777,{48,48},{771,661}},key={16898613509,{48,
48},{869,404}},['clock-11']={16898613044,{48,48},{869,306}},['sliders-horizontal']={16898613777,{48,48},{820,355}},[
'ticket-plus']={16898613869,{48,48},{869,514}},['square-dashed-bottom']={16898613777,{48,48},{147,869}},['mic-vocal']={
16898613613,{48,48},{869,563}},['activity-square']={16898612629,{48,48},{771,514}},['monitor-pause']={16898613613,{48,48
},{0,967}},['book-open-check']={16898612819,{48,48},{918,257}},projector={16898613699,{48,48},{147,820}},['lasso-select'
]={16898613509,{48,48},{967,98}},['folder-open-dot']={16898613353,{48,48},{869,710}},['align-justify']={16898612629,{48,
48},{563,820}},['log-in']={16898613509,{48,48},{869,906}},tag={16898613777,{48,48},{967,906}},bus={16898612819,{48,48},{
820,661}},['locate-fixed']={16898613509,{48,48},{967,759}},['bed-single']={16898612629,{48,48},{967,955}},['dice-4']={
16898613044,{48,48},{453,918}},['file-spreadsheet']={16898613353,{48,48},{49,918}},['sun-dim']={16898613777,{48,48},{710
,918}},['clipboard-list']={16898613044,{48,48},{612,771}},gamepad={16898613353,{48,48},{967,759}},['contact-round']={
16898613044,{48,48},{98,918}},['align-horizontal-space-around']={16898612629,{48,48},{771,612}},['music-2']={16898613613
,{48,48},{404,869}},['hard-hat']={16898613509,{48,48},{771,147}},['file-badge']={16898613353,{48,48},{257,869}},[
'battery-warning']={16898612629,{48,48},{820,955}},rows={16898613699,{48,48},{820,759}},['arrow-down-from-line']={
16898612629,{48,48},{404,820}},['rows-4']={16898613699,{48,48},{869,710}},biohazard={16898612819,{48,48},{514,820}},[
'book-up']={16898612819,{48,48},{257,918}},['heading-6']={16898613509,{48,48},{404,771}},['scale-3d']={16898613699,{48,
48},{453,918}},['chevron-down-circle']={16898612819,{48,48},{967,147}},['mail-x']={16898613613,{48,48},{514,771}},[
'square-dashed-mouse-pointer']={16898613777,{48,48},{49,967}},['user-cog']={16898613869,{48,48},{147,869}},[
'satellite-dish']={16898613699,{48,48},{196,918}},['alarm-clock-minus']={16898612629,{48,48},{820,257}},pizza={
16898613699,{48,48},{820,98}},['pc-case']={16898613699,{48,48},{257,771}},['move-down-left']={16898613613,{48,48},{869,
147}},school={16898613699,{48,48},{453,967}},orbit={16898613613,{48,48},{967,612}},['file-minus']={16898613353,{48,48},{
820,612}},['rotate-ccw']={16898613699,{48,48},{967,355}},['align-horizontal-justify-center']={16898612629,{48,48},{257,
869}},['phone-incoming']={16898613699,{48,48},{820,49}},antenna={16898612629,{48,48},{869,563}},['memory-stick']={
16898613613,{48,48},{771,98}},['scan-eye']={16898613699,{48,48},{869,759}},['align-center-vertical']={16898612629,{48,48
},{49,820}},['square-check']={16898613777,{48,48},{563,918}},['align-end-horizontal']={16898612629,{48,48},{869,257}},[
'message-square-off']={16898613613,{48,48},{98,820}},['folder-open']={16898613353,{48,48},{820,759}},['contact-2']={
16898613044,{48,48},{147,869}},['parking-circle']={16898613613,{48,48},{967,857}},['menu-square']={16898613613,{48,48},{
98,771}},['hand-coins']={16898613509,{48,48},{257,869}},['message-circle-code']={16898613613,{48,48},{869,257}},[
'arrow-up-wide-narrow']={16898612629,{48,48},{147,918}},['copy-x']={16898613044,{48,48},{967,563}},clock={16898613044,{
48,48},{771,661}},['file-pen']={16898613353,{48,48},{563,869}},['git-compare-arrows']={16898613353,{48,48},{918,955}},[
'square-arrow-down-right']={16898613777,{48,48},{771,453}},joystick={16898613509,{48,48},{196,820}},[
'align-vertical-space-between']={16898612629,{48,48},{820,355}},['file-pie-chart']={16898613353,{48,48},{514,918}},gem={
16898613353,{48,48},{918,857}},['calendar-plus']={16898612819,{48,48},{918,355}},['bell-electric']={16898612819,{48,48},
{514,771}},['arrow-down-z-a']={16898612629,{48,48},{514,967}},bath={16898612629,{48,48},{820,906}},anvil={16898612629,{
48,48},{820,612}},['unlink-2']={16898613869,{48,48},{918,563}},['archive-restore']={16898612629,{48,48},{514,918}},
archive={16898612629,{48,48},{918,49}},['folder-check']={16898613353,{48,48},{563,967}},['arrow-big-left-dash']={
16898612629,{48,48},{147,820}},['book-key']={16898612819,{48,48},{147,771}},ribbon={16898613699,{48,48},{967,98}},[
'package-open']={16898613613,{48,48},{710,869}},['arrow-down-0-1']={16898612629,{48,48},{869,355}},['library-big']={
16898613509,{48,48},{820,759}},['file-json']={16898613353,{48,48},{771,404}},['arrow-down-a-z']={16898612629,{48,48},{
771,453}},['arrow-down-left']={16898612629,{48,48},{257,967}},['square-scissors']={16898613777,{48,48},{147,918}},[
'move-up-left']={16898613613,{48,48},{967,306}},['arrow-down-up']={16898612629,{48,48},{612,869}},['folder-heart']={
16898613353,{48,48},{869,453}},['gauge-circle']={16898613353,{48,48},{820,906}},percent={16898613699,{48,48},{771,563}},
['arrow-up-1-0']={16898612629,{48,48},{355,918}},['arrow-up-a-z']={16898612629,{48,48},{306,967}},['circle-arrow-right']
={16898612819,{48,48},{820,955}},['panel-bottom-inactive']={16898613613,{48,48},{869,759}},['arrow-up']={16898612629,{48
,48},{967,355}},asterisk={16898612629,{48,48},{869,453}},['gallery-vertical']={16898613353,{48,48},{771,906}},[
'swatch-book']={16898613777,{48,48},{869,808}},['receipt-cent']={16898613699,{48,48},{771,710}},['audio-lines']={
16898612629,{48,48},{355,967}},['folder-archive']={16898613353,{48,48},{612,918}},['folder-symlink']={16898613353,{48,48
},{196,918}},['columns-3']={16898613044,{48,48},{771,710}},ban={16898612629,{48,48},{196,967}},['message-square-x']={
16898613613,{48,48},{404,771}},['paint-roller']={16898613613,{48,48},{147,967}},['folder-search-2']={16898613353,{48,48}
,{967,147}},fan={16898613353,{48,48},{869,0}},['badge-euro']={16898612629,{48,48},{196,918}},['badge-info']={16898612629
,{48,48},{918,453}},['building-2']={16898612819,{48,48},{967,514}},square={16898613777,{48,48},{869,710}},medal={
16898613613,{48,48},{563,771}},cake={16898612819,{48,48},{612,869}},['cloud-rain']={16898613044,{48,48},{147,820}},[
'maximize-2']={16898613613,{48,48},{820,514}},shell={16898613777,{48,48},{771,49}},wrench={16898613869,{48,48},{820,906}
},badge={16898612629,{48,48},{661,967}},codepen={16898613044,{48,48},{306,918}},['corner-right-down']={16898613044,{48,
48},{563,967}},['flag-triangle-right']={16898613353,{48,48},{147,869}},network={16898613613,{48,48},{710,820}},[
'bar-chart-3']={16898612629,{48,48},{918,759}},bell={16898612819,{48,48},{820,257}},['bar-chart']={16898612629,{48,48},{
967,759}},ratio={16898613699,{48,48},{820,661}},['square-chevron-up']={16898613777,{48,48},{869,147}},['brick-wall']={
16898612819,{48,48},{918,306}},['user-check']={16898613869,{48,48},{918,98}},proportions={16898613699,{48,48},{98,869}},
['alert-octagon']={16898612629,{48,48},{820,49}},plane={16898613699,{48,48},{98,820}},['webhook-off']={16898613869,{48,
48},{661,967}},['thermometer-sun']={16898613869,{48,48},{0,869}},['square-arrow-left']={16898613777,{48,48},{404,820}},[
'mouse-pointer']={16898613613,{48,48},{612,869}},heart={16898613509,{48,48},{661,771}},['test-tube-diagonal']={
16898613869,{48,48},{306,771}},['briefcase-medical']={16898612819,{48,48},{820,404}},['align-vertical-distribute-start']
={16898612629,{48,48},{98,820}},mailbox={16898613613,{48,48},{771,49}},['bell-off']={16898612819,{48,48},{771,49}},
binary={16898612819,{48,48},{563,771}},['book-open-text']={16898612819,{48,48},{869,306}},split={16898613777,{48,48},{0,
967}},twitter={16898613869,{48,48},{0,967}},calculator={16898612819,{48,48},{563,918}},forklift={16898613353,{48,48},{
869,759}},bluetooth={16898612819,{48,48},{771,355}},folder={16898613353,{48,48},{404,967}},['square-kanban']={
16898613777,{48,48},{404,869}},['message-square-diff']={16898613613,{48,48},{869,49}},['square-sigma']={16898613777,{48,
48},{98,967}},['alarm-plus']={16898612629,{48,48},{771,563}},star={16898613777,{48,48},{967,147}},['rotate-ccw-square']=
{16898613699,{48,48},{98,967}},castle={16898612819,{48,48},{453,869}},['book-down']={16898612819,{48,48},{918,0}},[
'file-volume-2']={16898613353,{48,48},{306,918}},['book-headphones']={16898612819,{48,48},{869,49}},power={16898613699,{
48,48},{820,147}},album={16898612629,{48,48},{514,820}},['book-marked']={16898612819,{48,48},{49,869}},['book-open']={
16898612819,{48,48},{820,355}},['file-box']={16898613353,{48,48},{771,612}},['book-text']={16898612819,{48,48},{404,771}
},telescope={16898613869,{48,48},{820,0}},['glass-water']={16898613509,{48,48},{771,306}},filter={16898613353,{48,48},{
612,869}},glasses={16898613509,{48,48},{306,771}},['piggy-bank']={16898613699,{48,48},{820,563}},['book-type']={
16898612819,{48,48},{355,820}},cuboid={16898613044,{48,48},{355,967}},['cloud-off']={16898613044,{48,48},{771,196}},[
'check-check']={16898612819,{48,48},{967,612}},activity={16898612629,{48,48},{514,771}},axe={16898612629,{48,48},{869,
710}},['plane-takeoff']={16898613699,{48,48},{147,771}},['book-x']={16898612819,{48,48},{869,563}},['cloud-rain-wind']={
16898613044,{48,48},{196,771}},bookmark={16898612819,{48,48},{514,918}},['zoom-in']={16898613869,{48,48},{869,955}},[
'square-pilcrow']={16898613777,{48,48},{563,967}},['file-axis-3d']={16898613353,{48,48},{355,771}},['receipt-euro']={
16898613699,{48,48},{710,771}},['brain-circuit']={16898612819,{48,48},{49,918}},['briefcase-business']={16898612819,{48,
48},{869,355}},['bug-play']={16898612819,{48,48},{306,918}},['tally-3']={16898613869,{48,48},{0,771}},['clipboard-type']
={16898613044,{48,48},{147,771}},brush={16898612819,{48,48},{404,820}},['tally-5']={16898613869,{48,48},{257,771}},[
'cable-car']={16898612819,{48,48},{771,710}},cable={16898612819,{48,48},{710,771}},['calendar-check']={16898612819,{48,
48},{967,49}},['user-square-2']={16898613869,{48,48},{869,661}},['calendar-minus']={16898612819,{48,48},{98,918}},[
'calendar-plus-2']={16898612819,{48,48},{967,306}},linkedin={16898613509,{48,48},{453,918}},['life-buoy']={16898613509,{
48,48},{661,918}},['calendar-search']={16898612819,{48,48},{820,453}},['circle-chevron-down']={16898612819,{48,48},{967,
906}},['volume-2']={16898613869,{48,48},{771,808}},['battery-charging']={16898612629,{48,48},{771,955}},['russian-ruble'
]={16898613699,{48,48},{661,918}},['square-arrow-up-left']={16898613777,{48,48},{869,612}},['earth-lock']={16898613353,{
48,48},{771,0}},footprints={16898613353,{48,48},{918,710}},hash={16898613509,{48,48},{147,771}},building={16898612819,{
48,48},{918,563}},ear={16898613044,{48,48},{967,955}},caravan={16898612819,{48,48},{869,196}},carrot={16898612819,{48,48
},{196,869}},cherry={16898612819,{48,48},{612,967}},['user-check-2']={16898613869,{48,48},{967,49}},['shield-plus']={
16898613777,{48,48},{771,563}},moon={16898613613,{48,48},{306,918}},['bell-minus']={16898612819,{48,48},{820,0}},[
'image-up']={16898613509,{48,48},{355,869}},['case-sensitive']={16898612819,{48,48},{98,967}},drum={16898613044,{48,48},
{918,906}},['arrow-up-z-a']={16898612629,{48,48},{98,967}},sun={16898613777,{48,48},{967,453}},['gantt-chart-square']={
16898613353,{48,48},{918,808}},['align-horizontal-justify-start']={16898612629,{48,48},{820,563}},['file-key']={
16898613353,{48,48},{355,820}},['monitor-smartphone']={16898613613,{48,48},{918,306}},['move-3d']={16898613613,{48,48},{
514,967}},['scissors-line-dashed']={16898613699,{48,48},{967,710}},['text-select']={16898613869,{48,48},{820,49}},[
'case-lower']={16898612819,{48,48},{147,918}},['plus-circle']={16898613699,{48,48},{355,820}},['ticket-check']={
16898613869,{48,48},{355,771}},pyramid={16898613699,{48,48},{0,967}},['chevron-last']={16898612819,{48,48},{967,404}},[
'user-cog-2']={16898613869,{48,48},{196,820}},['refresh-cw-off']={16898613699,{48,48},{453,820}},piano={16898613699,{48,
48},{771,355}},['picture-in-picture-2']={16898613699,{48,48},{306,820}},['user-round']={16898613869,{48,48},{967,563}},[
'flower-2']={16898613353,{48,48},{869,661}},['chevron-up-square']={16898612819,{48,48},{771,857}},['chevrons-left']={
16898612819,{48,48},{967,453}},['chevrons-right-left']={16898612819,{48,48},{453,967}},car={16898612819,{48,48},{918,147
}},['keyboard-music']={16898613509,{48,48},{820,453}},['star-half']={16898613777,{48,48},{661,918}},mouse={16898613613,{
48,48},{563,918}},lock={16898613509,{48,48},{918,857}},['pencil-line']={16898613699,{48,48},{49,771}},mails={16898613613
,{48,48},{49,771}},film={16898613353,{48,48},{710,771}},tablet={16898613777,{48,48},{918,906}},['circle-arrow-left']={
16898612819,{48,48},{820,906}},pi={16898613699,{48,48},{820,306}},trash={16898613869,{48,48},{918,514}},dock={
16898613044,{48,48},{918,759}},['hdmi-port']={16898613509,{48,48},{49,869}},['circle-arrow-out-up-left']={16898612819,{
48,48},{918,857}},['case-upper']={16898612819,{48,48},{967,355}},['circle-arrow-out-up-right']={16898612819,{48,48},{869
,906}},tags={16898613777,{48,48},{918,955}},croissant={16898613044,{48,48},{967,355}},['circle-check']={16898612819,{48,
48},{869,955}},bomb={16898612819,{48,48},{257,869}},diameter={16898613044,{48,48},{967,147}},['circle-dashed']={
16898613044,{48,48},{0,771}},['bar-chart-big']={16898612629,{48,48},{820,857}},['upload-cloud']={16898613869,{48,48},{
661,820}},['code-xml']={16898613044,{48,48},{404,820}},divide={16898613044,{48,48},{967,453}},grape={16898613509,{48,48}
,{820,49}},['play-square']={16898613699,{48,48},{0,918}},['party-popper']={16898613613,{48,48},{918,955}},[
'circle-ellipsis']={16898613044,{48,48},{820,0}},file={16898613353,{48,48},{820,661}},['user-circle-2']={16898613869,{48
,48},{869,147}},truck={16898613869,{48,48},{771,196}},['cloud-sun-rain']={16898613044,{48,48},{49,918}},[
'calendar-range']={16898612819,{48,48},{869,404}},contact={16898613044,{48,48},{49,967}},['zap-off']={16898613869,{48,48
},{967,857}},['square-check-big']={16898613777,{48,48},{612,869}},['circle-user']={16898613044,{48,48},{869,257}},[
'layout-panel-top']={16898613509,{48,48},{404,918}},['roller-coaster']={16898613699,{48,48},{196,869}},['laptop-minimal'
]={16898613509,{48,48},{612,918}},['table-properties']={16898613777,{48,48},{918,857}},['clipboard-check']={16898613044,
{48,48},{869,514}},layout={16898613509,{48,48},{967,612}},['indent-decrease']={16898613509,{48,48},{869,612}},cookie={
16898613044,{48,48},{869,404}},['message-square-more']={16898613613,{48,48},{147,771}},clipboard={16898613044,{48,48},{
49,869}},euro={16898613353,{48,48},{771,306}},sparkles={16898613777,{48,48},{918,49}},['heart-off']={16898613509,{48,48}
,{820,612}},vibrate={16898613869,{48,48},{453,869}},['clock-3']={16898613044,{48,48},{404,771}},['move-horizontal']={
16898613613,{48,48},{147,869}},['file-sliders']={16898613353,{48,48},{98,869}},frown={16898613353,{48,48},{967,196}},[
'move-up-right']={16898613613,{48,48},{918,355}},['cup-soda']={16898613044,{48,48},{967,612}},['stretch-vertical']={
16898613777,{48,48},{918,710}},['refresh-cw']={16898613699,{48,48},{404,869}},sword={16898613777,{48,48},{710,967}},[
'cloud-drizzle']={16898613044,{48,48},{563,869}},['laptop-2']={16898613509,{48,48},{661,869}},earth={16898613353,{48,48}
,{0,771}},slice={16898613777,{48,48},{869,306}},['land-plot']={16898613509,{48,48},{820,710}},milk={16898613613,{48,48},
{514,918}},['git-pull-request-draft']={16898613509,{48,48},{771,49}},crown={16898613044,{48,48},{404,918}},['wallet-2']=
{16898613869,{48,48},{967,147}},settings={16898613777,{48,48},{771,257}},['rotate-cw-square']={16898613699,{48,48},{918,
404}},atom={16898612629,{48,48},{404,918}},['package-x']={16898613613,{48,48},{967,147}},['bed-double']={16898612629,{48
,48},{918,955}},['ice-cream-bowl']={16898613509,{48,48},{967,257}},['circle-dot']={16898613044,{48,48},{514,771}},[
'grip-horizontal']={16898613509,{48,48},{49,820}},cloudy={16898613044,{48,48},{869,355}},['text-cursor-input']={
16898613869,{48,48},{771,563}},['folder-git-2']={16898613353,{48,48},{967,355}},['message-square-code']={16898613613,{48
,48},{514,869}},clover={16898613044,{48,48},{820,404}},['arrow-down-narrow-wide']={16898612629,{48,48},{967,514}},code={
16898613044,{48,48},{355,869}},['user-x']={16898613869,{48,48},{710,820}},coins={16898613044,{48,48},{869,612}},dumbbell
={16898613044,{48,48},{967,906}},weight={16898613869,{48,48},{196,967}},['alert-triangle']={16898612629,{48,48},{771,98}
},expand={16898613353,{48,48},{306,771}},scale={16898613699,{48,48},{404,967}},component={16898613044,{48,48},{967,49}},
['flashlight-off']={16898613353,{48,48},{918,355}},['panel-top-open']={16898613613,{48,48},{918,808}},computer={
16898613044,{48,48},{918,98}},construction={16898613044,{48,48},{196,820}},notebook={16898613613,{48,48},{869,196}},[
'power-square']={16898613699,{48,48},{869,98}},['copy-slash']={16898613044,{48,48},{306,967}},['square-menu']={
16898613777,{48,48},{967,563}},['circle-play']={16898613044,{48,48},{514,820}},wallet={16898613869,{48,48},{147,967}},
laptop={16898613509,{48,48},{563,967}},['scan-line']={16898613699,{48,48},{771,857}},['clock-4']={16898613044,{48,48},{
355,820}},['square-arrow-up']={16898613777,{48,48},{771,710}},copyright={16898613044,{48,48},{820,710}},['chevron-down']
={16898612819,{48,48},{196,918}},['unlock-keyhole']={16898613869,{48,48},{820,661}},['clock-1']={16898613044,{48,48},{0,
918}},['align-horizontal-distribute-start']={16898612629,{48,48},{306,820}},['arrow-down-to-line']={16898612629,{48,48},
{661,820}},['mouse-pointer-2']={16898613613,{48,48},{820,661}},['refresh-ccw']={16898613699,{48,48},{820,453}},[
'venetian-mask']={16898613869,{48,48},{918,404}},['calendar-check-2']={16898612819,{48,48},{514,967}},[
'arrow-down-square']={16898612629,{48,48},{771,710}},spline={16898613777,{48,48},{147,820}},banana={16898612629,{48,48},
{967,453}},['git-pull-request-create-arrow']={16898613509,{48,48},{514,771}},crosshair={16898613044,{48,48},{453,869}},[
'list-video']={16898613509,{48,48},{967,710}},['arrow-right-left']={16898612629,{48,48},{918,355}},['bar-chart-4']={
16898612629,{48,48},{869,808}},['dice-3']={16898613044,{48,48},{918,453}},['dice-5']={16898613044,{48,48},{404,967}},[
'dice-6']={16898613044,{48,48},{967,661}},['square-plus']={16898613777,{48,48},{918,147}},['timer-off']={16898613869,{48
,48},{563,820}},['arrow-big-right-dash']={16898612629,{48,48},{49,918}},['radio-receiver']={16898613699,{48,48},{404,820
}},shield={16898613777,{48,48},{869,0}},['square-equal']={16898613777,{48,48},{869,404}},backpack={16898612629,{48,48},{
710,869}},download={16898613044,{48,48},{820,906}},['drafting-compass']={16898613044,{48,48},{771,955}},youtube={
16898613869,{48,48},{820,955}},['file-plus-2']={16898613353,{48,48},{967,0}},['message-circle-more']={16898613613,{48,48
},{355,771}},['arrow-down-right']={16898612629,{48,48},{820,661}},['loader-circle']={16898613509,{48,48},{771,906}},
receipt={16898613699,{48,48},{869,147}},['egg-off']={16898613353,{48,48},{771,514}},bitcoin={16898612819,{48,48},{820,49
}},['eye-off']={16898613353,{48,48},{820,514}},factory={16898613353,{48,48},{514,820}},['fast-forward']={16898613353,{48
,48},{820,49}},['image-off']={16898613509,{48,48},{453,771}},['file-audio-2']={16898613353,{48,48},{820,306}},braces={
16898612819,{48,48},{147,820}},cone={16898613044,{48,48},{820,196}},['wand-sparkles']={16898613869,{48,48},{453,918}},[
'square-chevron-right']={16898613777,{48,48},{918,98}},navigation={16898613613,{48,48},{771,759}},['file-check']={
16898613353,{48,48},{563,820}},['file-cog']={16898613353,{48,48},{820,98}},['file-diff']={16898613353,{48,48},{771,147}}
,['file-digit']={16898613353,{48,48},{147,771}},['power-off']={16898613699,{48,48},{918,49}},[
'align-vertical-distribute-center']={16898612629,{48,48},{771,147}},['tally-1']={16898613777,{48,48},{967,955}},
ampersand={16898612629,{48,48},{404,771}},['line-chart']={16898613509,{48,48},{196,918}},['shopping-cart']={16898613777,
{48,48},{869,257}},['align-vertical-justify-end']={16898612629,{48,48},{0,918}},eraser={16898613353,{48,48},{820,257}},[
'alarm-smoke']={16898612629,{48,48},{563,771}},['file-line-chart']={16898613353,{48,48},{306,869}},['file-input']={
16898613353,{48,48},{869,306}},['clock-8']={16898613044,{48,48},{869,563}},['server-cog']={16898613699,{48,48},{967,906}
},['cloud-cog']={16898613044,{48,48},{661,771}},blend={16898612819,{48,48},{771,98}},['search-x']={16898613699,{48,48},{
967,808}},['radio-tower']={16898613699,{48,48},{355,869}},['list-tree']={16898613509,{48,48},{453,967}},droplet={
16898613044,{48,48},{820,955}},heater={16898613509,{48,48},{612,820}},eye={16898613353,{48,48},{771,563}},battery={
16898612629,{48,48},{967,857}},lamp={16898613509,{48,48},{869,661}},['link-2-off']={16898613509,{48,48},{147,967}},[
'panel-top']={16898613613,{48,48},{869,857}},['file-volume']={16898613353,{48,48},{257,967}},['file-x-2']={16898613353,{
48,48},{918,563}},['circle-equal']={16898613044,{48,48},{771,49}},['flag-triangle-left']={16898613353,{48,48},{196,820}}
,flower={16898613353,{48,48},{820,710}},['fold-horizontal']={16898613353,{48,48},{710,820}},['folder-closed']={
16898613353,{48,48},{918,147}},['folder-dot']={16898613353,{48,48},{196,869}},['arrow-up-right']={16898612629,{48,48},{
918,147}},router={16898613699,{48,48},{355,967}},['leafy-green']={16898613509,{48,48},{869,710}},['message-square-dot']=
{16898613613,{48,48},{820,98}},focus={16898613353,{48,48},{771,759}},copyleft={16898613044,{48,48},{869,661}},[
'folder-x']={16898613353,{48,48},{453,918}},['form-input']={16898613353,{48,48},{820,808}},['minimize-2']={16898613613,{
48,48},{967,0}},regex={16898613699,{48,48},{306,967}},['gallery-horizontal']={16898613353,{48,48},{918,759}},university=
{16898613869,{48,48},{967,514}},['gallery-vertical-end']={16898613353,{48,48},{820,857}},['file-image']={16898613353,{48
,48},{918,257}},['at-sign']={16898612629,{48,48},{453,869}},palette={16898613613,{48,48},{453,918}},['user-plus-2']={
16898613869,{48,48},{967,306}},['gallery-thumbnails']={16898613353,{48,48},{869,808}},['arrow-down-right-from-circle']={
16898612629,{48,48},{918,563}},cpu={16898613044,{48,48},{196,869}},['split-square-horizontal']={16898613777,{48,48},{98,
869}},['thumbs-down']={16898613869,{48,48},{820,306}},merge={16898613613,{48,48},{0,869}},ghost={16898613353,{48,48},{
869,906}},['git-compare']={16898613353,{48,48},{967,955}},['git-fork']={16898613509,{48,48},{771,0}},hospital={
16898613509,{48,48},{147,820}},['git-merge']={16898613509,{48,48},{771,257}},['folder-edit']={16898613353,{48,48},{98,
967}},['thumbs-up']={16898613869,{48,48},{771,355}},globe={16898613509,{48,48},{771,563}},palmtree={16898613613,{48,48},
{404,967}},['bug-off']={16898612819,{48,48},{355,869}},kanban={16898613509,{48,48},{49,967}},['thermometer-snowflake']={
16898613869,{48,48},{49,820}},apple={16898612629,{48,48},{563,869}},['wine-off']={16898613869,{48,48},{771,906}},[
'graduation-cap']={16898613509,{48,48},{869,0}},['hand-helping']={16898613509,{48,48},{820,563}},hand={16898613509,{48,
48},{563,820}},['square-bottom-dashed-scissors']={16898613777,{48,48},{661,820}},stamp={16898613777,{48,48},{710,869}},[
'candy-off']={16898612819,{48,48},{820,710}},['plug-zap-2']={16898613699,{48,48},{820,355}},['heading-2']={16898613509,{
48,48},{918,257}},['square-activity']={16898613777,{48,48},{869,355}},['circle-gauge']={16898613044,{48,48},{0,820}},[
'cigarette-off']={16898612819,{48,48},{710,967}},['arrow-up-0-1']={16898612629,{48,48},{404,869}},['message-circle']={
16898613613,{48,48},{563,820}},['undo-2']={16898613869,{48,48},{771,453}},headset={16898613509,{48,48},{257,918}},[
'heart-crack']={16898613509,{48,48},{918,514}},['git-branch']={16898613353,{48,48},{918,906}},shovel={16898613777,{48,48
},{820,306}},share={16898613777,{48,48},{514,771}},['wallet-cards']={16898613869,{48,48},{918,196}},[
'square-arrow-out-down-right']={16898613777,{48,48},{306,918}},grip={16898613509,{48,48},{869,257}},['monitor-speaker']=
{16898613613,{48,48},{869,355}},save={16898613699,{48,48},{918,453}},['cloud-snow']={16898613044,{48,48},{98,869}},[
'file-question']={16898613353,{48,48},{869,98}},['arrow-big-up-dash']={16898612629,{48,48},{967,257}},coffee={
16898613044,{48,48},{967,514}},['image-down']={16898613509,{48,48},{820,404}},['beer-off']={16898612819,{48,48},{771,257
}},['file-bar-chart']={16898613353,{48,48},{820,563}},['bar-chart-2']={16898612629,{48,48},{967,710}},[
'lock-keyhole-open']={16898613509,{48,48},{820,906}},['chevrons-down-up']={16898612819,{48,48},{661,967}},[
'clipboard-plus']={16898613044,{48,48},{820,98}},['monitor-up']={16898613613,{48,48},{771,453}},['list-end']={
16898613509,{48,48},{918,710}},['square-radical']={16898613777,{48,48},{196,869}},play={16898613699,{48,48},{918,257}},[
'chevrons-right']={16898612819,{48,48},{967,710}},['file-badge-2']={16898613353,{48,48},{306,820}},[
'message-square-reply']={16898613613,{48,48},{918,257}},['corner-down-right']={16898613044,{48,48},{710,820}},phone={
16898613699,{48,48},{0,869}},['arrow-left-to-line']={16898612629,{48,48},{147,869}},['lamp-wall-down']={16898613509,{48,
48},{967,563}},['link-2']={16898613509,{48,48},{967,404}},['repeat']={16898613699,{48,48},{820,710}},[
'ellipsis-vertical']={16898613353,{48,48},{820,0}},snail={16898613777,{48,48},{820,612}},['paint-bucket']={16898613613,{
48,48},{196,918}},['square-parking']={16898613777,{48,48},{771,759}},['align-horizontal-justify-end']={16898612629,{48,
48},{869,514}},lasso={16898613509,{48,48},{918,147}},['align-vertical-distribute-end']={16898612629,{48,48},{147,771}},
soup={16898613777,{48,48},{612,820}},airplay={16898612629,{48,48},{771,49}},['layout-dashboard']={16898613509,{48,48},{
967,355}},['heading-1']={16898613509,{48,48},{0,918}},['circle-x']={16898613044,{48,48},{820,306}},['monitor-x']={
16898613613,{48,48},{453,771}},['octagon-pause']={16898613613,{48,48},{869,453}},['library-square']={16898613509,{48,48}
,{771,808}},['square-pen']={16898613777,{48,48},{710,820}},['heart-pulse']={16898613509,{48,48},{771,661}},[
'database-backup']={16898613044,{48,48},{820,759}},['gantt-chart']={16898613353,{48,48},{869,857}},octagon={16898613613,
{48,48},{404,918}},ticket={16898613869,{48,48},{612,771}},['message-square']={16898613613,{48,48},{355,820}},[
'list-filter']={16898613509,{48,48},{869,759}},['train-front']={16898613869,{48,48},{404,771}},['spray-can']={
16898613777,{48,48},{967,257}},['list-music']={16898613509,{48,48},{771,857}},['utility-pole']={16898613869,{48,48},{196
,869}},['list-plus']={16898613509,{48,48},{661,967}},['screen-share']={16898613699,{48,48},{710,967}},['file-clock']={
16898613353,{48,48},{514,869}},['list-collapse']={16898613509,{48,48},{967,661}},gauge={16898613353,{48,48},{771,955}},
store={16898613777,{48,48},{404,967}},['circle-arrow-down']={16898612819,{48,48},{869,857}},['notebook-pen']={
16898613613,{48,48},{563,967}},['egg-fried']={16898613353,{48,48},{257,771}},['calendar-off']={16898612819,{48,48},{49,
967}},['locate-off']={16898613509,{48,48},{918,808}},['corner-right-up']={16898613044,{48,48},{967,98}},locate={
16898613509,{48,48},{869,857}},['ticket-x']={16898613869,{48,48},{771,612}},['user-round-plus']={16898613869,{48,48},{
404,869}},['panel-left-close']={16898613613,{48,48},{710,918}},['lock-keyhole']={16898613509,{48,48},{771,955}},[
'lock-open']={16898613509,{48,48},{967,808}},['user-round-minus']={16898613869,{48,48},{453,820}},['m-square']={
16898613509,{48,48},{869,955}},magnet={16898613509,{48,48},{967,906}},['message-square-text']={16898613613,{48,48},{820,
355}},['mail-plus']={16898613613,{48,48},{0,771}},['mail-search']={16898613613,{48,48},{257,771}},move={16898613613,{48,
48},{453,820}},['play-circle']={16898613699,{48,48},{49,869}},['git-commit-vertical']={16898613353,{48,48},{967,906}},
slash={16898613777,{48,48},{918,257}},['map-pin-off']={16898613613,{48,48},{0,820}},aperture={16898612629,{48,48},{771,
661}},['image-plus']={16898613509,{48,48},{404,820}},['message-circle-heart']={16898613613,{48,48},{771,355}},syringe={
16898613777,{48,48},{918,808}},info={16898613509,{48,48},{612,869}},['rows-3']={16898613699,{48,48},{918,661}},check={
16898612819,{48,48},{710,869}},['text-search']={16898613869,{48,48},{869,0}},['square-slash']={16898613777,{48,48},{967,
355}},sandwich={16898613699,{48,48},{918,196}},['settings-2']={16898613777,{48,48},{0,771}},['file-stack']={16898613353,
{48,48},{0,967}},['external-link']={16898613353,{48,48},{257,820}},['ice-cream-2']={16898613509,{48,48},{0,967}},[
'file-archive']={16898613353,{48,48},{869,257}},['signal-high']={16898613777,{48,48},{771,612}},inbox={16898613509,{48,
48},{918,563}},['flip-horizontal-2']={16898613353,{48,48},{355,918}},['traffic-cone']={16898613869,{48,48},{820,355}},[
'file-signature']={16898613353,{48,48},{147,820}},['align-horizontal-space-between']={16898612629,{48,48},{612,771}},[
'message-circle-dashed']={16898613613,{48,48},{820,306}},maximize={16898613613,{48,48},{771,563}},['database-zap']={
16898613044,{48,48},{771,808}},droplets={16898613044,{48,48},{967,857}},['fish-symbol']={16898613353,{48,48},{918,98}},[
'message-circle-off']={16898613613,{48,48},{306,820}},['wheat-off']={16898613869,{48,48},{967,453}},['layout-list']={
16898613509,{48,48},{869,453}},['file-search']={16898613353,{48,48},{196,771}},['download-cloud']={16898613044,{48,48},{
869,857}},['alarm-clock-plus']={16898612629,{48,48},{306,771}},['circle-dollar-sign']={16898613044,{48,48},{257,771}},
usb={16898613869,{48,48},{563,918}},['arrow-up-square']={16898612629,{48,48},{869,196}},['receipt-pound-sterling']={
16898613699,{48,48},{563,918}},scan={16898613699,{48,48},{967,196}},['heading-5']={16898613509,{48,48},{771,404}},undo={
16898613869,{48,48},{404,820}},['file-search-2']={16898613353,{48,48},{771,196}},minimize={16898613613,{48,48},{918,49}}
,['redo-2']={16898613699,{48,48},{49,967}},thermometer={16898613869,{48,48},{869,257}},['filter-x']={16898613353,{48,48}
,{661,820}},['sliders-vertical']={16898613777,{48,48},{771,404}},['boom-box']={16898612819,{48,48},{967,0}},['table-2']=
{16898613777,{48,48},{869,857}},['touchpad-off']={16898613869,{48,48},{98,820}},['diamond-percent']={16898613044,{48,48}
,{918,196}},brain={16898612819,{48,48},{967,257}},microwave={16898613613,{48,48},{661,771}},['arrow-down-left-square']={
16898612629,{48,48},{306,918}},['user-round-cog']={16898613869,{48,48},{820,453}},['octagon-x']={16898613613,{48,48},{
453,869}},languages={16898613509,{48,48},{710,820}},['file-json-2']={16898613353,{48,48},{820,355}},['alarm-clock-check'
]={16898612629,{48,48},{0,820}},guitar={16898613509,{48,48},{771,355}},anchor={16898612629,{48,48},{306,869}},[
'text-cursor']={16898613869,{48,48},{563,771}},['search-code']={16898613699,{48,48},{820,906}},['square-parking-off']={
16898613777,{48,48},{820,710}},['notebook-text']={16898613613,{48,48},{918,147}},['arrow-right-to-line']={16898612629,{
48,48},{820,453}},['ticket-minus']={16898613869,{48,48},{306,820}},['tally-4']={16898613869,{48,48},{771,257}},heading={
16898613509,{48,48},{355,820}},wallpaper={16898613869,{48,48},{967,404}},['door-open']={16898613044,{48,48},{967,759}},[
'arrow-down-circle']={16898612629,{48,48},{453,771}},['monitor-play']={16898613613,{48,48},{967,257}},['key-square']={
16898613509,{48,48},{918,355}},['monitor-off']={16898613613,{48,48},{49,918}},['pocket-knife']={16898613699,{48,48},{918
,514}},['book-copy']={16898612819,{48,48},{563,820}},['panel-left-inactive']={16898613613,{48,48},{967,196}},[
'car-front']={16898612819,{48,48},{563,967}},['file-video']={16898613353,{48,48},{355,869}},['reply-all']={16898613699,{
48,48},{661,869}},['cloud-moon-rain']={16898613044,{48,48},{869,98}},['zoom-out']={16898613869,{48,48},{967,906}},[
'search-slash']={16898613699,{48,48},{771,955}},['notepad-text-dashed']={16898613613,{48,48},{196,869}},['circle-alert']
={16898612819,{48,48},{918,808}},briefcase={16898612819,{48,48},{771,453}},['list-start']={16898613509,{48,48},{196,967}
},['more-vertical']={16898613613,{48,48},{967,514}},['a-large-small']={16898612629,{48,48},{771,257}},tractor={
16898613869,{48,48},{869,306}},waves={16898613869,{48,48},{820,808}},['folder-cog']={16898613353,{48,48},{869,196}},[
'code-2']={16898613044,{48,48},{453,771}},['clock-5']={16898613044,{48,48},{306,869}},vote={16898613869,{48,48},{612,967
}},['shield-question']={16898613777,{48,48},{563,771}},['arrow-right-from-line']={16898612629,{48,48},{967,306}},[
'flame-kindling']={16898613353,{48,48},{49,967}},['square-power']={16898613777,{48,48},{869,196}},['circle-help']={
16898613044,{48,48},{820,257}},['bring-to-front']={16898612819,{48,48},{453,771}},['move-right']={16898613613,{48,48},{
49,967}},figma={16898613353,{48,48},{0,869}},['bell-plus']={16898612819,{48,48},{49,771}},sailboat={16898613699,{48,48},
{612,967}},['hard-drive-upload']={16898613509,{48,48},{869,49}},['pie-chart']={16898613699,{48,48},{869,514}},meh={
16898613613,{48,48},{820,49}},['mail-warning']={16898613613,{48,48},{771,514}},['music-3']={16898613613,{48,48},{355,918
}},['pause-circle']={16898613613,{48,48},{967,955}},['panels-right-bottom']={16898613613,{48,48},{771,955}},['file-edit'
]={16898613353,{48,48},{49,869}},redo={16898613699,{48,48},{918,355}},['file-lock']={16898613353,{48,48},{918,514}},[
'square-user']={16898613777,{48,48},{967,612}},['circle-fading-plus']={16898613044,{48,48},{49,771}},workflow={
16898613869,{48,48},{967,759}},['undo-dot']={16898613869,{48,48},{453,771}},target={16898613869,{48,48},{514,771}},
tablets={16898613777,{48,48},{869,955}},radar={16898613699,{48,48},{820,404}},drama={16898613044,{48,48},{967,808}},[
'signal-medium']={16898613777,{48,48},{563,820}},baseline={16898612629,{48,48},{869,857}},martini={16898613613,{48,48},{
257,820}},contrast={16898613044,{48,48},{918,355}},pickaxe={16898613699,{48,48},{355,771}},['square-divide']={
16898613777,{48,48},{967,306}},['chevron-left-circle']={16898612819,{48,48},{918,453}},['book-check']={16898612819,{48,
48},{612,771}},['scan-barcode']={16898613699,{48,48},{918,710}},['book-lock']={16898612819,{48,48},{98,820}},[
'panel-right-inactive']={16898613613,{48,48},{918,759}},refrigerator={16898613699,{48,48},{355,918}},['divide-circle']={
16898613044,{48,48},{967,196}},['package-plus']={16898613613,{48,48},{661,918}},['mic-2']={16898613613,{48,48},{257,918}
},['hop-off']={16898613509,{48,48},{771,196}},warehouse={16898613869,{48,48},{967,661}},['plus-square']={16898613699,{48
,48},{306,869}},['square-arrow-out-up-left']={16898613777,{48,48},{257,967}},['save-all']={16898613699,{48,48},{967,404}
},candy={16898612819,{48,48},{771,759}},['iteration-ccw']={16898613509,{48,48},{918,98}},['corner-left-down']={
16898613044,{48,48},{661,869}},paintbrush={16898613613,{48,48},{918,453}},['cloud-lightning']={16898613044,{48,48},{918,
49}},['circle-slash-2']={16898613044,{48,48},{771,98}},['layers-3']={16898613509,{48,48},{147,918}},['credit-card']={
16898613044,{48,48},{98,967}},['ear-off']={16898613044,{48,48},{918,955}},['git-commit-horizontal']={16898613353,{48,48}
,{869,955}},['panel-bottom']={16898613613,{48,48},{771,857}},['square-code']={16898613777,{48,48},{820,196}},[
'panel-bottom-open']={16898613613,{48,48},{820,808}},['kanban-square-dashed']={16898613509,{48,48},{147,869}},[
'circle-pause']={16898613044,{48,48},{771,563}},['panel-top-close']={16898613613,{48,48},{771,906}},ambulance={
16898612629,{48,48},{771,404}},['trending-up']={16898613869,{48,48},{514,918}},['bookmark-x']={16898612819,{48,48},{563,
869}},['clock-9']={16898613044,{48,48},{820,612}},pen={16898613699,{48,48},{771,49}},['smartphone-nfc']={16898613777,{48
,48},{306,869}},['candy-cane']={16898612819,{48,48},{869,661}},unlink={16898613869,{48,48},{869,612}},['parking-meter']=
{16898613613,{48,48},{918,906}},['gamepad-2']={16898613353,{48,48},{710,967}},['user-round-search']={16898613869,{48,48}
,{355,918}},['parking-square']={16898613613,{48,48},{967,906}},['paw-print']={16898613699,{48,48},{771,257}},[
'arrow-down-right-square']={16898612629,{48,48},{869,612}},['square-split-vertical']={16898613777,{48,48},{869,453}},[
'circle-off']={16898613044,{48,48},{306,771}},dessert={16898613044,{48,48},{612,967}},eclipse={16898613353,{48,48},{771,
257}},squirrel={16898613777,{48,48},{771,808}},['percent-circle']={16898613699,{48,48},{306,771}},cylinder={16898613044,
{48,48},{869,710}},['badge-japanese-yen']={16898612629,{48,48},{453,918}},['circle-divide']={16898613044,{48,48},{771,
257}},['receipt-text']={16898613699,{48,48},{918,98}},['square-pi']={16898613777,{48,48},{612,918}},[
'align-center-horizontal']={16898612629,{48,48},{98,771}},['phone-off']={16898613699,{48,48},{98,771}},['pi-square']={
16898613699,{48,48},{869,257}},['file-output']={16898613353,{48,48},{661,771}},['disc-album']={16898613044,{48,48},{710,
918}},['percent-square']={16898613699,{48,48},{820,514}},clapperboard={16898613044,{48,48},{257,869}},captions={
16898612819,{48,48},{612,918}},['wallet-minimal']={16898613869,{48,48},{196,918}},layers={16898613509,{48,48},{98,967}},
['umbrella-off']={16898613869,{48,48},{918,306}},['badge-alert']={16898612629,{48,48},{661,918}},[
'arrow-down-left-from-circle']={16898612629,{48,48},{355,869}},['folder-pen']={16898613353,{48,48},{710,869}},cross={
16898613044,{48,48},{869,453}},['alarm-check']={16898612629,{48,48},{49,771}},['chevron-right']={16898612819,{48,48},{
869,759}},pill={16898613699,{48,48},{563,820}},['square-arrow-down-left']={16898613777,{48,48},{820,404}},['share-2']={
16898613777,{48,48},{771,514}},['arrow-up-from-dot']={16898612629,{48,48},{869,661}},['pin-off']={16898613699,{48,48},{
514,869}},['align-vertical-justify-start']={16898612629,{48,48},{918,257}},combine={16898613044,{48,48},{612,869}},[
'tv-2']={16898613869,{48,48},{147,820}},mountain={16898613613,{48,48},{869,612}},cast={16898612819,{48,48},{869,453}},[
'indent-increase']={16898613509,{48,48},{820,661}},currency={16898613044,{48,48},{918,661}},['shield-ban']={16898613777,
{48,48},{0,820}},['message-circle-reply']={16898613613,{48,48},{820,563}},['corner-left-up']={16898613044,{48,48},{612,
918}},['triangle-right']={16898613869,{48,48},{918,49}},['folder-clock']={16898613353,{48,48},{967,98}},link={
16898613509,{48,48},{918,453}},['pound-sterling']={16898613699,{48,48},{514,918}},type={16898613869,{48,48},{967,257}},
webhook={16898613869,{48,48},{967,196}},barcode={16898612629,{48,48},{918,808}},['shopping-bag']={16898613777,{48,48},{
49,820}},bed={16898612819,{48,48},{771,0}},['panel-right-open']={16898613613,{48,48},{869,808}},['pointer-off']={
16898613699,{48,48},{771,661}},turtle={16898613869,{48,48},{196,771}},camera={16898612819,{48,48},{967,563}},scissors={
16898613699,{48,48},{820,857}},['user-minus-2']={16898613869,{48,48},{98,918}},['git-pull-request']={16898613509,{48,48}
,{49,771}},['bluetooth-searching']={16898612819,{48,48},{820,306}},['arrow-up-to-line']={16898612629,{48,48},{196,869}},
drill={16898613044,{48,48},{869,906}},['file-check-2']={16898613353,{48,48},{612,771}},['badge-percent']={16898612629,{
48,48},{967,661}},shuffle={16898613777,{48,48},{257,869}},radiation={16898613699,{48,48},{771,453}},radical={16898613699
,{48,48},{453,771}},microscope={16898613613,{48,48},{771,661}},['message-circle-x']={16898613613,{48,48},{612,771}},box=
{16898612819,{48,48},{771,196}},['align-left']={16898612629,{48,48},{514,869}},['switch-camera']={16898613777,{48,48},{
771,906}},['file-heart']={16898613353,{48,48},{0,918}},cat={16898612819,{48,48},{404,918}},space={16898613777,{48,48},{
563,869}},['rectangle-vertical']={16898613699,{48,48},{147,869}},['clipboard-signature']={16898613044,{48,48},{771,147}}
,['arrow-up-circle']={16898612629,{48,48},{967,563}},['corner-up-left']={16898613044,{48,48},{918,147}},['clock-6']={
16898613044,{48,48},{257,918}},['candlestick-chart']={16898612819,{48,48},{918,612}},['key-round']={16898613509,{48,48},
{967,306}},headphones={16898613509,{48,48},{306,869}},tv={16898613869,{48,48},{98,869}},['book-minus']={16898612819,{48,
48},{0,918}},['bar-chart-horizontal-big']={16898612629,{48,48},{771,906}},rss={16898613699,{48,48},{771,808}},[
'user-round-x']={16898613869,{48,48},{306,967}},highlighter={16898613509,{48,48},{918,49}},['rocking-chair']={
16898613699,{48,48},{869,196}},['square-arrow-out-down-left']={16898613777,{48,48},{355,869}},music={16898613613,{48,48}
,{967,563}},handshake={16898613509,{48,48},{514,869}},['check-circle']={16898612819,{48,48},{869,710}},tornado={
16898613869,{48,48},{771,147}},['copy-plus']={16898613044,{48,48},{355,918}},['folder-git']={16898613353,{48,48},{918,
404}},['triangle-alert']={16898613869,{48,48},{967,0}},shrink={16898613777,{48,48},{355,771}},sofa={16898613777,{48,48},
{661,771}},['school-2']={16898613699,{48,48},{967,453}},['search-check']={16898613699,{48,48},{869,857}},crop={
16898613044,{48,48},{918,404}},['columns-2']={16898613044,{48,48},{820,661}},['mouse-pointer-square']={16898613613,{48,
48},{661,820}},['flask-conical-off']={16898613353,{48,48},{820,453}},milestone={16898613613,{48,48},{612,820}},['wand-2'
]={16898613869,{48,48},{918,453}},['square-dot']={16898613777,{48,48},{918,355}},['badge-minus']={16898612629,{48,48},{
404,967}},['cloud-fog']={16898613044,{48,48},{514,918}},['milk-off']={16898613613,{48,48},{563,869}},bone={16898612819,{
48,48},{869,514}},['percent-diamond']={16898613699,{48,48},{257,820}},['package-check']={16898613613,{48,48},{820,759}},
['chevron-first']={16898612819,{48,48},{147,967}},pencil={16898613699,{48,48},{820,257}},['shield-minus']={16898613777,{
48,48},{257,820}},['list-x']={16898613509,{48,48},{918,759}},['stretch-horizontal']={16898613777,{48,48},{967,661}},[
'panel-left-open']={16898613613,{48,48},{196,967}},['corner-up-right']={16898613044,{48,48},{869,196}},['repeat-2']={
16898613699,{48,48},{869,661}},pin={16898613699,{48,48},{918,0}},['mail-question']={16898613613,{48,48},{771,257}},gift=
{16898613353,{48,48},{820,955}},['badge-indian-rupee']={16898612629,{48,48},{967,404}},smartphone={16898613777,{48,48},{
257,918}},['redo-dot']={16898613699,{48,48},{967,306}},['users-round']={16898613869,{48,48},{563,967}},[
'align-start-horizontal']={16898612629,{48,48},{869,49}},['message-square-warning']={16898613613,{48,48},{771,404}},[
'file-plus']={16898613353,{48,48},{918,49}},['git-pull-request-arrow']={16898613509,{48,48},{257,771}},webcam={
16898613869,{48,48},{710,918}},['arrow-down-to-dot']={16898612629,{48,48},{710,771}},['bell-dot']={16898612819,{48,48},{
771,514}},['folder-down']={16898613353,{48,48},{147,918}},church={16898612819,{48,48},{771,906}},['square-play']={
16898613777,{48,48},{967,98}},['badge-x']={16898612629,{48,48},{710,918}},server={16898613777,{48,48},{771,0}},[
'phone-forwarded']={16898613699,{48,48},{869,0}},diamond={16898613044,{48,48},{196,918}},blinds={16898612819,{48,48},{98
,771}},['user-square']={16898613869,{48,48},{820,710}},package={16898613613,{48,48},{918,196}},['alarm-clock-off']={
16898612629,{48,48},{771,306}},['table-cells-merge']={16898613777,{48,48},{820,906}},['helping-hand']={16898613509,{48,
48},{514,918}},recycle={16898613699,{48,48},{98,918}},['mountain-snow']={16898613613,{48,48},{918,563}},luggage={
16898613509,{48,48},{918,906}},['divide-square']={16898613044,{48,48},{196,967}},['bot-message-square']={16898612819,{48
,48},{918,49}},['phone-outgoing']={16898613699,{48,48},{49,820}},['smartphone-charging']={16898613777,{48,48},{355,820}}
,['panel-left']={16898613613,{48,48},{967,453}},['train-track']={16898613869,{48,48},{355,820}},['bookmark-minus']={
16898612819,{48,48},{661,771}},['tablet-smartphone']={16898613777,{48,48},{967,857}},['fire-extinguisher']={16898613353,
{48,48},{514,967}},sigma={16898613777,{48,48},{820,563}},['shield-half']={16898613777,{48,48},{306,771}},terminal={
16898613869,{48,48},{820,257}},shapes={16898613777,{48,48},{257,771}},['bell-ring']={16898612819,{48,48},{0,820}},[
'tower-control']={16898613869,{48,48},{0,918}},['arrow-down-1-0']={16898612629,{48,48},{820,404}},users={16898613869,{48
,48},{967,98}},scroll={16898613699,{48,48},{918,808}},['arrow-left-right']={16898612629,{48,48},{820,196}},[
'lightbulb-off']={16898613509,{48,48},{967,147}},['panels-top-left']={16898613613,{48,48},{967,808}},beaker={16898612629
,{48,48},{918,906}},['message-square-share']={16898613613,{48,48},{869,306}},annoyed={16898612629,{48,48},{918,514}},[
'test-tube']={16898613869,{48,48},{257,820}},['user-circle']={16898613869,{48,48},{820,196}},['cooking-pot']={
16898613044,{48,48},{820,453}},['between-horizontal-start']={16898612819,{48,48},{306,771}},fullscreen={16898613353,{48,
48},{967,453}},['circuit-board']={16898613044,{48,48},{355,771}},['grid-3x3']={16898613509,{48,48},{98,771}},[
'mail-open']={16898613613,{48,48},{771,0}},['square-function']={16898613777,{48,48},{820,453}},[
'arrow-up-left-from-circle']={16898612629,{48,48},{771,759}},variable={16898613869,{48,48},{147,918}},[
'arrow-up-right-square']={16898612629,{48,48},{967,98}},['pen-line']={16898613699,{48,48},{771,514}}},['256px']={[
'align-vertical-distribute-center']={16898613509,{256,256},{514,0}},['chevron-down']={16898617411,{256,256},{514,257}},[
'list-restart']={16898674572,{256,256},{257,257}},['table-cells-split']={16898787819,{256,256},{514,0}},gavel={
16898672166,{256,256},{514,257}},['dna-off']={16898669271,{256,256},{514,514}},['refresh-ccw-dot']={16898733036,{256,256
},{257,514}},bean={16898615374,{256,256},{257,0}},['arrow-up-right-from-circle']={16898614410,{256,256},{514,257}},[
'table-columns-split']={16898787819,{256,256},{257,257}},bolt={16898615799,{256,256},{0,514}},heater={16898673271,{256,
256},{257,0}},feather={16898669897,{256,256},{0,514}},['align-horizontal-distribute-center']={16898613044,{256,256},{514
,514}},['align-center']={16898613044,{256,256},{0,514}},['grip-vertical']={16898672700,{256,256},{514,0}},[
'person-standing']={16898731539,{256,256},{257,257}},['badge-swiss-franc']={16898615022,{256,256},{514,0}},[
'between-horizontal-end']={16898615428,{256,256},{514,257}},['rotate-cw']={16898733415,{256,256},{514,0}},framer={
16898671684,{256,256},{514,514}},['bus-front']={16898616879,{256,256},{0,514}},['shield-ellipsis']={16898734564,{256,256
},{514,0}},['file-lock-2']={16898670241,{256,256},{0,0}},['between-vertical-end']={16898615428,{256,256},{514,514}},[
'globe-lock']={16898672599,{256,256},{514,0}},tags={16898788033,{256,256},{514,0}},['concierge-bell']={16898619347,{256,
256},{257,0}},['user-square']={16898790047,{256,256},{514,257}},['arrow-left-square']={16898614166,{256,256},{257,257}},
['file-down']={16898670072,{256,256},{514,514}},['picture-in-picture']={16898731683,{256,256},{514,514}},[
'messages-square']={16898728402,{256,256},{257,514}},['touchpad-off']={16898788908,{256,256},{257,0}},['user-round-cog']
={16898789825,{256,256},{257,514}},['chevron-up-circle']={16898617509,{256,256},{514,257}},['server-crash']={16898734242
,{256,256},{514,514}},['heading-3']={16898672954,{256,256},{257,514}},squircle={16898736597,{256,256},{0,514}},[
'wifi-off']={16898790996,{256,256},{257,514}},['sun-medium']={16898736967,{256,256},{514,257}},['message-square']={
16898728402,{256,256},{514,257}},['cloud-download']={16898618763,{256,256},{0,257}},['sigma-square']={16898734792,{256,
256},{257,257}},['folder-plus']={16898671463,{256,256},{257,0}},['hard-drive-download']={16898672829,{256,256},{257,514}
},['scatter-chart']={16898733817,{256,256},{257,257}},pointer={16898732061,{256,256},{514,514}},['circle-alert']={
16898617705,{256,256},{514,0}},['chevrons-up-down']={16898617626,{256,256},{514,257}},['iteration-cw']={16898673616,{256
,256},{0,0}},['rail-symbol']={16898732665,{256,256},{0,514}},['message-circle-more']={16898675752,{256,256},{0,257}},
parentheses={16898731166,{256,256},{257,514}},['book-up-2']={16898616524,{256,256},{0,0}},flame={16898670919,{256,256},{
0,257}},['chevrons-up']={16898617626,{256,256},{257,514}},['chevron-right-square']={16898617509,{256,256},{257,257}},[
'square-mouse-pointer']={16898736237,{256,256},{257,0}},superscript={16898787671,{256,256},{514,0}},tag={16898788033,{
256,256},{0,257}},['file-warning']={16898670620,{256,256},{0,257}},hexagon={16898673271,{256,256},{257,257}},[
'navigation-2-off']={16898730065,{256,256},{257,0}},['eye-off']={16898669772,{256,256},{514,514}},['arrows-up-from-line'
]={16898614574,{256,256},{0,514}},['square-gantt-chart']={16898736072,{256,256},{257,257}},['square-chevron-left']={
16898735845,{256,256},{257,0}},scaling={16898733674,{256,256},{0,514}},['inspection-panel']={16898673523,{256,256},{0,
514}},['arrow-left-from-line']={16898614166,{256,256},{0,257}},['signal-medium']={16898734792,{256,256},{514,514}},[
'ticket-percent']={16898788660,{256,256},{257,514}},['arrow-right-square']={16898614275,{256,256},{257,0}},[
'calendar-clock']={16898616953,{256,256},{0,514}},x={16898791349,{256,256},{257,0}},voicemail={16898790439,{256,256},{
514,514}},presentation={16898732262,{256,256},{257,514}},['tree-palm']={16898789012,{256,256},{0,514}},badge={
16898615022,{256,256},{0,514}},['captions-off']={16898617146,{256,256},{514,514}},['align-vertical-justify-center']={
16898613509,{256,256},{514,257}},theater={16898788479,{256,256},{514,514}},tent={16898788248,{256,256},{257,257}},[
'repeat-1']={16898733146,{256,256},{0,514}},stethoscope={16898736776,{256,256},{257,257}},['screen-share-off']={
16898734065,{256,256},{0,257}},['arrow-big-up']={16898613777,{256,256},{514,514}},['volume-x']={16898790615,{256,256},{0
,257}},['mouse-pointer-click']={16898729337,{256,256},{0,514}},['square-m']={16898736072,{256,256},{257,514}},[
'hard-hat']={16898672954,{256,256},{257,0}},['package-minus']={16898730417,{256,256},{257,514}},['iteration-ccw']={
16898673523,{256,256},{514,514}},pipette={16898731819,{256,256},{257,514}},['flip-horizontal']={16898671019,{256,256},{0
,0}},['alert-circle']={16898613044,{256,256},{0,0}},unplug={16898789644,{256,256},{0,0}},['badge-cent']={16898614755,{
256,256},{514,514}},['check-square-2']={16898617325,{256,256},{514,514}},['monitor-check']={16898728878,{256,256},{257,
257}},trello={16898789012,{256,256},{514,514}},['paintbrush-2']={16898730641,{256,256},{514,257}},[
'bar-chart-horizontal']={16898615143,{256,256},{514,257}},['book-open-text']={16898616322,{256,256},{257,257}},[
'parking-meter']={16898731301,{256,256},{257,0}},cat={16898617325,{256,256},{514,0}},['heart-handshake']={16898673115,{
256,256},{514,257}},trees={16898789012,{256,256},{257,514}},ham={16898672700,{256,256},{257,514}},text={16898788479,{256
,256},{257,514}},['circle-pause']={16898617944,{256,256},{0,514}},['chevron-up-square']={16898617509,{256,256},{257,514}
},rat={16898732665,{256,256},{257,514}},['separator-horizontal']={16898734242,{256,256},{0,514}},ambulance={16898613613,
{256,256},{0,257}},['signal-zero']={16898734905,{256,256},{0,0}},citrus={16898618228,{256,256},{0,0}},['phone-missed']={
16898731539,{256,256},{514,514}},['calendar-off']={16898617053,{256,256},{0,257}},['battery-medium']={16898615240,{256,
256},{0,514}},['square-minus']={16898736237,{256,256},{0,0}},hotel={16898673358,{256,256},{0,257}},['folder-output']={
16898671263,{256,256},{514,514}},['ice-cream']={16898673358,{256,256},{257,514}},menu={16898675673,{256,256},{514,257}},
['arrow-up-left-square']={16898614410,{256,256},{514,0}},['image-down']={16898673358,{256,256},{514,514}},terminal={
16898788248,{256,256},{514,257}},angry={16898613613,{256,256},{514,257}},outdent={16898730417,{256,256},{257,257}},[
'circle-dot-dashed']={16898617884,{256,256},{514,0}},speech={16898735455,{256,256},{257,0}},['cake-slice']={16898616953,
{256,256},{0,0}},['git-graph']={16898672316,{256,256},{514,514}},armchair={16898613777,{256,256},{0,0}},['qr-code']={
16898732504,{256,256},{257,257}},copy={16898619423,{256,256},{257,514}},goal={16898672599,{256,256},{0,514}},[
'trending-down']={16898789153,{256,256},{0,0}},['creative-commons']={16898668482,{256,256},{257,0}},nfc={16898730065,{
256,256},{257,514}},pickaxe={16898731683,{256,256},{514,257}},car={16898617249,{256,256},{514,0}},['notebook-tabs']={
16898730298,{256,256},{0,0}},ear={16898669689,{256,256},{0,257}},videotape={16898790439,{256,256},{514,257}},['sun-moon'
]={16898736967,{256,256},{257,514}},calendar={16898617146,{256,256},{0,0}},['minus-circle']={16898728878,{256,256},{257,
0}},['arrow-down-left-from-circle']={16898613869,{256,256},{0,514}},gift={16898672316,{256,256},{0,0}},[
'message-square-heart']={16898675863,{256,256},{0,514}},['rectangle-ellipsis']={16898733036,{256,256},{0,0}},[
'badge-plus']={16898615022,{256,256},{0,0}},['indian-rupee']={16898673523,{256,256},{0,257}},['monitor-dot']={
16898728878,{256,256},{0,514}},delete={16898668755,{256,256},{514,257}},['clipboard-pen-line']={16898618228,{256,256},{
514,514}},['folder-search']={16898671463,{256,256},{257,257}},['utensils-crossed']={16898790259,{256,256},{257,257}},[
'arrow-up']={16898614574,{256,256},{257,257}},['arrow-up-from-dot']={16898614410,{256,256},{0,0}},['flask-round']={
16898670919,{256,256},{257,514}},pause={16898731301,{256,256},{257,514}},shrub={16898734792,{256,256},{0,257}},flag={
16898670919,{256,256},{0,0}},underline={16898789303,{256,256},{514,257}},['align-horizontal-distribute-end']={
16898613353,{256,256},{0,0}},newspaper={16898730065,{256,256},{514,257}},table={16898787819,{256,256},{257,514}},[
'move-vertical']={16898729752,{256,256},{257,257}},['file-pen-line']={16898670241,{256,256},{514,257}},[
'badge-russian-ruble']={16898615022,{256,256},{0,257}},radius={16898732665,{256,256},{257,257}},['loader-2']={
16898674684,{256,256},{0,257}},pilcrow={16898731819,{256,256},{514,0}},['corner-left-up']={16898668288,{256,256},{257,
257}},spade={16898735175,{256,256},{514,257}},['folder-cog']={16898671139,{256,256},{514,0}},['flip-vertical']={
16898671019,{256,256},{0,257}},['square-arrow-down']={16898735593,{256,256},{257,257}},['circle-plus']={16898617944,{256
,256},{514,514}},view={16898790439,{256,256},{257,514}},cctv={16898617325,{256,256},{257,257}},['more-horizontal']={
16898729337,{256,256},{0,0}},rows={16898733534,{256,256},{257,0}},['pause-octagon']={16898731301,{256,256},{514,257}},[
'circle-arrow-left']={16898617705,{256,256},{0,514}},volume={16898790615,{256,256},{514,0}},facebook={16898669897,{256,
256},{257,0}},['octagon-alert']={16898730298,{256,256},{257,514}},['panel-bottom-dashed']={16898730821,{256,256},{0,257}
},['book-a']={16898615799,{256,256},{514,514}},['align-end-vertical']={16898613044,{256,256},{257,514}},['user-x-2']={
16898790047,{256,256},{257,514}},chrome={16898617626,{256,256},{514,514}},['receipt-japanese-yen']={16898732855,{256,256
},{514,0}},rabbit={16898732504,{256,256},{514,257}},['scissors-square']={16898734065,{256,256},{0,0}},['check-square']={
16898617411,{256,256},{0,0}},['train-front-tunnel']={16898788908,{256,256},{257,514}},['panel-left-dashed']={16898730821
,{256,256},{257,514}},['dice-4']={16898669042,{256,256},{0,514}},['message-circle-x']={16898675752,{256,256},{514,514}},
['folder-x']={16898671684,{256,256},{0,0}},['message-circle-warning']={16898675752,{256,256},{257,514}},map={16898675359
,{256,256},{0,514}},move={16898729752,{256,256},{0,514}},['arrow-up-left']={16898614410,{256,256},{257,257}},award={
16898614755,{256,256},{0,257}},['arrow-down-wide-narrow']={16898614020,{256,256},{257,514}},['unfold-horizontal']={
16898789451,{256,256},{257,0}},['area-chart']={16898613699,{256,256},{514,514}},['music-4']={16898729752,{256,256},{514,
514}},['shield-x']={16898734664,{256,256},{0,0}},['plane-landing']={16898731919,{256,256},{0,0}},['disc-3']={16898669271
,{256,256},{0,257}},['columns-4']={16898619182,{256,256},{514,0}},['archive-x']={16898613699,{256,256},{514,257}},[
'square-dashed-kanban']={16898735845,{256,256},{257,514}},['mouse-pointer-2']={16898729337,{256,256},{257,257}},[
'shield-off']={16898734564,{256,256},{514,257}},compass={16898619182,{256,256},{257,514}},vegan={16898790439,{256,256},{
0,0}},['message-circle-plus']={16898675752,{256,256},{257,257}},['stop-circle']={16898736776,{256,256},{257,514}},nut={
16898730298,{256,256},{514,257}},search={16898734242,{256,256},{257,0}},files={16898670620,{256,256},{514,257}},[
'send-to-back']={16898734242,{256,256},{514,0}},['alarm-clock']={16898612819,{256,256},{257,257}},['shopping-basket']={
16898734664,{256,256},{514,257}},send={16898734242,{256,256},{257,257}},['chevron-left-square']={16898617509,{256,256},{
257,0}},['terminal-square']={16898788248,{256,256},{0,514}},['square-arrow-out-down-left']={16898735593,{256,256},{514,
257}},['skip-back']={16898734905,{256,256},{0,514}},['zoom-in']={16898791349,{256,256},{0,514}},['file-scan']={
16898670367,{256,256},{514,0}},['message-square-dashed']={16898675863,{256,256},{0,257}},trophy={16898789153,{256,256},{
0,514}},umbrella={16898789303,{256,256},{0,514}},touchpad={16898788908,{256,256},{0,257}},['clipboard-copy']={
16898618228,{256,256},{514,0}},['map-pin-off']={16898675359,{256,256},{0,257}},headset={16898673115,{256,256},{257,257}}
,['circle-chevron-up']={16898617803,{256,256},{514,514}},['align-vertical-space-between']={16898613613,{256,256},{257,0}
},['lamp-desk']={16898673794,{256,256},{514,0}},['circle-arrow-up']={16898617803,{256,256},{0,257}},zap={16898791349,{
256,256},{257,257}},['triangle-alert']={16898789153,{256,256},{0,257}},['swiss-franc']={16898787671,{256,256},{0,514}},[
'move-left']={16898729572,{256,256},{514,514}},['chevron-up']={16898617509,{256,256},{514,514}},instagram={16898673523,{
256,256},{514,257}},['pen-tool']={16898731419,{256,256},{514,0}},['pencil-ruler']={16898731419,{256,256},{514,257}},dna=
{16898669433,{256,256},{0,0}},['arrow-big-down-dash']={16898613777,{256,256},{257,0}},['clipboard-edit']={16898618228,{
256,256},{257,257}},mic={16898728659,{256,256},{0,257}},['folder-search-2']={16898671463,{256,256},{514,0}},gitlab={
16898672450,{256,256},{514,514}},['rotate-3d']={16898733317,{256,256},{514,514}},['spell-check']={16898735455,{256,256},
{514,0}},popcorn={16898732262,{256,256},{0,0}},blocks={16898615570,{256,256},{514,514}},['washing-machine']={16898790791
,{256,256},{0,514}},['badge-minus']={16898614945,{256,256},{257,514}},['cloud-sun']={16898618899,{256,256},{0,514}},
circle={16898618049,{256,256},{257,514}},['shield-alert']={16898734564,{256,256},{0,0}},rainbow={16898732665,{256,256},{
514,257}},['separator-vertical']={16898734242,{256,256},{514,257}},ampersands={16898613613,{256,256},{257,257}},[
'user-search']={16898790047,{256,256},{257,257}},fence={16898669897,{256,256},{514,257}},['square-user-round']={
16898736597,{256,256},{257,0}},sunrise={16898787671,{256,256},{257,0}},strikethrough={16898736967,{256,256},{0,257}},[
'calendar-days']={16898616953,{256,256},{514,257}},['dollar-sign']={16898669433,{256,256},{514,0}},puzzle={16898732504,{
256,256},{0,257}},['list-minus']={16898674572,{256,256},{0,0}},['sun-dim']={16898736967,{256,256},{0,514}},upload={
16898789644,{256,256},{0,257}},['app-window-mac']={16898613699,{256,256},{0,257}},ellipsis={16898669772,{256,256},{257,0
}},['copy-check']={16898619423,{256,256},{0,257}},history={16898673271,{256,256},{514,257}},satellite={16898733674,{256,
256},{0,0}},['bookmark-plus']={16898616524,{256,256},{257,514}},['folder-key']={16898671263,{256,256},{514,0}},[
'lamp-ceiling']={16898673794,{256,256},{0,257}},['circle-power']={16898618049,{256,256},{0,0}},hourglass={16898673358,{
256,256},{514,0}},['folder-git']={16898671139,{256,256},{514,514}},bomb={16898615799,{256,256},{514,257}},['layers-2']={
16898673999,{256,256},{514,514}},['battery-full']={16898615240,{256,256},{514,0}},['user-minus']={16898789825,{256,256},
{514,0}},['x-octagon']={16898791187,{256,256},{514,514}},['folder-tree']={16898671463,{256,256},{257,514}},command={
16898619182,{256,256},{514,257}},regex={16898733146,{256,256},{514,0}},hand={16898672829,{256,256},{0,514}},[
'chevrons-down']={16898617626,{256,256},{257,0}},['bluetooth-off']={16898615799,{256,256},{257,0}},['music-2']={
16898729752,{256,256},{514,257}},book={16898616524,{256,256},{257,257}},hammer={16898672700,{256,256},{514,514}},[
'circle-minus']={16898617944,{256,256},{257,0}},['audio-waveform']={16898614755,{256,256},{257,0}},['moon-star']={
16898729141,{256,256},{257,514}},['arrow-down-narrow-wide']={16898613869,{256,256},{514,514}},sparkle={16898735175,{256,
256},{257,514}},wand={16898790791,{256,256},{514,0}},['calendar-minus-2']={16898617053,{256,256},{0,0}},['copy-minus']={
16898619423,{256,256},{514,0}},['folder-input']={16898671263,{256,256},{257,0}},['book-image']={16898616080,{256,256},{
257,514}},shirt={16898734664,{256,256},{257,257}},['server-off']={16898734421,{256,256},{0,0}},['move-up']={16898729752,
{256,256},{514,0}},['plug-2']={16898731919,{256,256},{514,257}},radio={16898732665,{256,256},{514,0}},brackets={
16898616650,{256,256},{514,514}},['calendar-heart']={16898616953,{256,256},{514,514}},['list-ordered']={16898674572,{256
,256},{0,257}},['mic-off']={16898728659,{256,256},{0,0}},['arrow-big-left']={16898613777,{256,256},{257,257}},[
'square-split-horizontal']={16898736398,{256,256},{514,257}},clover={16898619015,{256,256},{0,0}},['sun-snow']={
16898736967,{256,256},{514,514}},['user-2']={16898789644,{256,256},{257,257}},['help-circle']={16898673271,{256,256},{0,
257}},['clock-2']={16898618583,{256,256},{257,0}},['calendar-fold']={16898616953,{256,256},{257,514}},['fish-off']={
16898670775,{256,256},{514,0}},baby={16898614755,{256,256},{0,514}},leaf={16898674337,{256,256},{0,0}},['fold-vertical']
={16898671019,{256,256},{257,514}},hop={16898673358,{256,256},{0,0}},['phone-incoming']={16898731539,{256,256},{257,514}
},cigarette={16898617705,{256,256},{0,257}},minus={16898728878,{256,256},{514,0}},['smile-plus']={16898735040,{256,256},
{514,514}},['folder-edit']={16898671139,{256,256},{514,257}},['star-off']={16898736776,{256,256},{0,0}},[
'git-pull-request-closed']={16898672450,{256,256},{0,257}},['badge-check']={16898614945,{256,256},{0,0}},['test-tube-2']
={16898788248,{256,256},{257,514}},['kanban-square']={16898673616,{256,256},{257,257}},['plug-zap']={16898731919,{256,
256},{514,514}},['heading-4']={16898672954,{256,256},{514,514}},['git-pull-request-create']={16898672450,{256,256},{257,
257}},['replace-all']={16898733146,{256,256},{514,514}},['receipt-swiss-franc']={16898732855,{256,256},{514,257}},[
'square-dashed-bottom-code']={16898735845,{256,256},{0,514}},['clock-7']={16898618583,{256,256},{514,257}},['scan-text']
={16898733817,{256,256},{0,257}},['shower-head']={16898734792,{256,256},{0,0}},['equal-not']={16898669772,{256,256},{0,
257}},['sliders-horizontal']={16898735040,{256,256},{0,257}},['ticket-slash']={16898788789,{256,256},{0,0}},ruler={
16898733534,{256,256},{514,0}},['circle-user-round']={16898618049,{256,256},{257,257}},['list-filter']={16898674482,{256
,256},{514,514}},['alarm-minus']={16898612819,{256,256},{0,514}},['egg-off']={16898669689,{256,256},{257,514}},cog={
16898619015,{256,256},{514,514}},dog={16898669433,{256,256},{0,257}},swords={16898787671,{256,256},{514,514}},[
'panel-right-dashed']={16898731024,{256,256},{514,0}},['ship-wheel']={16898734664,{256,256},{0,257}},bot={16898616650,{
256,256},{514,0}},['trash-2']={16898789012,{256,256},{0,257}},['chevron-down-square']={16898617411,{256,256},{0,514}},[
'panel-left-open']={16898731024,{256,256},{0,0}},['file-symlink']={16898670469,{256,256},{257,0}},['clipboard-paste']={
16898618228,{256,256},{257,514}},['chevron-last']={16898617411,{256,256},{514,514}},['book-heart']={16898616080,{256,256
},{514,257}},['circle-parking']={16898617944,{256,256},{257,257}},['panel-left']={16898731024,{256,256},{257,0}},[
'message-circle-off']={16898675752,{256,256},{514,0}},speaker={16898735455,{256,256},{0,0}},timer={16898788789,{256,256}
,{0,514}},forward={16898671684,{256,256},{514,257}},['file-up']={16898670469,{256,256},{514,257}},[
'between-vertical-start']={16898615570,{256,256},{0,0}},database={16898668755,{256,256},{0,514}},['panel-right']={
16898731024,{256,256},{514,257}},['log-out']={16898674825,{256,256},{257,257}},['git-branch-plus']={16898672316,{256,256
},{257,0}},['shield-half']={16898734564,{256,256},{257,257}},['square-dot']={16898736072,{256,256},{257,0}},[
'arrow-right-circle']={16898614166,{256,256},{257,514}},['table-rows-split']={16898787819,{256,256},{514,257}},watch={
16898790791,{256,256},{514,257}},['cloud-upload']={16898618899,{256,256},{514,257}},['screen-share']={16898734065,{256,
256},{514,0}},drumstick={16898669562,{256,256},{514,514}},['list-checks']={16898674482,{256,256},{0,514}},bug={
16898616879,{256,256},{0,257}},['circle-chevron-left']={16898617803,{256,256},{514,257}},['arrow-down']={16898614166,{
256,256},{0,0}},['arrow-up-down']={16898614275,{256,256},{514,514}},['folder-dot']={16898671139,{256,256},{257,257}},[
'whole-word']={16898790996,{256,256},{514,257}},monitor={16898729141,{256,256},{514,257}},['flag-off']={16898670775,{256
,256},{514,257}},['align-right']={16898613509,{256,256},{0,0}},['circle-stop']={16898618049,{256,256},{514,0}},infinity=
{16898673523,{256,256},{514,0}},['arrow-big-down']={16898613777,{256,256},{0,257}},['circle-parking-off']={16898617944,{
256,256},{514,0}},['calendar-x-2']={16898617053,{256,256},{257,514}},['user-plus']={16898789825,{256,256},{0,514}},[
'move-diagonal-2']={16898729572,{256,256},{0,257}},['gallery-horizontal-end']={16898672004,{256,256},{257,257}},[
'panel-top-dashed']={16898731024,{256,256},{514,514}},['tram-front']={16898789012,{256,256},{257,0}},podcast={
16898732061,{256,256},{514,257}},['audio-lines']={16898614755,{256,256},{0,0}},['flip-vertical-2']={16898671019,{256,256
},{257,0}},github={16898672450,{256,256},{257,514}},['rows-2']={16898733415,{256,256},{257,514}},printer={16898732262,{
256,256},{514,514}},['megaphone-off']={16898675673,{256,256},{257,0}},['file-bar-chart-2']={16898669984,{256,256},{514,
257}},['arrow-big-right']={16898613777,{256,256},{514,257}},['file-clock']={16898670072,{256,256},{0,257}},['toy-brick']
={16898788908,{256,256},{257,257}},['square-chevron-down']={16898735845,{256,256},{0,0}},smartphone={16898735040,{256,
256},{257,514}},drill={16898669562,{256,256},{257,257}},['app-window']={16898613699,{256,256},{514,0}},['shield-check']=
{16898734564,{256,256},{0,257}},['hand-metal']={16898672829,{256,256},{514,0}},['x-circle']={16898791187,{256,256},{257,
514}},['spell-check-2']={16898735455,{256,256},{0,257}},['minus-square']={16898728878,{256,256},{0,257}},['box-select']=
{16898616650,{256,256},{257,257}},['list-plus']={16898674572,{256,256},{514,0}},waypoints={16898790791,{256,256},{514,
514}},['ice-cream-cone']={16898673358,{256,256},{514,257}},['copy-slash']={16898619423,{256,256},{0,514}},wind={
16898791187,{256,256},{0,0}},['layout-panel-left']={16898674182,{256,256},{0,514}},pill={16898731819,{256,256},{257,257}
},grip={16898672700,{256,256},{257,257}},['square-x']={16898736597,{256,256},{514,0}},italic={16898673523,{256,256},{257
,514}},['step-forward']={16898736776,{256,256},{514,0}},['a-arrow-down']={16898612629,{256,256},{0,0}},container={
16898619347,{256,256},{257,514}},sticker={16898736776,{256,256},{0,514}},['parking-circle-off']={16898731166,{256,256},{
514,514}},import={16898673447,{256,256},{514,257}},bird={16898615570,{256,256},{257,257}},['square-terminal']={
16898736597,{256,256},{0,0}},gem={16898672166,{256,256},{257,514}},beef={16898615374,{256,256},{0,514}},['ticket-x']={
16898788789,{256,256},{257,0}},['timer-reset']={16898788789,{256,256},{257,257}},['monitor-stop']={16898729141,{256,256}
,{514,0}},smile={16898735175,{256,256},{0,0}},['signpost-big']={16898734905,{256,256},{0,257}},cloudy={16898618899,{256,
256},{514,514}},['square-percent']={16898736237,{256,256},{0,514}},['navigation-off']={16898730065,{256,256},{514,0}},[
'arrow-left']={16898614166,{256,256},{514,257}},['car-taxi-front']={16898617249,{256,256},{0,257}},laugh={16898673999,{
256,256},{257,514}},['x-square']={16898791349,{256,256},{0,0}},['step-back']={16898736776,{256,256},{0,257}},equal={
16898669772,{256,256},{514,0}},megaphone={16898675673,{256,256},{0,257}},['chevron-left']={16898617509,{256,256},{0,257}
},egg={16898669689,{256,256},{514,514}},['video-off']={16898790439,{256,256},{257,257}},['japanese-yen']={16898673616,{
256,256},{257,0}},library={16898674337,{256,256},{257,257}},['file-terminal']={16898670469,{256,256},{0,257}},[
'circle-chevron-down']={16898617803,{256,256},{0,514}},['bell-off']={16898615428,{256,256},{0,257}},['square-library']={
16898736072,{256,256},{514,257}},salad={16898733534,{256,256},{514,257}},['tally-2']={16898788033,{256,256},{0,514}},
sheet={16898734421,{256,256},{257,514}},['circle-check-big']={16898617803,{256,256},{514,0}},['map-pinned']={16898675359
,{256,256},{257,257}},['corner-down-left']={16898668288,{256,256},{257,0}},dribbble={16898669562,{256,256},{514,0}},[
'pilcrow-square']={16898731819,{256,256},{0,257}},['lamp-wall-up']={16898673794,{256,256},{514,257}},['book-dashed']={
16898616080,{256,256},{514,0}},bluetooth={16898615799,{256,256},{514,0}},['tree-pine']={16898789012,{256,256},{514,257}}
,['receipt-indian-rupee']={16898732855,{256,256},{0,257}},['check-circle-2']={16898617325,{256,256},{514,257}},[
'flask-conical']={16898670919,{256,256},{514,257}},['package-search']={16898730641,{256,256},{257,0}},columns={
16898619182,{256,256},{257,257}},['folder-sync']={16898671463,{256,256},{514,257}},fingerprint={16898670775,{256,256},{
257,0}},['arrow-up-narrow-wide']={16898614410,{256,256},{0,514}},frame={16898671684,{256,256},{257,514}},['clock-12']={
16898618583,{256,256},{0,0}},images={16898673447,{256,256},{0,514}},lollipop={16898674825,{256,256},{0,514}},[
'folder-root']={16898671463,{256,256},{0,257}},['arrow-left-circle']={16898614166,{256,256},{257,0}},['lamp-floor']={
16898673794,{256,256},{257,257}},image={16898673447,{256,256},{257,257}},['badge-euro']={16898614945,{256,256},{0,257}},
bike={16898615570,{256,256},{257,0}},option={16898730417,{256,256},{0,257}},['scroll-text']={16898734065,{256,256},{257,
257}},['toggle-right']={16898788789,{256,256},{257,514}},['ferris-wheel']={16898669897,{256,256},{257,514}},[
'camera-off']={16898617146,{256,256},{257,0}},['function-square']={16898672004,{256,256},{514,0}},group={16898672700,{
256,256},{0,514}},codesandbox={16898619015,{256,256},{514,257}},expand={16898669772,{256,256},{514,257}},['tent-tree']={
16898788248,{256,256},{514,0}},settings={16898734421,{256,256},{514,0}},bitcoin={16898615570,{256,256},{0,514}},[
'thumbs-up']={16898788660,{256,256},{257,257}},['calendar-search']={16898617053,{256,256},{514,257}},['hand-platter']={
16898672829,{256,256},{257,257}},['circle-x']={16898618049,{256,256},{514,257}},['file-diff']={16898670072,{256,256},{
514,257}},['archive-restore']={16898613699,{256,256},{0,514}},['clock-10']={16898618392,{256,256},{257,514}},['dice-1']=
{16898669042,{256,256},{0,257}},['copy-x']={16898619423,{256,256},{514,257}},['folder-open-dot']={16898671263,{256,256},
{514,257}},['axis-3d']={16898614755,{256,256},{257,257}},['arrow-down-1-0']={16898613869,{256,256},{257,0}},[
'clipboard-check']={16898618228,{256,256},{0,257}},['file-x']={16898670620,{256,256},{257,257}},diff={16898669271,{256,
256},{0,0}},dot={16898669433,{256,256},{257,514}},castle={16898617325,{256,256},{0,257}},['power-circle']={16898732262,{
256,256},{514,0}},['fast-forward']={16898669897,{256,256},{257,257}},['mail-minus']={16898675156,{256,256},{257,0}},[
'file-minus-2']={16898670241,{256,256},{0,257}},paintbrush={16898730641,{256,256},{257,514}},cast={16898617325,{256,256}
,{257,0}},['parking-square-off']={16898731301,{256,256},{0,257}},['clipboard-pen']={16898618392,{256,256},{0,0}},[
'settings-2']={16898734421,{256,256},{0,257}},['alarm-clock-off']={16898612819,{256,256},{0,257}},['ice-cream-2']={
16898673358,{256,256},{257,257}},list={16898674684,{256,256},{257,0}},['file-pie-chart']={16898670241,{256,256},{514,514
}},['square-arrow-right']={16898735664,{256,256},{257,0}},['scissors-square-dashed-bottom']={16898733817,{256,256},{514,
514}},['remove-formatting']={16898733146,{256,256},{257,257}},['bookmark-check']={16898616524,{256,256},{0,514}},
cannabis={16898617146,{256,256},{257,514}},['file-plus-2']={16898670367,{256,256},{0,0}},['bookmark-x']={16898616524,{
256,256},{514,514}},['a-arrow-up']={16898612629,{256,256},{257,0}},['chevron-right-circle']={16898617509,{256,256},{514,
0}},caravan={16898617249,{256,256},{257,257}},['file-text']={16898670469,{256,256},{514,0}},['vibrate-off']={16898790439
,{256,256},{0,257}},['mail-check']={16898675156,{256,256},{0,0}},['square-split-vertical']={16898736398,{256,256},{257,
514}},['file-type-2']={16898670469,{256,256},{257,257}},['file-code']={16898670072,{256,256},{257,257}},['file-volume']=
{16898670620,{256,256},{257,0}},['flag-triangle-left']={16898670775,{256,256},{257,514}},['square-equal']={16898736072,{
256,256},{0,257}},['scan-barcode']={16898733674,{256,256},{514,257}},['cassette-tape']={16898617325,{256,256},{0,0}},[
'battery-low']={16898615240,{256,256},{257,257}},['utility-pole']={16898790259,{256,256},{514,257}},folder={16898671684,
{256,256},{257,0}},signpost={16898734905,{256,256},{514,0}},['file-edit']={16898670171,{256,256},{0,0}},['globe-2']={
16898672599,{256,256},{0,257}},landmark={16898673999,{256,256},{0,0}},['fish-symbol']={16898670775,{256,256},{257,257}},
['form-input']={16898671684,{256,256},{0,514}},loader={16898674684,{256,256},{257,257}},bold={16898615799,{256,256},{257
,257}},['dice-2']={16898669042,{256,256},{514,0}},['file-type']={16898670469,{256,256},{0,514}},['book-user']={
16898616524,{256,256},{0,257}},beer={16898615374,{256,256},{257,514}},['gantt-chart-square']={16898672166,{256,256},{0,
257}},ghost={16898672166,{256,256},{514,514}},globe={16898672599,{256,256},{257,257}},['satellite-dish']={16898733534,{
256,256},{514,514}},binary={16898615570,{256,256},{0,257}},['move-diagonal']={16898729572,{256,256},{514,0}},[
'table-cells-merge']={16898787819,{256,256},{0,257}},['door-closed']={16898669433,{256,256},{0,514}},['image-minus']={
16898673447,{256,256},{0,0}},utensils={16898790259,{256,256},{0,514}},['paw-print']={16898731301,{256,256},{514,514}},[
'bar-chart-4']={16898615143,{256,256},{514,0}},['book-x']={16898616524,{256,256},{514,0}},['panel-bottom-close']={
16898730821,{256,256},{257,0}},['hand-heart']={16898672829,{256,256},{257,0}},['file-code-2']={16898670072,{256,256},{
514,0}},['move-down-left']={16898729572,{256,256},{257,257}},indent={16898673523,{256,256},{257,0}},joystick={
16898673616,{256,256},{0,257}},keyboard={16898673794,{256,256},{257,0}},['toggle-left']={16898788789,{256,256},{514,257}
},skull={16898734905,{256,256},{257,514}},['route-off']={16898733415,{256,256},{257,257}},['dice-6']={16898669042,{256,
256},{257,514}},lightbulb={16898674337,{256,256},{514,514}},key={16898673616,{256,256},{514,514}},['clock-11']={
16898618392,{256,256},{514,514}},['list-video']={16898674572,{256,256},{514,514}},['ticket-plus']={16898788660,{256,256}
,{514,514}},['square-dashed-bottom']={16898735845,{256,256},{514,257}},['layout-panel-top']={16898674182,{256,256},{514,
257}},['more-vertical']={16898729337,{256,256},{257,0}},['monitor-pause']={16898728878,{256,256},{514,514}},[
'book-open-check']={16898616322,{256,256},{514,0}},projector={16898732504,{256,256},{0,0}},['lasso-select']={16898673999
,{256,256},{0,514}},maximize={16898675359,{256,256},{514,514}},['text-quote']={16898788479,{256,256},{257,257}},[
'image-up']={16898673447,{256,256},{514,0}},['message-square-quote']={16898728402,{256,256},{0,0}},bus={16898616879,{256
,256},{514,257}},['square-arrow-down-right']={16898735593,{256,256},{514,0}},['bed-single']={16898615374,{256,256},{514,
0}},['list-music']={16898674572,{256,256},{257,0}},['file-spreadsheet']={16898670367,{256,256},{514,514}},['heart-pulse'
]={16898673115,{256,256},{514,514}},['clipboard-list']={16898618228,{256,256},{0,514}},video={16898790439,{256,256},{0,
514}},['contact-round']={16898619347,{256,256},{0,514}},battery={16898615240,{256,256},{257,514}},microscope={
16898728659,{256,256},{514,0}},['message-circle-question']={16898675752,{256,256},{0,514}},['file-badge']={16898669984,{
256,256},{0,514}},['battery-warning']={16898615240,{256,256},{514,257}},['git-pull-request']={16898672450,{256,256},{514
,257}},['arrow-down-from-line']={16898613869,{256,256},{257,257}},briefcase={16898616757,{256,256},{514,257}},biohazard=
{16898615570,{256,256},{514,0}},moon={16898729141,{256,256},{514,514}},['heading-6']={16898673115,{256,256},{257,0}},[
'scale-3d']={16898733674,{256,256},{514,0}},['chevron-down-circle']={16898617411,{256,256},{257,257}},['mail-x']={
16898675156,{256,256},{257,514}},['square-dashed-mouse-pointer']={16898735845,{256,256},{514,514}},['user-cog']={
16898789825,{256,256},{257,0}},['lock-open']={16898674825,{256,256},{257,0}},['mouse-pointer-square-dashed']={
16898729337,{256,256},{514,257}},pizza={16898731819,{256,256},{514,514}},['pc-case']={16898731419,{256,256},{0,0}},[
'arrow-up-wide-narrow']={16898614574,{256,256},{0,257}},['mouse-pointer']={16898729337,{256,256},{514,514}},['clock-5']=
{16898618583,{256,256},{257,257}},dices={16898669042,{256,256},{514,514}},['rotate-ccw']={16898733415,{256,256},{257,0}}
,['align-horizontal-justify-center']={16898613353,{256,256},{0,257}},mouse={16898729572,{256,256},{0,0}},antenna={
16898613613,{256,256},{514,514}},['memory-stick']={16898675673,{256,256},{257,257}},['scan-eye']={16898733674,{256,256},
{257,514}},['bean-off']={16898615374,{256,256},{0,0}},['square-check']={16898735664,{256,256},{514,514}},unlock={
16898789451,{256,256},{514,514}},highlighter={16898673271,{256,256},{0,514}},['loader-circle']={16898674684,{256,256},{
514,0}},['hard-drive-upload']={16898672829,{256,256},{514,514}},['gallery-vertical-end']={16898672004,{256,256},{257,514
}},['menu-square']={16898675673,{256,256},{0,514}},['hand-coins']={16898672829,{256,256},{0,0}},['notepad-text']={
16898730298,{256,256},{257,257}},orbit={16898730417,{256,256},{514,0}},['package-open']={16898730417,{256,256},{514,514}
},clock={16898618763,{256,256},{0,0}},['file-pen']={16898670241,{256,256},{257,514}},['git-compare-arrows']={16898672316
,{256,256},{0,514}},['cloud-sun-rain']={16898618899,{256,256},{257,257}},['align-horizontal-justify-start']={16898613353
,{256,256},{257,257}},['grid-2x2']={16898672700,{256,256},{0,0}},percent={16898731539,{256,256},{514,0}},vibrate={
16898790439,{256,256},{514,0}},['calendar-plus']={16898617053,{256,256},{257,257}},brain={16898616757,{256,256},{0,257}}
,['arrow-down-z-a']={16898614020,{256,256},{514,514}},bath={16898615240,{256,256},{257,0}},['panel-right-close']={
16898731024,{256,256},{0,257}},['unlink-2']={16898789451,{256,256},{0,514}},paperclip={16898731166,{256,256},{514,257}},
['parking-circle']={16898731301,{256,256},{0,0}},['folder-check']={16898671139,{256,256},{0,0}},['parking-square']={
16898731301,{256,256},{514,0}},['book-key']={16898616080,{256,256},{514,514}},ribbon={16898733317,{256,256},{257,257}},
microwave={16898728659,{256,256},{257,257}},['air-vent']={16898612629,{256,256},{514,257}},['library-big']={16898674337,
{256,256},{0,257}},['file-json']={16898670171,{256,256},{0,514}},['folder-open']={16898671263,{256,256},{257,514}},[
'monitor-off']={16898728878,{256,256},{257,514}},['square-scissors']={16898736398,{256,256},{514,0}},['move-up-left']={
16898729752,{256,256},{257,0}},brush={16898616757,{256,256},{514,514}},['folder-heart']={16898671263,{256,256},{0,0}},
hash={16898672954,{256,256},{0,257}},['arrow-up-1-0']={16898614275,{256,256},{0,514}},['arrow-right']={16898614275,{256,
256},{514,0}},['arrow-up-a-z']={16898614275,{256,256},{514,257}},['badge-x']={16898615022,{256,256},{257,257}},[
'panel-bottom-inactive']={16898730821,{256,256},{514,0}},['file-video-2']={16898670469,{256,256},{257,514}},[
'phone-call']={16898731539,{256,256},{0,514}},construction={16898619347,{256,256},{514,0}},['swatch-book']={16898787671,
{256,256},{257,257}},['receipt-cent']={16898732855,{256,256},{0,0}},['badge-pound-sterling']={16898615022,{256,256},{257
,0}},['folder-archive']={16898671019,{256,256},{514,514}},['folder-symlink']={16898671463,{256,256},{0,514}},[
'columns-3']={16898619182,{256,256},{0,257}},ban={16898615022,{256,256},{257,514}},['message-square-x']={16898728402,{
256,256},{0,514}},['paint-roller']={16898730641,{256,256},{0,514}},plug={16898732061,{256,256},{0,0}},gamepad={
16898672166,{256,256},{257,0}},['book-minus']={16898616322,{256,256},{0,257}},popsicle={16898732262,{256,256},{257,0}},[
'building-2']={16898616879,{256,256},{514,0}},['circle-slash-2']={16898618049,{256,256},{257,0}},['rectangle-horizontal'
]={16898733036,{256,256},{257,0}},cake={16898616953,{256,256},{257,0}},['cloud-rain']={16898618899,{256,256},{0,257}},[
'maximize-2']={16898675359,{256,256},{257,514}},['redo-2']={16898733036,{256,256},{257,257}},wrench={16898791187,{256,
256},{514,257}},['repeat-2']={16898733146,{256,256},{514,257}},codepen={16898619015,{256,256},{0,514}},reply={
16898733317,{256,256},{0,257}},['flag-triangle-right']={16898670775,{256,256},{514,514}},['rotate-ccw-square']={
16898733415,{256,256},{0,0}},['scan-search']={16898733817,{256,256},{257,0}},bell={16898615428,{256,256},{0,514}},[
'grid-3x3']={16898672700,{256,256},{257,0}},save={16898733674,{256,256},{0,257}},['music-3']={16898729752,{256,256},{257
,514}},focus={16898671019,{256,256},{0,514}},['user-check']={16898789644,{256,256},{514,257}},proportions={16898732504,{
256,256},{257,0}},['alert-octagon']={16898613044,{256,256},{257,0}},plane={16898731919,{256,256},{0,257}},['webhook-off'
]={16898790996,{256,256},{257,0}},carrot={16898617249,{256,256},{0,514}},['square-arrow-left']={16898735593,{256,256},{0
,514}},['file-cog']={16898670072,{256,256},{0,514}},heart={16898673271,{256,256},{0,0}},['scan-face']={16898733674,{256,
256},{514,514}},['folder-down']={16898671139,{256,256},{0,514}},['layout-template']={16898674182,{256,256},{257,514}},
mailbox={16898675359,{256,256},{0,0}},home={16898673271,{256,256},{257,514}},['traffic-cone']={16898788908,{256,256},{
514,257}},scissors={16898734065,{256,256},{257,0}},split={16898735455,{256,256},{257,514}},twitter={16898789303,{256,256
},{0,257}},['locate-off']={16898674684,{256,256},{514,257}},forklift={16898671684,{256,256},{257,257}},[
'square-arrow-out-up-left']={16898735593,{256,256},{514,514}},component={16898619182,{256,256},{514,514}},[
'panels-left-bottom']={16898731166,{256,256},{514,0}},['message-square-diff']={16898675863,{256,256},{514,0}},[
'book-marked']={16898616322,{256,256},{257,0}},['alarm-plus']={16898612819,{256,256},{514,257}},['bluetooth-connected']=
{16898615799,{256,256},{0,0}},unlink={16898789451,{256,256},{514,257}},signal={16898734905,{256,256},{257,0}},slack={
16898734905,{256,256},{514,514}},['file-volume-2']={16898670620,{256,256},{0,0}},['pound-sterling']={16898732262,{256,
256},{0,257}},power={16898732262,{256,256},{514,257}},['skip-forward']={16898734905,{256,256},{514,257}},['m-square']={
16898674825,{256,256},{257,514}},['git-merge']={16898672450,{256,256},{0,0}},['file-box']={16898669984,{256,256},{514,
514}},['align-justify']={16898613353,{256,256},{257,514}},['paint-bucket']={16898730641,{256,256},{257,257}},wallpaper={
16898790791,{256,256},{0,0}},filter={16898670775,{256,256},{0,0}},glasses={16898672599,{256,256},{257,0}},['piggy-bank']
={16898731819,{256,256},{257,0}},['square-play']={16898736237,{256,256},{514,514}},shell={16898734421,{256,256},{514,514
}},['cloud-off']={16898618899,{256,256},{0,0}},['check-check']={16898617325,{256,256},{0,514}},activity={16898612629,{
256,256},{0,514}},axe={16898614755,{256,256},{514,0}},['plane-takeoff']={16898731919,{256,256},{257,0}},snowflake={
16898735175,{256,256},{0,257}},['cloud-rain-wind']={16898618899,{256,256},{257,0}},['square-plus']={16898736398,{256,256
},{0,0}},['dice-5']={16898669042,{256,256},{514,257}},['search-slash']={16898734065,{256,256},{514,514}},['file-axis-3d'
]={16898669984,{256,256},{514,0}},['receipt-euro']={16898732855,{256,256},{257,0}},['square-radical']={16898736398,{256,
256},{0,257}},['cloud-drizzle']={16898618763,{256,256},{514,0}},['bug-play']={16898616879,{256,256},{257,0}},[
'align-vertical-distribute-start']={16898613509,{256,256},{0,514}},layout={16898674182,{256,256},{514,514}},[
'square-stack']={16898736398,{256,256},{514,514}},['tally-5']={16898788033,{256,256},{514,514}},squirrel={16898736597,{
256,256},{514,257}},['pen-square']={16898731419,{256,256},{0,257}},['folder-lock']={16898671263,{256,256},{257,257}},[
'circle-divide']={16898617884,{256,256},{257,0}},['case-sensitive']={16898617249,{256,256},{257,514}},sunset={
16898787671,{256,256},{0,257}},linkedin={16898674482,{256,256},{257,257}},['life-buoy']={16898674337,{256,256},{0,514}},
['circle-play']={16898617944,{256,256},{257,514}},['tally-4']={16898788033,{256,256},{257,514}},['volume-2']={
16898790615,{256,256},{257,0}},['battery-charging']={16898615240,{256,256},{0,257}},['russian-ruble']={16898733534,{256,
256},{257,257}},['wallet-minimal']={16898790615,{256,256},{257,514}},['earth-lock']={16898669689,{256,256},{514,0}},
footprints={16898671684,{256,256},{514,0}},['text-cursor-input']={16898788479,{256,256},{0,257}},building={16898616879,{
256,256},{257,257}},['lock-keyhole-open']={16898674684,{256,256},{514,514}},twitch={16898789303,{256,256},{257,0}},[
'thermometer-sun']={16898788660,{256,256},{257,0}},['switch-camera']={16898787671,{256,256},{514,257}},club={16898619015
,{256,256},{257,0}},['shield-plus']={16898734564,{256,256},{257,514}},['alarm-check']={16898612629,{256,256},{514,514}},
['bell-minus']={16898615428,{256,256},{257,0}},['log-in']={16898674825,{256,256},{514,0}},['bot-message-square']={
16898616650,{256,256},{0,257}},drum={16898669562,{256,256},{257,514}},['arrow-up-z-a']={16898614574,{256,256},{514,0}},
sun={16898787671,{256,256},{0,0}},['layers-3']={16898674182,{256,256},{0,0}},['zoom-out']={16898791349,{256,256},{514,
257}},['file-key']={16898670171,{256,256},{257,514}},tractor={16898788908,{256,256},{0,514}},['school-2']={16898733817,{
256,256},{0,514}},['scissors-line-dashed']={16898733817,{256,256},{257,514}},['text-select']={16898788479,{256,256},{514
,257}},['file-search']={16898670367,{256,256},{0,514}},['unfold-vertical']={16898789451,{256,256},{0,257}},[
'ticket-check']={16898788660,{256,256},{0,514}},pyramid={16898732504,{256,256},{514,0}},['hard-drive']={16898672954,{256
,256},{0,0}},['user-cog-2']={16898789825,{256,256},{0,0}},['refresh-cw-off']={16898733146,{256,256},{0,0}},[
'external-link']={16898669772,{256,256},{257,514}},['picture-in-picture-2']={16898731683,{256,256},{257,514}},[
'file-x-2']={16898670620,{256,256},{514,0}},['flower-2']={16898671019,{256,256},{514,0}},['calendar-x']={16898617053,{
256,256},{514,514}},['user-round-check']={16898789825,{256,256},{514,257}},['user-round']={16898790047,{256,256},{514,0}
},['link-2-off']={16898674482,{256,256},{257,0}},['keyboard-music']={16898673794,{256,256},{0,0}},['star-half']={
16898736597,{256,256},{514,514}},['user-x']={16898790047,{256,256},{514,514}},['code-xml']={16898619015,{256,256},{514,0
}},['trending-up']={16898789153,{256,256},{257,0}},mails={16898675359,{256,256},{257,0}},['brain-cog']={16898616757,{256
,256},{257,0}},tablet={16898788033,{256,256},{0,0}},['users-round']={16898790259,{256,256},{0,257}},pi={16898731683,{256
,256},{257,257}},trash={16898789012,{256,256},{514,0}},dock={16898669433,{256,256},{257,0}},['hdmi-port']={16898672954,{
256,256},{257,257}},braces={16898616650,{256,256},{257,514}},['case-upper']={16898617249,{256,256},{514,514}},['move-3d'
]={16898729572,{256,256},{257,0}},wallet={16898790615,{256,256},{514,514}},croissant={16898668482,{256,256},{514,0}},[
'monitor-speaker']={16898729141,{256,256},{0,257}},waves={16898790791,{256,256},{257,514}},barcode={16898615143,{256,256
},{514,514}},lock={16898674825,{256,256},{0,257}},['wheat-off']={16898790996,{256,256},{257,257}},bed={16898615374,{256,
256},{257,257}},quote={16898732504,{256,256},{0,514}},divide={16898669271,{256,256},{257,514}},grape={16898672599,{256,
256},{514,514}},['play-square']={16898731919,{256,256},{257,257}},['party-popper']={16898731301,{256,256},{257,257}},[
'file-video']={16898670469,{256,256},{514,514}},university={16898789451,{256,256},{257,257}},['user-circle-2']={
16898789644,{256,256},{257,514}},truck={16898789153,{256,256},{514,257}},box={16898616650,{256,256},{0,514}},[
'calendar-range']={16898617053,{256,256},{0,514}},subscript={16898736967,{256,256},{514,0}},['zap-off']={16898791349,{
256,256},{514,0}},['square-check-big']={16898735664,{256,256},{257,514}},['wand-sparkles']={16898790791,{256,256},{0,257
}},['square-chevron-up']={16898735845,{256,256},{514,0}},['circle-ellipsis']={16898617884,{256,256},{0,514}},[
'laptop-minimal']={16898673999,{256,256},{514,0}},['radio-receiver']={16898732665,{256,256},{257,0}},sofa={16898735175,{
256,256},{514,0}},['square-asterisk']={16898735664,{256,256},{0,514}},wine={16898791187,{256,256},{0,257}},cookie={
16898619423,{256,256},{0,0}},['message-square-more']={16898675863,{256,256},{514,257}},clapperboard={16898618228,{256,
256},{257,0}},euro={16898669772,{256,256},{0,514}},['dice-3']={16898669042,{256,256},{257,257}},['heart-off']={
16898673115,{256,256},{257,514}},['clipboard-minus']={16898618228,{256,256},{514,257}},info={16898673523,{256,256},{257,
257}},['move-horizontal']={16898729572,{256,256},{257,514}},['file-sliders']={16898670367,{256,256},{257,514}},frown={
16898672004,{256,256},{0,0}},['cloud-hail']={16898618763,{256,256},{0,514}},['cup-soda']={16898668755,{256,256},{0,0}},[
'cable-car']={16898616879,{256,256},{257,514}},['lock-keyhole']={16898674825,{256,256},{0,0}},sword={16898787671,{256,
256},{257,514}},play={16898731919,{256,256},{0,514}},['laptop-2']={16898673999,{256,256},{0,257}},earth={16898669689,{
256,256},{257,257}},slice={16898735040,{256,256},{257,0}},['land-plot']={16898673794,{256,256},{514,514}},milk={
16898728659,{256,256},{257,514}},['circle-user']={16898618049,{256,256},{0,514}},['align-left']={16898613353,{256,256},{
514,514}},['circle-slash']={16898618049,{256,256},{0,257}},contact={16898619347,{256,256},{514,257}},['rotate-cw-square'
]={16898733415,{256,256},{0,257}},atom={16898614574,{256,256},{514,514}},['package-x']={16898730641,{256,256},{0,257}},[
'bed-double']={16898615374,{256,256},{0,257}},anchor={16898613613,{256,256},{0,514}},['circle-dot']={16898617884,{256,
256},{257,257}},['git-commit-horizontal']={16898672316,{256,256},{514,0}},['git-commit-vertical']={16898672316,{256,256}
,{257,257}},['message-circle-code']={16898675673,{256,256},{514,514}},['folder-git-2']={16898671139,{256,256},{257,514}}
,['message-square-code']={16898675863,{256,256},{257,0}},['mail-plus']={16898675156,{256,256},{514,0}},[
'diamond-percent']={16898669042,{256,256},{0,0}},['message-circle-heart']={16898675752,{256,256},{257,0}},[
'arrow-big-left-dash']={16898613777,{256,256},{514,0}},['circle-arrow-out-down-left']={16898617705,{256,256},{514,257}},
dumbbell={16898669689,{256,256},{0,0}},['file-music']={16898670241,{256,256},{257,257}},['alert-triangle']={16898613044,
{256,256},{0,257}},['chevrons-right-left']={16898617626,{256,256},{257,257}},scale={16898733674,{256,256},{257,257}},
eraser={16898669772,{256,256},{257,257}},['flashlight-off']={16898670919,{256,256},{514,0}},['panel-top-open']={
16898731166,{256,256},{257,0}},['cloud-lightning']={16898618763,{256,256},{514,257}},ungroup={16898789451,{256,256},{514
,0}},notebook={16898730298,{256,256},{0,257}},['power-square']={16898732262,{256,256},{0,514}},sprout={16898735593,{256,
256},{0,0}},['square-menu']={16898736072,{256,256},{514,514}},['mic-vocal']={16898728659,{256,256},{257,0}},[
'monitor-smartphone']={16898729141,{256,256},{257,0}},laptop={16898673999,{256,256},{257,257}},['scan-line']={
16898733817,{256,256},{0,0}},['clock-4']={16898618583,{256,256},{514,0}},['square-arrow-up']={16898735664,{256,256},{257
,257}},copyright={16898668288,{256,256},{0,0}},['monitor-up']={16898729141,{256,256},{257,257}},['unlock-keyhole']={
16898789451,{256,256},{257,514}},usb={16898789644,{256,256},{514,0}},rocket={16898733317,{256,256},{0,514}},[
'arrow-down-to-line']={16898614020,{256,256},{0,514}},['book-plus']={16898616322,{256,256},{514,257}},['refresh-ccw']={
16898733036,{256,256},{514,514}},['venetian-mask']={16898790439,{256,256},{257,0}},['calendar-check-2']={16898616953,{
256,256},{514,0}},['arrow-down-square']={16898614020,{256,256},{514,0}},spline={16898735455,{256,256},{257,257}},mail={
16898675156,{256,256},{514,514}},['git-pull-request-create-arrow']={16898672450,{256,256},{514,0}},['library-square']={
16898674337,{256,256},{514,0}},['circle-check']={16898617803,{256,256},{257,257}},['square-arrow-up-right']={16898735664
,{256,256},{514,0}},['book-text']={16898616322,{256,256},{257,514}},user={16898790259,{256,256},{0,0}},['file-key-2']={
16898670171,{256,256},{514,257}},['gallery-horizontal']={16898672004,{256,256},{0,514}},['circle-chevron-right']={
16898617803,{256,256},{257,514}},['timer-off']={16898788789,{256,256},{514,0}},['arrow-big-right-dash']={16898613777,{
256,256},{0,514}},['wallet-2']={16898790615,{256,256},{0,514}},cloud={16898618899,{256,256},{257,514}},triangle={
16898789153,{256,256},{257,257}},backpack={16898614755,{256,256},{514,257}},lamp={16898673794,{256,256},{257,514}},
flower={16898671019,{256,256},{257,257}},youtube={16898791349,{256,256},{0,257}},['upload-cloud']={16898789644,{256,256}
,{257,0}},lasso={16898673999,{256,256},{514,257}},['arrow-down-right']={16898614020,{256,256},{0,257}},sailboat={
16898733534,{256,256},{0,514}},receipt={16898732855,{256,256},{514,514}},['bell-ring']={16898615428,{256,256},{257,257}}
,['heart-crack']={16898673115,{256,256},{0,514}},['tree-deciduous']={16898789012,{256,256},{257,257}},[
'fire-extinguisher']={16898670775,{256,256},{0,257}},['baggage-claim']={16898615022,{256,256},{514,257}},['image-off']={
16898673447,{256,256},{257,0}},['arrow-left-to-line']={16898614166,{256,256},{0,514}},['layout-grid']={16898674182,{256,
256},{514,0}},['pi-square']={16898731683,{256,256},{514,0}},['clock-3']={16898618583,{256,256},{0,257}},[
'square-chevron-right']={16898735845,{256,256},{0,257}},navigation={16898730065,{256,256},{257,257}},['filter-x']={
16898670620,{256,256},{514,514}},['bar-chart-3']={16898615143,{256,256},{0,257}},['map-pin']={16898675359,{256,256},{514
,0}},['arrow-down-right-from-circle']={16898614020,{256,256},{0,0}},['shopping-bag']={16898734664,{256,256},{0,514}},[
'chevron-right']={16898617509,{256,256},{0,514}},['tally-1']={16898788033,{256,256},{257,257}},ampersand={16898613613,{
256,256},{514,0}},['arrow-up-from-line']={16898614410,{256,256},{257,0}},['shopping-cart']={16898734664,{256,256},{257,
514}},['user-minus-2']={16898789825,{256,256},{0,257}},vote={16898790615,{256,256},{257,257}},['alarm-smoke']={
16898612819,{256,256},{257,514}},['file-line-chart']={16898670171,{256,256},{514,514}},['file-input']={16898670171,{256,
256},{514,0}},['clock-8']={16898618583,{256,256},{257,514}},['server-cog']={16898734242,{256,256},{257,514}},[
'cloud-cog']={16898618763,{256,256},{257,0}},blend={16898615570,{256,256},{514,257}},['search-x']={16898734242,{256,256}
,{0,0}},['radio-tower']={16898732665,{256,256},{0,257}},['list-tree']={16898674572,{256,256},{257,514}},droplet={
16898669562,{256,256},{0,514}},['panel-right-open']={16898731024,{256,256},{0,514}},eye={16898669897,{256,256},{0,0}},
siren={16898734905,{256,256},{257,257}},star={16898736776,{256,256},{257,0}},banana={16898615022,{256,256},{514,514}},[
'panel-top']={16898731166,{256,256},{0,257}},donut={16898669433,{256,256},{257,257}},telescope={16898788248,{256,256},{0
,257}},['circle-equal']={16898617884,{256,256},{514,257}},['arrow-up-right']={16898614410,{256,256},{514,514}},
calculator={16898616953,{256,256},{0,257}},magnet={16898674825,{256,256},{514,514}},crown={16898668482,{256,256},{257,
514}},subtitles={16898736967,{256,256},{257,257}},['brick-wall']={16898616757,{256,256},{514,0}},[
'message-circle-dashed']={16898675752,{256,256},{0,0}},['leafy-green']={16898674337,{256,256},{257,0}},[
'message-square-dot']={16898675863,{256,256},{257,257}},['arrow-down-a-z']={16898613869,{256,256},{0,257}},copyleft={
16898619423,{256,256},{514,514}},['monitor-play']={16898729141,{256,256},{0,0}},['text-cursor']={16898788479,{256,256},{
514,0}},['minimize-2']={16898728659,{256,256},{514,514}},disc={16898669271,{256,256},{257,257}},locate={16898674684,{256
,256},{257,514}},cone={16898619347,{256,256},{0,257}},['heading-1']={16898672954,{256,256},{0,514}},['file-image']={
16898670171,{256,256},{0,257}},sparkles={16898735175,{256,256},{514,514}},palette={16898730641,{256,256},{514,514}},[
'user-plus-2']={16898789825,{256,256},{257,257}},['gallery-thumbnails']={16898672004,{256,256},{514,257}},['book-up']={
16898616524,{256,256},{257,0}},cpu={16898668482,{256,256},{0,0}},['split-square-horizontal']={16898735455,{256,256},{0,
514}},['thumbs-down']={16898788660,{256,256},{514,0}},merge={16898675673,{256,256},{257,514}},['circle-dashed']={
16898617884,{256,256},{0,0}},['bar-chart-big']={16898615143,{256,256},{257,257}},['test-tubes']={16898788479,{256,256},{
257,0}},hospital={16898673358,{256,256},{257,0}},haze={16898672954,{256,256},{514,0}},plus={16898732061,{256,256},{514,0
}},['align-vertical-space-around']={16898613613,{256,256},{0,0}},['key-square']={16898673616,{256,256},{257,514}},
palmtree={16898730821,{256,256},{0,0}},['file-audio']={16898669984,{256,256},{0,257}},kanban={16898673616,{256,256},{0,
514}},['sliders-vertical']={16898735040,{256,256},{514,0}},apple={16898613699,{256,256},{257,257}},['wine-off']={
16898791187,{256,256},{257,0}},['check-circle']={16898617325,{256,256},{257,514}},cuboid={16898668482,{256,256},{514,514
}},['square-code']={16898735845,{256,256},{257,257}},['bug-off']={16898616879,{256,256},{0,0}},[
'circle-arrow-out-up-left']={16898617705,{256,256},{514,514}},['corner-right-down']={16898668288,{256,256},{0,514}},[
'plug-zap-2']={16898731919,{256,256},{257,514}},['heading-2']={16898672954,{256,256},{514,257}},['square-activity']={
16898735593,{256,256},{257,0}},['package-plus']={16898730641,{256,256},{0,0}},['cigarette-off']={16898617705,{256,256},{
257,0}},['align-vertical-justify-start']={16898613509,{256,256},{514,514}},['power-off']={16898732262,{256,256},{257,257
}},['undo-2']={16898789303,{256,256},{257,514}},router={16898733415,{256,256},{514,257}},['tower-control']={16898788908,
{256,256},{514,0}},['git-branch']={16898672316,{256,256},{0,257}},shovel={16898734664,{256,256},{514,514}},share={
16898734421,{256,256},{514,257}},['wallet-cards']={16898790615,{256,256},{514,257}},['square-arrow-out-down-right']={
16898735593,{256,256},{257,514}},['circuit-board']={16898618049,{256,256},{514,514}},shield={16898734664,{256,256},{257,
0}},['bar-chart-2']={16898615143,{256,256},{257,0}},['cloud-snow']={16898618899,{256,256},{514,0}},['file-question']={
16898670367,{256,256},{0,257}},['arrow-big-up-dash']={16898613777,{256,256},{257,514}},['folder-closed']={16898671139,{
256,256},{0,257}},['smartphone-nfc']={16898735040,{256,256},{514,257}},network={16898730065,{256,256},{0,514}},[
'file-bar-chart']={16898669984,{256,256},{257,514}},['user-round-x']={16898790047,{256,256},{0,257}},['signal-low']={
16898734792,{256,256},{257,514}},['mail-question']={16898675156,{256,256},{257,257}},['clipboard-plus']={16898618392,{
256,256},{257,0}},['file-minus']={16898670241,{256,256},{514,0}},['list-end']={16898674482,{256,256},{257,514}},torus={
16898788908,{256,256},{0,0}},['arrow-down-left']={16898613869,{256,256},{257,514}},['chevrons-right']={16898617626,{256,
256},{0,514}},['file-badge-2']={16898669984,{256,256},{257,257}},['message-square-reply']={16898728402,{256,256},{257,0}
},['corner-down-right']={16898668288,{256,256},{0,257}},['gauge-circle']={16898672166,{256,256},{257,257}},['users-2']={
16898790259,{256,256},{257,0}},['lamp-wall-down']={16898673794,{256,256},{0,514}},['square-bottom-dashed-scissors']={
16898735664,{256,256},{514,257}},['repeat']={16898733146,{256,256},{257,514}},['ellipsis-vertical']={16898669772,{256,
256},{0,0}},snail={16898735175,{256,256},{257,0}},check={16898617411,{256,256},{257,0}},['square-parking']={16898736237,
{256,256},{514,0}},['align-horizontal-justify-end']={16898613353,{256,256},{514,0}},['mail-search']={16898675156,{256,
256},{0,514}},['align-vertical-distribute-end']={16898613509,{256,256},{257,257}},soup={16898735175,{256,256},{257,257}}
,airplay={16898612629,{256,256},{257,514}},pentagon={16898731419,{256,256},{514,514}},['rocking-chair']={16898733317,{
256,256},{514,257}},['between-horizontal-start']={16898615428,{256,256},{257,514}},['monitor-x']={16898729141,{256,256},
{0,514}},['octagon-pause']={16898730298,{256,256},{514,514}},['square-kanban']={16898736072,{256,256},{0,514}},[
'square-pen']={16898736237,{256,256},{257,257}},['rectangle-vertical']={16898733036,{256,256},{0,257}},[
'panels-right-bottom']={16898731166,{256,256},{257,257}},['gantt-chart']={16898672166,{256,256},{514,0}},octagon={
16898730417,{256,256},{257,0}},ticket={16898788789,{256,256},{0,257}},pocket={16898732061,{256,256},{0,514}},['link-2']=
{16898674482,{256,256},{0,257}},['train-front']={16898788908,{256,256},{514,514}},['spray-can']={16898735455,{256,256},{
514,514}},['arrow-up-0-1']={16898614275,{256,256},{257,257}},album={16898612819,{256,256},{514,514}},replace={
16898733317,{256,256},{0,0}},['move-right']={16898729752,{256,256},{0,0}},['hand-helping']={16898672829,{256,256},{0,257
}},['list-collapse']={16898674482,{256,256},{514,257}},gauge={16898672166,{256,256},{0,514}},store={16898736776,{256,256
},{514,514}},['circle-arrow-down']={16898617705,{256,256},{257,257}},['notebook-pen']={16898730065,{256,256},{514,514}},
['egg-fried']={16898669689,{256,256},{514,257}},ligature={16898674337,{256,256},{514,257}},['sticky-note']={16898736776,
{256,256},{514,257}},['corner-right-up']={16898668288,{256,256},{514,257}},['badge-help']={16898614945,{256,256},{514,0}
},['panel-top-inactive']={16898731166,{256,256},{0,0}},['user-round-plus']={16898790047,{256,256},{0,0}},[
'panel-left-close']={16898730821,{256,256},{514,257}},rewind={16898733317,{256,256},{514,0}},fuel={16898672004,{256,256}
,{257,0}},['divide-circle']={16898669271,{256,256},{0,514}},['square-arrow-out-up-right']={16898735664,{256,256},{0,0}},
['chevrons-down-up']={16898617626,{256,256},{0,0}},['message-square-text']={16898728402,{256,256},{514,0}},[
'user-round-search']={16898790047,{256,256},{257,0}},scan={16898733817,{256,256},{514,0}},['monitor-down']={16898728878,
{256,256},{514,257}},['play-circle']={16898731919,{256,256},{514,0}},['file-digit']={16898670072,{256,256},{257,514}},
slash={16898735040,{256,256},{0,0}},['split-square-vertical']={16898735455,{256,256},{514,257}},aperture={16898613699,{
256,256},{257,0}},['arrow-right-left']={16898614275,{256,256},{0,0}},['helping-hand']={16898673271,{256,256},{514,0}},[
'flask-conical-off']={16898670919,{256,256},{0,514}},['circle-gauge']={16898617884,{256,256},{514,514}},crosshair={
16898668482,{256,256},{514,257}},['move-down-right']={16898729572,{256,256},{0,514}},['text-search']={16898788479,{256,
256},{0,514}},['square-slash']={16898736398,{256,256},{0,514}},sandwich={16898733534,{256,256},{257,514}},factory={
16898669897,{256,256},{0,257}},['chef-hat']={16898617411,{256,256},{0,257}},['arrow-down-to-dot']={16898614020,{256,256}
,{257,257}},['image-plus']={16898673447,{256,256},{0,257}},['file-archive']={16898669984,{256,256},{0,0}},['signal-high'
]={16898734792,{256,256},{514,257}},inbox={16898673447,{256,256},{257,514}},['flip-horizontal-2']={16898670919,{256,256}
,{514,514}},['book-type']={16898616322,{256,256},{514,514}},['file-signature']={16898670367,{256,256},{514,257}},[
'align-horizontal-space-between']={16898613353,{256,256},{514,257}},['bookmark-minus']={16898616524,{256,256},{514,257}}
,['calendar-check']={16898616953,{256,256},{257,257}},['database-zap']={16898668755,{256,256},{257,257}},droplets={
16898669562,{256,256},{514,257}},boxes={16898616650,{256,256},{514,257}},['bell-electric']={16898615428,{256,256},{0,0}}
,['bar-chart']={16898615143,{256,256},{257,514}},['layout-list']={16898674182,{256,256},{257,257}},link={16898674482,{
256,256},{514,0}},['download-cloud']={16898669433,{256,256},{514,514}},['alarm-clock-plus']={16898612819,{256,256},{514,
0}},['circle-dollar-sign']={16898617884,{256,256},{0,257}},['activity-square']={16898612629,{256,256},{257,257}},[
'arrow-up-square']={16898614574,{256,256},{0,0}},['receipt-pound-sterling']={16898732855,{256,256},{257,257}},grab={
16898672599,{256,256},{514,257}},['align-center-horizontal']={16898613044,{256,256},{514,0}},undo={16898789451,{256,256}
,{0,0}},ratio={16898732665,{256,256},{514,514}},minimize={16898728878,{256,256},{0,0}},['user-square-2']={16898790047,{
256,256},{0,514}},heading={16898673115,{256,256},{0,257}},['panel-top-close']={16898731024,{256,256},{257,514}},[
'grip-horizontal']={16898672700,{256,256},{0,257}},['boom-box']={16898616650,{256,256},{257,0}},package={16898730641,{
256,256},{514,0}},['user-round-minus']={16898789825,{256,256},{514,514}},['file-audio-2']={16898669984,{256,256},{257,0}
},['align-end-horizontal']={16898613044,{256,256},{514,257}},mountain={16898729337,{256,256},{514,0}},[
'arrow-down-left-square']={16898613869,{256,256},{514,257}},['folder-kanban']={16898671263,{256,256},{0,257}},[
'octagon-x']={16898730417,{256,256},{0,0}},languages={16898673999,{256,256},{257,0}},['file-json-2']={16898670171,{256,
256},{257,257}},['alarm-clock-check']={16898612819,{256,256},{0,0}},['refresh-cw']={16898733146,{256,256},{257,0}},medal
={16898675673,{256,256},{0,0}},['beer-off']={16898615374,{256,256},{514,257}},['search-code']={16898734065,{256,256},{
257,514}},['square-parking-off']={16898736237,{256,256},{0,257}},['notebook-text']={16898730298,{256,256},{257,0}},[
'arrow-right-to-line']={16898614275,{256,256},{0,257}},['ticket-minus']={16898788660,{256,256},{514,257}},[
'test-tube-diagonal']={16898788248,{256,256},{514,514}},['rows-4']={16898733534,{256,256},{0,0}},['pencil-line']={
16898731419,{256,256},{0,514}},['door-open']={16898669433,{256,256},{514,257}},['arrow-down-circle']={16898613869,{256,
256},{514,0}},['pen-line']={16898731419,{256,256},{257,0}},file={16898670620,{256,256},{0,514}},['git-compare']={
16898672316,{256,256},{514,257}},['pocket-knife']={16898732061,{256,256},{257,257}},['book-copy']={16898616080,{256,256}
,{0,257}},['panel-left-inactive']={16898730821,{256,256},{514,514}},['car-front']={16898617249,{256,256},{257,0}},[
'align-start-horizontal']={16898613509,{256,256},{257,0}},['reply-all']={16898733317,{256,256},{257,0}},[
'cloud-moon-rain']={16898618763,{256,256},{257,514}},['clipboard-type']={16898618392,{256,256},{514,0}},['contact-2']={
16898619347,{256,256},{257,257}},['list-todo']={16898674572,{256,256},{514,257}},tablets={16898788033,{256,256},{257,0}}
,['pie-chart']={16898731819,{256,256},{0,0}},['list-start']={16898674572,{256,256},{0,514}},milestone={16898728659,{256,
256},{0,514}},['a-large-small']={16898612629,{256,256},{0,257}},ship={16898734664,{256,256},{514,0}},['percent-circle']=
{16898731539,{256,256},{0,0}},radiation={16898732504,{256,256},{514,514}},['code-2']={16898619015,{256,256},{0,257}},[
'tablet-smartphone']={16898787819,{256,256},{514,514}},['phone-forwarded']={16898731539,{256,256},{514,257}},[
'gallery-vertical']={16898672004,{256,256},{514,514}},['arrow-right-from-line']={16898614166,{256,256},{514,514}},webcam
={16898790996,{256,256},{0,0}},['square-power']={16898736398,{256,256},{257,0}},['circle-help']={16898617944,{256,256},{
0,0}},['bring-to-front']={16898616757,{256,256},{257,514}},archive={16898613699,{256,256},{257,514}},figma={16898669897,
{256,256},{514,514}},school={16898733817,{256,256},{514,257}},download={16898669562,{256,256},{0,0}},piano={16898731683,
{256,256},{0,514}},['line-chart']={16898674482,{256,256},{0,0}},folders={16898671684,{256,256},{0,257}},['mail-warning']
={16898675156,{256,256},{514,257}},vault={16898790259,{256,256},{514,514}},['pause-circle']={16898731301,{256,256},{0,
514}},['mic-2']={16898728402,{256,256},{514,514}},['chevrons-left-right']={16898617626,{256,256},{0,257}},redo={
16898733036,{256,256},{514,257}},['file-lock']={16898670241,{256,256},{257,0}},radar={16898732504,{256,256},{257,514}},[
'circle-fading-plus']={16898617884,{256,256},{257,514}},workflow={16898791187,{256,256},{514,0}},['undo-dot']={
16898789303,{256,256},{514,514}},target={16898788248,{256,256},{257,0}},['corner-left-down']={16898668288,{256,256},{514
,0}},['indent-increase']={16898673523,{256,256},{0,0}},drama={16898669562,{256,256},{0,257}},['arrow-down-up']={
16898614020,{256,256},{514,257}},baseline={16898615240,{256,256},{0,0}},martini={16898675359,{256,256},{514,257}},
contrast={16898619347,{256,256},{514,514}},['shield-ban']={16898734564,{256,256},{257,0}},syringe={16898787819,{256,256}
,{0,0}},['chevron-left-circle']={16898617509,{256,256},{0,0}},['book-check']={16898616080,{256,256},{257,0}},['nut-off']
={16898730298,{256,256},{0,514}},['book-lock']={16898616322,{256,256},{0,0}},['panel-right-inactive']={16898731024,{256,
256},{257,257}},['briefcase-medical']={16898616757,{256,256},{0,514}},bookmark={16898616650,{256,256},{0,0}},[
'heading-5']={16898673115,{256,256},{0,0}},['align-vertical-justify-end']={16898613509,{256,256},{257,514}},['hop-off']=
{16898673271,{256,256},{514,514}},warehouse={16898790791,{256,256},{257,257}},['plus-square']={16898732061,{256,256},{0,
257}},['drafting-compass']={16898669562,{256,256},{257,0}},['save-all']={16898733674,{256,256},{257,0}},['plus-circle']=
{16898732061,{256,256},{257,0}},['square-sigma']={16898736398,{256,256},{257,257}},['clipboard-signature']={16898618392,
{256,256},{0,257}},['fold-horizontal']={16898671019,{256,256},{514,257}},['notepad-text-dashed']={16898730298,{256,256},
{514,0}},['glass-water']={16898672599,{256,256},{0,0}},['book-headphones']={16898616080,{256,256},{0,514}},[
'credit-card']={16898668482,{256,256},{0,257}},['message-circle']={16898675863,{256,256},{0,0}},['square-pilcrow']={
16898736237,{256,256},{257,514}},radical={16898732665,{256,256},{0,0}},['tally-3']={16898788033,{256,256},{514,257}},[
'panel-bottom-open']={16898730821,{256,256},{257,257}},['kanban-square-dashed']={16898673616,{256,256},{514,0}},[
'book-audio']={16898616080,{256,256},{0,0}},['file-search-2']={16898670367,{256,256},{257,257}},['receipt-russian-ruble'
]={16898732855,{256,256},{0,514}},['square-arrow-up-left']={16898735664,{256,256},{0,257}},['locate-fixed']={16898674684
,{256,256},{0,514}},['clock-9']={16898618583,{256,256},{514,514}},pen={16898731419,{256,256},{257,257}},['navigation-2']
={16898730065,{256,256},{0,257}},['candy-cane']={16898617146,{256,256},{257,257}},['book-open']={16898616322,{256,256},{
0,514}},['user-check-2']={16898789644,{256,256},{0,514}},['gamepad-2']={16898672166,{256,256},{0,0}},['badge-info']={
16898614945,{256,256},{0,514}},wheat={16898790996,{256,256},{0,514}},['roller-coaster']={16898733317,{256,256},{257,514}
},['arrow-down-right-square']={16898614020,{256,256},{257,0}},['shield-minus']={16898734564,{256,256},{0,514}},
thermometer={16898788660,{256,256},{0,257}},dessert={16898668755,{256,256},{257,514}},eclipse={16898669689,{256,256},{0,
514}},church={16898617705,{256,256},{0,0}},combine={16898619182,{256,256},{0,514}},cylinder={16898668755,{256,256},{0,
257}},['badge-japanese-yen']={16898614945,{256,256},{514,257}},['calendar-plus-2']={16898617053,{256,256},{514,0}},[
'receipt-text']={16898732855,{256,256},{257,514}},film={16898670620,{256,256},{257,514}},['book-down']={16898616080,{256
,256},{257,257}},asterisk={16898614574,{256,256},{514,257}},cable={16898616879,{256,256},{514,514}},['file-output']={
16898670241,{256,256},{0,514}},['disc-album']={16898669271,{256,256},{514,0}},['percent-square']={16898731539,{256,256},
{0,257}},['arrow-down-0-1']={16898613869,{256,256},{0,0}},captions={16898617249,{256,256},{0,0}},diameter={16898668755,{
256,256},{514,514}},bone={16898615799,{256,256},{257,514}},['umbrella-off']={16898789303,{256,256},{257,257}},[
'badge-alert']={16898614755,{256,256},{257,514}},flashlight={16898670919,{256,256},{257,257}},['folder-pen']={
16898671463,{256,256},{0,0}},cross={16898668482,{256,256},{0,514}},['badge-dollar-sign']={16898614945,{256,256},{257,0}}
,['ice-cream-bowl']={16898673358,{256,256},{0,514}},worm={16898791187,{256,256},{257,257}},['square-arrow-down-left']={
16898735593,{256,256},{0,257}},['share-2']={16898734421,{256,256},{0,514}},['circle-arrow-out-down-right']={16898617705,
{256,256},{257,514}},['ear-off']={16898669689,{256,256},{257,0}},wifi={16898790996,{256,256},{514,514}},[
'message-square-off']={16898675863,{256,256},{257,514}},['tv-2']={16898789153,{256,256},{514,514}},fish={16898670775,{
256,256},{0,514}},sliders={16898735040,{256,256},{257,257}},['stretch-horizontal']={16898736967,{256,256},{0,0}},
currency={16898668755,{256,256},{257,0}},coffee={16898619015,{256,256},{257,514}},['message-circle-reply']={16898675752,
{256,256},{514,257}},route={16898733415,{256,256},{0,514}},['triangle-right']={16898789153,{256,256},{514,0}},[
'folder-clock']={16898671139,{256,256},{257,0}},['circle-off']={16898617944,{256,256},{0,257}},['message-square-plus']={
16898675863,{256,256},{514,514}},type={16898789303,{256,256},{514,0}},webhook={16898790996,{256,256},{0,257}},[
'candlestick-chart']={16898617146,{256,256},{514,0}},phone={16898731683,{256,256},{0,257}},['package-2']={16898730417,{
256,256},{0,514}},['chevrons-left']={16898617626,{256,256},{514,0}},['pointer-off']={16898732061,{256,256},{257,514}},
turtle={16898789153,{256,256},{257,514}},camera={16898617146,{256,256},{0,257}},['thermometer-snowflake']={16898788660,{
256,256},{0,0}},clipboard={16898618392,{256,256},{0,514}},['send-horizontal']={16898734242,{256,256},{0,257}},[
'bluetooth-searching']={16898615799,{256,256},{0,257}},['arrow-up-to-line']={16898614574,{256,256},{257,0}},['wrap-text'
]={16898791187,{256,256},{0,514}},['file-check-2']={16898670072,{256,256},{0,0}},['badge-percent']={16898614945,{256,256
},{514,514}},shuffle={16898734792,{256,256},{514,0}},refrigerator={16898733146,{256,256},{0,257}},['rows-3']={
16898733415,{256,256},{514,514}},sigma={16898734792,{256,256},{0,514}},['milk-off']={16898728659,{256,256},{514,257}},[
'file-check']={16898670072,{256,256},{257,0}},['pin-off']={16898731819,{256,256},{0,514}},['clock-1']={16898618392,{256,
256},{514,257}},['file-heart']={16898670171,{256,256},{257,0}},beaker={16898615240,{256,256},{514,514}},space={
16898735175,{256,256},{0,514}},users={16898790259,{256,256},{514,0}},['shield-question']={16898734564,{256,256},{514,514
}},['arrow-up-circle']={16898614275,{256,256},{257,514}},['corner-up-left']={16898668288,{256,256},{257,514}},['clock-6'
]={16898618583,{256,256},{0,514}},['layout-dashboard']={16898674182,{256,256},{0,257}},['key-round']={16898673616,{256,
256},{514,257}},headphones={16898673115,{256,256},{514,0}},tv={16898789303,{256,256},{0,0}},['brain-circuit']={
16898616757,{256,256},{0,0}},['bar-chart-horizontal-big']={16898615143,{256,256},{0,514}},rss={16898733534,{256,256},{0,
257}},['file-stack']={16898670469,{256,256},{0,0}},['at-sign']={16898614574,{256,256},{257,514}},code={16898619015,{256,
256},{257,257}},['calendar-minus']={16898617053,{256,256},{257,0}},music={16898730065,{256,256},{0,0}},handshake={
16898672829,{256,256},{514,257}},['graduation-cap']={16898672599,{256,256},{257,514}},tornado={16898788789,{256,256},{
514,514}},['copy-plus']={16898619423,{256,256},{257,257}},stamp={16898736597,{256,256},{257,514}},cherry={16898617411,{
256,256},{514,0}},shrink={16898734792,{256,256},{257,0}},['circle-arrow-out-up-right']={16898617803,{256,256},{0,0}},meh
={16898675673,{256,256},{514,0}},['search-check']={16898734065,{256,256},{514,257}},crop={16898668482,{256,256},{257,257
}},['columns-2']={16898619182,{256,256},{257,0}},['mouse-pointer-square']={16898729337,{256,256},{257,514}},[
'indent-decrease']={16898673447,{256,256},{514,514}},['align-center-vertical']={16898613044,{256,256},{257,257}},[
'wand-2']={16898790791,{256,256},{257,0}},anvil={16898613699,{256,256},{0,0}},['align-start-vertical']={16898613509,{256
,256},{0,257}},['cloud-fog']={16898618763,{256,256},{257,257}},accessibility={16898612629,{256,256},{514,0}},layers={
16898674182,{256,256},{257,0}},['percent-diamond']={16898731539,{256,256},{257,0}},['package-check']={16898730417,{256,
256},{514,257}},['chevron-first']={16898617411,{256,256},{257,514}},pencil={16898731419,{256,256},{257,514}},[
'database-backup']={16898668755,{256,256},{514,0}},['list-x']={16898674684,{256,256},{0,0}},shapes={16898734421,{256,256
},{257,257}},['move-down']={16898729572,{256,256},{514,257}},['corner-up-right']={16898668288,{256,256},{514,514}},
computer={16898619347,{256,256},{0,0}},pin={16898731819,{256,256},{514,257}},['phone-off']={16898731683,{256,256},{0,0}}
,['clipboard-x']={16898618392,{256,256},{257,257}},fullscreen={16898672004,{256,256},{0,257}},[
'align-horizontal-distribute-start']={16898613353,{256,256},{257,0}},['redo-dot']={16898733036,{256,256},{0,514}},[
'cloud-moon']={16898618763,{256,256},{514,514}},['stretch-vertical']={16898736967,{256,256},{257,0}},[
'message-square-warning']={16898728402,{256,256},{257,257}},['file-plus']={16898670367,{256,256},{257,0}},[
'git-pull-request-arrow']={16898672450,{256,256},{257,0}},guitar={16898672700,{256,256},{514,257}},tangent={16898788248,
{256,256},{0,0}},['bell-dot']={16898615374,{256,256},{514,514}},['panel-bottom']={16898730821,{256,256},{0,514}},[
'flame-kindling']={16898670919,{256,256},{257,0}},['table-2']={16898787819,{256,256},{257,0}},[
'align-horizontal-space-around']={16898613353,{256,256},{0,514}},server={16898734421,{256,256},{257,0}},[
'briefcase-business']={16898616757,{256,256},{257,257}},diamond={16898669042,{256,256},{257,0}},blinds={16898615570,{256
,256},{257,514}},weight={16898790996,{256,256},{514,0}},candy={16898617146,{256,256},{514,257}},['volume-1']={
16898790615,{256,256},{0,0}},['table-properties']={16898787819,{256,256},{0,514}},['git-fork']={16898672316,{256,256},{
257,514}},recycle={16898733036,{256,256},{514,0}},['mountain-snow']={16898729337,{256,256},{0,257}},luggage={16898674825
,{256,256},{514,257}},['divide-square']={16898669271,{256,256},{514,257}},['folder-minus']={16898671263,{256,256},{0,514
}},['phone-outgoing']={16898731683,{256,256},{257,0}},['smartphone-charging']={16898735040,{256,256},{0,514}},banknote={
16898615143,{256,256},{0,0}},['train-track']={16898789012,{256,256},{0,0}},['folder-up']={16898671463,{256,256},{514,514
}},['circle-percent']={16898617944,{256,256},{514,257}},['bell-plus']={16898615428,{256,256},{514,0}},fan={16898669897,{
256,256},{514,0}},['disc-2']={16898669271,{256,256},{257,0}},['git-pull-request-draft']={16898672450,{256,256},{0,514}},
coins={16898619182,{256,256},{0,0}},['square-divide']={16898736072,{256,256},{0,0}},scroll={16898734065,{256,256},{0,514
}},['circle-arrow-right']={16898617803,{256,256},{257,0}},['candy-off']={16898617146,{256,256},{0,514}},['square-pi']={
16898736237,{256,256},{514,257}},['arrow-left-right']={16898614166,{256,256},{514,0}},['lightbulb-off']={16898674337,{
256,256},{257,514}},['panels-top-left']={16898731166,{256,256},{0,514}},['move-up-right']={16898729752,{256,256},{0,257}
},['message-square-share']={16898728402,{256,256},{0,257}},annoyed={16898613613,{256,256},{257,514}},['test-tube']={
16898788479,{256,256},{0,0}},['user-circle']={16898789644,{256,256},{514,514}},['cooking-pot']={16898619423,{256,256},{
257,0}},['case-lower']={16898617249,{256,256},{514,257}},['alarm-clock-minus']={16898612819,{256,256},{257,0}},[
'square-user']={16898736597,{256,256},{0,257}},square={16898736597,{256,256},{257,257}},['mail-open']={16898675156,{256,
256},{0,257}},['square-function']={16898736072,{256,256},{514,0}},['arrow-up-left-from-circle']={16898614410,{256,256},{
0,257}},variable={16898790259,{256,256},{257,514}},['arrow-up-right-square']={16898614410,{256,256},{257,514}},[
'badge-indian-rupee']={16898614945,{256,256},{257,257}}}}end)()end,function()local b,c,d=a(3)local e return(function(...
)return{PackageVersion='0.1.3',LucideVersion='0.363.0'}end)()end},{{1,2,{'Lucide'},{{2,2,{'Icons'}},{3,2,{'VersionInfo'}
}}}},'0.4.1','WaxRuntime',string,task,setmetatable,error,next,table,unpack,coroutine,script,type,require,pcall,tostring,
tonumber,_VERSION local v,w,x,y,z,A,B=k.insert,k.remove,k.freeze or function(v)return v end,m.wrap,f.sub,f.match,f.
gmatch if t and z(t,1,4)=='Lune'then local C,D=q(p,'@lune/task')if C and D then g=D end end local C=g and g.defer local
D,E,F,G,H,I,J,K,L=C or function(D,...)y(D)(...)end,{[1]='Folder',[2]='ModuleScript',[3]='Script',[4]='LocalScript',[5]=
'StringValue'},{},{},{},{},{},{},{}local M,N={GetFullName={{},function(M)local N,O=M.Name,M.Parent while O do N=O.Name..
'.'..N O=O.Parent end return N end},GetChildren={{},function(M)local N={}for O in j,L[M]do v(N,O)end return N end},
GetDescendants={{},function(M)local N={}for O in j,L[M]do v(N,O)for P,Q in j,O:GetDescendants()do v(N,Q)end end return N
end},FindFirstChild={{'string','boolean?'},function(M,N,O)local P=L[M]for Q in j,P do if Q.Name==N then return Q end end
if O then for R in j,P do return R:FindFirstChild(N,true)end end end},FindFirstAncestor={{'string'},function(M,N)local O
=M.Parent while O do if O.Name==N then return O end O=O.Parent end end},WaitForChild={{'string','number?'},function(M,N)
return M:FindFirstChild(N)end}},{}for O,P in j,M do local Q,R,S=P[1],P[2],{}for T,U in j,Q do local V,W=A(U,
'^([^%?]+)(%??)')S[T]={V,W}end N[O]=function(V,...)if not L[V]then i("Expected ':' not '.' calling member function "..O,
2)end local W={...}for X,Y in j,S do local Z=W[X]local _,aa,ab=o(Z),Y[1],Y[2]if Z==nil and not ab then i('Argument '..Z
..' missing or nil',3)end if aa~='any'and _~=aa and not(_=='nil'and ab)then i('Argument '..X..' expects type "'..aa..
'", got "'.._..'"',2)end end return R(V,...)end end local function aa(ab,Q,R)local S,T=(h({},{__mode='k'}))
local function U(V)i(V..' is not a valid (virtual) member of '..ab..' "'..Q..'"',3)end local function V(W)i(
'Unable to assign (virtual) property '..W..'. Property is read only',3)end local W,X={},{}X.__metatable=false X.__index=
function(Y,Z)if Z=='ClassName'then return ab elseif Z=='Name'then return Q elseif Z=='Parent'then return R elseif ab==
'StringValue'and Z=='Value'then return T else local _=N[Z]if _ then return _ end end for _ in j,S do if _.Name==Z then
return _ end end U(Z)end X.__newindex=function(Y,Z,_)if Z=='ClassName'then V(Z)elseif Z=='Name'then Q=_ elseif Z==
'Parent'then if _==W then return end if R~=nil then L[R][W]=nil end R=_ if _~=nil then L[_][W]=true end elseif ab==
'StringValue'and Z=='Value'then T=_ else U(Z)end end X.__tostring=function()return Q end h(W,X)L[W]=S if R~=nil then L[R
][W]=true end return W end local function ab(Q,R)local S,T,U,V=Q[1],Q[2],Q[3],Q[4]local W=E[T]local X=U and w(U,1)or W
local Y=aa(W,X,R)F[S]=Y if U then for Z,_ in j,U do Y[Z]=_ end end if V then for Z,_ in j,V do ab(_,Y)end end return Y
end local Q=aa('Folder','['..e..']')for R,S in j,c do ab(S,Q)end for T,U in j,b do local V=F[T]G[V]=U H[V]=T local W=V.
ClassName if W=='LocalScript'or W=='Script'then v(J,V)end end local function V(W)local X,Y=W.ClassName,I[W]if Y and X==
'ModuleScript'then return l(Y)end local Z=G[W]local function _(ac)ac=r(ac)local ad,ae,af=W:GetFullName(),A(ac,
'[^:]+:(%d+): (.+)')if not ae or not u then return ad..':*: '..(af or ac)end ae=s(ae)local ag=H[W]local ah=u[ag]local ai
=ae-ah+1 if ai<0 then ai='?'end return ad..':'..ai..': '..af end if X=='LocalScript'or X=='Script'then local ac,ad=q(Z)
if not ac then i(_(ad),0)end else local ac={q(Z)}local ad=w(ac,1)if not ad then local ae=w(ac,1)i(_(ae),0)end I[W]=ac
return l(ac)end end function a(ac)local ad=F[ac]local function ae(af,...)local ag={q(af,...)}local ah=w(ag,1)if not ah
then i(ag[1],3)end return l(ag)end local af=x(h({},{__index=K,__newindex=function(af,ag,ah)K[ag]=ah end,__len=function()
return#K end,__iter=function()return j,K end}))local ag,ah=x{version=d,envname=e,shared=af,script=n,require=p},ad
local function ai(W,...)local X,Y,Z=o(W),'Attempted to call require with a non-ModuleScript',
'Attempted to call require with self'if X=='table'and L[W]then if W.ClassName~='ModuleScript'then i(Y,2)elseif W==ad
then i(Z,2)end return V(W)elseif X=='string'and z(W,1,1)~='@'then if#W==0 then i(
'Attempted to call require with empty string',2)end local _=ad if z(W,1,1)=='/'then _=Q elseif z(W,1,2)=='./'then W=z(W,
3)end local aj for ak in B(W,'([^/]*)/?')do local al=ak if ak=='..'then al='Parent'end if al~=''then local am=_:
FindFirstChild(al)if not am then local an=_.Parent if an then am=an:FindFirstChild(al)end end if am then _=am elseif ak
~=aj and ak~='init'and ak~='init.server'and ak~='init.client'then i('Virtual script path "'..W..'" not found',2)end end
aj=ak end if _.ClassName~='ModuleScript'then i(Y,2)elseif _==ad then i(Z,2)end return V(_)end return ae(p,W,...)end
return ag,ah,ai end for ac,ad in j,J do D(V,ad)end return V(Q:GetChildren()[1])

]=====],"AllenScripts/Lucide")
    if f then local ok,value=pcall(f);if ok then Icons.Lib=value end end
end

function Icons.Get(name)
    if not Icons.Lib or not Icons.Lib.GetAsset then return nil end
    name = ICON_ALIAS[name] or name
    for _, n in ipairs({ name, "lucide-" .. name }) do
        local ok, a, b, c = pcall(Icons.Lib.GetAsset, n, 48)
        if ok and a then
            if type(a) == "table" then
                return { Image = a.Url or a.Image, RectSize = a.ImageRectSize or Vector2.zero, RectOffset = a.ImageRectOffset or Vector2.zero }
            elseif type(a) == "string" then
                return { Image = a, RectSize = b or Vector2.zero, RectOffset = c or Vector2.zero }
            end
        end
    end
    return nil
end

local function setIcon(img, name)
    if not name or name == "" then img.Visible = false return false end
    local n = tostring(name)
    if n:find("rbxasset") or tonumber(n) then
        img.Image = tonumber(n) and ("rbxassetid://" .. n) or n
        img.ImageRectSize, img.ImageRectOffset = Vector2.zero, Vector2.zero
        img.Visible = true
        return true
    end
    local info = Icons.Get(n)
    if info then
        img.Image = info.Image
        img.ImageRectSize, img.ImageRectOffset = info.RectSize, info.RectOffset
        img.Visible = true
        return true
    end
    img.Visible = false
    return false
end

-- icon image (or text fallback) centered in a holder; returns holder, image (or label)
local function makeIcon(parent, name, size, color, fallback, pos, anchor)
    local holder = new("Frame", {
        Parent = parent, BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size),
        AnchorPoint = anchor or Vector2.new(0.5, 0.5), Position = pos or UDim2.fromScale(0.5, 0.5),
    })
    local img = new("ImageLabel", { Parent = holder, Size = UDim2.fromScale(1, 1), ImageColor3 = color or Theme.Text })
    if not setIcon(img, name) and fallback then
        local t = new("TextLabel", { Parent = holder, Size = UDim2.fromScale(1, 1), Text = fallback, TextSize = size, W = "Bold", TextColor3 = color or Theme.Text })
        return holder, t, true
    end
    return holder, img, false
end
local function tintIcon(obj, isText, color, t)
    tween(obj, isText and { TextColor3 = color } or { ImageColor3 = color }, t or 0.2)
end

----------------------------------------------------------------------
-- Keys
----------------------------------------------------------------------
local KEYSHORT = {
    LeftControl = "LCtrl", RightControl = "RCtrl", LeftShift = "LShift", RightShift = "RShift", LeftAlt = "LAlt", RightAlt = "RAlt",
    Return = "Enter", Backspace = "Bksp", Escape = "Esc", Delete = "Del", Insert = "Ins", PageUp = "PgUp", PageDown = "PgDn",
    CapsLock = "Caps", Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
    MouseButton1 = "M1", MouseButton2 = "M2", MouseButton3 = "M3",
}
local MODE_LETTER = { Toggle = "T", Hold = "H", Always = "A" }
local MODE_NEXT = { Toggle = "Hold", Hold = "Always", Always = "Toggle" }

local function resolveKey(k)
    if k == nil or k == "None" or k == "" then return nil end
    if typeof(k) == "EnumItem" then return k end
    if type(k) == "string" then
        local ok, e = pcall(function() return Enum.KeyCode[k] end)
        if ok and e then return e end
        ok, e = pcall(function() return Enum.UserInputType[k] end)
        if ok and e then return e end
    end
    return nil
end
local function keyName(k)
    if not k then return "None" end
    return KEYSHORT[k.Name] or k.Name
end
local function keyMatches(input, key)
    if not key then return false end
    if key.EnumType == Enum.KeyCode then return input.KeyCode == key end
    return input.UserInputType == key
end

----------------------------------------------------------------------
-- Serializer & configs
----------------------------------------------------------------------
local function encode(v)
    local t = typeof(v)
    if t == "Color3" then return { __t = "Color3", r = v.R, g = v.G, b = v.B }
    elseif t == "EnumItem" then return { __t = "Enum", e = tostring(v.EnumType), n = v.Name }
    elseif t == "UDim2" then return { __t = "UDim2", xs = v.X.Scale, xo = v.X.Offset, ys = v.Y.Scale, yo = v.Y.Offset }
    elseif t == "Vector2" then return { __t = "Vector2", x = v.X, y = v.Y }
    elseif t == "table" then
        local out = {}
        if #v > 0 or next(v) == nil then
            for i, x in ipairs(v) do out[i] = encode(x) end
        else
            for k, x in pairs(v) do out[tostring(k)] = encode(x) end
        end
        return out
    end
    return v
end
local function decode(v)
    if type(v) ~= "table" then return v end
    local t = v.__t
    if t == "Color3" then return Color3.new(v.r, v.g, v.b)
    elseif t == "Enum" then
        local ok, e = pcall(function() return Enum[v.e][v.n] end)
        return ok and e or nil
    elseif t == "UDim2" then return UDim2.new(v.xs, v.xo, v.ys, v.yo)
    elseif t == "Vector2" then return Vector2.new(v.x, v.y) end
    local out = {}
    for k, x in pairs(v) do out[k] = decode(x) end
    return out
end
Library.Encode, Library.Decode = encode, decode

local function sanitize(n)
    n = tostring(n or ""):gsub("[^%w%-%_ ]", "")
    return (n:gsub("^%s+", ""):gsub("%s+$", ""))
end

function Library:_Register(flag, getter, setter)
    self.Flags[flag] = { Get = getter, Set = setter }
    local pending=self._PendingConfig
    if pending and pending[flag]~=nil then
        local value=pending[flag];pending[flag]=nil
        local ok,err=pcall(setter,decode(value))
        if not ok then warn("[MoroElite] config "..flag..": "..tostring(err)) end
    end
end
local function uniqueFlag(base)
    local f, i = base, 2
    while Library._FlagTaken[f] do f = base .. "_" .. i; i += 1 end
    Library._FlagTaken[f] = true
    return f
end

function Library:RegisterFunction(name, getter, setter) self:_Register(name, getter, setter) end
Library.RegisterConfig = Library.RegisterFunction

function Library:GetConfig()
    local out = {}
    for flag,value in pairs(self._PendingConfig or {}) do out[flag]=value end
    for flag, e in pairs(self.Flags) do
        local ok, v = pcall(e.Get)
        if ok and v ~= nil then out[flag] = v end
    end
    return out
end

function Library:ApplyConfig(data)
    if type(data) ~= "table" then return false end
    self._PendingConfig={}
    local flags={}
    for flag in pairs(data) do if type(flag)=="string" then flags[#flags+1]=flag end end
    table.sort(flags,function(a,b)
        local af=a:find("Feature.",1,true)~=nil or a=="Allen.Universal.Enabled"
        local bf=b:find("Feature.",1,true)~=nil or b=="Allen.Universal.Enabled"
        if af~=bf then return not af end
        return a<b
    end)
    local errors={}
    for _,flag in ipairs(flags) do
        local entry=self.Flags[flag]
        if entry then
            local ok,err=pcall(entry.Set,decode(data[flag]))
            if not ok then errors[#errors+1]=flag..": "..tostring(err) end
        else self._PendingConfig[flag]=data[flag] end
    end
    if #errors>0 then return false,table.concat(errors,"; ") end
    return true
end

-- Last-used settings are shared across places in the same experience.
function Library:_AutomaticPath()
    return self.Folder .. "/Autosave/" .. tostring(game.GameId ~= 0 and game.GameId or game.PlaceId) .. ".json"
end
function Library:SaveAutomatic()
    local ok,json=pcall(function() return HttpService:JSONEncode(encode(self:GetConfig())) end)
    if not ok then self.AutoSaveError=tostring(json);return false,self.AutoSaveError end
    if json==self._AutomaticJSON then return true end
    FS.mkdirs(self.Folder.."/Autosave")
    if not FS.write(self:_AutomaticPath(),json) then self.AutoSaveError="writefile failed";return false,self.AutoSaveError end
    self._AutomaticJSON=json;self.AutoSaveError=nil;self.AutoSaved=true
    return true
end
function Library:LoadAutomatic()
    local raw=FS.read(self:_AutomaticPath())
    if not raw then return false end
    local ok,data=pcall(HttpService.JSONDecode,HttpService,raw)
    if not ok or type(data)~="table" then self.AutoSaveError="Invalid automatic config";return false end
    local applied,err=self:ApplyConfig(data)
    self.AutoSaveError=err;self.AutoLoaded=applied==true
    return applied,err
end
function Library:StartAutomatic(window)
    self._AutomaticGeneration=(self._AutomaticGeneration or 0)+1
    local generation=self._AutomaticGeneration
    self.AutomaticEnabled=true
    task.spawn(function()
        while self.Window==window and self._AutomaticGeneration==generation do
            task.wait(1)
            if self.Window==window and self._AutomaticGeneration==generation then self:SaveAutomatic() end
        end
    end)
end

function Library:_CfgDir() return self.Folder .. "/Configs/" .. tostring(game.PlaceId) end

function Library:SaveConfig(name)
    name = sanitize(name)
    if name == "" then return false, "Empty name" end
    FS.mkdirs(self:_CfgDir())
    local ok, json = pcall(HttpService.JSONEncode, HttpService, encode(self:GetConfig()))
    if not ok then return false, tostring(json) end
    if not FS.write(self:_CfgDir() .. "/" .. name .. ".json", json) then return false, "writefile failed" end
    return true
end

function Library:LoadConfig(name)
    name = sanitize(name)
    local raw = FS.read(self:_CfgDir() .. "/" .. name .. ".json")
    if not raw then return false, "Config not found" end
    local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if not ok then return false, "Invalid JSON" end
    return self:ApplyConfig(data)
end

function Library:DeleteConfig(name)
    name = sanitize(name)
    local p = self:_CfgDir() .. "/" .. name .. ".json"
    if not FS.isfile(p) then return false end
    FS.del(p)
    if self:GetAutoLoad() == nil then self:ClearAutoLoad() end
    return true
end

function Library:GetConfigs()
    local out = {}
    for _, p in ipairs(FS.list(self:_CfgDir())) do
        local n = tostring(p):match("([^/\\]+)%.json$")
        if n then table.insert(out, n) end
    end
    table.sort(out)
    return out
end

function Library:SetAutoLoad(name)
    name = sanitize(name)
    if name == "" then return false end
    FS.mkdirs(self:_CfgDir())
    return FS.write(self:_CfgDir() .. "/_autoload.txt", name)
end
function Library:GetAutoLoad()
    local n = FS.read(self:_CfgDir() .. "/_autoload.txt")
    if n and n ~= "" and FS.isfile(self:_CfgDir() .. "/" .. n .. ".json") then return n end
    return nil
end
function Library:ClearAutoLoad()
    if FS.isfile(self:_CfgDir() .. "/_autoload.txt") then FS.del(self:_CfgDir() .. "/_autoload.txt") end
end
function Library:LoadAutoLoad()
    local n = self:GetAutoLoad()
    if n then return self:LoadConfig(n) end
    return false
end

function Library:ExportConfig()
    return "MLUMINA1:" .. b64enc(HttpService:JSONEncode(encode(self:GetConfig())))
end
function Library:ImportConfig(str)
    str = tostring(str or ""):gsub("%s", ""):gsub("^MLUMINA1:", "")
    local ok, data = pcall(function() return HttpService:JSONDecode(b64dec(str)) end)
    if not ok or type(data) ~= "table" then return false, "Invalid config string" end
    return self:ApplyConfig(data)
end

-- menu preferences shared by all scripts (see Window:AddSettingsTab)
function Library:LoadPrefs()
    local raw = FS.read(self.Folder .. "/Settings.json")
    if not raw then return {} end
    local ok, t = pcall(HttpService.JSONDecode, HttpService, raw)
    return (ok and type(t) == "table") and t or {}
end
function Library:SavePrefs(t)
    FS.mkdirs(self.Folder)
    return FS.write(self.Folder .. "/Settings.json", HttpService:JSONEncode(t))
end

-- Replace the old forced Helluva rollout once, then remember each player's choice.
function Library:LoadThemePrefs()
    local prefs = self._ThemePrefs or self:LoadPrefs()
    local changed = false
    if prefs.Theme == "Black" then prefs.Theme, changed = "Classic", true end
    local valid = false
    for _, palette in ipairs(self.Themes) do if prefs.Theme == palette.Name then valid = true break end end
    local firstSelection = prefs["Theme Selection Revision"] ~= 1
    if not valid or (firstSelection and prefs.Theme == "Helluva Boss") then
        prefs.Theme = "Classic"
        prefs["Accent Color"] = "White"
        prefs["Custom Accent"] = encode(rgb(240, 240, 240))
        prefs["Rainbow Accent"] = false
        prefs["Gradient Accent"] = false
        prefs["Sidebar Width"] = 196
        changed = true
    end
    if firstSelection then prefs["Theme Selection Revision"], changed = 1, true end
    if changed then self:SavePrefs(prefs) end
    self._ThemePrefs = prefs
    return prefs
end

function Library:OnUnload(fn) table.insert(self._OnUnload, fn) end

----------------------------------------------------------------------
-- Repo sync: files from the repo's Sounds/ and Art/ folders are cached in <Folder>/<dir>. A manifest of git
-- shas (<Folder>/<dir>/.manifest.json) tells which cached files changed on GitHub and must be downloaded again.
----------------------------------------------------------------------
Library.RepoApi = "https://api.github.com/repos/Morozhka144/GUI2222/contents/"
Library.RepoRaw = "https://raw.githubusercontent.com/Morozhka144/GUI2222/main/"
local Remote = { lists = {}, busy = {}, man = {} }

-- { file name -> sha } of a repo folder, asked once per session; nil when GitHub can't be reached
function Remote.list(dir)
    local t0 = os.clock()
    while Remote.busy[dir] and os.clock() - t0 < 10 do task.wait(0.05) end
    if Remote.lists[dir] ~= nil then return Remote.lists[dir] or nil end
    Remote.busy[dir] = true
    -- the time in the query keeps the executor's HttpGet from answering with a copy from earlier in the session
    local ok, arr = pcall(HttpService.JSONDecode, HttpService, httpGet(Library.RepoApi .. dir .. "?ref=main&t=" .. os.time()) or "")
    local out = false
    if ok and type(arr) == "table" and arr[1] then
        out = {}
        for _, f in ipairs(arr) do
            if type(f) == "table" and f.type == "file" and f.name then out[f.name] = f.sha end
        end
    end
    Remote.lists[dir], Remote.busy[dir] = out, nil
    return out or nil
end

function Remote.manifest(dir)
    if not Remote.man[dir] then
        local ok, t = pcall(HttpService.JSONDecode, HttpService, FS.read(Library.Folder .. "/" .. dir .. "/.manifest.json") or "")
        Remote.man[dir] = (ok and type(t) == "table") and t or {}
    end
    return Remote.man[dir]
end

-- local path of a repo file, downloaded when missing or changed on GitHub; nil if it can't be had.
-- valid(body) rejects error pages.
function Remote.fetch(dir, file, valid)
    local folder = Library.Folder .. "/" .. dir
    local path = folder .. "/" .. file
    local remote = Remote.list(dir)
    local sha = remote and remote[file]
    local man = Remote.manifest(dir)
    if not FS.isfile(path) or (sha and man[file] ~= sha) then
        -- the sha in the query skips the raw CDN's copy of the old file
        local body = httpGet(Library.RepoRaw .. dir .. "/" .. file .. (sha and ("?v=" .. sha:sub(1, 12)) or ""))
        if valid(body) then
            FS.mkdirs(folder)
            FS.write(path, body)
            if sha then
                man[file] = sha
                FS.write(folder .. "/.manifest.json", HttpService:JSONEncode(man))
            end
        end
    end
    return FS.isfile(path) and path or nil
end
Library._Remote = Remote

----------------------------------------------------------------------
-- Sounds
----------------------------------------------------------------------
function Library:_SoundAsset(name)
    if self._soundCache[name] then return self._soundCache[name] end
    local file = self.SoundFiles[name] or (name .. ".mp3")
    local ca = getcustomasset or getsynasset
    if ca then
        local path = Remote.fetch("Sounds", file, function(b) return type(b) == "string" and #b > 1000 end)
        if path then
            local ok, id = pcall(ca, path)
            if ok and id then self._soundCache[name] = id return id end
        end
    end
    return "rbxasset://sounds/electronicpingshort.wav"
end

-- volume is 0..1 (the 0-100% slider); 100% plays at SOUND_GAIN x the default Roblox loudness
local SOUND_GAIN = 2

function Library:PlaySound(name, volume)
    if name=="Nya" or name=="Loader" then return end -- removed cat/startup audio, including saved settings
    local win = self.Window
    task.spawn(function()
        local id = self:_SoundAsset(name)
        if not win or not win.Gui or not win.Gui.Parent then return end
        local s = new("Sound", { SoundId = id, Volume = (volume or win.NotifySoundVolume or 0.5) * SOUND_GAIN, Parent = win.Gui })
        s:Play()
        s.Ended:Once(function() s:Destroy() end)
        task.delay(10, function() if s.Parent then s:Destroy() end end)
    end)
end

----------------------------------------------------------------------
-- Teleport / server tools
----------------------------------------------------------------------
function Library:_QueueTeleport()
    local q = queue_on_teleport or (syn and syn.queue_on_teleport) or queueonteleport
    if not q then return false end
    local w = self.Window
    local src
    if w.TeleportScript and #w.TeleportScript > 0 then
        src = w.TeleportScript
    elseif w.TeleportUrl and #w.TeleportUrl > 0 then
        src = ("loadstring(game:HttpGet(%q))()"):format(w.TeleportUrl)
    else
        src = ("loadstring(readfile(%q))()"):format(w.TeleportFile)
    end
    local code = ("if not game:IsLoaded() then game.Loaded:Wait() end\ntask.wait(%s)\n%s"):format(tostring(w.TeleportDelay), src)
    return (pcall(q, code))
end

function Library:Rejoin()
    if #Players:GetPlayers() <= 1 then
        LocalPlayer:Kick("\nRejoining...")
        task.wait()
        TeleportService:Teleport(game.PlaceId, LocalPlayer)
    else
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
    end
end

-- Anti-AFK: answer Roblox's idle kick timer with a virtual right click
function Library:SetAntiAFK(enabled)
    if self._antiAfk then self._antiAfk:Disconnect() self._antiAfk = nil end
    if not enabled then return end
    self._antiAfk = connect(LocalPlayer.Idled, function()
        pcall(function()
            local vu = game:GetService("VirtualUser")
            vu:Button2Down(Vector2.zero, workspace.CurrentCamera.CFrame)
            task.wait(1)
            vu:Button2Up(Vector2.zero, workspace.CurrentCamera.CFrame)
        end)
    end)
end

-- Anti-Lag: strip heavy rendering from the world, and keep doing it for objects spawned later.
-- Turning it off stops processing new objects; what was already simplified stays until rejoin.
local function lightenObject(obj)
    if obj:IsA("BasePart") then
        obj.Material = Enum.Material.Plastic
        obj.Reflectance = 0
        obj.CastShadow = false
    elseif obj:IsA("Decal") or obj:IsA("Texture") then
        obj.Transparency = 1
    elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
        obj.Enabled = false
    elseif obj:IsA("Explosion") then
        obj.Visible = false
    end
end

function Library:SetAntiLag(enabled)
    if self._antiLag then self._antiLag:Disconnect() self._antiLag = nil end
    if not enabled then return end
    local ownBlur = self.Window and self.Window.Blur
    pcall(function()
        local terrain = workspace:FindFirstChildOfClass("Terrain")
        if terrain then
            terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0, 0
            terrain.WaterReflectance, terrain.WaterTransparency = 0, 0
        end
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        Lighting.Brightness = 1
        for _, fx in ipairs(Lighting:GetChildren()) do
            if fx:IsA("PostEffect") and fx ~= ownBlur then fx.Enabled = false end
        end
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    end)
    self._antiLag = connect(workspace.DescendantAdded, function(obj) pcall(lightenObject, obj) end)
    -- existing objects in chunks so a big map does not freeze the client for a second
    task.spawn(function()
        for i, obj in ipairs(workspace:GetDescendants()) do
            if not self._antiLag then return end
            pcall(lightenObject, obj)
            if i % 4000 == 0 then task.wait() end
        end
    end)
end

function Library:ServerHop()
    local w = self.Window
    local body = httpGet(("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId))
    if not body then
        if w then w:Notify({ Title = "Server Hop", Text = "Failed to fetch server list", Type = "error" }) end
        return
    end
    local ok, data = pcall(HttpService.JSONDecode, HttpService, body)
    local pick
    if ok and data and data.data then
        for _, s in ipairs(data.data) do
            if s.id ~= game.JobId and s.playing and s.maxPlayers and s.playing < s.maxPlayers then pick = s break end
        end
    end
    if not pick then
        if w then w:Notify({ Title = "Server Hop", Text = "No suitable server found", Type = "warning" }) end
        return
    end
    if w then w:Notify({ Title = "Server Hop", Text = ("Joining server with %d/%d players"):format(pick.playing, pick.maxPlayers), Type = "success" }) end
    TeleportService:TeleportToPlaceInstance(game.PlaceId, pick.id, LocalPlayer)
end

----------------------------------------------------------------------
-- Keybind core
----------------------------------------------------------------------
local function createBind(spec)
    local B = { Name = spec.Name, Key = resolveKey(spec.Key), Mode = MODE_LETTER[spec.Mode] and spec.Mode or "Toggle", Active = false, NoHUD = spec.NoBind }
    local chip = new("TextButton", {
        Parent = spec.Parent, LayoutOrder = spec.Order or 1, Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Field, Text = "", TextSize = 12, RichText = true, TextColor3 = Theme.Sub, W = "SemiBold", ZIndex = spec.ZIndex or 1,
    }, { corner(6), pad(9, 0, 9, 0) })
    local cst = stroke(WHITE, 0.92)
    cst.Parent = chip
    B.Chip = chip

    local function label()
        if B.Listening then
            chip.Text = "..."
            chip.TextColor3 = Theme.Accent
            return
        end
        local t = keyName(B.Key)
        if not spec.NoBind then
            t = t .. ('  <font color="#%s" size="10">%s</font>'):format(Theme.Accent:ToHex(), MODE_LETTER[B.Mode])
        end
        chip.Text = t
        chip.TextColor3 = B.Key and Theme.Text or Theme.Dim
    end
    B.Label = label
    function B:_fire(v)
        if self.Active == v then return end
        self.Active = v
        if spec.OnActive then call(spec.OnActive, v) end
        Library:_HudRefresh()
    end
    function B:SetKey(k, silent)
        local previous=self.Key
        self.Key = resolveKey(k)
        if self.Key~=previous then self:_fire(self.Mode=="Always") end
        label()
        if not silent and spec.OnKey then call(spec.OnKey, self.Key) end
        if not self.Key and self.Mode == "Hold" then self:_fire(false) end
        Library:_HudRefresh()
    end
    function B:SetMode(m, silent)
        if not MODE_LETTER[m] then return end
        local old = self.Mode
        if old==m then return end
        self.Mode = m
        label()
        self:_fire(m=="Always")
        if not silent and spec.OnMode then call(spec.OnMode, m) end
        Library:_HudRefresh()
    end
    function B:StopListen()
        self.Listening = false
        if Library._Listening == self then Library._Listening = nil end
        tween(cst, { Color = WHITE, Transparency = 0.92 }, 0.2)
        label()
    end

    chip.MouseEnter:Connect(function() tween(chip, { BackgroundColor3 = Theme.FieldHover }, 0.15) end)
    chip.MouseLeave:Connect(function() tween(chip, { BackgroundColor3 = Theme.Field }, 0.15) end)
    connect(chip.MouseButton1Click, function()
        if B.Listening or (B._BoundAt and os.clock()-B._BoundAt<.2) then return end
        if Library._Listening then Library._Listening:StopListen() end
        B.Listening = true
        Library._Listening = B
        label()
        task.spawn(function()
            local on = true
            while B.Listening and chip.Parent do
                tween(cst, { Color = Theme.Accent, Transparency = on and 0 or 0.6 }, 0.45, Enum.EasingStyle.Sine)
                on = not on
                task.wait(0.45)
            end
        end)
    end)
    connect(chip.MouseButton2Click, function()
        if B.Listening or spec.NoBind or (B._BoundAt and os.clock()-B._BoundAt<.2) then return end
        B:SetMode(MODE_NEXT[B.Mode])
    end)
    onAccent(label)
    if not spec.NoBind then
        table.insert(Library._Binds, B)
        task.defer(function() Library:_HudRefresh() end)
        if B.Mode == "Always" then task.defer(function() if B.Mode=="Always" and chip.Parent then B:_fire(true) end end) end
    end
    return B
end

function Library:_HudRefresh()
    local w = self.Window
    if w and w.KeybindList then w.KeybindList:Refresh() end
end

----------------------------------------------------------------------
-- Color picker body (used inside popups)
----------------------------------------------------------------------
local PRESETS = { rgb(255, 255, 255), rgb(255, 77, 95), rgb(255, 150, 50), rgb(255, 214, 60), rgb(70, 220, 120), rgb(40, 200, 230), rgb(70, 130, 255), rgb(160, 100, 255), rgb(255, 100, 190) }

local function buildPicker(parent, init, onChange)
    local h, s, v = init:ToHSV()
    local frame = new("Frame", { Parent = parent, Size = UDim2.new(1, 0, 0, 236), BackgroundTransparency = 1 })
    local sv = new("Frame", { Parent = frame, Size = UDim2.new(1, 0, 0, 132), BackgroundColor3 = Color3.fromHSV(h, 1, 1) }, { corner(8) })
    new("Frame", { Parent = sv, Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE }, { corner(8), new("UIGradient", { Transparency = NumberSequence.new(0, 1) }) })
    new("Frame", { Parent = sv, Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK }, { corner(8), new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }) })
    local svMark = new("Frame", { Parent = sv, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = init, ZIndex = 3 }, {
        corner("full"), new("UIStroke", { Color = WHITE, Thickness = 2 }),
    })
    local hue = new("Frame", { Parent = frame, Position = UDim2.fromOffset(0, 144), Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = WHITE }, {
        corner("full"),
        new("UIGradient", { Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)), ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
            ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)), ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
            ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)), ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
            ColorSequenceKeypoint.new(1, Color3.fromHSV(0, 1, 1)),
        }) }),
    })
    local hueMark = new("Frame", { Parent = hue, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.fromHSV(h, 1, 1), ZIndex = 3 }, {
        corner("full"), new("UIStroke", { Color = WHITE, Thickness = 2 }),
    })
    local preview = new("Frame", { Parent = frame, Position = UDim2.fromOffset(0, 166), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = init }, { corner(8), stroke(WHITE, 0.85) })
    local hex = new("TextBox", {
        Parent = frame, Position = UDim2.fromOffset(36, 166), Size = UDim2.new(1, -36, 0, 28), BackgroundColor3 = Theme.Field,
        Text = "#" .. init:ToHex():upper(), ClearTextOnFocus = false, TextSize = 13, W = "SemiBold", PlaceholderText = "#RRGGBB / R,G,B",
        PlaceholderColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left,
    }, { corner(7), stroke(WHITE, 0.92), pad(10, 0, 10, 0) })
    local presets = new("Frame", { Parent = frame, Position = UDim2.fromOffset(0, 206), Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1 }, {
        new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
    })

    local function color() return Color3.fromHSV(h, s, v) end
    local function render()
        sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        svMark.Position = UDim2.fromScale(s, 1 - v)
        svMark.BackgroundColor3 = color()
        hueMark.Position = UDim2.fromScale(h, 0.5)
        hueMark.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        preview.BackgroundColor3 = color()
        if not hex:IsFocused() then hex.Text = "#" .. color():ToHex():upper() end
    end
    local function emit() render() onChange(color()) end
    dragRegion(sv, function(p)
        s = math.clamp((p.X - sv.AbsolutePosition.X) / math.max(sv.AbsoluteSize.X, 1), 0, 1)
        v = 1 - math.clamp((p.Y - sv.AbsolutePosition.Y) / math.max(sv.AbsoluteSize.Y, 1), 0, 1)
        emit()
    end, function() tween(svMark, { Size = UDim2.fromOffset(18, 18) }, 0.15) end, function() tween(svMark, { Size = UDim2.fromOffset(14, 14) }, 0.2) end)
    dragRegion(hue, function(p)
        h = math.clamp((p.X - hue.AbsolutePosition.X) / math.max(hue.AbsoluteSize.X, 1), 0, 0.999)
        emit()
    end, function() tween(hueMark, { Size = UDim2.fromOffset(18, 18) }, 0.15) end, function() tween(hueMark, { Size = UDim2.fromOffset(14, 14) }, 0.2) end)
    connect(hex.FocusLost, function()
        local t = hex.Text:gsub("%s", "")
        local c
        local r, g, b = t:match("^(%d+),(%d+),(%d+)$")
        if r then
            c = rgb(math.clamp(tonumber(r), 0, 255), math.clamp(tonumber(g), 0, 255), math.clamp(tonumber(b), 0, 255))
        else
            local hx = t:gsub("#", "")
            if #hx == 6 and tonumber(hx, 16) then
                local n = tonumber(hx, 16)
                c = rgb(math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256)
            end
        end
        if c then h, s, v = c:ToHSV() emit() else render() end
    end)
    for i, pc in ipairs(PRESETS) do
        local b = new("TextButton", { Parent = presets, LayoutOrder = i, Size = UDim2.fromOffset(20, 20), BackgroundColor3 = pc, Text = "" }, { corner(6), stroke(WHITE, 0.85) })
        b.MouseEnter:Connect(function() tween(b, { Size = UDim2.fromOffset(22, 22) }, 0.15) end)
        b.MouseLeave:Connect(function() tween(b, { Size = UDim2.fromOffset(20, 20) }, 0.15) end)
        b.MouseButton1Click:Connect(function() h, s, v = pc:ToHSV() emit() end)
    end
    render()
    return { Frame = frame, Refresh = function(c) h, s, v = c:ToHSV() render() end }
end

----------------------------------------------------------------------
-- 3D character view (ViewportFrame with a copy of the character)
----------------------------------------------------------------------
-- copy of a player's character that can live in a ViewportFrame: scripts, sounds, name tags and tools
-- removed, every part anchored so the pose stays as it was at the moment of copying
local function cloneCharacter(plr)
    local char = plr and plr.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return nil end
    local ok, copy = pcall(function()
        local archivable = char.Archivable
        char.Archivable = true
        local c = char:Clone()
        char.Archivable = archivable
        return c
    end)
    if not ok or not copy then return nil end
    for _, d in ipairs(copy:GetDescendants()) do
        if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("ForceField")
            or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Tool") then
            d:Destroy()
        elseif d:IsA("BasePart") then
            d.Anchored = true
        end
    end
    -- the copy is frozen mid-animation; rebuild the rest pose by putting every part where its joint
    -- says (C0/C1 without the animation Transform), walking outwards from the root
    local root = copy:FindFirstChild("HumanoidRootPart")
    local joints = {}
    for _, j in ipairs(copy:GetDescendants()) do
        if j:IsA("JointInstance") and j.Part0 and j.Part1 then table.insert(joints, j) end
    end
    local placed = { [root] = true }
    for _ = 1, 32 do
        local progress = false
        for _, j in ipairs(joints) do
            if placed[j.Part0] and not placed[j.Part1] then
                j.Part1.CFrame = j.Part0.CFrame * j.C0 * j.C1:Inverse()
                placed[j.Part1], progress = true, true
            elseif placed[j.Part1] and not placed[j.Part0] then
                j.Part0.CFrame = j.Part1.CFrame * j.C1 * j.C0:Inverse()
                placed[j.Part0], progress = true, true
            end
        end
        if not progress then break end
    end
    local hum = copy:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
    end
    copy:PivotTo(CFrame.new(0, 3, 0))
    return copy
end

-- loading ring: an accent circle whose bright arc keeps turning; returns a function that fades it out
local function spinner(parent, size, z)
    local ring = new("Frame", {
        Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size),
        BackgroundTransparency = 1, ZIndex = z,
    }, { corner("full") })
    local st = new("UIStroke", { Parent = ring, Thickness = math.max(2, size / 14), Color = Theme.Accent })
    trackAccent(st, "Color")
    local grad = new("UIGradient", { Parent = st, Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.15), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1),
    }) })
    local t = 0
    local conn = RunService.RenderStepped:Connect(function(dt)
        t += dt
        grad.Rotation = (t * 360) % 360
        st.Transparency = 0.15 + math.sin(t * 4) * 0.15
    end)
    table.insert(Library._Conns, conn)
    return function()
        tween(st, { Transparency = 1 }, 0.25)
        task.delay(0.26, function() conn:Disconnect() ring:Destroy() end)
    end
end

-- opts: Player (default LocalPlayer), HeadOnly (close-up of the head, no rotation), Yaw (starting angle),
-- OnFail (called when no character shows up within 10 s). A loading ring spins until the model is in.
-- drag turns the model; a flick keeps spinning and eases out, left alone it slowly turns by itself
local function characterView(parent, opts)
    opts = opts or {}
    local vp = new("ViewportFrame", {
        Parent = parent, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, LightColor = WHITE,
        Ambient = rgb(150, 150, 165), LightDirection = Vector3.new(-0.6, -1, -0.8), ZIndex = opts.ZIndex or 1,
    })
    local world = Instance.new("WorldModel")
    world.Parent = vp
    local cam = Instance.new("Camera")
    cam.FieldOfView = opts.HeadOnly and 22 or 30
    cam.Parent = vp
    vp.CurrentCamera = cam

    local model, centre, height
    -- the copy faces -Z, so the camera starts on that side (a bit to the right) to see the face, not the back
    local yaw, spin, idle, dragging = opts.Yaw or (math.pi - 0.35), 0, 2, false
    local function load()
        if model then model:Destroy() end
        model = cloneCharacter(opts.Player or LocalPlayer)
        if not model then return end
        model.Parent = world
        local head = model:FindFirstChild("Head")
        local root = model:FindFirstChild("HumanoidRootPart")
        if opts.HeadOnly and head then
            centre, height = head.Position, 2
        else
            -- frame the body itself: only parts sitting directly in the model (accessories live inside
            -- Accessory instances), so held weapons, wings or hats do not shrink or shift the figure
            local top, bottom = -math.huge, math.huge
            for _, p in ipairs(model:GetChildren()) do
                if p:IsA("BasePart") and p ~= root then
                    local half = p.Size.Y / 2
                    top = math.max(top, p.Position.Y + half)
                    bottom = math.min(bottom, p.Position.Y - half)
                end
            end
            if top == -math.huge then
                local cf, size = model:GetBoundingBox()
                top, bottom = cf.Position.Y + size.Y / 2, cf.Position.Y - size.Y / 2
            end
            local base = root and root.Position or Vector3.new(0, (top + bottom) / 2, 0)
            centre = Vector3.new(base.X, (top + bottom) / 2, base.Z)
            height = math.max(top - bottom, 3) * 1.12
        end
    end
    -- wait (up to 10 s) for the character and its full appearance, so the copy is not missing clothes/hats
    vp.ImageTransparency = 1
    -- (AbsoluteSize is still 0 while the window is being built, so the head ring sizes from the offset)
    local headSize = parent.Size.X.Offset > 0 and parent.Size.X.Offset or 32
    local stopSpin = spinner(parent, opts.HeadOnly and math.floor(headSize * 0.55 + 0.5) or 34, (opts.ZIndex or 1) + 1)
    task.spawn(function()
        local plr = opts.Player or LocalPlayer
        local t0 = os.clock()
        repeat
            local char = plr.Character
            local ready = char and char:FindFirstChild("HumanoidRootPart") and plr:HasAppearanceLoaded()
            if ready then break end
            task.wait(0.2)
        until not vp.Parent or os.clock() - t0 > 10
        if not vp.Parent then return end
        load()
        stopSpin()
        if model then
            tween(vp, { ImageTransparency = 0 }, 0.4)
        elseif opts.OnFail then
            call(opts.OnFail)
        end
    end)

    local hint
    if not opts.HeadOnly then
        hint = new("TextLabel", {
            Parent = parent, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(0, 14),
            AutomaticSize = Enum.AutomaticSize.X, Text = "drag to rotate", TextSize = 11, W = "Regular", TextColor3 = Theme.Dim, ZIndex = (opts.ZIndex or 1) + 1,
        })
        local grab = new("TextButton", { Parent = parent, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = (opts.ZIndex or 1) + 2 })
        local lastX, lastT
        dragRegion(grab, function(p)
            local now = os.clock()
            if lastX then
                local dx = p.X - lastX
                yaw -= dx * 0.012
                spin = -dx * 0.012 / math.max(now - lastT, 1 / 240)
            end
            lastX, lastT = p.X, now
        end, function()
            dragging, lastX, idle = true, nil, 0
            if hint then hint.Visible = false end
        end, function()
            dragging, idle = false, 0
        end)
    end

    local conn
    conn = RunService.RenderStepped:Connect(function(dt)
        if not vp.Parent then conn:Disconnect() return end
        if not centre or vp.AbsoluteSize.X < 2 then return end
        if opts.Active and not opts.Active() then return end -- page not shown: skip the camera work
        if not opts.HeadOnly and not dragging then
            spin *= math.exp(-dt * 3.2)
            idle += dt
            yaw += spin * dt + (idle > 1.4 and 0.38 * dt or 0)
        end
        local dist = (height * 0.5) / math.tan(math.rad(cam.FieldOfView) * 0.5) * (opts.HeadOnly and 1.25 or 1.18)
        local eye = centre + (CFrame.Angles(0, yaw, 0) * CFrame.new(0, opts.HeadOnly and 0.1 or 0.6, dist)).Position
        cam.CFrame = CFrame.lookAt(eye, centre)
    end)
    table.insert(Library._Conns, conn)

    local charConn = (opts.Player or LocalPlayer).CharacterAppearanceLoaded:Connect(function()
        task.wait(0.5)
        if vp.Parent then load() end
    end)
    table.insert(Library._Conns, charConn)
    vp.Destroying:Connect(function() conn:Disconnect() charConn:Disconnect() end)

    return { Viewport = vp, Refresh = load, HasModel = function() return model ~= nil end }
end

-- fills a round frame with the player's avatar: a live 3D head (loading ring meanwhile);
-- the first letter of the name only if no character turns up
local function fillAvatar(parent, textSize, z)
    local letter = new("TextLabel", { Parent = parent, Size = UDim2.fromScale(1, 1), Text = LocalPlayer.DisplayName:sub(1, 1):upper(), W = "Bold", TextSize = textSize or 15, ZIndex = z, Visible = false })
    trackAccent(letter, "TextColor3")
    local head = characterView(parent, { HeadOnly = true, ZIndex = z, OnFail = function() letter.Visible = true end })
    corner("full").Parent = head.Viewport
end

----------------------------------------------------------------------
-- Floating HUD panels (Fast Menu / Keybinds)
----------------------------------------------------------------------
local function makePanel(win, title, icon, defaultPos)
    local P = { Locked = false, Scale = 1, Shown = false }
    P.Frame = new("CanvasGroup", {
        Parent = win.Gui, Name = title, Position = defaultPos, Size = UDim2.fromOffset(200, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Side, Visible = false, GroupTransparency = 1, Active = true,
    }, { corner(10), stroke(WHITE, 0.9), vlist(0) })
    P.UIScale = new("UIScale", { Parent = P.Frame })
    local header = new("Frame", { Parent = P.Frame, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1 })
    local _, ic, isText = makeIcon(header, icon, 14, Theme.Accent, "•", UDim2.fromOffset(12, 17), Vector2.new(0, 0.5))
    onAccent(function() if isText then ic.TextColor3 = Theme.Accent else ic.ImageColor3 = Theme.Accent end end)
    new("TextLabel", { Parent = header, Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -40, 1, 0), Text = title, W = "SemiBold", TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left })
    local line = new("Frame", { Parent = header, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = WHITE })
    new("UIGradient", { Parent = line, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.85), NumberSequenceKeypoint.new(1, 1) }) })
    P.List = new("Frame", { Parent = P.Frame, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, { vlist(4), pad(8, 8, 8, 8) })
    dragify(header, P.Frame, function() return not P.Locked end)

    function P:SetVisible(b)
        b = b and true or false
        self.Shown = b
        if b then
            self.Frame.Visible = true
            tween(self.Frame, { GroupTransparency = 0 }, 0.3)
        else
            tween(self.Frame, { GroupTransparency = 1 }, 0.2)
            task.delay(0.21, function() if not self.Shown then self.Frame.Visible = false end end)
        end
    end
    function P:IsVisible() return self.Shown end
    function P:SetScale(n) self.Scale = math.clamp(tonumber(n) or 1, 0.5, 1.5) tween(self.UIScale, { Scale = self.Scale }, 0.2) end
    function P:GetScale() return self.Scale end
    function P:SetLocked(b) self.Locked = b and true or false end
    function P:SetPosition(p) if typeof(p) == "UDim2" then tween(self.Frame, { Position = p }, 0.3) end end
    function P:GetPosition() return self.Frame.Position end
    return P
end

local function clearList(list)
    for _, c in ipairs(list:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
end

local function miniSwitch(parent)
    local track = new("Frame", { Parent = parent, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(28, 16), BackgroundColor3 = Theme.Off }, { corner("full") })
    local on = new("Frame", { Parent = track, Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1 }, { corner("full") })
    trackGrad(new("UIGradient", { Parent = on }))
    local knob = new("Frame", { Parent = track, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = rgb(200, 200, 215), ZIndex = 2 }, { corner("full") })
    local cur = false
    onAccent(function() if cur then knob.BackgroundColor3 = contrast(Theme.Accent) end end)
    return function(val, instant)
        cur = val
        local t = instant and 0 or 0.25
        tween(on, { BackgroundTransparency = val and 0 or 1 }, t)
        tween(knob, { Position = val and UDim2.new(0, 15, 0.5, 0) or UDim2.new(0, 3, 0.5, 0), BackgroundColor3 = val and contrast(Theme.Accent) or rgb(200, 200, 215) }, t)
    end
end

local function buildFastMenu(win)
    local P = makePanel(win, "Fast Menu", "zap", UDim2.new(0, 20, 0.3, 0))
    P.SelToggles, P.SelButtons, P.Rows = {}, {}, {}

    function P:Refresh()
        clearList(self.List)
        self.Rows = {}
        local shown = 0
        for _, name in ipairs(Library._FastToggleOrder) do
            if table.find(self.SelToggles, name) then
                shown += 1
                local obj = Library._FastToggles[name]
                local row = new("TextButton", { Parent = self.List, LayoutOrder = shown, Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = Theme.Field, Text = "" }, { corner(7) })
                local lbl = new("TextLabel", { Parent = row, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -50, 1, 0), Text = name, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
                local upd = miniSwitch(row)
                local function set(v, instant)
                    upd(v, instant)
                    tween(lbl, { TextColor3 = v and Theme.Text or Theme.Sub }, instant and 0 or 0.2)
                end
                set(obj.Get(), true)
                self.Rows[name] = set
                row.MouseEnter:Connect(function() tween(row, { BackgroundColor3 = Theme.FieldHover }, 0.15) end)
                row.MouseLeave:Connect(function() tween(row, { BackgroundColor3 = Theme.Field }, 0.15) end)
                connect(row.MouseButton1Click, function() obj.Set(not obj.Get()) end)
            end
        end
        for _, name in ipairs(Library._FastButtonOrder) do
            if table.find(self.SelButtons, name) then
                shown += 1
                local entry = Library._FastButtons[name]
                local row = new("TextButton", { Parent = self.List, LayoutOrder = shown, Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = Theme.Field, Text = name, TextSize = 13, ClipsDescendants = true }, { corner(7), stroke(WHITE, 0.93) })
                row.MouseEnter:Connect(function() tween(row, { BackgroundColor3 = Theme.FieldHover }, 0.15) end)
                row.MouseLeave:Connect(function() tween(row, { BackgroundColor3 = Theme.Field }, 0.15) end)
                connect(row.MouseButton1Click, function()
                    ripple(row, ptr(), Theme.Accent)
                    entry.Fire()
                end)
            end
        end
        if shown == 0 then
            new("TextLabel", { Parent = self.List, Size = UDim2.new(1, 0, 0, 24), Text = "Select functions in Settings", TextColor3 = Theme.Dim, TextSize = 12 })
        end
    end
    local function norm(t)
        local out = {}
        for k, v in pairs(t or {}) do
            if type(k) == "number" then table.insert(out, tostring(v)) elseif v then table.insert(out, tostring(k)) end
        end
        return out
    end
    function P:SetToggles(t) self.SelToggles = norm(t) self:Refresh() if self.OnSel then self.OnSel() end end
    function P:SetButtons(t) self.SelButtons = norm(t) self:Refresh() if self.OnSel then self.OnSel() end end
    P:Refresh()
    return P
end

local function buildKeybindList(win)
    local P = makePanel(win, "Keybinds", "keyboard", UDim2.new(1, -230, 0.3, 0))
    P.Cache = {}
    local empty = new("TextLabel", { Parent = P.List, LayoutOrder = 9999, Size = UDim2.new(1, 0, 0, 22), Text = "No keybinds", TextColor3 = Theme.Dim, TextSize = 12 })
    function P:Refresh()
        local any = false
        for i, b in ipairs(Library._Binds) do
            local show = b.Key ~= nil or b.Mode == "Always"
            local c = self.Cache[b]
            if show and not c then
                local row = new("Frame", { Parent = self.List, Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1 })
                local dotGlow = new("ImageLabel", { Parent = row, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(22, 22), Image = IMG_GLOW, ImageTransparency = 1 })
                local dot = new("Frame", { Parent = row, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = Theme.Off }, { corner("full") })
                local nm = new("TextLabel", { Parent = row, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -86, 1, 0), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
                local kb = new("TextLabel", {
                    Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X,
                    BackgroundColor3 = Theme.Field, BackgroundTransparency = 0, TextSize = 11, W = "SemiBold", TextColor3 = Theme.Sub, RichText = true,
                }, { corner(5), pad(7, 0, 7, 0) })
                c = { Row = row, Dot = dot, Glow = dotGlow, Name = nm, Key = kb }
                self.Cache[b] = c
            end
            if c then
                any = any or show
                c.Row.Visible = show
                c.Row.LayoutOrder = i
                c.Name.Text = b.Name
                c.Key.Text = keyName(b.Key) .. ('  <font color="#%s">%s</font>'):format(Theme.Accent:ToHex(), MODE_LETTER[b.Mode])
                tween(c.Dot, { BackgroundColor3 = b.Active and Theme.Accent or Theme.Off }, 0.2)
                c.Glow.ImageColor3 = Theme.Accent
                tween(c.Glow, { ImageTransparency = b.Active and 0.3 or 1 }, 0.25)
                tween(c.Name, { TextColor3 = b.Active and Theme.Text or Theme.Dim }, 0.2)
            end
        end
        empty.Visible = not any
    end
    onAccent(function() P:Refresh() end)
    P:Refresh()
    return P
end

----------------------------------------------------------------------
-- Classes
----------------------------------------------------------------------
local Window, Tab, Column, Section = {}, {}, {}, {}
Window.__index, Tab.__index, Column.__index, Section.__index = Window, Tab, Column, Section

-- tab or sub-tab currently on screen (a sub-tab only when its tab is open and it is the selected one)
local function pageShown(tab)
    local win = tab.Window
    if tab.Parent then return win.CurrentTab == tab.Parent and tab.Parent.CurrentSub == tab end
    return win.CurrentTab == tab
end

local function nextOrder(sec) sec._n = (sec._n or 0) + 1 return sec._n end

-- flat row with hover highlight; returns row, name label
local function mkRow(sec, h, name, desc)
    if desc then h = h + 14 end
    local row = new("Frame", { Parent = sec.Content, LayoutOrder = nextOrder(sec), Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = WHITE, BackgroundTransparency = 1 }, { corner(8) })
    local lbl = new("TextLabel", {
        Parent = row, Position = UDim2.fromOffset(10, desc and 8 or 0), Size = UDim2.new(1, -20, 0, desc and 18 or h), Text = name,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    })
    if desc then
        new("TextLabel", { Parent = row, Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -78, 0, 14), Text = desc, TextSize = 12, W = "Regular", TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
    end
    row.MouseEnter:Connect(function() tween(row, { BackgroundTransparency = 0.965 }, 0.18) end)
    row.MouseLeave:Connect(function() tween(row, { BackgroundTransparency = 1 }, 0.25) end)
    return row, lbl
end

-- right-aligned controls; when label is given, the label stretches up to the controls (re-fits when chips/swatches are added)
local function rightBox(row, label, labelX)
    local box = new("Frame", {
        Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1, ZIndex = 3,
    }, { new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
    if label then
        local function fit()
            local w = box.AbsoluteSize.X / effScale()
            label.Size = UDim2.new(1, -(labelX or 10) - w - 18, 0, label.Size.Y.Offset)
        end
        box:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
        fit()
    end
    return box
end

local function attachTip(obj, text)
    if not text or text == "" then return end
    obj.MouseEnter:Connect(function()
        Library._tipTarget = obj
        task.delay(0.45, function()
            if Library._tipTarget == obj and Library.Window then Library.Window:_ShowTip(text) end
        end)
    end)
    obj.MouseLeave:Connect(function()
        if Library._tipTarget == obj then
            Library._tipTarget = nil
            if Library.Window then Library.Window:_HideTip() end
        end
    end)
end

local function finish(sec, row, name, cfg)
    sec.Window:_AddSearch(name, row, sec)
    attachTip(row, cfg.Tooltip)
end

local function flagFor(cfg, name)
    if cfg.NoConfig then return nil end
    return uniqueFlag(cfg.Flag or name)
end

local function parseColor(c)
    if typeof(c) == "Color3" then return c end
    if type(c) == "table" and c.r then return Color3.new(c.r, c.g, c.b) end
    return nil
end

-- field box (dropdown / textbox style)
local function field(parent, widthScale, minW)
    local f = new("TextButton", {
        Parent = parent, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(widthScale or 0.5, -8, 0, 28),
        BackgroundColor3 = Theme.Field, Text = "", ZIndex = 3,
    }, { corner(7), new("UISizeConstraint", { MinSize = Vector2.new(minW or 110, 28) }) })
    local st = stroke(WHITE, 0.92)
    st.Parent = f
    f.MouseEnter:Connect(function() tween(f, { BackgroundColor3 = Theme.FieldHover }, 0.15) end)
    f.MouseLeave:Connect(function() tween(f, { BackgroundColor3 = Theme.Field }, 0.15) end)
    return f, st
end

----------------------------------------------------------------------
-- Section
----------------------------------------------------------------------
local function createSection(tab, colFrame, cfg)
    cfg = cfg or {}
    -- every section collapses unless explicitly disabled with Collapsible = false
    local sec = setmetatable({ Tab = tab, Window = tab.Window, Name = cfg.Name or "Section", Collapsible = cfg.Collapsible ~= false, Collapsed = false, Callback = cfg.Callback }, Section)
    local HEAD = 44
    -- explicit height (not AutomaticSize): AutomaticSize also counts the clipped content, so a collapsed card would keep its full height
    local frame = new("Frame", { Parent = colFrame, LayoutOrder = #tab.Sections + 1, Size = UDim2.new(1, 0, 0, HEAD), BackgroundColor3 = Theme.Card, ClipsDescendants = true }, { corner(12), stroke(WHITE, 0.93) })
    new("UIGradient", { Parent = frame, Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(205, 205, 215)) })
    sec.Frame = frame
    local header = new("TextButton", { Parent = frame, Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Text = "" })
    local tx = 16
    if cfg.Icon then
        local _, ic, isText = makeIcon(header, cfg.Icon, 16, Theme.Accent, nil, UDim2.fromOffset(16, 22), Vector2.new(0, 0.5))
        onAccent(function() if isText then ic.TextColor3 = Theme.Accent else ic.ImageColor3 = Theme.Accent end end)
        tx = 40
    else
        local dot = new("Frame", { Parent = header, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = Theme.Accent }, { corner("full") })
        trackAccent(dot, "BackgroundColor3")
        tx = 30
    end
    new("TextLabel", { Parent = header, Position = UDim2.fromOffset(tx, 0), Size = UDim2.new(1, -tx - 40, 1, 0), Text = sec.Name, W = "SemiBold", TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
    local chevObj, chevText
    if sec.Collapsible then
        local _, ic, isText = makeIcon(header, "chevron-down", 16, Theme.Sub, "v", UDim2.new(1, -16, 0.5, 0), Vector2.new(1, 0.5))
        chevObj, chevText = ic, isText
        header.MouseEnter:Connect(function() tintIcon(chevObj, chevText, Theme.Text) end)
        header.MouseLeave:Connect(function() tintIcon(chevObj, chevText, Theme.Sub) end)
    end
    local sep = new("Frame", { Parent = frame, Position = UDim2.new(0, 14, 0, 43), Size = UDim2.new(1, -28, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.94 })
    local holder = new("Frame", { Parent = frame, Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, ClipsDescendants = true })
    local content = new("Frame", { Parent = holder, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
    local layout = vlist(2)
    layout.Parent = content
    pad(6, 6, 6, 0).Parent = content
    sec.Content, sec.Holder = content, holder

    local function target() return layout.AbsoluteContentSize.Y / effScale() + 14 end
    local function sync()
        if sec.Collapsed or sec._anim then return end
        local h = target()
        holder.Size = UDim2.new(1, 0, 0, h)
        frame.Size = UDim2.new(1, 0, 0, HEAD + h)
    end
    sec.Sync = sync
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(sync)

    function sec:SetCollapsed(v, animate)
        v = v and true or false
        if v == self.Collapsed then return end
        self.Collapsed = v
        if chevObj then tween(chevObj, { Rotation = v and -90 or 0 }, 0.3) end
        tween(sep, { BackgroundTransparency = v and 1 or 0.94 }, 0.2)
        local goal = v and 0 or target()
        if animate == false then
            holder.Size = UDim2.new(1, 0, 0, goal)
            frame.Size = UDim2.new(1, 0, 0, HEAD + goal)
        else
            self._anim = true
            -- holder keeps its full height while closing so content slides under the card edge
            if not v then holder.Size = UDim2.new(1, 0, 0, goal) end
            local tw = tween(frame, { Size = UDim2.new(1, 0, 0, HEAD + goal) }, 0.35)
            tw.Completed:Once(function()
                self._anim = false
                if self.Collapsed then holder.Size = UDim2.new(1, 0, 0, 0) end
                sync()
            end)
        end
        call(self.Callback, v)
    end
    function sec:IsCollapsed() return self.Collapsed end

    if sec.Collapsible then
        connect(header.MouseButton1Click, function() sec:SetCollapsed(not sec.Collapsed, true) end)
        if cfg.Collapsed then sec:SetCollapsed(true, false) end
        if cfg.Flag then
            Library:_Register(uniqueFlag(cfg.Flag), function() return sec.Collapsed end, function(v) sec:SetCollapsed(v, false) end)
        end
    end
    table.insert(tab.Sections, sec)
    return sec
end

function Column:CreateSection(cfg) return createSection(self.Tab, self.Frame, cfg) end

----------------------------------------------------------------------
-- Elements
----------------------------------------------------------------------
function Section:AddLabel(text)
    local lbl = new("TextLabel", {
        Parent = self.Content, LayoutOrder = nextOrder(self), Size = UDim2.new(1, 0, 0, 20), AutomaticSize = Enum.AutomaticSize.Y,
        Text = tostring(text or ""), TextColor3 = Theme.Sub, TextSize = 13, W = "Regular", TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, RichText = true,
    }, { pad(10, 2, 10, 2) })
    return API({}, { Set = function(t) lbl.Text = tostring(t) end })
end

function Section:AddDivider()
    local f = new("Frame", { Parent = self.Content, LayoutOrder = nextOrder(self), Size = UDim2.new(1, 0, 0, 9), BackgroundTransparency = 1 })
    new("Frame", { Parent = f, Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(1, -20, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.93 })
end

function Section:AddButton(cfg)
    cfg = cfg or {}
    local name = cfg.Name or "Button"
    local primary = cfg.Primary
    local wrap = new("Frame", { Parent = self.Content, LayoutOrder = nextOrder(self), Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 })
    local row = new("TextButton", {
        Parent = wrap, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -8, 0, 32),
        BackgroundColor3 = primary and WHITE or Theme.Field, Text = "", ClipsDescendants = true, ZIndex = 2,
    }, { corner(8) })
    local scale = new("UIScale", { Parent = row })
    local st = stroke(WHITE, primary and 0.8 or 0.92)
    st.Parent = row
    if primary then trackGrad(new("UIGradient", { Parent = row, Rotation = 15 })) end
    local inner = new("Frame", { Parent = row, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, { hlist(8, Enum.HorizontalAlignment.Center) })
    local iconObj, iconText
    if cfg.Icon then
        local h
        h, iconObj, iconText = makeIcon(inner, cfg.Icon, 15, Theme.Text, nil)
        h.LayoutOrder = 1
    end
    local lbl = new("TextLabel", { Parent = inner, LayoutOrder = 2, Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, Text = name, W = "SemiBold", ZIndex = 3 })
    onAccent(function()
        if primary then
            local c = contrast(Theme.Accent)
            lbl.TextColor3 = c
            if iconObj then if iconText then iconObj.TextColor3 = c else iconObj.ImageColor3 = c end end
        end
    end)
    row.MouseEnter:Connect(function()
        if primary then tween(st, { Transparency = 0.6 }, 0.2)
        else tween(row, { BackgroundColor3 = Theme.FieldHover }, 0.15) tween(st, { Transparency = 0.85 }, 0.15) end
    end)
    row.MouseLeave:Connect(function()
        tween(scale, { Scale = 1 }, 0.3)
        if primary then tween(st, { Transparency = 0.8 }, 0.25)
        else tween(row, { BackgroundColor3 = Theme.Field }, 0.2) tween(st, { Transparency = 0.92 }, 0.2) end
    end)
    connect(row.MouseButton1Down, function()
        ripple(row, ptr(), primary and WHITE or Theme.Accent)
        tween(scale, { Scale = 0.97 }, 0.1, Enum.EasingStyle.Quad)
    end)
    connect(row.MouseButton1Up, function() tween(scale, { Scale = 1 }, 0.35) end)
    local function fire() call(cfg.Callback) end
    connect(row.MouseButton1Click, fire)
    self.Window:_AddSearch(name, wrap, self)
    attachTip(row, cfg.Tooltip)
    if not cfg.NoFastMenu then Library:_RegFastButton(name, fire) end
    return API({}, { SetText = function(t) lbl.Text = tostring(t) end, Fire = fire })
end

function Library:_RegFastButton(name, fire)
    if not self._FastButtons[name] then table.insert(self._FastButtonOrder, name) end
    self._FastButtons[name] = { Fire = fire }
    for _, f in ipairs(self._FastChanged) do pcall(f) end
end
function Library:_RegFastToggle(name, obj)
    if not self._FastToggles[name] then table.insert(self._FastToggleOrder, name) end
    self._FastToggles[name] = obj
    for _, f in ipairs(self._FastChanged) do pcall(f) end
end

function Section:AddToggle(cfg)
    cfg = cfg or {}
    local win = self.Window
    local name = cfg.Name or "Toggle"
    local row, label = mkRow(self, 36, name, cfg.Description)
    local xo = 10
    local iconObj, iconText
    if cfg.Icon then
        local _
        _, iconObj, iconText = makeIcon(row, cfg.Icon, 16, Theme.Sub, nil, UDim2.new(0, 10, 0, cfg.Description and 17 or 18), Vector2.new(0, 0.5))
        xo = 34
        label.Position = UDim2.new(0, xo, 0, label.Position.Y.Offset)
    end
    label.TextColor3 = Theme.Sub
    local click = new("TextButton", { Parent = row, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 1 })
    local right = rightBox(row, label, xo)

    local sw = new("Frame", { Parent = right, LayoutOrder = 10, Size = UDim2.fromOffset(40, 22), BackgroundTransparency = 1, ZIndex = 3 })
    local track = new("Frame", { Parent = sw, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Off, ZIndex = 3 }, { corner("full"), stroke(WHITE, 0.92) })
    local on = new("Frame", { Parent = track, Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 3 }, { corner("full") })
    trackGrad(new("UIGradient", { Parent = on }))
    local knob = new("Frame", { Parent = track, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = rgb(190, 190, 205), ZIndex = 4 }, { corner("full") })

    local obj = { Value = false }
    local listeners = {}
    local function knobPos() return obj.Value and UDim2.new(0, 40 - 3 - 16, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) end
    onAccent(function() if obj.Value then knob.BackgroundColor3 = contrast(Theme.Accent) end end)
    local function render(anim)
        local t = anim and 0.16 or 0
        tween(on, { BackgroundTransparency = obj.Value and 0 or 1 }, t, Enum.EasingStyle.Quad)
        tween(knob, { Position = knobPos(), BackgroundColor3 = obj.Value and contrast(Theme.Accent) or rgb(190, 190, 205) }, anim and 0.2 or 0, Enum.EasingStyle.Quart)
        tween(label, { TextColor3 = obj.Value and Theme.Text or Theme.Sub }, t, Enum.EasingStyle.Quad)
        if iconObj then tintIcon(iconObj, iconText, obj.Value and Theme.Accent or Theme.Sub, t) end
    end
    local function set(v, silent)
        v = v and true or false
        if v == obj.Value then return end
        obj.Value = v
        render(true)
        for _, f in ipairs(listeners) do call(f, v) end
        if not silent then call(cfg.Callback, v) end
    end
    onAccent(function() if iconObj and obj.Value then tintIcon(iconObj, iconText, Theme.Accent, 0) end end)
    if cfg.Default then
        obj.Value = true
        render(false)
        task.defer(function()
            for _, f in ipairs(listeners) do call(f, true) end
            call(cfg.Callback, true)
        end)
    else
        render(false)
    end
    -- react on press for mouse (no release wait); on release for touch so scrolling does not toggle
    local touchStart
    connect(click.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            set(not obj.Value)
        elseif i.UserInputType == Enum.UserInputType.Touch then
            touchStart = i.Position
        end
    end)
    connect(click.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.Touch and touchStart and (i.Position - touchStart).Magnitude < 10 then
            set(not obj.Value)
        end
        touchStart = nil
    end)
    local flag = flagFor(cfg, name)
    if flag then Library:_Register(flag, function() return obj.Value end, function(v) set(v) end) end

    API(obj, {
        Set = set,
        Get = function() return obj.Value end,
        AddListener = function(fn) table.insert(listeners, fn) end,
    })
    if not cfg.NoFastMenu then
        Library:_RegFastToggle(name, obj)
        table.insert(listeners, function(v)
            local fm = win.FastMenu
            if fm and fm.Rows[name] then fm.Rows[name](v) end
        end)
    end

    function obj.AddColorPicker(a, b)
        local c2 = (a == obj) and b or a
        c2 = c2 or {}
        local color = parseColor(c2.Default) or WHITE
        local swatch = new("TextButton", { Parent = right, LayoutOrder = 2, Size = UDim2.fromOffset(24, 18), BackgroundColor3 = color, Text = "", ZIndex = 4 }, { corner(6), stroke(WHITE, 0.8) })
        local ref = {}
        local function cset(c, silent)
            c = parseColor(c)
            if not c then return end
            color = c
            swatch.BackgroundColor3 = c
            if win._popup and win._popup.Anchor == swatch and win._popup.Picker then win._popup.Picker.Refresh(c) end
            if not silent then call(c2.Callback, c) end
        end
        connect(swatch.MouseButton1Click, function()
            win:_OpenColorPopup(swatch, function() return color end, function(c) color = c swatch.BackgroundColor3 = c call(c2.Callback, c) end)
        end)
        local f2 = (not c2.NoConfig) and uniqueFlag(c2.Flag or ((flag or name) .. "_Color")) or nil
        if f2 then Library:_Register(f2, function() return color end, function(v) cset(v) end) end
        return API(ref, { Set = cset, Get = function() return color end })
    end

    function obj.AddKeybind(a, b)
        local c2 = (a == obj) and b or a
        c2 = c2 or {}
        local ref = {}
        local bind = createBind({
            Name = name, Key = c2.Default, Mode = c2.Mode, Parent = right, Order = 1, ZIndex = 4,
            OnActive = function(v) set(v) end,
        })
        bind.Active = obj.Value
        table.insert(listeners, function(v) bind.Active = v Library:_HudRefresh() end)
        local f2 = (not c2.NoConfig) and uniqueFlag((flag or name) .. "_Key") or nil
        if f2 then
            Library:_Register(f2, function() return { Key = bind.Key or "None", Mode = bind.Mode } end, function(v)
                if type(v) == "table" then
                    bind:SetKey(v.Key, true)
                    if v.Mode then bind:SetMode(v.Mode, true) end
                end
            end)
        end
        return API(ref, {
            Set = function(k) bind:SetKey(k) end, Get = function() return bind.Key end,
            SetMode = function(m) bind:SetMode(m) end, GetMode = function() return bind.Mode end,
        })
    end

    finish(self, row, name, cfg)
    return obj
end

function Section:AddSlider(cfg)
    cfg = cfg or {}
    local name = cfg.Name or "Slider"
    local min, max = cfg.Min or 0, cfg.Max or 100
    local dec = cfg.Decimals or 0
    local suffix = cfg.Suffix or ""
    local row, label = mkRow(self, 54, name, nil)
    label.Size = UDim2.new(1, -100, 0, 30)
    label.Position = UDim2.fromOffset(10, 2)
    local pill = new("Frame", {
        Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Field, ZIndex = 3,
    }, { corner(6), stroke(WHITE, 0.93), new("UISizeConstraint", { MinSize = Vector2.new(42, 22) }) })
    local box = new("TextBox", {
        Parent = pill, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Text = "",
        TextColor3 = Theme.Text, TextSize = 13, W = "SemiBold", ClearTextOnFocus = true, ZIndex = 4,
    }, { pad(8, 0, 8, 0) })
    local bar = new("Frame", { Parent = row, Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -24, 0, 6), BackgroundColor3 = Theme.Off }, { corner("full") })
    local fill = new("Frame", { Parent = bar, Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE }, { corner("full") })
    trackGrad(new("UIGradient", { Parent = fill }))
    local kglow = new("ImageLabel", { Parent = fill, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(40, 40), Image = IMG_GLOW, ImageTransparency = 1, ZIndex = 2 })
    trackAccent(kglow, "ImageColor3")
    local knob = new("Frame", { Parent = fill, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = WHITE, ZIndex = 3 }, { corner("full") })
    local kst = new("UIStroke", { Parent = knob, Thickness = 2, Color = Theme.Accent })
    trackAccent(kst, "Color")
    local hit = new("TextButton", { Parent = row, Position = UDim2.fromOffset(4, 28), Size = UDim2.new(1, -8, 0, 24), BackgroundTransparency = 1, Text = "", ZIndex = 5 })

    local value = min
    local dragging, hovering = false, false
    local function round(x) local m = 10 ^ dec return math.floor(x * m + 0.5) / m end
    local function fmt(x) return tostring(round(x)) .. suffix end
    local function render(anim)
        local r = (max > min) and (value - min) / (max - min) or 0
        tween(fill, { Size = UDim2.fromScale(r, 1) }, anim and 0.18 or 0)
        if not box:IsFocused() then box.Text = fmt(value) end
    end
    local function knobState()
        local sz = dragging and 18 or (hovering and 16 or 14)
        tween(knob, { Size = UDim2.fromOffset(sz, sz) }, 0.2)
        tween(kglow, { ImageTransparency = dragging and 0.35 or (hovering and 0.7 or 1) }, 0.2)
    end
    local function set(v, silent)
        v = tonumber(v)
        if not v then return end
        v = math.clamp(round(v), min, max)
        local changed = v ~= value
        value = v
        render(true)
        if changed and not silent then call(cfg.Callback, value) end
    end
    value = cfg.Default and math.clamp(round(cfg.Default), min, max) or min
    render(false)
    hit.MouseEnter:Connect(function() hovering = true knobState() end)
    hit.MouseLeave:Connect(function() hovering = false knobState() end)
    dragRegion(hit, function(p)
        local r = math.clamp((p.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        set(min + (max - min) * r)
    end, function() dragging = true knobState() end, function() dragging = false knobState() end)
    connect(box.Focused, function()
        box.Text = tostring(value)
        tween(pill, { BackgroundColor3 = Theme.FieldHover }, 0.15)
        box.TextColor3 = Theme.Accent
    end)
    connect(box.FocusLost, function()
        box.TextColor3 = Theme.Text
        tween(pill, { BackgroundColor3 = Theme.Field }, 0.15)
        local n = tonumber((box.Text:gsub("[^%d%.%-]", "")))
        if n then set(n) end
        box.Text = fmt(value)
    end)
    local flag = flagFor(cfg, name)
    if flag then Library:_Register(flag, function() return value end, function(v) set(v) end) end
    finish(self, row, name, cfg)
    return API({}, { Set = set, Get = function() return value end })
end

local function dropdownCore(self, cfg, multi)
    local win = self.Window
    local name = cfg.Name or (multi and "Multi Dropdown" or "Dropdown")
    local options = cfg.Options or {}
    local row, label = mkRow(self, 38, name, cfg.Description)
    label.Size = UDim2.new(0.5, -14, 0, label.Size.Y.Offset)
    local fld = field(row, 0.5, 120)
    local valLbl = new("TextLabel", {
        Parent = fld, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -34, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
        TextColor3 = Theme.Sub, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4,
    })
    local _, chev, chevText = makeIcon(fld, "chevron-down", 14, Theme.Sub, "v", UDim2.new(1, -10, 0.5, 0), Vector2.new(1, 0.5))
    chev.Parent.ZIndex = 4
    chev.ZIndex = 4

    local selected = {}
    local single = nil
    local max = cfg.Max
    local popupApi
    -- cfg.OptionFont(option) -> font family: each option (and the picked value) is drawn in its own font, like a
    -- font picker. Those labels are marked OwnFont so switching the menu font leaves them alone.
    local fontOf = cfg.OptionFont
    local function optionFace(o, weight)
        if not fontOf then return F(weight) end
        return Font.new(fontOf(o) or FONT, Enum.FontWeight[weight])
    end
    if fontOf then valLbl:SetAttribute("OwnFont", true) end

    local function selectedArray()
        local out = {}
        for _, o in ipairs(options) do if selected[o] then table.insert(out, o) end end
        return out
    end
    local function count() local n = 0 for _ in pairs(selected) do n += 1 end return n end
    local function render()
        if multi then
            local arr = selectedArray()
            valLbl.Text = #arr == 0 and (cfg.Placeholder or "None") or (#arr <= 2 and table.concat(arr, ", ") or (#arr .. " selected"))
            valLbl.TextColor3 = #arr > 0 and Theme.Text or Theme.Dim
        else
            valLbl.Text = single ~= nil and tostring(single) or (cfg.Placeholder or "Select...")
            valLbl.TextColor3 = single ~= nil and Theme.Text or Theme.Dim
            if fontOf then valLbl.FontFace = optionFace(single, "Medium") end
        end
        if popupApi then popupApi.Render() end
    end
    local function isOn(o) if multi then return selected[o] == true end return single == o end
    local function choose(o)
        if multi then
            if selected[o] then selected[o] = nil
            else
                if max and count() >= max then
                    win:Notify({ Title = name, Text = ("Maximum %d options"):format(max), Type = "warning", Sound = false, Duration = 2 })
                    return
                end
                selected[o] = true
            end
            render()
            call(cfg.Callback, selectedArray())
        else
            single = o
            render()
            call(cfg.Callback, o)
            win:_ClosePopup()
        end
    end

    connect(fld.MouseButton1Click, function()
        if win._popup and win._popup.Anchor == fld then win:_ClosePopup() return end
        local ITEM = 30
        local hasSearch = #options > 7
        local listH = math.min(#options, 7) * (ITEM + 2) + 8
        local H = listH + (hasSearch and 38 or 0)
        win:_OpenPopup(fld, math.max(fld.AbsoluteSize.X / effScale(), 180), H, function(body)
            local query = ""
            local search
            if hasSearch then
                search = new("TextBox", {
                    Parent = body, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 28), BackgroundColor3 = Theme.Field, Text = "",
                    PlaceholderText = "Search...", PlaceholderColor3 = Theme.Dim, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
                }, { corner(7), pad(10, 0, 10, 0), stroke(WHITE, 0.93) })
            end
            local list = new("ScrollingFrame", {
                Parent = body, Position = UDim2.fromOffset(0, hasSearch and 38 or 0), Size = UDim2.new(1, 0, 1, hasSearch and -38 or 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 2,
            }, { vlist(2), pad(4, 4, 4, 4) })
            trackAccent(list, "ScrollBarImageColor3")
            -- on phones the list is moved only by the code below, so the built-in scroll can't fight it
            if UIS.TouchEnabled and not UIS.MouseEnabled then list.ScrollingEnabled = false end
            local touch, touchY, startY, dragged = nil, 0, 0, false
            local cBegan, cChanged, cEnded
            local function drop() cBegan:Disconnect() cChanged:Disconnect() cEnded:Disconnect() end
            cBegan = UIS.InputBegan:Connect(function(i)
                if not list.Parent then drop() return end
                if i.UserInputType == Enum.UserInputType.Touch and inside(list, ptr(i)) then
                    touch, touchY, startY, dragged = i, i.Position.Y, list.CanvasPosition.Y, false
                end
            end)
            cChanged = UIS.InputChanged:Connect(function(i)
                if not list.Parent then drop() return end
                if i ~= touch then return end
                local d = i.Position.Y - touchY
                if math.abs(d) > 6 then dragged = true end
                if dragged then
                    local maxY = math.max(0, list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y)
                    list.CanvasPosition = Vector2.new(0, math.clamp(startY - d, 0, maxY))
                end
            end)
            cEnded = UIS.InputEnded:Connect(function(i)
                if not list.Parent then drop() return end
                if i == touch then touch = nil task.defer(function() dragged = false end) end
            end)
            local items = {}
            for i, o in ipairs(options) do
                local b = new("TextButton", { Parent = list, LayoutOrder = i, Size = UDim2.new(1, 0, 0, ITEM), BackgroundColor3 = WHITE, BackgroundTransparency = 1, Text = "" }, { corner(6) })
                local t = new("TextLabel", { Parent = b, Position = UDim2.fromOffset(multi and 32 or 10, 0), Size = UDim2.new(1, -44, 1, 0), Text = tostring(o), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
                if fontOf then t:SetAttribute("OwnFont", true) end
                local mark, markIcon, markText
                if multi then
                    mark = new("Frame", { Parent = b, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 1 }, { corner(5) })
                    local mst = stroke(WHITE, 0.75)
                    mst.Parent = mark
                    local _
                    _, markIcon, markText = makeIcon(mark, "check", 12, WHITE, "✓")
                    items[o] = { Btn = b, Text = t, Mark = mark, Stroke = mst, Icon = markIcon, IconText = markText }
                else
                    local _
                    _, markIcon, markText = makeIcon(b, "check", 14, Theme.Accent, "•", UDim2.new(1, -10, 0.5, 0), Vector2.new(1, 0.5))
                    items[o] = { Btn = b, Text = t, Icon = markIcon, IconText = markText }
                end
                b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0.95 }, 0.12) end)
                b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 1 }, 0.15) end)
                b.MouseButton1Click:Connect(function() if not dragged then choose(o) end end)
            end
            local function renderItems(instant)
                local t = instant and 0 or 0.18
                for o, it in pairs(items) do
                    local sel = isOn(o)
                    it.Btn.Visible = query == "" or tostring(o):lower():find(query, 1, true) ~= nil
                    tween(it.Text, { TextColor3 = sel and Theme.Text or Theme.Sub }, t)
                    it.Text.FontFace = optionFace(o, sel and "SemiBold" or "Medium")
                    if multi then
                        tween(it.Mark, { BackgroundTransparency = sel and 0 or 1, BackgroundColor3 = Theme.Accent }, t)
                        tween(it.Stroke, { Transparency = sel and 1 or 0.75 }, t)
                        if it.IconText then it.Icon.TextTransparency = sel and 0 or 1 else tween(it.Icon, { ImageTransparency = sel and 0 or 1 }, t) end
                    else
                        if it.IconText then it.Icon.TextTransparency = sel and 0 or 1 else
                            it.Icon.ImageColor3 = Theme.Accent
                            tween(it.Icon, { ImageTransparency = sel and 0 or 1 }, t)
                        end
                    end
                end
            end
            if search then
                search:GetPropertyChangedSignal("Text"):Connect(function()
                    query = search.Text:lower()
                    renderItems(true)
                end)
            end
            renderItems(true)
            popupApi = { Render = function() renderItems(false) end }
        end, function()
            popupApi = nil
            tween(chev, { Rotation = 0 }, 0.25)
        end, nil, math.min(H, (hasSearch and 38 or 0) + 3 * (ITEM + 2) + 8))
        tween(chev, { Rotation = 180 }, 0.25)
    end)

    if multi then
        for _, o in ipairs(cfg.Default or {}) do if table.find(options, o) then selected[o] = true end end
    elseif cfg.Default ~= nil and table.find(options, cfg.Default) then
        single = cfg.Default
    end
    render()

    local api = {}
    local function set(v, silent)
        if multi then
            selected = {}
            for _, o in ipairs(type(v) == "table" and v or {}) do
                if table.find(options, o) and (not max or count() < max) then selected[o] = true end
            end
            render()
            if not silent then call(cfg.Callback, selectedArray()) end
        elseif v == nil or table.find(options, v) then
            single = v
            render()
            if not silent then call(cfg.Callback, single) end
        end
    end
    local function refresh(newOptions, keep)
        options = newOptions or {}
        if multi then
            if keep then
                for o in pairs(selected) do if not table.find(options, o) then selected[o] = nil end end
            else
                selected = {}
            end
        elseif not keep or (single ~= nil and not table.find(options, single)) then
            single = nil
        end
        if win._popup and win._popup.Anchor == fld then win:_ClosePopup() end
        render()
    end
    local fns = { Set = set, Refresh = refresh, Get = function() if multi then return selectedArray() end return single end }
    if multi then
        fns.SelectAll = function()
            selected = {}
            for _, o in ipairs(options) do if not max or count() < max then selected[o] = true end end
            render()
            call(cfg.Callback, selectedArray())
        end
        fns.ClearAll = function() selected = {} render() call(cfg.Callback, selectedArray()) end
        fns.IsSelected = function(o) return selected[o] == true end
    end
    API(api, fns)
    local flag = flagFor(cfg, name)
    if flag then Library:_Register(flag, fns.Get, function(v) set(v) end) end
    finish(self, row, name, cfg)
    return api
end

function Section:AddDropdown(cfg) return dropdownCore(self, cfg or {}, false) end
function Section:AddMultiDropdown(cfg) return dropdownCore(self, cfg or {}, true) end

function Section:AddTextbox(cfg)
    cfg = cfg or {}
    local name = cfg.Name or "Textbox"
    local row, label = mkRow(self, 38, name, cfg.Description)
    label.Size = UDim2.new(0.45, -14, 0, label.Size.Y.Offset)
    local fld, st = field(row, 0.55, 120)
    local box = new("TextBox", {
        Parent = fld, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = tostring(cfg.Default or ""),
        PlaceholderText = cfg.Placeholder or "", PlaceholderColor3 = Theme.Dim, TextSize = 13,
        ClearTextOnFocus = cfg.ClearOnFocus and true or false, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4,
    }, { pad(10, 0, 10, 0) })
    connect(box.Focused, function() tween(st, { Color = Theme.Accent, Transparency = 0.2 }, 0.2) end)
    if cfg.Numeric then
        connect(box:GetPropertyChangedSignal("Text"), function()
            local t = box.Text:gsub("[^%d%.%-]", "")
            if t ~= box.Text then box.Text = t end
        end)
    end
    connect(box.FocusLost, function()
        tween(st, { Color = WHITE, Transparency = 0.92 }, 0.2)
        call(cfg.Callback, box.Text)
    end)
    local function set(t, silent)
        box.Text = tostring(t or "")
        if not silent then call(cfg.Callback, box.Text) end
    end
    local flag = flagFor(cfg, name)
    if flag then Library:_Register(flag, function() return box.Text end, function(v) set(v) end) end
    finish(self, row, name, cfg)
    return API({}, { Set = set, Get = function() return box.Text end })
end

function Section:AddKeybind(cfg)
    cfg = cfg or {}
    local name = cfg.Name or "Keybind"
    local row, label = mkRow(self, 36, name, cfg.Description)
    local right = rightBox(row, label)
    local bind = createBind({
        Name = name, Key = cfg.Default, Mode = cfg.Mode, Parent = right, NoBind = cfg.NoBind, ZIndex = 4,
        OnActive = function(v) call(cfg.Callback, v) end,
        OnKey = function(k) call(cfg.ChangedCallback, k) end,
        OnMode = function(m) call(cfg.ModeCallback, m) end,
    })
    local fns = {
        Set = function(k, silent) bind:SetKey(k, silent) end,
        Get = function() return bind.Key end,
        SetMode = function(m) bind:SetMode(m) end,
        GetMode = function() return bind.Mode end,
        GetActive = function() return bind.Active end,
    }
    local flag = flagFor(cfg, name)
    if flag then
        Library:_Register(flag, function() return { Key = bind.Key or "None", Mode = bind.Mode } end, function(v)
            if type(v) == "table" then
                bind:SetKey(v.Key)
                if v.Mode and not cfg.NoBind then bind:SetMode(v.Mode) end
            end
        end)
    end
    attachTip(bind.Chip, cfg.NoBind and "LMB: rebind" or "LMB: rebind  ·  RMB: mode")
    finish(self, row, name, cfg)
    return API({}, fns)
end

-- "name ............ value" row; cfg: Name, Value (fixed text) or Get (function, re-read every
-- Interval seconds, default 1), Copy = true adds a copy button. Returns { Set(text), Refresh() }
function Section:AddStat(cfg)
    cfg = cfg or {}
    local name = cfg.Name or "Stat"
    local row, label = mkRow(self, 34, name, cfg.Description)
    label.TextColor3 = Theme.Sub
    local right = rightBox(row, label)
    local value = new("TextLabel", {
        Parent = right, LayoutOrder = 1, Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, Text = tostring(cfg.Value or "-"),
        W = "SemiBold", TextSize = 13, RichText = true, ZIndex = 4,
    })
    if cfg.Copy then
        local cb = new("TextButton", { Parent = right, LayoutOrder = 2, Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Theme.Field, Text = "", ZIndex = 4 }, { corner(6) })
        local _, ic, it = makeIcon(cb, "copy", 12, Theme.Dim, "c")
        ic.ZIndex = 5
        cb.MouseEnter:Connect(function() tintIcon(ic, it, Theme.Text) end)
        cb.MouseLeave:Connect(function() tintIcon(ic, it, Theme.Dim) end)
        cb.MouseButton1Click:Connect(function()
            local sc = setclipboard or toclipboard
            if sc then pcall(sc, (value.Text:gsub("<[^>]+>", ""))) end
            self.Window:Notify({ Title = name, Text = "Copied to clipboard", Type = "success", Sound = false, Duration = 2 })
        end)
    end
    local tab = self.Tab
    local function refresh()
        if not cfg.Get then return end
        local ok, v = pcall(cfg.Get)
        value.Text = ok and tostring(v) or "-"
    end
    if cfg.Get then
        refresh()
        task.spawn(function()
            while row.Parent do
                -- only while its page is on screen; values are re-read the moment it shows up again
                if tab.Window.Open and pageShown(tab) then refresh() end
                task.wait(cfg.Interval or 1)
            end
        end)
    end
    self.Window:_AddSearch(name, row, self)
    return API({}, { Set = function(t) value.Text = tostring(t) end, Refresh = refresh })
end

-- 3D model of a player's character; cfg: Name, Height (default 240), Player (default LocalPlayer)
-- returns { Refresh(), Overlay } - Overlay is a frame above the model for your own drawings (ESP sample etc.)
function Section:AddCharacterPreview(cfg)
    cfg = cfg or {}
    local stage = new("Frame", {
        Parent = self.Content, LayoutOrder = nextOrder(self), Size = UDim2.new(1, 0, 0, cfg.Height or 240), BackgroundColor3 = WHITE,
        BackgroundTransparency = 0.97, ClipsDescendants = true,
    }, { corner(10), stroke(WHITE, 0.93) })
    new("UIGradient", { Parent = stage, Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 0) }) })
    local floorGlow = glow(stage, Theme.Accent, 0, 0.82, 1)
    floorGlow.AnchorPoint = Vector2.new(0.5, 1)
    floorGlow.Position = UDim2.fromScale(0.5, 1.15)
    floorGlow.Size = UDim2.new(0.8, 0, 0.35, 0)
    trackAccent(floorGlow, "ImageColor3")
    local tab = self.Tab
    local view = characterView(stage, {
        Player = cfg.Player, ZIndex = 2, Active = function() return pageShown(tab) and tab.Window.Open end,
        OnFail = function()
            new("TextLabel", { Parent = stage, Size = UDim2.fromScale(1, 1), Text = "Character not loaded", TextColor3 = Theme.Dim, TextSize = 13, ZIndex = 3 })
        end,
    })
    local overlay = new("Frame", { Parent = stage, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 })
    self.Window:_AddSearch(cfg.Name or "Character Preview", stage, self)
    return API({ Overlay = overlay }, { Refresh = view.Refresh })
end

function Section:AddColorPicker(cfg)
    cfg = cfg or {}
    local win = self.Window
    local name = cfg.Name or "Color"
    local color = parseColor(cfg.Default) or WHITE
    local row, label = mkRow(self, 36, name, cfg.Description)
    local right = rightBox(row, label)
    local hexLbl = new("TextLabel", { Parent = right, LayoutOrder = 1, Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, Text = "#" .. color:ToHex():upper(), TextSize = 12, TextColor3 = Theme.Dim, ZIndex = 4 })
    local swatch = new("TextButton", { Parent = right, LayoutOrder = 2, Size = UDim2.fromOffset(34, 20), BackgroundColor3 = color, Text = "", ZIndex = 4 }, { corner(6), stroke(WHITE, 0.8) })
    local function apply(c)
        color = c
        swatch.BackgroundColor3 = c
        hexLbl.Text = "#" .. c:ToHex():upper()
    end
    local function set(c, silent)
        c = parseColor(c)
        if not c then return end
        apply(c)
        if win._popup and win._popup.Anchor == swatch and win._popup.Picker then win._popup.Picker.Refresh(c) end
        if not silent then call(cfg.Callback, c) end
    end
    connect(swatch.MouseButton1Click, function()
        win:_OpenColorPopup(swatch, function() return color end, function(c) apply(c) call(cfg.Callback, c) end)
    end)
    local flag = flagFor(cfg, name)
    if flag then Library:_Register(flag, function() return color end, function(v) set(v) end) end
    finish(self, row, name, cfg)
    return API({}, { Set = set, Get = function() return color end })
end

----------------------------------------------------------------------
-- Tab
----------------------------------------------------------------------
-- Column() returns the column and also makes it current, so Lumina-style
-- `Tab:Column("left")` followed by `Tab:CreateSection(...)` keeps working
function Tab:Column(side)
    self._col = (side == "right") and self.RightCol or self.LeftCol
    return self._col
end
function Tab:CreateSection(cfg)
    if self._col then return self._col:CreateSection(cfg) end
    self._alt = (self._alt or 0) + 1
    local col = (self._alt % 2 == 1) and self.LeftCol or self.RightCol
    return col:CreateSection(cfg)
end
function Tab:Select() self.Window:SelectTab(self) end

-- Sub-tabs: a row of pills at the top of the page, each with its own two columns.
--   local esp = Visuals:SubTab({ Name = "ESP", Icon = "eye" })
--   esp:Column("left"):CreateSection({ ... })   -- or esp:CreateSection
-- Once a tab has sub-tabs its own columns are hidden: put everything into the sub-tabs.
local SUBBAR_H = 34
local SUBBAR_TOP = 14 + SUBBAR_H + 6 -- the page scrolls below the bar, which stays put
function Tab:SubTab(cfg)
    if type(cfg) == "string" then cfg = { Name = cfg } end
    cfg = cfg or {}
    local tab, win = self, self.Window
    if tab.Parent then return tab.Parent:SubTab(cfg) end
    if not tab.Subs then
        tab.Subs = {}
        tab._cols.Visible = false
        -- the bar lives on the page itself (not in the scrolling part), so it never scrolls away
        tab.Scroll.Position = UDim2.fromOffset(0, SUBBAR_TOP)
        tab.Scroll.Size = UDim2.new(1, 0, 1, -SUBBAR_TOP)
        local bar = new("Frame", { Parent = tab.Page, ZIndex = 3, Position = UDim2.fromOffset(16, 14), Size = UDim2.new(1, -32, 0, SUBBAR_H), BackgroundColor3 = Theme.Field, BackgroundTransparency = 0.35, ClipsDescendants = true }, { corner(10), stroke(WHITE, 0.94) })
        local pill = new("Frame", { Parent = bar, Size = UDim2.fromOffset(0, SUBBAR_H - 6), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.8, Visible = false }, { corner(8) })
        trackAccent(pill, "BackgroundColor3")
        local pst = new("UIStroke", { Parent = pill, Color = Theme.Accent, Transparency = 0.55 })
        trackAccent(pst, "Color")
        -- buttons share the bar's width evenly while every name fits; with more sub-tabs than that the
        -- row turns into a sideways scroller (wheel, drag, arrows) with faded edges
        local row = new("ScrollingFrame", {
            Parent = bar, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), ScrollBarThickness = 0,
            ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.new(), ZIndex = 2,
        }, { new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }) })
        tab._subBar, tab._subPill, tab._subRow = bar, pill, row

        local arrows = {}
        for _, side in ipairs({ -1, 1 }) do
            local holder = new("Frame", {
                Parent = bar, AnchorPoint = Vector2.new(side < 0 and 0 or 1, 0), Position = UDim2.fromScale(side < 0 and 0 or 1, 0),
                Size = UDim2.new(0, 46, 1, 0), BackgroundColor3 = Theme.Card, Visible = false, ZIndex = 5,
            }, { new("UIGradient", { Rotation = side < 0 and 0 or 180, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.1), NumberSequenceKeypoint.new(1, 1) }) }) })
            local b = new("TextButton", { Parent = holder, AnchorPoint = Vector2.new(side < 0 and 0 or 1, 0.5), Position = UDim2.new(side < 0 and 0 or 1, side < 0 and 4 or -4, 0.5, 0), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = WHITE, BackgroundTransparency = 1, Text = "", ZIndex = 6 }, { corner(6) })
            local _, aic = makeIcon(b, side < 0 and "chevron-left" or "chevron-right", 15, Theme.Sub, side < 0 and "<" or ">")
            if aic then aic.ZIndex = 6 aic.Parent.ZIndex = 6 end
            b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0.9 }, 0.12) end)
            b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 1 }, 0.15) end)
            b.MouseButton1Click:Connect(function()
                local step = row.AbsoluteSize.X * 0.6
                tween(row, { CanvasPosition = Vector2.new(math.max(0, row.CanvasPosition.X + side * step), 0) }, 0.3)
            end)
            arrows[side] = holder
        end
        local function updateArrows()
            local canvas = row.AbsoluteCanvasSize.X
            local view = row.AbsoluteWindowSize.X
            local x = row.CanvasPosition.X
            arrows[-1].Visible = tab._subScroll and x > 2 or false
            arrows[1].Visible = tab._subScroll and x < canvas - view - 2 or false
        end
        -- the mouse wheel scrolls the row sideways
        row.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseWheel and tab._subScroll then
                local maxX = math.max(0, row.AbsoluteCanvasSize.X - row.AbsoluteWindowSize.X)
                row.CanvasPosition = Vector2.new(math.clamp(row.CanvasPosition.X - input.Position.Z * 60, 0, maxX), 0)
            end
        end)

        -- even split if the widest name fits into its share, otherwise every button takes its natural width
        function tab._layoutSubs()
            local subs = tab.Subs
            local n = #subs
            if n == 0 then return end
            local sc = effScale()
            local W = row.AbsoluteSize.X / sc
            if W <= 0 then return end
            local widest, total = 0, 0
            for _, sb in ipairs(subs) do
                local need = sb._label.TextBounds.X / sc + 16 + (sb._hasIcon and 20 or 0) + 8
                sb._natural = need
                widest = math.max(widest, need)
                total += need + 2
            end
            local share = (W - 2 * (n - 1)) / n
            tab._subScroll = widest > share
            for _, sb in ipairs(subs) do
                sb.Button.Size = UDim2.new(0, tab._subScroll and sb._natural or share, 1, 0)
            end
            row.CanvasSize = UDim2.fromOffset(tab._subScroll and total or 0, 0)
            if not tab._subScroll then row.CanvasPosition = Vector2.zero end
            task.defer(function()
                updateArrows()
                tab._placePill(false)
            end)
        end
        -- keeps the selected button in view when the row scrolls
        function tab._revealSub(sub)
            if not tab._subScroll then return end
            local sc = effScale()
            local left = (sub.Button.AbsolutePosition.X - row.AbsolutePosition.X) / sc + row.CanvasPosition.X / sc
            local w = sub.Button.AbsoluteSize.X / sc
            local view = row.AbsoluteWindowSize.X / sc
            local x = row.CanvasPosition.X / sc
            local target = x
            if left - 40 < x then target = left - 40 elseif left + w + 40 > x + view then target = left + w + 40 - view end
            local maxX = math.max(0, row.AbsoluteCanvasSize.X / sc - view)
            tween(row, { CanvasPosition = Vector2.new(math.clamp(target, 0, maxX) * sc, 0) }, 0.3)
        end
        row:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
            updateArrows()
            tab._placePill(false)
        end)
        -- the pill follows the selected button
        function tab._placePill(animate)
            local sub = tab.CurrentSub
            if not sub then return end
            local sc = effScale()
            local x = (sub.Button.AbsolutePosition.X - bar.AbsolutePosition.X) / sc
            local goal = { Position = UDim2.fromOffset(x, 3), Size = UDim2.fromOffset(sub.Button.AbsoluteSize.X / sc, SUBBAR_H - 6) }
            if animate and pill.Visible then tween(pill, goal, 0.35) else pill.Position, pill.Size, pill.Visible = goal.Position, goal.Size, true end
        end
        row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() tab._layoutSubs() end)
    end

    local sub = setmetatable({ Window = win, Parent = tab, Name = cfg.Name or "Sub", Icon = cfg.Icon or tab.Icon, Sections = tab.Sections, Scroll = tab.Scroll }, Tab)
    sub.Path = tab.Name .. "  ›  " .. sub.Name
    -- its own columns, placed under the bar
    local cols = new("Frame", { Parent = tab.Scroll, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = false }, { pad(0, 0, 0, 16) })
    if tab.HelluvaBanner then
        win._helluvaLayouts[#win._helluvaLayouts + 1] = { Columns = cols, Base = 8 }
        cols.Position = UDim2.fromOffset(16, win._helluva.Decorations and 8 + win._helluva.BannerOffset or 8)
    end
    local left = new("Frame", { Parent = cols, Size = UDim2.new(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, { vlist(12) })
    local right = new("Frame", { Parent = cols, Position = UDim2.new(0.5, 6, 0, 0), Size = UDim2.new(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, { vlist(12) })
    sub._cols = cols
    sub.LeftCol = setmetatable({ Tab = sub, Frame = left }, Column)
    sub.RightCol = setmetatable({ Tab = sub, Frame = right }, Column)

    local btn = new("TextButton", { Parent = tab._subRow, LayoutOrder = #tab.Subs + 1, Size = UDim2.new(0, 0, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 3 }, {
        pad(8, 0, 8, 0), hlist(6, Enum.HorizontalAlignment.Center),
    })
    local ic, icText
    if cfg.Icon then
        local h
        h, ic, icText = makeIcon(btn, cfg.Icon, 14, Theme.Dim, nil)
        h.LayoutOrder, h.ZIndex = 1, 3
        if ic then ic.ZIndex = 3 end
    end
    local lbl = new("TextLabel", { Parent = btn, LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = sub.Name, TextSize = 13, TextColor3 = Theme.Sub, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
    sub.Button, sub._label, sub._hasIcon = btn, lbl, cfg.Icon ~= nil
    -- names change width with the font, the text size and the selected weight
    lbl:GetPropertyChangedSignal("TextBounds"):Connect(function() if tab._layoutSubs then tab._layoutSubs() end end)
    function sub._setSelected(on)
        tween(lbl, { TextColor3 = on and Theme.Text or Theme.Sub }, 0.2)
        lbl.FontFace = F(on and "SemiBold" or "Medium")
        if ic then tintIcon(ic, icText, on and Theme.Accent or Theme.Dim, 0.2) end
    end
    onAccent(function() if ic and tab.CurrentSub == sub then tintIcon(ic, icText, Theme.Accent, 0) end end)
    btn.MouseEnter:Connect(function() if tab.CurrentSub ~= sub then tween(lbl, { TextColor3 = Theme.Text }, 0.15) end end)
    btn.MouseLeave:Connect(function() if tab.CurrentSub ~= sub then tween(lbl, { TextColor3 = Theme.Sub }, 0.2) end end)
    btn.MouseButton1Click:Connect(function() tab:SelectSub(sub) end)
    -- Select() on a sub-tab opens its tab and switches to it (search results use this)
    function sub.Select() win:SelectTab(tab) tab:SelectSub(sub) end

    table.insert(tab.Subs, sub)
    tab._layoutSubs()
    if not tab.CurrentSub then tab:SelectSub(sub, true) end
    return sub
end

function Tab:SelectSub(sub, instant)
    local tab = self
    if tab.CurrentSub == sub then return end
    local old = tab.CurrentSub
    tab.CurrentSub = sub
    self.Window:_ClosePopup()
    if old then old._setSelected(false) old._cols.Visible = false end
    sub._setSelected(true)
    local cols = sub._cols
    cols.Visible = true
    tab.Scroll.CanvasPosition = Vector2.zero
    if not instant then
        -- slide in from the side the new sub-tab is on
        local dir = (old and table.find(tab.Subs, sub) < table.find(tab.Subs, old)) and -1 or 1
        cols.Position = UDim2.fromOffset(16 + 24 * dir, 8)
        tween(cols, { Position = UDim2.fromOffset(16, 8) }, 0.35)
    end
    task.defer(function()
        tab._placePill(not instant)
        tab._revealSub(sub)
        for _, s in ipairs(tab.Sections) do s.Sync() end
    end)
end
function Tab:GetSubTab(name)
    for _, s in ipairs(self.Subs or {}) do if s.Name == name then return s end end
end

----------------------------------------------------------------------
-- Background effects: particles behind the window content (or the whole screen)
----------------------------------------------------------------------
local rnd = Random.new()
local function rr(a, b) return rnd:NextNumber(a, b) end
local function pick(t) return t[rnd:NextInteger(1, #t)] end

local SAKURA = { rgb(255, 183, 213), rgb(255, 160, 200), rgb(255, 208, 226), rgb(248, 140, 186) }
local EMBER = { rgb(255, 150, 60), rgb(255, 110, 40), rgb(255, 196, 90) }
local RAIN_ANGLE = math.rad(14)
local SHOOT_ANGLE = math.rad(25)

-- n: particles at 100% density; make(layer, i) -> object; spawn(p, W, H, first); step(p, dt, t, W, H) -> dead.
-- step writes the draw position to p.dx / p.dy (layer pixels) and optionally p.r (rotation).
local Effects = {}
Effects.Sakura = {
    n = 28,
    make = function(layer)
        return new("Frame", { Parent = layer, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = pick(SAKURA), BackgroundTransparency = rr(0.1, 0.35) }, { corner("full") })
    end,
    spawn = function(p, W, H, first)
        p.x, p.y = rr(-0.15, 1) * W, first and rr(0, H) or rr(-40, -12)
        p.vx, p.vy = rr(10, 28), rr(26, 52)
        p.amp, p.f, p.ph = rr(12, 32), rr(0.6, 1.4), rr(0, 6.28)
        p.r, p.vr = rr(0, 360), rr(-100, 100)
        p.w, p.h, p.flip = rr(8, 13), rr(5, 8), rr(1.5, 3.5)
    end,
    step = function(p, dt, t, W, H)
        p.x += p.vx * dt
        p.y += p.vy * dt
        p.r += p.vr * dt
        p.dx, p.dy = p.x + math.sin(t * p.f + p.ph) * p.amp, p.y
        -- the petal "flips" in 3D: its width breathes
        p.obj.Size = UDim2.fromOffset(p.w * (0.35 + 0.65 * math.abs(math.sin(t * p.flip + p.ph))), p.h)
        return p.y > H + 20 or p.dx > W + 30
    end,
}
Effects.Snow = {
    n = 50,
    make = function(layer)
        local s = rr(2, 5)
        return new("Frame", { Parent = layer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s), BackgroundColor3 = WHITE, BackgroundTransparency = rr(0.15, 0.6) }, { corner("full") })
    end,
    spawn = function(p, W, H, first)
        local s = p.obj.Size.X.Offset
        p.x, p.y = rr(0, 1) * W, first and rr(0, H) or rr(-20, -6)
        p.vx, p.vy = rr(-6, 10), 10 + s * 7 + rr(0, 10) -- big flakes are closer, so faster
        p.amp, p.f, p.ph = rr(4, 14), rr(0.5, 1.2), rr(0, 6.28)
    end,
    step = function(p, dt, t, W, H)
        p.x += p.vx * dt
        p.y += p.vy * dt
        p.dx, p.dy = p.x + math.sin(t * p.f + p.ph) * p.amp, p.y
        return p.y > H + 10
    end,
}
Effects.Rain = {
    n = 60,
    make = function(layer)
        local f = new("Frame", { Parent = layer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(1, rr(10, 22)), BackgroundColor3 = rgb(170, 200, 255), BackgroundTransparency = rr(0.4, 0.7), Rotation = -math.deg(RAIN_ANGLE) })
        new("UIGradient", { Parent = f, Rotation = 90, Transparency = NumberSequence.new(1, 0) })
        return f
    end,
    spawn = function(p, W, H, first)
        p.x, p.y = rr(-0.3, 1) * W, first and rr(0, H) or rr(-60, -20)
        p.vy = rr(420, 620)
        p.vx = p.vy * math.tan(RAIN_ANGLE)
    end,
    step = function(p, dt, t, W, H)
        p.x += p.vx * dt
        p.y += p.vy * dt
        p.dx, p.dy = p.x, p.y
        return p.y > H + 30
    end,
}
Effects.Stars = {
    n = 55,
    make = function(layer, i)
        if i == 1 then -- the shooting star; bright head on the left, tail fading to the right
            local f = new("Frame", { Parent = layer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(80, 2), BackgroundColor3 = WHITE, BackgroundTransparency = 1, Rotation = -math.deg(SHOOT_ANGLE) }, { corner("full") })
            new("UIGradient", { Parent = f, Transparency = NumberSequence.new(0, 1) })
            return f
        end
        local s = rr(1.5, 3.2)
        local f = new("Frame", { Parent = layer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s), BackgroundColor3 = pick({ WHITE, rgb(200, 215, 255), rgb(255, 240, 210) }) }, { corner("full") })
        if s > 2.7 then glow(f, WHITE, 12, 0.65) end
        return f
    end,
    spawn = function(p, W, H, first)
        if p.i == 1 then
            p.wait, p.life = rr(first and 1 or 2.5, first and 3 or 7), 0
            p.x, p.y = rr(0.35, 1.1) * W, rr(-0.05, 0.35) * H
            return
        end
        p.x, p.y = rr(0, 1) * W, rr(0, 1) * H
        p.base, p.f, p.ph = rr(0.05, 0.4), rr(0.8, 2.5), rr(0, 6.28)
    end,
    step = function(p, dt, t, W, H)
        p.dx, p.dy = p.x, p.y
        if p.i == 1 then
            if p.wait > 0 then
                p.wait -= dt
                return false
            end
            p.life += dt
            p.x -= math.cos(SHOOT_ANGLE) * 700 * dt
            p.y += math.sin(SHOOT_ANGLE) * 700 * dt
            p.obj.BackgroundTransparency = math.clamp(math.max(1 - p.life / 0.12, (p.life - 0.45) / 0.35), 0, 1)
            if p.life > 0.8 then p.obj.BackgroundTransparency = 1 return true end
            return false
        end
        p.obj.BackgroundTransparency = p.base + (0.5 + 0.5 * math.sin(t * p.f + p.ph)) * 0.55
        return false
    end,
}
Effects.Fireflies = {
    n = 22,
    make = function(layer)
        local s = rr(14, 26)
        local g = new("ImageLabel", { Parent = layer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s), Image = IMG_GLOW, ImageColor3 = Theme.Accent, ImageTransparency = 0.5 })
        new("Frame", { Parent = g, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(3, 3), BackgroundColor3 = WHITE, BackgroundTransparency = 0.2 }, { corner("full") })
        return g
    end,
    spawn = function(p, W, H)
        p.x, p.y = rr(0, 1) * W, rr(0, 1) * H
        p.a, p.sp, p.f, p.ph = rr(0, 6.28), rr(10, 26), rr(0.4, 1.1), rr(0, 6.28)
    end,
    step = function(p, dt, t, W, H)
        p.a += math.sin(t * p.f + p.ph) * dt * 1.6
        p.x = (p.x + math.cos(p.a) * p.sp * dt) % W
        p.y = (p.y + math.sin(p.a) * p.sp * dt) % H
        p.dx, p.dy = p.x, p.y
        p.obj.ImageColor3 = p.color or Theme.Accent
        p.obj.ImageTransparency = 0.3 + 0.55 * (0.5 + 0.5 * math.sin(t * p.f * 3 + p.ph))
        return false
    end,
}
Effects.Embers = {
    n = 30,
    make = function(layer)
        local c = pick(EMBER)
        local s = rr(8, 16)
        local g = new("ImageLabel", { Parent = layer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s), Image = IMG_GLOW, ImageColor3 = c })
        new("Frame", { Parent = g, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = c:Lerp(WHITE, 0.5) }, { corner("full") })
        return g
    end,
    spawn = function(p, W, H, first)
        p.x, p.y = rr(0, 1) * W, first and rr(0, H) or H + rr(5, 30)
        p.vy, p.amp, p.f, p.ph = rr(30, 70), rr(6, 20), rr(0.8, 2), rr(0, 6.28)
    end,
    step = function(p, dt, t, W, H)
        p.y -= p.vy * dt
        p.dx, p.dy = p.x + math.sin(t * p.f + p.ph) * p.amp, p.y
        -- bright near the bottom, burning out on the way up
        local k = math.clamp(p.y / H, 0, 1)
        p.obj.ImageTransparency = 1 - 0.8 * k
        p.obj:FindFirstChildOfClass("Frame").BackgroundTransparency = 1 - k
        return p.y < -20
    end,
}
Effects.Bubbles = {
    n = 18,
    make = function(layer)
        local s = rr(6, 20)
        local f = new("Frame", { Parent = layer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s), BackgroundColor3 = WHITE, BackgroundTransparency = 0.93 }, {
            corner("full"), new("UIStroke", { Color = WHITE, Transparency = 0.55, Thickness = 1 }),
        })
        new("Frame", { Parent = f, Position = UDim2.fromScale(0.22, 0.2), Size = UDim2.fromScale(0.22, 0.22), BackgroundColor3 = WHITE, BackgroundTransparency = 0.35 }, { corner("full") })
        return f
    end,
    spawn = function(p, W, H, first)
        p.x, p.y = rr(0, 1) * W, first and rr(0, H) or H + rr(10, 40)
        p.vy, p.amp, p.f, p.ph = rr(18, 40), rr(5, 15), rr(0.6, 1.4), rr(0, 6.28)
    end,
    step = function(p, dt, t, W, H)
        p.y -= p.vy * dt
        p.dx, p.dy = p.x + math.sin(t * p.f + p.ph) * p.amp, p.y
        return p.y < -30
    end,
}
Library.EffectNames = { "Off", "Sakura", "Snow", "Rain", "Stars", "Fireflies", "Embers", "Bubbles" }

local function buildEffects(win)
    local E = { Name = "Off", Density = 1, Speed = 1, Color = nil, Always = false, parts = {} }
    -- the whole screen, behind the window (and the art); shown while the menu is open
    local layer = new("Frame", { Parent = win.Gui, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, Visible = false, ZIndex = 0 })
    local function dims()
        local sz = layer.AbsoluteSize
        return math.max(sz.X, 50), math.max(sz.Y, 50)
    end
    local function rebuild()
        for _, p in ipairs(E.parts) do p.obj:Destroy() end
        table.clear(E.parts)
        local def = Effects[E.Name]
        if not def then return end
        local W, H = dims()
        -- counts are tuned for ~900x600: bigger screens get proportionally more, up to 3x
        local k = math.clamp(W * H / (900 * 600), 1, 3)
        for i = 1, math.max(2, math.floor(def.n * k * E.Density + 0.5)) do
            local p = { i = i }
            p.obj = def.make(layer, i)
            p.color = E.Color
            if E.Color then
                local o = p.obj
                if o:IsA("ImageLabel") then o.ImageColor3 = E.Color else o.BackgroundColor3 = E.Color end
            end
            def.spawn(p, W, H, true)
            table.insert(E.parts, p)
        end
    end
    -- slider drags fire every frame: rebuild once they settle
    local queued = false
    local function queue()
        if queued then return end
        queued = true
        task.delay(0.08, function() queued = false rebuild() end)
    end

    local t = 0
    connect(RunService.RenderStepped, function(dt)
        if #E.parts == 0 or not (win.Open or E.Always) then return end
        dt = math.min(dt, 0.1) * E.Speed
        t += dt
        local def = Effects[E.Name]
        local W, H = dims()
        for _, p in ipairs(E.parts) do
            if def.step(p, dt, t, W, H) then def.spawn(p, W, H, false) end
            local o = p.obj
            o.Position = UDim2.fromScale(p.dx / W, p.dy / H)
            if p.r then o.Rotation = p.r end
        end
    end)

    function E.Set(name)
        E.Name = Effects[name] and name or "Off"
        rebuild()
    end
    function E.SetDensity(d)
        E.Density = math.clamp(tonumber(d) or 1, 0.2, 3)
        queue()
    end
    function E.SetSpeed(k) E.Speed = math.clamp(tonumber(k) or 1, 0.1, 3) end
    -- nil = each effect's own colors
    function E.SetColor(c)
        E.Color = typeof(c) == "Color3" and c or nil
        rebuild()
    end
    -- keep falling over the game while the menu is closed
    function E.SetAlways(b)
        E.Always = b and true or false
        layer.Visible = E.Always or win.Open
    end
    function E.OnToggle(open)
        -- gone the moment the menu closes (the loop stops then, so a delay only showed frozen particles)
        layer.Visible = open or E.Always
    end
    return E
end

----------------------------------------------------------------------
-- Character art: a PNG in the bottom corner of the screen, behind the window. Slots without a picture show a placeholder.
----------------------------------------------------------------------
local function isImage(body)
    return type(body) == "string" and #body > 200 and (body:sub(1, 4) == "\137PNG" or body:sub(1, 3) == "\255\216\255")
end

-- Brand mark: the repo's Logo/logo.png (white on transparent, tinted in game) replaces the title's first
-- letter on the sidebar tile, the loading splash and the minimized pill.
-- CreateWindow({ Logo = false }) keeps the letter, Logo = "rbxassetid://..." (or an asset id) uses your own.
Library.LogoFile = "logo.png"
function Library:_LogoAsset(custom)
    if custom then return tonumber(custom) and ("rbxassetid://" .. custom) or tostring(custom) end
    local t0 = os.clock()
    while self._logoBusy and os.clock() - t0 < 15 do task.wait(0.05) end
    if self._logoId ~= nil then return self._logoId or nil end
    self._logoBusy = true
    local ca = getcustomasset or getsynasset
    local id = false
    if ca then
        local path = self.Folder .. "/Logo/" .. self.LogoFile
        if FS.isfile(path) then
            -- cached: show it right away and look for a newer one in the background (used next run)
            task.spawn(Remote.fetch, "Logo", self.LogoFile, isImage)
        else
            path = Remote.fetch("Logo", self.LogoFile, isImage)
        end
        if path then
            local ok, r = pcall(ca, path)
            if ok and r then id = r end
        end
    end
    self._logoId, self._logoBusy = id, nil
    return id or nil
end

-- puts the logo over its spot, hiding the fallback letter / icon once it has loaded
local function placeLogo(win, tile, fallback, size, z)
    if win.Logo == false then return end
    local img = new("ImageLabel", {
        Parent = tile, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size),
        ScaleType = Enum.ScaleType.Fit, ImageTransparency = 1, Visible = false, ZIndex = z,
    })
    trackAccent(img, "ImageColor3")
    task.spawn(function()
        local id = Library:_LogoAsset(win.Logo)
        if not id or not img.Parent then return end
        img.Image = id
        img.Visible = true
        fallback.Visible = false
        tween(img, { ImageTransparency = 0 }, 0.2)
    end)
end

-- entry.Image: "rbxassetid://..", an asset id, an http(s) url or a file name in the repo folder dir (default "Art")
function Library:_ArtAsset(entry, dir)
    dir = dir or "Art"
    local img = tostring(entry.Image or entry.File or "")
    if img == "" then return nil end
    if img:find("^rbxasset") or img:find("^rbxthumb") or img:find("^rbxgameasset") then return img end
    if tonumber(img) then return "rbxassetid://" .. img end
    local ca = getcustomasset or getsynasset
    if not ca then return nil end
    local path
    if img:find("^https?://") then
        -- outside the repo: downloaded once, never re-checked
        path = self.Folder .. "/" .. dir .. "/" .. ((img:gsub("[?#].*$", "")):match("[^/]+$") or "art.png")
        if not FS.isfile(path) and not self._artMissing[img] then
            local body = httpGet(img)
            if isImage(body) then
                FS.mkdirs(self.Folder .. "/" .. dir)
                FS.write(path, body)
            else
                self._artMissing[img] = true
            end
        end
        if not FS.isfile(path) then path = nil end
    else
        path = Remote.fetch(dir, img, isImage)
    end
    if not path then return nil end
    -- pictures without a Ratio (added straight to the repo) get it from the PNG header
    if not entry.Ratio then
        local head = FS.read(path)
        if head and head:sub(1, 4) == "\137PNG" and #head > 24 then
            local w, h = string.unpack(">I4I4", head, 17)
            if h > 0 then entry.Ratio = w / h end
        end
    end
    local ok, id = pcall(ca, path)
    if ok and id then self._artIds[dir .. "/" .. img] = id return id end
    return nil
end

-- "alya_cat.png" -> "Alya Cat"
local function artName(file)
    return (file:gsub("%.%w+$", ""):gsub("[_%-]+", " "):gsub("(%a)(%w*)", function(a, b) return a:upper() .. b end))
end

local function artPlaceholder(parent, name)
    local f = new("Frame", { Parent = parent, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Card, BackgroundTransparency = 0.08, ClipsDescendants = true }, { corner(22) })
    local st = new("UIStroke", { Parent = f, Color = Theme.Accent, Transparency = 0.45, Thickness = 1.5 })
    trackAccent(st, "Color")
    local haze = new("Frame", { Parent = f, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Accent }, { corner(22), new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.72) }) })
    trackAccent(haze, "BackgroundColor3")
    -- bust silhouette: head and shoulders
    local head = new("Frame", { Parent = f, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.36, 0.36), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.72 }, {
        corner("full"), new("UIAspectRatioConstraint", { AspectRatio = 1 }),
    })
    trackAccent(head, "BackgroundColor3")
    local body = new("Frame", { Parent = f, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.67), Size = UDim2.fromScale(0.8, 0.45), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.72 }, {
        new("UICorner", { CornerRadius = UDim.new(0.45, 0) }),
    })
    trackAccent(body, "BackgroundColor3")
    local _, ic = makeIcon(f, "image", 20, Theme.Accent, nil, UDim2.new(0.5, 0, 0, 34), Vector2.new(0.5, 0.5))
    if ic then onAccent(function() if ic:IsA("ImageLabel") then ic.ImageColor3 = Theme.Accent else ic.TextColor3 = Theme.Accent end end) end
    new("TextLabel", { Parent = f, Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 20), Text = name or "Art", W = "SemiBold", TextSize = 16 })
    new("TextLabel", { Parent = f, Position = UDim2.fromOffset(0, 72), Size = UDim2.new(1, 0, 0, 14), Text = "PNG coming soon", W = "Regular", TextSize = 11, TextColor3 = Theme.Dim })
    return f
end

local ART_MARGIN = 16 -- default gap between the corner art and the side of the screen (the figures are cut at the bottom, so they sit on the edge)

-- kind "Corner": a figure standing in a bottom corner of the screen, behind the window. Size = share of the screen
--   height, Offset = px from the side, Side = "Right" / "Left".
-- kind "Menu": a character lying on the window's top edge, drawn over it. Size = share of the window width,
--   Offset = position along the top edge (0 = left, 1 = right), Sink = how much of the picture overlaps the window.
local function buildArt(win, cfg, kind)
    local menu = kind == "Menu"
    local A = {
        Kind = kind, Dir = menu and "MenuArt" or "Art", Pref = menu and "Menu Art" or "Character Art",
        List = {}, Name = "Off", Side = "Right", Opacity = 1,
        Size = menu and 0.6 or (IS_MOBILE and 0.45 or 0.6), Offset = menu and 0.5 or ART_MARGIN, Sink = 0.15,
    }
    local base = menu and "MenuArt" or "Art"
    local given = menu and cfg.MenuArt or cfg.Art
    if given ~= false then A.List = type(given) == "table" and given or Library[base] end
    local defRatio = menu and 1 or 0.62
    local ratio = new("UIAspectRatioConstraint", { AspectRatio = defRatio, DominantAxis = menu and Enum.DominantAxis.Width or Enum.DominantAxis.Height })
    -- the aspect constraint shrinks the free side: corner art is sized by height, menu art (lying, wide) by width
    local holder
    -- a picture can carry its own Scale (multiplies Size) and, for menu art, Sink (added to the overlap slider)
    local function box()
        local k = A.Size * (A.Current and A.Current.Scale or 1)
        return menu and UDim2.fromScale(k, 5) or UDim2.fromScale(5, k)
    end
    local function fit()
        if menu then
            local sink = math.clamp(A.Sink + (A.Current and A.Current.Sink or 0), 0, 0.95)
            holder.AnchorPoint = Vector2.new(0.5, 1 - sink)
        else
            holder.AnchorPoint = Vector2.new(A.Side == "Left" and 0 or 1, 1)
        end
        holder.Size = box()
    end
    holder = new("CanvasGroup", {
        Parent = menu and win.Root or win.Gui, Size = box(),
        BackgroundTransparency = 1, GroupTransparency = 1, Visible = false, ZIndex = menu and 3 or 1,
    }, { ratio })
    local stage = new("Frame", { Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
    A.Holder = holder

    local function key(e) return A.Dir .. "/" .. tostring(e.Image or e.File or "") end
    -- loaded, or at least on disk (opens without a download)
    local function ready(e)
        if Library._artIds[key(e)] ~= nil then return true end
        local img = tostring(e.Image or e.File or "")
        return not img:find("^https?://") and FS.isfile(Library.Folder .. "/" .. key(e)) or false
    end
    local function home()
        if menu then return UDim2.fromScale(A.Offset, 0) end
        local left = A.Side == "Left"
        return UDim2.new(left and 0 or 1, left and A.Offset or -A.Offset, 1, 0)
    end
    local token = 0
    local function render()
        token += 1
        local my = token
        stage:ClearAllChildren()
        local entry = A.Current
        holder.Visible = entry ~= nil
        if not entry then return end
        fit()
        ratio.AspectRatio = entry.Ratio or defRatio
        -- already loaded once: show it straight away (Random swaps pictures on every open)
        local cached = Library._artIds[key(entry)]
        if cached then
            new("ImageLabel", { Parent = stage, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit, Image = cached })
            return
        end
        local ph = artPlaceholder(stage, entry.Name)
        task.spawn(function()
            local id = Library:_ArtAsset(entry, A.Dir)
            if my ~= token or not id then return end
            ratio.AspectRatio = entry.Ratio or defRatio
            local img = new("ImageLabel", { Parent = stage, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit, Image = id, ImageTransparency = 1 })
            tween(img, { ImageTransparency = 0 }, 0.3)
            tween(ph, { BackgroundTransparency = 1 }, 0.2)
            task.delay(0.21, function() ph:Destroy() end)
        end)
    end
    function A.Place()
        fit()
        holder.Position = home()
        if (win.Open or A.Always) and A.Current then tween(holder, { GroupTransparency = 1 - A.Opacity }, 0.25) end
    end
    function A.Set(name)
        A.Name, A.Current = tostring(name), nil
        if A.Name == "Random" then
            A.Current = A.PickRandom()
        else
            for _, e in ipairs(A.List) do if e.Name == A.Name then A.Current = e end end
        end
        render()
        A.Place()
    end
    -- a random slot, never the one on screen now; prefers pictures that are already loaded, so opening the
    -- menu never shows a placeholder while the rest are still downloading in the background
    function A.PickRandom()
        local loaded, others = {}, {}
        for _, e in ipairs(A.List) do
            if e ~= A.Current then table.insert(ready(e) and loaded or others, e) end
        end
        if #loaded > 0 then return loaded[rnd:NextInteger(1, #loaded)] end
        if A.Current and ready(A.Current) then return A.Current end
        if #others > 0 then return others[rnd:NextInteger(1, #others)] end
        return A.Current
    end
    function A.Names()
        local t = { "Off", "Random" }
        for _, e in ipairs(A.List) do table.insert(t, e.Name) end
        return t
    end
    -- match the list to the repo folder: pictures uploaded there show up without touching the script,
    -- deleted ones disappear. Nothing changes when GitHub can't be reached or the folder doesn't exist yet.
    local function syncList()
        if A.List ~= Library[base] then return end
        local remote = Remote.list(A.Dir)
        if not remote then return end
        local list, known = {}, {}
        for _, e in ipairs(A.List) do
            local img = tostring(e.Image or "")
            known[img] = true
            if remote[img] or img:find("^rbx") or img:find("^https?://") or tonumber(img) then table.insert(list, e) end
        end
        local added = {}
        for file in pairs(remote) do
            local low = file:lower()
            if not known[file] and (low:find("%.png$") or low:find("%.jpe?g$")) then table.insert(added, file) end
        end
        table.sort(added)
        for _, file in ipairs(added) do table.insert(list, { Name = artName(file), Image = file }) end
        if #list == #A.List and #added == 0 then return end
        A.List = list
        Library[base] = list
        local dd = win.Prefs and win.Prefs[A.Pref]
        if dd then dd.Refresh(A.Names(), true) end
        -- the saved choice may be a picture that only now appeared; a slot that just disappeared falls back to Random
        local still = false
        for _, e in ipairs(list) do if e == A.Current then still = true end end
        if not still and A.Name ~= "Off" then A.Set(A.Current and "Random" or A.Name) end
    end
    -- then, once the window has settled, download every picture one by one so switching (and Random) is
    -- instant later. Phones only cache the files on disk, slowly: decoding ~25 textures at once runs them
    -- out of memory, and a download burst during startup crashed the first launch.
    task.spawn(function()
        task.wait(IS_MOBILE and 8 or 2)
        if Library.Window ~= win then return end
        syncList()
        local CP = S("ContentProvider")
        for _, e in ipairs(A.List) do
            if Library.Window ~= win then return end
            if IS_MOBILE then
                local img = tostring(e.Image or e.File or "")
                if not ready(e) and not img:find("^https?://") and not img:find("^rbx") and not tonumber(img) then
                    Remote.fetch(A.Dir, img, isImage)
                    task.wait(1)
                end
            elseif not Library._artIds[key(e)] then
                local id = Library:_ArtAsset(e, A.Dir)
                if id then pcall(CP.PreloadAsync, CP, { id }) end
            end
        end
    end)
    -- corner art only: stay on screen while the menu is closed (no re-roll or entrance, it never left)
    function A.SetAlways(b)
        A.Always = (not menu) and b and true or false
        if win.Open or not A.Current then return end
        if A.Always then
            holder.Position = home()
            tween(holder, { GroupTransparency = 1 - A.Opacity }, 0.3)
        else
            tween(holder, { GroupTransparency = 1 }, 0.25)
        end
    end
    function A.OnToggle(open)
        if A.Always then return end
        if open and A.Name == "Random" then
            A.Current = A.PickRandom()
            render()
        end
        if not A.Current then return end
        if open then
            -- corner art rises from the bottom edge, menu art drops onto the window, a moment after it opens
            holder.Position = home() + (menu and UDim2.fromOffset(0, -30) or UDim2.fromOffset(A.Side == "Left" and -20 or 20, 40))
            holder.GroupTransparency = 1
            task.delay(0.1, function()
                if win.Open then tween(holder, { GroupTransparency = 1 - A.Opacity, Position = home() }, 0.55, Enum.EasingStyle.Quint) end
            end)
        else
            tween(holder, { GroupTransparency = 1 }, 0.18)
        end
    end
    return A
end

----------------------------------------------------------------------
-- Library:CreateWindow
----------------------------------------------------------------------
-- BEGIN ALLEN HELLUVA CHROME
local HELLUVA_ASSETS = (function()
-- Original online artwork; see assets/helluva/SOURCES.md.
return {
    brand_logo = { File = "imp-symbol-transparent.png", Url = "https://raw.githubusercontent.com/Allen10111/allen-scripts/main/ui/assets/helluva/imp-symbol-transparent.png" },
    blitzo = { File = "blitzo.png", Url = "https://spindlehorse.com/cdn/shop/t/25/assets/character-hb-blitzo.png?v=92063976456386340681795836510" },
    loona = { File = "loona.png", Url = "https://spindlehorse.com/cdn/shop/t/25/assets/character-hb-loona.png?v=165220374941660863481795836510" },
    moxxie = { File = "moxxie.png", Url = "https://spindlehorse.com/cdn/shop/t/25/assets/character-hb-moxxie.png?v=173912194900443465881795836507" },
    millie = { File = "millie.png", Url = "https://spindlehorse.com/cdn/shop/t/25/assets/character-hb-millie.png?v=164600585091120552341795836507" },
    logo = { File = "imp-logo.png", Url = "https://static.wikia.nocookie.net/hazbinhotel/images/e/ed/I.M.P._logo.png/revision/latest/scale-to-width-down/512?cb=20230427140053&format=png" },
    backdrop = { File = "background.png", Url = "https://spindlehorse.com/cdn/shop/files/Show_Thumbnail-Helluvaboss.png?v=1792157797&width=832&format=png" },
    cast = { File = "cast.png", Url = "https://spindlehorse.com/cdn/shop/files/Show_Thumbnail-Helluvaboss_C.png?v=1792157813&width=832&format=png" },
    stolas = { File = "stolas.png", Url = "https://static.wikia.nocookie.net/hazbinhotel/images/d/d8/Stolas_series_render.png/revision/latest/scale-to-width-down/512?cb=20250326115106&format=png" },
}

end)()

local buildHelluvaImageLoader = (function()
-- Shared image loader for the Helluva Boss chrome. Artwork sources are in assets/helluva/SOURCES.md.
-- Inlined into moroelite_allen.lua so startup never needs another Lua download.
return function(library, kit, assets)
    local FS, httpGet, isImage = kit.FS, kit.httpGet, kit.isImage
    local cache, busy, failed = {}, {}, {}
    return function(win, key, label, allow)
        local spec = assets[key]
        if not spec then return end
        label.Visible = false
        task.spawn(function()
            local function current()
                return library.Window == win and win.Gui and win.Gui.Parent and label.Parent
                    and (not allow or allow())
            end
            if not current() then return end
            while busy[key] do
                task.wait(0.05)
                if not current() then return end
            end
            local id = cache[key]
            if not id and not failed[key] then
                busy[key] = true
                local ok, result = pcall(function()
                    local customAsset = getcustomasset or getsynasset
                    if type(customAsset) ~= "function" then return nil end
                    local folder = library.Folder .. "/HelluvaBoss"
                    local path = folder .. "/v2-" .. spec.File
                    if not isImage(FS.read(path)) then
                        local mirror = "https://raw.githubusercontent.com/Allen10111/allen-scripts/main/ui/assets/helluva/" .. spec.File
                        local body = httpGet(mirror)
                        if not isImage(body) then body = httpGet(spec.Url) end
                        if not isImage(body) then return nil end
                        FS.mkdirs(folder)
                        if not FS.write(path, body) then return nil end
                    end
                    return customAsset(path)
                end)
                id = ok and type(result) == "string" and result ~= "" and result or nil
                cache[key], failed[key], busy[key] = id, not id, nil
            end
            if id and current() then
                label.Image = id
                label.Visible = true
                label:SetAttribute("HelluvaImageLoaded", true)
            elseif current() then
                label:SetAttribute("HelluvaImageLoaded", false)
            end
        end)
    end
end

end)()

local buildHelluvaChrome = (function()
-- Allen Scripts Hub / Helluva Boss. Original cast artwork is loaded by the shared image cache.
return function(win, kit)
    local new, corner, stroke, rgb = kit.new, kit.corner, kit.stroke, kit.rgb
    local Theme = kit.Theme
    local cream = rgb(255, 242, 230)
    local api = {
        Characters = { "Blitzø", "Loona", "Moxxie", "Millie", "Stolas" },
        Banners = {}, BannerOffset = 126, CardReserve = 142,
        Enabled = false, Decorations = false, DecorationsRequested = true,
    }
    local imageRequests, imageByLabel, imageGeneration = {}, {}, 0
    local function requestImage(request)
        if not api.Enabled or (request.Decorative and not api.Decorations) then return end
        local generation, revision = imageGeneration, request.Revision
        kit.image(request.Key, request.Label, function()
            return api.Enabled and imageGeneration == generation and request.Revision == revision
                and (not request.Decorative or api.Decorations)
                and request.Label.Parent ~= nil and (not request.Allow or request.Allow())
        end)
    end
    local function queueImage(key, image, allow, decorative)
        local request = imageByLabel[image]
        if not request then
            request = { Label = image, Revision = 0 }
            imageByLabel[image] = request
            imageRequests[#imageRequests + 1] = request
        end
        request.Key, request.Allow, request.Decorative = key, allow, decorative ~= false
        request.Revision += 1
        requestImage(request)
    end
    local cast = {
        ["Blitzø"] = { Key = "blitzo", Name = "BLITZØ", Role = "I.M.P. FOUNDER", Color = rgb(244, 74, 91) },
        Loona = { Key = "loona", Name = "LOONA", Role = "HELLHOUND", Color = rgb(193, 168, 235) },
        Moxxie = { Key = "moxxie", Name = "MOXXIE", Role = "WEAPONS SPECIALIST", Color = rgb(247, 183, 126) },
        Millie = { Key = "millie", Name = "MILLIE", Role = "I.M.P. MUSCLE", Color = rgb(245, 111, 132) },
        Stolas = { Key = "stolas", Name = "STOLAS", Role = "GOETIA PRINCE", Color = rgb(169, 149, 238) },
    }
    local function label(parent, name, value, pos, size, fontSize, color, z)
        return new("TextLabel", {
            Name = name, Parent = parent, Text = value, Position = pos, Size = size,
            TextSize = fontSize, TextColor3 = color, W = "Bold", ZIndex = z or 4,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1, Active = false,
        })
    end
    local function picture(parent, name, pos, size, z, mode, opacity)
        return new("ImageLabel", {
            Name = name, Parent = parent, Position = pos, Size = size, ZIndex = z,
            BackgroundTransparency = 1, ImageColor3 = Color3.new(1, 1, 1),
            ImageTransparency = opacity or 0, ScaleType = mode or Enum.ScaleType.Fit,
            Active = false, Visible = false,
        })
    end
    local atmosphere = new("Frame", {
        Name = "HelluvaAtmosphere", Parent = win.Canvas, Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 1, Active = false, Visible = false,
    })
    local backgroundCast = picture(atmosphere, "HelluvaBackgroundCast", UDim2.new(1, -440, 1, -248),
        UDim2.fromOffset(440, 248), 1, Enum.ScaleType.Fit, 0.94)
    queueImage("cast", backgroundCast)
    api.Atmosphere = atmosphere

    local brandLogo, refreshBrand
    if win._brandLogo then
        local fallbacks = {}
        if win._brandFallback then
            fallbacks[1] = win._brandFallback
        else
            for _, child in ipairs(win._brandLogo:GetChildren()) do
                if child:IsA("GuiObject") then fallbacks[#fallbacks + 1] = child end
            end
        end
        brandLogo = picture(win._brandLogo, "HelluvaBrandLogo", UDim2.fromScale(0.5, 0.5),
            UDim2.fromOffset(45, 45), 6)
        brandLogo.AnchorPoint = Vector2.new(0.5, 0.5)
        refreshBrand = function()
            local showLogo = api.Enabled and brandLogo:GetAttribute("HelluvaImageLoaded") == true
            brandLogo.Visible = showLogo
            for _, fallback in ipairs(fallbacks) do fallback.Visible = not showLogo end
        end
        if kit.connect then
            kit.connect(brandLogo:GetAttributeChangedSignal("HelluvaImageLoaded"), refreshBrand)
            kit.connect(brandLogo:GetPropertyChangedSignal("Visible"), refreshBrand)
        end
        queueImage("brand_logo", brandLogo, nil, false)
        refreshBrand()
    end

    local card = new("Frame", {
        Name = "HelluvaCastCard", Parent = win._side, AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 12, 1, -78), Size = UDim2.new(1, -24, 0, 128),
        BackgroundColor3 = rgb(35, 18, 31), ClipsDescendants = true, ZIndex = 3, Active = false, Visible = false,
    }, { corner(10), stroke(rgb(203, 71, 103), 0.7), new("UIGradient", {
        Color = ColorSequence.new(rgb(48, 24, 43), rgb(23, 15, 27)), Rotation = 18,
    }) })
    api.Card = card
    local portrait = picture(card, "HelluvaCastPortrait", UDim2.fromOffset(0, 0), UDim2.fromOffset(104, 128), 4)
    local eyebrow = label(card, "HelluvaCastEyebrow", "FEATURED CAST", UDim2.fromOffset(106, 23),
        UDim2.new(1, -114, 0, 12), 8, rgb(209, 140, 163))
    local nameLabel = label(card, "HelluvaCastName", "", UDim2.fromOffset(106, 42),
        UDim2.new(1, -114, 0, 23), 16, cream)
    local role = label(card, "HelluvaCastRole", "", UDim2.fromOffset(106, 70),
        UDim2.new(1, -114, 0, 26), 8, rgb(190, 155, 174))
    role.TextWrapped, role.TextYAlignment = true, Enum.TextYAlignment.Top
    local stamp = label(card, "HelluvaCastStamp", "HELLUVA BOSS", UDim2.fromOffset(106, 106),
        UDim2.new(1, -114, 0, 10), 7, rgb(136, 102, 125))
    local castLine = new("Frame", {
        Name = "HelluvaCastAccent", Parent = card, Position = UDim2.new(1, -3, 0, 13),
        Size = UDim2.new(0, 2, 1, -26), BackgroundColor3 = Theme.Accent, ZIndex = 5, Active = false,
    }, { corner("full") })
    local function layout()
        local width = (win.SideW or 212) - 24
        local portraitWidth = math.clamp(math.floor(width * 0.53), 66, 104)
        portrait.Size = UDim2.fromOffset(portraitWidth, 128)
        local left = portraitWidth + 5
        for _, text in ipairs({ eyebrow, nameLabel, role, stamp }) do
            text.Position = UDim2.fromOffset(left, text.Position.Y.Offset)
            text.Size = UDim2.new(1, -left - 8, 0, text.Size.Y.Offset)
        end
        nameLabel.TextSize = width < 150 and 12 or 16
        eyebrow.Visible, stamp.Visible = width >= 150, width >= 150
        role.TextSize = width < 150 and 7 or 8
    end
    api.RefreshLayout = layout
    if kit.connect then kit.connect(card:GetPropertyChangedSignal("AbsoluteSize"), layout) end
    layout()

    function api:SetCharacter(character)
        local spec = cast[character] or cast["Blitzø"]
        self.Character = cast[character] and character or "Blitzø"
        local selected = self.Character
        nameLabel.Text, role.Text, eyebrow.TextColor3 = spec.Name, spec.Role, spec.Color
        portrait.Visible, portrait.Image = false, ""
        portrait:SetAttribute("HelluvaImageLoaded", false)
        portrait.ImageRectOffset = Vector2.zero
        portrait.ImageRectSize = self.Character == "Stolas" and Vector2.new(512, 660) or Vector2.zero
        queueImage(spec.Key, portrait, function()
            return api.Character == selected and portrait.Parent ~= nil
        end)
    end

    local bannerRails = {}
    function api:BuildBanner(parent)
        local banner = new("Frame", {
            Name = "HelluvaPageBanner", Parent = parent, Position = UDim2.fromOffset(16, 14),
            Size = UDim2.new(1, -32, 0, 112), BackgroundColor3 = rgb(24, 13, 32),
            ClipsDescendants = true, Active = false, ZIndex = 2, Visible = self.Decorations,
        }, { corner(10), stroke(rgb(174, 67, 112), 0.62) })
        local backdrop = picture(banner, "HelluvaBannerBackdrop", UDim2.fromScale(0, 0),
            UDim2.fromScale(1, 1), 2, Enum.ScaleType.Crop, 0.18)
        backdrop.ImageRectOffset, backdrop.ImageRectSize = Vector2.new(310, 0), Vector2.new(522, 468)
        queueImage("backdrop", backdrop)
        new("Frame", {
            Name = "HelluvaBannerShade", Parent = banner, Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = rgb(12, 9, 23), ZIndex = 3, Active = false,
        }, { new("UIGradient", { Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.5, 0.22),
            NumberSequenceKeypoint.new(1, 0.8),
        }) }) })
        local logoTile = new("Frame", {
            Name = "HelluvaLogoTile", Parent = banner, Position = UDim2.fromOffset(10, 24),
            Size = UDim2.fromOffset(110, 64), BackgroundColor3 = rgb(240, 224, 231),
            BackgroundTransparency = 0.08, ZIndex = 4, Active = false,
        }, { corner(7) })
        local logo = picture(logoTile, "HelluvaOriginalLogo", UDim2.fromOffset(3, 3), UDim2.fromOffset(104, 58), 5)
        queueImage("logo", logo)
        local group = picture(banner, "HelluvaBannerCast", UDim2.new(1, -252, 1, -142),
            UDim2.fromOffset(252, 142), 4, Enum.ScaleType.Fit)
        queueImage("cast", group)
        local eyebrow = label(banner, "HelluvaBannerEyebrow", "ALLEN SCRIPTS HUB", UDim2.fromOffset(132, 35),
            UDim2.new(1, -275, 0, 13), 9, rgb(242, 183, 207), 5)
        local title = label(banner, "HelluvaBannerTitle", "ON THE CLOCK", UDim2.fromOffset(131, 54),
            UDim2.new(1, -270, 0, 24), 18, cream, 5)
        local function bannerLayout()
            local scale = (win.RootScale and win.RootScale.Scale or 1) * (win.AnimScale and win.AnimScale.Scale or 1)
            local width = banner.AbsoluteSize.X / math.max(scale, 0.1)
            if width <= 0 then width = (win.Size and win.Size.X or 860) - (win.SideW or 212) - 32 end
            local showText = width >= 440
            eyebrow.Visible, title.Visible = showText, showText
            group.Visible = api.Decorations and group:GetAttribute("HelluvaImageLoaded") == true and width >= 256
        end
        if kit.connect then
            kit.connect(banner:GetPropertyChangedSignal("AbsoluteSize"), bannerLayout)
            kit.connect(group:GetAttributeChangedSignal("HelluvaImageLoaded"), bannerLayout)
            kit.connect(group:GetPropertyChangedSignal("Visible"), bannerLayout)
        end
        bannerLayout()
        local rail = new("Frame", {
            Name = "HelluvaBannerRail", Parent = banner, Position = UDim2.new(0, 0, 1, -2),
            Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Theme.Accent, ZIndex = 6, Active = false,
        }, { new("UIGradient", { Transparency = NumberSequence.new(0, 0.8) }) })
        self.Banners[#self.Banners + 1], bannerRails[#bannerRails + 1] = banner, rail
        return banner
    end
    local function applyEnabled()
        imageGeneration += 1
        api.Decorations = api.Enabled and api.DecorationsRequested
        atmosphere.Visible = api.Decorations
        card.Visible = api.Decorations and (not win.Size or win.Size.Y >= 410)
        for _, banner in ipairs(api.Banners) do banner.Visible = api.Decorations end
        if refreshBrand then refreshBrand() end
        for _, request in ipairs(imageRequests) do
            if api.Enabled and (not request.Decorative or api.Decorations) then
                requestImage(request)
            else
                request.Label.Visible = false
            end
        end
    end
    function api:SetDecorations(enabled)
        self.DecorationsRequested = enabled ~= false
        applyEnabled()
    end
    function api:SetEnabled(enabled)
        self.Enabled = enabled == true
        applyEnabled()
    end
    if kit.onAccent then kit.onAccent(function()
        castLine.BackgroundColor3 = Theme.Accent
        for _, rail in ipairs(bannerRails) do rail.BackgroundColor3 = Theme.Accent end
    end) end
    api:SetCharacter("Blitzø")
    return api
end

end)()

local loadHelluvaImage = buildHelluvaImageLoader(Library, { FS = FS, httpGet = httpGet, isImage = isImage }, HELLUVA_ASSETS)
-- END ALLEN HELLUVA CHROME
local function getGuiParent()
    local okH, h = pcall(function() return gethui and gethui() end)
    if okH and h then return h end
    local ok = pcall(function()
        local f = Instance.new("Folder")
        f.Parent = cloneref(game:GetService("CoreGui"))
        f:Destroy()
    end)
    if ok then return cloneref(game:GetService("CoreGui")) end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local MIN_W, MIN_H, MAX_W, MAX_H = 480, 300, 1200, 800
local BAR_W = 140 -- default length of the bottom open bar
-- phones get a smaller window at 75% scale (a saved "UI Scale" still wins)
local DEF_W, DEF_H = IS_MOBILE and 680 or 860, IS_MOBILE and 440 or 550
local DEF_SCALE = IS_MOBILE and 0.75 or 1
local SIDE_W, HEAD_H = 196, 58

function Library:CreateWindow(cfg)
    cfg = cfg or {}
    if self.Window then self:Unload() end
    Icons.Load()

    local win = setmetatable({}, Window)
    self.Window = win
    win.Title = cfg.Title or "MoroElite"
    win.Subtitle = cfg.Subtitle or ("v" .. Library.Version)
    win.Logo = cfg.Logo -- nil = the MoroElite logo, false = title letter, or your own image
    win.ToggleKey = resolveKey(cfg.ToggleKey or cfg.Key) or Enum.KeyCode.RightShift
    win.TeleportFile = cfg.TeleportFile or "Doors.lua"
    win.TeleportDelay = cfg.TeleportDelay or 5
    win.ExecuteOnTeleport = cfg.ExecuteOnTeleport and true or false
    win.TeleportUrl = cfg.TeleportUrl
    win.TeleportScript = cfg.TeleportScript
    win.NotifySound = cfg.NotifySound ~= false
    -- the shared menu preferences that matter before the Settings tab exists
    local prefs = Library:LoadThemePrefs()
    local helluva = prefs.Theme == "Helluva Boss"
    local sideW = math.clamp(tonumber(prefs["Sidebar Width"]) or (helluva and 212 or SIDE_W), 150, 320)
    local headH = helluva and 62 or HEAD_H
    win.HeadH = headH
    for _, palette in ipairs(Library.Themes) do
        if palette.Name == prefs.Theme then
            for _, key in ipairs(THEME_KEYS) do Theme[key] = palette[key] end
            win.ThemeName = palette.Name
            break
        end
    end
    Theme.Accent = (Library.ThemeAccents[prefs.Theme] or Library.ThemeAccents.Classic)[2]
    local savedAccent = decode(prefs["Custom Accent"])
    if typeof(savedAccent) == "Color3" then Theme.Accent = savedAccent end
    -- the saved font goes in before anything is built, so nothing has to be re-fonted on start
    FONT = fontFamily(prefs["Font"] or cfg.Font or "") or DEFAULT_FONT
    win.LoaderSound = cfg.LoaderSound ~= false
    if type(prefs["Startup Sound (Loader)"]) == "boolean" then win.LoaderSound = prefs["Startup Sound (Loader)"] end
    win.NotifySoundName = cfg.NotifySoundName or "Soft"
    win.NotifySoundVolume = cfg.NotifySoundVolume or 0.5
    win.BlurEnabled = cfg.Blur ~= false
    win.BarWidth = BAR_W
    win.Tabs, win.Open = {}, false
    win._search, win._ui, win._top = {}, {}, {}
    win._unread = 0
    win.Size = Vector2.new(DEF_W, DEF_H)

    -- Gui
    local Gui = new("ScreenGui", { Name = "ME_" .. HttpService:GenerateGUID(false):sub(1, 8), ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true, DisplayOrder = 2147483647 })
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(Gui) end end)
    Gui.Parent = getGuiParent()
    win.Gui = Gui

    -- Background blur
    win.Blur = new("BlurEffect", { Name = "MoroEliteBlur", Size = 0, Parent = Lighting })

    local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
    local Root = new("Frame", { Name = "Root", Parent = Gui, BackgroundTransparency = 1, Visible = false, ZIndex = 2, Size = UDim2.fromOffset(DEF_W, DEF_H), Position = UDim2.fromOffset(vp.X / 2 - DEF_W * DEF_SCALE / 2, vp.Y / 2 - DEF_H * DEF_SCALE / 2) })
    win.Root = Root
    Library._Scale = DEF_SCALE
    win.RootScale = new("UIScale", { Parent = Root, Scale = DEF_SCALE })
    local Shadow = shadow(Root, 160, 1)
    local AccentGlow = new("ImageLabel", {
        Parent = Root, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 140, 1, 140),
        Image = IMG_GLOW, ImageTransparency = 1, ZIndex = 0,
    })
    trackAccent(AccentGlow, "ImageColor3")
    win._Shadow, win._AccentGlow = Shadow, AccentGlow

    local Canvas = new("CanvasGroup", {
        Parent = Root, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), GroupTransparency = 1,
        BackgroundColor3 = Theme.Bg, ZIndex = 2, Active = true, -- clicks on the menu never reach game UI / world behind it
    }, { corner(14) })
    win._canvasStroke = stroke(helluva and Theme.Accent or WHITE, helluva and 0.54 or 0.9)
    win._canvasStroke.Parent = Canvas
    onAccent(function() if not win.BorderGlow then win._canvasStroke.Color = win.ThemeName == "Helluva Boss" and Theme.Accent or WHITE end end)
    win.Canvas = Canvas
    win.AnimScale = new("UIScale", { Parent = Canvas, Scale = 0.94 })

    -- ambient accent light in the top-right corner of the content
    local ambient = new("ImageLabel", { Parent = Canvas, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -60, 0, 0), Size = UDim2.fromOffset(520, 340), Image = IMG_GLOW, ImageTransparency = 0.9 })
    trackAccent(ambient, "ImageColor3")

    -- optional picture drawn over the window content, see-through and click-through (Customization > Window Background);
    -- under the popups so dropdowns stay readable
    win._bgRatio = new("UIAspectRatioConstraint", { AspectRatio = 0.62, DominantAxis = Enum.DominantAxis.Height })
    win._bgImage = new("ImageLabel", {
        Parent = Canvas, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromScale(5, 1),
        ImageTransparency = 0.75, Visible = false, ZIndex = 45,
    }, { win._bgRatio })

    win.Effects = buildEffects(win)
    win.Art = buildArt(win, cfg, "Corner")
    win.MenuArt = buildArt(win, cfg, "Menu")
    win:_SetupMusic()

    -- Cursor-lock bypass
    new("TextButton", { Parent = Canvas, Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, Text = "", Modal = false })
    pcall(function() RunService:UnbindFromRenderStep("AllenScriptsMoroElite_Cursor") end)
    RunService:BindToRenderStep("AllenScriptsMoroElite_Cursor", Enum.RenderPriority.Last.Value + 10, function()
        if win.Open and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
            UIS.MouseBehavior = Enum.MouseBehavior.Default
            UIS.MouseIconEnabled = not win._cursorOn
        end
    end)

    ------------------------------------------------------------------
    -- Sidebar
    ------------------------------------------------------------------
    local Side = new("Frame", { Parent = Canvas, Size = UDim2.new(0, sideW, 1, 0), BackgroundColor3 = Theme.Side, ZIndex = 2 })
    win._side, win.SideW = Side, sideW
    win._sideLine = new("Frame", { Parent = Side, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 0.93, ZIndex = 3 })

    local brand = new("Frame", { Parent = Side, Size = UDim2.new(1, 0, 0, headH + 8), BackgroundTransparency = 1, ZIndex = 3 })
    win._brand = brand
    local logoWrap = new("Frame", { Parent = brand, Position = UDim2.fromOffset(14, 15), Size = UDim2.fromOffset(46, 36), BackgroundTransparency = 1, ZIndex = 3 })
    local logo = new("Frame", { Parent = logoWrap, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4 })
    local logoContent
    if cfg.Icon then
        local h, ic, isText = makeIcon(logo, cfg.Icon, 22, Theme.Accent, win.Title:sub(1, 1):upper(), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
        ic.ZIndex = 5
        logoContent = { ic, isText, h }
    else
        local t = new("TextLabel", { Parent = logo, Size = UDim2.fromScale(1, 1), Text = win.Title:sub(1, 1):upper(), W = "SemiBold", TextSize = 24, ZIndex = 5 })
        logoContent = { t, true }
    end
    onAccent(function()
        if logoContent[2] then logoContent[1].TextColor3 = Theme.Accent else logoContent[1].ImageColor3 = Theme.Accent end
    end)
    placeLogo(win, logo, logoContent[3] or logoContent[1], 48, 5)
    win._brandLogo = logo
    win._brandFallback = logoContent[3] or logoContent[1]
    win._brandTitle = new("TextLabel", { Parent = brand, Position = UDim2.fromOffset(68, 15), Size = UDim2.new(1, -78, 0, 20), Text = win.Title, W = "SemiBold", TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
    win._brandTitle.TextScaled, win._brandTitle.TextWrapped = true, true
    win._brandTitle.TextTruncate = Enum.TextTruncate.None
    win._brandTitleLimit = new("UITextSizeConstraint", { Parent = win._brandTitle, MinTextSize = 8, MaxTextSize = 17 })
    win._brandSubtitle = new("TextLabel", { Parent = brand, Position = UDim2.fromOffset(68, 35), Size = UDim2.new(1, -78, 0, 14), Text = win.Subtitle, W = "Regular", TextSize = 12, TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
    onAccent(function() win._brandSubtitle.TextColor3 = win.ThemeName == "Helluva Boss" and Theme.Accent or Theme.Dim end)
    dragify(brand, Root, nil, function() win:_ClosePopup() end)

    local tabScroll = new("ScrollingFrame", { Parent = Side, Position = UDim2.fromOffset(0, headH + 12), Size = UDim2.new(1, 0, 1, -(headH + 12) - 70), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 0, ZIndex = 3 })
    local tabHolder = new("Frame", { Parent = tabScroll, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 3 })
    local pill = new("Frame", { Parent = tabHolder, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 0, 38), BackgroundColor3 = WHITE, BackgroundTransparency = 0.95, Visible = false, ZIndex = 3 }, { corner(9), stroke(WHITE, 0.93) })
    local pillBar = new("Frame", { Parent = pill, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 18), BackgroundColor3 = Theme.Accent, ZIndex = 4 }, { corner("full") })
    trackAccent(pillBar, "BackgroundColor3")
    win.TabList = new("Frame", { Parent = tabHolder, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 4 }, { vlist(4), pad(10, 0, 10, 8) })
    win._pill, win._tabScroll = pill, tabScroll

    local card = new("Frame", { Parent = Side, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.new(1, -20, 0, 52), BackgroundColor3 = Theme.Card, ZIndex = 3 }, { corner(10), stroke(WHITE, 0.93) })
    local avWrap = new("Frame", { Parent = card, Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Theme.Field, ZIndex = 4 }, { corner("full") })
    local avStroke = new("UIStroke", { Parent = avWrap, Thickness = 1.5, Color = Theme.Accent })
    trackAccent(avStroke, "Color")
    fillAvatar(avWrap, 15, 4)
    new("Frame", { Parent = avWrap, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1.05, 1.05), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Theme.Good, ZIndex = 6 }, { corner("full"), new("UIStroke", { Thickness = 2, Color = Theme.Card }) })
    new("TextLabel", { Parent = card, Position = UDim2.fromOffset(51, 9), Size = UDim2.new(1, -80, 0, 17), Text = LocalPlayer.DisplayName, TextSize = 14, W = "SemiBold", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
    new("TextLabel", { Parent = card, Position = UDim2.fromOffset(51, 27), Size = UDim2.new(1, -80, 0, 14), Text = "@" .. LocalPlayer.Name, TextSize = 12, W = "Regular", TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
    local _, moreIc, moreIt = makeIcon(card, "ellipsis", 16, Theme.Dim, "...", UDim2.new(1, -12, 0.5, 0), Vector2.new(1, 0.5))
    moreIc.ZIndex = 5
    -- the whole card opens the profile
    local cardBtn = new("TextButton", { Parent = card, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 6 })
    cardBtn.MouseEnter:Connect(function() tween(card, { BackgroundColor3 = Theme.FieldHover }, 0.15) tintIcon(moreIc, moreIt, Theme.Text) end)
    cardBtn.MouseLeave:Connect(function() tween(card, { BackgroundColor3 = Theme.Card }, 0.2) tintIcon(moreIc, moreIt, Theme.Dim) end)
    cardBtn.MouseButton1Click:Connect(function() win:OpenProfile() end)
    -- the card is the profile tab's "button": light it up while the profile is open
    local cardStroke = card:FindFirstChildOfClass("UIStroke")
    win._onTabChanged = function(tab)
        local on = tab == win.ProfileTab
        tween(cardStroke, { Color = on and Theme.Accent or WHITE, Transparency = on and 0.35 or 0.93 }, 0.25)
    end
    win._sessionStart = os.clock()

    ------------------------------------------------------------------
    -- Header
    ------------------------------------------------------------------
    local Head = new("Frame", { Parent = Canvas, Position = UDim2.fromOffset(sideW, 0), Size = UDim2.new(1, -sideW, 0, headH), BackgroundTransparency = 1, ZIndex = 3 })
    win._head = Head
    new("Frame", { Parent = Head, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.93, ZIndex = 3 })
    win._pageTitle = new("TextLabel", { Parent = Head, Position = UDim2.fromOffset(22, 10), Size = UDim2.new(0, 220, 0, 22), Text = "", W = "SemiBold", TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
    win._pageSub = new("TextLabel", { Parent = Head, Position = UDim2.fromOffset(22, 32), Size = UDim2.new(0, 220, 0, 14), Text = "", W = "Regular", TextSize = 12, TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
    dragify(Head, Root, nil, function() win:_ClosePopup() end)

    local buttonsFrame = new("Frame", { Parent = Head, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.new(0, 0, 0, 32), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 5 },
        { new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }) })
    local function topBtn(key, icon, fb, order)
        local b = new("TextButton", { Parent = buttonsFrame, LayoutOrder = order, Size = UDim2.fromOffset(32, 32), BackgroundColor3 = WHITE, BackgroundTransparency = 1, Text = "", ZIndex = 5 }, { corner(8) })
        local _, ic, isText = makeIcon(b, icon, 17, Theme.Sub, fb)
        ic.ZIndex = 6
        b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0.94 }, 0.15) tintIcon(ic, isText, Theme.Text) end)
        b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 1 }, 0.2) tintIcon(ic, isText, Theme.Sub) end)
        b.MouseButton1Click:Connect(function()
            local h = win._top[key]
            if h then call(h) else win:_DefaultTop(key, b) end
        end)
        return b
    end
    -- only minimize + close by default; script buttons (bell, key, settings, user, ...) come from SetTopButton / cfg.TopButtons
    win._topBtns, win._topOrder, win._makeTopBtn = {}, 0, topBtn
    win._topDivider = new("Frame", { Parent = buttonsFrame, LayoutOrder = 90, Size = UDim2.fromOffset(9, 18), BackgroundTransparency = 1, Visible = false }, {
        new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 0.88 }),
    })
    topBtn("minimize", "minus", "-", 98)
    win._top.minimize = function() win:Minimize() end
    local closeBtn = topBtn("close", "x", "x", 99)
    win._top.close = function() win:Toggle(false) end
    closeBtn.MouseEnter:Connect(function() tween(closeBtn, { BackgroundColor3 = Theme.Bad, BackgroundTransparency = 0.8 }, 0.15) end)
    closeBtn.MouseLeave:Connect(function() tween(closeBtn, { BackgroundColor3 = WHITE, BackgroundTransparency = 1 }, 0.2) end)

    -- Search box
    local searchBox = new("Frame", {
        Parent = Head, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -205, 0.5, 0), Size = UDim2.new(0.55, -150, 0, 34), BackgroundColor3 = Theme.Field, ZIndex = 4,
    }, { corner(9), new("UISizeConstraint", { MinSize = Vector2.new(150, 34), MaxSize = Vector2.new(260, 34) }) })
    local sStroke = stroke(Theme.Accent, 0.78)
    sStroke.Parent = searchBox
    local _, sIcon, sIconText = makeIcon(searchBox, "search", 15, Theme.Dim, "?", UDim2.new(0, 11, 0.5, 0), Vector2.new(0, 0.5))
    local sInput = new("TextBox", {
        Parent = searchBox, Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -78, 1, 0), BackgroundTransparency = 1, Text = "",
        PlaceholderText = "Search...", PlaceholderColor3 = Theme.Dim, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 5,
    })
    local kbd = new("TextLabel", {
        Parent = searchBox, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Bg, BackgroundTransparency = 0, Text = "Ctrl F", TextSize = 11, W = "SemiBold", TextColor3 = Theme.Dim, ZIndex = 5,
    }, { corner(5), pad(6, 0, 6, 0), stroke(WHITE, 0.92) })
    win._searchInput = sInput
    -- the search box sits just left of the buttons, however many the script added
    local function placeSearch()
        local scale = effScale()
        local w = buttonsFrame.AbsoluteSize.X / scale
        local available = Head.AbsoluteSize.X / scale
        local searchWidth = math.clamp(available * 0.28, 126, 200)
        searchBox.Size = UDim2.fromOffset(searchWidth, 34)
        searchBox.Position = UDim2.new(1, -(14 + w + 10), 0.5, 0)
        searchBox.Visible = available >= 420
        local titleWidth = math.max(60, available - w - (searchBox.Visible and searchWidth + 72 or 58))
        win._pageTitle.Size = UDim2.fromOffset(titleWidth, 22)
        win._pageSub.Size = UDim2.fromOffset(titleWidth, 14)
        kbd.Visible = not IS_MOBILE and searchWidth >= 170
        sInput.Size = UDim2.new(1, kbd.Visible and -78 or -42, 1, 0)
    end
    connect(buttonsFrame:GetPropertyChangedSignal("AbsoluteSize"), placeSearch)
    connect(Head:GetPropertyChangedSignal("AbsoluteSize"), placeSearch)
    placeSearch()

    ------------------------------------------------------------------
    -- Pages & popups
    ------------------------------------------------------------------
    win.Pages = new("Frame", { Parent = Canvas, Position = UDim2.fromOffset(sideW, headH), Size = UDim2.new(1, -sideW, 1, -headH), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 2 })
    win._helluvaLayouts = {}
    win._helluva = buildHelluvaChrome(win, {
        new = new, corner = corner, stroke = stroke, rgb = rgb,
        connect = connect, onAccent = onAccent, Theme = Theme,
        image = function(key, label, allow) loadHelluvaImage(win, key, label, allow) end,
    })
    win:SetHelluvaCharacter(prefs["Cast Character"] or "Blitzø")
    win:SetHelluvaDecorations(prefs["Helluva Decorations"] ~= false)
    win:_ApplyThemeChrome()
    connect(Root:GetPropertyChangedSignal("AbsoluteSize"), function() win:_LayoutHelluvaChrome() end)
    win.PopupLayer = new("Frame", { Parent = Canvas, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 50 })

    -- Search results (persistent popup)
    local results = new("CanvasGroup", { Parent = win.PopupLayer, Size = UDim2.fromOffset(280, 0), BackgroundColor3 = Theme.Popup, Visible = false, GroupTransparency = 1, ZIndex = 60, Active = true }, { corner(10), stroke(WHITE, 0.88) })
    local resList = new("ScrollingFrame", { Parent = results, Size = UDim2.fromScale(1, 1), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 61 }, { vlist(2), pad(5, 5, 5, 5) })
    local resultsShown = false
    local function hideResults()
        if not resultsShown then return end
        resultsShown = false
        tween(results, { GroupTransparency = 1 }, 0.15)
        task.delay(0.16, function() if not resultsShown then results.Visible = false end end)
    end
    win._hideSearch = hideResults

    -- Resize handles
    local function resizer(handle, mode)
        local dragging, sp, ss
        connect(handle.InputBegan, function(i) if isPress(i) then dragging, sp, ss = true, ptr(i), win.Size win:_ClosePopup() end end)
        connect(UIS.InputChanged, function(i)
            if dragging and isMove(i) then
                local d = (ptr(i) - sp) / Library._Scale
                local w, h = ss.X, ss.Y
                if mode == "r" then w = ss.X + d.X
                elseif mode == "b" then h = ss.Y + d.Y
                else
                    local k = math.max(d.X / ss.X, d.Y / ss.Y)
                    w, h = ss.X * (1 + k), ss.Y * (1 + k)
                end
                win:_ApplySize(w, h, false, false)
            end
        end)
        connect(UIS.InputEnded, function(i) if dragging and isPress(i) then dragging = false end end)
    end
    local rH = new("Frame", { Parent = Root, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, 16), Size = UDim2.new(0, 8, 1, -36), BackgroundTransparency = 1, Active = true, ZIndex = 10 })
    local bH = new("Frame", { Parent = Root, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, 4), Size = UDim2.new(1, -36, 0, 8), BackgroundTransparency = 1, Active = true, ZIndex = 10 })
    local cH = new("Frame", { Parent = Root, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 4, 1, 4), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Active = true, ZIndex = 10 })
    local grip = {}
    for _, p in ipairs({ { 12, 12 }, { 7, 12 }, { 12, 7 } }) do
        table.insert(grip, new("Frame", { Parent = cH, Position = UDim2.fromOffset(p[1] - 6, p[2] - 6), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = Theme.Dim, ZIndex = 11 }, { corner("full") }))
    end
    cH.MouseEnter:Connect(function() for _, g in ipairs(grip) do tween(g, { BackgroundColor3 = Theme.Accent }, 0.15) end end)
    cH.MouseLeave:Connect(function() for _, g in ipairs(grip) do tween(g, { BackgroundColor3 = Theme.Dim }, 0.2) end end)
    resizer(rH, "r") resizer(bH, "b") resizer(cH, "c")

    ------------------------------------------------------------------
    -- Overlay: toasts, tooltip
    ------------------------------------------------------------------
    local Overlay = new("Frame", { Parent = Gui, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 50 })
    win.Overlay = Overlay
    win.ToastHolder = new("Frame", {
        Parent = Overlay, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.new(0, 310, 1, -32), BackgroundTransparency = 1,
    }, { new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder }) })
    win.Tip = new("TextLabel", {
        Parent = Overlay, Visible = false, AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = Theme.Popup, BackgroundTransparency = 0,
        TextSize = 12, TextColor3 = Theme.Sub, ZIndex = 80, Size = UDim2.fromOffset(0, 0),
    }, { corner(7), stroke(WHITE, 0.88), pad(10, 6, 10, 6) })
    connect(RunService.Heartbeat, function()
        if win.Tip.Visible then
            local m = UIS:GetMouseLocation()
            win.Tip.Position = UDim2.fromOffset(m.X + 14, m.Y + 16)
        end
    end)

    -- custom cursor: accent dot, a ring that lags behind and a short trail (Customization > Custom Cursor)
    do
        local cur = new("Frame", { Parent = Overlay, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 100 })
        local trail = {}
        for i = 1, 6 do
            local d = new("Frame", { Parent = cur, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(7 - i, 7 - i), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.25 + i * 0.11, ZIndex = 100 }, { corner("full") })
            trackAccent(d, "BackgroundColor3")
            trail[i] = { obj = d, pos = Vector2.zero }
        end
        local ring = new("Frame", { Parent = cur, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, ZIndex = 101 }, { corner("full") })
        local ringStroke = new("UIStroke", { Parent = ring, Thickness = 1.5, Color = Theme.Accent, Transparency = 0.3 })
        trackAccent(ringStroke, "Color")
        local dot = new("Frame", { Parent = cur, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = WHITE, ZIndex = 102 }, { corner("full") })
        local ringPos = Vector2.zero
        connect(RunService.RenderStepped, function(dt)
            local on = win._cursorOn and win.Open and not IS_MOBILE
            cur.Visible = on
            if not on then return end
            local m = UIS:GetMouseLocation()
            dot.Position = UDim2.fromOffset(m.X, m.Y)
            ringPos = ringPos:Lerp(m, math.min(1, dt * 18))
            ring.Position = UDim2.fromOffset(ringPos.X, ringPos.Y)
            local prev = m
            for _, t in ipairs(trail) do
                t.pos = t.pos:Lerp(prev, math.min(1, dt * 28))
                t.obj.Position = UDim2.fromOffset(t.pos.X, t.pos.Y)
                prev = t.pos
            end
        end)
    end

    win.FastMenu = buildFastMenu(win)
    win.KeybindList = buildKeybindList(win)

    -- Watermark
    local wm = new("Frame", {
        Parent = Gui, Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Side, Visible = false,
    }, { corner(8), stroke(WHITE, 0.9), pad(12, 0, 12, 0), hlist(8) })
    local wmDot = new("Frame", { Parent = wm, LayoutOrder = 1, Size = UDim2.fromOffset(7, 7), BackgroundColor3 = Theme.Accent }, { corner("full") })
    trackAccent(wmDot, "BackgroundColor3")
    local wmText = new("TextLabel", { Parent = wm, LayoutOrder = 2, Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, RichText = true, TextSize = 13 })
    win.Watermark = wm
    local frames, last, fps = 0, os.clock(), 60
    local pulse = 0
    connect(RunService.Heartbeat, function(dt)
        frames += 1
        if wm.Visible then
            pulse += dt
            wmDot.BackgroundTransparency = 0.25 + math.sin(pulse * 3) * 0.25
        end
        local now = os.clock()
        if now - last >= 0.5 then
            fps = math.floor(frames / (now - last) + 0.5)
            frames, last = 0, now
            win._fps = fps
            if wm.Visible then
                local ping = 0
                pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
                local dim = Theme.Dim:ToHex()
                wmText.Text = ('<b>%s</b>  <font color="#%s">|</font>  %d fps  <font color="#%s">|</font>  %d ms  <font color="#%s">|</font>  %s'):format(win.Title, dim, fps, dim, ping, dim, os.date("%H:%M"))
            end
        end
    end)

    -- Mobile OPEN button
    local mob = new("TextButton", {
        Parent = Gui, Position = UDim2.new(0.5, -40, 0, 70), Size = UDim2.fromOffset(80, 34), Text = "", BackgroundColor3 = WHITE, Visible = false,
    }, { corner("full"), stroke(WHITE, 0.7) })
    trackGrad(new("UIGradient", { Parent = mob, Rotation = 20 }))
    local mobInner = new("Frame", { Parent = mob, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, { hlist(6, Enum.HorizontalAlignment.Center) })
    local _, mobIc, mobIcT = makeIcon(mobInner, "layout-grid", 14, WHITE, nil)
    local mobTxt = new("TextLabel", { Parent = mobInner, LayoutOrder = 2, Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, Text = "Open", W = "SemiBold", TextSize = 13 })
    onAccent(function()
        local c = contrast(Theme.Accent)
        mobTxt.TextColor3 = c
        if mobIc then if mobIcT then mobIc.TextColor3 = c else mobIc.ImageColor3 = c end end
    end)
    win.MobileButton = mob
    do
        local dragging, moved, sp, st
        connect(mob.InputBegan, function(i) if isPress(i) then dragging, moved, sp, st = true, false, ptr(i), mob.Position end end)
        connect(UIS.InputChanged, function(i)
            if dragging and isMove(i) then
                local d = ptr(i) - sp
                if d.Magnitude > 6 then moved = true end
                if moved then mob.Position = UDim2.new(st.X.Scale, st.X.Offset + d.X, st.Y.Scale, st.Y.Offset + d.Y) end
            end
        end)
        connect(UIS.InputEnded, function(i)
            if dragging and isPress(i) then
                dragging = false
                if not moved then win:Toggle() end
            end
        end)
    end

    -- Bottom bar: a thin pill at the bottom centre of the screen (like a phone's home indicator);
    -- the default way to open the menu without a keyboard. Hit area is bigger than the line itself.
    local bar = new("TextButton", {
        Parent = Gui, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.fromOffset(BAR_W + 80, 24),
        BackgroundTransparency = 1, Text = "", Visible = false,
    })
    local barLine = new("Frame", {
        Parent = bar, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(BAR_W, 5),
        BackgroundColor3 = WHITE, BackgroundTransparency = 0.35,
    }, { corner("full") })
    local barHover = false
    local function barLook()
        tween(barLine, {
            Size = UDim2.fromOffset(math.floor(win.BarWidth * (barHover and 1.25 or 1)), barHover and 6 or 5),
            BackgroundColor3 = barHover and Theme.Accent or WHITE,
            BackgroundTransparency = barHover and 0 or (win.Open and 0.6 or 0.35),
        }, 0.25)
    end
    win._barLook = barLook
    bar.MouseEnter:Connect(function() barHover = true barLook() end)
    bar.MouseLeave:Connect(function() barHover = false barLook() end)
    connect(bar.MouseButton1Click, function() win:Toggle() end)
    win.OpenBar = bar

    -- Bar (default) / Button / Off; cfg.MobileButton from older scripts still maps onto it
    win:SetOpenControl(cfg.OpenControl or (cfg.MobileButton == true and "Button") or (cfg.MobileButton == false and "Off") or "Bar")

    ------------------------------------------------------------------
    -- Input
    ------------------------------------------------------------------
    connect(UIS.InputBegan, function(input, gp)
        local lb = Library._Listening
        if lb then
            local ut = input.UserInputType
            lb._BoundAt=os.clock()
            if ut == Enum.UserInputType.Keyboard or (ut.Name:match("^Gamepad") and input.KeyCode~=Enum.KeyCode.Unknown) then
                if input.KeyCode == Enum.KeyCode.Escape then lb:StopListen()
                elseif input.KeyCode == Enum.KeyCode.Backspace then lb:StopListen() lb:SetKey(nil)
                else lb:StopListen() lb:SetKey(input.KeyCode) end
            elseif ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.MouseButton2 or ut == Enum.UserInputType.MouseButton3 then
                lb:StopListen() lb:SetKey(ut)
            end
            return
        end
        if isPress(input) then
            local p = ptr(input)
            if win._popup and not inside(win._popup.Frame, p) and not inside(win._popup.Anchor, p) then win:_ClosePopup() end
            if resultsShown and not inside(results, p) and not inside(searchBox, p) then hideResults() end
        end
        if input.KeyCode == Enum.KeyCode.Escape and win._popup then win:_ClosePopup() end
        if win.Open and input.KeyCode == Enum.KeyCode.F and (UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)) then
            task.defer(function() sInput:CaptureFocus() end)
            return
        end
        if gp or UIS:GetFocusedTextBox() then return end
        if keyMatches(input, win.ToggleKey) then win:Toggle() return end
        for _, b in ipairs(Library._Binds) do
            if b.Key and keyMatches(input, b.Key) then
                if b.Mode == "Toggle" then b:_fire(not b.Active)
                elseif b.Mode == "Hold" then b:_fire(true) end
            end
        end
    end)
    connect(UIS.InputEnded, function(input)
        for _, b in ipairs(Library._Binds) do
            if b.Mode == "Hold" and b.Key and keyMatches(input, b.Key) then b:_fire(false) end
        end
    end)

    connect(LocalPlayer.OnTeleport, function(state)
        if win.ExecuteOnTeleport and not Library._queued and (state == Enum.TeleportState.Started or state == Enum.TeleportState.RequestedFromServer) then
            Library._queued = Library:_QueueTeleport()
        elseif state == Enum.TeleportState.Failed then
            Library._queued = false
        end
    end)

    ------------------------------------------------------------------
    -- Search logic
    ------------------------------------------------------------------
    local function jump(e)
        hideResults()
        sInput.Text = ""
        sInput:ReleaseFocus()
        e.Tab:Select()
        if e.Section.Collapsed then
            e.Section:SetCollapsed(false, true)
            task.wait(0.35)
        end
        task.wait(0.08)
        local page = e.Tab.Scroll
        local y = (e.Row.AbsolutePosition.Y - page.AbsolutePosition.Y) / effScale() + page.CanvasPosition.Y - 40
        tween(page, { CanvasPosition = Vector2.new(0, math.max(0, y)) }, 0.45)
        task.wait(0.2)
        local hl = new("Frame", { Parent = e.Row, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 1, ZIndex = 0 }, { corner(8) })
        local hs = new("UIStroke", { Parent = hl, Color = Theme.Accent, Transparency = 1, Thickness = 1.5 })
        tween(hl, { BackgroundTransparency = 0.85 }, 0.25)
        tween(hs, { Transparency = 0.2 }, 0.25)
        task.delay(1.1, function()
            tween(hl, { BackgroundTransparency = 1 }, 0.6)
            tween(hs, { Transparency = 1 }, 0.6)
            task.delay(0.65, function() hl:Destroy() end)
        end)
    end
    connect(sInput.Focused, function()
        tween(sStroke, { Color = Theme.Accent, Transparency = 0.3 }, 0.2)
        tween(kbd, { TextTransparency = 1, BackgroundTransparency = 1 }, 0.15)
        tintIcon(sIcon, sIconText, Theme.Accent)
    end)
    connect(sInput.FocusLost, function()
        tween(sStroke, { Color = WHITE, Transparency = 0.92 }, 0.2)
        if sInput.Text == "" then tween(kbd, { TextTransparency = 0, BackgroundTransparency = 0 }, 0.2) end
        tintIcon(sIcon, sIconText, Theme.Dim)
    end)
    connect(sInput:GetPropertyChangedSignal("Text"), function()
        local q = sInput.Text:lower()
        kbd.Visible = q == ""
        for _, c in ipairs(resList:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
        if q == "" then hideResults() return end
        local n = 0
        for _, e in ipairs(win._search) do
            if e.Name:lower():find(q, 1, true) then
                n += 1
                local b = new("TextButton", { Parent = resList, LayoutOrder = n, Size = UDim2.new(1, 0, 0, 42), BackgroundColor3 = WHITE, BackgroundTransparency = 1, Text = "", ZIndex = 62 }, { corner(7) })
                local _, ic, it = makeIcon(b, e.Tab.Icon or "corner-down-right", 15, Theme.Dim, "›", UDim2.new(0, 12, 0.5, 0), Vector2.new(0, 0.5))
                ic.ZIndex = 63
                ic.Parent.ZIndex = 63
                new("TextLabel", { Parent = b, Position = UDim2.fromOffset(36, 5), Size = UDim2.new(1, -44, 0, 17), Text = e.Name, TextSize = 13, W = "SemiBold", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 63 })
                new("TextLabel", { Parent = b, Position = UDim2.fromOffset(36, 22), Size = UDim2.new(1, -44, 0, 14), Text = (e.Tab.Path or e.Tab.Name) .. "  ›  " .. e.Section.Name, TextSize = 11, W = "Regular", TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 63 })
                b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0.95 }, 0.12) tintIcon(ic, it, Theme.Accent) end)
                b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 1 }, 0.15) tintIcon(ic, it, Theme.Dim) end)
                b.MouseButton1Click:Connect(function() jump(e) end)
                if n >= 12 then break end
            end
        end
        if n == 0 then
            new("TextLabel", { Parent = resList, Size = UDim2.new(1, 0, 0, 34), Text = "Nothing found", TextColor3 = Theme.Dim, TextSize = 13, ZIndex = 63 })
        end
        local rows = math.max(n, 1)
        local H = math.min(rows, 6) * (n == 0 and 36 or 44) + 10
        local s = effScale()
        local rel = (searchBox.AbsolutePosition - Canvas.AbsolutePosition) / s
        local wR = math.max(searchBox.AbsoluteSize.X / s, 280)
        results.Position = UDim2.fromOffset(rel.X + searchBox.AbsoluteSize.X / s - wR, rel.Y + searchBox.AbsoluteSize.Y / s + 6)
        tween(results, { Size = UDim2.fromOffset(wR, H) }, resultsShown and 0.2 or 0)
        if not resultsShown then
            resultsShown = true
            results.Visible = true
            results.Size = UDim2.fromOffset(wR, H)
            tween(results, { GroupTransparency = 0 }, 0.2)
        end
    end)

    ------------------------------------------------------------------
    -- System config entries
    ------------------------------------------------------------------
    Library:RegisterFunction("_WindowSize", function() return win.Size end, function(v)
        if typeof(v) == "Vector2" then win:SetSize(v.X, v.Y, true) end
    end)
    -- (Fast Menu / Keybind List positions live in the shared Settings.json, see AddSettingsTab)
    Library:RegisterFunction("_FastMenuToggles", function() return win.FastMenu.SelToggles end, function(v) win.FastMenu:SetToggles(v) end)
    Library:RegisterFunction("_FastMenuButtons", function() return win.FastMenu.SelButtons end, function(v) win.FastMenu:SetButtons(v) end)

    genv.AllenScriptsMoroElite = Library

    ------------------------------------------------------------------
    -- Intro splash
    ------------------------------------------------------------------
    if win.LoaderSound then Library:PlaySound("Loader", win.NotifySoundVolume) end
    local splash = new("CanvasGroup", { Parent = Canvas, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Bg, ZIndex = 200 })
    local sLogo = new("Frame", { Parent = splash, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(60, 60), BackgroundTransparency = 1, ZIndex = 202 })
    local sLogoScale = new("UIScale", { Parent = sLogo, Scale = 0.4 })
    local sLetter = new("TextLabel", { Parent = sLogo, Size = UDim2.fromScale(1, 1), Text = win.Title:sub(1, 1):upper(), W = "SemiBold", TextSize = 40, TextColor3 = Theme.Accent, ZIndex = 203 })
    placeLogo(win, sLogo, sLetter, 96, 203)
    local sTitle = new("TextLabel", { Parent = splash, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.42, 48), Size = UDim2.fromOffset(300, 26), Text = win.Title, W = "SemiBold", TextSize = 22, TextTransparency = 1, ZIndex = 202 })
    local sBar = new("Frame", { Parent = splash, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.42, 88), Size = UDim2.fromOffset(150, 3), BackgroundColor3 = Theme.Off, ZIndex = 202 }, { corner("full") })
    local sFill = new("Frame", { Parent = sBar, Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, ZIndex = 203 }, { corner("full") })
    trackGrad(new("UIGradient", { Parent = sFill }))
    tween(sLogoScale, { Scale = 1 }, 0.7)
    task.delay(0.15, function() tween(sTitle, { TextTransparency = 0 }, 0.5) end)
    tween(sFill, { Size = UDim2.fromScale(1, 1) }, 1.1, Enum.EasingStyle.Quart)
    task.delay(1.25, function()
        tween(splash, { GroupTransparency = 1 }, 0.4)
        task.delay(0.42, function() splash:Destroy() end)
    end)

    ------------------------------------------------------------------
    -- Minimized pill
    ------------------------------------------------------------------
    local mini = new("CanvasGroup", {
        Parent = Gui, Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Theme.Side,
        Visible = false, GroupTransparency = 1, Active = true,
    }, { corner(12), stroke(WHITE, 0.88), pad(7, 0, 14, 0), hlist(10) })
    win._mini, win._miniScale = mini, new("UIScale", { Parent = mini })
    local miniLogo = new("Frame", { Parent = mini, LayoutOrder = 1, Size = UDim2.fromOffset(42, 30), BackgroundTransparency = 1 })
    local miniLetter = new("TextLabel", { Parent = miniLogo, Size = UDim2.fromScale(1, 1), Text = win.Title:sub(1, 1):upper(), W = "SemiBold", TextSize = 20 })
    trackAccent(miniLetter, "TextColor3")
    placeLogo(win, miniLogo, miniLetter, 44, 2)
    new("TextLabel", { Parent = mini, LayoutOrder = 2, Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, Text = win.Title, W = "SemiBold", TextSize = 14 })
    makeIcon(mini, "maximize-2", 14, Theme.Sub, "+").LayoutOrder = 3
    do
        local dragging, moved, sp, st
        connect(mini.InputBegan, function(i) if isPress(i) then dragging, moved, sp, st = true, false, ptr(i), mini.Position end end)
        connect(UIS.InputChanged, function(i)
            if dragging and isMove(i) then
                local d = ptr(i) - sp
                if d.Magnitude > 6 then moved = true end
                if moved then mini.Position = UDim2.new(st.X.Scale, st.X.Offset + d.X, st.Y.Scale, st.Y.Offset + d.Y) end
            end
        end)
        connect(UIS.InputEnded, function(i)
            if dragging and isPress(i) then
                dragging = false
                if not moved then win:Toggle(true) end
            end
        end)
    end

    for _, name in ipairs(cfg.TopButtons or {}) do win:SetTopButton(name) end
    win:_BuildProfileTab()
    -- start on the profile (scripts' first tab no longer auto-selects); cfg.OpenProfile = false keeps the old behaviour
    if cfg.OpenProfile ~= false then win:SelectTab(win.ProfileTab) end
    -- once the splash is gone, show for 2 s where the menu can be reopened from
    if cfg.OpenGuide ~= false then task.delay(1.7, function() if Library.Window == win then win:ShowOpenGuide(2) end end) end

    win.Effects.Set(prefs["Background Effect"] or cfg.Effect or "Fireflies")
    -- default corner art: Marin (the one in the scarf), or Random when a script brings its own list without her
    local defArt = "Random"
    for _, e in ipairs(win.Art.List) do if e.Name == "Marin2" then defArt = "Marin2" end end
    win.Art.Set(prefs["Character Art"] or cfg.ArtDefault or (cfg.Art == false and "Off") or defArt)
    win.MenuArt.Set(prefs["Menu Art"] or cfg.MenuArtDefault or (cfg.MenuArt == false and "Off") or "Random")

    win.Open = false
    win:Toggle(true)
    return win
end

----------------------------------------------------------------------
-- Window methods
----------------------------------------------------------------------
function Window:_DefaultTop(key, btn)
    if key == "bell" then
        self:_OpenHistory(btn)
    elseif key == "key" then
        if self.ConfigsTab then self:SelectTab(self.ConfigsTab) else self:Notify({ Text = "Configs tab not created", Type = "warning" }) end
    elseif key == "settings" then
        local tab = self.SettingsTab or self:AddSettingsTab()
        self:SelectTab(tab)
    elseif key == "user" then
        self:OpenProfile()
    end
end

local TOP_ICONS = { bell = { "bell", "!" }, key = { "key-round", "K" }, settings = { "settings", "*" }, user = { "user", "U" } }

-- adds a top-bar button (or rebinds an existing one). Without a callback the built-in action runs:
-- bell = notification history, key = Configs tab, settings = Settings tab, user = profile
function Window:SetTopButton(name, cb, icon)
    name = tostring(name):lower()
    self._top[name] = cb
    if self._topBtns[name] or name == "minimize" or name == "close" then return end
    local spec = TOP_ICONS[name]
    self._topOrder += 1
    local b = self._makeTopBtn(name, icon or (spec and spec[1]) or name, spec and spec[2] or name:sub(1, 1):upper(), self._topOrder)
    self._topBtns[name] = b
    if name == "bell" then
        self._badge = new("Frame", { Parent = b, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(22, 9), Size = UDim2.fromOffset(0, 0), BackgroundColor3 = Theme.Bad, ZIndex = 7 }, { corner("full"), new("UIStroke", { Thickness = 2, Color = Theme.Bg }) })
        if self._unread > 0 then self._badge.Size = UDim2.fromOffset(8, 8) end
    end
    self._topDivider.Visible = true
end

function Window:RemoveTopButton(name)
    name = tostring(name):lower()
    local b = self._topBtns[name]
    if not b then return end
    b:Destroy()
    self._topBtns[name], self._top[name] = nil, nil
    if name == "bell" then self._badge = nil end
    self._topDivider.Visible = next(self._topBtns) ~= nil
end

-- hides the window into a small draggable pill; clicking it (or the toggle key) brings the window back
function Window:Minimize()
    if not self.Open then return end
    local mini = self._mini
    local ap = self.Root.AbsolutePosition
    mini.Position = UDim2.fromOffset(ap.X, ap.Y)
    self:Toggle(false)
    self._minimized = true
    mini.Visible = true
    mini.GroupTransparency = 1
    self._miniScale.Scale = 0.9
    tween(mini, { GroupTransparency = 0 }, 0.25)
    tween(self._miniScale, { Scale = 1 }, 0.35)
end

-- how the menu is opened without a keyboard: "Bar" (bottom of the screen), "Button" (draggable OPEN pill) or "Off"
function Window:SetOpenControl(mode)
    mode = tostring(mode)
    if mode ~= "Bar" and mode ~= "Button" and mode ~= "Off" then mode = "Bar" end
    self.OpenControl = mode
    self.OpenBar.Visible = mode == "Bar"
    self.MobileButton.Visible = mode == "Button"
end
function Window:GetOpenControl() return self.OpenControl end

-- length of the bottom open bar in px; its hit area stays 80 px wider
function Window:SetBarWidth(px)
    self.BarWidth = math.clamp(tonumber(px) or BAR_W, 40, 600)
    self.OpenBar.Size = UDim2.fromOffset(self.BarWidth + 80, 24)
    self._barLook()
end

-- briefly points at the open control: pulsing outline, an arrow and "Press here to open"
function Window:ShowOpenGuide(duration)
    local target = (self.OpenControl == "Bar" and self.OpenBar) or (self.OpenControl == "Button" and self.MobileButton) or nil
    if not target or not target.Visible then return end
    if self._guide then self._guide() end
    -- positions are relative to the overlay: its origin can sit below Roblox's top bar while the control's does not
    local ap, as = target.AbsolutePosition - self.Overlay.AbsolutePosition, target.AbsoluteSize
    local below = ap.Y < self.Overlay.AbsoluteSize.Y / 2 -- control at the top: guide goes underneath
    local parts = {}

    local outline = new("Frame", {
        Parent = self.Overlay, Position = UDim2.fromOffset(ap.X - 6, ap.Y - 6), Size = UDim2.fromOffset(as.X + 12, as.Y + 12),
        BackgroundColor3 = Theme.Accent, BackgroundTransparency = 1, ZIndex = 90,
    }, { corner("full") })
    local ost = new("UIStroke", { Parent = outline, Color = Theme.Accent, Thickness = 2, Transparency = 1 })
    local label = new("TextLabel", {
        Parent = self.Overlay, AnchorPoint = Vector2.new(0.5, below and 0 or 1), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X,
        Position = UDim2.fromOffset(ap.X + as.X / 2, below and (ap.Y + as.Y + 40) or (ap.Y - 40)),
        Text = "Press here to open", W = "SemiBold", TextSize = 14, BackgroundColor3 = Theme.Side, BackgroundTransparency = 1, TextTransparency = 1, ZIndex = 91,
    }, { corner(8), pad(12, 0, 12, 0) })
    local lst = stroke(Theme.Accent, 1)
    lst.Parent = label
    local arrowHolder, arrow, arrowIsText = makeIcon(self.Overlay, below and "arrow-up" or "arrow-down", 20, Theme.Accent, below and "^" or "v",
        UDim2.fromOffset(ap.X + as.X / 2, below and (ap.Y + as.Y + 20) or (ap.Y - 20)), Vector2.new(0.5, 0.5))
    arrowHolder.ZIndex = 91
    arrow.ZIndex = 91
    if arrowIsText then arrow.TextTransparency = 1 else arrow.ImageTransparency = 1 end
    parts = { outline, label, arrowHolder }

    local alive = true
    local function fade(on, t)
        tween(outline, { BackgroundTransparency = on and 0.88 or 1 }, t)
        tween(ost, { Transparency = on and 0 or 1 }, t)
        tween(label, { BackgroundTransparency = on and 0.05 or 1, TextTransparency = on and 0 or 1 }, t)
        tween(lst, { Transparency = on and 0.5 or 1 }, t)
        tween(arrow, arrowIsText and { TextTransparency = on and 0 or 1 } or { ImageTransparency = on and 0 or 1 }, t)
    end
    fade(true, 0.3)
    -- the arrow bobs towards the control and the outline breathes while the guide is up
    task.spawn(function()
        local base = arrowHolder.Position
        local dir = below and -1 or 1
        while alive do
            tween(arrowHolder, { Position = base + UDim2.fromOffset(0, 6 * dir) }, 0.35, Enum.EasingStyle.Sine)
            tween(ost, { Thickness = 3 }, 0.35, Enum.EasingStyle.Sine)
            task.wait(0.35)
            if not alive then break end
            tween(arrowHolder, { Position = base }, 0.35, Enum.EasingStyle.Sine)
            tween(ost, { Thickness = 1.5 }, 0.35, Enum.EasingStyle.Sine)
            task.wait(0.35)
        end
    end)
    local function finish()
        if not alive then return end
        alive = false
        self._guide = nil
        fade(false, 0.3)
        task.delay(0.32, function() for _, p in ipairs(parts) do p:Destroy() end end)
    end
    self._guide = finish
    task.delay(duration or 2, finish)
end

function Window:IsOpen() return self.Open end

function Window:Toggle(state)
    if state == nil then state = not self.Open end
    state = state and true or false
    if state == self.Open then return end
    self.Open = state
    if self._barLook then self._barLook() end
    self.Effects.OnToggle(state)
    self.Art.OnToggle(state)
    self.MenuArt.OnToggle(state)
    if self.Music then self.Music.OnToggle(state) end
    self:_ClosePopup()
    if self._hideSearch then self._hideSearch() end
    if Library._tipTarget then Library._tipTarget = nil self:_HideTip() end
    if state then
        if self._minimized then
            self._minimized = false
            local mini = self._mini
            tween(mini, { GroupTransparency = 1 }, 0.15)
            task.delay(0.16, function() if not self._minimized then mini.Visible = false end end)
        end
        self.Root.Visible = true
        local style, cv = self.OpenStyle or "Pop", self.Canvas
        cv.Size, cv.Position = UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5)
        if style == "Zoom" then
            self.AnimScale.Scale = 0.6
            tween(self.AnimScale, { Scale = 1 }, 0.5)
        elseif style == "Slide" then
            self.AnimScale.Scale = 1
            cv.Position = UDim2.new(0.5, 0, 0.5, 60)
            tween(cv, { Position = UDim2.fromScale(0.5, 0.5) }, 0.5)
        elseif style == "Fade" then
            self.AnimScale.Scale = 1
        elseif style == "TV" then
            -- a thin line that opens up like an old TV turning on
            self.AnimScale.Scale = 1
            cv.Size = UDim2.fromScale(1, 0.02)
            tween(cv, { Size = UDim2.fromScale(1, 1) }, 0.4, Enum.EasingStyle.Quart)
        else
            tween(self.AnimScale, { Scale = 1 }, 0.45)
        end
        tween(cv, { GroupTransparency = 0 }, style == "TV" and 0.12 or 0.3)
        tween(self._Shadow, { ImageTransparency = 0.2 }, 0.4)
        tween(self._AccentGlow, { ImageTransparency = 0.88 }, 0.6)
        if self.BlurEnabled then tween(self.Blur, { Size = 14 }, 0.4) end
    else
        local style = self.OpenStyle or "Pop"
        if style == "TV" then
            tween(self.Canvas, { Size = UDim2.fromScale(1, 0.02) }, 0.2, Enum.EasingStyle.Quad)
        elseif style == "Slide" then
            tween(self.Canvas, { Position = UDim2.new(0.5, 0, 0.5, 40) }, 0.22, Enum.EasingStyle.Quad)
        elseif style ~= "Fade" then
            tween(self.AnimScale, { Scale = style == "Zoom" and 0.7 or 0.94 }, 0.22, Enum.EasingStyle.Quad)
        end
        tween(self.Canvas, { GroupTransparency = 1 }, 0.2)
        if self._cursorOn then UIS.MouseIconEnabled = true end
        tween(self._Shadow, { ImageTransparency = 1 }, 0.2)
        tween(self._AccentGlow, { ImageTransparency = 1 }, 0.2)
        tween(self.Blur, { Size = 0 }, 0.25)
        task.delay(dly(0.22), function()
            if not self.Open and self.Root.Parent then self.Root.Visible = false end
        end)
    end
end

-- background particles: Library.EffectNames ("Off", "Sakura", "Snow", "Rain", "Stars", "Fireflies", "Embers", "Bubbles")
function Window:SetEffect(name) self.Effects.Set(name) end
function Window:GetEffect() return self.Effects.Name end
function Window:SetEffectDensity(d) self.Effects.SetDensity(d) end
function Window:SetEffectSpeed(k) self.Effects.SetSpeed(k) end

-- character art in the bottom corner of the screen: "Off", "Random" or a slot name from Library.Art / cfg.Art
function Window:SetArt(name) self.Art.Set(name) end
function Window:GetArt() return self.Art.Name end
function Window:SetArtSide(side) self.Art.Side = side == "Left" and "Left" or "Right" self.Art.Place() end
function Window:SetArtSize(k) self.Art.Size = math.clamp(tonumber(k) or 0.6, 0.2, 1) self.Art.Place() end
function Window:SetArtOffset(px) self.Art.Offset = math.clamp(tonumber(px) or ART_MARGIN, 0, 600) self.Art.Place() end
function Window:SetArtOpacity(k) self.Art.Opacity = math.clamp(tonumber(k) or 1, 0, 1) self.Art.Place() end
function Window:SetArtAlways(b) self.Art.SetAlways(b) end

-- art leaning on the window's top edge: "Off", "Random" or a slot name from Library.MenuArt / cfg.MenuArt
function Window:SetMenuArt(name) self.MenuArt.Set(name) end
function Window:GetMenuArt() return self.MenuArt.Name end
function Window:SetMenuArtPosition(x) self.MenuArt.Offset = math.clamp(tonumber(x) or 0.5, 0, 1) self.MenuArt.Place() end
function Window:SetMenuArtSize(k) self.MenuArt.Size = math.clamp(tonumber(k) or 0.6, 0.15, 1.5) self.MenuArt.Place() end
function Window:SetMenuArtOverlap(k) self.MenuArt.Sink = math.clamp(tonumber(k) or 0.15, 0, 0.8) self.MenuArt.Place() end
function Window:SetMenuArtOpacity(k) self.MenuArt.Opacity = math.clamp(tonumber(k) or 1, 0, 1) self.MenuArt.Place() end

----------------------------------------------------------------------
-- Customization: theme, glass, roundness, border, background, sidebar, text size, music, cursor
----------------------------------------------------------------------
function Window:_ApplyThemeChrome()
    local helluva = self.ThemeName == "Helluva Boss"
    self.HeadH = helluva and 62 or HEAD_H
    self._brand.Size = UDim2.new(1, 0, 0, self.HeadH + 8)
    self._tabScroll.Position = UDim2.fromOffset(0, self.HeadH + 12)
    self._brandTitle.Text = helluva and (self.Title == "Allen Scripts Hub" and "ALLEN SCRIPTS HUB" or self.Title) or self.Title
    self._brandTitle.FontFace = F(helluva and "Bold" or "SemiBold")
    self._brandTitle:SetAttribute("TS0", helluva and 15 or 17)
    self._brandTitle.TextSize = math.floor((helluva and 15 or 17) * Library._TextScale + 0.5)
    self._brandTitleLimit.MaxTextSize = self._brandTitle.TextSize
    self._brandSubtitle.Text = helluva and "HELLUVA BOSS" or self.Subtitle
    self._brandSubtitle.FontFace = F(helluva and "Bold" or "Regular")
    self._brandSubtitle:SetAttribute("TS0", helluva and 10 or 12)
    self._brandSubtitle.TextSize = math.floor((helluva and 10 or 12) * Library._TextScale + 0.5)
    self._brandSubtitle.TextColor3 = helluva and Theme.Accent or Theme.Dim
    if self.CurrentTab then
        self._pageSub.Text = helluva and (self.Subtitle .. "  ·  " .. self.CurrentTab.Name) or (self.Title .. "  ›  " .. self.CurrentTab.Name)
    end
    if self._helluva then self._helluva:SetEnabled(helluva) end
    self:SetSidebarWidth(self.SideW)
    self:SetBorderGlow(self.BorderGlow)
    self:_LayoutHelluvaChrome()
end
function Window:_LayoutHelluvaChrome()
    if not self._helluva then return end
    local on = self._helluva.Decorations
    local showCard = on and self.Size.Y >= 410
    self._helluva.Card.Visible = showCard
    self._tabScroll.Size = UDim2.new(1, 0, 1, -((self.HeadH or HEAD_H) + 12) - 70 - (showCard and self._helluva.CardReserve or 0))
    for _, layout in ipairs(self._helluvaLayouts) do
        layout.Columns.Position = UDim2.fromOffset(16, layout.Base + (on and self._helluva.BannerOffset or 0))
    end
    self._helluva.RefreshLayout()
end
function Window:SetHelluvaCharacter(name)
    if self._helluva then self._helluva:SetCharacter(name) end
end
function Window:SetHelluvaDecorations(on)
    if self._helluva then
        self._helluva:SetDecorations(on)
        self:_LayoutHelluvaChrome()
    end
end

local TEXT_CLASSES = { TextLabel = true, TextButton = true, TextBox = true }
local function hex(c) return c:ToHex() end

-- swaps the surface palette: every color that matches the old palette is moved to the new one
function Window:SetTheme(name)
    if name == "Black" then name = "Classic" end
    local th
    for _, t in ipairs(Library.Themes) do if t.Name == name then th = t end end
    if not th or self.ThemeName == th.Name then return end
    local map = {}
    for _, k in ipairs(THEME_KEYS) do map[hex(Theme[k])] = th[k] end
    for _, k in ipairs(THEME_KEYS) do Theme[k] = th[k] end
    self.ThemeName = th.Name
    local function swap(o, prop)
        local c = map[hex(o[prop])]
        if c then o[prop] = c end
    end
    -- Keep the recolor in one pass so rapid selections cannot interleave.
    for _, d in ipairs(self.Gui:GetDescendants()) do
        if d:IsA("GuiObject") then
            swap(d, "BackgroundColor3")
            if TEXT_CLASSES[d.ClassName] then
                swap(d, "TextColor3")
                if d:IsA("TextBox") then swap(d, "PlaceholderColor3") end
            elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
                swap(d, "ImageColor3")
            elseif d:IsA("ScrollingFrame") then
                swap(d, "ScrollBarImageColor3")
            end
        elseif d:IsA("UIStroke") then
            swap(d, "Color")
        end
    end
    local accent = Library.ThemeAccents[th.Name]
    if accent then
        if self.Prefs then
            if self.Prefs["Rainbow Accent"] then self.Prefs["Rainbow Accent"].Set(false) end
            if self.Prefs["Accent Color"] then self.Prefs["Accent Color"].Set(accent[1], true) end
            if self.Prefs["Custom Accent"] then self.Prefs["Custom Accent"].Set(accent[2], true) end
        end
        Theme.Accent = accent[2]
    end
    Library:SetAccent(Theme.Accent)
    self:_ApplyThemeChrome()
    local width = th.Name == "Helluva Boss" and 212 or SIDE_W
    self:SetSidebarWidth(width)
    if self.Prefs and self.Prefs["Sidebar Width"] then self.Prefs["Sidebar Width"].Set(width, true) end
    self:SetOpacity(self.Opacity or 1)
end

-- window glass: 1 = solid, lower lets the game show through the background, sidebar and cards
function Window:SetOpacity(k)
    k = math.clamp(tonumber(k) or 1, 0.2, 1)
    self.Opacity = k
    local t = 1 - k
    self.Canvas.BackgroundTransparency = t
    self._side.BackgroundTransparency = t
    local card = hex(Theme.Card)
    for _, d in ipairs(self.Pages:GetDescendants()) do
        if d:IsA("Frame") and (d:GetAttribute("Glass") or (hex(d.BackgroundColor3) == card and d.BackgroundTransparency < 0.5)) then
            d:SetAttribute("Glass", true)
            d.BackgroundTransparency = t * 0.7
        end
    end
end

-- 0 = square corners, 1 = as designed, 2 = extra round
function Window:SetRoundness(k)
    Library._Round = math.clamp(tonumber(k) or 1, 0, 2.5)
    for _, d in ipairs(self.Gui:GetDescendants()) do
        local r = d:IsA("UICorner") and d:GetAttribute("R0")
        if r then d.CornerRadius = UDim.new(0, r * Library._Round) end
    end
end

function Window:SetTextScale(k)
    Library._TextScale = math.clamp(tonumber(k) or 1, 0.8, 1.25)
    for _, d in ipairs(self.Gui:GetDescendants()) do
        local base = TEXT_CLASSES[d.ClassName] and d:GetAttribute("TS0")
        if base then d.TextSize = math.floor(base * Library._TextScale + 0.5) end
    end
    self._brandTitleLimit.MaxTextSize = self._brandTitle.TextSize
end

-- animated accent border around the window
function Window:SetBorderGlow(on)
    self.BorderGlow = on and true or false
    local st = self._canvasStroke
    if self._borderGrad then self._borderGrad:Destroy() self._borderGrad = nil end
    if self._borderConn then self._borderConn:Disconnect() self._borderConn = nil end
    if not self.BorderGlow then
        st.Color, st.Transparency, st.Thickness = self.ThemeName == "Helluva Boss" and Theme.Accent or WHITE, self.ThemeName == "Helluva Boss" and 0.54 or 0.9, 1
        return
    end
    st.Color, st.Transparency, st.Thickness = WHITE, 0.1, 1.5
    local g = new("UIGradient", { Parent = st })
    local function paint()
        local mid = Library._Accent2 or Theme.Accent:Lerp(Theme.Bg, 0.7)
        g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Theme.Accent), ColorSequenceKeypoint.new(0.5, mid), ColorSequenceKeypoint.new(1, Theme.Accent) })
    end
    paint()
    self._borderGrad = g
    local acc = 0
    self._borderConn = connect(RunService.RenderStepped, function(dt)
        if not self.Open then return end
        g.Rotation = (g.Rotation + dt * 60 * Library._AnimSpeed) % 360
        acc += dt
        if acc > 0.25 then acc = 0 paint() end
    end)
end

-- a see-through picture over the window content: an Art slot name, an asset id / url, or "Off"
function Window:SetWindowBackground(src)
    self.WindowBackground = src
    self._bgToken = (self._bgToken or 0) + 1
    local my = self._bgToken
    local img = self._bgImage
    if not src or src == "" or src == "Off" then img.Visible = false return end
    local entry
    for _, e in ipairs(Library.Art) do if e.Name == src then entry = e end end
    entry = entry or { Image = src }
    task.spawn(function()
        local id = Library:_ArtAsset(entry, "Art")
        if my ~= self._bgToken then return end
        if not id then img.Visible = false return end
        img.Image = id
        -- tall art stands on the right like a character, anything else fills the window
        if entry.Ratio and entry.Ratio < 1 then
            self._bgRatio.Parent = img
            img.ScaleType = Enum.ScaleType.Fit
            img.Size = UDim2.fromScale(5, 1)
        else
            self._bgRatio.Parent = nil
            img.ScaleType = Enum.ScaleType.Crop
            img.Size = UDim2.fromScale(1, 1)
        end
        img.Visible = true
    end)
end
function Window:SetWindowBackgroundVisibility(k)
    self._bgImage.ImageTransparency = 1 - math.clamp(tonumber(k) or 0.25, 0, 1)
end

-- sidebar on the "Left" (default) or "Right"
function Window:SetSidebarSide(side)
    local right = side == "Right"
    self.SidebarSide = right and "Right" or "Left"
    self._side.AnchorPoint = Vector2.new(right and 1 or 0, 0)
    self._side.Position = UDim2.fromScale(right and 1 or 0, 0)
    self._sideLine.AnchorPoint = Vector2.new(right and 0 or 1, 0)
    self._sideLine.Position = UDim2.fromScale(right and 0 or 1, 0)
    self._head.Position = UDim2.fromOffset(right and 0 or self.SideW, 0)
    self.Pages.Position = UDim2.fromOffset(right and 0 or self.SideW, self.HeadH or HEAD_H)
end

-- sidebar width in px (default 196); the header and pages take the rest
function Window:SetSidebarWidth(px)
    local w = math.clamp(math.floor(tonumber(px) or SIDE_W), 150, 320)
    self.SideW = w
    self._side.Size = UDim2.new(0, w, 1, 0)
    local headH = self.HeadH or HEAD_H
    self._head.Size = UDim2.new(1, -w, 0, headH)
    self.Pages.Size = UDim2.new(1, -w, 1, -headH)
    self:SetSidebarSide(self.SidebarSide)
    self:_LayoutHelluvaChrome()
    task.defer(function()
        for _, t in ipairs(self.Tabs) do for _, sec in ipairs(t.Sections) do sec.Sync() end end
        self:_MovePill(false)
    end)
end

-- second gradient color (logo, primary buttons, bars); nil goes back to a shade of the accent
function Library:SetAccent2(c)
    self._Accent2 = typeof(c) == "Color3" and c or nil
    self:SetAccent(Theme.Accent)
end

function Library:SetAnimationSpeed(k) self._AnimSpeed = math.clamp(tonumber(k) or 1, 0.3, 3) end

function Window:SetEffectColor(c) self.Effects.SetColor(c) end
function Window:SetEffectsAlways(b) self.Effects.SetAlways(b) end
function Window:SetCustomCursor(on)
    self._cursorOn = on and true or false
    if not self._cursorOn then UIS.MouseIconEnabled = true end
end

-- Menu music: tracks from the repo's Music/ folder (mp3/ogg), synced like the art. Plays while the menu is open.
function Window:_SetupMusic()
    local M = { Name = "Off", Volume = 0.3, List = {}, Current = nil }
    self.Music = M
    local function names()
        local t = { "Off", "Random" }
        for _, f in ipairs(M.List) do table.insert(t, (f:gsub("%.%w+$", ""))) end
        return t
    end
    M.Names = names
    local snd
    local token = 0
    local function stop()
        if snd then
            local s0 = snd
            snd = nil
            tween(s0, { Volume = 0 }, 0.5)
            task.delay(0.55, function() s0:Destroy() end)
        end
    end
    local function play()
        token += 1
        local my = token
        stop()
        local file
        if M.Name == "Random" and #M.List > 0 then
            local pool = {}
            for _, f in ipairs(M.List) do if f ~= M.Current or #M.List == 1 then table.insert(pool, f) end end
            file = pool[rnd:NextInteger(1, #pool)]
        else
            for _, f in ipairs(M.List) do if f:gsub("%.%w+$", "") == M.Name then file = f end end
        end
        M.Current = file
        if not file or not self.Open then return end
        task.spawn(function()
            local ca = getcustomasset or getsynasset
            local path = ca and Remote.fetch("Music", file, function(b) return type(b) == "string" and #b > 1000 end)
            if my ~= token or not path or not self.Open then return end
            local ok, id = pcall(ca, path)
            if not ok or not id then return end
            snd = new("Sound", { SoundId = id, Looped = true, Volume = 0, Parent = self.Gui })
            snd:Play()
            tween(snd, { Volume = M.Volume }, 1)
        end)
    end
    function M.Set(name) M.Name = tostring(name) play() end
    function M.SetVolume(v)
        M.Volume = math.clamp(tonumber(v) or 0.3, 0, 1)
        if snd then snd.Volume = M.Volume end
    end
    function M.OnToggle(open) if open then play() else token += 1 stop() end end
    task.spawn(function()
        local remote = Remote.list("Music")
        if not remote then return end
        for f in pairs(remote) do
            local low = f:lower()
            if low:find("%.mp3$") or low:find("%.ogg$") then table.insert(M.List, f) end
        end
        table.sort(M.List)
        local dd = self.Prefs and self.Prefs["Menu Music"]
        if dd then dd.Refresh(names(), true) end
        if M.Name ~= "Off" then play() end
    end)
end

function Window:SetBlur(b)
    self.BlurEnabled = b and true or false
    tween(self.Blur, { Size = (self.BlurEnabled and self.Open) and 14 or 0 }, 0.3)
end

local function parseSize(a, b)
    if typeof(a) == "UDim2" then
        local vp = workspace.CurrentCamera.ViewportSize
        return a.X.Scale * vp.X + a.X.Offset, a.Y.Scale * vp.Y + a.Y.Offset
    elseif typeof(a) == "Vector2" then return a.X, a.Y
    elseif type(a) == "table" then return a[1] or a.Width or a.X or a.w, a[2] or a.Height or a.Y or a.h end
    return a, b
end

function Window:_ApplySize(w, h, animate, keepCenter)
    w = math.clamp(tonumber(w) or self.Size.X, MIN_W, MAX_W)
    h = math.clamp(tonumber(h) or self.Size.Y, MIN_H, MAX_H)
    local s = Library._Scale
    local pos = self.Root.Position
    if keepCenter then
        pos = UDim2.new(pos.X.Scale, pos.X.Offset + (self.Size.X - w) * s / 2, pos.Y.Scale, pos.Y.Offset + (self.Size.Y - h) * s / 2)
    end
    self.Size = Vector2.new(w, h)
    if animate then
        tween(self.Root, { Size = UDim2.fromOffset(w, h), Position = pos }, 0.4)
    else
        self.Root.Size = UDim2.fromOffset(w, h)
        self.Root.Position = pos
    end
end
function Window:SetSize(a, b, animate)
    local w, h = parseSize(a, b)
    if type(b) == "boolean" and animate == nil then animate = b end
    self:_ApplySize(w, h, animate, true)
end
function Window:GetSize() return self.Size end

function Window:_SetUIScale(n)
    n = math.clamp(tonumber(n) or 1, 0.5, 1.5)
    local old = Library._Scale
    if n == old then return end
    local pos = self.Root.Position
    Library._Scale = n
    self:_ClosePopup()
    tween(self.Root, { Position = UDim2.new(pos.X.Scale, pos.X.Offset + self.Size.X * (old - n) / 2, pos.Y.Scale, pos.Y.Offset + self.Size.Y * (old - n) / 2) }, 0.35)
    local tw = tween(self.RootScale, { Scale = n }, 0.35)
    tw.Completed:Once(function()
        for _, t in ipairs(self.Tabs) do for _, s in ipairs(t.Sections) do s.Sync() end end
        self:_MovePill(false)
    end)
end

function Window:SetToggleKey(k)
    local key = resolveKey(k)
    if not key then return end
    self.ToggleKey = key
    local u = self._ui.MenuBind
    if u then u.Set(key, true) end
end
function Window:GetToggleKey() return self.ToggleKey end
function Window:GetFastMenu() return self.FastMenu end
function Window:GetKeybindList() return self.KeybindList end

function Window:_AddSearch(name, row, section)
    table.insert(self._search, { Name = name, Row = row, Section = section, Tab = section.Tab })
end

function Window:_ShowTip(text)
    self.Tip.Text = text
    self.Tip.Visible = true
    self.Tip.TextTransparency = 1
    self.Tip.BackgroundTransparency = 1
    tween(self.Tip, { TextTransparency = 0, BackgroundTransparency = 0 }, 0.15)
end
function Window:_HideTip() self.Tip.Visible = false end

-- generic popup inside the window (dropdowns, color pickers, history)
function Window:_ClosePopup()
    local p = self._popup
    if not p then return end
    self._popup = nil
    if p.OnClose then call(p.OnClose) end
    tween(p.Frame, { GroupTransparency = 1, Position = p.Frame.Position - UDim2.fromOffset(0, 6) }, 0.15)
    task.delay(0.16, function() p.Frame:Destroy() end)
end

-- minHeight: the popup may shrink down to this to stay below its anchor (scrollable content);
-- omit it for fixed-size content, which flips above when it does not fit
function Window:_OpenPopup(anchor, width, height, build, onClose, alignRight, minHeight)
    self:_ClosePopup()
    local s = effScale()
    local canvas = self.Canvas
    local ap = (anchor.AbsolutePosition - canvas.AbsolutePosition) / s
    local as = anchor.AbsoluteSize / s
    local cw, ch = canvas.AbsoluteSize.X / s, canvas.AbsoluteSize.Y / s
    local x = alignRight == false and ap.X or (ap.X + as.X - width)
    x = math.clamp(x, 8, cw - width - 8)
    local y = ap.Y + as.Y + 6
    local below = ch - 8 - y
    local above = ap.Y - 6 - 8
    if height > below then
        local floor = minHeight or height
        if below >= math.min(floor, height) then
            height = below
        elseif above > below then
            height = math.min(height, above)
            y = ap.Y - 6 - height
        else
            height = below
        end
    end
    local f = new("CanvasGroup", {
        Parent = self.PopupLayer, Position = UDim2.fromOffset(x, y - 6), Size = UDim2.fromOffset(width, height),
        BackgroundColor3 = Theme.Popup, GroupTransparency = 1, ZIndex = 60, Active = true, -- swallow clicks so rows under the popup stay untouched
    }, { corner(10), stroke(WHITE, 0.88) })
    build(f)
    tween(f, { GroupTransparency = 0, Position = UDim2.fromOffset(x, y) }, 0.25)
    self._popup = { Frame = f, Anchor = anchor, OnClose = onClose }
    return self._popup
end

function Window:_OpenColorPopup(anchor, get, set)
    if self._popup and self._popup.Anchor == anchor then self:_ClosePopup() return end
    local picker
    local p = self:_OpenPopup(anchor, 240, 256, function(body)
        pad(10, 10, 10, 10).Parent = body
        picker = buildPicker(body, get(), set)
    end)
    p.Picker = picker
end

function Window:_OpenHistory(anchor)
    if self._popup and self._popup.Anchor == anchor then self:_ClosePopup() return end
    self._unread = 0
    if self._badge then tween(self._badge, { Size = UDim2.fromOffset(0, 0) }, 0.2) end
    local hist = Library._History
    local n = math.min(#hist, 6)
    local H = 44 + math.max(n, 1) * 48 + 6
    self:_OpenPopup(anchor, 300, H, function(body)
        new("TextLabel", { Parent = body, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 0, 40), Text = "Notifications", W = "SemiBold", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left })
        new("TextLabel", { Parent = body, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 0, 40), Text = #hist .. " total", TextSize = 12, W = "Regular", TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Right })
        new("Frame", { Parent = body, Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.93 })
        local list = new("Frame", { Parent = body, Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -44), BackgroundTransparency = 1 }, { vlist(0), pad(6, 0, 6, 6) })
        if n == 0 then
            new("TextLabel", { Parent = list, Size = UDim2.new(1, 0, 0, 48), Text = "No notifications yet", TextColor3 = Theme.Dim, TextSize = 13 })
        end
        local colors = { info = Theme.Info, success = Theme.Good, warning = Theme.Warn, error = Theme.Bad }
        for i = #hist, #hist - n + 1, -1 do
            local e = hist[i]
            local r = new("Frame", { Parent = list, LayoutOrder = #hist - i, Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1 })
            new("Frame", { Parent = r, Position = UDim2.fromOffset(10, 13), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = colors[e.Type] or Theme.Accent }, { corner("full") })
            new("TextLabel", { Parent = r, Position = UDim2.fromOffset(28, 6), Size = UDim2.new(1, -80, 0, 18), Text = e.Title, W = "SemiBold", TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
            new("TextLabel", { Parent = r, Position = UDim2.fromOffset(28, 24), Size = UDim2.new(1, -38, 0, 16), Text = e.Text, W = "Regular", TextSize = 12, TextColor3 = Theme.Sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
            new("TextLabel", { Parent = r, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(50, 18), Text = os.date("%H:%M", e.Time), W = "Regular", TextSize = 11, TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Right })
        end
    end)
end

-- Profile page (hidden tab, opened from the user card). Left: the 3D character. Right: universal
-- Account / Session info. Scripts add their own sections through Window:GetProfileTab().
function Window:_BuildProfileTab()
    local win = self
    local tab = self:CreateTab({ Name = "Profile", Icon = "user", Hidden = true })
    self.ProfileTab = tab

    local charSec = tab:Column("left"):CreateSection({ Name = "Character", Icon = "user-round", Collapsible = false })
    local preview = charSec:AddCharacterPreview({ Name = "Profile Preview", Height = 330 })
    charSec:AddButton({ Name = "Refresh Model", Tooltip = "Rebuilds the 3D preview from your current character", Icon = "refresh-cw", NoFastMenu = true, Callback = function() preview.Refresh() end })

    -- Backpack: every Tool in the player's Backpack plus the one in hand, same names grouped with a count
    local bag = tab:Column("left"):CreateSection({ Name = "Backpack", Icon = "backpack", Collapsible = false })
    local bagCount = bag:AddLabel("Loading...")
    local bagList = new("Frame", { Parent = bag.Content, LayoutOrder = nextOrder(bag), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, { vlist(4), pad(4, 0, 4, 4) })
    local pending = false
    local function renderBag()
        pending = false
        for _, c in ipairs(bagList:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
        local items, order = {}, {}
        local function add(tool, equipped)
            local e = items[tool.Name]
            if not e then
                e = { Name = tool.Name, Count = 0, Equipped = false, Texture = tool.TextureId }
                items[tool.Name] = e
                table.insert(order, e)
            end
            e.Count += 1
            e.Equipped = e.Equipped or equipped
        end
        local char = LocalPlayer.Character
        if char then for _, t in ipairs(char:GetChildren()) do if t:IsA("Tool") then add(t, true) end end end
        local pack = LocalPlayer:FindFirstChildOfClass("Backpack")
        if pack then for _, t in ipairs(pack:GetChildren()) do if t:IsA("Tool") then add(t, false) end end end
        table.sort(order, function(a, b)
            if a.Equipped ~= b.Equipped then return a.Equipped end
            return a.Name:lower() < b.Name:lower()
        end)
        local total = 0
        for i, e in ipairs(order) do
            total += e.Count
            local row = new("Frame", { Parent = bagList, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Theme.Field }, { corner(8) })
            if e.Equipped then
                local st = stroke(Theme.Accent, 0.45)
                st.Parent = row
            end
            local iconBox = new("Frame", { Parent = row, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = Theme.Bg }, { corner(6) })
            if e.Texture and e.Texture ~= "" then
                new("ImageLabel", { Parent = iconBox, Size = UDim2.fromScale(1, 1), Image = e.Texture }, { corner(6) })
            else
                makeIcon(iconBox, "box", 13, Theme.Dim, "#")
            end
            new("TextLabel", { Parent = row, Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -130, 1, 0), Text = e.Name, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
            local right = new("Frame", { Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1 },
                { hlist(6, Enum.HorizontalAlignment.Right) })
            if e.Equipped then
                local tag = new("TextLabel", { Parent = right, LayoutOrder = 1, Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, Text = "IN HAND", W = "SemiBold", TextSize = 10, BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.82 }, { corner(5), pad(6, 0, 6, 0) })
                tag.TextColor3 = Theme.Accent
            end
            if e.Count > 1 then
                new("TextLabel", { Parent = right, LayoutOrder = 2, Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, Text = "x" .. e.Count, W = "SemiBold", TextSize = 12, TextColor3 = Theme.Sub })
            end
        end
        if total == 0 then
            new("TextLabel", { Parent = bagList, Size = UDim2.new(1, 0, 0, 30), Text = "Backpack is empty", TextColor3 = Theme.Dim, TextSize = 13 })
        end
        bagCount.Set(("<b>%d</b> item%s, <b>%d</b> kind%s"):format(total, total == 1 and "" or "s", #order, #order == 1 and "" or "s"))
    end
    -- batch bursts of changes (respawn refills the whole backpack at once) into one redraw
    local function queueBag()
        if pending then return end
        pending = true
        task.defer(renderBag)
    end
    local watched = {}
    local function watch(container)
        if not container or watched[container] then return end
        watched[container] = true
        connect(container.ChildAdded, function(c) if c:IsA("Tool") then queueBag() end end)
        connect(container.ChildRemoved, function(c) if c:IsA("Tool") then queueBag() end end)
    end
    watch(LocalPlayer:FindFirstChildOfClass("Backpack"))
    watch(LocalPlayer.Character)
    connect(LocalPlayer.ChildAdded, function(c) if c:IsA("Backpack") then watch(c) queueBag() end end)
    connect(LocalPlayer.CharacterAdded, function(c) watch(c) queueBag() end)
    renderBag()

    -- identity block: avatar, display name, @username, badges
    local acc = tab:Column("right"):CreateSection({ Name = "Account", Icon = "fingerprint", Collapsible = false })
    local id = new("Frame", { Parent = acc.Content, LayoutOrder = nextOrder(acc), Size = UDim2.new(1, 0, 0, 74), BackgroundTransparency = 1 })
    local av = new("Frame", { Parent = id, Position = UDim2.fromOffset(8, 10), Size = UDim2.fromOffset(54, 54), BackgroundColor3 = Theme.Field }, { corner("full") })
    local avStroke = new("UIStroke", { Parent = av, Thickness = 2, Color = Theme.Accent })
    trackAccent(avStroke, "Color")
    fillAvatar(av, 22, 1)
    new("TextLabel", { Parent = id, Position = UDim2.fromOffset(76, 12), Size = UDim2.new(1, -84, 0, 24), Text = LocalPlayer.DisplayName, W = "SemiBold", TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
    new("TextLabel", { Parent = id, Position = UDim2.fromOffset(76, 36), Size = UDim2.new(1, -84, 0, 16), Text = "@" .. LocalPlayer.Name, W = "Regular", TextSize = 13, TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
    local badges = new("Frame", { Parent = id, Position = UDim2.fromOffset(76, 55), Size = UDim2.new(1, -84, 0, 18), BackgroundTransparency = 1 }, { hlist(5) })
    local function badge(text, color, order)
        local b = new("TextLabel", {
            Parent = badges, LayoutOrder = order, Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, Text = text,
            W = "SemiBold", TextSize = 10, TextColor3 = color, BackgroundColor3 = color, BackgroundTransparency = 0.85,
        }, { corner(5), pad(7, 0, 7, 0) })
        return b
    end
    local ageDays = LocalPlayer.AccountAge
    if LocalPlayer.MembershipType == Enum.MembershipType.Premium then badge("PREMIUM", Theme.Warn, 1) end
    if LocalPlayer.HasVerifiedBadge then badge("VERIFIED", Theme.Info, 2) end
    local accentBadge = badge(ageDays >= 365 and ((ageDays // 365) .. "Y ACCOUNT") or "NEW ACCOUNT", Theme.Accent, 3)
    onAccent(function() accentBadge.TextColor3 = Theme.Accent accentBadge.BackgroundColor3 = Theme.Accent end)

    local years, months = ageDays // 365, (ageDays % 365) // 30
    acc:AddStat({ Name = "User ID", Value = LocalPlayer.UserId, Copy = true })
    acc:AddStat({ Name = "Account Age", Value = (years > 0 and (years .. "y ") or "") .. months .. "mo  <font color=\"#" .. Theme.Dim:ToHex() .. "\">(" .. ageDays .. " days)</font>" })
    acc:AddStat({ Name = "Joined Roblox", Value = os.date("%d %b %Y", os.time() - ageDays * 86400) })
    acc:AddStat({ Name = "Profile Link", Value = "roblox.com/users/" .. LocalPlayer.UserId, Copy = true })

    local function clock(sec)
        sec = math.floor(sec)
        return ("%d:%02d:%02d"):format(sec // 3600, sec % 3600 // 60, sec % 60)
    end
    local sess = tab:Column("right"):CreateSection({ Name = "Session", Icon = "activity", Collapsible = false })
    local gameStat = sess:AddStat({ Name = "Game", Value = "..." })
    task.spawn(function()
        local ok, info = pcall(function() return S("MarketplaceService"):GetProductInfo(game.PlaceId) end)
        gameStat.Set(ok and info and info.Name or tostring(game.PlaceId))
    end)
    sess:AddStat({ Name = "Players", Get = function() return #Players:GetPlayers() .. " / " .. Players.MaxPlayers end })
    sess:AddStat({ Name = "Ping", Interval = 0.5, Get = function()
        local ping = 0
        pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
        return ping .. " ms"
    end })
    sess:AddStat({ Name = "FPS", Interval = 0.5, Get = function() return win._fps or "-" end })
    sess:AddStat({ Name = "Session Time", Get = function() return clock(os.clock() - (win._sessionStart or os.clock())) end })
    sess:AddStat({ Name = "Server Uptime", Get = function() return clock(workspace.DistributedGameTime) end })
    local okExec, exec = pcall(function() return identifyexecutor and identifyexecutor() end)
    sess:AddStat({ Name = "Executor", Value = (okExec and exec) or "Unknown" })
    sess:AddButton({ Name = "Copy Join Script", Icon = "link", NoFastMenu = true, Tooltip = "A one-line script that joins this exact server", Callback = function()
        local line = ('game:GetService("TeleportService"):TeleportToPlaceInstance(%d, "%s")'):format(game.PlaceId, game.JobId)
        local sc = setclipboard or toclipboard
        if sc then pcall(sc, line) end
        win:Notify({ Title = "Session", Text = "Join script copied", Type = "success", Sound = false, Duration = 2 })
    end })

    -- sections a script adds later go left/right alternately, not into the last column used here
    tab._col = nil
    return tab
end

-- the profile tab, for scripts to add their own sections: Window:GetProfileTab():Column("right"):CreateSection{...}
function Window:GetProfileTab() return self.ProfileTab end

function Window:OpenProfile()
    if self.ProfileTab then self:SelectTab(self.ProfileTab) end
end

-- Notifications
function Window:Notify(o)
    if type(o) == "string" then o = { Text = o } end
    o = o or {}
    local typ = tostring(o.Type or "info"):lower()
    if typ == "warn" then typ = "warning" end
    local colors = { info = Theme.Info, success = Theme.Good, warning = Theme.Warn, error = Theme.Bad }
    local icons = { info = "info", success = "circle-check", warning = "triangle-alert", error = "circle-x" }
    local titles = { info = "Info", success = "Success", warning = "Warning", error = "Error" }
    local color = colors[typ] or Theme.Accent
    local title = o.Title or titles[typ] or "Notice"
    local text = tostring(o.Text or o.Content or o.Description or "")
    local duration = o.Duration or 4
    table.insert(Library._History, { Title = title, Text = text, Type = typ, Time = os.time() })
    if not self.Open or not (self._popup and self._popup.Anchor) then
        self._unread += 1
        if self._badge then tween(self._badge, { Size = UDim2.fromOffset(8, 8) }, 0.3) end
    end

    if o.Sound ~= false and self.NotifySound then
        local sn = typ == "warning" and "Warn" or typ == "error" and "Error" or self.NotifySoundName
        Library:PlaySound(sn, self.NotifySoundVolume)
    end

    local wrap = new("Frame", { Parent = self.ToastHolder, LayoutOrder = math.floor(os.clock() * 1000), Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, ClipsDescendants = false })
    local card = new("CanvasGroup", {
        Parent = wrap, Position = UDim2.fromOffset(50, 0), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Side, GroupTransparency = 1, Active = true,
    }, { corner(12), stroke(WHITE, 0.88) })
    local tint = new("Frame", { Parent = card, Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BackgroundTransparency = 0.9 })
    new("UIGradient", { Parent = tint, Transparency = NumberSequence.new(0.2, 1) })
    local content = new("Frame", { Parent = card, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, { pad(56, 12, 34, 16), vlist(3) })
    local iconBg = new("Frame", { Parent = card, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = color, BackgroundTransparency = 0.82 }, { corner(9) })
    makeIcon(iconBg, icons[typ] or "info", 16, color, "!")
    new("TextLabel", { Parent = content, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 18), Text = title, W = "SemiBold", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
    if text ~= "" then
        new("TextLabel", { Parent = content, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = text, W = "Regular", TextSize = 13, TextColor3 = Theme.Sub, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left })
    end
    local closeB = new("TextButton", { Parent = card, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 10), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Text = "", ZIndex = 6 })
    local _, cIc, cIt = makeIcon(closeB, "x", 13, Theme.Dim, "x")
    closeB.MouseEnter:Connect(function() tintIcon(cIc, cIt, Theme.Text) end)
    closeB.MouseLeave:Connect(function() tintIcon(cIc, cIt, Theme.Dim) end)
    local barBg = new("Frame", { Parent = card, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = WHITE, BackgroundTransparency = 0.95 })
    local bar = new("Frame", { Parent = barBg, Size = UDim2.fromScale(1, 1), BackgroundColor3 = color })
    new("UIGradient", { Parent = bar, Transparency = NumberSequence.new(0.6, 0) })

    local gone = false
    local function dismiss()
        if gone then return end
        gone = true
        tween(card, { Position = UDim2.fromOffset(60, 0), GroupTransparency = 1 }, 0.3)
        task.delay(0.25, function()
            tween(wrap, { Size = UDim2.new(1, 0, 0, 0) }, 0.3)
            task.delay(0.32, function() wrap:Destroy() end)
        end)
    end
    closeB.MouseButton1Click:Connect(dismiss)
    task.spawn(function()
        RunService.Heartbeat:Wait()
        RunService.Heartbeat:Wait()
        if gone or not card.Parent then return end
        local h = card.AbsoluteSize.Y + 8
        tween(wrap, { Size = UDim2.new(1, 0, 0, h) }, 0.35)
        tween(card, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }, 0.5)
        tween(bar, { Size = UDim2.fromScale(0, 1) }, duration, Enum.EasingStyle.Linear)
        task.wait(duration)
        dismiss()
    end)
    return { Dismiss = dismiss }
end
function Library:Notify(o) if self.Window then return self.Window:Notify(o) end end

-- Tabs
function Window:AddTabLabel(text)
    new("TextLabel", { Parent = self.TabList, LayoutOrder = #self.Tabs * 2 + 1, Size = UDim2.new(1, 0, 0, 26), Text = tostring(text), W = "Medium", TextSize = 12, TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, { pad(12, 8, 0, 0) })
end

function Window:CreateTab(cfg)
    cfg = cfg or {}
    -- Hidden = true: a page with no sidebar button (opened from code, e.g. the profile)
    local tab = setmetatable({ Window = self, Name = cfg.Name or "Tab", Icon = cfg.Icon, Sections = {}, Hidden = cfg.Hidden }, Tab)
    local btn = new("TextButton", { Parent = self.TabList, LayoutOrder = #self.Tabs * 2 + 2, Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = WHITE, BackgroundTransparency = 1, Text = "", ZIndex = 4, Visible = not cfg.Hidden }, { corner(9) })
    local xo = 14
    local iconObj, iconText
    if cfg.Icon then
        local h
        h, iconObj, iconText = makeIcon(btn, cfg.Icon, 17, Theme.Dim, tab.Name:sub(1, 1), UDim2.new(0, 14, 0.5, 0), Vector2.new(0, 0.5))
        iconObj.ZIndex = 5
        xo = 42
    end
    local lbl = new("TextLabel", { Parent = btn, Position = UDim2.fromOffset(xo, 0), Size = UDim2.new(1, -xo - 6, 1, 0), Text = tab.Name, TextColor3 = Theme.Sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })

    local holder = new("CanvasGroup", { Parent = self.Pages, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, GroupTransparency = 1 })
    local page = new("ScrollingFrame", { Parent = holder, Size = UDim2.fromScale(1, 1), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3 })
    trackAccent(page, "ScrollBarImageColor3")
    -- UIPadding inside a ScrollingFrame shifts children but scale sizes still use the full width,
    -- so the margins live on a plain container instead
    local cols = new("Frame", { Parent = page, Position = UDim2.fromOffset(16, 16), Size = UDim2.new(1, -32, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, { pad(0, 0, 0, 16) })
    if self._helluva and not cfg.Hidden and cfg.Name ~= "Settings" and cfg.Name ~= "Customization" and cfg.Name ~= "Configs" then
        tab.HelluvaBanner = self._helluva:BuildBanner(page)
        self._helluvaLayouts[#self._helluvaLayouts + 1] = { Columns = cols, Base = 16 }
        cols.Position = UDim2.fromOffset(16, self._helluva.Decorations and 16 + self._helluva.BannerOffset or 16)
    end
    local left = new("Frame", { Parent = cols, Size = UDim2.new(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, { vlist(12) })
    local right = new("Frame", { Parent = cols, Position = UDim2.new(0.5, 6, 0, 0), Size = UDim2.new(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, { vlist(12) })
    page:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
        if self._popup then self:_ClosePopup() end
    end)
    tab.Page, tab.Scroll, tab.Button, tab._cols = holder, page, btn, cols
    tab.LeftCol = setmetatable({ Tab = tab, Frame = left }, Column)
    tab.RightCol = setmetatable({ Tab = tab, Frame = right }, Column)

    function tab._setSelected(on)
        tween(lbl, { TextColor3 = on and Theme.Text or Theme.Sub }, 0.25)
        lbl.FontFace = F(on and "SemiBold" or "Medium")
        if iconObj then tintIcon(iconObj, iconText, on and Theme.Accent or Theme.Dim, 0.25) end
    end
    onAccent(function() if iconObj and self.CurrentTab == tab then tintIcon(iconObj, iconText, Theme.Accent, 0) end end)
    btn.MouseEnter:Connect(function() if self.CurrentTab ~= tab then tween(btn, { BackgroundTransparency = 0.965 }, 0.15) tween(lbl, { TextColor3 = Theme.Text }, 0.15) end end)
    btn.MouseLeave:Connect(function() tween(btn, { BackgroundTransparency = 1 }, 0.2) if self.CurrentTab ~= tab then tween(lbl, { TextColor3 = Theme.Sub }, 0.2) end end)
    btn.MouseButton1Click:Connect(function() self:SelectTab(tab) end)

    table.insert(self.Tabs, tab)
    if not self.CurrentTab and not cfg.Hidden then task.defer(function() if not self.CurrentTab then self:SelectTab(tab) end end) end
    return tab
end

function Window:_MovePill(animate)
    local tab = self.CurrentTab
    if not tab then return end
    if tab.Hidden then
        self._pill.Visible = false
        return
    end
    local s = effScale()
    local y = (tab.Button.AbsolutePosition.Y - self.TabList.AbsolutePosition.Y) / s
    local goal = UDim2.fromOffset(10, y)
    if animate and self._pill.Visible then
        tween(self._pill, { Position = goal }, 0.4)
    else
        self._pill.Position = goal
        self._pill.Visible = true
    end
end

function Window:SelectTab(tab)
    if self.CurrentTab == tab then return end
    self:_ClosePopup()
    local old = self.CurrentTab
    -- tab animation: "Slide Up" (default), "Slide Side", "Fade" or "None"
    local anim = self.TabAnim or "Slide Up"
    local outPos = anim == "Slide Up" and UDim2.fromOffset(0, -8) or anim == "Slide Side" and UDim2.fromOffset(-24, 0) or UDim2.fromOffset(0, 0)
    local inPos = anim == "Slide Up" and UDim2.fromOffset(0, 14) or anim == "Slide Side" and UDim2.fromOffset(24, 0) or UDim2.fromOffset(0, 0)
    if old then
        old._setSelected(false)
        local oh = old.Page
        if anim == "None" then
            oh.Visible = false
        else
            tween(oh, { GroupTransparency = 1, Position = outPos }, 0.15)
            task.delay(dly(0.15), function() if self.CurrentTab ~= old then oh.Visible = false end end)
        end
    end
    self.CurrentTab = tab
    tab._setSelected(true)
    self:_MovePill(true)
    if self._onTabChanged then self._onTabChanged(tab) end
    local holder = tab.Page
    holder.Visible = true
    if anim == "None" then
        holder.Position, holder.GroupTransparency = UDim2.fromOffset(0, 0), 0
    else
        holder.Position = inPos
        holder.GroupTransparency = 1
        tween(holder, { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) }, 0.4)
    end
    -- header title swap
    local t, st = self._pageTitle, self._pageSub
    t.Text = tab.Name
    st.Text = self.ThemeName == "Helluva Boss" and (self.Subtitle .. "  ·  " .. tab.Name) or (self.Title .. "  ›  " .. tab.Name)
    t.TextTransparency, st.TextTransparency = 1, 1
    t.Position = UDim2.fromOffset(22, 16)
    tween(t, { TextTransparency = 0, Position = UDim2.fromOffset(22, 10) }, 0.35)
    tween(st, { TextTransparency = 0 }, 0.45)
    task.defer(function()
        for _, s in ipairs(tab.Sections) do s.Sync() end
        if tab._layoutSubs then tab._layoutSubs() end
    end)
end

----------------------------------------------------------------------
-- Getters / setters
----------------------------------------------------------------------
local function prop(name, key, ui, coerce)
    Window["Set" .. name] = function(self, v)
        v = coerce(v)
        if v == nil or self[key] == v then return end
        self[key] = v
        local u = self._ui[ui]
        if u then u.Set(ui == "NotifySoundVolume" and v * 100 or v, true) end
    end
    Window["Get" .. name] = function(self) return self[key] end
end
local function toBool(v) return v and true or false end
prop("LoaderSound", "LoaderSound", "LoaderSound", toBool)
prop("NotifySound", "NotifySound", "NotifySound", toBool)
prop("NotifySoundName", "NotifySoundName", "NotifySoundName", function(v) return table.find(Library.SoundNames, v) and v or nil end)
prop("NotifySoundVolume", "NotifySoundVolume", "NotifySoundVolume", function(v) v = tonumber(v) if not v then return nil end if v > 1 then v = v / 100 end return math.clamp(v, 0, 1) end)
prop("ExecuteOnTeleport", "ExecuteOnTeleport", "ExecuteOnTeleport", toBool)
prop("TeleportDelay", "TeleportDelay", "TeleportDelay", function(v) v = tonumber(v) return v and math.clamp(v, 0, 30) or nil end)
prop("TeleportFile", "TeleportFile", "TeleportFile", function(v) return type(v) == "string" and v or nil end)

----------------------------------------------------------------------
-- Settings & Configs tabs
----------------------------------------------------------------------
function Window:AddConfigsTab()
    if self.ConfigsTab then return self.ConfigsTab end
    local tab = self:CreateTab({ Name = "Configs", Icon = "folder-cog" })
    self.ConfigsTab = tab
    local L, R = tab:Column("left"), tab:Column("right")
    local sec = L:CreateSection({ Name = "Configuration", Icon = "save" })
    local more = R:CreateSection({ Name = "More Actions", Icon = "list-checks" })
    local share = R:CreateSection({ Name = "Share", Icon = "share-2", Collapsible = true })
    local selected, newName

    local nameBox = sec:AddTextbox({ Name = "Config Name", Tooltip = "Name for a new config", Placeholder = "my config", NoConfig = true, Callback = function(t) newName = t end })
    local dropdown
    local autoLbl = more:AddLabel("Auto-Load: None")
    local function refreshAuto()
        local a = Library:GetAutoLoad()
        autoLbl.Set(("Auto-Load: %s"):format(a and ('<font color="#%s"><b>%s</b></font>'):format(Theme.Accent:ToHex(), a) or "None"))
    end
    local function refreshList(keep)
        local list = Library:GetConfigs()
        dropdown.Refresh(list, true)
        if keep and table.find(list, keep) then dropdown.Set(keep, true) selected = keep end
        refreshAuto()
    end
    local function need()
        if not selected then self:Notify({ Title = "Configs", Text = "Select a config first", Type = "warning" }) return false end
        return true
    end
    sec:AddButton({ Name = "Create Config", Tooltip = "Saves all current settings as a new config for this game", Icon = "plus", Primary = true, NoFastMenu = true, Callback = function()
        local n = sanitize(newName or nameBox.Get())
        if n == "" then self:Notify({ Title = "Configs", Text = "Enter a config name", Type = "warning" }) return end
        local ok, err = Library:SaveConfig(n)
        if ok then
            self:Notify({ Title = "Configs", Text = "Created '" .. n .. "'", Type = "success" })
            refreshList(n)
        else
            self:Notify({ Title = "Configs", Text = tostring(err), Type = "error" })
        end
    end })
    dropdown = sec:AddDropdown({ Name = "Select Config", Tooltip = "Pick a saved config to load, overwrite or delete", Options = Library:GetConfigs(), NoConfig = true, Callback = function(v) selected = v end })
    sec:AddButton({ Name = "Load", Tooltip = "Applies the selected config", Icon = "download", NoFastMenu = true, Callback = function()
        if not need() then return end
        local ok, err = Library:LoadConfig(selected)
        self:Notify({ Title = "Configs", Text = ok and ("Loaded '" .. selected .. "'") or tostring(err), Type = ok and "success" or "error" })
    end })
    sec:AddButton({ Name = "Delete", Tooltip = "Removes the selected config file", Icon = "trash-2", NoFastMenu = true, Callback = function()
        if not need() then return end
        local n = selected
        Library:DeleteConfig(n)
        selected = nil
        refreshList()
        self:Notify({ Title = "Configs", Text = "Deleted '" .. n .. "'", Type = "success" })
    end })

    more:AddButton({ Name = "Overwrite", Tooltip = "Saves current settings into the selected config", Icon = "save", NoFastMenu = true, Callback = function()
        if not need() then return end
        local ok, err = Library:SaveConfig(selected)
        self:Notify({ Title = "Configs", Text = ok and ("Overwrote '" .. selected .. "'") or tostring(err), Type = ok and "success" or "error" })
    end })
    more:AddButton({ Name = "Set Auto-Load", Tooltip = "Loads the selected config automatically every time the script starts in this game", Icon = "rocket", NoFastMenu = true, Callback = function()
        if not need() then return end
        Library:SetAutoLoad(selected)
        refreshAuto()
        self:Notify({ Title = "Configs", Text = "Auto-load: " .. selected, Type = "success" })
    end })
    more:AddButton({ Name = "Clear Auto-Load", Tooltip = "Stops loading a config on start", Icon = "circle-off", NoFastMenu = true, Callback = function()
        Library:ClearAutoLoad()
        refreshAuto()
        self:Notify({ Title = "Configs", Text = "Auto-load cleared", Type = "info" })
    end })
    more:AddButton({ Name = "Refresh List", Tooltip = "Re-reads the config folder", Icon = "refresh-cw", NoFastMenu = true, Callback = function() refreshList(selected) end })

    local importBox = share:AddTextbox({ Name = "Import String", Tooltip = "Paste a config code someone shared with you", Placeholder = "MLUMINA1:...", NoConfig = true })
    share:AddButton({ Name = "Export to Clipboard", Icon = "copy", NoFastMenu = true, Tooltip = "Copies the current settings as a shareable string", Callback = function()
        local s = Library:ExportConfig()
        local sc = setclipboard or toclipboard
        if sc then
            pcall(sc, s)
            self:Notify({ Title = "Configs", Text = "Config string copied to clipboard", Type = "success" })
        else
            importBox.Set(s, true)
            self:Notify({ Title = "Configs", Text = "No clipboard support - string placed in the box", Type = "warning" })
        end
    end })
    share:AddButton({ Name = "Import from Clipboard", Icon = "clipboard-paste", NoFastMenu = true, Tooltip = "Reads the clipboard (or the Import String box)", Callback = function()
        local str
        local gc = getclipboard or readclipboard
        if gc then local ok, r = pcall(gc) if ok and type(r) == "string" then str = r end end
        if not str or not str:find("MLUMINA1:", 1, true) then str = importBox.Get() end
        local ok, err = Library:ImportConfig(str)
        self:Notify({ Title = "Configs", Text = ok and "Config imported" or tostring(err), Type = ok and "success" or "error" })
    end })

    sec:AddStat({Name="Automatic Config",Get=function()
        return Library.AutoSaveError and ("Save failed: "..Library.AutoSaveError) or Library.AutoSaved and "Saving changes automatically" or "Automatic save ready"
    end})
    refreshAuto()
    task.delay(0.6, function()
        if Library.Window == self and not self._autoloaded then
            self._autoloaded = true
            local called,loaded=pcall(Library.LoadAutomatic,Library)
            local failure=not called and tostring(loaded)or Library.AutoSaveError
            if called and not loaded and not failure then
                local checked,a=pcall(Library.GetAutoLoad,Library)
                if not checked then failure=tostring(a)
                elseif a then
                    local ok,applied,err=pcall(Library.LoadConfig,Library,a)
                    if not ok then failure=tostring(applied)
                    elseif not applied then failure=tostring(err or "Saved config could not be loaded")end
                end
            end
            if failure then
                local code="ASH-CONFIG-001"
                genv.__ALLEN_LAST_ERROR={Code=code,Feature="Config Auto Load",Message=tostring(failure),Time=os.time()}
                warn("[Allen Scripts Hub]["..code.."] "..tostring(failure))
                self:Notify({Title="Config Auto Load · "..code,Text=tostring(failure):sub(1,220),Type="error",Sound=false})
                -- Retain the failed saved config rather than replacing it with defaults.
            else
                Library:StartAutomatic(self)
            end
        end
    end)
    return tab
end

function Window:AddSettingsTab()
    if self.SettingsTab then return self.SettingsTab, self.ConfigsTab end
    local win = self
    self:AddTabLabel("System")
    local tab = self:CreateTab({ Name = "Settings", Icon = "settings" })
    self.SettingsTab = tab
    local L, R = tab:Column("left"), tab:Column("right")
    local ui = self._ui

    -- menu preferences are shared by every script that uses MoroElite on this executor: saved on each change
    -- to <Folder>/Settings.json and kept out of per-game configs. Fast Menu, Keybind List and Teleport stay per script.
    local stored = Library:LoadThemePrefs()
    local prefEls, prefsReady, saveQueued = {}, false, false
    -- saved dropdown choices whose option isn't listed yet (music tracks and repo art arrive later): applied
    -- once the list refreshes, and never overwritten by the default in the meantime
    local pending = {}
    self.Prefs = prefEls -- name -> element, e.g. win.Prefs["Background Effect"].Set("Snow")
    local function savePrefs()
        if not prefsReady or saveQueued then return end
        saveQueued = true
        task.delay(0.4, function()
            saveQueued = false
            for name, el in pairs(prefEls) do
                local ok, v = pcall(el.Get)
                if ok and v ~= nil and pending[name] == nil then stored[name] = encode(v) end
            end
            Library:SavePrefs(stored)
        end)
    end
    local function pref(sec, method, cfg)
        cfg.NoConfig = true
        local name = cfg.Name
        local cb, ccb = cfg.Callback, cfg.ChangedCallback
        cfg.Callback = function(...) pending[name] = nil call(cb, ...) savePrefs() end
        if method == "AddKeybind" then cfg.ChangedCallback = function(...) call(ccb, ...) savePrefs() end end
        local el = sec[method](sec, cfg)
        prefEls[name] = el
        if stored[name] ~= nil then
            local want = decode(stored[name])
            pcall(el.Set, want)
            if method == "AddDropdown" and want ~= nil and el.Get() ~= want then
                pending[name] = want
                local refresh = el.Refresh
                el.Refresh = function(...)
                    refresh(...)
                    if pending[name] ~= nil then pcall(el.Set, pending[name]) end
                end
            end
        end
        return el
    end
    -- a floating panel's spot on screen is shared like the prefs (what it shows stays in the script's config)
    local function prefPosition(name, panel)
        local el = { Get = function() return panel:GetPosition() end, Set = function(p) if typeof(p) == "UDim2" then panel.Frame.Position = p end end }
        prefEls[name] = el
        if stored[name] ~= nil then pcall(el.Set, decode(stored[name])) end
        panel.Frame:GetPropertyChangedSignal("Position"):Connect(savePrefs)
    end
    prefPosition("Fast Menu Position", self.FastMenu)
    prefPosition("Keybind List Position", self.KeybindList)

    -- Interface
    local iface = L:CreateSection({ Name = "Interface", Icon = "monitor" })
    pref(iface, "AddDropdown", { Name = "UI Scale", Tooltip = "Size of the whole menu", Options = { "50%", "75%", "100%", "125%", "150%" }, Default = (DEF_SCALE * 100) .. "%", Callback = function(v)
        win:_SetUIScale((tonumber((tostring(v):gsub("%%", ""))) or 100) / 100)
    end })
    ui.MenuBind = pref(iface, "AddKeybind", { Name = "Menu Toggle", Tooltip = "Key that opens and closes the menu", Default = self.ToggleKey, NoBind = true, ChangedCallback = function(k)
        if k then win.ToggleKey = k end
    end })
    pref(iface, "AddDropdown", { Name = "Open Control", Options = { "Bar", "Button", "Off" }, Default = win.OpenControl, Tooltip = "How to open the menu without a keyboard", Callback = function(v)
        if v == win.OpenControl then return end
        win:SetOpenControl(v)
        win:ShowOpenGuide(2)
    end })
    iface:AddButton({ Name = "Reset Window Size", Tooltip = "Puts the window back to its default size", Icon = "maximize-2", NoFastMenu = true, Callback = function() win:SetSize(DEF_W, DEF_H, true) end })

    -- Fast Menu
    local fm = self.FastMenu
    local fsec = L:CreateSection({ Name = "Fast Menu", Icon = "zap", Collapsible = true })
    fsec:AddToggle({ Name = "Enable Fast Menu", Tooltip = "A small floating panel with the functions you pick below, usable while the menu is closed", NoFastMenu = true, Callback = function(v) fm:SetVisible(v) end })
    local selFunc = fsec:AddMultiDropdown({ Name = "Select Functions", Tooltip = "Toggles to show in the Fast Menu", Options = Library._FastToggleOrder, NoConfig = true, Placeholder = "None", Callback = function(v) fm.SelToggles = v fm:Refresh() end })
    local selBtn = fsec:AddMultiDropdown({ Name = "Select Buttons", Tooltip = "Buttons to show in the Fast Menu", Options = Library._FastButtonOrder, NoConfig = true, Placeholder = "None", Callback = function(v) fm.SelButtons = v fm:Refresh() end })
    local function syncSel()
        selFunc.Refresh(Library._FastToggleOrder, true)
        selFunc.Set(fm.SelToggles, true)
        selBtn.Refresh(Library._FastButtonOrder, true)
        selBtn.Set(fm.SelButtons, true)
    end
    fm.OnSel = syncSel
    table.insert(Library._FastChanged, syncSel)
    syncSel()
    fsec:AddSlider({ Name = "Menu Scale", Tooltip = "Size of the Fast Menu", Min = 50, Max = 150, Default = 100, Suffix = "%", Callback = function(v) fm:SetScale(v / 100) end })
    fsec:AddToggle({ Name = "Lock Position", Tooltip = "Stops the Fast Menu from being dragged", NoFastMenu = true, Flag = "Fast Menu Lock", Callback = function(v) fm:SetLocked(v) end })
    fsec:AddButton({ Name = "Reset Position", Tooltip = "Moves the Fast Menu back to its default spot", NoFastMenu = true, Flag = "Fast Menu Reset", Callback = function() fm:SetPosition(UDim2.new(0, 20, 0.3, 0)) end })

    -- Teleport
    local tsec = R:CreateSection({ Name = "Teleport", Icon = "plane" })
    ui.ExecuteOnTeleport = tsec:AddToggle({ Name = "Execute on Teleport", Default = self.ExecuteOnTeleport, NoFastMenu = true, Tooltip = "Re-runs the script after a server change", Callback = function(v) win:SetExecuteOnTeleport(v) end })
    ui.TeleportDelay = tsec:AddSlider({ Name = "Execution Delay", Tooltip = "Seconds to wait after a teleport before the script runs again", Min = 0, Max = 30, Default = self.TeleportDelay, Suffix = "s", Decimals = 1, Callback = function(v) win:SetTeleportDelay(v) end })
    ui.TeleportFile = tsec:AddTextbox({ Name = "Teleport File", Tooltip = "File in the workspace folder that runs after a teleport", Default = self.TeleportFile, Callback = function(v) if v ~= "" then win:SetTeleportFile(v) end end })

    -- Actions
    local asec = R:CreateSection({ Name = "Actions", Icon = "activity" })
    pref(asec, "AddToggle", { Name = "Anti-AFK", Icon = "coffee", Default = true, NoFastMenu = true, Tooltip = "Prevents the 20-minute idle kick", Callback = function(v) Library:SetAntiAFK(v) end })
    pref(asec, "AddToggle", { Name = "Anti-Lag", Icon = "gauge", NoFastMenu = true, Tooltip = "Low graphics, no shadows/particles/decals, also for newly spawned objects. Turning off keeps what was already simplified until rejoin", Callback = function(v) Library:SetAntiLag(v) end })
    asec:AddButton({ Name = "Server Hop", Tooltip = "Joins a different server of this game", Icon = "shuffle", Primary = true, NoFastMenu = true, Callback = function()
        win:Notify({ Title = "Server Hop", Text = "Searching for a server...", Type = "info" })
        task.spawn(function() Library:ServerHop() end)
    end })
    asec:AddButton({ Name = "Rejoin Server", Tooltip = "Leaves and joins this same server again", Icon = "rotate-ccw", NoFastMenu = true, Callback = function()
        win:Notify({ Title = "Rejoin", Text = "Rejoining...", Type = "info" })
        task.spawn(function() Library:Rejoin() end)
    end })
    asec:AddButton({ Name = "Unload Menu", Tooltip = "Closes the menu and turns the script's UI off until you run it again", Icon = "power", NoFastMenu = true, Callback = function() Library:Unload() end })

    -- Notifications
    local nsec = R:CreateSection({ Name = "Notifications", Icon = "bell" })
    ui.NotifySound = pref(nsec, "AddToggle", { Name = "Notification Sound", Tooltip = "Play a sound with every notification", Default = self.NotifySound, NoFastMenu = true, Callback = function(v) win:SetNotifySound(v) end })
    ui.LoaderSound = pref(nsec, "AddToggle", { Name = "Startup Sound (Loader)", Tooltip = "Play a sound when the menu loads", Default = self.LoaderSound, NoFastMenu = true, Callback = function(v) win:SetLoaderSound(v) end })
    ui.NotifySoundName = pref(nsec, "AddDropdown", { Name = "Sound Type", Tooltip = "Which sound notifications use (plays a preview)", Options = Library.SoundNames, Default = self.NotifySoundName, Callback = function(v)
        if v then
            win:SetNotifySoundName(v)
            Library:PlaySound(v, win.NotifySoundVolume)
        end
    end })
    ui.NotifySoundVolume = pref(nsec, "AddSlider", { Name = "Sound Volume", Tooltip = "Volume of menu sounds", Min = 0, Max = 100, Default = self.NotifySoundVolume * 100, Suffix = "%", Callback = function(v) win:SetNotifySoundVolume(v) end })
    nsec:AddButton({ Name = "Test Notification", Tooltip = "Shows a sample notification", Icon = "bell-ring", NoFastMenu = true, Callback = function()
        win:Notify({ Title = "Test", Text = "Sound: " .. win.NotifySoundName, Type = "success" })
    end })
    nsec:AddButton({ Name = "Test Warning & Error", Tooltip = "Shows a sample warning and error", Icon = "triangle-alert", NoFastMenu = true, Callback = function()
        win:Notify({ Title = "Warning", Text = "This is a test warning", Type = "warning" })
        task.delay(0.7, function() win:Notify({ Title = "Error", Text = "This is a test error", Type = "error" }) end)
    end })

    -- Keybind List
    local kl = self.KeybindList
    local ksec = L:CreateSection({ Name = "Keybind List", Icon = "keyboard", Collapsible = true })
    ksec:AddToggle({ Name = "Enable Keybind List", Tooltip = "An on-screen list of your bound keys and whether they are on", NoFastMenu = true, Callback = function(v) kl:SetVisible(v) end })
    ksec:AddSlider({ Name = "HUD Scale", Tooltip = "Size of the Keybind List", Min = 50, Max = 150, Default = 100, Suffix = "%", Callback = function(v) kl:SetScale(v / 100) end })
    ksec:AddToggle({ Name = "Lock Position", Tooltip = "Stops the Keybind List from being dragged", NoFastMenu = true, Flag = "Keybind List Lock", Callback = function(v) kl:SetLocked(v) end })
    ksec:AddButton({ Name = "Reset Position", Tooltip = "Moves the Keybind List back to its default spot", NoFastMenu = true, Flag = "Keybind List Reset", Callback = function() kl:SetPosition(UDim2.new(1, -230, 0.3, 0)) end })

    -- Customization: everything about how the menu looks
    local ctab = self:CreateTab({ Name = "Customization", Icon = "brush" })
    self.CustomizationTab = ctab
    local looks = ctab:SubTab({ Name = "Interface", Icon = "palette" })
    local chars = ctab:SubTab({ Name = "Characters", Icon = "image" })
    local CL, CR = looks:Column("left"), looks:Column("right")
    local AL, AR = chars:Column("left"), chars:Column("right")

    local castSection = AL:CreateSection({ Name = "Helluva Boss", Icon = "flame" })
    pref(castSection, "AddDropdown", { Name = "Cast Character", Options = self._helluva.Characters, Default = "Blitzø", Tooltip = "Choose the cast portrait in the sidebar", Callback = function(v) win:SetHelluvaCharacter(v) end })
    pref(castSection, "AddToggle", { Name = "Helluva Decorations", NoFastMenu = true, Default = true, Tooltip = "Show character portraits and artwork while the Helluva Boss theme is selected", Callback = function(v) win:SetHelluvaDecorations(v) end })

    local theme = CL:CreateSection({ Name = "Theme", Icon = "palette" })
    local themeNames = {}
    for _, t in ipairs(Library.Themes) do table.insert(themeNames, t.Name) end
    pref(theme, "AddDropdown", { Name = "Theme", Options = themeNames, Default = "Classic", Tooltip = "Classic is the original interface; Helluva Boss adds its colors and artwork", Callback = function(v) win:SetTheme(v) end })
    local accNames = {}
    for _, a in ipairs(Library.Accents) do table.insert(accNames, a[1]) end
    local rainbow = false
    local customPicker
    pref(theme, "AddDropdown", { Name = "Accent Color", Tooltip = "Main highlight color of the menu", Options = accNames, Default = "White", Callback = function(v)
        for _, a in ipairs(Library.Accents) do
            if a[1] == v then
                Library:SetAccent(a[2])
                if customPicker then customPicker.Set(a[2], true) end
            end
        end
    end })
    customPicker = pref(theme, "AddColorPicker", { Name = "Custom Accent", Tooltip = "Pick any accent color", Default = Theme.Accent, Callback = function(c) if not rainbow then Library:SetAccent(c) end end })
    pref(theme, "AddToggle", { Name = "Rainbow Accent", NoFastMenu = true, Tooltip = "Cycles the accent color through the rainbow", Callback = function(v) rainbow = v end })
    do
        local t = 0
        local acc = 0
        connect(RunService.Heartbeat, function(dt)
            if rainbow then
                t += dt
                acc += dt
                if acc >= 1 / 30 then
                    acc = 0
                    Library:SetAccent(Color3.fromHSV((t * 0.1) % 1, 0.6, 1))
                end
            end
        end)
    end
    local gradOn, gradPicker = false, nil
    pref(theme, "AddToggle", { Name = "Gradient Accent", NoFastMenu = true, Tooltip = "Gradients (logo, main buttons, bars) go from the accent to your second color", Callback = function(v)
        gradOn = v
        Library:SetAccent2(v and gradPicker and gradPicker.Get() or nil)
    end })
    gradPicker = pref(theme, "AddColorPicker", { Name = "Gradient Color", Tooltip = "Second color used when Gradient Accent is on", Default = rgb(80, 200, 255), Callback = function(c) if gradOn then Library:SetAccent2(c) end end })
    pref(theme, "AddDropdown", { Name = "Font", Options = Library:FontNames(), Default = Library:GetFont(), Tooltip = "Menu font (all built-in Roblox fonts)", OptionFont = fontFamily, Callback = function(v) Library:SetFont(v) end })

    local wsec = CL:CreateSection({ Name = "Window", Icon = "app-window" })
    pref(wsec, "AddSlider", { Name = "Window Opacity", Min = 20, Max = 100, Default = 100, Suffix = "%", Tooltip = "Lower lets the game show through the menu (looks like glass with Background Blur)", Callback = function(v) win:SetOpacity(v / 100) end })
    pref(wsec, "AddSlider", { Name = "Corner Roundness", Min = 0, Max = 250, Default = 100, Suffix = "%", Tooltip = "0% square, 100% as designed", Callback = function(v) win:SetRoundness(v / 100) end })
    pref(wsec, "AddSlider", { Name = "Text Size", Tooltip = "Size of all text in the menu", Min = 80, Max = 125, Default = 100, Suffix = "%", Callback = function(v) win:SetTextScale(v / 100) end })
    pref(wsec, "AddDropdown", { Name = "Sidebar Side", Tooltip = "Put the tab list on the left or right", Options = { "Left", "Right" }, Default = "Left", Callback = function(v) win:SetSidebarSide(v) end })
    pref(wsec, "AddSlider", { Name = "Sidebar Width", Tooltip = "Width of the tab list", Min = 150, Max = 320, Default = SIDE_W, Suffix = " px", Callback = function(v) win:SetSidebarWidth(v) end })
    pref(wsec, "AddToggle", { Name = "Animated Border", NoFastMenu = true, Tooltip = "A glowing accent line running around the window", Callback = function(v) win:SetBorderGlow(v) end })
    pref(wsec, "AddToggle", { Name = "Background Blur", Tooltip = "Blurs the game behind the menu while it is open", NoFastMenu = true, Default = self.BlurEnabled, Callback = function(v) win:SetBlur(v) end })
    pref(wsec, "AddToggle", { Name = "Show Watermark", Tooltip = "Small panel at the top left with FPS, ping and time", NoFastMenu = true, Callback = function(v) win.Watermark.Visible = v end })
    if not IS_MOBILE then
        pref(wsec, "AddToggle", { Name = "Custom Cursor", NoFastMenu = true, Tooltip = "An accent cursor with a trail while the menu is open", Callback = function(v) win:SetCustomCursor(v) end })
    end
    pref(wsec, "AddSlider", { Name = "Bar Width", Min = 40, Max = 600, Default = BAR_W, Suffix = " px", Tooltip = "Length of the open bar at the bottom of the screen", Callback = function(v) win:SetBarWidth(v) end })

    local anim = CL:CreateSection({ Name = "Animation", Icon = "wand-sparkles" })
    pref(anim, "AddSlider", { Name = "Animation Speed", Tooltip = "Speed of every menu animation", Min = 30, Max = 300, Default = 100, Suffix = "%", Callback = function(v) Library:SetAnimationSpeed(v / 100) end })
    pref(anim, "AddDropdown", { Name = "Open Style", Options = { "Pop", "Zoom", "Slide", "Fade", "TV" }, Default = "Pop", Tooltip = "How the menu appears", Callback = function(v) win.OpenStyle = v end })
    pref(anim, "AddDropdown", { Name = "Tab Animation", Tooltip = "How pages change when you switch tabs", Options = { "Slide Up", "Slide Side", "Fade", "None" }, Default = "Slide Up", Callback = function(v) win.TabAnim = v end })

    local fx = CR:CreateSection({ Name = "Effects", Icon = "sparkles" })
    pref(fx, "AddDropdown", { Name = "Background Effect", Tooltip = "Particles on screen behind the menu", Options = Library.EffectNames, Default = win.Effects.Name, Callback = function(v) win:SetEffect(v) end })
    pref(fx, "AddSlider", { Name = "Effect Density", Tooltip = "How many particles", Min = 20, Max = 300, Default = 100, Suffix = "%", Callback = function(v) win:SetEffectDensity(v / 100) end })
    pref(fx, "AddSlider", { Name = "Effect Speed", Tooltip = "How fast particles move", Min = 10, Max = 300, Default = 100, Suffix = "%", Callback = function(v) win:SetEffectSpeed(v / 100) end })
    local fxColorOn, fxPicker = false, nil
    pref(fx, "AddToggle", { Name = "Custom Effect Color", Tooltip = "Paint all particles in the color below", NoFastMenu = true, Callback = function(v)
        fxColorOn = v
        win:SetEffectColor(v and fxPicker and fxPicker.Get() or nil)
    end })
    fxPicker = pref(fx, "AddColorPicker", { Name = "Effect Color", Tooltip = "Particle color when Custom Effect Color is on", Default = rgb(255, 255, 255), Callback = function(c) if fxColorOn then win:SetEffectColor(c) end end })
    pref(fx, "AddToggle", { Name = "Effects When Closed", NoFastMenu = true, Tooltip = "Keep the particles on screen while the menu is closed", Callback = function(v) win:SetEffectsAlways(v) end })

    local mus = CR:CreateSection({ Name = "Music", Icon = "music" })
    pref(mus, "AddDropdown", { Name = "Menu Music", Options = win.Music.Names(), Default = "Off", Tooltip = "Plays while the menu is open (tracks from the repo's Music folder)", Callback = function(v) win.Music.Set(v) end })
    pref(mus, "AddSlider", { Name = "Music Volume", Tooltip = "Volume of the menu music", Min = 0, Max = 100, Default = 30, Suffix = "%", Callback = function(v) win.Music.SetVolume(v / 100) end })

    if #win.Art.List > 0 then
        local art = AL:CreateSection({ Name = "Corner Art", Icon = "image" })
        pref(art, "AddDropdown", { Name = "Character Art", Tooltip = "Character standing in the screen corner. Random picks a new one every time the menu opens", Options = win.Art.Names(), Default = win.Art.Name, Callback = function(v) win:SetArt(v) end })
        pref(art, "AddDropdown", { Name = "Art Side", Tooltip = "Bottom-right or bottom-left corner", Options = { "Right", "Left" }, Default = win.Art.Side, Callback = function(v) win:SetArtSide(v) end })
        pref(art, "AddSlider", { Name = "Art Size", Min = 20, Max = 100, Default = win.Art.Size * 100, Suffix = "%", Tooltip = "Height as a share of the screen", Callback = function(v) win:SetArtSize(v / 100) end })
        pref(art, "AddSlider", { Name = "Art Offset", Min = 0, Max = 400, Default = win.Art.Offset, Suffix = " px", Tooltip = "Distance from the side of the screen", Callback = function(v) win:SetArtOffset(v) end })
        pref(art, "AddSlider", { Name = "Art Opacity", Tooltip = "How see-through the corner art is", Min = 10, Max = 100, Default = win.Art.Opacity * 100, Suffix = "%", Callback = function(v) win:SetArtOpacity(v / 100) end })
        pref(art, "AddToggle", { Name = "Art When Closed", NoFastMenu = true, Tooltip = "Keep the art on screen while the menu is closed", Callback = function(v) win:SetArtAlways(v) end })
    end
    if #win.MenuArt.List > 0 then
        local ma = win.MenuArt
        local msec = AR:CreateSection({ Name = "Menu Art", Icon = "layout-panel-top" })
        pref(msec, "AddDropdown", { Name = "Menu Art", Options = ma.Names(), Default = ma.Name, Tooltip = "A character leaning on the top of the menu", Callback = function(v) win:SetMenuArt(v) end })
        pref(msec, "AddSlider", { Name = "Menu Art Position", Min = 0, Max = 100, Default = ma.Offset * 100, Suffix = "%", Tooltip = "Where along the top edge: 0% left, 100% right", Callback = function(v) win:SetMenuArtPosition(v / 100) end })
        pref(msec, "AddSlider", { Name = "Menu Art Size", Min = 15, Max = 150, Default = ma.Size * 100, Suffix = "%", Tooltip = "Width as a share of the window width", Callback = function(v) win:SetMenuArtSize(v / 100) end })
        pref(msec, "AddSlider", { Name = "Menu Art Overlap", Min = 0, Max = 80, Default = ma.Sink * 100, Suffix = "%", Tooltip = "How much of the picture sinks into the window (arms, elbows)", Callback = function(v) win:SetMenuArtOverlap(v / 100) end })
        pref(msec, "AddSlider", { Name = "Menu Art Opacity", Tooltip = "How see-through the art on the menu is", Min = 10, Max = 100, Default = ma.Opacity * 100, Suffix = "%", Callback = function(v) win:SetMenuArtOpacity(v / 100) end })
    end

    local psec = AR:CreateSection({ Name = "Window Picture", Icon = "image-plus" })
    local bgNames = { "Off" }
    for _, e in ipairs(Library.Art) do table.insert(bgNames, e.Name) end
    local bgDrop, bgCustom
    local function applyBg()
        local custom = bgCustom and bgCustom.Get() or ""
        win:SetWindowBackground(custom ~= "" and custom or (bgDrop and bgDrop.Get()) or "Off")
    end
    bgDrop = pref(psec, "AddDropdown", { Name = "Picture", Options = bgNames, Default = "Off", Tooltip = "A see-through picture over the menu (clicks go through it)", Callback = function() applyBg() end })
    bgCustom = pref(psec, "AddTextbox", { Name = "Link", Placeholder = "rbxassetid / image url", Tooltip = "Your own picture; empty uses the one above", Callback = function() applyBg() end })
    pref(psec, "AddSlider", { Name = "Picture Visibility", Tooltip = "How visible the menu picture is", Min = 5, Max = 100, Default = 25, Suffix = "%", Callback = function(v) win:SetWindowBackgroundVisibility(v / 100) end })

    prefsReady = true

    local cfgTab = self:AddConfigsTab()
    return tab, cfgTab
end

----------------------------------------------------------------------
-- Unload
----------------------------------------------------------------------
function Library:Unload()
    if self.AutomaticEnabled then self:SaveAutomatic() end
    self._AutomaticGeneration=(self._AutomaticGeneration or 0)+1
    self.AutomaticEnabled=false
    for _, fn in ipairs(self._OnUnload) do pcall(fn) end
    for _, c in ipairs(self._Conns) do pcall(function() c:Disconnect() end) end
    pcall(function() RunService:UnbindFromRenderStep("AllenScriptsMoroElite_Cursor") end)
    local w = self.Window
    if w then
        if w.Blur then pcall(function() w.Blur:Destroy() end) end
        if w.Gui then pcall(function() w.Gui:Destroy() end) end
    end
    initState()
    if genv.AllenScriptsMoroElite == self then genv.AllenScriptsMoroElite = nil end
end

genv.AllenScriptsMoroElite = Library
return Library
]======],
Tug=[====[
-- Ink Game Tug of War auto-pull, Potassium, v2.0
-- Starts OFF. Controlled only by the Allen Scripts Hub hub switch.
-- Uses the live game's QTE click callback; no direct remote spam.
-- Re-run safely: the preceding instance disconnects itself.
-- Diagnostic snapshot: getgenv().__INK_TUG_AUTO_PULL:GetSnapshot()

if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 7008097940 then
    warn("[Ink Tug] This script is for Ink Game.")
    return
end
if type(getconnections) ~= "function" or not debug
    or type(debug.getupvalues) ~= "function" then
    warn("[Ink Tug] Potassium connection/upvalue inspection is required.")
    return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Environment = getgenv()
local previous = Environment.__INK_TUG_AUTO_PULL
if previous and type(previous.Destroy) == "function" then
    pcall(previous.Destroy, previous)
end

local MAX_WINDOW = 26
local MIN_PRESS_INTERVAL = 0.12
local BIND_RETRY_INTERVAL = 0.25

local State = {
    Version = "2.0",
    Enabled = false,
    Destroyed = false,
    Engine = nil,
    Context = nil,
    NextBindAt = 0,
    LastPressAt = -math.huge,
    Presses = 0,
    LocalAdvances = 0,
    UnconfirmedPulls = 0,
    LocalMisses = 0,
    LockoutSkips = 0,
    Errors = 0,
    LastError = nil,
    LastWindow = nil,
    LastAngleError = nil,
    LastReason = "Off",
    BindingCount = 0,
}

local function angleError(a, b)
    return math.abs((a - b + 180) % 360 - 180)
end

local function visible(instance)
    if not instance or not instance:IsDescendantOf(PlayerGui) then return false end
    local current = instance
    while current and current ~= PlayerGui do
        if current:IsA("GuiObject") and not current.Visible then return false end
        if current:IsA("ScreenGui") and not current.Enabled then return false end
        current = current.Parent
    end
    return current == PlayerGui
end

-- Identify the live onPress closure by its UI instance references, not by
-- guessed function names or by changing any of its captured values.
local function findPressFunction(callback, context, depth, visited)
    if depth > 2 or visited[callback] then return nil end
    visited[callback] = true
    local ok, values = pcall(debug.getupvalues, callback)
    if not ok or type(values) ~= "table" then return nil end
    if values[3] == context.Halftone and values[4] == context.Medium
        and values[5] == context.Arrow and values[16] == context.Button
        and type(values[2]) == "boolean" and type(values[6]) == "number"
        and type(values[18]) == "boolean" then
        return callback
    end
    local checked = 0
    for _, value in pairs(values) do
        if type(value) == "function" then
            checked += 1
            if checked > 12 then break end
            local found = findPressFunction(value, context, depth + 1, visited)
            if found then return found end
        end
    end
end

function State:Bind(root)
    if not root or not root:IsDescendantOf(PlayerGui) then return false end
    local circle = root:FindFirstChild("CircleBase")
    if not circle then return false end
    local context = {
        Root = root,
        Circle = circle,
        Arrow = circle:FindFirstChild("Arrow"),
        Medium = circle:FindFirstChild("Medium"),
        Button = circle:FindFirstChild("TextButton"),
        Halftone = circle:FindFirstChild("HalftoneWhenPressed"),
        Armed = false,
        LastGoal = nil,
        LastReason = "Bound",
    }
    if not (context.Arrow and context.Medium and context.Halftone
        and context.Button and context.Button:IsA("TextButton")) then return false end
    local ok, connections = pcall(getconnections, context.Button.MouseButton1Click)
    if not ok then return false end
    for _, connection in ipairs(connections) do
        local callback = connection.Function
        if type(callback) == "function" and connection.Enabled ~= false then
            local press = findPressFunction(callback, context, 0, {})
            if press then
                context.Press = callback
                context.Read = function()
                    local values = debug.getupvalues(press)
                    if values[4] ~= context.Medium or values[5] ~= context.Arrow
                        or values[16] ~= context.Button
                        or type(values[6]) ~= "number"
                        or type(values[11]) ~= "number"
                        or type(values[18]) ~= "boolean" then
                        error("The native Tug of War handler changed; stopped safely.")
                    end
                    return values[6], values[1] ~= nil and values[1] ~= false,
                        values[18], values[11]
                end
                self.Context = context
                self.BindingCount += 1
                self.LastReason = "Native QTE bound"
                return true
            end
        end
    end
    self.LastReason = "Waiting for native QTE click handler"
    return false
end

-- Runs only after the round, phase, character and GUI checks in Step.
-- Context.Read returns the actual native window and its input lock state.
function State:TryPull(context, now)
    local goal = context.Medium.Rotation
    local errorDegrees = angleError(goal, context.Arrow.Rotation)
    local window, blocked, ended, progressBefore = context.Read()
    self.LastAngleError = errorDegrees
    if ended then
        self.LastReason = "QTE ended"
        return
    end
    if blocked then
        context.Armed = false
        self.LockoutSkips += 1
        self.LastReason = "Native miss lockout"
        return
    end
    if not (window > 0 and window <= MAX_WINDOW) then
        error("Unexpected native hit window: " .. tostring(window))
    end
    self.LastWindow = window
    -- Wait for a new goal or a full exit before accepting another pass.
    -- This also handles Rhythmical, which can keep the same goal angle.
    if context.LastGoal ~= nil and angleError(goal, context.LastGoal) > 0.01
        or errorDegrees > window + 2 then
        context.Armed = true
    end
    context.LastGoal = goal
    if not context.Armed or now - self.LastPressAt < MIN_PRESS_INTERVAL then
        self.LastReason = "Waiting for next alignment"
        return
    end
    if errorDegrees > window * 0.55 then
        self.LastReason = "Waiting for center of hit window"
        return
    end

    context.Armed = false
    self.LastPressAt = now
    self.Presses += 1
    context.Press()
    local _, missed, _, progressAfter = context.Read()
    if missed then
        self.LocalMisses += 1
        self:SetEnabled(false)
        self.LastReason = "Stopped after native miss"
    elseif progressAfter > progressBefore or angleError(goal, context.Medium.Rotation) > 0.01 then
        self.LocalAdvances += 1
        self.LastReason = "Native QTE advanced locally"
    else
        self.UnconfirmedPulls += 1
        self.LastReason = "Pull result unconfirmed"
    end
end

function State:ActiveRound()
    local values = workspace:FindFirstChild("Values")
    local currentGame = values and values:FindFirstChild("CurrentGame")
    if not currentGame or currentGame.Value ~= "TugOfWar" then
        return false, "Waiting for Tug of War"
    end
    if LocalPlayer:GetAttribute("TugOfWarPhase") ~= "QTE" then
        return false, "Waiting for QTE phase"
    end
    if LocalPlayer:FindFirstChild("QTEOver") then return false, "QTE finished" end
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 or character:FindFirstChild("Dead") then
        return false, "Character unavailable"
    end
    return true
end

function State:Step(now)
    if not self.Enabled or self.Destroyed then return end
    local active, reason = self:ActiveRound()
    if not active then
        self.Context = nil
        self.LastReason = reason
        return
    end
    local context = self.Context
    if context and not context.Root:IsDescendantOf(PlayerGui) then
        self.Context = nil
        context = nil
    end
    if not context then
        if now >= self.NextBindAt then
            self.NextBindAt = now + BIND_RETRY_INTERVAL
            local screen = PlayerGui:FindFirstChild("TugOfWarUIV2")
            self:Bind(screen and screen:FindFirstChild("TugofWarRemake"))
        end
        if not self.Context then self.LastReason = "Waiting for verified QTE handler" end
        return
    end
    if not visible(context.Circle) then self.LastReason = "QTE hidden"; return end
    self:TryPull(context, now)
end

function State:SetEnabled(enabled)
    if self.Destroyed then return end
    self.Enabled = enabled == true
    if self.Engine then self.Engine:Disconnect(); self.Engine = nil end
    self.LastPressAt = -math.huge
    self.Context = nil
    self.NextBindAt = 0
    if self.Enabled then
        self.Engine = RunService.RenderStepped:Connect(function()
            local ok, message = pcall(self.Step, self, os.clock())
            if not ok then
                self.Errors += 1
                self.LastError = tostring(message)
                self:SetEnabled(false)
                self.LastReason = "Stopped: " .. self.LastError
                warn("[Ink Tug] " .. self.LastError)
            end
        end)
    else
        self.LastReason = "Off"
    end
end

function State:GetSnapshot()
    return {
        Version = self.Version, Enabled = self.Enabled,
        BindingCount = self.BindingCount, Bound = self.Context ~= nil,
        Phase = LocalPlayer:GetAttribute("TugOfWarPhase"),
        Presses = self.Presses, LocalAdvances = self.LocalAdvances,
        UnconfirmedPulls = self.UnconfirmedPulls, LocalMisses = self.LocalMisses,
        LockoutSkips = self.LockoutSkips, Status = self.LastReason,
        LastWindow = self.LastWindow, LastAngleError = self.LastAngleError,
        LastReason = self.LastReason, Errors = self.Errors, LastError = self.LastError,
        Note = "QTE advances are measured on the client.",
    }
end

function State:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false)
    self.Destroyed = true
    self.Context = nil
    if Environment.__INK_TUG_AUTO_PULL == self then
        Environment.__INK_TUG_AUTO_PULL = nil
    end
end

Environment.__INK_TUG_AUTO_PULL = State
State:SetEnabled(false)

State.HubOnly=true
return State
]====],
SilentAim=[====[
assert(game.GameId == 245662005, "Silent Aim currently supports Jailbreak")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local storage = game:GetService("ReplicatedStorage")
local emitter = require(storage.Game.ItemSystem.BulletEmitter)
local state = {HubOnly = true, Enabled = false, Destroyed = false}
local original, wrapper
local env = getgenv()
local input = game:GetService("UserInputService")
local run = game:GetService("RunService")
local overlay, ring, draw

local function radius()
    return math.clamp(tonumber(env.__ALLEN_SILENT_AIM_RADIUS) or 150, 50, 350)
end

local function drawFov()
    local size = radius() * 2
    local center = input:GetMouseLocation()
    ring.Size = UDim2.fromOffset(size, size)
    ring.Position = UDim2.fromOffset(center.X, center.Y)
end

local function showFov()
    overlay = Instance.new("ScreenGui")
    overlay.Name = "AllenSilentAimFov"
    overlay.ResetOnSpawn = false
    overlay.IgnoreGuiInset = true
    overlay.DisplayOrder = 1000000
    ring = Instance.new("Frame")
    ring.AnchorPoint = Vector2.new(0.5, 0.5)
    ring.BackgroundTransparency = 1
    ring.Parent = overlay
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = ring
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(235, 235, 235)
    stroke.Transparency = 0.25
    stroke.Parent = ring
    drawFov()
    overlay.Parent = player:FindFirstChildOfClass("PlayerGui")
    draw = run.RenderStepped:Connect(drawFov)
end

local function targetDirection(origin, direction)
    local team = player.Team and player.Team.Name
    local enemyTeam = team == "Police" and "Criminal" or team == "Criminal" and "Police"
    if not enemyTeam then return nil end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = player.Character and {player.Character} or {}
    params.IgnoreWater = true
    local camera = workspace.CurrentCamera
    if not camera then return nil end
    local center = input:GetMouseLocation()
    local best, bestDistance = nil, radius()
    for _, candidate in ipairs(Players:GetPlayers()) do
        if candidate ~= player and candidate.Team and candidate.Team.Name == enemyTeam then
            local character = candidate.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local root = character and character:FindFirstChild("HumanoidRootPart")
            if humanoid and humanoid.Health > 0 and root then
                local delta = root.Position - origin
                if delta.Magnitude > 0.01 and delta.Magnitude <= 450 then
                    local point, onScreen = camera:WorldToViewportPoint(root.Position)
                    local distance = (Vector2.new(point.X, point.Y) - center).Magnitude
                    if onScreen and distance <= bestDistance then
                        local hit = workspace:Raycast(origin, delta, params)
                        if not hit or hit.Instance:IsDescendantOf(character) then
                            best, bestDistance = delta.Unit * direction.Magnitude, distance
                        end
                    end
                end
            end
        end
    end
    return best
end

function state:SetEnabled(enabled)
    if self.Destroyed or self.Enabled == enabled then return end
    if enabled then
        assert(type(emitter.Emit) == "function" and not table.isfrozen(emitter), "Jailbreak emitter unavailable")
        original = emitter.Emit
        local nextEmit = original
        wrapper = function(selfEmitter, origin, direction, ...)
            if state.Enabled and selfEmitter.Local == true and typeof(origin) == "Vector3"
                and typeof(direction) == "Vector3" and direction.Magnitude > 0.01 then
                direction = targetDirection(origin, direction) or direction
            end
            return nextEmit(selfEmitter, origin, direction, ...)
        end
        showFov()
        emitter.Emit = wrapper
    else
        if emitter.Emit == wrapper then emitter.Emit = original end
        if draw then draw:Disconnect(); draw = nil end
        if overlay then overlay:Destroy(); overlay = nil; ring = nil end
    end
    self.Enabled = enabled
end

function state:GetSnapshot()
    return {Enabled = self.Enabled, Status = self.Enabled and "Jailbreak projectile adapter active" or "Off"}
end

function state:Destroy()
    self:SetEnabled(false)
    self.Destroyed = true
end

return state
]====],
RLGL=[====[
-- Ink Game Red Light, Green Light: automatic stopping on red only.
-- Read-only light events; no outgoing remotes, raw keypresses or map indexing.
local Policy=(function()
local Policy={}
function Policy.InFinishZone(progress,lateral,height,halfDepth,halfWidth)
    return progress>=halfDepth+.15 and math.abs(lateral)<=halfWidth+3 and math.abs(height)<=20
end
function Policy.Light(packet)
    if type(packet)~="table" or packet.EffectName~="TrafficLight" then return nil end
    if packet.Over then return "over" end
    if packet.Setup then return "unknown" end
    if packet.RedLight then return "red" end
    if packet.GreenLight then return "green" end
    return nil
end
function Policy.Action(active,light,hasCharacter)
    if not active or not hasCharacter then return "idle" end
    if light=="red" then return "stop" end
    return "manual"
end
return Policy

end)()
assert(game.GameId==7008097940,"Open Ink Game to use Red Light, Green Light")
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local HttpService=game:GetService("HttpService")
local LP=Players.LocalPlayer
local env=getgenv()
if env.__ALLEN_INK_RLGL then env.__ALLEN_INK_RLGL:Destroy() end
local State={HubOnly=true,Enabled=false,Destroyed=false,Connections={},Light="unknown",Status="Off",Stops=0,Source="None"}
local renderName="AllenRLGL_"..HttpService:GenerateGUID(false)
local managing=false
local image,imageConnection
local characterConnection
local checkElapsed=0
local function connect(signal,callback)
    local c=signal:Connect(callback);table.insert(State.Connections,c);return c
end
local function character()
    local c=LP.Character
    local h=c and c:FindFirstChildOfClass("Humanoid")
    local r=c and c:FindFirstChild("HumanoidRootPart")
    if c and h and r and h.Health>0 and not c:FindFirstChild("Dead") then return c,h,r end
end
local function finished()
    local values=workspace:FindFirstChild("Values")
    local current=values and values:FindFirstChild("CurrentGame")
    if not current or current.Value~="RedLightGreenLight" then return false end
    local c=LP.Character
    if not c then return false end
    if c:FindFirstChild("ReachedEnd") then State.FinishedCharacter=c;State.FinishSource="ReachedEnd" end
    if State.FinishedCharacter~=c then
        local r=c:FindFirstChild("HumanoidRootPart")
        local map=workspace:FindFirstChild("RedLightGreenLight")
        local sand=map and map:FindFirstChild("sand")
        local line=sand and sand:FindFirstChild("crossedover")
        local start=sand and sand:FindFirstChild("startingcrossedover")
        if r and line and start and line:IsA("BasePart") and start:IsA("BasePart") then
            local delta=line.Position-start.Position
            local forward=Vector3.new(delta.X,0,delta.Z)
            if forward.Magnitude>10 then
                forward=forward.Unit
                local right=forward:Cross(Vector3.yAxis)
                local relative=r.Position-line.Position
                local halfDepth=(math.abs(line.CFrame.RightVector:Dot(forward))*line.Size.X
                    +math.abs(line.CFrame.LookVector:Dot(forward))*line.Size.Z)*.5
                local halfWidth=(math.abs(line.CFrame.RightVector:Dot(right))*line.Size.X
                    +math.abs(line.CFrame.LookVector:Dot(right))*line.Size.Z)*.5
                if Policy.InFinishZone(relative:Dot(forward),relative:Dot(right),relative.Y,halfDepth,halfWidth) then
                    State.FinishedCharacter=c;State.FinishSource="sand.crossedover"
                end
            end
        end
    end
    return State.FinishedCharacter==c
end
local function active()
    if not State.Enabled or State.Light=="over" or LP:GetAttribute("IsGuard") then return false end
    if workspace:GetAttribute("RLGLOVER") then return false end
    if finished() then return false end
    local values=workspace:FindFirstChild("Values")
    local current=values and values:FindFirstChild("CurrentGame")
    local started=values and values:FindFirstChild("GameStarted")
    return current~=nil and current.Value=="RedLightGreenLight" and not (started and not started.Value)
end
local function stop(h,r)
    if h then h:Move(Vector3.zero,false);h.Jump=false end
    if r and not r.Anchored then
        local v=r.AssemblyLinearVelocity
        r.AssemblyLinearVelocity=Vector3.new(0,v.Y,0)
        r.AssemblyAngularVelocity=Vector3.zero
    end
end
local function release()
    if managing then
        local _,h=character()
        if h then h:Move(Vector3.zero,false) end
    end
    managing=false
end
local function setLight(value,source)
    if not value then return end
    local changed=State.Light~=value
    State.Light=value;State.Source=source
    if value=="red" and active() then
        local _,h,r=character()
        managing=true;stop(h,r)
        if value=="red" and changed then State.Stops+=1 end
    else release() end
end
local function assetId(value) return tostring(value):match("%d+") end
local function bindImage()
    local pg=LP:FindFirstChildOfClass("PlayerGui")
    local frames=pg and pg:FindFirstChild("ImpactFrames")
    local current=frames and frames:FindFirstChild("TrafficLightEmpty")
    if current==image then return end
    if imageConnection then imageConnection:Disconnect();imageConnection=nil end
    image=current
    if not image or not (image:IsA("ImageLabel") or image:IsA("ImageButton")) then image=nil;return end
    local effects=RS:FindFirstChild("Effects")
    local images=effects and effects:FindFirstChild("Images")
    local traffic=images and images:FindFirstChild("TrafficLights")
    local green=traffic and traffic:FindFirstChild("GreenLight")
    local red=traffic and traffic:FindFirstChild("RedLight")
    if not green or not red then return end
    local greenId,redId=assetId(green.Image),assetId(red.Image)
    local function read()
        if not State.Enabled or State.Light=="over" or not image then return end
        local id=assetId(image.Image)
        if redId and id==redId then setLight("red","Native traffic-light UI")
        elseif greenId and id==greenId then setLight("green","Native traffic-light UI")
        else setLight("unknown","Native traffic-light UI") end
    end
    imageConnection=image:GetPropertyChangedSignal("Image"):Connect(read)
    read()
end
local function step()
    if not active() then
        release()
        State.Status=State.Enabled and (finished() and "Finish reached · free movement" or State.Light=="over" and "Round ended" or "Waiting for Red Light, Green Light") or "Off"
        return
    end
    local c,h,r=character()
    if not c then release();State.Status="Waiting for character";return end
    local action=Policy.Action(true,State.Light,true)
    if action=="stop" then
        -- Default PC/touch controls remain enabled. Override movement after their update,
        -- so held keys and the thumbstick keep their normal state when green returns.
        managing=true;stop(h,r)
        State.Status="Red light · stopped"
    else
        release()
        State.Status=State.Light=="green" and "Green light · manual movement" or "Waiting for light signal · manual movement"
    end
end
local startActiveWork
local function stopActiveWork()
    RunService:UnbindFromRenderStep(renderName)
    if imageConnection then imageConnection:Disconnect();imageConnection=nil end
    if characterConnection then characterConnection:Disconnect();characterConnection=nil end
    for _,c in ipairs(State.Connections)do c:Disconnect()end
    table.clear(State.Connections);checkElapsed=0
end
function State:SetEnabled(value)
    if self.Destroyed then return end
    value=value==true
    if self.Enabled==value then return end
    if value then
        self.Enabled=true;self.Light="unknown";self.Source="None";self.Status="Waiting for light signal"
        image=nil
        local ok,err=pcall(startActiveWork)
        if not ok then self:SetEnabled(false);error(err,0)end
        bindImage()
    else
        self.Enabled=false;stopActiveWork();release()
        if imageConnection then imageConnection:Disconnect();imageConnection=nil end
        image=nil;self.Light="unknown";self.Status="Off"
    end
end
function State:GetSnapshot()
    return {Enabled=self.Enabled,Status=self.Status,Light=self.Light,Stops=self.Stops,Signal=self.Source,Finished=finished(),FinishSource=self.FinishSource}
end
function State:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true
    RunService:UnbindFromRenderStep(renderName)
    if characterConnection then characterConnection:Disconnect();characterConnection=nil end
    for _,c in ipairs(self.Connections) do c:Disconnect() end
    table.clear(self.Connections)
    if env.__ALLEN_INK_RLGL==self then env.__ALLEN_INK_RLGL=nil end
end
startActiveWork=function()
local remotes=RS:FindFirstChild("Remotes")
local effect=remotes and remotes:FindFirstChild("Effects")
assert(effect and effect:IsA("RemoteEvent"),"Native traffic-light event is unavailable")
connect(effect.OnClientEvent,function(packet)
    if State.Enabled then setLight(Policy.Light(packet),"Native TrafficLight event") end
end)
local function watchCharacter(c)
    if characterConnection then characterConnection:Disconnect();characterConnection=nil end
    if not c then return end
    characterConnection=c.ChildAdded:Connect(function(child)
        local values=workspace:FindFirstChild("Values")
        local current=values and values:FindFirstChild("CurrentGame")
        if child.Name=="ReachedEnd" and current and current.Value=="RedLightGreenLight" then
            State.FinishedCharacter=c;State.FinishSource="ReachedEnd";release()
            if State.Enabled then State.Status="Finish reached · free movement" end
        end
    end)
end
watchCharacter(LP.Character)
connect(LP.CharacterAdded,function(c)
    release();State.Light="unknown";image=nil
    State.FinishedCharacter=nil;State.FinishSource=nil;watchCharacter(c)
    if imageConnection then imageConnection:Disconnect();imageConnection=nil end
end)
local values=workspace:FindFirstChild("Values")
local current=values and values:FindFirstChild("CurrentGame")
if current then connect(current.Changed,function()
    release();State.Light="unknown";image=nil
    State.FinishedCharacter=nil
    State.FinishSource=nil
end) end
RunService:BindToRenderStep(renderName,Enum.RenderPriority.Input.Value+1,function(dt)
    if State.Destroyed or not State.Enabled then return end
    local ok,err=pcall(function()
        checkElapsed+=dt
        if checkElapsed>=.5 then checkElapsed=0;bindImage() end
        step()
    end)
    if not ok then State:SetEnabled(false);State.Status="Stopped: "..tostring(err):sub(1,120);warn("[Ink RLGL] "..tostring(err)) end
end)
end
env.__ALLEN_INK_RLGL=State
return State
]====],

BladeParry=[====[
-- Allen Scripts Hub: Experimental Blade Ball auto parry, disabled.
error("Auto Parry disabled after a BAC anti-cheat kick during testing")
assert(game.GameId==4777817887,"Open Blade Ball")
local VirtualInput=game:GetService("VirtualInputManager")
local LP=game:GetService("Players").LocalPlayer
local env=getgenv()
if env.__BLADE_AUTO_PARRY then env.__BLADE_AUTO_PARRY:Destroy()end
local S={HubOnly=true,Enabled=false,Destroyed=false,Connections={},Balls={},Requests=0,Successes=0,Errors=0,NextRequest=0,Status="Off"}
local function native()
    return function()
        local gui=LP:FindFirstChild("PlayerGui")
        if not gui or not gui:FindFirstChild("Hotbar") then return false end
        VirtualInput:SendKeyEvent(true,Enum.KeyCode.F,false,game)
        S.KeyDown=true
        task.delay(.035,function()
            pcall(function()VirtualInput:SendKeyEvent(false,Enum.KeyCode.F,false,game)end)
            S.KeyDown=false
        end)
        return true
    end
end
local function invoke(fn)return fn()end
function S:ShouldParry(relative,velocity,radius,lead)
    local distance=relative.Magnitude
    if distance<=radius then return true,0 end
    if velocity.Magnitude<1 then return false end
    local closing=-relative.Unit:Dot(velocity)
    if closing<=1 then return false end
    local eta=(distance-radius)/closing
    local t=math.clamp(-relative:Dot(velocity)/math.max(velocity:Dot(velocity),1),0,lead+.15)
    local clearance=(relative+velocity*t).Magnitude
    return eta<=lead and clearance<=radius+3,eta
end
function S:SetEnabled(on)
    if self.KeyDown then pcall(function()VirtualInput:SendKeyEvent(false,Enum.KeyCode.F,false,game)end);self.KeyDown=false end
    self.Enabled=on==true and not self.Destroyed;self.NextRequest=0;table.clear(self.Balls)
    self.Status=self.Enabled and "Watching incoming ball"or"Off"
end
function S:GetSnapshot()
    return {Enabled=self.Enabled,Status=self.Status,Requests=self.Requests,Successes=self.Successes,Errors=self.Errors,LastError=self.LastError,ETA=self.ETA}
end
function S:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true
    for _,c in ipairs(self.Connections)do c:Disconnect()end
    if env.__BLADE_AUTO_PARRY==self then env.__BLADE_AUTO_PARRY=nil end
end
function S:Step(dt)
    local character=LP.Character
    local root=character and character:FindFirstChild("HumanoidRootPart")
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    local training=LP:GetAttribute("LobbyTraining")==true
    if not root or not humanoid or humanoid.Health<=0 or (character.Parent~=workspace:FindFirstChild("Alive")and not training)then self.Status="Waiting for round";table.clear(self.Balls);return end
    if character:GetAttribute("Stunned")or character:GetAttribute("DoNotParry")then self.Status="Native parry unavailable";return end
    local now=os.clock()
    if not self.Native or now>=(self.RefreshAt or 0)then self.Native=native();self.RefreshAt=now+2 end
    if not self.Native then self.Status="Waiting for parry controls";return end
    local seen={};local best,bestETA,bestRecord
    local ping=LP:GetNetworkPing()
    local lead=math.clamp(.14+ping+math.min(dt,.05),.15,.32)
    for _,name in ipairs(training and {"Balls","TrainingBalls"}or{"Balls"})do
        local folder=workspace:FindFirstChild(name)
        if folder then
            for index,ball in ipairs(folder:GetChildren())do
                if index>64 then break end
                if ball:IsA("BasePart")and ball:GetAttribute("realBall")==true then
                    seen[ball]=true
                    local target=ball:GetAttribute("target")
                    local record=self.Balls[ball]
                    if not record then record={};self.Balls[ball]=record end
                    if record.Target~=target then record.Fired=false;record.Target=target end
                    local velocity=ball.AssemblyLinearVelocity
                    if record.Position and record.At and now-record.At>.004 and now-record.At<.2 then
                        local measured=(ball.Position-record.Position)/(now-record.At)
                        if measured.Magnitude>velocity.Magnitude*1.5 and measured.Magnitude<1600 then velocity=measured end
                    end
                    record.Position=ball.Position;record.At=now
                    if target==LP.Name and not record.Fired then
                        local radius=6+math.min(ball.Size.Magnitude*.5,4)
                        local due,eta=self:ShouldParry(ball.Position-root.Position,velocity-root.AssemblyLinearVelocity,radius,lead)
                        if due and(not bestETA or eta<bestETA)then best=ball;bestETA=eta;bestRecord=record end
                    end
                end
            end
        end
    end
    for ball in pairs(self.Balls)do if not seen[ball]then self.Balls[ball]=nil end end
    self.ETA=bestETA
    if best and now>=self.NextRequest then
        self.NextRequest=now+.20
        if invoke(self.Native)==true then
            bestRecord.Fired=true;self.Requests+=1;self.Status="Parry requested · "..self.Requests
        else self.Status="Native cooldown"end
    elseif not best then self.Status="Watching incoming ball"end
end
S.Connections[#S.Connections+1]=game:GetService("RunService").Heartbeat:Connect(function(dt)
    if not S.Enabled or S.Destroyed then return end
    local ok,err=pcall(S.Step,S,dt)
    if not ok then S.Errors+=1;S.LastError=tostring(err);S:SetEnabled(false);S.Status="Stopped: "..tostring(err):sub(1,100);warn("[Blade Auto Parry] "..tostring(err))end
end)
local remotes=game.ReplicatedStorage:FindFirstChild("Remotes")
local success=remotes and remotes:FindFirstChild("ParrySuccess")
if success then S.Connections[#S.Connections+1]=success.OnClientEvent:Connect(function()
    if S.Enabled then S.Successes+=1 end
end)end
env.__BLADE_AUTO_PARRY=S
return S

]====],
BladeBeep=[====[
-- Allen Scripts Hub: Blade Ball red-ball sound notice. No automatic input.
assert(game.GameId==4777817887,"Open Blade Ball")
local env=getgenv()
if env.__BLADE_BALL_BEEP then env.__BLADE_BALL_BEEP:Destroy()end
local S={HubOnly=true,Enabled=false,Destroyed=false,Connections={},Roots={},Balls={},Beeps=0,Errors=0,Status="Off"}
local sound=Instance.new("Sound")
sound.Name="AllenRedBallBeep"
sound.SoundId="rbxasset://sounds/electronicpingshort.wav"
sound.Volume=3;sound.PlaybackSpeed=1.4
sound.Parent=game:GetService("SoundService")
local function disconnect(list)for _,c in ipairs(list)do c:Disconnect()end;table.clear(list)end
function S:IsRed(ball)
    if ball:GetAttribute("realBall")==true then return false end -- the visible clone carries the red flag
    local highlighted=ball:GetAttribute("highlighted")
    if type(highlighted)=="boolean"then return highlighted end
    local color=ball.Color
    return color.R>.6 and color.R>color.G*1.8 and color.R>color.B*1.8
end
function S:Evaluate(ball)
    local record=self.Balls[ball];if not record or not self.Enabled then return end
    local red=ball.Parent~=nil and self:IsRed(ball)
    if red and not record.Red then
        sound:Stop();sound.TimePosition=0;sound:Play()
        self.Beeps+=1
        self.Status="Red ball · beep"
        self.SoundGeneration=(self.SoundGeneration or 0)+1
        local generation=self.SoundGeneration
        task.delay(.16,function()if not self.Destroyed and self.SoundGeneration==generation then sound:Stop()end end)
    end
    record.Red=red
end
function S:Forget(ball)
    local record=self.Balls[ball]
    if record then disconnect(record.Connections);self.Balls[ball]=nil end
end
function S:Watch(ball)
    if not ball:IsA("BasePart")or self.Balls[ball]then return end
    local count=0;for _ in pairs(self.Balls)do count+=1 end
    if count>=64 then return end
    local record={Red=false,Connections={}}
    self.Balls[ball]=record
    local function check()
        local ok,err=pcall(self.Evaluate,self,ball)
        if not ok then self.Errors+=1;self.LastError=tostring(err);self.Status="Alert error"end
    end
    for _,name in ipairs({"highlighted","realBall"})do record.Connections[#record.Connections+1]=ball:GetAttributeChangedSignal(name):Connect(check)end
    record.Connections[#record.Connections+1]=ball:GetPropertyChangedSignal("Color"):Connect(check)
    record.Connections[#record.Connections+1]=ball.AncestryChanged:Connect(function()if not ball.Parent then self:Forget(ball)end end)
    check()
end
function S:Bind(root)
    if self.Roots[root]then return end
    local list={}
    self.Roots[root]=list
    list[#list+1]=root.ChildAdded:Connect(function(ball)self:Watch(ball)end)
    list[#list+1]=root.ChildRemoved:Connect(function(ball)self:Forget(ball)end)
    for _,ball in ipairs(root:GetChildren())do self:Watch(ball)end
end
function S:SetEnabled(on)
    if self.Destroyed then return end
    disconnect(self.Connections)
    for root,list in pairs(self.Roots)do disconnect(list);self.Roots[root]=nil end
    local all={};for ball in pairs(self.Balls)do all[#all+1]=ball end
    for _,ball in ipairs(all)do self:Forget(ball)end
    sound:Stop();self.SoundGeneration=(self.SoundGeneration or 0)+1
    self.Enabled=on==true;self.Status=self.Enabled and "Watching red-ball changes"or"Off"
    if not self.Enabled then return end
    local function add(root)if root.Name=="Balls"or root.Name=="TrainingBalls"then self:Bind(root)end end
    self.Connections[#self.Connections+1]=workspace.ChildAdded:Connect(add)
    self.Connections[#self.Connections+1]=workspace.ChildRemoved:Connect(function(root)
        local list=self.Roots[root];if list then disconnect(list);self.Roots[root]=nil end
        for _,ball in ipairs(root:GetChildren())do self:Forget(ball)end
    end)
    for _,root in ipairs(workspace:GetChildren())do add(root)end
end
function S:GetSnapshot()
    return {Enabled=self.Enabled,Status=self.Status,Beeps=self.Beeps,Errors=self.Errors,SoundLoaded=sound.IsLoaded,LastError=self.LastError}
end
function S:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true;sound:Destroy()
    if env.__BLADE_BALL_BEEP==self then env.__BLADE_BALL_BEEP=nil end
end
env.__BLADE_BALL_BEEP=S
return S

]====],
FNP=[====[
-- Allen Scripts Hub: Friday Night Partying native note scheduler. Hub only.
assert(game.GameId==10258128048,"Open Friday Night Partying")
assert(debug and type(debug.getupvalues)=="function" and type(debug.getconstants)=="function" and type(getconnections)=="function" and type(getgc)=="function","Executor needs getgc, getconnections and debug inspection")
local env=getgenv()
if env.__FNP_AUTOPLAY then env.__FNP_AUTOPLAY:Destroy()end
local LP=game:GetService("Players").LocalPlayer
local ui=LP:WaitForChild("PlayerGui"):WaitForChild("GameUI",10)
assert(ui and ui:FindFirstChild("GameHandler"),"Game engine not ready")
local modules=game.ReplicatedStorage.Modules
local conductor=require(modules.Conductor)
local inputs=require(modules.UserInputBindables)
local began,check
for _,c in ipairs(getconnections(inputs.InputEvents.Began))do
    local f=c.Function
    if f and debug.info(f,"s")==ui.GameHandler:GetFullName() then
        local candidate=debug.getupvalues(f)[2]
        if type(candidate)=="function" and debug.info(candidate,"n")=="CheckInput"then began=f;check=candidate;break end
    end
end
assert(check,"Native input handler unavailable")
local layout=debug.getupvalues(check)
local good=layout[6]
assert(type(good)=="function","Native note handler unavailable")
local heldHandler
for _,candidate in ipairs(getgc(true))do
    if type(candidate)=="function"then
        local ok,constants=pcall(debug.getconstants,candidate)
        if ok and type(constants)=="table"then
            local found={}
            for _,constant in ipairs(constants)do
                if constant=="MustPress"or constant=="shouldPress"or constant=="IsSusEnd"or constant=="CanBeHit"or constant=="GoodHit"then found[constant]=true end
            end
            if found.MustPress and found.shouldPress and found.IsSusEnd and found.CanBeHit and found.GoodHit then
                local values=debug.getupvalues(candidate)
                if type(values[2])=="table"and type(values[4])=="table"and type(values[6])=="function"and values[5]==conductor then
                    heldHandler=candidate
                    break
                end
            end
        end
    end
end
assert(type(heldHandler)=="function","Native sustain queue unavailable")
local state={HubOnly=true,Enabled=false,Destroyed=false,Hits=0,Holds=0,Errors=0,Skipped=0,Held={},Status="Off",Seen=setmetatable({},{__mode="k"})}
local function call(fn,...)
    local gi=getthreadidentity or getidentity;local si=setthreadidentity or setidentity
    local identity=gi and gi();if si and identity then si(2)end
    local ok,err=pcall(fn,...)
    if si and identity then si(identity)end
    if not ok then error(err,0)end
end
local function release(receptor)
    receptor.Holding=false
    call(receptor.PlayAnimation,receptor,"static")
end
function state:Release()
    for receptor in pairs(self.Held)do
        pcall(release,receptor)
    end
    table.clear(self.Held)
end
function state:SetEnabled(value)
    self:Release();self.Enabled=value==true and not self.Destroyed
    self.Status=self.Enabled and "Waiting for song"or"Off"
end
function state:GetSnapshot()
    return {Enabled=self.Enabled,Status=self.Status,Hits=self.Hits,Holds=self.Holds,Skipped=self.Skipped,Errors=self.Errors,LastError=self.LastError}
end
function state:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true
    if self.Connection then self.Connection:Disconnect()end
    if env.__FNP_AUTOPLAY==self then env.__FNP_AUTOPLAY=nil end
end
function state:UpdateHold(note,receptor)
    if note.IsSustain and not note.IsSusEnd then
        self.Held[receptor]=true
        receptor.Holding=true
        self.Holds+=1
        return
    end
    if note.IsSusEnd then
        self.Held[receptor]=nil
        release(receptor)
        return
    end
    if not self.Held[receptor] then
        release(receptor)
    end
    self.Hits+=1
end
function state:Step(dt)
    if not debug.getupvalues(began)[1] or not ui.Enabled then self:Release();self.Status="Waiting for song";return end
    local heldLayout=debug.getupvalues(heldHandler)
    local heldNotes,receptors=heldLayout[2],heldLayout[4]
    if type(heldNotes)~="table"or type(receptors)~="table"then error("Native sustain queue changed")end
    local now=conductor.SongPos
    if type(now)~="number"or now~=now then return end
    local due={};local scanned=0
    local lead=math.min(dt*500,8)
    for _,note in ipairs(heldNotes)do
        scanned+=1;if scanned>2048 then error("Active note limit exceeded")end
        local lane=type(note)=="table"and type(note.NoteData)=="number"and note.NoteData+1
        local receptor=lane and receptors[lane]
        if not note.Destroyed and not note.GoodHit and note.MustPress and not self.Seen[note] then
            if (tonumber(note.HealthLoss)or 0)>0 then
                self.Seen[note]=true;self.Skipped+=1
            elseif note.CanBeHit and not note.TooLate and receptor and receptor.CanBePressed
                and type(note.StrumTime)=="number" and note.StrumTime-now<=lead and note.StrumTime-now>=-100 then
                due[#due+1]={Note=note,Receptor=receptor}
            end
        end
    end
    table.sort(due,function(a,b)return a.Note.StrumTime<b.Note.StrumTime end)
    for _,entry in ipairs(due)do
        local note=entry.Note
        if not note.GoodHit and not note.Destroyed then
            call(good,note)
            self.Seen[note]=true
            if note.GoodHit then
                self:UpdateHold(note,entry.Receptor)
            end
        end
    end
    self.Status="Playing · native note timing"
end
state.Connection=game:GetService("RunService").RenderStepped:Connect(function(dt)
    if not state.Enabled or state.Destroyed then return end
    local ok,err=pcall(state.Step,state,dt)
    if not ok then state.Errors+=1;state.LastError=tostring(err);state:SetEnabled(false);state.Status="Stopped: "..tostring(err):sub(1,100);warn("[FNP Autoplay] "..tostring(err))end
end)
env.__FNP_AUTOPLAY=state
return state

]====],
BFNFControls=[====[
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
]====],
BFNF=[====[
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

]====],
Shindo=[====[
-- Allen Scripts Hub: Shindo Life native local movement evasions. Hub controlled, starts OFF.
-- Combat values and projectile motion are replicated evidence; range envelopes
-- are defensive heuristics, not a copy of server hitboxes or invulnerability.
if game.GameId ~= 1511883870 then return end
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local LP=Players.LocalPlayer
local UIS=game:GetService("UserInputService")
local env=getgenv()
if env.__SHINDO_AUTO_DODGE then env.__SHINDO_AUTO_DODGE:Destroy() end
local S={Enabled=false,HubOnly=true,Destroyed=false,Connections={},Watchers={},Projectiles={},Powers={},
    Threats={},Replay={},Requests=0,Acknowledged=0,Errors=0,Detected=0,NextRequest=0,
    Status="Off",Generation=0,NextScan=0,NextTick=0,LastHit="None",Version=7}
env.__SHINDO_AUTO_DODGE=S
local ZERO=Vector3.zero
local identityGet=getthreadidentity or getidentity
local identitySet=setthreadidentity or setidentity
assert(type(getconnections)=="function" and debug and type(debug.info)=="function"
    and type(identityGet)=="function" and type(identitySet)=="function",
    "Shindo Auto Dodge needs getconnections, debug.info, and thread identity APIs")
local function value(folder,name,fallback)
    local v=folder and folder:FindFirstChild(name)
    return v and v:IsA("ValueBase") and v.Value or fallback
end
local function flat(v)
    local h=Vector3.new(v.X,0,v.Z)
    return h.Magnitude>0.001 and h.Unit or Vector3.new(0,0,-1)
end
local function log(kind,data)
    local e=data or {};e.Kind=kind;e.At=os.clock()
    S.Replay[#S.Replay+1]=e
    if #S.Replay>64 then table.remove(S.Replay,1)end
end
local function disconnect(list)
    for _,c in ipairs(list)do c:Disconnect()end
    table.clear(list)
end
local function localParts()
    local c=LP.Character
    return c,c and c:FindFirstChildOfClass("Humanoid"),c and c:FindFirstChild("HumanoidRootPart"),c and c:FindFirstChild("combat")
end
local function ownerOf(part,folder)
    local current=part
    for _=1,5 do
        if not current or current==folder then break end
        local o=current:FindFirstChild("owner") or current:FindFirstChild("Owner")
        if o and o:IsA("ObjectValue")then return o.Value end
        current=current.Parent
    end
end
local function ownProjectile(part,folder)
    local owner=ownerOf(part,folder)
    return owner==LP or owner==LP.Character
end
-- Constant relative-velocity closest approach, shared by detection and route scoring.
function S:ClosestApproach(relative,velocity,horizon,radius)
    local speed2=velocity:Dot(velocity)
    local t=speed2>0.001 and math.clamp(-relative:Dot(velocity)/speed2,0,horizon) or 0
    return (relative+velocity*t).Magnitude-radius,t
end
function S:RememberProjectile(part)
    if not part:IsA("BasePart") then
        if (part.Name=="owner" or part.Name=="Owner" or part:IsA("TouchTransmitter")) and part.Parent then
            self:RememberProjectile(part.Parent)
        end
        return
    end
    local folder
    for _,candidate in ipairs(self.HazardRoots or {})do
        if part:IsDescendantOf(candidate)then folder=candidate;break end
    end
    if not folder or part.Name:lower():find("mouse",1,true)
        or ownProjectile(part,folder) or self.Projectiles[part] then return end
    local touch=part:FindFirstChildOfClass("TouchTransmitter")
    if folder.Name=="ClientEffects" and not touch then return end -- cosmetic FX alone are not hitboxes
    if not ownerOf(part,folder) and not touch then return end
    local count=0;for _ in pairs(self.Projectiles)do count+=1 end
    if count>=160 then return end
    self.Projectiles[part]={Position=part.Position,At=os.clock(),Folder=folder,ZoneKeys={}}
end
-- Long physical carriers (beams/waves) cannot be approximated by a capped
-- sphere at their center. Cover their full major axis with overlapping spheres.
function S:ProjectileZones(part,sample)
    local size=part.Size
    local length,axis,other1,other2=size.X,part.CFrame.RightVector,size.Y,size.Z
    if size.Y>length then length,axis,other1,other2=size.Y,part.CFrame.UpVector,size.X,size.Z end
    if size.Z>length then length,axis,other1,other2=size.Z,part.CFrame.LookVector,size.X,size.Y end
    local radius=math.max(1,math.sqrt(other1*other1+other2*other2)*.5)+2.5
    local count=length>12 and length>math.max(other1,other2)*3
        and math.clamp(math.ceil(length/math.max(radius,3))+1,2,17) or 1
    if count==1 then radius=math.max(1,size.Magnitude*.5)+2.5
    else radius=math.max(radius,length/(count-1)*.5+2.5)end
    local zones={}
    for i=1,count do
        sample.ZoneKeys[i]=sample.ZoneKeys[i] or {}
        zones[i]={Key=sample.ZoneKeys[i],Position=part.Position+axis*(count==1 and 0 or -length*.5+length*(i-1)/(count-1)),
            Velocity=sample.Velocity or part.AssemblyLinearVelocity,Radius=radius,EndRadius=radius,Source="Projectile",
            Static=part.Anchored and (sample.Velocity or ZERO).Magnitude<1}
    end
    return zones
end
-- These decoders match inspected EFFECTS.make(caster,payload) schemas. Their
-- envelopes are conservative visual approximations, NOT server damage bounds.
function S:DecodePower(name,payload,localY,casterPosition)
    local zones={}
    local lifetime=.9
    local function sphere(position,radius)
        if position.X~=position.X or position.Y~=position.Y or position.Z~=position.Z
            or position.Magnitude>1e7 then return end
        zones[#zones+1]={Key={},Position=position,Velocity=ZERO,Radius=radius,EndRadius=radius,
            Static=true,Source="Power: "..name}
    end
    local function point(v)
        if typeof(v)=="CFrame"then return v.Position end
        if typeof(v)=="Vector3"then return v end
        if typeof(v)=="Instance"then
            if v:IsA("BasePart")then return v.Position end
            if v:IsA("Attachment")then return v.WorldPosition end
        end
    end
    local senko=name=="namikazeteleport" or name=="namikazegodteleport"
        or name=="namikazeteleportazure" or name=="namikazeteleportrose" or name=="namikazeteleportruby"
    if senko and type(payload)=="table" and typeof(payload[1])=="CFrame"then
        -- The ring's reported location can be departure or arrival. Cover
        -- that point and the caster, without inventing a teleport trajectory.
        sphere(payload[1].Position,14)
        if casterPosition and (casterPosition-payload[1].Position).Magnitude>4 then sphere(casterPosition,14)end
        lifetime=.55
    elseif name=="namikazeflash" and type(payload)=="table" then
        local first,second=point(payload[1]),point(payload[2])
        if first and second then sphere(first,14);sphere(second,14)end
        lifetime=.6
    elseif name=="grandfireball" and typeof(payload)=="CFrame" then
        for i=0,6 do sphere(payload.Position+payload.LookVector*(i*30),30)end
        lifetime=1.1
    elseif name=="earth5aoe" and typeof(payload)=="CFrame" then
        sphere(payload.Position,32)
    elseif (name=="allmightypush" or name=="allmightypush2") and type(payload)=="table"
        and typeof(payload[1])=="CFrame" and type(payload[2])=="number"
        and payload[2]==payload[2] then
        local radius=name=="allmightypush" and 35*math.clamp(payload[2],.25,4)
            or 28+math.clamp(payload[2],0,80)*.5
        sphere(payload[1].Position,radius)
        lifetime=name=="allmightypush" and 1.2 or .8
    elseif name=="waterpillardragon" and typeof(payload)=="Vector3" then
        local y=math.clamp(localY or payload.Y,payload.Y-15,payload.Y+150)
        sphere(Vector3.new(payload.X,y,payload.Z),12)
        lifetime=1.2
    end
    return zones,lifetime
end
function S:ObservePower(caster,payload,name)
    if not self.Enabled or type(name)~="string" or typeof(caster)~="Instance"
        or not caster:IsA("Model") or caster==LP.Character then return false end
    local owner=ownerOf(caster,nil)
    if owner==LP or owner==LP.Character then return false end
    if name=="widedash" then
        -- Inspected module is a movement afterimage, not a damage volume.
        local watcher=self.Watchers[caster]
        if watcher then self:ObserveEnemyDash(watcher)end
        return false
    end
    local _,_,root=localParts();if not root then return false end
    local casterRoot=caster:FindFirstChild("HumanoidRootPart")
    local zones,lifetime=self:DecodePower(name,payload,root.Position.Y,casterRoot and casterRoot.Position)
    if #zones==0 then return false end
    local relevant=false
    for _,zone in ipairs(zones)do
        if (zone.Position-root.Position).Magnitude<=180+zone.Radius then relevant=true end
    end
    if not relevant then return false end
    local count=0;for _ in pairs(self.Powers)do count+=1 end
    if count>=16 then self.PowerOverflowUntil=os.clock()+1;return false end
    local key={}
    for _,zone in ipairs(zones)do zone.CasterRoot=casterRoot end
    self.Powers[key]={Until=os.clock()+lifetime,Zones=zones}
    self.PowerEvents=(self.PowerEvents or 0)+1
    log("power",{Name=name,Caster=caster.Name,Zones=#zones,Evidence="Client effect envelope"})
    self.NextTick=0
    return true
end
function S:GetPowerZones(now)
    local zones={}
    for key,record in pairs(self.Powers)do
        if now>record.Until then self.Powers[key]=nil
        else for _,zone in ipairs(record.Zones)do zones[#zones+1]=zone end end
    end
    return zones
end
local function addThreat(w,kind)
    if not S.Enabled or w.Character==LP.Character then return end
    local _,_,root=localParts();local r=w.Root
    if not root or not r or not r.Parent then return end
    local distance=(root.Position-r.Position).Magnitude
    -- Retain distant melee windups: the dash can replicate after the punch.
    -- Admission does not trigger a dodge; Gather still requires collision.
    if distance>96 then return end
    -- A cast signals possible danger, not a verified target or server hitbox.
    -- Only nearby forward-facing casts are considered without a projectile.
    if kind~="Jutsu" and distance>5 and flat(r.CFrame.LookVector):Dot(flat(root.Position-r.Position))<0.25 then return end
    S.Threats[w.Character]={Root=r,Kind=kind,Until=os.clock()+(kind=="Jutsu" and .65 or .55),
        Range=kind=="Jutsu" and 24 or 12,Created=os.clock()}
    S.Detected+=1;log("attack",{Name=w.Character.Name,Source=kind,Distance=distance})
    S.NextTick=0
end
local DASH_ANIMATIONS={
    ["4830732942"]="right",["4830735289"]="left",
    ["9102219647"]="back",["9102202719"]="front",
    ["13188341428"]="right",["13188333575"]="left",
    ["13188336212"]="back",["13188338883"]="front",
}
function S:ObserveEnemyDash(w,direction)
    local now=os.clock();w.DashUntil=now+.55
    if direction then
        local cf=w.Root.CFrame
        local v=direction=="right" and cf.RightVector or direction=="left" and -cf.RightVector
            or direction=="back" and -cf.LookVector or cf.LookVector
        w.DashVelocity=flat(v)*60;w.DashBridgeUntil=now+.12
    end
    local threat=self.Threats[w.Character]
    log("enemy_dash",{Name=w.Character.Name,Direction=direction or "Replicated slide",AttackPending=threat~=nil})
    self.NextTick=0
end
function S:EnemyVelocity(w,now)
    local position=w.Root.Position
    local velocity=w.Root.AssemblyLinearVelocity
    local dt=w.MotionAt and now-w.MotionAt or 0
    if dt>=.008 and dt<=.25 and w.MotionPosition then
        local displacement=position-w.MotionPosition
        local measured=displacement/dt
        if displacement.Magnitude<=45 and measured.Magnitude<=240
            and measured.Magnitude>math.max(24,velocity.Magnitude*1.5)then velocity=measured end
    end
    w.MotionAt=now;w.MotionPosition=position
    if velocity.Magnitude<12 and now<(w.DashBridgeUntil or 0) and w.DashVelocity then
        velocity=w.DashVelocity
    end
    return velocity
end
function S:AttackContact(relative,velocity,forward,range,dashActive)
    local gap,eta=self:ClosestApproach(relative,velocity,dashActive and .35 or .25,range+2)
    local closing=relative.Magnitude>.01 and -relative.Unit:Dot(velocity) or 0
    local dashIncoming=dashActive and closing>=24
    return gap<=0 and (relative.Magnitude<5 or forward>.15),eta,dashIncoming
end
function S:Watch(character)
    if character==LP.Character or self.Watchers[character]then return end
    local h=character:FindFirstChildOfClass("Humanoid")
    local r=character:FindFirstChild("HumanoidRootPart")
    local combat=character:FindFirstChild("combat")
    if not h or not r or not combat then return end
    local w={Character=character,Root=r,Humanoid=h,Combat=combat,Connections={}}
    self.Watchers[character]=w
    for _,spec in ipairs({{"combat","Melee"},{"heavyhit","Melee"},{"jutsuactiv","Jutsu"}})do
        local v=combat:FindFirstChild(spec[1])
        if v and v:IsA("ValueBase")then
            w.Connections[#w.Connections+1]=v.Changed:Connect(function(new)
                if new==true or type(new)=="number" and new>0 then addThreat(w,spec[2])end
                if spec[2]=="Jutsu" and new==false then
                    local threat=self.Threats[character]
                    if threat and threat.Kind=="Jutsu"then threat.Until=math.max(threat.Until,os.clock()+.55)end
                end
            end)
        end
    end
    for _,name in ipairs({"slide","slide2"})do
        local v=combat:FindFirstChild(name)
        if v and v:IsA("BoolValue")then
            w.Connections[#w.Connections+1]=v.Changed:Connect(function(on)
                if on then self:ObserveEnemyDash(w)end
            end)
        end
    end
    local animator=h:FindFirstChildOfClass("Animator")
    if animator then
        w.Connections[#w.Connections+1]=animator.AnimationPlayed:Connect(function(track)
            local animation=track.Animation
            local id=animation and animation.AnimationId:match("%d+")
            local direction=id and DASH_ANIMATIONS[id]
            if direction then self:ObserveEnemyDash(w,direction)end
        end)
    end
end
function S:Scan(now,root)
    self.NextScan=now+.5
    local candidates={}
    for _,p in ipairs(Players:GetPlayers())do if p.Character then candidates[#candidates+1]=p.Character end end
    local npcs=workspace:FindFirstChild("npc")
    if npcs then for i,c in ipairs(npcs:GetChildren())do if i>64 then break end;candidates[#candidates+1]=c end end
    for c,w in pairs(self.Watchers)do
        if not c.Parent or not w.Root.Parent or w.Humanoid.Health<=0
            or (w.Root.Position-root.Position).Magnitude>160 then
            disconnect(w.Connections);self.Watchers[c]=nil;self.Threats[c]=nil
        end
    end
    local count=0;for _ in pairs(self.Watchers)do count+=1 end
    for _,c in ipairs(candidates)do
        local r=c:FindFirstChild("HumanoidRootPart")
        if count>=48 then break end
        if r and not self.Watchers[c] and (r.Position-root.Position).Magnitude<140 then
            self:Watch(c);if self.Watchers[c]then count+=1 end
        end
    end
    local primary=workspace:FindFirstChild("projectileparent")
    local effects=workspace:FindFirstChild("ClientEffects")
    if primary~=self.ProjectileFolder or effects~=self.EffectsFolder then
        disconnect(self.HazardConnections or {})
        self.HazardConnections={};self.HazardRoots={}
        self.ProjectileFolder=primary;self.EffectsFolder=effects
        table.clear(self.Projectiles)
        if primary then self.HazardRoots[#self.HazardRoots+1]=primary end
        if effects then self.HazardRoots[#self.HazardRoots+1]=effects end
        for _,folder in ipairs(self.HazardRoots)do
            self.HazardConnections[#self.HazardConnections+1]=folder.DescendantAdded:Connect(function(x)self:RememberProjectile(x)end)
            local queue=folder:GetChildren();local index=1
            while index<=#queue and index<=512 do
                local x=queue[index];self:RememberProjectile(x)
                for _,child in ipairs(x:GetChildren())do if #queue<512 then queue[#queue+1]=child end end
                index+=1
            end
        end
    end
end
function S:Gather(now,root)
    local dangers={}
    for _,w in pairs(self.Watchers)do
        if w.Root.Parent then w.Velocity=self:EnemyVelocity(w,now)end
    end
    for c,t in pairs(self.Threats)do
        local caster=self.Watchers[c]
        if t.Kind=="Jutsu" and caster and value(caster.Combat,"jutsuactiv",false)
            and now<(t.Created or now)+3 then t.Until=math.max(t.Until,now+.15)end
        if now>t.Until or not t.Root.Parent then self.Threats[c]=nil
        else
            local relative=t.Root.Position-root.Position
            local w=self.Watchers[c]
            local attackerVelocity=w and w.Velocity or t.Root.AssemblyLinearVelocity
            local velocity=attackerVelocity-root.AssemblyLinearVelocity
            local dashActive=(w and now<(w.DashUntil or 0)) or attackerVelocity.Magnitude>=35
            local forward=t.Kind=="Jutsu" and 1 or flat(t.Root.CFrame.LookVector):Dot(flat(-relative))
            local hit,eta,incoming=self:AttackContact(relative,velocity,forward,t.Range,dashActive)
            if hit then
                local source=t.Kind=="Melee" and incoming and "Dash + melee" or t.Kind
                if source=="Dash + melee" and not t.DashLogged then
                    t.DashLogged=true
                    log("dash_attack",{Name=c.Name,Distance=relative.Magnitude,ETA=eta,Speed=attackerVelocity.Magnitude})
                end
                dangers[#dangers+1]={Key=t.Root,Position=t.Root.Position,Velocity=attackerVelocity,
                    Radius=t.Range,Source=source,ETA=eta}
            end
        end
    end
    for part,sample in pairs(self.Projectiles)do
        if not part.Parent or not sample.Folder or not part:IsDescendantOf(sample.Folder)then self.Projectiles[part]=nil
        else
            local position=part.Position;local dt=now-sample.At
            local measured=dt>.008 and (position-sample.Position)/dt or sample.Velocity or ZERO
            local velocity=part.AssemblyLinearVelocity
            if part.Anchored or velocity.Magnitude<2 then velocity=measured end
            sample.Position=position;sample.At=now;sample.Velocity=velocity
            if not ownProjectile(part,sample.Folder)then
                sample.Zones=self:ProjectileZones(part,sample)
                for _,zone in ipairs(sample.Zones)do
                    local relative=zone.Position-root.Position
                    local relativeVelocity=velocity-root.AssemblyLinearVelocity
                    local gap,eta=self:ClosestApproach(relative,relativeVelocity,.3,zone.Radius)
                    if gap<=0 and (relative.Magnitude<=zone.Radius or relative:Dot(relativeVelocity)<-1)then
                        local copy=table.clone(zone);copy.ETA=eta;dangers[#dangers+1]=copy
                    end
                end
            end
        end
    end
    for _,zone in ipairs(self:GetPowerZones(now))do
        local relative=zone.Position-root.Position
        local gap,eta=self:ClosestApproach(relative,-root.AssemblyLinearVelocity,.3,zone.Radius+2)
        if gap<=0 then local copy=table.clone(zone);copy.ETA=eta;dangers[#dangers+1]=copy end
    end
    table.sort(dangers,function(a,b)return a.ETA<b.ETA end)
    return dangers
end
function S:BuildRoutePool(root,dangers,now)
    if now<(self.PowerOverflowUntil or 0)then return nil end
    local pool,seen={},{}
    local function add(t)
        if t.Key and seen[t.Key]then return end
        -- Analytic upper bound for any intersection with the 60-stud route.
        if (t.Position-root.Position).Magnitude>60+math.max(t.Radius,t.EndRadius or 0)
            +t.Velocity.Magnitude*.7+5 then return end
        if t.Key then seen[t.Key]=true end
        pool[#pool+1]=t
    end
    for _,t in ipairs(dangers)do
        local copy=table.clone(t)
        copy.EndRadius=(t.Source=="Projectile" or t.Static) and t.Radius or math.max(14,t.Radius)
        add(copy)
    end
    -- Include active attacks that miss the CURRENT position but could hit a
    -- proposed route. Previously only current-position collisions were scored.
    for c,t in pairs(self.Threats)do
        if t.Until>now and t.Root.Parent then
            local w=self.Watchers[c]
            add({Key=t.Root,Position=t.Root.Position,Velocity=w and w.Velocity or t.Root.AssemblyLinearVelocity,
                Radius=t.Range,EndRadius=math.max(14,t.Range),Source=t.Kind})
        end
    end
    -- Even an idle character occupies space. Keep the landing outside a
    -- conservative melee envelope; this does not predict a future attack.
    for c,w in pairs(self.Watchers)do
        if c~=LP.Character and w.Root.Parent and w.Humanoid.Health>0 then
            add({Key=w.Root,Position=w.Root.Position,Velocity=w.Velocity or w.Root.AssemblyLinearVelocity,
                Radius=4,EndRadius=14,Source="Character"})
        end
    end
    for part,sample in pairs(self.Projectiles)do
        if part.Parent and not ownProjectile(part,sample.Folder)then
            for _,zone in ipairs(sample.Zones or self:ProjectileZones(part,sample))do add(zone)end
        end
    end
    for _,zone in ipairs(self:GetPowerZones(now))do add(zone)end
    if #pool>256 then return nil end -- never silently skip the excess threats
    return pool
end
function S:RouteClearance(origin,direction,pool)
    local minimum=math.huge
    local escape=math.huge
    local powerOverlap=false
    local knots={0,.1,.22,.35,.5,.7}
    -- Cover both the observed slower dash and the previous fast travel model.
    for _,speed in ipairs({60,150})do
        for _,t in ipairs(pool)do
            local initialGap=(origin-t.Position).Magnitude-t.Radius
            local overlap=initialGap<0
            local partial=overlap and t.Static==true
            powerOverlap=powerOverlap or partial
            local hypotheses=(t.Source=="Projectile" or t.Static) and 1 or 2
            for hypothesis=1,hypotheses do
                local function enemy(time)
                    return t.Position+t.Velocity*(hypothesis==2 and math.min(time,.12) or time)
                end
                for i=1,#knots-1 do
                    local a,b=knots[i],knots[i+1]
                    local pa=origin+direction*math.min(50,speed*math.min(a,.35))
                    local pb=origin+direction*math.min(50,speed*math.min(b,.35))
                    local relative=pa-enemy(a)
                    local relativeVelocity=((pb-pa)-(enemy(b)-enemy(a)))/(b-a)
                    local padding=(t.Source=="Projectile" or t.Static) and 0 or math.min(4,15*b*b)
                    local gap=self:ClosestApproach(relative,relativeVelocity,b-a,t.Radius+padding)
                    -- Existing overlap cannot be undone at t=0. Allow that
                    -- initial source an escape phase, but reject NEW crossings.
                    if not overlap or a>=.35 then
                        minimum=math.min(minimum,gap)
                        escape=math.min(escape,partial and gap-initialGap-3 or gap)
                    end
                end
                local endpoint=origin+direction*math.min(50,speed*.35)
                local endGap=(endpoint-enemy(.7)).Magnitude-(t.EndRadius or t.Radius)-2
                minimum=math.min(minimum,endGap)
                escape=math.min(escape,partial and endGap-initialGap-3 or endGap)
            end
        end
    end
    return minimum,powerOverlap and escape or nil
end
function S:Plan(root,humanoid,dangers,character)
    local pool=self:BuildRoutePool(root,dangers,os.clock())
    self.RouteThreatCount=pool and #pool or 0;self.RouteChecked=0
    if not pool then self.RouteReason="Too many route threats";return nil end
    local away=flat(root.Position-dangers[1].Position)
    local side=Vector3.new(-away.Z,0,away.X)
    local dirs={away,side,-side,flat(away+side),flat(away-side),-away,
        flat(-away+side),flat(-away-side),flat(humanoid.MoveDirection)}
    local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude
    local exclude={character}
    if self.ProjectileFolder then exclude[#exclude+1]=self.ProjectileFolder end
    for c in pairs(self.Watchers)do exclude[#exclude+1]=c end
    params.FilterDescendantsInstances=exclude;params.RespectCanCollide=true
    local best,bestScore,escapeDirection,escapeScore,escapeClearance
    local deadline=os.clock()+.008
    for _,dir in ipairs(dirs)do
        if self.RouteChecked>0 and os.clock()>deadline then break end
        local right=Vector3.new(-dir.Z,0,dir.X)
        local clear=true
        -- Sweep width as well as the center ray; keep the body off walls.
        for _,offset in ipairs({ZERO,right*2,-right*2})do
            if workspace:Raycast(root.Position+offset,dir*60,params)then clear=false;break end
        end
        for _,step in ipairs({10,20,30,40,50,60})do
            local ground=workspace:Raycast(root.Position+dir*step+Vector3.new(0,3,0),Vector3.new(0,-13,0),params)
            if not ground or ground.Normal.Y<.45 then clear=false;break end
        end
        if clear then
            local score,progress=self:RouteClearance(root.Position,dir,pool)
            self.RouteChecked+=1
            if score>0 and (not bestScore or score>bestScore)then best,bestScore=dir,score end
            if progress and progress>0 and (not escapeScore or progress>escapeScore)then
                escapeDirection,escapeScore,escapeClearance=dir,progress,score
            end
        end
    end
    self.RouteReason=best and "Complete route checked" or "No clear route through nearby threats"
    if not best and escapeDirection then
        best,bestScore=escapeDirection,escapeClearance
        self.RouteReason="Partial escape from existing power overlap"
    end
    self.LastRouteClearance=bestScore
    return best,bestScore
end
function S:Request(direction,source)
    local c,h,r,combat=localParts();local now=os.clock()
    if not self.Enabled or self.Destroyed or not h or h.Health<=0 or not r or not combat then return false end
    if now<self.NextRequest then self.Status="Dash request cooldown";return false end
    for _,name in ipairs({"ragdoll","disable","disablekeys","bind","grip","plrgrip","slide","slide2"})do
        if value(combat,name,false)==true then self.Status="Blocked: "..name;return false end
    end
    if c:FindFirstChild("beserk") or c:FindFirstChild("itachi") or c:FindFirstChild("cantjump")then
        self.Status="Native movement restricted";return false
    end
    if value(combat,"wallwalk",false)then self.Status="Wall walking: route unverified";return false end
    if self.NativeCharacter~=c then self.NativeCharacter=c;self.NativeCallback=nil end
    if not self.NativeCallback then
        local slide=combat:FindFirstChild("slide")
        if slide then
            for i,connection in ipairs(getconnections(slide.Changed))do
                if i>24 then break end
                local fn=connection.Function
                if type(fn)=="function" then
                    local ok,source=pcall(debug.info,fn,"s")
                    if ok and type(source)=="string" and source:match("ReplicatedStorage%.Char$")then
                        self.NativeCallback=fn;break
                    end
                end
            end
        end
    end
    if not self.NativeCallback then self.Status="Waiting for native movement callback";return false end
    if self.NativeBusy then self.Status="Native dash active";return false end
    self:ReleasePowerGuard("Dodge takes priority")
    self.NextRequest=now+1;self.Requests+=1;self.Status="Dash requested: "..source
    self.PendingAck={Root=r,Combat=combat,Started=now,Position=r.Position,Direction=direction,Source=source}
    local callback=self.NativeCallback
    local generation=self.Generation
    self.NativeBusy=true
    task.spawn(function()
        if not self.Enabled or self.Generation~=generation then self.NativeBusy=false;return end
        local prior=identityGet()
        local previousMover=r:FindFirstChild("dashvelocity")
        local ok,err=pcall(function()
            h:Move(direction,false)
            identitySet(2)
            callback(true)
        end)
        pcall(identitySet,prior)
        self.NativeBusy=false
        if not ok then
            self.NativeCallback=nil
            local mover=r.Parent and r:FindFirstChild("dashvelocity")
            if mover and mover~=previousMover then mover:Destroy()end
            self.Status="Native movement failed"
            log("native_error",{Message=tostring(err)})
            self.Errors+=1
            warn("[Shindo Auto Dodge] "..tostring(err))
            if self.Errors>=3 then self:SetEnabled(false)end
        end
    end)
    log("request",{Source=source,Direction=tostring(direction)})
    return true
end
function S:IsGuardCandidate(threat)
    return type(threat.Source)=="string" and (threat.Source:match("^Power: ")~=nil
        or threat.Source=="Jutsu" or threat.Source=="Projectile")
end
function S:ReleasePowerGuard(reason)
    local guard=self.PowerGuard
    if not guard then return end
    self.PowerGuard=nil
    if guard.Humanoid and guard.Humanoid.Parent and guard.Humanoid.AutoRotate==false then
        guard.Humanoid.AutoRotate=guard.AutoRotate
    end
    -- A real input begun during our hold transfers ownership to the player.
    if not guard.ManualTakeover and not self.ManualGuardHeld and guard.Remote.Parent then
        pcall(guard.Remote.FireServer,guard.Remote,"mouse2",false)
        self.GuardReleasePendingUntil=os.clock()+.25
    end
    log("guard_release",{Reason=reason})
end
function S:UpdatePowerGuard(dangers,now,character,humanoid,root,combat)
    local senko
    for _,threat in ipairs(dangers)do if self:IsGuardCandidate(threat)then senko=threat;break end end
    local guard=self.PowerGuard
    if guard and (guard.Character~=character or guard.ManualTakeover)then
        self:ReleasePowerGuard(guard.ManualTakeover and "Manual takeover" or "Character changed")
        guard=nil
    end
    local restricted=value(combat,"ragdoll",false) or value(combat,"disable",false)
        or value(combat,"disablekeys",false) or value(combat,"bind",false)
        or value(combat,"grip",false) or value(combat,"plrgrip",false) or value(combat,"wallwalk",false)
    if guard and (restricted or now>=guard.Started+.85)then
        self:ReleasePowerGuard(restricted and "Native movement restriction" or "Hold limit")
        self.NextPowerGuard=now+.5
        return false
    end
    if not senko then
        if guard and now>=guard.HoldUntil then self:ReleasePowerGuard("Power threat cleared")end
        return false
    end
    if restricted then return false end
    -- Preserve ordinary blocking without claiming it or changing facing.
    if not guard and value(combat,"deflect",false) and now>=(self.GuardReleasePendingUntil or 0)then
        self.Status="Manual block active: power"
        return true
    end
    if self.ManualGuardHeld then return false end
    if not guard then
        if now<(self.NextPowerGuard or 0) or self.NativeBusy then return false end
        local remote=combat and combat:FindFirstChild("update")
        if not remote or not remote:IsA("RemoteEvent")then return false end
        guard={Character=character,Humanoid=humanoid,AutoRotate=humanoid.AutoRotate,
            Remote=remote,Started=now,HoldUntil=now+.22,AckWait=.18}
        local ok,ping=pcall(LP.GetNetworkPing,LP)
        if ok and type(ping)=="number" then guard.AckWait=math.clamp(ping*2+.06,.12,.35)end
        self.PowerGuard=guard
        self.GuardRequests=(self.GuardRequests or 0)+1
        humanoid.AutoRotate=false
        remote:FireServer("mouse2",true)
        log("guard_request",{Source=senko.Source})
    end
    guard.HoldUntil=math.min(guard.Started+.85,math.max(guard.HoldUntil,now+.12))
    local caster=senko.CasterRoot
    local target=caster and caster.Parent and caster.Position or senko.Position
    local horizontal=Vector3.new(target.X-root.Position.X,0,target.Z-root.Position.Z)
    if horizontal.Magnitude>.25 then root.CFrame=CFrame.lookAt(root.Position,root.Position+horizontal)end
    local acknowledged=value(combat,"deflect",false)
    if acknowledged and not guard.Acknowledged then
        guard.Acknowledged=true
        self.GuardAcknowledged=(self.GuardAcknowledged or 0)+1
        log("guard_ack",{Source=senko.Source,DelayMs=(now-guard.Started)*1000})
    elseif not acknowledged and (guard.Acknowledged or now-guard.Started>guard.AckWait)then
        self:ReleasePowerGuard(guard.Acknowledged and "Guard broken or released" or "Guard not acknowledged")
        self.NextPowerGuard=now+.6
        self.Status="Power guard unavailable: trying dodge"
        return false
    end
    self.Status=acknowledged and "Blocking power" or "Requesting power block"
    return true
end
function S:ObserveGuardDamage(now)
    if not self.PowerGuard then return false end
    log("guard_damage",{Acknowledged=self.PowerGuard.Acknowledged==true})
    self:ReleasePowerGuard("Damage passed through guard")
    self.NextPowerGuard=now+.7
    return true
end
function S:Tick()
    local now=os.clock();if now<self.NextTick then return end;self.NextTick=now+1/30
    local c,h,r,combat=localParts()
    if not c or not h or not r or h.Health<=0 then
        self:ReleasePowerGuard("Character unavailable")
        self.Status="Waiting for character";return
    end
    local health=value(c,"fakehealth",h.Health)
    if self.LastCharacter~=c then
        self.LastCharacter=c;self.LastHealth=health;self.NextScan=0;self.PendingAck=nil
    elseif health<self.LastHealth then
        self.LastHit=self.Status;log("health_loss",{Amount=self.LastHealth-health,Decision=self.Status})
        self:ObserveGuardDamage(now)
    end
    self.LastHealth=health
    if now>=self.NextScan then self:Scan(now,r)end
    local ack=self.PendingAck
    if ack then
        if ack.Root~=r then self.PendingAck=nil
        else
            local distance=(r.Position-ack.Position):Dot(ack.Direction)
            local mover=r:FindFirstChild("dashvelocity")
            ack.MoverSeen=ack.MoverSeen or mover~=nil
            local v=r.AssemblyLinearVelocity
            ack.PeakSpeed=math.max(ack.PeakSpeed or 0,Vector3.new(v.X,0,v.Z).Magnitude)
            if ack.MoverSeen and distance>3 and (ack.PeakSpeed>35 or distance>10) then
                self.Acknowledged+=1;log("native_ack",{Distance=distance,PeakSpeed=ack.PeakSpeed,
                    NativeMover=true,Source=ack.Source})
                self.PendingAck=nil
            elseif now-ack.Started>.45 then
                log("unacknowledged",{Source=ack.Source});self.PendingAck=nil;self.Status="Native dash not acknowledged"
            end
        end
    end
    local dangers=self:Gather(now,r)
    self.ActiveThreats=#dangers
    if self:UpdatePowerGuard(dangers,now,c,h,r,combat)then return end
    if #dangers==0 then if now>=self.NextRequest then self.Status="Watching attacks"end;return end
    local direction=self:Plan(r,h,dangers,c)
    if not direction then self.Status=self.RouteReason or "No verified ground route";return end
    self:Request(direction,dangers[1].Source)
end
function S:GetSnapshot()
    return {Enabled=self.Enabled,Status=self.Status,Requests=self.Requests,Acknowledged=self.Acknowledged,
        Errors=self.Errors,Threats=self.ActiveThreats or 0,RouteThreats=self.RouteThreatCount or 0,
        RoutesChecked=self.RouteChecked or 0,RouteClearance=self.LastRouteClearance,
        RouteReason=self.RouteReason,PowerEvents=self.PowerEvents or 0,
        GuardRequests=self.GuardRequests or 0,GuardAcknowledged=self.GuardAcknowledged or 0}
end
function S:SetEnabled(on)
    if self.Destroyed then return end
    on=on==true;if self.Enabled==on then return end
    self.Enabled=on;self.Generation+=1
    if not on then
        self:ReleasePowerGuard("Feature OFF")
        disconnect(self.Connections)
        for _,w in pairs(self.Watchers)do disconnect(w.Connections)end
        disconnect(self.HazardConnections or {});self.HazardConnections={};self.HazardRoots={};self.EffectsFolder=nil
        if self.ReleaseRemote and self.ReleaseRemote.Parent then self.ReleaseRemote:FireServer("key","xend")end
        self.ReleaseRemote=nil;self.ProjectileFolder=nil;self.PendingAck=nil;self.NativeCallback=nil;self.NativeCharacter=nil
        table.clear(self.Watchers);table.clear(self.Projectiles);table.clear(self.Threats);table.clear(self.Powers)
        self.PowerOverflowUntil=nil
        self.GuardReleasePendingUntil=0
        self.ManualGuardHeld=false
        self.ManualGuardInputs={}
        self.Status="Off";return
    end
    self.Status="Watching attacks";self.NextScan=0;self.NextTick=0
    local function guardInput(input)
        return input.UserInputType==Enum.UserInputType.MouseButton2 or input.KeyCode==Enum.KeyCode.ButtonL2
    end
    self.ManualGuardHeld=UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    self.ManualGuardInputs={}
    local function manualStart(input)
        self.ManualGuardInputs[input]=true
        self.ManualGuardHeld=true
        if self.PowerGuard then self.PowerGuard.ManualTakeover=true end
    end
    local function manualEnd(input)
        self.ManualGuardInputs[input]=nil
        self.ManualGuardHeld=next(self.ManualGuardInputs)~=nil
            or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end
    self.Connections[#self.Connections+1]=UIS.InputBegan:Connect(function(input)
        if guardInput(input)then manualStart(input)end
    end)
    self.Connections[#self.Connections+1]=UIS.InputEnded:Connect(function(input)
        if guardInput(input) or self.ManualGuardInputs[input]then manualEnd(input)end
    end)
    local main=LP.PlayerGui:FindFirstChild("Main")
    local ingame=main and main:FindFirstChild("ingame")
    local keys=ingame and ingame:FindFirstChild("mobilekeys")
    local block=keys and keys:FindFirstChild("BLOCK")
    if block and block:IsA("GuiButton")then
        self.Connections[#self.Connections+1]=block.InputBegan:Connect(function(input)
            if input.UserInputType==Enum.UserInputType.Touch then manualStart(input)end
        end)
        self.Connections[#self.Connections+1]=block.InputEnded:Connect(function(input)
            if input.UserInputType==Enum.UserInputType.Touch then manualEnd(input)end
        end)
    end
    self.Connections[#self.Connections+1]=UIS.WindowFocusReleased:Connect(function()
        self.ManualGuardHeld=false
        table.clear(self.ManualGuardInputs)
        self:ReleasePowerGuard("Window focus lost")
    end)
    self.Connections[#self.Connections+1]=Run.Heartbeat:Connect(function()
        local ok,err=pcall(self.Tick,self)
        if not ok then
            self.Errors+=1;warn("[Shindo Auto Dodge] "..tostring(err))
            if self.Errors>=3 then self:SetEnabled(false);self.Status="Stopped after errors"end
        end
    end)
    local fire=game:GetService("ReplicatedStorage"):FindFirstChild("fire")
    if fire and fire:IsA("RemoteEvent")then
        self.Connections[#self.Connections+1]=fire.OnClientEvent:Connect(function(caster,payload,name)
            local ok,err=pcall(self.ObservePower,self,caster,payload,name)
            if not ok then log("power_decode_error",{Message=tostring(err)})end
        end)
    end
end
function S:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true
    if env.__SHINDO_AUTO_DODGE==self then env.__SHINDO_AUTO_DODGE=nil end
end
return S

]====],
PermGuard=[====[
assert(game.GameId == 7008097940, "Open Ink Game first")
local player = game:GetService("Players").LocalPlayer
local state = {HubOnly=true,Enabled=false,Destroyed=false,Status="Off"}
local previous
function state:SetEnabled(enabled)
    enabled=enabled==true
    if self.Destroyed or self.Enabled==enabled then return end
    if enabled then
        previous=player:GetAttribute("__OwnsPermGuard")
        player:SetAttribute("__OwnsPermGuard",true)
        self.Status="Perm Guard flag enabled (local)"
    else
        if player:GetAttribute("__OwnsPermGuard")==true then
            player:SetAttribute("__OwnsPermGuard",previous)
        end
        previous=nil
        self.Status="Off"
    end
    self.Enabled=enabled
end
function state:GetSnapshot() return {Enabled=self.Enabled,Status=self.Status} end
function state:Destroy() self:SetEnabled(false);self.Destroyed=true end
return state
]====],
RemoveInjuries=[====[
-- Red Light injury relief: native injury markers only; no health/death changes.
assert(game.GameId==7008097940,"Open Ink Game first")
local player=game:GetService("Players").LocalPlayer
local state={Version=3,HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Removed=0}
local connections={}
local childConnection
local generation=0
local sawRound=false
local function disconnect(c) if c then c:Disconnect() end end
local function active()
    local values=workspace:FindFirstChild("Values")
    local current=values and values:FindFirstChild("CurrentGame")
    return state.Enabled and not state.Destroyed and current and current.Value=="RedLightGreenLight"
end
local function remove(marker,character)
    if active() and player.Character==character and marker.Parent==character
        and (marker.Name=="InjuredWalking" or marker.Name=="Crawling"
            or marker.Name=="Stun" and (marker:GetAttribute("InjuredWalking") or marker:GetAttribute("Crawling"))) then
        marker:Destroy()
        state.Removed+=1
    end
end
local function refresh()
    local inRound=active()
    if inRound then sawRound=true
    elseif state.Enabled and sawRound then
        state:SetEnabled(false)
        state.Status="Off · Red Light ended"
        return
    end
    state.Status=not state.Enabled and "Off" or active() and "Red Light injury relief (local)" or "Waiting for Red Light"
    if not active() then return end
    local character=player.Character
    if character then
        for _,marker in ipairs(character:GetChildren())do remove(marker,character)end
    end
end
local function bind(character)
    disconnect(childConnection);childConnection=nil
    if character then
        childConnection=character.ChildAdded:Connect(function(marker)
            task.defer(function()remove(marker,character)end)
        end)
    end
    refresh()
end
function state:SetEnabled(enabled)
    enabled=enabled==true
    if self.Destroyed or self.Enabled==enabled then return end
    self.Enabled=enabled
    generation+=1
    if enabled then
        sawRound=false
        local values=workspace:FindFirstChild("Values")
        local current=values and values:FindFirstChild("CurrentGame")
        if current then
            connections[#connections+1]=current.Changed:Connect(refresh)
        end
        connections[#connections+1]=player.CharacterAdded:Connect(bind)
        bind(player.Character)
        local token=generation
        task.spawn(function()
            while state.Enabled and not state.Destroyed and generation==token do
                task.wait(.15)
                if state.Enabled and not state.Destroyed and generation==token then refresh()end
            end
        end)
    else
        disconnect(childConnection);childConnection=nil
        for _,c in ipairs(connections)do c:Disconnect()end
        table.clear(connections);self.Status="Off"
    end
end
function state:GetSnapshot()return {Version=self.Version,Enabled=self.Enabled,Status=self.Status,Removed=self.Removed}end
function state:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true
end
return state
]====],
UnlockDash=[====[
assert(game.GameId == 7008097940, "Open Ink Game first")
local player = game:GetService("Players").LocalPlayer
local state = {HubOnly = true, Enabled = false, Destroyed = false, Status = "Off"}
local changedBoost
local previousLevel

function state:SetEnabled(enabled)
    if self.Destroyed or self.Enabled == enabled then return end
    if enabled then
        local boosts = player:FindFirstChild("Boosts")
        local sprint = boosts and boosts:FindFirstChild("Faster Sprint")
        if not sprint or not (sprint:IsA("IntValue") or sprint:IsA("NumberValue")) then
            self.Status = "Faster Sprint unavailable"
            return
        end
        if sprint.Value < 6 then
            previousLevel = sprint.Value
            sprint.Value = 6
            changedBoost = sprint
        end
        self.Status = "Faster Sprint " .. tostring(sprint.Value) .. " (local)"
    else
        if changedBoost and changedBoost.Parent and changedBoost.Value == 6 then
            changedBoost.Value = previousLevel
        end
        changedBoost, previousLevel = nil, nil
        self.Status = "Off"
    end
    self.Enabled = enabled
end

function state:GetSnapshot()
    return {Enabled = self.Enabled, Status = self.Status}
end

function state:Destroy()
    self:SetEnabled(false)
    self.Destroyed = true
end

return state
]====],
Rosu=[====[
-- Allen Scripts Hub / rosu!mania autoplay. Blank button or F6; starts OFF.
if game.GameId~=3405992067 then warn("[Rosu Autoplay] Open rosu!mania first");return end
if type(getsenv)~="function" or not debug or type(debug.getupvalues)~="function" then
    warn("[Rosu Autoplay] Script-environment inspection is required");return
end
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local UIS=game:GetService("UserInputService")
local GuiService=game:GetService("GuiService")
local LP=Players.LocalPlayer
local env=getgenv()
if env.__ROSU_AUTOPLAY then env.__ROSU_AUTOPLAY:Destroy() end
local state={Enabled=false,Destroyed=false,Connections={},Held={},Processed=setmetatable({},{__mode="k"}),
    Presses=0,Releases=0,Errors=0,Status="Off",NextBind=0}
local function dueHit(note,gameState,rate)
    local ok,result,delta=note:test_hit(gameState)
    if not ok or result==0 or type(delta)~="number" or delta~=delta then return false end
    local late=note.Type=="Note" and -delta or delta
    return late>=0 and late<=70*rate
end
local function dueRelease(note,gameState,rate)
    local ok,_,delta=note:test_release(gameState)
    if not ok or type(delta)~="number" or delta~=delta then return false end
    return delta>=0
end
local function stepNotes(state,gameState,tracks,clock)
    local rate=gameState._audio_manager:get_song_rate()
    if type(rate)~="number" or rate<=0 or rate~=rate then return end
    for lane,held in pairs(state.Held) do
        local release=held.Note and (dueRelease(held.Note,gameState,rate)
            or not table.find(tracks._active_notes or {},held.Note))
            or not held.Note and clock>=held.ReleaseClock
        if release then
            tracks:release_track_index(gameState,lane)
            state.Held[lane]=nil;state.Releases+=1
        end
    end
    local candidates={}
    local notes=tracks._active_notes or {}
    local count=math.min(#notes,2048)
    for i=1,count do
        local note=notes[i]
        if not state.Processed[note] and (note.Type=="Note" or note.Type=="HeldNote") then
            local lane=note:get_track_index()
            if type(lane)=="number" and lane>=1 and lane<=4 and not candidates[lane]
                and (not state.Held[lane] or not state.Held[lane].Note)
                and dueHit(note,gameState,rate) then candidates[lane]=note end
        end
    end
    for lane=1,4 do
        local note=candidates[lane]
        if note then
            if state.Held[lane] then tracks:release_track_index(gameState,lane);state.Held[lane]=nil;state.Releases+=1 end
            tracks:press_track_index(gameState,lane)
            state.Processed[note]=true;state.Presses+=1
            state.Held[lane]=note.Type=="HeldNote" and {Note=note} or {ReleaseClock=clock+.025}
        end
    end
end

function state:FindContext()
    if not self.Main or not self.Main.Parent then
        self.Main=nil
        for _,object in ipairs(LP:WaitForChild("PlayerGui"):GetDescendants()) do
            if object:IsA("LocalScript") and object.Name=="MAIN SYSTEM" then self.Main=object;break end
        end
    end
    if not self.Main then return nil end
    local scriptEnv=getsenv(self.Main)
    if type(scriptEnv.StartGame)~="function" then return nil end
    for _,value in pairs(debug.getupvalues(scriptEnv.StartGame)) do
        if type(value)=="table" and rawget(value,"_game_join") then
            local join=value._game_join
            if type(join)=="table" and type(join.get_game)=="function" then return join:get_game() end
        end
    end
end
function state:Release()
    if self.Game and self.Tracks then
        for lane in pairs(self.Held) do pcall(self.Tracks.release_track_index,self.Tracks,self.Game,lane) end
    end
    table.clear(self.Held)
end
function state:Step()
    local clock=os.clock()
    if clock>=self.NextBind then
        self.NextBind=clock+.25
        local context=self:FindContext()
        if context~=self.Game then
            self:Release();self.Game=context;self.Tracks=nil
            self.Processed=setmetatable({},{__mode="k"})
        end
    end
    local gameState=self.Game
    local audio=gameState and gameState._audio_manager
    if not audio or not audio:is_playing() or gameState._is_replay_mode then
        self:Release();self.Status="Waiting for a local chart";return
    end
    local tracks=gameState:get_local_tracksystem()
    if tracks~=self.Tracks then self:Release();self.Tracks=tracks end
    if not tracks or not tracks._active_notes then self.Status="Waiting for lanes";return end
    if UIS:GetFocusedTextBox() or GuiService.MenuIsOpen then self:Release();self.Status="Paused for menu / typing";return end
    stepNotes(self,gameState,tracks,clock)
    self.Status="Playing"
end
local gui={Enabled=false,Destroy=function()end}
local button={Parent=true}
state.Gui=gui
function state:SetEnabled(value)
    RunService:UnbindFromRenderStep("AllenRosuAutoplay")
    self.Enabled=false;self:Release();self.Game=nil;self.Tracks=nil
    self.Enabled=value==true and not self.Destroyed
    self.Processed=setmetatable({},{__mode="k"});self.NextBind=0
    button.BackgroundColor3=self.Enabled and Color3.fromRGB(36,165,91) or Color3.fromRGB(164,55,62)
    self.Status=self.Enabled and "Waiting for a local chart" or "Off"
    if self.Enabled then
        -- The game updates notes at Camera.Value-1; judge after that native update.
        RunService:BindToRenderStep("AllenRosuAutoplay",Enum.RenderPriority.Camera.Value+1,function()
            local ok,message=pcall(self.Step,self)
            if not ok then self.Errors+=1;self.LastError=tostring(message);self:SetEnabled(false);warn("[Rosu Autoplay] "..self.LastError)end
        end)
    end
end
function state:GetSnapshot()
    local out={Enabled=self.Enabled,Status=self.Status,Presses=self.Presses,Releases=self.Releases,
        Errors=self.Errors,LastError=self.LastError}
    local score=self.Game and self.Game._score_manager
    if score then
        out.Score=score:get_score();out.Accuracy=score:get_accuracy()*100
        out.Misses=score:get_miss();out.PerfectX=score:get_perfectx();out.Perfect=score:get_perfect()
    end
    return out
end
function state:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true
    for _,connection in ipairs(self.Connections)do connection:Disconnect()end
    gui:Destroy()
    if env.__ROSU_AUTOPLAY==self then env.__ROSU_AUTOPLAY=nil end
end
state.HubOnly=true
env.__ROSU_AUTOPLAY=state
state:SetEnabled(false)
print("[Rosu Autoplay] Loaded OFF; blank button / F6 toggles.")


return state

]====],
FFBridge=[=====[
local env=getgenv()
local LP=game:GetService("Players").LocalPlayer
local folder=LP:WaitForChild("PlayerGui"):WaitForChild("AllenHubFFStatus",10)
if not folder then return end
if env.__ALLEN_FF_BRIDGE then env.__ALLEN_FF_BRIDGE:Destroy() end
local controller=env.__FF_AUTOPLAY
if controller and not controller.HubOnly then controller:Destroy();controller=nil end
local function initialize()
    if not controller or controller.Destroyed then
        local fn,err=loadstring([====[
-- Funky Friday native autoplay. Blank button / F6. Starts OFF.
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local UIS=game:GetService("UserInputService")
local GuiService=game:GetService("GuiService")
local env=getgenv()
local previous=env.__FF_AUTOPLAY
if previous and type(previous.Destroy)=="function" then previous:Destroy() end
local framework=env.__FF_SCAN and env.__FF_SCAN.Framework
if not framework then
    for _,value in ipairs(getgc(true)) do
        if type(value)=="table" and rawget(value,"VSRG") and rawget(value,"SettingsHandler")
            and rawget(value,"Configs") and type(value.VSRG.GameHandler)=="table" then framework=value;break end
    end
end
if not framework then warn("[FF Autoplay] Rhythm framework not found");return end
local handler=framework.VSRG.GameHandler
local ignored={}
for _,kind in ipairs(framework.Configs.VSRG.IgnoredNoteTypes or {}) do ignored[kind]=true end
for _,kind in ipairs(framework.Configs.VSRG.DeathNoteTypes or {}) do ignored[kind]=true end
local state={Version="1.0",Enabled=false,Destroyed=false,Held={},Hits=0,Rejected=0,Errors=0,Status="Off"}
-- Native lane scheduler; no input spoofing, remote hooks, or score edits.
local function songTime(gameState,clock)
    local rate=gameState.AdjustedPlayback or 1
    local sample=gameState.TimePositionSample
    local time=gameState.TimePosition
    if type(sample)=="table" and type(sample.Position)=="number" and type(sample.Clock)=="number" then
        time=sample.Position+math.clamp(clock-sample.Clock,-.25,.25)*rate
    end
    if type(time)~="number" or time~=time or type(rate)~="number" or rate<=0 then return nil end
    return time,rate
end
local function candidateFor(lane,time,rate,ignored)
    local best
    local count=0
    for _,note in pairs(lane.Notes or {}) do
        count+=1
        if count>2048 then break end
        local kind=note.NoteData and note.NoteData.Type or note.Type
        if not note.Hit and not note.Cleaned and note.CanMove~=false
            and type(note.Time)=="number" and not ignored[kind or ""]
            and kind~="Auto Note" then
            local late=(time-note.Time)/rate
            if late>=0 and late<=.08 and (not best or note.Time<best.Time) then best=note end
        end
    end
    return best
end
local function tickLanes(state,field,time,rate,clock,ignored,hit)
    for index,lane in ipairs(field.Lanes or {}) do
        local held=state.Held[lane]
        if held then
            local release=held.EndTime and time>=held.EndTime or not held.EndTime and clock>=held.ReleaseClock
            if release then hit(index,false,clock);state.Held[lane]=nil;held=nil end
        end
        local note=candidateFor(lane,time,rate,ignored)
        if note then
            -- Retrigger a lane for repeated notes; preserve native hold state until that point.
            if held then hit(index,false,clock);state.Held[lane]=nil end
            hit(index,true,clock)
            if lane.LastHitIndex==note.Index then
                state.Hits+=1
                state.Held[lane]={Index=index,EndTime=(note.Length or 0)>0 and note.Time+note.Length or nil,ReleaseClock=clock+.04}
            else
                -- Native hit path rejected the note: do not leave a lane pressed.
                hit(index,false,clock);state.Rejected+=1
            end
        end
    end
end

local gui={Enabled=false,Destroy=function()end}
local button={Parent=true}
state.Gui=gui;state.Connections={}
function state:Release()
    local field=self.Field
    for lane,held in pairs(self.Held) do
        if field and field.Game and not field.Game.Ending and field.Lanes and field.Lanes[held.Index]==lane then
            pcall(field.HitLane,field,held.Index,false,os.clock())
        end
    end
    table.clear(self.Held);self.Field=nil
end
function state:SetEnabled(value)
    if self.Engine then self.Engine:Disconnect();self.Engine=nil end
    self:Release();self.Enabled=value==true and not self.Destroyed
    button.BackgroundColor3=self.Enabled and Color3.fromRGB(36,165,91) or Color3.fromRGB(164,55,62)
    self.Status=self.Enabled and "Waiting for local song" or "Off"
    if self.Enabled then
        self.Engine=RunService.RenderStepped:Connect(function()
            local ok,message=pcall(function()
                local field=handler.Field
                if field~=self.Field then self:Release();self.Field=field end
                if not field or not field.Game or field.Game.Ending
                    or handler.Playing~=field.Game.GUID then self:Release();self.Status="Waiting for local song";return end
                if field.AutoPlay then self:Release();self.Status="Native bot mode active";return end
                if UIS:GetFocusedTextBox() or GuiService.MenuIsOpen then self:Release();self.Status="Paused for input / menu";return end
                local clock=os.clock()
                local time,rate=songTime(field.Game,clock)
                if not time or time<0 then self.Status="Countdown";return end
                local offset=framework.SettingsHandler:Get("HitboxOffset") or 0
                time+=offset/1000
                tickLanes(self,field,time,rate,clock,ignored,function(index,pressed,stamp)
                    field:HitLane(index,pressed,stamp)
                end)
                self.Status="Playing local lanes"
            end)
            if not ok then self.Errors+=1;self.LastError=tostring(message);self:SetEnabled(false);warn("[FF Autoplay] "..self.LastError) end
        end)
    end
end
function state:GetSnapshot()
    return {Version=self.Version,Enabled=self.Enabled,Hits=self.Hits,Rejected=self.Rejected,
        Errors=self.Errors,LastError=self.LastError,Status=self.Status,
        Side=self.Field and self.Field.Side,Keys=self.Field and self.Field.Keys}
end
function state:Destroy()
    self:SetEnabled(false);self.Destroyed=true
    for _,connection in ipairs(self.Connections) do connection:Disconnect() end
    gui:Destroy()
    if env.__FF_AUTOPLAY==self then env.__FF_AUTOPLAY=nil end
end
state.HubOnly=true
env.__FF_AUTOPLAY=state
state:SetEnabled(false)
print("[FF Autoplay] Loaded OFF. Controlled by the Allen Scripts Hub hub switch.")


]====]);assert(fn,err);fn()
        controller=env.__FF_AUTOPLAY
    end
    assert(controller and not controller.Destroyed,"Autoplay engine unavailable")
    controller:SetEnabled(false)
    if controller.Gui then controller.Gui.Enabled=false end
end
local ok,err=pcall(initialize)
if not ok then folder:SetAttribute("Error",tostring(err));folder:SetAttribute("Status","Engine failed to load");return end
local bridge={Destroyed=false,Controller=controller,Folder=folder}
local function sync()
    if not folder.Parent then return end
    local q=controller:GetSnapshot()
    folder:SetAttribute("Enabled",q.Enabled==true)
    folder:SetAttribute("Hits",q.Hits or 0)
    folder:SetAttribute("Status",q.Status or "Off")
    folder:SetAttribute("Errors",q.Errors or 0)
end
-- Read the hub's desired state across Actor contexts without script ancestry requirements.
local lastRequested=false
local function applyRequested()
    local desired=folder:GetAttribute("DesiredEnabled")==true
    if desired~=lastRequested then
        lastRequested=desired
        local success,message=pcall(controller.SetEnabled,controller,desired)
        if not success then
            folder:SetAttribute("DesiredEnabled",false)
            folder:SetAttribute("Error",tostring(message))
        end
    end
end
function bridge:Destroy()
    if self.Destroyed then return end
    self.Destroyed=true
    if controller and not controller.Destroyed then controller:Destroy() end
    if env.__ALLEN_FF_BRIDGE==self then env.__ALLEN_FF_BRIDGE=nil end
end
env.__ALLEN_FF_BRIDGE=bridge
sync();folder:SetAttribute("Ready",true)
task.spawn(function()
    while not bridge.Destroyed and folder.Parent and not controller.Destroyed do
        applyRequested();sync();task.wait(.05)
    end
    bridge:Destroy()
end)

]=====],
Duels=[====[
-- Allen Scripts Hub: Funky Duels native autoplay. Starts OFF.
assert(game.GameId==10766630653,"Open Funky Duels to use this script")
assert(debug and type(debug.getupvalues)=="function","Executor requires debug.getupvalues")
local env=getgenv()
if env.__FUNKY_DUELS_AUTOPLAY then env.__FUNKY_DUELS_AUTOPLAY:Destroy() end
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local UIS=game:GetService("UserInputService")
local GuiService=game:GetService("GuiService")
local client=Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("Client",10)
assert(client,"Funky Duels client not ready")
local Note=require(client.Gameplay.Note)
local Input=require(client.Gameplay.Input)
local Conductor=require(client.Gameplay.Conductor)
local GameState=require(client.Core.State)
local hurtType=require(game:GetService("ReplicatedStorage").Shared.Constants).Match.HurtNoteType
local bindKeyboard=debug.getupvalues(Input.Init)[8]
assert(type(bindKeyboard)=="function" and debug.info(bindKeyboard,"n")=="bindKeyboard","Input layout changed")
local bindings=debug.getupvalues(bindKeyboard)
local press,release=bindings[5],bindings[6]
assert(type(press)=="function" and type(release)=="function" and debug.info(press,"n")=="handlePress" and debug.info(release,"n")=="handleRelease","Input callbacks unavailable")
local state={Enabled=false,Destroyed=false,Held={},Hits=0,Errors=0,Status="Off",Connections={}}
local directions={"Left","Down","Up","Right"}
function state:Release()
    for dir in pairs(self.Held)do pcall(release,dir)end
    table.clear(self.Held)
end
function state:SetEnabled(value)
    self:Release()
    self.Enabled=value==true and not self.Destroyed
    self.Status=self.Enabled and "Waiting for song" or "Off"
    if self.Switch then
        self.Switch.BackgroundColor3=self.Enabled and Color3.fromRGB(45,157,87) or Color3.fromRGB(60,60,65)
        self.Thumb.Position=UDim2.new(self.Enabled and 1 or 0,self.Enabled and -29 or 3,.5,-13)
    end
end
function state:GetSnapshot()
    return {Enabled=self.Enabled,Status=self.Status,Hits=self.Hits,Errors=self.Errors,LastError=self.LastError}
end
function state:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true
    for _,c in ipairs(self.Connections)do c:Disconnect()end
    if self.Gui then self.Gui:Destroy()end
    if env.__FUNKY_DUELS_AUTOPLAY==self then env.__FUNKY_DUELS_AUTOPLAY=nil end
end
state.Connections[1]=RunService.RenderStepped:Connect(function()
    if not state.Enabled or state.Destroyed then return end
    local ok,message=pcall(function()
        local values=debug.getupvalues(Note.TryHitNote)
        local notes,context,offset=values[3],values[4],values[2]
        if type(notes)~="table" or type(context)~="table" then error("Note layout changed")end
        if GameState.GetState()~="InGame" or context.RoundOver or context.RoundInputLocked or Note.IsPaused() or context.IsPaused() then
            state:Release();state.Status="Waiting / paused";return
        end
        if UIS:GetFocusedTextBox() or GuiService.MenuIsOpen then state:Release();state.Status="Paused for menu / typing";return end
        local now=Conductor.GetLiveSongTimeMs()+offset
        local clock=os.clock()
        local left=context.SessionLocalSide=="Left"
        local keys=left and context.OpponentKeys or context.ArrowKeys
        if state.Keys and state.Keys~=keys then state:Release()end
        state.Keys=keys
        for dir,held in pairs(state.Held)do
            if held.EndTime and now>=held.EndTime or not held.EndTime and clock>=held.ReleaseClock then
                release(dir);state.Held[dir]=nil
            end
        end
        local due={}
        for _,note in ipairs(notes)do
            if not note.Hit and not note.Missed and note.IsPlayer==not left and note.Type~=hurtType and type(note.TimeMs)=="number" then
                local delta=now-note.TimeMs
                if delta>=0 and delta<=100 then
                    local best=due[note.Dir]
                    if not best or note.TimeMs<best.TimeMs then due[note.Dir]=note end
                end
            end
        end
        for _,dir in ipairs(directions)do
            local note=due[dir]
            if note then
                -- Release only between taps. Keep a live hold pressed through same-lane notes.
                local held=state.Held[dir]
                if held and not held.EndTime then release(dir);state.Held[dir]=nil end
                press(dir)
                if note.Hit then
                    state.Hits+=1
                    local endTime=(note.HoldMs or 0)>0 and note.TimeMs+note.HoldMs or nil
                    if held and held.EndTime then endTime=math.max(endTime or held.EndTime,held.EndTime)end
                    state.Held[dir]={EndTime=endTime,ReleaseClock=clock+.035}
                end
            end
        end
        state.Status="Playing "..(left and "left" or "right").." lanes"
    end)
    if not ok then
        state.Errors+=1;state.LastError=tostring(message);state:SetEnabled(false)
        state.Status="Error: "..state.LastError;warn("[Funky Duels Autoplay] "..state.LastError)
    end
end)
state.HubOnly=true
env.__FUNKY_DUELS_AUTOPLAY=state
state:SetEnabled(false)
print("[Funky Duels Autoplay] Loaded OFF. Controlled by the hub switch.")
return state

]====],
MMM=[====[
-- Allen Scripts Hub: Monday Morning Misery. Hub-controlled native lane autoplay.
assert(game.GameId==2802559498,"Open Monday Morning Misery")
assert(type(getgc)=="function" and debug and type(debug.getupvalues)=="function" and type(debug.info)=="function","Executor requires getgc, debug.getupvalues and debug.info")
local env=getgenv()
if env.__MMM_AUTOPLAY then env.__MMM_AUTOPLAY:Destroy()end
local RunService=game:GetService("RunService")
local UIS=game:GetService("UserInputService")
local GuiService=game:GetService("GuiService")
local methods
for _,value in ipairs(getgc(true))do
    if type(value)=="table" and type(rawget(value,"_GetClosestNote"))=="function" and type(rawget(value,"_ArrowPressed"))=="function" then methods=value;break end
end
assert(methods,"Monday Morning Misery note engine not ready")
local state={HubOnly=true,Enabled=false,Destroyed=false,Held={},Bindings={},Hits=0,Holds=0,Errors=0,Status="Off",NextScan=0}
local function dangerous(note)
    if not note or not note[1] then return true end
    local config=note[3]
    return config and type(config.IsDangerous)=="table" and config.IsDangerous[note[1]:GetAttribute("NoteType")]==true
end
function state:Release()
    for _,held in pairs(self.Held)do pcall(held.Binding.Activate,3)end
    table.clear(self.Held)
end
function state:SetEnabled(value)
    self:Release();self.Enabled=value==true and not self.Destroyed
    self.Status=self.Enabled and "Waiting for song" or "Off"
end
function state:GetSnapshot()
    return {Enabled=self.Enabled,Status=self.Status,Hits=self.Hits,Holds=self.Holds,Errors=self.Errors,LastError=self.LastError}
end
function state:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true
    if self.Connection then self.Connection:Disconnect()end
    table.clear(self.Bindings)
    if env.__MMM_AUTOPLAY==self then env.__MMM_AUTOPLAY=nil end
end
function state:FindBindings(context)
    self.NextScan=os.clock()+1
    table.clear(self.Bindings)
    local side=({"Left","Right"})[context.PlayerType]
    local gui=context.ArrowGui
    local sideGui=gui and side and gui:FindFirstChild(side)
    local container=sideGui and sideGui:FindFirstChild("MainArrowContainer")
    if not container then return end
    for _,fn in ipairs(getgc())do
        if type(fn)=="function" then
            local ok,name=pcall(debug.info,fn,"n")
            if ok and name=="ActivateArrow" then
                local up=debug.getupvalues(fn)
                local owner,arrow=up[1],up[8]
                if type(owner)=="table" and typeof(arrow)=="Instance" and arrow.Parent==container and type(owner._CantHitNotes)=="function" then
                    self.Bindings[arrow.Name]={Activate=fn,Owner=owner,Arrow=arrow}
                end
            end
        end
    end
    local count=0;for _ in pairs(self.Bindings)do count+=1 end
    if count>=(context.MaxArrows or 4) then self.NextScan=math.huge end
end
state.Connection=RunService.RenderStepped:Connect(function(dt)
    if not state.Enabled or state.Destroyed then return end
    local ok,message=pcall(function()
        local up=debug.getupvalues(methods._GetClosestNote)
        local lanes,options,context=up[1],up[2],up[5]
        local gui=context.ArrowGui
        if not gui or not gui.Parent or not options then state:Release();state.Status="Waiting for song";return end
        if state.RoundGui~=gui or state.PlayerType~=context.PlayerType then
            state:Release();table.clear(state.Bindings);state.RoundGui=gui;state.PlayerType=context.PlayerType;state.NextScan=0
        end
        if os.clock()>=state.NextScan then state:FindBindings(context)end
        if not next(state.Bindings) then state.Status="Waiting for lane controls";return end
        if UIS:GetFocusedTextBox() or GuiService.MenuIsOpen then state:Release();state.Status="Paused for menu / typing";return end
        local down=options.DownScroll==true
        local speed=methods:_GetNoteSpeed()
        local target=down and 1 or 0
        for name,binding in pairs(state.Bindings)do
            if binding.Owner:_CantHitNotes() then state:Release();state.Status="Input locked";return end
            local held=state.Held[name]
            if held then
                local tail=held.Tail
                local finished=not tail or not tail.Parent or not tail.Visible
                if not finished then
                    local tip=tail.Position.Y.Scale+(down and -1 or 1)*tail.Size.Y.Scale
                    finished=down and tip>=target or not down and tip<=target
                end
                if finished then binding.Activate(3);state.Held[name]=nil end
            end
            local list=lanes[name]
            local candidate
            for _,note in ipairs(list or {})do
                local head=note[1]
                if head and head.Parent and not dangerous(note) then
                    local remaining=(down and (target-head.Position.Y.Scale) or (head.Position.Y.Scale-target))/speed
                    if remaining<=math.min(dt*.5,.012) and remaining>=-.09 then candidate=note;break end
                end
            end
            if candidate then
                -- Confirm the game would select the same safe note before using its input callback.
                local selected=binding.Owner:_GetClosestNote(binding.Arrow)
                if selected and selected[1]==candidate and not dangerous(selected[1])then
                    binding.Activate(1)
                    local result=debug.getupvalues(binding.Activate)[2]
                    if result and result[1]==candidate then
                        state.Hits+=1
                        local tail=candidate[2]
                        if tail and tail.Parent and tail.Visible then state.Held[name]={Binding=binding,Tail=tail};state.Holds+=1
                        else binding.Activate(3);state.Held[name]=nil end
                    end
                end
            end
        end
        state.Status="Playing local lanes"
    end)
    if not ok then state.Errors+=1;state.LastError=tostring(message);state:SetEnabled(false);state.Status="Engine error";warn("[MMM Autoplay] "..state.LastError)end
end)
env.__MMM_AUTOPLAY=state
state:SetEnabled(false)
print("[MMM Autoplay] Loaded OFF; controlled by the hub switch.")
return state

]====],
IsolatedDodge=[====[
-- Isolated DODGE! controller: invokes one validated native hotbar callback per swing.
-- No synthesized keyboard/touch input, direct remotes, map index or movement.
assert(game.GameId==7008097940,"Open Ink Game")
local Players=game:GetService("Players")
local LP=Players.LocalPlayer
local Run=game:GetService("RunService")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
assert(type(getconnections)=="function"and debug and type(debug.getupvalues)=="function",
    "Native hotbar callback inspection is unavailable on this executor")
local env=getgenv()
if env.__ALLEN_HNS_dodge then env.__ALLEN_HNS_dodge:Destroy()end
local S={HubOnly=true,Enabled=false,Destroyed=false,Actions=0,Attempts=0,Status="Off",MaxStepMs=0,Generation=0}
local animationIds={}
local abilities=RS:FindFirstChild("Animations");abilities=abilities and abilities:FindFirstChild("Abilities")
local function bindAttacks(folderName,kind,attacks)
    local folder=abilities and abilities:FindFirstChild(folderName)
    if not folder then return end
    for name,profile in pairs(attacks)do
        local animation=folder:FindFirstChild(name)
        local id=animation and animation:IsA("Animation")and animation.AnimationId:match("%d+")
        if id then
            profile.Kind=kind
            animationIds[id]=profile
        end
    end
end
-- Damage-window estimates shared with Weapon Auto Dash. Only bind initiating attacks.
bindAttacks("Knife","Knife",{
    KnifeSwing1={Range=8,ActiveStart=.105,ActiveEnd=.295},
    KnifeSwing2={Range=8,ActiveStart=.11,ActiveEnd=.305},
    KnifeSwing1Lunge={Range=14,ActiveStart=.14,ActiveEnd=.455},
    KnifeSwingBackstab={Range=8,ActiveStart=.18,ActiveEnd=.52},
})
bindAttacks("FightBack","Weak Fists",{
    Punch1={Range=6,ActiveStart=.075,ActiveEnd=.64},
    Punch2={Range=6,ActiveStart=.075,ActiveEnd=.66},
    Punch3={Range=6,ActiveStart=.06,ActiveEnd=.52},
    AttemptToPunchBack={Range=6,ActiveStart=.08,ActiveEnd=.76},
})
local function weaponMatches(c,kind)
    -- The exact FightBack punch IDs identify Weak Fists even when it auto-uses from inventory.
    return kind=="Weak Fists" or c:FindFirstChild("Knife")~=nil
end
local watches,threats={},{}
local heartbeat,lastScan,lastAttempt,statusUntil,elapsed=nil,0,-math.huge,0,0
local AIM_STABILITY_SECONDS=.025
local AIM_TURN_RATE=4.5
local AIM_ANGLE_NOISE=math.rad(1)
local function log(...)print("[DODGE ISOLATED]",...)end
local function live(p)
    local c=p.Character;local h=c and c:FindFirstChildOfClass("Humanoid");local r=c and c:FindFirstChild("HumanoidRootPart")
    if h and h.Health>0 and r and not c:FindFirstChild("Dead")then return c,h,r end
end
local function cooldown(c)
    for _,v in ipairs(c:GetChildren())do if not v:IsA("Tool") and (v:GetAttribute("CD")=="DODGE!"or v:GetAttribute("CD")=="Dodge")then return true end end
    return false
end
local function slotHandler()
    local pg=LP:FindFirstChildOfClass("PlayerGui");local bar=pg and pg:FindFirstChild("Hotbar")
    bar=bar and bar:FindFirstChild("Backpack");bar=bar and bar:FindFirstChild("Hotbar")
    if not bar then return end
    for _,button in ipairs(bar:GetChildren())do
        local label=button:FindFirstChild("ToolName")
        if button:IsA("GuiButton")and button.Visible and label and label.Text=="DODGE!"then
            local handler
            for _,connection in ipairs(getconnections(button.MouseButton1Down))do
                local fn=connection.Function
                if type(fn)=="function"then
                    local ok,u=pcall(debug.getupvalues,fn)
                    -- Native backpack handler: inventory-open flag, drag fn, slot, char, bag, use fn.
                    if ok and type(u)=="table"and type(u[1])=="boolean"and type(u[2])=="function"
                        and u[3]==button and typeof(u[4])=="Instance"and typeof(u[5])=="Instance"and type(u[6])=="function"then
                        if u[1]then return nil,"Close the inventory editor"end
                        if handler then return nil,"Multiple native hotbar handlers; stopped"end
                        handler=fn
                    end
                end
            end
            return handler,handler and nil or "Native hotbar callback schema changed"
        end
    end
    return nil,"DODGE! must be visible in the hotbar"
end
local function observeAim(root,target,threat,now)
    local offset=target.Position-root.Position
    local flat=Vector3.new(offset.X,0,offset.Z)
    local look=root.CFrame.LookVector
    local facing=Vector3.new(look.X,0,look.Z)
    local gap=threat.LastLookAt and now-threat.LastLookAt or math.huge
    local turning=threat.LastLook and gap>0
        and math.acos(math.clamp(look:Dot(threat.LastLook),-1,1))>math.max(AIM_ANGLE_NOISE,AIM_TURN_RATE*gap)
    threat.LastLook,threat.LastLookAt=look,now
    if gap>.12 or turning then threat.DirectedSince=nil end
    if turning or flat.Magnitude<.1 or facing.Magnitude<.1 or facing.Unit:Dot(flat.Unit)<.65 then
        threat.DirectedSince=nil
        return
    end
    threat.DirectedSince=threat.DirectedSince or now
    return flat.Unit
end
local function scan()
    local present={};local n=0
    for _,p in ipairs(Players:GetPlayers())do
        if p~=LP then
            n+=1;if n>32 then break end
            local c,h,root=live(p);local a=h and h:FindFirstChildOfClass("Animator")
            if a then
                present[p]=a
                if not watches[p]or watches[p].Animator~=a then
                    if watches[p]then watches[p].Connection:Disconnect()end
                    watches[p]={Animator=a,Connection=a.AnimationPlayed:Connect(function(track)
                        if not S.Enabled then return end
                        local id=track.Animation and track.Animation.AnimationId:match("%d+")
                        local profile=id and animationIds[id]
                        if profile and weaponMatches(c,profile.Kind)then
                            local now=os.clock()
                            local phase=track.TimePosition
                            local started=now-phase/math.max(track.Speed,.01)
                            local previous=threats[p]
                            if previous and previous.Track==track and math.abs(started-previous.Started)<.12 then return end
                            local threat={Character=c,Track=track,Profile=profile,Started=started,
                                ReceivedAt=now,ReceivedPhase=phase,AnimationId=id,Expires=now+1.2,Attempted=false}
                            local _,_,target=live(LP)
                            if target and root.Parent==c then observeAim(root,target,threat,now)end
                            threats[p]=threat
                            log("swing",p.Name,profile.Kind,id)
                        end
                    end)}
                end
            end
        end
    end
    for p,w in pairs(watches)do if present[p]~=w.Animator then w.Connection:Disconnect();watches[p]=nil;threats[p]=nil end end
end
local DashPolicy=(function()
local P={}
local function finite(v)return v==v and math.abs(v)<math.huge end
local function entryBetween(x,y,z,vx,vy,vz,range,near,far,allowApproach)
    if not(finite(x)and finite(y)and finite(z)and finite(vx)and finite(vy)and finite(vz))then return end
    local speed=math.sqrt(vx*vx+vz*vz)
    local inside=math.abs(x)<=4.25 and math.abs(y)<=5.75 and z>=-range-.75 and z<=.75
    if inside and near==0 then return 0 end
    if not inside then
        if not allowApproach or speed<15 or speed>250 or x*vx+z*vz>=0 then return end
        far=math.min(far,10/speed)
        if near>far then return end
    end
    local function slab(position,velocity,low,high)
        if math.abs(velocity)<.001 then return position>=low and position<=high end
        local a,b=(low-position)/velocity,(high-position)/velocity
        if a>b then a,b=b,a end
        near=math.max(near,a);far=math.min(far,b)
        return near<=far
    end
    if slab(x,vx,-4.25,4.25)and slab(y,vy,-5.75,5.75)and slab(z,vz,-range-.75,.75)then return near end
end
function P.Entry(x,y,z,vx,vy,vz,range)
    return entryBetween(x,y,z,vx,vy,vz,range,0,.14,true)
end

function P.Contact(x,y,z,vx,vy,vz,range,phase,playbackSpeed,activeStart,activeEnd,attackerClosing)
    if not finite(phase) or not finite(playbackSpeed) or playbackSpeed<=0 or phase>=activeEnd then return end
    local near=math.max(0,(activeStart-phase)/playbackSpeed)
    local far=math.min(.07,(activeEnd-phase)/playbackSpeed)
    if near>far then return end
    return entryBetween(x,y,z,vx,vy,vz,range,near,far,finite(attackerClosing) and attackerClosing>=15)
end
return P

end)()
local function stableThreat(root,target,threat,now)
    local direction=observeAim(root,target,threat,now)
    if not direction or now-threat.DirectedSince<AIM_STABILITY_SECONDS then return end
    local frame=root.CFrame
    local point=frame:PointToObjectSpace(target.Position)
    local attackerVelocity=root.AssemblyLinearVelocity
    local relative=frame:VectorToObjectSpace(target.AssemblyLinearVelocity-attackerVelocity)
    local profile,track=threat.Profile,threat.Track
    return DashPolicy.Contact(point.X,point.Y,point.Z,relative.X,relative.Y,relative.Z,
        profile.Range,track.TimePosition,track.Speed,profile.ActiveStart,profile.ActiveEnd,attackerVelocity:Dot(direction))
end
local lineOfSight=RaycastParams.new()
lineOfSight.FilterType=Enum.RaycastFilterType.Exclude
lineOfSight.IgnoreWater=true
lineOfSight.RespectCanCollide=true
local function unobstructed(attacker,character,root,target)
    local excluded={attacker,character}
    local liveFolder,effects=workspace:FindFirstChild("Live"),workspace:FindFirstChild("Effects")
    if liveFolder then excluded[#excluded+1]=liveFolder end
    if effects then excluded[#excluded+1]=effects end
    lineOfSight.FilterDescendantsInstances=excluded
    return workspace:Raycast(root.Position,target.Position-root.Position,lineOfSight)==nil
end
local function step()
    local now=os.clock()
    if now-lastScan>=.5 then lastScan=now;scan()end
    for p,t in pairs(threats)do
        if now>t.Expires or not t.Track.IsPlaying or t.Track.TimePosition>=t.Profile.ActiveEnd or p.Character~=t.Character then
            threats[p]=nil
        end
    end
    local c,_,r=live(LP);if not c then return end
    local bag=LP:FindFirstChildOfClass("Backpack")
    if not(c:FindFirstChild("DODGE!")or bag and bag:FindFirstChild("DODGE!"))then S.Status="DODGE! item required";return end
    if cooldown(c)then if S.PendingInput then S.PendingInput.Observed=true end;S.Status="Native DODGE! cooldown · waiting";return end
    if c:FindFirstChild("Ragdoll")or c:FindFirstChild("Stun")or c:FindFirstChild("DisableTools")then S.Status="Waiting for recovery";return end
    if S.PendingInput then return end
    if now>statusUntil then S.Status="Watching knife / weak fists + dash approach · one activation per swing"end
    for p,t in pairs(threats)do
        if not t.Attempted and now-lastAttempt>=.55 then
            local attacker,_,root=live(p)
            if not attacker or not weaponMatches(attacker,t.Profile.Kind)then
                t.DirectedSince=nil
            elseif stableThreat(root,r,t,now)==nil then
                continue
            elseif not unobstructed(attacker,c,root,r)then
                t.DirectedSince=nil
            else
                if UIS:GetFocusedTextBox()then S.Status="Close text input to dodge";return end
                local handler,reason=slotHandler()
                if not handler then S.Status=reason or "Native hotbar handler unavailable";return end
                -- Recheck current geometry in the callback task before consuming this swing.
                local generation=S.Generation
                local attempt={Observed=false};S.PendingInput=attempt
                task.spawn(function()
                    if generation~=S.Generation or S.PendingInput~=attempt then return end
                    local characterNow,_,localRootNow=live(LP)
                    local attackerNow,_,attackerRootNow=live(p)
                    local currentEntry
                    if S.Enabled and characterNow==c and localRootNow==r and threats[p]==t
                        and not t.Attempted and t.Track.IsPlaying and attackerNow==attacker
                        and attackerRootNow==root and weaponMatches(attacker,t.Profile.Kind)
                        and not cooldown(c) and not UIS:GetFocusedTextBox()
                        and not(c:FindFirstChild("Ragdoll")or c:FindFirstChild("Stun")or c:FindFirstChild("DisableTools"))then
                        currentEntry=stableThreat(root,r,t,os.clock())
                    end
                    if type(currentEntry)~="number" or not unobstructed(attacker,c,root,r)then
                        t.DirectedSince=nil
                        if S.PendingInput==attempt then S.PendingInput=nil end
                        return
                    end
                    t.Attempted=true;lastAttempt=os.clock();S.Attempts+=1;statusUntil=lastAttempt+2
                    log("confirmed directed swing; native button attempt",S.Attempts,"ETA",currentEntry,
                        "phase",t.Track.TimePosition,"received",t.ReceivedPhase,
                        "decisionMs",math.floor((lastAttempt-t.ReceivedAt)*1000+.5),"animation",t.AnimationId)
                    local ok,err=pcall(handler)
                    if not ok then
                        log("native button error",tostring(err));S:SetEnabled(false);S.Status="Native hotbar handler failed";return
                    end
                    task.wait(.4)
                    if generation~=S.Generation then return end
                    if S.PendingInput==attempt then S.PendingInput=nil end
                    if attempt.Observed or cooldown(c)then S.Actions+=1;S.Status="DODGE! cooldown observed";log("activation cooldown confirmed")
                    else S.Status="Native button called; no cooldown confirmed";log("no activation cooldown")end
                end)
                return
            end
        end
    end
end
function S:SetEnabled(value)
    if self.Destroyed then return end
    self.Enabled=value==true;self.Generation+=1
    self.PendingInput=nil
    if heartbeat then heartbeat:Disconnect();heartbeat=nil end
    for _,w in pairs(watches)do w.Connection:Disconnect()end;table.clear(watches);table.clear(threats)
    if not self.Enabled then self.Status="Off";log("OFF");return end
    lastScan=0;elapsed=0
    heartbeat=Run.Heartbeat:Connect(function(dt)
        elapsed+=dt
        if elapsed<1/30 and next(threats)==nil then return end
        elapsed=0
        local started=os.clock();local ok,err=pcall(step)
        local duration=(os.clock()-started)*1000;self.MaxStepMs=math.max(self.MaxStepMs,duration)
        if not ok or duration>50 then self:SetEnabled(false);self.Status="Stopped by error / timing guard";log("GUARD STOP",tostring(err),duration)end
    end)
    self.Status="Watching knife / weak-fist threats";log("ON")
end
function S:GetSnapshot()return {Enabled=self.Enabled,Status=self.Status,Actions=self.Actions,Attempts=self.Attempts,MaxStepMs=self.MaxStepMs}end
function S:Destroy()if self.Destroyed then return end;self:SetEnabled(false);self.Destroyed=true;if env.__ALLEN_HNS_dodge==self then env.__ALLEN_HNS_dodge=nil end end
env.__ALLEN_HNS_dodge=S
return S

]====],
OrnamentESP=[====[
local KIND="Ornament"
-- Native Ink Game collectible ESP; bounded Effects-only tracking and persistent visuals.
assert(game.GameId==7008097940,"Open Ink Game")
local E=getgenv()
local star=KIND=="Star"
local key=star and "__ALLEN_STAR_ESP"or"__ALLEN_ORNAMENT_ESP"
if E[key]then E[key]:Destroy()end
local P=game:GetService("Players").LocalPlayer
local Run=game:GetService("RunService")
local S={Version=4,HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Count=0,Errors=0,Recoveries=0}
local records,order,connections,scopeConnections={},{},{},{}
local scope,host
local seed={}local seedIndex=1 local cursor=1 local elapsed=.25 local updating=false
local color=star and Color3.fromRGB(255,225,80)or Color3.fromRGB(255,150,190)
local function disconnect(list)for _,c in ipairs(list)do c:Disconnect()end table.clear(list)end
local function visuals(r)
 if r.Gui then r.Gui:Destroy()end
 if r.Box then r.Box:Destroy()end
 r.Gui,r.Box,r.Text=nil,nil,nil
 if r.Active then S.Count=math.max(0,S.Count-1);r.Active=false end
end
local function remove(model)
 local r=records[model]if not r then return end
 visuals(r);r.Model=nil;records[model]=nil
end
local function clearScope()
 disconnect(scopeConnections)
 for model in pairs(records)do remove(model)end
 table.clear(order);table.clear(seed);seedIndex=1;cursor=1;scope=nil;S.Count=0;updating=false
end
local function eligible(model)
 if not(model:IsA("Model")or model:IsA("BasePart"))then return false end
 if not model.Name:match("^Dropped")or model.Name:sub(-7)=="_Client"then return false end
 local kind=model:GetAttribute("Name")
 -- The native event uses the exact ornament identity "Star".
 -- "Star_Smaller" is a regular star-shaped ornament, regardless of progress.
 local isStar=kind=="Star"or(kind==nil and model.Name=="DroppedStar")
 return star==isStar
end
local function track(model)
 if not S.Enabled or records[model]or model.Parent~=scope then return end
 if not(model:IsA("Model")or model:IsA("BasePart"))or not model.Name:match("^Dropped")or model.Name:sub(-7)=="_Client"then return end
 if #order>=256 then
  local compact={}for _,r in ipairs(order)do if r.Model then compact[#compact+1]=r end end
  order=compact
  if #order>=256 then S.LimitReached=true;return end
 end
 local r={Model=model};records[model]=r;order[#order+1]=r
end
local function bindScope()
 local found=workspace:FindFirstChild("Effects")
 if found==scope then return end
 clearScope();scope=found
 if not found then return end
 scopeConnections[#scopeConnections+1]=found.ChildAdded:Connect(track)
 scopeConnections[#scopeConnections+1]=found.ChildRemoved:Connect(remove)
 seed=found:GetChildren();seedIndex=1;elapsed=.25
end
local function ensureHost()
 local gui=P:FindFirstChildOfClass("PlayerGui")
 if not gui then return false end
 if host and host.Parent==gui then return true end
 if host then host:Destroy();S.Recoveries+=1 end
 for _,r in pairs(records)do visuals(r)end
 host=Instance.new("ScreenGui");host.Name=star and"AllenStarESP"or"AllenOrnamentESP"
 host.ResetOnSpawn=false;host.IgnoreGuiInset=true;host.Parent=gui
 elapsed=.25;return true
end
local function update(r,own)
 local model=r.Model
 if not model then return end
 if model.Parent~=scope then remove(model);return end
 if not eligible(model)then visuals(r);return end
 local prompt=r.Prompt
 if not prompt or not prompt:IsDescendantOf(model)then
  prompt=model:FindFirstChildWhichIsA("ProximityPrompt",true);r.Prompt=prompt
 end
 local part=prompt and prompt.Parent
 if part and part:IsA("Attachment")then part=part.Parent end
 local active=prompt and prompt.Enabled and prompt.ObjectText=="Pickup Ornament"
  and part and part:IsA("BasePart")
 active=active==true
 if r.Gui and(not r.Gui.Parent or not r.Box.Parent or not r.Text.Parent)then visuals(r);S.Recoveries+=1 end
 if active and not r.Gui then
  local gui=Instance.new("BillboardGui");gui.Name=KIND.."Marker";gui.ResetOnSpawn=false
  gui.AlwaysOnTop=true;gui.Size=UDim2.fromOffset(180,28);gui.StudsOffset=Vector3.new(0,2,0)
  gui.MaxDistance=10000;gui.Parent=host
  local text=Instance.new("TextLabel");text.Size=UDim2.fromScale(1,1)
  text.BackgroundTransparency=1;text.TextColor3=color;text.TextStrokeTransparency=.15
  text.Font=Enum.Font.GothamBold;text.TextSize=14;text.Parent=gui
  local box=Instance.new("SelectionBox");box.Name=KIND.."Outline"
  box.Color3=color;box.SurfaceTransparency=1;box.LineThickness=.035;box.Parent=host
  r.Gui,r.Text,r.Box=gui,text,box
 end
 if r.Active~=active then S.Count=math.max(0,S.Count+(active and 1 or(r.Active and -1 or 0)));r.Active=active end
 if r.Gui then
  r.Gui.Enabled=active;r.Box.Visible=active
  if active then
   if r.Gui.Adornee~=part then r.Gui.Adornee=part;r.Box.Adornee=part end
   local distance=own and math.floor((own.Position-part.Position).Magnitude)
   local label=distance and(KIND.." · "..distance.." studs")or KIND
   if r.Text.Text~=label then r.Text.Text=label end
  else r.Gui.Adornee=nil;r.Box.Adornee=nil end
 end
end
local function tick(dt)
 bindScope()
 if not ensureHost()then S.Status="Waiting for PlayerGui";return end
 local deadline=os.clock()+.00075 local work=0
 while seedIndex<=#seed and work<32 and(work==0 or os.clock()<deadline)do
  local model=seed[seedIndex];seed[seedIndex]=false;seedIndex+=1;work+=1
  if model then track(model)end
 end
 if seedIndex>#seed then table.clear(seed);seedIndex=1 end
 elapsed+=dt
 if not updating and elapsed>=.25 then elapsed=0;cursor=1;updating=true end
 if updating then
  local own=P.Character and P.Character:FindFirstChild("HumanoidRootPart")
  while cursor<=#order and work<32 and(work==0 or os.clock()<deadline)do
   local r=order[cursor];cursor+=1;work+=1;update(r,own)
  end
  if cursor>#order then updating=false end
 end
 S.Status=S.Count.." collectible "..(star and"stars"or"ornaments").." marked"..(S.LimitReached and" · tracking limit reached"or"")
end
function S:SetEnabled(value)
 value=value==true and not self.Destroyed
 if value==self.Enabled then return end
 self.Enabled=false;disconnect(connections);clearScope()
 if host then host:Destroy();host=nil end
 self.Enabled=value
 if not value then self.Status="Off";return end
 elapsed=.25;self.LimitReached=false
 connections[#connections+1]=P.CharacterAdded:Connect(function()elapsed=.25 end)
 connections[#connections+1]=Run.Heartbeat:Connect(function(dt)
  if not self.Enabled or self.Destroyed then return end
  local ok,err=xpcall(tick,debug.traceback,dt)
  if not ok then self.Errors+=1;self.LastError=tostring(err);self:SetEnabled(false);self.Status="Stopped · "..tostring(err):sub(1,100)end
 end)
 self.Status="Finding collectible "..(star and"stars"or"ornaments")
end
function S:GetSnapshot()return{Version=self.Version,Enabled=self.Enabled,Status=self.Status,Count=self.Count,Errors=self.Errors,LastError=self.LastError,Recoveries=self.Recoveries}end
function S:Destroy()
 if self.Destroyed then return end
 self:SetEnabled(false);self.Destroyed=true
 if E[key]==self then E[key]=nil end
end
E[key]=S
return S
]====],
InstantInteract=[====[
-- Removes local ProximityPrompt hold delays; native range/server checks remain.
assert(game.GameId==7008097940,"Open Ink Game")
local E=getgenv()local key="__ALLEN_INSTANT_INTERACT"
if E[key]then E[key]:Destroy()end
local S={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Count=0}
local leases,connections={},{}
local function release(prompt)
 local lease=leases[prompt]if not lease then return end
 leases[prompt]=nil
 for _,c in ipairs(lease.Connections)do c:Disconnect()end
 if prompt.Parent and prompt.HoldDuration==0 then pcall(function()prompt.HoldDuration=lease.Before end)end
end
local function track(prompt)
 if not S.Enabled or not prompt:IsA("ProximityPrompt")or leases[prompt]then return end
 local lease={Before=prompt.HoldDuration,Connections={}}
 leases[prompt]=lease
 lease.Connections[#lease.Connections+1]=prompt:GetPropertyChangedSignal("HoldDuration"):Connect(function()
  if S.Enabled and leases[prompt]==lease and prompt.HoldDuration~=0 then
   lease.Before=prompt.HoldDuration;prompt.HoldDuration=0
  end
 end)
 lease.Connections[#lease.Connections+1]=prompt.AncestryChanged:Connect(function()
  if not prompt:IsDescendantOf(workspace)then release(prompt)end
 end)
 prompt.HoldDuration=0
end
local function clear()
 for _,c in ipairs(connections)do c:Disconnect()end table.clear(connections)
 local list={}for p in pairs(leases)do list[#list+1]=p end
 for _,p in ipairs(list)do release(p)end
 S.Count=0
end
function S:SetEnabled(value)
 self.Enabled=false;clear()
 self.Enabled=value==true and not self.Destroyed
 if not self.Enabled then self.Status="Off";return end
 for _,x in ipairs(workspace:GetDescendants())do track(x)end
 connections[#connections+1]=workspace.DescendantAdded:Connect(track)
 local elapsed=0
 connections[#connections+1]=game:GetService("RunService").Heartbeat:Connect(function(dt)
  elapsed+=dt;if elapsed<.5 then return end elapsed=0
  local count=0 for _ in pairs(leases)do count+=1 end self.Count=count
  self.Status=count.." instant prompts · press interact normally"
 end)
 self.Status="Instant prompt holds active"
end
function S:GetSnapshot()return{Enabled=self.Enabled,Status=self.Status,Count=self.Count}end
function S:Destroy()if self.Destroyed then return end self:SetEnabled(false);self.Destroyed=true;if E[key]==self then E[key]=nil end end
E[key]=S
return S
]====],
SkyHitPrediction=[====[
-- Bounded motion fitting and oriented-box forecasts. No input or combat requests.
return function()
    local api = {}
    local histories = setmetatable({}, {__mode = "k"})
    local zero = Vector3.zero
    local function finite(n)
        return type(n) == "number" and n == n and math.abs(n) < math.huge
    end
    local function vector(v)
        return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z)
            and math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)) < 1e6
    end
    local function limit(v, maximum)
        return v.Magnitude > maximum and v.Unit * maximum or v
    end
    local function transform(cf)
        return typeof(cf) == "CFrame" and vector(cf.Position) and vector(cf.RightVector)
            and vector(cf.UpVector) and vector(cf.LookVector)
            and math.abs(cf.RightVector.Magnitude - 1) < .01
            and math.abs(cf.UpVector.Magnitude - 1) < .01 and math.abs(cf.LookVector.Magnitude - 1) < .01
    end
    function api:Observe(root, now)
        local position, velocity = root.Position, root.AssemblyLinearVelocity
        if not finite(now) or not vector(position) or not vector(velocity) or velocity.Magnitude > 180 then
            histories[root] = nil
            return nil
        end
        local history = histories[root]
        if not history then history = {}; histories[root] = history end
        if history.BlockedUntil and now < history.BlockedUntil then return nil end
        history.BlockedUntil = nil
        local previous = history[#history]
        if previous then
            local dt = now - previous.Time
            if dt < 0 or dt > .35 or (position - previous.Position).Magnitude > 6 + 180 * math.max(0, dt) then
                table.clear(history)
                history.BlockedUntil = now + .12
                return nil
            elseif dt < 1 / 60 then
                -- Fast reaction checks reuse the fit while their current position
                -- stays fresh. They must not shrink eight samples below 40 ms.
                local cached = history.Cached
                local advancedVelocity = cached and cached.Fitted
                    and cached.FittedVelocity + cached.Acceleration * dt or nil
                local fitted = advancedVelocity and advancedVelocity.Magnitude <= 180
                    and (advancedVelocity - velocity).Magnitude <= 45 or false
                return {Position = position, Velocity = velocity,
                    Acceleration = fitted and cached.Acceleration or zero,
                    FittedVelocity = fitted and advancedVelocity or nil, Fitted = fitted}
            end
        end
        history[#history + 1] = {Time = now, Position = position}
        while #history > 8 or (#history > 1 and now - history[1].Time > .25) do table.remove(history, 1) end
        local sample = {Position = position, Velocity = velocity, Acceleration = zero, Fitted = false}
        history.Cached = sample
        if #history < 3 or now - history[1].Time < .04 then return sample end
        -- Weighted least squares: p(t)-p(0) = velocity*t + .5*acceleration*t^2.
        -- Anchoring the fit at the current replicated position prevents intercept drift.
        local s2, s3, s4, y1, y2 = 0, 0, 0, zero, zero
        for _, point in ipairs(history) do
            local t = point.Time - now
            local weight = 1 / (1 + 8 * math.abs(t))
            local displacement = point.Position - position
            s2 += weight * t * t
            s3 += weight * t * t * t
            s4 += weight * t * t * t * t
            y1 += displacement * (weight * t)
            y2 += displacement * (weight * t * t)
        end
        local determinant = s2 * s4 - s3 * s3
        if determinant <= 1e-12 then return sample end
        local fittedVelocity = (y1 * s4 - y2 * s3) / determinant
        local acceleration = (y2 * s2 - y1 * s3) * (2 / determinant)
        if not vector(fittedVelocity) or not vector(acceleration) or fittedVelocity.Magnitude > 180
            or (fittedVelocity - velocity).Magnitude > 45 then return sample end
        sample.FittedVelocity = fittedVelocity * .65 + velocity * .35
        sample.Acceleration = limit(acceleration, 100)
        sample.Fitted = true
        return sample
    end
    function api:Forecast(sample, time, advanced)
        if not sample or not finite(time) or time < 0 or time > 1.2 then return end
        local v = advanced and sample.Fitted and sample.FittedVelocity or sample.Velocity
        local a = advanced and sample.Fitted and sample.Acceleration or zero
        if not vector(sample.Position) or not vector(v) or not vector(a) then return end
        local delta = v * time + a * (.5 * time * time)
        if not vector(delta) or delta.Magnitude > 180 * time + .01 then return end
        return sample.Position + delta
    end
    function api:Overlap(a, aSize, b, bSize)
        if not transform(a) or not transform(b) or not vector(aSize) or not vector(bSize) or math.min(aSize.X, aSize.Y, aSize.Z,
            bSize.X, bSize.Y, bSize.Z) <= 0 then return false end
        local axesA = {a.RightVector, a.UpVector, a.LookVector}
        local axesB = {b.RightVector, b.UpVector, b.LookVector}
        local halfA, halfB = aSize / 2, bSize / 2
        local sizesA, sizesB = {halfA.X, halfA.Y, halfA.Z}, {halfB.X, halfB.Y, halfB.Z}
        local delta, margin = b.Position - a.Position, math.huge
        local axes = {axesA[1], axesA[2], axesA[3], axesB[1], axesB[2], axesB[3]}
        for _, x in ipairs(axesA) do for _, y in ipairs(axesB) do axes[#axes + 1] = x:Cross(y) end end
        for _, candidate in ipairs(axes) do
            if candidate.Magnitude > 1e-5 then
                local axis = candidate.Unit
                local radiusA, radiusB = 0, 0
                for index = 1, 3 do
                    radiusA += sizesA[index] * math.abs(axesA[index]:Dot(axis))
                    radiusB += sizesB[index] * math.abs(axesB[index]:Dot(axis))
                end
                local penetration = radiusA + radiusB - math.abs(delta:Dot(axis))
                if penetration < .05 then return false end
                margin = math.min(margin, penetration)
            end
        end
        return true, margin
    end
    function api:Evaluate(args)
        if not transform(args.CFrame) then return end
        local contacts = args.Contacts
        if type(contacts) ~= "table" or #contacts == 0 or #contacts > 8 then return end
        local first, last = math.huge, 0
        for _, contact in ipairs(contacts) do
            if not finite(contact) or contact < 0 or contact > 1.2 then return end
            first, last = math.min(first, contact), math.max(last, contact)
        end
        local middle = (first + last) / 2
        local ownMid = self:Forecast(args.Own, middle, args.Advanced)
        local targetMid = self:Forecast(args.Target, middle, args.Advanced)
        if not ownMid or not targetMid then return end
        local facing = args.CFrame
        if args.AutoFace then
            local flat = Vector3.new(targetMid.X - ownMid.X, 0, targetMid.Z - ownMid.Z)
            if flat.Magnitude <= .01 then return end
            facing = CFrame.lookAt(args.Own.Position, args.Own.Position + flat.Unit)
        end
        local samples, worstMargin = {}, math.huge
        for _, contact in ipairs(contacts) do samples[#samples + 1] = contact end
        -- Inspect the interval too: a fast crossing between combo contact times must
        -- not make an uncertain private combo look like a guaranteed opportunity.
        for t = first, last, .04 do samples[#samples + 1] = t end
        for _, contact in ipairs(samples) do
            local ownPosition = self:Forecast(args.Own, contact, args.Advanced)
            local targetPosition = self:Forecast(args.Target, contact, args.Advanced)
            if not ownPosition or not targetPosition then return end
            if args.ClearPath and not args.ClearPath(ownPosition, targetPosition) then return end
            local attack = (facing + (ownPosition - args.Own.Position)) * CFrame.new(0, 1, -4)
            local delta, hit, bestMargin = targetPosition - args.Target.Position, false, 0
            for _, part in ipairs(args.Parts or {}) do
                local overlaps, margin = self:Overlap(attack, args.Size, part.CFrame + delta, part.Size)
                if overlaps then hit = true; bestMargin = math.max(bestMargin, margin) end
            end
            if not hit then return end
            worstMargin = math.min(worstMargin, bestMargin)
        end
        if not finite(worstMargin) then return end
        return {Facing = facing, ContactMs = middle * 1000, Margin = worstMargin,
            Score = (targetMid - ownMid).Magnitude + 1 / (worstMargin + .1),
            Fitted = args.Advanced and args.Own.Fitted and args.Target.Fitted or false}
    end
    function api:Clear()
        table.clear(histories)
    end
    return api
end
]====],
SkyCombat=[====[
-- Sky Fighters native fighting-style aura. Attack dimensions remain server controlled.
return function(mode, predictionFactory)
    assert(game.GameId == 8366716517, "Open Sky Fighters")
    local env = getgenv()
    -- Retire the previous enemy-body expander before accepting any mode.
    local retired = env.__ALLEN_SKY_hitboxes
    if type(retired) == "table" and type(retired.Destroy) == "function" then retired:Destroy() end
    if env.__ALLEN_SKY_hitboxes == retired then env.__ALLEN_SKY_hitboxes = nil end
    assert(mode == "aura", "Sky Fighters attack hitbox dimensions are controlled by the server")
    local Players = game:GetService("Players")
    local Run = game:GetService("RunService")
    local UIS = game:GetService("UserInputService")
    local RS = game:GetService("ReplicatedStorage")
    local LP = Players.LocalPlayer
    local key = "__ALLEN_SKY_aura"
    if env[key] and type(env[key].Destroy) == "function" then env[key]:Destroy() end
    local ranges = {
        AuraRadius = {10, 3, 30}, AttackIntervalMs = {250, 220, 2000}, AuraReactionMs = {5, 1, 100},
    }
    local booleans = {TeamCheck = true, LineOfSight = true, AutoFace = true,
        AutoTiming = false, AdvancedPrediction = true}
    local config = type(env.__ALLEN_SKY_COMBAT_CONFIG) == "table" and env.__ALLEN_SKY_COMBAT_CONFIG or {}
    config.HitboxSize, config.HitboxTransparency, config.HitboxRange = nil, nil, nil
    local function number(value)
        local n = tonumber(value)
        return n and n == n and n ~= math.huge and n ~= -math.huge and n or nil
    end
    for name, spec in pairs(ranges) do
        local value = number(config[name]) or spec[1]
        if name == "AuraReactionMs" then value = math.floor(value + .5) end
        config[name] = math.clamp(value, spec[2], spec[3])
    end
    for name, default in pairs(booleans) do if type(config[name]) ~= "boolean" then config[name] = default end end
    env.__ALLEN_SKY_COMBAT_CONFIG = config
    local state = {
        HubOnly = true, Enabled = false, Destroyed = false, Config = config,
        Status = "Off", Actions = 0, Targets = 0, Errors = 0,
    }
    local connections = {}
    local characterConnections, toolConnections = {}, {}
    local heartbeat, pendingRelease, facing
    local facingUntil = 0
    local nextAttack, elapsed = 0, 0
    local states, statesModule
    local predictor = type(predictionFactory) == "function" and predictionFactory() or nil
    local motionSamples = setmetatable({}, {__mode = "k"})
    local timingCache = {}
    local pingMs, nextPing, pingReady = 100, 0, false
    local stepping, generation, queuedGeneration = false, 0, nil
    local wake
    local function disconnectCharacter()
        for _, connection in ipairs(characterConnections) do connection:Disconnect() end
        table.clear(characterConnections)
        for tool, list in pairs(toolConnections) do
            for _, connection in ipairs(list) do connection:Disconnect() end
            toolConnections[tool] = nil
        end
    end
    local function clearPrediction()
        if predictor then predictor:Clear() end
        table.clear(motionSamples)
        for _, cache in pairs(timingCache) do
            for _, track in pairs(cache.Tracks) do pcall(track.Destroy, track) end
        end
        table.clear(timingCache)
        state.EstimatedContactMs, state.EstimatedLatencyMs, state.PredictionFitted = nil, nil, nil
    end
    local function disconnect()
        if heartbeat then heartbeat:Disconnect(); heartbeat = nil end
        disconnectCharacter()
        for _, connection in ipairs(connections) do connection:Disconnect() end
        table.clear(connections)
    end
    local function getStates()
        local modules = RS:FindFirstChild("Modules")
        local gameplay = modules and modules:FindFirstChild("Gameplay")
        local module = gameplay and gameplay:FindFirstChild("CharacterStateController")
        if not module then states, statesModule = nil, nil; return end
        if states and statesModule == module then return states end
        local ok, result = pcall(require, module)
        if ok and type(result) == "table" and type(result.HasAny) == "function" then
            states, statesModule = result, module
            return states
        end
    end
    local function live(character)
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if character and character.Parent and humanoid and humanoid.Health > 0
            and root and root:IsA("BasePart") and root.Parent then return humanoid, root end
    end
    local function eligible(player, native)
        if player == LP or player.Character == LP.Character then return end
        if config.TeamCheck and LP.Team and player.Team == LP.Team and not LP.Neutral and not player.Neutral then return end
        local character = player.Character
        local humanoid, root = live(character)
        if not root or character:FindFirstChildOfClass("ForceField")
            or native.HasAny(character, {"DamageImmune", "CombatDisabled", "Ragdolled", "CutsceneActive"}) then return end
        return character, humanoid, root
    end
    local function releasePending()
        local lease = pendingRelease
        if not lease then return true end
        if not lease.Event.Parent or not lease.Tool.Parent then pendingRelease = nil; return true end
        local ok, err = pcall(lease.Event.Fire, lease.Event)
        if ok then pendingRelease = nil else state.LastError = tostring(err) end
        return ok
    end
    local function restoreFacing()
        local lease = facing
        facing = nil
        facingUntil = 0
        if not lease or not lease.Root.Parent then return end
        -- Restore only an untouched facing lease. Never move a character back to an old position.
        local ok, current = pcall(function() return lease.Root.CFrame end)
        if ok and current == lease.Applied then pcall(function() lease.Root.CFrame = lease.Before end) end
    end
    local function cleanup()
        releasePending()
        pendingRelease = nil
        restoreFacing()
        state.Targets, state.Style = 0, nil
        clearPrediction()
    end
    local function ownBlocked(character, native)
        return UIS:GetFocusedTextBox() ~= nil
            or character:FindFirstChildOfClass("ForceField") ~= nil
            or character:GetAttribute("AbilityActivationLocked") == true
            or native.HasAny(character, {"CombatDisabled", "Busy", "Ragdolled", "Stunned", "Immobilized",
                "MovementInputDisabled", "CutsceneActive", "CameraControlDisabled"})
    end
    local function sight(character, root, otherCharacter, otherRoot)
        if not config.LineOfSight then return true end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {character, otherCharacter}
        return workspace:Raycast(root.Position, otherRoot.Position - root.Position, params) == nil
    end
    -- Sizes and offsets mirror the native server definitions; they are eligibility checks.
    local profiles = {
        Fists = {Power = "Fists", Move = "Fists", Size = Vector3.new(6, 6, 6)},
        Pole = {Power = "Pole", Move = "Pole", Size = Vector3.new(7.5, 6, 7.5)},
        Katana = {Power = "Styles", Move = "Katana", Size = Vector3.new(6, 6, 6)},
        Scythe = {Power = "Styles", Move = "Scythe", Size = Vector3.new(6, 6, 6)},
        Striker = {Power = "Styles", Move = "Striker", Size = Vector3.new(6, 6, 6), Legacy = true},
        Gun = {Power = "Styles", Move = "Gun", Size = Vector3.new(6, 6, 6)},
    }
    local offset = CFrame.new(0, 1, -4)
    local function definition(profile)
        local modules = RS:FindFirstChild("Modules")
        local gameplay = modules and modules:FindFirstChild("Gameplay")
        local powers = gameplay and gameplay:FindFirstChild("Powers")
        local power = powers and powers:FindFirstChild(profile.Power)
        local moves = power and power:FindFirstChild("Moves")
        local move = moves and moves:FindFirstChild(profile.Move)
        local activation = move and move:FindFirstChild("Activation")
        local template = move and move:FindFirstChild("Tool")
        if not activation or not activation:IsA("ModuleScript") or not template or not template:IsA("Tool") then return end
        if not profile.Legacy then
            local client, server = move:FindFirstChild("Client"), move:FindFirstChild("Server")
            if not client or not client:IsA("ModuleScript") or not server or not server:IsA("ModuleScript") then return end
        end
        return move
    end
    local function toolProfile(tool)
        if tool:GetAttribute("IsWeapon") == false then return end
        local powerId, moveId = tool:GetAttribute("PowerId"), tool:GetAttribute("MoveId")
        local profile
        if powerId == nil and moveId == nil then
            -- Older native tools have no metadata. Their names must still resolve to a real definition.
            profile = profiles[tool.Name]
        elseif type(powerId) == "string" and type(moveId) == "string" then
            local candidate = profiles[moveId]
            if candidate and candidate.Power == powerId and candidate.Move == moveId then profile = candidate end
        end
        if profile and definition(profile) then return profile end
    end
    local function overlaps(root, size, character)
        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances = {character}
        for _, part in ipairs(workspace:GetPartBoundsInBox(root.CFrame * offset, size, params)) do
            if part:IsDescendantOf(character) then return true end
        end
        return false
    end
    local function equipped(character)
        for _, tool in ipairs(character:GetChildren()) do
            if tool:IsA("Tool") then
                local profile = toolProfile(tool)
                local begin = tool:FindFirstChild("HotbarActivated")
                local finish = tool:FindFirstChild("HotbarDeactivated")
                if profile and begin and begin:IsA("BindableEvent") and finish and finish:IsA("BindableEvent") then
                    return tool, begin, finish, profile
                end
            end
        end
    end
    local timerContacts = {.3166666626930237, .28333333134651184, .38333332538604736}
    local bodyNames = {HumanoidRootPart = true, Head = true, Torso = true, UpperTorso = true, LowerTorso = true,
        ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true,
        LeftUpperArm = true, LeftLowerArm = true, LeftHand = true, RightUpperArm = true,
        RightLowerArm = true, RightHand = true, LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
        RightUpperLeg = true, RightLowerLeg = true, RightFoot = true}
    local function swingMultiplier(character, profile)
        if profile.Move == "Pole" then return 1 end
        local total, count = 0, 0
        for _, value in ipairs(character:GetChildren()) do
            if value.Name == "SwingSpeedMultiplier" and value:IsA("NumberValue") then
                local n = number(value.Value)
                if not n then return end
                total += n; count += 1
            end
        end
        local result = count > 0 and total / count or 1
        return profile.Legacy and result > 0 and result or not profile.Legacy and math.max(.1, result) or nil
    end
    local function updatePing(now)
        if now < nextPing then return end
        nextPing = now + .5
        local ok, value = pcall(function() return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() end)
        local measured = ok and number(value)
        local source = "Data Ping"
        local failure = ok and "Invalid Data Ping value" or tostring(value)
        if not measured or measured < 0 or measured > 1000 then
            local fallbackOK, oneWay = pcall(function() return LP:GetNetworkPing() end)
            oneWay = fallbackOK and number(oneWay)
            measured = oneWay and oneWay >= 0 and oneWay <= .5 and oneWay * 2000 or nil
            source = "Network ping estimate"
        end
        if measured then
            pingMs = pingReady and pingMs * .7 + measured * .3 or measured
            pingReady = true
            state.LatencySource = source
            if source == "Data Ping" then state.PingReadError = nil
            else state.PingReadError = failure:sub(1, 160) end
        else
            state.LatencySource = pingReady and "Last measured ping" or "Default estimate"
            state.PingReadError = failure:sub(1, 160)
        end
        state.PingMs = pingMs
    end
    local function contactEnvelope(character, profile, now)
        local multiplier = swingMultiplier(character, profile)
        if not multiplier then return nil, "Invalid native swing multiplier" end
        local contacts = {}
        if profile.Move == "Gun" or profile.Move == "Scythe" or profile.Move == "Katana" then
            -- These clients use a wall-clock timer. Visual animation multipliers
            -- on Gun/Scythe do not change the native Hit timer.
            for _, contact in ipairs(timerContacts) do contacts[#contacts + 1] = contact / (.8 * multiplier) end
        else
            local humanoid = character:FindFirstChildOfClass("Humanoid")
            local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
            local move = definition(profile)
            local assets = move and move:FindFirstChild("Assets")
            local animations = assets and assets:FindFirstChild("Animations")
            if not animator or not animations then return nil, "Waiting for native attack animations" end
            local cache = timingCache[profile.Move]
            if cache and (cache.Animator ~= animator or cache.Animations ~= animations) then
                for _, track in pairs(cache.Tracks) do pcall(track.Destroy, track) end
                timingCache[profile.Move] = nil; cache = nil
            end
            if not cache then
                cache = {Animator = animator, Animations = animations, Tracks = {}}
                timingCache[profile.Move] = cache
            end
            for index = 1, profile.Move == "Pole" and 2 or 3 do
                local track = cache.Tracks[index]
                if not track then
                    local animation = animations:FindFirstChild("M" .. index)
                    if not animation then return nil, "Native attack animation missing" end
                    local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
                    if not ok then return nil, "Native attack timing unavailable" end
                    track = loaded; cache.Tracks[index] = track
                end
                -- These owned query tracks never play. Wait for loading before
                -- deciding a missing marker should use Striker's native fallback.
                local ok, marker = pcall(track.GetTimeOfKeyframe, track, "Start")
                local contact = ok and number(marker)
                if not contact or contact <= 0 then
                    if profile.Legacy and track.Length > 0 then contact = timerContacts[index]
                    else return nil, "Loading native attack timing" end
                end
                local speed = profile.Move == "Pole" and multiplier or .8 * multiplier
                contacts[#contacts + 1] = contact / speed
            end
        end
        -- Server-confirmed styles travel Begin -> Start -> Hit. Legacy Striker
        -- activates on the server, where its marker/timer resolves contact. These are bounded latency
        -- estimates; the server's private hitbox lead is not reproduced here.
        local delay = math.min(.3, pingMs / 1000 * (profile.Legacy and .5 or 1.5))
        local uncertainty = math.min(.04, pingMs / 1000 * .2)
        local envelope = {}
        for _, contact in ipairs(contacts) do
            if contact + delay + uncertainty > 1.2 then return nil, "Native contact exceeds prediction horizon" end
            envelope[#envelope + 1] = math.max(0, contact + delay - uncertainty)
            envelope[#envelope + 1] = contact + delay + uncertainty
        end
        state.EstimatedLatencyMs = delay * 1000
        return envelope
    end
    local function predictedOpportunity(character, root, otherCharacter, otherRoot, profile, contacts)
        if not predictor or not motionSamples[root] or not motionSamples[otherRoot] then return end
        local parts = {}
        for _, part in ipairs(otherCharacter:GetChildren()) do
            if part:IsA("BasePart") and bodyNames[part.Name] and part.CanQuery ~= false then
                parts[#parts + 1] = {CFrame = part.CFrame, Size = part.Size}
                if #parts >= 21 then break end
            end
        end
        local clearPath
        if config.LineOfSight then
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = {character, otherCharacter}
            params.RespectCanCollide = true
            clearPath = function(ownPosition, targetPosition)
                local function clear(a, b)
                    return (b - a).Magnitude < .01 or workspace:Raycast(a, b - a, params) == nil
                end
                return clear(root.Position, ownPosition) and clear(otherRoot.Position, targetPosition)
                    and clear(ownPosition, targetPosition)
            end
        end
        return predictor:Evaluate({Own = motionSamples[root], Target = motionSamples[otherRoot],
            CFrame = root.CFrame, Size = profile.Size, Parts = parts, Contacts = contacts,
            AutoFace = config.AutoFace, Advanced = config.AdvancedPrediction, ClearPath = clearPath})
    end
    local function auraStep(now, character, root, native)
        if facingUntil > 0 and now >= facingUntil then restoreFacing() end
        local full = env.__ALLEN_MATCH_combat
        if full and full.Enabled and not full.Destroyed then
            releasePending(); restoreFacing(); state.Status = "Full Auto Combat controls attacks"; return
        end
        if ownBlocked(character, native) then
            releasePending()
            -- A normal post-activation Busy state must not undo the requested
            -- forecast facing before contact. Input focus and real interruptions
            -- release it immediately, as do stop/respawn/option changes.
            local interrupted = UIS:GetFocusedTextBox() ~= nil
                or native.HasAny(character, {"Ragdolled", "Stunned", "Immobilized", "CutsceneActive", "CameraControlDisabled"})
            if interrupted or not config.AutoTiming or now >= facingUntil then restoreFacing() end
            state.Status = "Waiting for native recovery / text input"; return
        end
        if not releasePending() then state.Status = "Waiting for native weapon release"; return end
        local tool, begin, finish, profile = equipped(character)
        state.Style = profile and profile.Move or nil
        if not tool then restoreFacing(); state.Status = "Equip a supported fighting style"; return end
        if not tool.Enabled or tool:GetAttribute("OnCooldown") == true or tool:GetAttribute("CombatRulesBlocked") == true then
            state.Status = "Waiting for native weapon cooldown"; return
        end
        if now < nextAttack then return end
        local contacts
        if config.AutoTiming then
            if not predictor then restoreFacing(); state.Status = "Prediction module unavailable"; return end
            local reason
            contacts, reason = contactEnvelope(character, profile, now)
            if not contacts then restoreFacing(); state.Status = reason; return end
        end
        local chosen, chosenCharacter, chosenRoot, best, chosenForecast
        local count = 0
        for _, player in ipairs(Players:GetPlayers()) do
            local otherCharacter, _, otherRoot = eligible(player, native)
            if otherRoot then
                local distance = (otherRoot.Position - root.Position).Magnitude
                if distance <= config.AuraRadius and sight(character, root, otherCharacter, otherRoot) then
                    count += 1
                    local forecast = config.AutoTiming and predictedOpportunity(character, root, otherCharacter, otherRoot, profile, contacts)
                    local score = forecast and forecast.Score or distance
                    if (not config.AutoTiming or forecast) and (not best or score < best) then
                        chosen, chosenCharacter, chosenRoot, best = player, otherCharacter, otherRoot, score
                        chosenForecast = forecast
                    end
                end
            end
        end
        state.Targets = count
        if not chosenRoot then
            restoreFacing(); state.EstimatedContactMs, state.PredictionFitted = nil, nil
            state.Status = config.AutoTiming and count > 0 and "Waiting for predicted attack contact" or "Waiting for nearby opponents"
            return
        end
        local before = root.CFrame
        if config.AutoFace then
            local flat = chosenForecast and chosenForecast.Facing.LookVector
                or Vector3.new(chosenRoot.Position.X - root.Position.X, 0, chosenRoot.Position.Z - root.Position.Z)
            if flat.Magnitude > .01 then
                local applied = CFrame.lookAt(root.Position, root.Position + flat.Unit)
                if not facing or facing.Root ~= root or before ~= facing.Applied then
                    facing = {Root = root, Before = before, Applied = applied}
                else facing.Applied = applied end
                root.CFrame = applied
            end
        end
        -- Radius is a target filter; native frontal overlap and server hit validation still apply.
        if not config.AutoTiming and not overlaps(root, profile.Size, chosenCharacter) then
            restoreFacing(); state.Status = "Target outside native weapon box"; return
        end
        if tool.Parent ~= character or not live(chosenCharacter) or ownBlocked(character, native)
            or tool:GetAttribute("OnCooldown") == true or tool:GetAttribute("CombatRulesBlocked") == true
            or not tool.Enabled or not sight(character, root, chosenCharacter, chosenRoot) then
            restoreFacing(); state.Status = "Attack conditions changed"; return
        end
        if config.AutoTiming then
            chosenForecast = predictedOpportunity(character, root, chosenCharacter, chosenRoot, profile, contacts)
            if not chosenForecast then restoreFacing(); state.Status = "Predicted contact changed"; return end
            state.EstimatedContactMs, state.PredictionFitted = chosenForecast.ContactMs, chosenForecast.Fitted
        end
        nextAttack = now + config.AttackIntervalMs / 1000
        if config.AutoTiming and facing then
            local last = 0
            for _, contact in ipairs(contacts) do last = math.max(last, contact) end
            facingUntil = now + last
        end
        pendingRelease = {Tool = tool, Event = finish}
        local ok, err = pcall(begin.Fire, begin)
        local released = releasePending()
        if not ok then restoreFacing(); error(err, 0) end
        if not released then error(state.LastError or "Native weapon release failed", 0) end
        state.Actions += 1
        state.Status = profile.Move .. (config.AutoTiming and " predicted attack · " or " attack requested · ") .. chosen.Name
    end
    function state:SetOption(name, value)
        local spec = ranges[name]
        if spec then
            local n = number(value)
            if not n then return false, "Expected a finite number" end
            config[name] = math.clamp(n, spec[2], spec[3])
            if name == "AuraReactionMs" then config[name] = math.floor(config[name] + .5) end
        elseif booleans[name] ~= nil then
            if type(value) ~= "boolean" then return false, "Expected a boolean" end
            config[name] = value
            if name == "AutoFace" and not value and mode == "aura" then restoreFacing() end
            if name == "AutoTiming" or name == "AdvancedPrediction" then clearPrediction(); restoreFacing() end
        else return false, "Unknown Sky Fighters option" end
        return true
    end
    local function stepBody(now)
        local native = getStates()
        local character = LP.Character
        local _, root = live(character)
        if not native or not root then
            cleanup(); state.Status = not native and "Waiting for native combat state" or "Waiting for character"; return
        end
        now = now or os.clock()
        updatePing(now)
        if config.AutoTiming and predictor then
            table.clear(motionSamples)
            motionSamples[root] = predictor:Observe(root, now)
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= LP then
                    local _, otherRoot = live(player.Character)
                    if otherRoot and (otherRoot.Position - root.Position).Magnitude <= config.AuraRadius + 8 then
                        motionSamples[otherRoot] = predictor:Observe(otherRoot, now)
                    end
                end
            end
        end
        auraStep(now, character, root, native)
    end
    function state:Step(now)
        if not self.Enabled or self.Destroyed or stepping then return end
        stepping = true
        local ok, err = xpcall(function() stepBody(now) end, debug.traceback)
        stepping = false
        if not ok then error(err, 0) end
    end
    local function safeStep(now)
        local ok, err = xpcall(function() state:Step(now) end, debug.traceback)
        if not ok then
            state.Errors += 1
            state.LastError = tostring(err)
            state:SetEnabled(false)
            state.Status = "Stopped · " .. tostring(err):sub(1, 120)
        end
    end
    wake = function()
        if not state.Enabled or state.Destroyed or queuedGeneration == generation then return end
        local current = generation
        queuedGeneration = current
        task.defer(function()
            if generation ~= current then return end
            queuedGeneration = nil
            if state.Enabled and not state.Destroyed then safeStep(os.clock()) end
        end)
    end
    local function bindCharacter(character)
        disconnectCharacter()
        if not character then return end
        local function connect(signal, list)
            if signal and type(signal.Connect) == "function" then list[#list + 1] = signal:Connect(wake) end
        end
        local function watchTool(tool)
            if not tool:IsA("Tool") or toolConnections[tool] then return end
            local list = {}
            toolConnections[tool] = list
            connect(tool:GetPropertyChangedSignal("Enabled"), list)
            if type(tool.GetAttributeChangedSignal) == "function" then
                for _, name in ipairs({"OnCooldown", "CombatRulesBlocked", "PowerId", "MoveId"}) do
                    connect(tool:GetAttributeChangedSignal(name), list)
                end
            end
            for _, name in ipairs({"HotbarActivated", "HotbarDeactivated"}) do
                local event = tool:FindFirstChild(name)
                if event and event:IsA("BindableEvent") then connect(event.Event, list) end
            end
        end
        local function childAdded(child)
            watchTool(child)
            if child.Name == "States" then
                connect(child.ChildAdded, characterConnections)
                connect(child.ChildRemoved, characterConnections)
                connect(child.DescendantAdded, characterConnections)
                connect(child.DescendantRemoving, characterConnections)
            end
            wake()
        end
        characterConnections[#characterConnections + 1] = character.ChildAdded:Connect(childAdded)
        characterConnections[#characterConnections + 1] = character.ChildRemoved:Connect(function(child)
            local list = toolConnections[child]
            if list then for _, connection in ipairs(list) do connection:Disconnect() end; toolConnections[child] = nil end
            wake()
        end)
        connect(character.AttributeChanged, characterConnections)
        for _, child in ipairs(character:GetChildren()) do childAdded(child) end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if humanoid then connect(humanoid.HealthChanged, characterConnections); connect(humanoid.Died, characterConnections) end
    end
    function state:SetEnabled(enabled)
        generation += 1
        queuedGeneration = nil
        self.Enabled = false
        disconnect()
        cleanup()
        elapsed, nextAttack, nextPing = 0, 0, 0
        if enabled ~= true or self.Destroyed then self.Status = "Off"; return end
        self.Enabled, self.Status = true, "Starting " .. mode
        local function characterChanged(character)
            cleanup()
            nextAttack = 0
            bindCharacter(character)
            wake()
        end
        connections[#connections + 1] = LP.CharacterAdded:Connect(characterChanged)
        connections[#connections + 1] = LP.CharacterRemoving:Connect(function()
            cleanup(); disconnectCharacter(); nextAttack = 0
        end)
        bindCharacter(LP.Character)
        heartbeat = Run.Heartbeat:Connect(function(dt)
            elapsed += dt
            if elapsed < config.AuraReactionMs / 1000 then return end
            elapsed = 0
            safeStep(os.clock())
        end)
    end
    function state:GetSnapshot()
        return {Enabled = self.Enabled, Status = self.Status, Actions = self.Actions, Targets = self.Targets,
            Style = self.Style, LastError = self.LastError, Errors = self.Errors,
            AutoTiming = config.AutoTiming, AdvancedPrediction = config.AdvancedPrediction,
            AuraReactionMs = config.AuraReactionMs, PingMs = self.PingMs,
            LatencySource = self.LatencySource, PingReadError = self.PingReadError,
            EstimatedContactMs = self.EstimatedContactMs, EstimatedLatencyMs = self.EstimatedLatencyMs,
            PredictionFitted = self.PredictionFitted}
    end
    function state:Destroy()
        if self.Destroyed then return end
        self:SetEnabled(false)
        self.Destroyed = true
        if env[key] == self then env[key] = nil end
    end
    env[key] = state
    return state
end
]====],
SkyDodgeControls=[====[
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
]====],
SkyCombatControls=[====[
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
]====],
SkyPowerThreats=[====[
-- Native pre-impact packets only. This module observes effects; it never sends combat remotes.
-- Supported: RulersHand/RulersAuthority throws, RefractionBeam windup, paired MagmaLeap warnings.
-- Unowned MoltenHurl visuals and post-hit/cosmetic effects are deliberately not predictors.
return function(ctx)
    local Players, LP = ctx.Players, ctx.LocalPlayer
    local RS, W = ctx.ReplicatedStorage, ctx.Workspace
    local now = ctx.Now or os.clock
    local records, seen, connections = {}, {}, {}
    local pendingRing, destroyed = nil, false
    local controller = {}

    local function child(parent, name)
        return parent and parent:FindFirstChild(name)
    end
    local gameplay = child(child(RS, "Modules"), "Gameplay")
    local powers = child(gameplay, "Powers")
    local function definition(name)
        local source = child(child(powers, name), "Definition")
        if source then
            local ok, value = pcall(require, source)
            if ok and type(value) == "table" then return value end
        end
        return {}
    end
    local prism, magma, shadow = definition("PrismWarden"), definition("Magmaborn"), definition("ShadowMonarch")
    local beam, leap = prism.Beam, magma.Leap

    local function finite(number)
        return type(number) == "number" and number == number and math.abs(number) < math.huge
    end
    local function vector(value)
        return typeof(value) == "Vector3" and finite(value.X) and finite(value.Y) and finite(value.Z)
            and math.abs(value.X) < 1e6 and math.abs(value.Y) < 1e6 and math.abs(value.Z) < 1e6
    end
    local function impactTime(at, duration)
        -- Beam/Magma packets have no server timestamp. Correct their receipt time
        -- with the measured one-way estimate; Ruler throws use native LaunchTime.
        local inbound = 0
        if ctx.IncomingDelay then
            local ok, value = pcall(ctx.IncomingDelay)
            if ok and finite(value) then inbound = math.clamp(value, 0, .25) end
        end
        return at + duration - inbound
    end
    local function rootOf(character)
        if typeof(character) ~= "Instance" or not character:IsA("Model") or not character:IsDescendantOf(W) then return end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        local root = character:FindFirstChild("HumanoidRootPart")
        if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then return root end
    end
    local function canAffect(owner, target)
        if not owner or not target or owner == target then return false end
        local sourcePlayer, targetPlayer = Players:GetPlayerFromCharacter(owner), Players:GetPlayerFromCharacter(target)
        if sourcePlayer and targetPlayer and sourcePlayer.Team ~= nil and sourcePlayer.Team == targetPlayer.Team
            and not sourcePlayer.Neutral and not targetPlayer.Neutral then return false end
        if ctx.CanAffectTarget then
            local ok, allowed = pcall(ctx.CanAffectTarget, owner, target)
            if not ok or allowed ~= true then return false end
        end
        return true
    end
    local function sourceRoot(owner)
        local root = rootOf(owner)
        if not root or owner == LP.Character or not canAffect(owner, LP.Character) then return end
        return root
    end
    local function interrupted(owner, flying)
        if not ctx.States or type(ctx.States.HasAny) ~= "function" then return false end
        local states = flying and {"Ragdolled", "Stunned"}
            or {"CombatDisabled", "Ragdolled", "Stunned", "Immobilized", "MovementInputDisabled"}
        local ok, blocked = pcall(ctx.States.HasAny, owner, states)
        return not ok or blocked == true
    end
    local function velocity(root)
        local value = root.AssemblyLinearVelocity
        return vector(value) and value.Magnitude <= 180 and value or Vector3.zero
    end
    local function characterOf(part)
        local model = part:FindFirstAncestorOfClass("Model")
        while model and not model:FindFirstChildOfClass("Humanoid") do
            model = model.Parent and model.Parent:FindFirstAncestorOfClass("Model")
        end
        return model
    end
    local function params(excluded, respect)
        local result = RaycastParams.new()
        result.FilterType = Enum.RaycastFilterType.Exclude
        result.FilterDescendantsInstances = excluded
        result.RespectCanCollide = respect
        return result
    end
    local function worldRay(origin, direction, owner)
        local excluded = {owner}
        local options = params(excluded, true)
        -- Native Beam excludes every humanoid model, including NPCs.
        for _ = 1, 24 do
            options.FilterDescendantsInstances = excluded
            local hit = W:Raycast(origin, direction, options)
            if not hit then return end
            local model = characterOf(hit.Instance)
            if not model then return hit end
            table.insert(excluded, model)
        end
        return false -- A crowded ambiguous ray does not prove an incoming hit.
    end
    local function sweep(origin, direction, radius, owner)
        if direction.Magnitude < .01 then return end
        local excluded, options = {owner}, params({owner}, false)
        -- Matches RulersHand's eight-pass native sphere sweep.
        for _ = 1, 8 do
            options.FilterDescendantsInstances = excluded
            local hit = W:Spherecast(origin, radius, direction, options)
            if not hit then return end
            local model = characterOf(hit.Instance)
            if model then
                if rootOf(model) and canAffect(owner, model) then return hit, model end
                table.insert(excluded, model)
            elseif hit.Instance.CanCollide and hit.Instance.Transparency < 1 then
                return hit
            else
                table.insert(excluded, hit.Instance)
            end
        end
        return false
    end
    local function overlap(cf, size)
        local options = OverlapParams.new()
        options.FilterType = Enum.RaycastFilterType.Include
        options.FilterDescendantsInstances = {LP.Character}
        return #W:GetPartBoundsInBox(cf, size, options) > 0
    end
    local function add(record)
        if #records >= 64 then table.remove(records, 1).Closed = true end
        record.Used, record.ItemAttempted, record.ItemAttempts, record.RetryAt = false, false, 0, 0
        records[#records + 1] = record
        if ctx.OnThreat then pcall(ctx.OnThreat) end
        return record
    end
    local function close(kind, owner)
        for _, record in ipairs(records) do
            if record.Kind == kind and record.Character == owner then record.Closed = true end
        end
    end

    local function receive(packet)
        if destroyed or type(packet) ~= "table" then pendingRing = nil; return end
        local at = now()
        local ring = pendingRing
        pendingRing = nil
        local power, effect = packet.PowerId, packet.EffectName
        if power == "Magmaborn" and effect == "LandingRing" and leap and vector(packet.Position)
            and finite(packet.FillTime) and math.abs(packet.FillTime - (leap.LaunchDelay + leap.FlightTime + .1)) < .05
            and finite(packet.Radius) and math.abs(packet.Radius - leap.ImpactRadius) < .05 then
            pendingRing = {Position = packet.Position, At = at, Duration = packet.FillTime}
        elseif power == "Magmaborn" and effect == "LimbTrails" and ring and at - ring.At <= .15
            and sourceRoot(packet.Target) and vector(packet.Origin)
            and finite(packet.Duration) and math.abs(packet.Duration - leap.FlightTime) < .05
            and finite(packet.Delay) and math.abs(packet.Delay - leap.LaunchDelay) < .05 then
            -- Server emits LandingRing then LimbTrails consecutively without yielding.
            -- Any intervening packet discards the unowned ring rather than guessing an owner.
            close("MagmaLeap", packet.Target)
            local impact = impactTime(ring.At, ring.Duration)
            add({Kind = "MagmaLeap", Power = power, Move = "MagmaLeap", Character = packet.Target,
                At = ring.At, ImpactAt = impact, Position = ring.Position,
                Expires = impact, Evidence = "Incoming Magma Leap"})
        elseif power == "Magmaborn" and effect == "LeapLand" then
            close("MagmaLeap", packet.Caster)
        elseif power == "PrismWarden" and effect == "BeamWindup" and beam and sourceRoot(packet.Target)
            and finite(packet.Duration) and math.abs(packet.Duration - beam.Windup) < .05
            and finite(packet.Charges) and packet.Charges % 1 == 0 and beam.Width[packet.Charges + 1] then
            close("RefractionBeam", packet.Target)
            local impact = impactTime(at, packet.Duration)
            add({Kind = "RefractionBeam", Power = power, Move = "RefractionBeam", Character = packet.Target,
                At = at, ImpactAt = impact, Expires = impact,
                Width = beam.Width[packet.Charges + 1], Evidence = "Incoming Refraction Beam"})
        elseif power == "PrismWarden" and effect == "Beam" then
            close("RefractionBeam", packet.Caster)
        elseif power == "ShadowMonarch" and (effect == "RulerRocks" or effect == "VoidDaggers") then
            if packet.Phase == "Shatter" or packet.Phase == "Drop" then
                for _, record in ipairs(records) do
                    if record.Kind == "RulersHand" and record.Id == packet.Id and record.Effect == effect
                        and (packet.Phase == "Shatter" and record.Index == packet.Index
                            or packet.Phase == "Drop" and finite(packet.From) and record.Index >= packet.From) then
                        record.Closed = true
                    end
                end
            elseif packet.Phase == "Throw" and type(packet.Id) == "string" and #packet.Id <= 128
                and finite(packet.Index) and packet.Index % 1 == 0 and sourceRoot(packet.Caster)
                and vector(packet.Start) and vector(packet.Direction) and math.abs(packet.Direction.Magnitude - 1) < .02
                and finite(packet.LaunchTime) then
                local config = effect == "VoidDaggers" and shadow.RulersAuthority or shadow.RulersHand
                local serverNow = W:GetServerTimeNow()
                if config and config.Offsets and packet.Index >= 1 and packet.Index <= #config.Offsets
                    and serverNow >= packet.LaunchTime - .05 and serverNow - packet.LaunchTime < config.Range / config.Speed then
                    local key = effect .. ":" .. packet.Id .. ":" .. packet.Index
                    if not seen[key] then
                        seen[key] = at + 2
                        local final = effect == "VoidDaggers" and packet.Index == #config.Offsets
                        add({Kind = "RulersHand", Power = power, Move = "RulersHand", Character = packet.Caster,
                            Id = packet.Id, Index = packet.Index, Effect = effect, At = at, Start = packet.Start,
                            Direction = packet.Direction, LaunchTime = packet.LaunchTime,
                            Speed = config.Speed, Lifetime = config.Range / config.Speed,
                            Radius = final and config.Final.HitRadius or config.HitRadius,
                            Expires = at + config.Range / config.Speed, Evidence = final and "Incoming final Void Dagger"
                                or effect == "VoidDaggers" and "Incoming Void Dagger" or "Incoming Ruler Rock"})
                    end
                end
            end
        end
    end

    local function prediction(record, root, ownerRoot, at, lead)
        if record.Kind == "RulersHand" then
            local elapsed = W:GetServerTimeNow() - record.LaunchTime
            if elapsed < 0 or elapsed >= record.Lifetime then return end
            local direction = record.Direction * record.Speed
            local position = record.Start + direction * elapsed
            -- Backdated throws may already have hit a wall/player before reaching this client.
            if elapsed > .002 and sweep(record.Start, position - record.Start, record.Radius, record.Character) ~= nil then return end
            local horizon = math.min(lead, record.Lifetime - elapsed)
            local relative = direction - velocity(root)
            if relative.Magnitude < .01 then return end
            local options = RaycastParams.new()
            options.FilterType = Enum.RaycastFilterType.Include
            options.FilterDescendantsInstances = {LP.Character}
            local hit = W:Spherecast(position, record.Radius, relative * horizon, options)
            if not hit then return end
            local eta = hit.Distance / relative.Magnitude
            if eta < 0 or eta > horizon then return end
            local obstruction, target = sweep(position, direction * eta, record.Radius, record.Character)
            if obstruction == false or obstruction and target ~= LP.Character then return end
            return eta
        end
        local eta = record.ImpactAt - at
        if eta < 0 or eta > lead then return end
        if record.Kind == "MagmaLeap" then
            if interrupted(record.Character, true) then return end
            local ownerPosition = ownerRoot.Position + velocity(ownerRoot) * eta
            local ownerOffset = ownerPosition - record.Position
            if Vector3.new(ownerOffset.X, 0, ownerOffset.Z).Magnitude > leap.LandTolerance then return end
            local offset = root.Position + velocity(root) * eta - record.Position
            if math.abs(offset.Y) <= 8 and Vector3.new(offset.X, 0, offset.Z).Magnitude <= leap.ImpactRadius then return eta end
        elseif record.Kind == "RefractionBeam" then
            if interrupted(record.Character, false) then return end
            local look = ownerRoot.CFrame.LookVector
            local flat = Vector3.new(look.X, 0, look.Z)
            if flat.Magnitude < .01 then return end
            flat = flat.Unit
            local origin = ownerRoot.Position + velocity(ownerRoot) * eta + Vector3.new(0, 1, 0)
            local hit = worldRay(origin, flat * beam.Length, record.Character)
            if hit == false then return end
            local length = hit and (hit.Position - origin).Magnitude or beam.Length
            if length < .01 then return end
            local cf = CFrame.lookAt(origin, origin + flat) * CFrame.new(0, 0, -length / 2)
            cf = cf - velocity(root) * eta
            if overlap(cf, Vector3.new(record.Width, beam.Height, length)) then return eta end
        end
    end

    function controller:Select(root, at, lead)
        if destroyed or not root or not LP.Character or not finite(lead) or lead <= 0 then return end
        lead = math.min(lead, .6) -- Native Flowstate protection window is .7 seconds.
        local selected, selectedRoot, bestEta
        for index = #records, 1, -1 do
            local record = records[index]
            local ownerRoot = sourceRoot(record.Character)
            if record.Closed or at > record.Expires or not ownerRoot then
                table.remove(records, index)
            elseif not record.Used and not record.ItemAttempted and (record.ItemAttempts or 0) < 2
                and at >= (record.RetryAt or 0) and (not ctx.Eligible or ctx.Eligible(record, at)) then
                local eta = prediction(record, root, ownerRoot, at, lead)
                if eta and (not bestEta or eta < bestEta) then selected, selectedRoot, bestEta = record, ownerRoot, eta end
            end
        end
        for key, expires in pairs(seen) do if at > expires then seen[key] = nil end end
        return selected, selectedRoot, bestEta
    end
    function controller:Destroy()
        if destroyed then return end
        destroyed, pendingRing = true, nil
        for _, connection in ipairs(connections) do connection:Disconnect() end
        table.clear(connections)
        table.clear(records)
        table.clear(seen)
    end
    local camera = child(child(child(RS, "Remotes"), "Gameplay"), "Camera")
    local replication = child(camera, "EffectReplication")
    if replication and replication:IsA("RemoteEvent") then
        connections[#connections + 1] = replication.OnClientEvent:Connect(receive)
    end
    return controller
end
]====],
Match=[====[
return function(MATCH_MODE_LITERAL, powerFactory)
assert(game.GameId == 8366716517, "Open Sky Fighters")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local env = getgenv()
local config = type(env.__ALLEN_SKY_COMBAT_CONFIG) == "table" and env.__ALLEN_SKY_COMBAT_CONFIG or {}
local function reactionMs(value)
    local number = tonumber(value)
    if not number or number ~= number or number == math.huge or number == -math.huge then return end
    return math.floor(math.clamp(number, 1, 100) + .5)
end
config.DodgeReactionMs = reactionMs(config.DodgeReactionMs) or 5
env.__ALLEN_SKY_COMBAT_CONFIG = config
local gameplay = RS.Modules.Gameplay
local MODE = MATCH_MODE_LITERAL
local States
if MODE == "combat" or MODE == "dodge" or MODE == "dodgeitem" then
    local controller = gameplay:FindFirstChild("CharacterStateController")
    assert(controller, "Join a Sky Fighters combat round to use this feature")
    States = require(controller)
end
local key = "__ALLEN_MATCH_" .. MODE
if env[key] then env[key]:Destroy() end
local S = {HubOnly = true, Enabled = false, Destroyed = false, Status = "Off", Actions = 0, Generation = 0, QTEEnabled = true, ItemDodgeEnabled = true, Config = config}
S.DodgeRevision = 4
local connections, markers, watches, threats, threatPlayers = {}, {}, {}, {}, {}
local folder, dashHandler, powerThreats
local nextScan, nextAction, nextSlow, nextProfileScan = 0, 0, 0, 0
local lastDodgeCheck
local rewardBusy = false
local qteCallbacks = {}
local attemptedQtes = setmetatable({}, {__mode = "k"})
local ThreatPolicy = (function()
local Policy = {}
-- Revision 4: native Gun Client/Server uses the same validated 6-stud M1 box.
-- Gun and Scythe schedule Hit with timers; their animation multipliers scale contact.
function Policy.PredictAnimation(kind)
    return kind == "Fists" or kind == "Pole" or kind == "Katana"
        or kind == "Scythe" or kind == "Striker" or kind == "Gun"
end
function Policy.WithinContactWindow(candidate, lead)
    return candidate >= -.06 and candidate <= lead
end
function Policy.Eligible(record, now)
    return not record.Used and not record.ItemAttempted
        and (record.ItemAttempts or 0) < 2 and now >= (record.RetryAt or 0)
end
function Policy.ReportFresh(record, now)
    return record.Reported ~= nil and now - record.Reported.At >= 0 and now - record.Reported.At <= .12
end
function Policy.Contact(kind, index)
    local times = {.3166666626930237, .28333333134651184, .38333332538604736}
    if kind == "Katana" then return times[index] end
    if kind == "Scythe" and times[index] then return times[index] * 1.3 end
    if kind == "Gun" and times[index] then return times[index] * ({1.5, 2.15, 1.8})[index] end
end
function Policy.TrackContact(track, kind, fallback)
    if kind ~= "Gun" and kind ~= "Scythe" then
        local ok, marker = pcall(track.GetTimeOfKeyframe, track, "Start")
        if ok and type(marker) == "number" and marker > 0 and marker < 1 then
            return marker, true
        end
    end
    return fallback or .16, false
end
return Policy

end)()
local attackIds = {}
local attackProfiles = {}
local observeSwing
local wakeItemDodge
local hitboxSizes = {Fists = Vector3.new(6, 6, 6), Pole = Vector3.new(7.5, 6, 7.5),
    Katana = Vector3.new(6, 6, 6), Scythe = Vector3.new(6, 6, 6),
    Striker = Vector3.new(6, 6, 6), Gun = Vector3.new(6, 6, 6)}
local hitboxOffset = CFrame.new(0, 1, -4)

local function overlapsCharacter(cf, size, character)
    if not character or not character.Parent then return false end
    local params = OverlapParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = {character}
    for _, part in ipairs(workspace:GetPartBoundsInBox(cf, size, params)) do
        if part:FindFirstAncestorOfClass("Model") == character then return true end
    end
    return false
end

local function nativeDefinition(profile)
    local powers = gameplay:FindFirstChild("Powers")
    local power = powers and powers:FindFirstChild(profile.Power)
    local moves = power and power:FindFirstChild("Moves")
    local move = moves and moves:FindFirstChild(profile.Move)
    local activation = move and move:FindFirstChild("Activation")
    local template = move and move:FindFirstChild("Tool")
    if not activation or not activation:IsA("ModuleScript") or not template or not template:IsA("Tool") then return end
    if profile.Kind ~= "Striker" then
        local client, server = move:FindFirstChild("Client"), move:FindFirstChild("Server")
        if not client or not client:IsA("ModuleScript") or not server or not server:IsA("ModuleScript") then return end
    end
    return move
end
for _, profile in ipairs({
    {Power = "Fists", Move = "Fists", Kind = "Fists"},
    {Power = "Pole", Move = "Pole", Kind = "Pole"},
    {Power = "Styles", Move = "Katana", Kind = "Katana"},
    {Power = "Styles", Move = "Scythe", Kind = "Scythe"},
    {Power = "Styles", Move = "Striker", Kind = "Striker"},
    {Power = "Styles", Move = "Gun", Kind = "Gun"}
}) do
    local move = nativeDefinition(profile)
    local assets = move and move:FindFirstChild("Assets")
    local animations = assets and assets:FindFirstChild("Animations")
    if animations then
        attackProfiles[profile.Kind] = profile
        for _, animation in ipairs(animations:GetChildren()) do
            if animation:IsA("Animation") and animation.Name:match("^M%d+$") then
                local id = animation.AnimationId:match("%d+")
                if id then
                    local index = tonumber(animation.Name:match("%d+"))
                    local candidates = attackIds[id] or {}
                    attackIds[id] = candidates
                    local duplicate = false
                    for _, candidate in ipairs(candidates) do
                        if candidate.Profile == profile and candidate.Index == index then duplicate = true; break end
                    end
                    if not duplicate then
                        candidates[#candidates + 1] = {Profile = profile, Index = index,
                            Contact = ThreatPolicy.Contact(profile.Kind, index)}
                    end
                end
            end
        end
    end
end

local function equippedAttackProfile(character)
    local selected, hasTool
    for _, tool in ipairs(character:GetChildren()) do
        if tool:IsA("Tool") then
            hasTool = true
            local powerId, moveId = tool:GetAttribute("PowerId"), tool:GetAttribute("MoveId")
            local profile
            if powerId == nil and moveId == nil then
                profile = attackProfiles[tool.Name]
            elseif type(powerId) == "string" and type(moveId) == "string" then
                local candidate = attackProfiles[moveId]
                if candidate and candidate.Power == powerId and candidate.Move == moveId then profile = candidate end
            end
            if tool:GetAttribute("IsWeapon") == false then profile = nil end
            if profile and nativeDefinition(profile) then
                if selected and selected ~= profile then return nil, true end
                selected = profile
            end
        end
    end
    return selected, hasTool
end

local function resolveAttackProfile(character, id)
    local candidates = attackIds[id]
    if not candidates then return end
    local equipped, hasTool = equippedAttackProfile(character)
    local selected
    for _, candidate in ipairs(candidates) do
        if (equipped and candidate.Profile == equipped) or (not hasTool and #candidates == 1) then
            -- One ID can be reused by several styles or combo slots. Never let
            -- the last scanned style silently replace another style's timing.
            if selected then return end
            selected = candidate
        end
    end
    return selected
end

local function live(character)
    local h = character and character:FindFirstChildOfClass("Humanoid")
    local r = character and character:FindFirstChild("HumanoidRootPart")
    if character and character.Parent and h and h.Health > 0 and r then return h, r end
end

local function dodgeBlockReason(character)
    if UIS:GetFocusedTextBox() then return "Chat / text input focused" end
    if character:GetAttribute("AbilityActivationLocked") == true then return "Ability activation locked" end
    for _, state in ipairs({"Ragdolled", "Stunned", "Immobilized", "CombatDisabled", "MovementInputDisabled", "Busy"}) do
        if States.HasAny(character, {state}) then return "Native state: " .. state end
    end
end

local function blocked(character)
    return UIS:GetFocusedTextBox() ~= nil or character:GetAttribute("AbilityActivationLocked") == true
        or States.HasAny(character, {"CombatDisabled", "Busy", "Ragdolled", "Stunned", "Immobilized", "MovementInputDisabled"})
end

local function prepareVisuals()
    if MODE ~= "esp" then return end
    folder = Instance.new("Folder")
    folder.Name = "AllenSkyESP"
    folder.Parent = workspace
end

local function status(text)
    S.Status = text
end

local function nativeDash()
    local buttons = LP.PlayerGui:FindFirstChild("MobileButtons")
    buttons = buttons and buttons:FindFirstChild("Main")
    local button = buttons and buttons:FindFirstChild("Dash")
    if not button then return end
    local found
    for _, c in ipairs(getconnections(button.MouseButton1Click)) do
        local fn = c.Function
        if type(fn) == "function" then
            local source = getfenv(fn).script
            if source and source.Name == "DashSetup" and debug.info(fn, "n") == "dash" then
                assert(not found, "Multiple native dash handlers")
                found = fn
            end
        end
    end
    return found
end

local function scanThreats()
    if not S.Enabled or S.Destroyed then return end
    local present = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LP then
            local character = player.Character
            local h = live(character)
            local animator = h and h:FindFirstChildOfClass("Animator")
            if animator then
                present[player] = animator
                if not watches[player] or watches[player].Animator ~= animator then
                    if watches[player] then watches[player].Connection:Disconnect() end
                    local generation = S.Generation
                    local function observeTrack(track)
                        local watcher = watches[player]
                        if not S.Enabled or S.Destroyed or S.Generation ~= generation or player.Character ~= character
                            or not watcher or watcher.Animator ~= animator then return end
                        local id = track.Animation and track.Animation.AnimationId:match("%d+")
                        local candidate = resolveAttackProfile(character, id)
                        if candidate then
                            local kind = candidate.Profile.Kind
                            local contact, verified = ThreatPolicy.TrackContact(track, kind, candidate.Contact)
                            local threat = {Track = track, Character = character, Kind = kind, Used = false,
                                At = os.clock(), Contact = contact, ContactVerified = verified,
                                FallbackContact = candidate.Contact, AttackIndex = candidate.Index}
                            threats[player] = threat
                            if observeSwing then observeSwing(player, threat) end
                            if wakeItemDodge then wakeItemDodge() end
                        end
                    end
                    watches[player] = {Animator = animator, Connection = animator.AnimationPlayed:Connect(observeTrack)}
                    for _, track in ipairs(animator:GetPlayingAnimationTracks()) do observeTrack(track) end
                end
            end
        end
    end
    for player, w in pairs(watches) do
        if present[player] ~= w.Animator then
            w.Connection:Disconnect()
            watches[player], threats[player] = nil, nil
        end
    end
end

local function clearThreatPlayer(player)
    local entry = threatPlayers[player]
    if entry then
        if entry.Added then entry.Added:Disconnect() end
        if entry.Removing then entry.Removing:Disconnect() end
        if entry.Descendants then entry.Descendants:Disconnect() end
        threatPlayers[player] = nil
    end
    local watcher = watches[player]
    if watcher then watcher.Connection:Disconnect(); watches[player] = nil end
    threats[player] = nil
end

local function prepareThreatWatching()
    local generation = S.Generation
    local function active()
        return S.Enabled and not S.Destroyed and S.Generation == generation
    end
    local function watchPlayer(player, deferScan)
        if player == LP or player.Parent ~= Players or not active() or threatPlayers[player] then return end
        local entry = {}
        threatPlayers[player] = entry
        local function watchCharacter(character, deferCharacterScan)
            if not active() or threatPlayers[player] ~= entry or player.Character ~= character then return end
            if entry.Descendants then entry.Descendants:Disconnect() end
            entry.Character = character
            entry.Descendants = character.DescendantAdded:Connect(function(instance)
                if active() and threatPlayers[player] == entry and player.Character == character and entry.Character == character
                    and (instance:IsA("Humanoid") or instance:IsA("Animator")
                        or instance.Name == "HumanoidRootPart" and instance:IsA("BasePart")) then
                    scanThreats()
                end
            end)
            if not deferCharacterScan then scanThreats() end
        end
        entry.Added = player.CharacterAdded:Connect(watchCharacter)
        entry.Removing = player.CharacterRemoving:Connect(function(character)
            if not active() or threatPlayers[player] ~= entry or entry.Character ~= character then return end
            if entry.Descendants then entry.Descendants:Disconnect(); entry.Descendants = nil end
            entry.Character = nil
            local watcher = watches[player]
            if watcher then watcher.Connection:Disconnect(); watches[player] = nil end
            threats[player] = nil
        end)
        if player.Character then watchCharacter(player.Character, deferScan) end
    end
    connections[#connections + 1] = Players.PlayerAdded:Connect(watchPlayer)
    connections[#connections + 1] = Players.PlayerRemoving:Connect(function(player)
        if active() then clearThreatPlayer(player) end
    end)
    for _, player in ipairs(Players:GetPlayers()) do watchPlayer(player, true) end
    scanThreats()
end

local function reportedHitbox(cf, size)
    if typeof(cf) ~= "CFrame" or typeof(size) ~= "Vector3" then return end
    if size.X <= 0 or size.Y <= 0 or size.Z <= 0 or size.Magnitude > 200 then return end
    local mine = LP.Character
    local _, ownRoot = live(mine)
    if not ownRoot or not overlapsCharacter(cf, size, mine) then return end
    local owner, ownerCharacter
    -- CreateHitbox omits the owner: require exactly one plausible origin,
    -- including the local player in the ambiguity check.
    for _, player in ipairs(Players:GetPlayers()) do
        local _, root = live(player.Character)
        if root and ((root.CFrame * hitboxOffset).Position - cf.Position).Magnitude <= 3
            and root.CFrame.LookVector:Dot(cf.LookVector) > .9 then
            if owner then return end
            owner, ownerCharacter = player, player.Character
        end
    end
    if not owner or owner == LP then return end
    local now = os.clock()
    local record = threats[owner]
    if not record or record.Character ~= ownerCharacter
        or (record.ReportedOnly and now - record.At > .25)
        or (record.Track and not record.Track.IsPlaying) then
        record = {Character = ownerCharacter, At = now, ReportedOnly = true, Used = false}
        threats[owner] = record
    end
    record.Reported = {CFrame = cf, Size = size, At = now}
    if wakeItemDodge then wakeItemDodge() end
end

local function espStep()
    local count = 0
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LP then
            local h, r = live(player.Character)
            local marker = markers[player]
            if marker and (not r or marker.Character ~= player.Character) then
                marker.Highlight:Destroy()
                markers[player] = nil
                marker = nil
            end
            if r then
                if not marker then
                    local highlight = Instance.new("Highlight")
                    highlight.Adornee = player.Character
                    highlight.FillColor = Color3.fromRGB(240, 80, 80)
                    highlight.FillTransparency = .6
                    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    highlight.Parent = folder
                    marker = {Character = player.Character, Highlight = highlight}
                    markers[player] = marker
                end
                count += 1
            end
        end
    end
    for player, marker in pairs(markers) do
        if player.Parent ~= Players then marker.Highlight:Destroy(); markers[player] = nil end
    end
    status(count .. " players marked")
end

local CombatPolicy = (function()
local Policy = {}

function Policy.LeadTime(pingMs, frameSeconds)
    if type(pingMs) ~= "number" or pingMs ~= pingMs then pingMs = 100 end
    if type(frameSeconds) ~= "number" or frameSeconds ~= frameSeconds then frameSeconds = 1/60 end
    return math.clamp(.18 + math.clamp(pingMs, 0, 400) / 2000 + math.clamp(frameSeconds, 0, .04) * 2, .18, .38)
end

function Policy.Observe(profile, now, rushing)
    local interval = profile.LastAttack and now - profile.LastAttack
    if interval and interval >= .1 and interval <= 3 then
        profile.Interval = profile.Interval and profile.Interval * .75 + interval * .25 or interval
        profile.IntervalSamples = math.min(100, (profile.IntervalSamples or 0) + 1)
    end
    profile.LastAttack = now
    profile.Attacks = math.min(1000, (profile.Attacks or 0) + 1)
    profile.Rushes = math.min(1000, (profile.Rushes or 0) + (rushing and 1 or 0))
end

function Policy.Decide(s)
    if s.Blocked or not s.Target then return "recover" end
    if s.ItemWindow and not s.Warning then return "dodge_window" end
    if s.Warning or s.Threat then
        if s.Threat and not s.Warning and s.CanItem and s.FreshThreat then return "use_dodge_item" end
        if s.CanDash and s.FreshThreat then return "evade_dash" end
        return "evade"
    end
    if s.Health < .28 or s.NearbyEnemies >= 3 then return "retreat" end
    if s.TargetRushing and s.Distance < 13 and not s.CanHit then return "sidestep" end
    if s.CanHit and s.CanPunch then
        if s.TargetVulnerable or s.OwnDashing or not s.ExpectedAttackSoon then return "strike" end
    end
    if s.Distance > s.Reach then
        if s.CanDash and s.Distance >= 20 and s.Distance <= 30 and not s.TargetRushing
            and s.SafeLongRoute and not s.ExpectedAttackSoon then return "approach_dash" end
        return "approach"
    end
    if s.Distance < 2.3 then return "space" end
    return "circle"
end

function Policy.PreferredSide(profile, alternate)
    local left = ((profile.LeftDamage or 0) + 1) / ((profile.LeftUses or 0) + 2)
    local right = ((profile.RightDamage or 0) + 1) / ((profile.RightUses or 0) + 2)
    if math.abs(left - right) < .15 then return alternate end
    return left < right and -1 or 1
end

return Policy

end)()
local prepareItemDodge, stopItemDodge, tryItemDodge, usableDodgeItem, itemDodgeStep
local impendingThreat
local nextPingRead = 0
S.PingMs = 100

local function updatePing(now)
    if now < nextPingRead then return end
    nextPingRead = now + 1
    local ok, value = pcall(function() return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() end)
    if ok and type(value) == "number" and value == value and value >= 0 and value <= 2000 then
        S.PingMs = S.PingMs * .7 + value * .3
    end
end
local brain = {
    Profiles = {}, Warnings = {}, Target = nil, TargetScan = 0, LastMove = 0,
    NextPunch = 0, NextJump = 0, NextDash = 0, NextSprint = 0, Side = 1,
    Character = nil, LastHealth = nil, PendingOutcome = nil, PendingPunch = nil,
    PendingDash = nil, WarningConnection = nil, OwnConnection = nil
}
S.AttackRequests, S.DashRequests, S.JumpRequests = 0, 0, 0
S.ConfirmedAttacks, S.ConfirmedDashes, S.DamageObserved, S.MaxStepMs = 0, 0, 0, 0
S.DashPunchRequests, S.ConfirmedDashPunches = 0, 0
S.MotorFrames, S.MovedStuds, S.ConfirmedJumps = 0, 0, 0

local function movementRestricted(character)
    return UIS:GetFocusedTextBox() ~= nil or States.HasAny(character,
        {"CombatDisabled", "Ragdolled", "Stunned", "Immobilized", "MovementInputDisabled", "CutsceneActive", "CameraControlDisabled"})
end

local function profileFor(player)
    local id = player.UserId or player.Name
    if not brain.Profiles[id] then brain.Profiles[id] = {Attacks = 0, Rushes = 0} end
    return brain.Profiles[id]
end

observeSwing = function(player, threat)
    if MODE ~= "combat" then return end
    local _, root = live(threat.Character)
    CombatPolicy.Observe(profileFor(player), threat.At, root and root.AssemblyLinearVelocity.Magnitude > 35)
end

local function dashReady()
    if not dashHandler then return false end
    local values = debug.getupvalues(dashHandler)
    return values[5] == false and values[6] == true
end

local function nativeLocomotion(character)
    for _, connection in ipairs(getconnections(UIS.InputBegan)) do
        local fn = connection.Function
        if type(fn) == "function" then
            local source = getfenv(fn).script
            if source and source.Name == "LocomotionController" then
                for _, value in pairs(debug.getupvalues(fn)) do
                    if type(value) == "table" and rawget(value, "Character") == character
                        and type(value.ToggleSprint) == "function" then return value end
                end
            end
        end
    end
end

local function restoreCombatCharacter()
    if brain.OwnConnection then brain.OwnConnection:Disconnect(); brain.OwnConnection = nil end
    if brain.JumpConnection then brain.JumpConnection:Disconnect(); brain.JumpConnection = nil end
    if brain.Humanoid and brain.Humanoid.Parent then brain.Humanoid.AutoRotate = brain.AutoRotate end
    if brain.Locomotion and brain.Locomotion.Character == LP.Character then
        brain.Locomotion.SprintKeyHeld = brain.SprintHeld
        pcall(brain.Locomotion.ToggleSprint, brain.Locomotion, brain.SprintHeld == true)
    end
    brain.Character, brain.Humanoid, brain.Locomotion = nil, nil, nil
end

local function bindCombatCharacter(character, humanoid)
    if brain.Character == character then return end
    restoreCombatCharacter()
    brain.Character, brain.Humanoid = character, humanoid
    brain.AutoRotate = humanoid.AutoRotate
    humanoid.AutoRotate = false
    brain.Locomotion = nativeLocomotion(character)
    brain.SprintHeld = brain.Locomotion and brain.Locomotion.SprintKeyHeld
    brain.LastHealth, brain.PendingOutcome = humanoid.Health, nil
    brain.LastPosition = character.HumanoidRootPart.Position
    brain.PendingPunch, brain.PendingDash = nil, nil
    local animator = humanoid:FindFirstChildOfClass("Animator")
    if animator then
        brain.OwnConnection = animator.AnimationPlayed:Connect(function(track)
            local id = track.Animation and track.Animation.AnimationId:match("%d+")
            local pending = brain.PendingPunch
            if attackIds[id] and pending and os.clock() - pending.At < .6 and not pending.Observed then
                pending.Observed = true
                S.ConfirmedAttacks += 1
                local root = character:FindFirstChild("HumanoidRootPart")
                if pending.DuringDash and root and root:FindFirstChild("DashVelocity") then S.ConfirmedDashPunches += 1 end
            end
        end)
    end
    brain.JumpConnection = humanoid.StateChanged:Connect(function(_, state)
        if state == Enum.HumanoidStateType.Jumping and os.clock() < (brain.JumpUntil or 0) + .2 then
            S.ConfirmedJumps += 1
        end
    end)
end

local function observeOutcome(humanoid, now)
    local damage = brain.LastHealth and math.max(0, brain.LastHealth - humanoid.Health) or 0
    brain.LastHealth = humanoid.Health
    local root = brain.Character and brain.Character:FindFirstChild("HumanoidRootPart")
    if root and brain.LastPosition and not movementRestricted(brain.Character) then
        local delta = root.Position - brain.LastPosition
        local distance = Vector3.new(delta.X, 0, delta.Z).Magnitude
        if distance < 50 and brain.PreviousDesired and brain.PreviousDesired.Magnitude > .1 then S.MovedStuds += distance end
    end
    if root then brain.LastPosition = root.Position end
    S.DamageObserved += damage
    local pending = brain.PendingOutcome
    if pending then
        if damage > 0 and now - pending.At <= .5 then
            local field = pending.Side < 0 and "LeftDamage" or "RightDamage"
            pending.Profile[field] = math.min(1000, (pending.Profile[field] or 0) + damage)
            brain.PendingOutcome = nil
        elseif now - pending.At > .5 then brain.PendingOutcome = nil end
    end
    if brain.PendingDash then
        if brain.Character and brain.Character:FindFirstChild("HumanoidRootPart")
            and brain.Character.HumanoidRootPart:FindFirstChild("DashVelocity") then
            S.ConfirmedDashes += 1
            brain.PendingDash = nil
        elseif now - brain.PendingDash > .4 then brain.PendingDash = nil end
    end
end

local function watchWarning(part)
    if not part:IsA("BasePart") or not part.Name:match("^RubberGodMove1Warning_")
        or part:GetAttribute("RubberGodVFX") ~= true then return end
    if LP.Character and part.Name == "RubberGodMove1Warning_" .. LP.Character.Name then return end
    brain.Warnings[part] = {Used = false}
end

local function prepareAdvancedCombat()
    local module = LP.PlayerScripts:FindFirstChild("PlayerModule")
    assert(module, "Native movement not ready")
    local controls = require(module):GetControls()
    brain.Controls = controls
    brain.Desired = Vector3.zero
    brain.MapHazards = {}
    for _, name in ipairs({"FallKillPart", "FallPart"}) do
        local part = workspace:FindFirstChild(name)
        if part and part:IsA("BasePart") then brain.MapHazards[#brain.MapHazards + 1] = part end
    end
    brain.RenderName = "AllenSkyCombatMovement"
    Run:BindToRenderStep(brain.RenderName, Enum.RenderPriority.Input.Value + 1, function()
        if not S.Enabled then return end
        local character = LP.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then return end
        if movementRestricted(character) then humanoid:Move(Vector3.zero, false); return end
        if not controls.activeController or not controls.activeController.enabled then return end
        humanoid:Move(brain.Desired, false)
        if os.clock() < (brain.JumpUntil or 0) then humanoid.Jump = true end
        S.MotorFrames += 1
    end)
    local external = env.__ALLEN_MATCH_dodge
    if external and external.Enabled then
        external:SetEnabled(false)
        brain.ExternalDodge, brain.ExternalGeneration = external, external.Generation
    end
    local qte = env.__ALLEN_MATCH_qte
    if qte and qte.Enabled then
        qte:SetEnabled(false)
        brain.ExternalQte, brain.ExternalQteGeneration = qte, qte.Generation
    end
    local item = env.__ALLEN_MATCH_dodgeitem
    if item and item.Enabled then
        item:SetEnabled(false)
        brain.ExternalItem, brain.ExternalItemGeneration = item, item.Generation
    end
    for _, child in ipairs(workspace:GetChildren()) do watchWarning(child) end
    brain.WarningConnection = workspace.ChildAdded:Connect(watchWarning)
    prepareItemDodge()
end

local function warningThreat(root)
    for part, record in pairs(brain.Warnings) do
        if not part:IsDescendantOf(workspace) then brain.Warnings[part] = nil
        else
            local point = part.CFrame:PointToObjectSpace(root.Position)
            -- RubberGodConfig.Move1 uses a 12-stud square and 24-stud height.
            if math.abs(point.X) < 8 and math.abs(point.Z) < 8 and point.Y > -4 and point.Y < 25 then
                return record, part.Position
            end
        end
    end
end

local function scanCombatTarget(root, now)
    if now < brain.TargetScan and brain.Target and live(brain.Target.Character) then return brain.Target end
    brain.TargetScan = now + .2
    local chosen, best = nil, 45
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LP then
            local _, other = live(player.Character)
            if other and not States.HasAny(player.Character, {"DamageImmune", "Ragdolled", "CombatDisabled"}) then
                local distance = (other.Position - root.Position).Magnitude
                if player == brain.Target then distance *= .8 end
                if distance < best then chosen, best = player, distance end
            end
        end
    end
    brain.Target = chosen
    return chosen
end

impendingThreat = function(root, now)
    updatePing(now)
    local lead = CombatPolicy.LeadTime(S.PingMs, (S.FrameMs or 16.7) / 1000)
    local selected, selectedRoot, bestEta
    for player, threat in pairs(threats) do
        local _, attacker = live(threat.Character)
        local reported = ThreatPolicy.ReportFresh(threat, now)
        local playing = threat.Track and threat.Track.IsPlaying
        if not attacker or player.Character ~= threat.Character or now - threat.At > 1.5
            or (not playing and not reported) then
            threats[player] = nil
        elseif ThreatPolicy.Eligible(threat, now) then
            local eta
            if reported and overlapsCharacter(threat.Reported.CFrame, threat.Reported.Size, LP.Character) then
                eta = 0
                threat.Evidence = "Native hitbox"
            elseif playing and ThreatPolicy.PredictAnimation(threat.Kind) then
                local speed = math.max(.1, threat.Track.Speed)
                local contact = threat.Contact or .16
                if not threat.ContactVerified then
                    local verified
                    contact, verified = ThreatPolicy.TrackContact(threat.Track, threat.Kind, threat.FallbackContact)
                    threat.Contact, threat.ContactVerified = contact, verified
                end
                local candidate = (contact - threat.Track.TimePosition) / speed
                if ThreatPolicy.WithinContactWindow(candidate, lead) then
                    local relative = attacker.AssemblyLinearVelocity - root.AssemblyLinearVelocity
                    local size = hitboxSizes[threat.Kind]
                    -- Predict at contact, not "overlapping now OR at contact".
                    -- Ignore teleport-like velocity samples rather than inventing a collision.
                    if size and relative.Magnitude <= 180 then
                        local horizon = math.max(0, candidate)
                        local cf = attacker.CFrame * hitboxOffset + relative * horizon
                        if overlapsCharacter(cf, size, LP.Character) then
                            local params = RaycastParams.new()
                            params.FilterType = Enum.RaycastFilterType.Exclude
                            params.RespectCanCollide = true
                            params.FilterDescendantsInstances = {LP.Character, threat.Character}
                            local obstructed = workspace:Raycast(attacker.Position, root.Position - attacker.Position, params)
                            if not obstructed then
                                eta = horizon
                                threat.Evidence = "Predicted contact"
                            end
                        end
                    end
                end
            end
            if eta and (not bestEta or eta < bestEta) then
                selected, selectedRoot, bestEta = threat, attacker, eta
            end
        end
    end
    if powerThreats then
        local record, sourceRoot, eta = powerThreats:Select(root, now, lead)
        if record and sourceRoot and type(eta) == "number" and eta == eta
            and eta >= 0 and eta <= lead and ThreatPolicy.Eligible(record, now)
            and (not bestEta or eta < bestEta) then
            selected, selectedRoot, bestEta = record, sourceRoot, eta
        end
    end
    S.ThreatStatus = selected and selected.Evidence
        or "Watching attack contact"
    return selected, selectedRoot, bestEta
end

local function routeClear(root, vector, target, length)
    if vector.Magnitude < .05 then return false end
    local direction = vector.Unit
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.RespectCanCollide = true
    params.FilterDescendantsInstances = target and {LP.Character, target} or {LP.Character}
    local distance = length or 4
    if workspace:Raycast(root.Position, direction * distance, params) then return false end
    for _, offset in ipairs({math.min(3, distance), distance}) do
        local floor = workspace:Raycast(root.Position + direction * offset, Vector3.new(0, -10, 0), params)
        if not floor or floor.Normal.Y < .6 or floor.Instance.Name == "FallKillPart" or floor.Instance.Name == "FallPart" then return false end
        if brain.MapHazards and #brain.MapHazards > 0 then
            local hazards = RaycastParams.new()
            hazards.FilterType = Enum.RaycastFilterType.Include
            hazards.FilterDescendantsInstances = brain.MapHazards
            local from = root.Position + direction * offset
            if workspace:Raycast(from, floor.Position - from, hazards) then return false end
        end
    end
    return true
end

local function requestJump(humanoid, now)
    local height = humanoid.UseJumpPower and humanoid.JumpPower ^ 2 / (2 * math.max(.1, workspace.Gravity)) or humanoid.JumpHeight
    if now < brain.NextJump or humanoid.FloorMaterial == Enum.Material.Air
        or not height or height <= 0
        or States.HasAny(LP.Character, {"JumpDisabled", "Stunned", "Ragdolled", "MovementInputDisabled"}) then return false end
    humanoid.Jump = true
    brain.JumpUntil = now + .15
    brain.NextJump = now + 1.1
    S.JumpRequests += 1
    return true
end

local function planMapRoute(humanoid, root, destination, now)
    if brain.PathBusy or now < (brain.NextPath or 0) then return end
    brain.NextPath = now + 1.2
    local job = {}
    brain.PathBusy = job
    local character, generation = LP.Character, S.Generation
    task.spawn(function()
        local height = humanoid.UseJumpPower and humanoid.JumpPower ^ 2 / (2 * math.max(.1, workspace.Gravity)) or humanoid.JumpHeight
        local path = game:GetService("PathfindingService"):CreatePath({AgentRadius = 2, AgentHeight = 5,
            AgentCanJump = height >= 3, AgentCanClimb = true, WaypointSpacing = 4})
        local ok = pcall(path.ComputeAsync, path, root.Position, destination)
        if brain.PathBusy ~= job then return end
        brain.PathBusy = nil
        if not S.Enabled or generation ~= S.Generation or LP.Character ~= character then return end
        if not brain.RequestedGoal or (brain.RequestedGoal - destination).Magnitude > 6 then brain.NextPath = 0; return end
        if brain.PathBlocked then brain.PathBlocked:Disconnect(); brain.PathBlocked = nil end
        if ok and path.Status == Enum.PathStatus.Success then
            brain.PathPoints, brain.PathIndex, brain.PathGoal = path:GetWaypoints(), 2, destination
            brain.PathAt = os.clock()
            brain.PathBlocked = path.Blocked:Connect(function(index)
                if index >= (brain.PathIndex or 1) then brain.PathPoints = nil; brain.NextPath = 0 end
            end)
        else brain.PathPoints = nil end
    end)
end

local function mapDirection(humanoid, root, target, toward, now)
    brain.RequestedGoal = target.Position
    if routeClear(root, toward, target.Parent, math.min(6, (target.Position - root.Position).Magnitude))
        and math.abs(target.Position.Y - root.Position.Y) < 3 then S.Navigation = "direct"; return toward end
    if not brain.PathPoints or not brain.PathGoal or (brain.PathGoal - target.Position).Magnitude > 6
        or now - (brain.PathAt or 0) > 3 then
        brain.PathPoints = nil
        planMapRoute(humanoid, root, target.Position, now)
    end
    local points = brain.PathPoints
    local index = brain.PathIndex or 2
    if points then
        while points[index] and (points[index].Position - root.Position).Magnitude < 3 do index += 1 end
        brain.PathIndex = index
        local point = points[index]
        if point then
            local direction = point.Position - root.Position
            direction = Vector3.new(direction.X, 0, direction.Z)
            if direction.Magnitude > .1 then
                if point.Action == Enum.PathWaypointAction.Jump then requestJump(humanoid, now) end
                S.Navigation = "path"
                return direction.Unit
            end
        end
    end
    S.Navigation = brain.PathBusy and "planning" or "blocked"
    return toward
end

local function jumpObstacle(humanoid, root, direction, target, now)
    if now < brain.NextJump or humanoid.FloorMaterial == Enum.Material.Air
        or States.HasAny(LP.Character, {"JumpDisabled", "Stunned", "Ragdolled", "MovementInputDisabled"}) then return false end
    local height = humanoid.UseJumpPower and humanoid.JumpPower ^ 2 / (2 * workspace.Gravity) or humanoid.JumpHeight
    if height < 3 or direction.Magnitude < .1 then return false end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = target and {LP.Character, target} or {LP.Character}
    local forward = direction.Unit * 3
    local lower = workspace:Raycast(root.Position - Vector3.new(0, 1.5, 0), forward, params)
    local upper = workspace:Raycast(root.Position + Vector3.new(0, math.min(3, height - 1), 0), forward, params)
    local landing = workspace:Raycast(root.Position + forward + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
    if lower and not upper and landing and landing.Normal.Y > .6 then
        if not requestJump(humanoid, now) then return false end
        brain.Desired = direction.Unit
        humanoid:Move(direction.Unit, false)
        return true
    end
    return false
end

local function moveCombat(humanoid, root, candidates, target, now)
    for _, direction in ipairs(candidates) do
        if routeClear(root, direction, target, 4) then
            brain.Desired = direction.Magnitude > 1 and direction.Unit or direction
            humanoid:Move(brain.Desired, false)
            S.Moving = LP.Character
            brain.LastMove = now
            return direction
        end
    end
    if candidates[1] and jumpObstacle(humanoid, root, candidates[1], target, now) then return candidates[1] end
    brain.Desired = Vector3.zero
    humanoid:Move(Vector3.zero, false)
    return Vector3.zero
end

local function requestCombatDash(humanoid, root, direction, target, record, now)
    -- Auto Dash removed at user request. Manual dash remains native to the game.
    return false
end

local itemState = {NextAttempt = 0, Dispatcher = nil, Character = nil, NextInspect = 0, ActiveUntil = 0}
local itemDefinition
S.DodgeTrace = {}
local function traceDodge(reason, record)
    local now = os.clock()
    local previous = S.DodgeTrace[#S.DodgeTrace]
    if previous and previous.Reason == reason and now - previous.At < .25 then return end
    if #S.DodgeTrace >= 120 then table.remove(S.DodgeTrace, 1) end
    S.DodgeTrace[#S.DodgeTrace + 1] = {At = now, Reason = reason,
        Evidence = record and record.Evidence, Kind = record and record.Kind}
end
S.ItemRequests, S.ItemAccepted, S.ItemDodged, S.ItemMissed = 0, 0, 0, 0

local function ownedDodgeItem(character)
    for _, container in ipairs({character, LP.Backpack}) do
        for _, tool in ipairs(container:GetChildren()) do
            if tool:IsA("Tool") and tool:GetAttribute("PowerId") == "Flowstate"
                and (tool:GetAttribute("MoveId") == "Dodge" or tool.Name == "Dodge") then return tool end
        end
    end
end

local function findItemDispatcher(character, now)
    if itemState.Character ~= character then
        itemState.Character, itemState.Dispatcher, itemState.NextInspect = character, nil, 0
    end
    if itemState.Character == character and itemState.Dispatcher then return itemState.Dispatcher end
    if now < itemState.NextInspect then return end
    itemState.NextInspect = now + 2
    if type(getgc) ~= "function" then S.ItemStatus = "Executor needs getgc support"; return end
    local endpoint = RS.Remotes.Gameplay.Combat.HotbarToolInput
    local found
    for _, fn in ipairs(getgc()) do
        if type(fn) == "function" and (type(islclosure) ~= "function" or islclosure(fn)) and debug.info(fn, "n") == "dispatchHotbarInput" then
            local source = getfenv(fn).script
            if source and source.Name == "BackpackUI" then
                local values = debug.getupvalues(fn)
                if values[4] == LP and values[5] == character and values[7] == endpoint then
                    if found then S.ItemStatus = "Ambiguous native hotbar dispatcher"; return end
                    found = fn
                end
            end
        end
    end
    itemState.Dispatcher, itemState.Character = found, character
    return found
end

local function restoreItemEquip()
    local lease = itemState.Equip
    itemState.Equip = nil
    if not lease or LP.Character ~= lease.Character then return end
    local humanoid = lease.Character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 or lease.Tool.Parent ~= lease.Character then return end
    if lease.Previous and lease.Previous.Parent == LP.Backpack then humanoid:EquipTool(lease.Previous)
    else humanoid:UnequipTools() end
end

local function itemNotify(command, payload)
    if S.Enabled and command == "Broken" then
        S.ItemBroken = (S.ItemBroken or 0) + 1
        traceDodge("Flowstate stacks lost to damage")
        return
    end
    if not S.Enabled or not itemState.Pending or os.clock() - itemState.Pending.At > 2 then return end
    local now = os.clock()
    traceDodge("Native feedback: " .. tostring(command))
    if command == "Accepted" and not itemState.Pending.Accepted then
        itemState.Pending.Accepted = true
        itemState.ActiveUntil = now + (type(payload) == "number" and payload or itemDefinition.Window)
        S.ItemAccepted += 1
        restoreItemEquip()
    elseif command == "Dodged" then
        S.ItemDodged += 1
        itemState.ActiveUntil = now + (itemDefinition.SuccessImmunity or .9)
        itemState.NextAttempt = now + itemDefinition.SuccessCooldown
        itemState.Pending = nil
        restoreItemEquip()
    elseif command == "Missed" then
        S.ItemMissed += 1
        itemState.ActiveUntil = 0
        itemState.NextAttempt = now + itemDefinition.MissCooldown
        itemState.Pending = nil
        restoreItemEquip()
    end
end

prepareItemDodge = function()
    local powers = gameplay:FindFirstChild("Powers")
    local flow = powers and powers:FindFirstChild("Flowstate")
    local definition = flow and flow:FindFirstChild("Definition")
    assert(definition, "Join a Sky Fighters combat round to use the Dodge item")
    itemDefinition = require(definition).Dodge
    local character = LP.Character
    if character and ownedDodgeItem(character) then findItemDispatcher(character, os.clock()) end
end

local function bindItemFeedback(tool)
    if itemState.NotifyTool == tool and itemState.NotifyConnection and itemState.NotifyConnection.Connected then return true end
    if itemState.NotifyConnection then itemState.NotifyConnection:Disconnect(); itemState.NotifyConnection = nil end
    local runtime = tool:FindFirstChild("PowerRuntimeRemotes")
    local notify = runtime and runtime:FindFirstChild("Notify")
    if not notify or not notify:IsA("RemoteEvent") then return false end
    if itemState.ReadyConnection then itemState.ReadyConnection:Disconnect() end
    itemState.NotifyTool = tool
    itemState.NotifyConnection = notify.OnClientEvent:Connect(itemNotify)
    itemState.ReadyConnection = tool:GetAttributeChangedSignal("OnCooldown"):Connect(function()
        if not tool:GetAttribute("OnCooldown") and not itemState.Pending then
            itemState.NextAttempt = 0
            if wakeItemDodge then wakeItemDodge() end
        end
    end)
    return true
end

usableDodgeItem = function(character, now)
    if itemState.Pending and now - itemState.Pending.At > 1.2 then itemState.Pending = nil; restoreItemEquip() end
    local tool = character and ownedDodgeItem(character)
    if tool then
        local cooling = tool:GetAttribute("OnCooldown") == true
        if itemState.CooldownTool ~= tool then
            itemState.CooldownTool, itemState.WasCooling = tool, cooling
        else
            -- Server cooldown completion overrides a timer started on delayed feedback.
            if itemState.WasCooling and not cooling and not itemState.Pending then
                itemState.NextAttempt = 0
            end
            itemState.WasCooling = cooling
        end
    end
    S.ItemWindowActive = character and (now < itemState.ActiveUntil or States.HasAny(character, {"Dodging"})) or false
    local reason = "Waiting for character"
    if character then reason = dodgeBlockReason(character) end
    if S.ItemWindowActive then
        S.ItemReady = false
        S.ItemStatus = "Native dodge window active"
        return
    end
    if reason then
        S.ItemReady = false
        S.ItemStatus = reason
        return
    end
    if not tool then S.ItemStatus = "Flowstate Dodge item required"; S.ItemReady = false; return end
    if not bindItemFeedback(tool) then S.ItemStatus = "Waiting for native Dodge item runtime"; S.ItemReady = false; return end
    local ready = not tool:GetAttribute("OnCooldown") and tool:GetAttribute("CombatRulesBlocked") ~= true
        and tool.Enabled and now >= itemState.NextAttempt
        and not itemState.Pending and not States.HasAny(character, {"Dodging"})
    S.ItemReady = ready == true
    S.ItemStatus = ready and "Dodge item ready"
        or itemState.Pending and "Waiting for server confirmation"
        or tool:GetAttribute("OnCooldown") and "Server Dodge cooldown"
        or tool:GetAttribute("CombatRulesBlocked") == true and "Native combat rules block Dodge"
        or not tool.Enabled and "Dodge tool disabled"
        or now < itemState.NextAttempt and "Dodge feedback cooldown"
        or "Native dodge item unavailable"
    return ready and tool or nil
end

tryItemDodge = function(character, root, record, now)
    if not record or not ThreatPolicy.Eligible(record, now) then return false end
    local tool = usableDodgeItem(character, now)
    if not tool then traceDodge(S.ItemStatus or "Item unavailable", record); return false end
    local current = impendingThreat(root, now)
    if current ~= record then return false end
    local dispatcher = findItemDispatcher(character, now)
    if not dispatcher then S.ItemStatus = "Native hotbar dispatcher not ready"; return false end
    local quick = tool:GetAttribute("QuickUse") == true
    if tool.Parent ~= character and not quick then
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        itemState.Equip = {Character = character, Previous = character:FindFirstChildOfClass("Tool"), Tool = tool}
        humanoid:EquipTool(tool)
        if tool.Parent ~= character then restoreItemEquip(); return false end
    end
    -- Equipping can alter state; validate the same threat again immediately before dispatch.
    if impendingThreat(root, os.clock()) ~= record or dodgeBlockReason(character) then
        restoreItemEquip()
        return false
    end
    record.ItemAttempts = (record.ItemAttempts or 0) + 1
    record.ItemAttempted = true
    local pending = {At = now, Tool = tool, Dispatcher = dispatcher, Quick = quick}
    itemState.Pending = pending
    itemState.NextAttempt = now + itemDefinition.Window + .15
    local ok, accepted = pcall(dispatcher, tool, "Begin", Enum.UserInputType.MouseButton1, quick)
    if not ok or accepted ~= true then
        itemState.Pending = nil
        record.ItemAttempted = false
        record.RetryAt = now + 1/120
        itemState.NextAttempt = record.RetryAt
        restoreItemEquip()
        S.ItemStatus = ok and "Native hotbar declined activation" or "Native hotbar activation failed"
        traceDodge(S.ItemStatus, record)
        return false
    end
    record.Used = true
    S.ItemRequests += 1
    traceDodge("Native activation requested", record)
    S.ItemStatus = "Dodge item requested · waiting for native confirmation"
    local generation = S.Generation
    task.delay(.05, function()
        if S.Enabled and S.Generation == generation and tool.Parent then
            pcall(dispatcher, tool, "End", Enum.UserInputType.MouseButton1, quick)
        end
    end)
    return true
end

itemDodgeStep = function(now)
    local full = env.__ALLEN_MATCH_combat
    if full and full.Enabled then status("Full Auto Combat manages the dodge item"); return end
    local character = LP.Character
    local humanoid, root = live(character)
    if not root then status("Dodge item waiting for character"); return end
    usableDodgeItem(character, now)
    local record, attacker, eta = impendingThreat(root, now)
    if record then
        local active = now < itemState.ActiveUntil or States.HasAny(character, {"Dodging"})
        if not active then
            -- Dodge item only. Native cooldown and pending feedback still apply.
            if not itemState.Pending then tryItemDodge(character, root, record, now) end
        end
    end
    status(S.ItemReady and ("Ready · " .. (S.ThreatStatus or "Watching native hitbox threats"))
        or S.ItemStatus or "Watching native hitbox threats")
end

local immediateBusy = false
wakeItemDodge = function()
    if MODE ~= "dodgeitem" or not S.Enabled or S.Destroyed or immediateBusy then return end
    local full = env.__ALLEN_MATCH_combat
    if full and full.Enabled then return end
    immediateBusy = true
    local ok, err = pcall(function()
        local character = LP.Character
        local _, root = live(character)
        if not root or not usableDodgeItem(character, os.clock()) then return end
        local record = impendingThreat(root, os.clock())
        if record then
            S.InstantChecks = (S.InstantChecks or 0) + 1
            tryItemDodge(character, root, record, os.clock())
        end
    end)
    immediateBusy = false
    if not ok then S.ItemStatus = "Immediate check failed: " .. tostring(err) end
end

stopItemDodge = function()
    if itemState.ReadyConnection then itemState.ReadyConnection:Disconnect(); itemState.ReadyConnection = nil end
    local pending = itemState.Pending
    if pending and pending.Tool.Parent then
        pcall(pending.Dispatcher, pending.Tool, "End", Enum.UserInputType.MouseButton1, pending.Quick)
    end
    restoreItemEquip()
    if itemState.NotifyConnection then itemState.NotifyConnection:Disconnect(); itemState.NotifyConnection = nil end
    itemState.NotifyTool = nil
    itemState.Pending = nil
    itemState.ActiveUntil = 0
    S.ItemReady, S.ItemWindowActive = false, false
end


local function combatStep(now)
    brain.PreviousDesired = brain.Desired
    brain.Desired = Vector3.zero
    local character = LP.Character
    local humanoid, root = live(character)
    if not root then status("Combat waiting for character"); return end
    bindCombatCharacter(character, humanoid)
    observeOutcome(humanoid, now)
    local readyDodgeItem = usableDodgeItem(character, now)
    if now >= nextProfileScan then
        nextProfileScan = now + .4
        local present = {}
        for _, p in ipairs(Players:GetPlayers()) do present[p.UserId or p.Name] = true end
        for id in pairs(brain.Profiles) do if not present[id] then brain.Profiles[id] = nil end end
    end
    local movementBlocked = movementRestricted(character)
    if movementBlocked then
        humanoid:Move(Vector3.zero, false)
        status("Combat waiting for native recovery")
        return
    end
    local player = scanCombatTarget(root, now)
    local targetRoot
    if player then local _, target = live(player.Character); targetRoot = target end
    if not targetRoot then
        humanoid:Move(Vector3.zero, false)
        status("Combat waiting for an opponent")
        return
    end
    local profile = profileFor(player)
    local flat = Vector3.new(targetRoot.Position.X - root.Position.X, 0, targetRoot.Position.Z - root.Position.Z)
    if flat.Magnitude < .1 then return end
    local toward = flat.Unit
    root.CFrame = CFrame.lookAt(root.Position, root.Position + toward)
    local side = toward:Cross(Vector3.yAxis)
    local sideSign = CombatPolicy.PreferredSide(profile, math.floor(now / 1.3) % 2 == 0 and 1 or -1)
    local warning, warningPosition = warningThreat(root)
    local threat, attacker = impendingThreat(root, now)
    local away = -toward
    if warningPosition then
        local delta = root.Position - warningPosition
        away = Vector3.new(delta.X, 0, delta.Z)
        if away.Magnitude < .1 then away = side end
        away = away.Unit
    elseif attacker then
        local delta = root.Position - attacker.Position
        local horizontal = Vector3.new(delta.X, 0, delta.Z)
        if horizontal.Magnitude > .1 then away = horizontal.Unit end
    end
    local tool
    for _, container in ipairs({character, LP.Backpack}) do
        for _, candidate in ipairs(container:GetChildren()) do
            if candidate:IsA("Tool") and (candidate.Name == "Fists" or candidate.Name == "Pole") then tool = candidate; break end
        end
        if tool then break end
    end
    if tool and tool.Parent ~= character and not itemState.Equip then humanoid:EquipTool(tool) end
    local size = tool and hitboxSizes[tool.Name]
    local canHit = size and overlapsCharacter(root.CFrame * hitboxOffset, size, player.Character) or false
    local targetVelocity = Vector3.new(targetRoot.AssemblyLinearVelocity.X, 0, targetRoot.AssemblyLinearVelocity.Z)
    local rushProne = profile.Attacks >= 3 and profile.Rushes / profile.Attacks > .5
    local rushing = targetVelocity:Dot(-toward) > 12 and (targetVelocity.Magnitude > 35 or rushProne)
    local ownDashing = root:FindFirstChild("DashVelocity") ~= nil
    local interval = profile.Interval
    local expected = interval and (profile.IntervalSamples or 0) >= 3 and profile.LastAttack
        and now - profile.LastAttack < interval and interval - (now - profile.LastAttack) < .18
    local record = threats[player]
    local recovering = record and record.Track.IsPlaying and record.Track.TimePosition > (record.Contact or .16) + .1
    local nearby = 0
    for p, watch in pairs(watches) do
        local _, other = live(p.Character)
        if other and (other.Position - root.Position).Magnitude < 10 then nearby += 1 end
    end
    local snapshot = {
        Target = true, Blocked = false, Threat = threat ~= nil, Warning = warning ~= nil,
        FreshThreat = warning and not warning.Used or threat and not threat.Used or false,
        CanItem = S.ItemDodgeEnabled and readyDodgeItem ~= nil,
        ItemWindow = now < itemState.ActiveUntil or States.HasAny(character, {"Dodging"}),
        CanDash = false, Health = humanoid.Health / math.max(1, humanoid.MaxHealth),
        NearbyEnemies = nearby, TargetRushing = rushing, Distance = flat.Magnitude, Reach = size and size.Z / 2 + 4 or 6,
        CanHit = canHit, CanPunch = tool ~= nil and tool.Parent == character and not itemState.Equip
            and not blocked(character) and not tool:GetAttribute("OnCooldown") and now >= brain.NextPunch,
        ExpectedAttackSoon = expected == true, OwnDashing = ownDashing, TargetVulnerable = recovering == true,
        SafeLongRoute = routeClear(root, toward, player.Character, 20)
    }
    local decision = CombatPolicy.Decide(snapshot)
    S.Navigation = "local footwork"
    S.Decision, S.TargetName, S.ObservedAttacks = decision, player.Name, profile.Attacks
    if brain.Locomotion and now >= brain.NextSprint then
        brain.NextSprint = now + .25
        brain.Locomotion.SprintKeyHeld = true
        brain.Locomotion:ToggleSprint(true)
    end
    local move
    if decision == "use_dodge_item" then
        if tryItemDodge(character, root, threat, now) then
            brain.Desired = Vector3.zero
            humanoid:Move(Vector3.zero, false)
        else moveCombat(humanoid, root, {side * sideSign, -side * sideSign, away}, player.Character, now) end
    elseif decision == "dodge_window" then
        brain.Desired = Vector3.zero
        humanoid:Move(Vector3.zero, false)
    elseif decision == "evade_dash" or decision == "evade" or decision == "sidestep" then
        move = moveCombat(humanoid, root, warning and {away, side * sideSign, -side * sideSign}
            or {side * sideSign, -side * sideSign, away}, player.Character, now)
        if decision == "evade_dash" and move.Magnitude > .1 then
            if requestCombatDash(humanoid, root, move, player.Character, warning or threat, now) then
                local field = sideSign < 0 and "LeftUses" or "RightUses"
                profile[field] = math.min(1000, (profile[field] or 0) + 1)
                brain.PendingOutcome = {At = now, Side = sideSign, Profile = profile}
            end
        end
    elseif decision == "retreat" or decision == "space" then
        moveCombat(humanoid, root, {-toward + side * sideSign * .3, side * sideSign, -side * sideSign}, player.Character, now)
    elseif decision == "approach" or decision == "approach_dash" then
        local route = mapDirection(humanoid, root, targetRoot, toward, now)
        move = moveCombat(humanoid, root, {route, route + side * .7, route - side * .7}, player.Character, now)
        if decision == "approach_dash" and move.Magnitude > .1 then
            requestCombatDash(humanoid, root, move, player.Character, {}, now)
        end
    elseif decision == "circle" or decision == "strike" then
        if not ownDashing then moveCombat(humanoid, root, {side * sideSign * .45, -side * sideSign * .45}, player.Character, now) end
    end
    if decision == "strike" and tool then
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {character, player.Character}
        if not workspace:Raycast(root.Position, targetRoot.Position - root.Position, params) then
            local activation = tool:FindFirstChild("HotbarActivated")
            if activation and activation:IsA("BindableEvent") then
                brain.PendingPunch = {At = now, Observed = false, DuringDash = ownDashing}
                activation:Fire()
                local release = tool:FindFirstChild("HotbarDeactivated")
                if release and release:IsA("BindableEvent") then release:Fire() end
                brain.NextPunch = now + .22
                S.AttackRequests += 1
                if ownDashing then S.DashPunchRequests += 1 end
            end
        end
    end
    status(decision .. " · " .. player.Name .. " · " .. profile.Attacks .. " observed swings" .. (tool and "" or " · equip Fists / Pole"))
end

local function stopAdvancedCombat()
    stopItemDodge()
    brain.Desired = Vector3.zero
    if brain.RenderName then Run:UnbindFromRenderStep(brain.RenderName); brain.RenderName = nil end
    brain.Controls = nil
    restoreCombatCharacter()
    if brain.WarningConnection then brain.WarningConnection:Disconnect(); brain.WarningConnection = nil end
    brain.PendingPunch, brain.PendingDash, brain.PendingOutcome = nil, nil, nil
    brain.PathBusy, brain.PathPoints = nil, nil
    if brain.PathBlocked then brain.PathBlocked:Disconnect(); brain.PathBlocked = nil end
    table.clear(brain.Warnings)
    local external = brain.ExternalDodge
    if external and not external.Destroyed and external.Generation == brain.ExternalGeneration and not external.Enabled then
        external:SetEnabled(true)
    end
    brain.ExternalDodge = nil
    local qte = brain.ExternalQte
    if qte and not qte.Destroyed and qte.Generation == brain.ExternalQteGeneration and not qte.Enabled then qte:SetEnabled(true) end
    brain.ExternalQte = nil
    local item = brain.ExternalItem
    if item and not item.Destroyed and item.Generation == brain.ExternalItemGeneration and not item.Enabled then item:SetEnabled(true) end
    brain.ExternalItem = nil
end


local function defenseStep(now)
    local full = env.__ALLEN_MATCH_combat
    if full and full.Enabled then status("Full Auto Combat controls defense"); return end
    local item = env.__ALLEN_MATCH_dodgeitem
    if item and item.Enabled then status("Auto Dodge controls defense"); return end
    local character = LP.Character
    local humanoid, root = live(character)
    if not root or blocked(character) then status("Defense waiting for recovery"); return end
    local threat, other = impendingThreat(root, now)
    if not threat then status("Watching attack contact"); return end
    S.DefendingUntil = now + .2
    status("Incoming attack · " .. (other.Parent and other.Parent.Name or "native threat"))

end

local qteLibrary, originalQteNew, wrappedQteNew, nativeQtePress
local function prepareQte()
    qteLibrary = require(gameplay.QTEManager.QuickTimeEvents)
    originalQteNew = qteLibrary.new
    for _, value in pairs(debug.getupvalues(originalQteNew)) do
        if type(value) == "function" and debug.info(value, "n") == "Pressed" then
            nativeQtePress = value
            break
        end
    end
    assert(nativeQtePress, "Native QTE input function changed")
    wrappedQteNew = function(...)
        local args = table.pack(...)
        local object = originalQteNew(...)
        if S.Enabled then
            local duration = tonumber(args[3])
            if not duration or duration <= .1 then duration = qteLibrary.DefaultDuration end
            qteCallbacks[object] = {
                Deadline = tick() + duration,
                Window = (tonumber(args[7]) or .28) * 2
            }
        end
        return object
    end
    qteLibrary.new = wrappedQteNew
end

local function qteStep()
    local count = 0
    for object, metadata in pairs(qteCallbacks) do
        local obj = object._obj
        if object.Pressed or object._cancelled or not obj or not obj.Parent or tick() >= metadata.Deadline then
            qteCallbacks[object] = nil
        else
            count += 1
            local circle, reference = obj:FindFirstChild("Circle"), obj:FindFirstChild("Reference")
            if circle and reference and circle.Size.X.Scale <= reference.Size.X.Scale * 1.025 then
                if not attemptedQtes[object] then
                    attemptedQtes[object] = true
                    nativeQtePress(object, metadata.Window, metadata.Deadline, object.Mode)
                    S.Actions += 1
                end
            end
        end
    end
    if MODE == "qte" or count > 0 then status("QTE watching " .. count .. " prompts · " .. S.Actions .. " native presses") end
end

local function rewardStep()
    if rewardBusy then return end
    rewardBusy = true
    task.spawn(function()
        local ok, err = pcall(function()
            local rewards = RS.Remotes.Commerce.Rewards
            local data = rewards.GetPlaytimeRewards:InvokeServer()
            if not S.Enabled or type(data) ~= "table" then return end
            local config = require(RS.Config.Rewards.PlaytimeRewardsConfig)
            for index, reward in ipairs(config.Rewards) do
                if not S.Enabled then break end
                if not ((data.Claimed or {})[index] or (data.Claimed or {})[tostring(index)])
                    and (tonumber(data.PlaySeconds) or 0) >= (tonumber(reward.RequiredSeconds) or math.huge) then
                    local result = rewards.ClaimPlaytimeReward:InvokeServer(index)
                    if type(result) == "table" and result.Success then S.Actions += 1 end
                    if type(result) == "table" and result.State then data = result.State end
                end
            end
            if S.Enabled then status("Eligible rewards claimed · " .. S.Actions) end
        end)
        rewardBusy = false
        if not ok and S.Enabled then status("Reward check failed · " .. tostring(err)) end
    end)
end

local function trackerStep()
    if MODE == "cooldown" then
        if not dashHandler then dashHandler = nativeDash() end
        if not dashHandler then status("Dash cooldown interface unavailable"); return end
        local values = debug.getupvalues(dashHandler)
        -- Verified native dash closure positions 5 and 6 are cooldown-active and unlocked.
        if type(values[5]) ~= "boolean" or type(values[6]) ~= "boolean" then
            status("Dash state layout changed"); return
        end
        local text = values[5] and "cooldown active" or (values[6] and "ready" or "locked")
        local character = LP.Character
        local timers = {}
        if character then
            local now = workspace:GetServerTimeNow()
            for name, value in pairs(character:GetAttributes()) do
                if name:match("CooldownUntil$") and type(value) == "number" and value > now and value - now < 600 then
                    timers[#timers + 1] = name:gsub("CooldownUntil$", "") .. " " .. math.ceil(value - now) .. "s"
                end
            end
        end
        status("Dash · " .. text .. (#timers > 0 and (" · " .. table.concat(timers, " · ")) or ""))
    end
end

local function stop()
    if powerThreats then powerThreats:Destroy(); powerThreats = nil end
    for _, c in ipairs(connections) do c:Disconnect() end
    table.clear(connections)
    for player in pairs(threatPlayers) do clearThreatPlayer(player) end
    for _, w in pairs(watches) do w.Connection:Disconnect() end
    table.clear(watches)
    table.clear(threats)
    table.clear(markers)
    table.clear(qteCallbacks)
    if qteLibrary and qteLibrary.new == wrappedQteNew then qteLibrary.new = originalQteNew end
    if MODE == "combat" then stopAdvancedCombat() end
    if MODE == "dodgeitem" then stopItemDodge() end
    if folder then folder:Destroy(); folder = nil end
    local h, r = live(S.Moving)
    if h and S.Moving == LP.Character then h:MoveTo(r.Position) end
    S.Moving = nil
    lastDodgeCheck, S.EffectiveCheckIntervalMs = nil, nil
end

function S:SetOption(name, value)
    if name ~= "DodgeReactionMs" then return false, "Unknown Sky Fighters option" end
    local milliseconds = reactionMs(value)
    if not milliseconds then return false, "Expected a finite number" end
    config.DodgeReactionMs = milliseconds
    lastDodgeCheck, self.EffectiveCheckIntervalMs = nil, nil
    return true
end

function S:SetEnabled(enabled)
    self.Generation += 1
    local full = MODE == "qte" and env.__ALLEN_MATCH_combat
    if full and full.Enabled and not full.Destroyed then
        full.QTEEnabled = enabled == true
        self.Status = "Managed by Full Auto Combat"
        return
    end
    local itemOwner = MODE == "dodgeitem" and env.__ALLEN_MATCH_combat
    if itemOwner and itemOwner.Enabled and not itemOwner.Destroyed then
        itemOwner.ItemDodgeEnabled = enabled == true
        self.Status = "Managed by Full Auto Combat"
        return
    end
    self.Enabled = false
    stop()
    if not enabled or self.Destroyed then self.Status = "Off"; return end
    if MODE == "dodge" or MODE == "cooldown" or MODE == "combat" then
        assert(type(getconnections) == "function", "Executor needs native callback inspection")
    end
    if MODE == "qte" then prepareQte() end
    if MODE == "dodgeitem" then
        assert(type(getgc) == "function", "Dodge item inspection needs getgc support")
        prepareItemDodge()
    end
    if MODE == "combat" then
        local ok, err = pcall(function() prepareAdvancedCombat(); prepareQte() end)
        if not ok then stop(); error(err, 0) end
    end
    self.Enabled = true
    if MODE == "dodge" or MODE == "combat" or MODE == "dodgeitem" then
        if powerFactory then
            local ok, detector = pcall(powerFactory, {Players = Players, LocalPlayer = LP,
                ReplicatedStorage = RS, Workspace = workspace, States = States, Now = os.clock,
                Eligible = ThreatPolicy.Eligible,
                IncomingDelay = function() return math.clamp((S.PingMs or 100) / 2000, 0, .25) end,
                OnThreat = function() if wakeItemDodge then wakeItemDodge() end end})
            if not ok then self.Enabled = false; stop(); error(detector, 0) end
            powerThreats = detector
        end
        local event = RS.Remotes.Gameplay.Combat:FindFirstChild("CreateHitbox")
        if event and event:IsA("RemoteEvent") then
            connections[#connections + 1] = event.OnClientEvent:Connect(reportedHitbox)
        end
        prepareThreatWatching()
    end
    prepareVisuals()
    status("Starting " .. MODE)
    local elapsed = 0
    nextScan, nextSlow, nextProfileScan = 0, 0, 0
    connections[#connections + 1] = Run.Heartbeat:Connect(function(dt)
        local frameMs = dt * 1000
        S.FrameMs = S.FrameMs and S.FrameMs * .9 + frameMs * .1 or frameMs
        elapsed += dt
        local defensive = MODE == "combat" or MODE == "dodge" or MODE == "dodgeitem"
        local interval = defensive and config.DodgeReactionMs / 1000 or MODE == "qte" and 1/30 or .1
        local now = os.clock()
        local checkDue = elapsed >= interval
        local scanDue = defensive and now >= nextScan
        -- Watcher attachment has its own 50 ms fallback, even at a slower decision setting.
        -- Native animation callbacks and character-availability hooks still run immediately.
        if not checkDue and not scanDue then return end
        local started = os.clock()
        local ok, err = pcall(function()
            if scanDue then nextScan = now + .05; scanThreats() end
            if not checkDue then return end
            elapsed = 0
            if defensive then
                S.EffectiveCheckIntervalMs = lastDodgeCheck and (now - lastDodgeCheck) * 1000 or nil
                lastDodgeCheck = now
            end
            if MODE == "combat" then combatStep(now); if self.QTEEnabled then qteStep() end
            elseif MODE == "dodge" then defenseStep(now)
            elseif MODE == "dodgeitem" then itemDodgeStep(now)
            elseif MODE == "qte" then qteStep(now)
            elseif now >= nextSlow then
                nextSlow = now + (MODE == "rewards" and 15 or 1)
                if MODE == "esp" then espStep()
                elseif MODE == "rewards" then rewardStep()
                else trackerStep() end
            end
        end)
        S.MaxStepMs = math.max(S.MaxStepMs or 0, (os.clock() - started) * 1000)
        if not ok then self:SetEnabled(false); self.Status = "Stopped · " .. tostring(err); warn("[Match " .. MODE .. "] " .. tostring(err)) end
    end)
end

function S:GetSnapshot()
    local full = MODE == "qte" and env.__ALLEN_MATCH_combat
    if full and full.Enabled and not full.Destroyed then return {Enabled = full.QTEEnabled, Status = "Managed by Full Auto Combat"} end
    local itemOwner = MODE == "dodgeitem" and env.__ALLEN_MATCH_combat
    if itemOwner and itemOwner.Enabled and not itemOwner.Destroyed then
        return {Enabled = itemOwner.ItemDodgeEnabled, Status = "Managed by Full Auto Combat",
            DodgeReactionMs = config.DodgeReactionMs, EffectiveCheckIntervalMs = itemOwner.EffectiveCheckIntervalMs,
            FrameMs = itemOwner.FrameMs}
    end
    return {Enabled = self.Enabled, Status = self.Status, Actions = self.Actions,
        Decision = self.Decision, Target = self.TargetName, ObservedAttacks = self.ObservedAttacks,
        AttackRequests = self.AttackRequests, DashRequests = self.DashRequests, JumpRequests = self.JumpRequests,
        ConfirmedAttacks = self.ConfirmedAttacks, ConfirmedDashes = self.ConfirmedDashes,
        DashPunchRequests = self.DashPunchRequests, ConfirmedDashPunches = self.ConfirmedDashPunches,
        MotorFrames = self.MotorFrames, MovedStuds = self.MovedStuds, ConfirmedJumps = self.ConfirmedJumps,
        Navigation = self.Navigation, QTEPresses = self.Actions,
        ItemRequests = self.ItemRequests, ItemAccepted = self.ItemAccepted, ItemDodged = self.ItemDodged,
        ItemMissed = self.ItemMissed, ItemStatus = self.ItemStatus,
        DodgeRevision = self.DodgeRevision, ThreatStatus = self.ThreatStatus, InstantChecks = self.InstantChecks,
        DodgeReactionMs = config.DodgeReactionMs, EffectiveCheckIntervalMs = self.EffectiveCheckIntervalMs,
        PingMs = self.PingMs, FrameMs = self.FrameMs,
        DamageObserved = self.DamageObserved, MaxStepMs = self.MaxStepMs}
end
function S:Destroy()
    self:SetEnabled(false)
    self.Destroyed = true
    if env[key] == self then env[key] = nil end
end
env[key] = S
return S

end
]====],
SkyProtection=[====[
assert(game.GameId == 8366716517, "Open Sky Fighters")
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local LP = Players.LocalPlayer
local States = require(game.ReplicatedStorage.Modules.Gameplay.CharacterStateController)
local Policy = (function()
local Policy = {}
function Policy.ShouldRescue(s)
    if not s.Alive or s.Restricted or not s.Safe or s.SafeAge > 8 or s.SinceRescue < 1 then return false end
    if s.Distance > 100 or s.Drop < 4 or s.VerticalSpeed > -12 then return false end
    return s.Hazard or not s.FloorAhead
end
return Policy

end)()
local env = getgenv()
local key = "__ALLEN_SKY_antifall"
if env[key] then env[key]:Destroy() end
local S = {HubOnly=true, Enabled=false, Destroyed=false, Status="Off", Actions=0}
local connection, character, humanoid, root, safe, lastRescue = nil,nil,nil,nil,nil,-math.huge
local elapsed = 0
local function restricted(c)
    return States.HasAny(c,{"CombatDisabled","CutsceneActive","CameraControlDisabled"})
end
local function bind()
    if LP.Character~=character then
        character=LP.Character;safe=nil
        humanoid=character and character:FindFirstChildOfClass("Humanoid")
        root=character and character:FindFirstChild("HumanoidRootPart")
    end
    if character then
        humanoid=character:FindFirstChildOfClass("Humanoid")
        root=character:FindFirstChild("HumanoidRootPart")
    end
    return humanoid and root and humanoid.Health>0 and character.Parent
end
local function antiFall(now)
    if restricted(character) then safe=nil;S.Status="Waiting for round / cutscene";return end
    local exclude={character}
    for _,p in ipairs(Players:GetPlayers()) do if p.Character then exclude[#exclude+1]=p.Character end end
    local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances=exclude;params.RespectCanCollide=true
    local hit=workspace:Raycast(root.Position,Vector3.new(0,-18,0),params)
    local function hazard(part)return part and (part.Name=="FallPart" or part.Name=="FallKillPart")end
    local grounded=hit and hit.Normal.Y>.65 and not hazard(hit.Instance)
        and (root.Position-hit.Position).Magnitude<=humanoid.HipHeight+4
        and math.abs(root.AssemblyLinearVelocity.Y)<8
        and not States.HasAny(character,{"Ragdolled","Stunned"})
    if grounded then
        safe={Part=hit.Instance,Relative=hit.Instance.CFrame:ToObjectSpace(root.CFrame),At=now}
    end
    if safe and (not safe.Part.Parent or not safe.Part.CanCollide) then safe=nil end
    if not safe then S.Status="Waiting for safe ground";return end
    local destination=safe.Part.CFrame*safe.Relative
    local predicted=root.Position+root.AssemblyLinearVelocity*.15
    local ahead=workspace:Raycast(predicted,Vector3.new(0,-18,0),params)
    if Policy.ShouldRescue({Alive=true,Restricted=false,Safe=true,SafeAge=now-safe.At,
        SinceRescue=now-lastRescue,Distance=(root.Position-destination.Position).Magnitude,
        Drop=destination.Position.Y-root.Position.Y,VerticalSpeed=root.AssemblyLinearVelocity.Y,
        Hazard=hit and hazard(hit.Instance) or ahead and hazard(ahead.Instance),
        FloorAhead=ahead and not hazard(ahead.Instance) and ahead.Normal.Y>.6}) then
        -- Return only to verified ground; never dash or activate a power.
        root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero
        character:PivotTo(destination*root.CFrame:Inverse()*character:GetPivot())
        lastRescue=now;S.Actions+=1;S.Status="Returned to last safe surface"
    else S.Status="Safe surface recorded" end
end
function S:SetEnabled(enabled)
    self.Enabled=false
    if connection then connection:Disconnect();connection=nil end
    safe=nil;character=nil
    if not enabled or self.Destroyed then self.Status="Off";return end
    self.Enabled=true;self.Status="Starting"
    connection=Run.Heartbeat:Connect(function(dt)
        elapsed+=dt;if elapsed<1/30 then return end;elapsed=0
        local ok,err=pcall(function()
            if not bind() then safe=nil;self.Status="Waiting for character";return end
            antiFall(os.clock())
        end)
        if not ok then self:SetEnabled(false);self.Status="Stopped · "..tostring(err) end
    end)
end
function S:GetSnapshot()return {Enabled=self.Enabled,Status=self.Status,Actions=self.Actions}end
function S:Destroy()
    self:SetEnabled(false);self.Destroyed=true
    if env[key]==self then env[key]=nil end
end
env[key]=S
return S

]====],
SkyPlatforms=[====[
assert(game.GameId==8366716517,"Open Sky Fighters")
local Run=game:GetService("RunService")
local env=getgenv()
local key="__ALLEN_SKY_safeplatforms"
if env[key]then env[key]:Destroy()end
local S={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Count=0}
local folder,connection
local floors={}
local function deckFor(model)
    local main=model:FindFirstChild("MainPlatform",true)
    if main and main:IsA("BasePart")and main.CanCollide then return main end
    local best,top
    for _,p in ipairs(model:GetDescendants())do
        if p:IsA("BasePart")and p.CanCollide and p.Size.X>=40 and p.Size.Z>=40
            and p.CFrame.UpVector:Dot(Vector3.yAxis)>.98 then
            local y=p.Position.Y+p.Size.Y/2
            if not top or y>top then best,top=p,y end
        end
    end
    return best
end
local function geometry(deck)
    local cf,size=deck.CFrame,deck.Size
    if cf.UpVector:Dot(Vector3.yAxis)<.98 then return end
    local minX,minZ,maxX,maxZ=math.huge,math.huge,-math.huge,-math.huge
    for _,x in ipairs({-.5,.5})do for _,z in ipairs({-.5,.5})do
        local p=cf:PointToWorldSpace(Vector3.new(size.X*x,size.Y/2,size.Z*z))
        minX,minZ=math.min(minX,p.X),math.min(minZ,p.Z)
        maxX,maxZ=math.max(maxX,p.X),math.max(maxZ,p.Z)
    end end
    if maxX-minX>180 or maxZ-minZ>180 then return end
    -- Keep the extension a tiny step below the real arena to avoid z-fighting.
    return CFrame.new((minX+maxX)/2,deck.Position.Y+size.Y/2-.42,(minZ+maxZ)/2),
        Vector3.new(maxX-minX+24,.6,maxZ-minZ+24)
end
local function refresh()
    local map=workspace:FindFirstChild("Map")
    local platforms=map and map:FindFirstChild("Platforms")
    local count=0
    local minX,minZ,maxX,maxZ,y=math.huge,math.huge,-math.huge,-math.huge,math.huge
    if platforms then
        for _,name in ipairs({"SquarePillar","CirclePlatform","TrianglePlatform"})do
            local model=platforms:FindFirstChild(name)
            local deck=model and deckFor(model)
            local cf,size
            if deck then cf,size=geometry(deck)end
            if cf then
                minX=math.min(minX,cf.X-size.X/2);maxX=math.max(maxX,cf.X+size.X/2)
                minZ=math.min(minZ,cf.Z-size.Z/2);maxZ=math.max(maxZ,cf.Z+size.Z/2)
                y=math.min(y,cf.Y);count+=1
            end
        end
    end
    if count==0 then
        if floors.Arena then floors.Arena:Destroy();floors.Arena=nil end
        S.Count=0;S.Status="Waiting for arena platforms";return
    end
    local p=floors.Arena
    if not p then
        p=Instance.new("Part");p.Name="WholeArenaStudFloor"
        p.Anchored=true;p.CanCollide=true;p.CanTouch=false;p.CanQuery=false
        p.CastShadow=false;p.Material=Enum.Material.Plastic
        p.Color=Color3.fromRGB(112,126,140);p.Transparency=.45
        p.TopSurface=Enum.SurfaceType.Studs;p.BottomSurface=Enum.SurfaceType.Smooth
        p.CustomPhysicalProperties=PhysicalProperties.new(.7,.65,0,100,100)
        p.Parent=folder;floors.Arena=p
    end
    p.Size=Vector3.new(maxX-minX+100,.6,maxZ-minZ+100)
    p.CFrame=CFrame.new((minX+maxX)/2,y,(minZ+maxZ)/2)
    S.Count=count;S.Status="Whole-arena stud floor active"

end
function S:SetEnabled(enabled)
    self.Enabled=false
    if connection then connection:Disconnect();connection=nil end
    if folder then folder:Destroy();folder=nil end
    table.clear(floors);self.Count=0
    if not enabled or self.Destroyed then self.Status="Off";return end
    folder=Instance.new("Folder");folder.Name="AllenSkySafePlatforms";folder.Parent=workspace
    self.Enabled=true
    local elapsed=0
    connection=Run.Heartbeat:Connect(function(dt)
        elapsed+=dt;if elapsed<.5 then return end;elapsed=0
        local ok,err=pcall(refresh)
        if not ok then self:SetEnabled(false);self.Status="Stopped · "..tostring(err)end
    end)
    local ok,err=pcall(refresh)
    if not ok then self:SetEnabled(false);error(err,0)end
end
function S:GetSnapshot()return{Enabled=self.Enabled,Status=self.Status,Count=self.Count}end
function S:Destroy()
    self:SetEnabled(false);self.Destroyed=true
    if env[key]==self then env[key]=nil end
end
env[key]=S
return S

]====],
PA=[====[
assert(game.GameId==4557322431,"Open Project: Afternight")
local env=getgenv()
if env.__ALLEN_PA_AUTOPLAY then env.__ALLEN_PA_AUTOPLAY:Destroy()end
local S={HubOnly=true,Enabled=false,Destroyed=false,Status="Off"}
local engine
local function findEngine()
 assert(type(getgc)=="function","Executor needs getgc support")
 local found
 for _,v in ipairs(getgc(true))do
  if type(v)=="table"and type(rawget(v,"GetAutoplay"))=="function"and type(rawget(v,"SetAutoplay"))=="function"then
   assert(not found,"Multiple gameplay engines found; reload the game")
   found=v
  end
 end
 assert(found,"Gameplay engine not ready")
 return found
end
function S:SetEnabled(on)
 if self.Destroyed then return end
 if on then engine=findEngine();engine.SetAutoplay(true);self.Enabled=engine.GetAutoplay()==true;assert(self.Enabled,"Native botplay did not enable")
 else if engine then engine.SetAutoplay(false)end;self.Enabled=false end
 self.Status=self.Enabled and "Native botplay ON · game scoring rules apply"or"Off"
end
function S:GetSnapshot()
 if engine then self.Enabled=engine.GetAutoplay()==true end
 return {Enabled=self.Enabled,Status=self.Enabled and "Native botplay ON · game scoring rules apply"or"Off"}
end
function S:Destroy()
 if self.Destroyed then return end
 self:SetEnabled(false);self.Destroyed=true
 if env.__ALLEN_PA_AUTOPLAY==self then env.__ALLEN_PA_AUTOPLAY=nil end
end
env.__ALLEN_PA_AUTOPLAY=S
return S

]====],
UBGCombat=[====[
-- Untitled Boxing Game native-action auto combat. Starts OFF; one hub switch.
-- No simulated keyboard/mouse input, raw remote replay, stat edits or teleports.
assert(game.GameId==4730278139,"Open Untitled Boxing Game")
local Policy=(function()
local P={}
function P.Decide(s)
    if not s.Match then return "wait"end
    if s.Disabled then return "recover"end
    if s.Threat then
        -- Ordinary lights are cheaper to guard; reserve a fresh dodge for heavier danger.
        if s.ThreatKind=="Light"and s.CanBlock and s.Block>.35 then return "block"end
        if s.CanDash and s.CanAffordDash~=false and s.Stamina>.25 and s.FreshThreat then return "dodge"end
        if s.CanBlock and s.Block>.12 then return "block"end
        return "retreat"
    end
    local restingDistance=s.RestDistance or s.Reach+3
    if s.RecoveringStamina or s.Stamina<.22 or s.Health<.3 and s.Stamina<.55 then
        return s.Distance>=restingDistance and "rest"or"retreat"
    end
    -- A recognized approaching contact should not be met with a fresh attack startup.
    if s.Windup then
        if s.CanBlock and s.Block>.12 then return "block"end
        return s.Distance<s.Reach+2 and "retreat"or"circle"
    end
    if s.Distance>s.Reach then return "approach"end
    if s.Distance<2.1 then return "space"end
    if not s.CanPunch or s.OpponentDashing then return "circle"end
    local opening=s.Opening or 0
    local heavyStartup=s.HeavyStartup or .45
    local ultimateStartup=s.UltimateStartup or .65
    if s.Ultimate>=100 and s.CanAffordUltimate~=false and s.Stamina>.5
        and opening>=ultimateStartup+.1 and s.Distance<s.Reach-.3 then return "ultimate"end
    if s.CanAffordHeavy~=false and s.Stamina>.58 and(opening>=heavyStartup+.1
        or s.OpponentBlocking and s.OpponentBlock<.25)then return "heavy"end
    if s.CanAffordLight~=false and s.Stamina>.3 then return "light"end
    return "circle"
end
return P

end)()
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local UIS=game:GetService("UserInputService")
local LP=Players.LocalPlayer
local env=getgenv()
if env.__ALLEN_UBG_COMBAT then env.__ALLEN_UBG_COMBAT:Destroy()end
local S={Version="1.1",HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Attacks=0,Dodges=0,Blocks=0,
    ConfirmedAttacks=0,ConfirmedDodges=0,ConfirmedGuards=0,BlockedRoutes=0,RejectedGuards=0,
    MaxStepMs=0,Generation=0,Desired=Vector3.zero,Threats={},LastAttack=-math.huge,LastDash=-math.huge,
    LastUltimate=-math.huge,LastEquip=-math.huge,Decision="wait"}
local connection,enemyConnection,ownConnection,native,styles,phases,broadcast,controls,originalMove,rawMove,moveShim
local currentTarget,currentCharacter,currentStyle,profileMap,blockCommand
local lockLease,ownProfileMap,ownBoundCharacter,ownStyle=nil,nil,nil,nil
local nextGuardAt,guardRequestedAt=0,nil
local function value(folder,name,default)
    local v=folder and folder:FindFirstChild(name)
    return v and v.Value or default
end
local function flag(folder,name)
    local v=folder and folder:FindFirstChild(name);return v and v.Value==true or false
end
local function stateFor(name)
    local states=workspace:FindFirstChild("States");local s=states and states:FindFirstChild(name)
    return s,s and s:FindFirstChild("CharacterData"),s and s:FindFirstChild("Occupied"),s and s:FindFirstChild("PlayerData")
end
local function live(c)
    local h=c and c:FindFirstChildOfClass("Humanoid");local r=c and c:FindFirstChild("HumanoidRootPart")
    if c and c.Parent and h and h.Health>0 and r then return h,r end
end
local function resolveOpponent(v)
    if typeof(v)=="Instance"then if v:IsA("Player")then return v.Character elseif v:IsA("Model")then return v end end
    local liveFolder=workspace:FindFirstChild("Live")
    return type(v)=="string"and liveFolder and liveFolder:FindFirstChild(v)or nil
end
local function setBlock(on)
    if blockCommand==on then return end
    blockCommand=on
    if native then native.SetBlock:Fire(on)end
    if on then S.Blocks+=1;guardRequestedAt=os.clock();S.GuardObserved=false
    else
        if guardRequestedAt then nextGuardAt=os.clock()+(S.BlockDebounce or .3)end
        guardRequestedAt=nil;S.GuardObserved=false
    end
end
local function releasePunch()
    if native then
        native.TryPunch:Fire({StopHoldingDownHeavy=true,InputType="Heavy"})
        native.TryPunch:Fire({StopHoldingDownHeavy=true,InputType="Light"})
    end
end
local function releaseTarget()
    if enemyConnection then enemyConnection:Disconnect();enemyConnection=nil end
    table.clear(S.Threats);currentTarget=nil;profileMap=nil;currentStyle=nil
    if lockLease then
        local slot=lockLease.Slot
        if slot.Parent and slot.Value==lockLease.Target then slot.Value=lockLease.Original end
        lockLease=nil
    end
    S.Desired=Vector3.zero;S.RecoveringStamina=false;S.PendingAttack=nil;S.PendingDash=nil;S.WasRecovering=false;S.WakeupGuardUntil=nil
end
local function profileStyle(style)
    local info=styles[style];local map={};if type(info)~="table"then return map end
    local defaultReach=math.clamp(((info.HitboxInfo and info.HitboxInfo.Size and info.HitboxInfo.Size.Z)or 2.9)+2.5,4,9)
    local visited=0
    local function walk(t,defaults,kind,depth,seen)
        if type(t)~="table"or depth>4 or seen[t]or visited>=500 then return end;seen[t]=true;visited+=1
        if t.AnimId then
            local id=tostring(t.AnimId):match("%d+")
            if id then map[id]={Kind=kind,Contact=tonumber(t.LandedFrame)or tonumber(t.Startup)or tonumber(defaults.Startup)or .25,
                Reach=defaultReach,Recovery=tonumber(t.MaxTime)or tonumber(defaults.MaxTime)or .75}end
        end
        local n=0;for _,v in pairs(t)do n+=1;if n>100 then break end;if type(v)=="table"then walk(v,defaults,kind,depth+1,seen)end end
    end
    walk(info.Combos,info.DefaultPunchInfo or {},"Light",0,{})
    walk(info.HeavyAttacks,info.HeavyAttacks and info.HeavyAttacks.DefaultPunchInfo or {},"Heavy",0,{})
    walk(info.UltimateInfo,info.UltimateInfo and info.UltimateInfo.DefaultPunchInfo or {},"Ultimate",0,{})
    return map
end
local function trackAttack(track)
    local id=track.Animation and track.Animation.AnimationId:match("%d+")
    local profile=id and profileMap and profileMap[id]
    if profile then
        if #S.Threats>=12 then table.remove(S.Threats,1)end
        S.Threats[#S.Threats+1]={Track=track,Profile=profile,Expires=os.clock()+4,Defended=false}
    end
end
local function bindTarget(target,style)
    local changed=currentTarget~=target
    if changed then
        releaseTarget();currentTarget=target
        local h=target:FindFirstChildOfClass("Humanoid");local a=h and h:FindFirstChildOfClass("Animator")
        if a then enemyConnection=a.AnimationPlayed:Connect(trackAttack)end
    end
    if currentStyle~=style then currentStyle=style;profileMap=profileStyle(style)end
    if changed then local h=target:FindFirstChildOfClass("Humanoid");local a=h and h:FindFirstChildOfClass("Animator");if a then
        for i,tr in ipairs(a:GetPlayingAnimationTracks())do if i>16 then break end;trackAttack(tr)end
    end end
end
local function safeMove(worldDirection,root,target)
    local flat=Vector3.new(worldDirection.X,0,worldDirection.Z)
    local amount=math.min(1,flat.Magnitude)
    if amount<.05 then return Vector3.zero end
    flat=flat.Unit
    local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={workspace:FindFirstChild("Live")or LP.Character,target};params.RespectCanCollide=true
    local point=root.Position+flat*3
    if workspace:Raycast(root.Position,flat*3,params)then return Vector3.zero end
    local floor=workspace:Raycast(point+Vector3.new(0,2,0),Vector3.new(0,-9,0),params)
    if not floor or floor.Normal.Y<.6 then return Vector3.zero end
    local localDirection=CFrame.lookAt(root.Position,Vector3.new(target.PrimaryPart.Position.X,root.Position.Y,target.PrimaryPart.Position.Z)):VectorToObjectSpace(flat)
    return Vector3.new(localDirection.X,0,localDirection.Z)*amount
end
local function chooseMove(candidates,root,target)
    for i,candidate in ipairs(candidates)do
        local direction=safeMove(candidate,root,target)
        if direction.Magnitude>.05 then return direction,i end
    end
    S.BlockedRoutes+=1;return Vector3.zero,0
end
local function bindOwn(c,style)
    if ownBoundCharacter==c and ownStyle==style then return end
    if ownConnection then ownConnection:Disconnect();ownConnection=nil end
    ownBoundCharacter=c;ownStyle=style;ownProfileMap=profileStyle(style)
    local h=c:FindFirstChildOfClass("Humanoid");local a=h and h:FindFirstChildOfClass("Animator")
    if a then ownConnection=a.AnimationPlayed:Connect(function(track)
        local id=track.Animation and track.Animation.AnimationId:match("%d+")
        local pending=S.PendingAttack
        if id and ownProfileMap[id]and pending and not pending.Observed and os.clock()-pending.Time<.65 then
            pending.Observed=true;S.ConfirmedAttacks+=1
        end
    end)end
end
local function requestPunch(kind,now)
    if now-S.LastAttack<.36 then return end
    if kind=="ultimate"and now-S.LastUltimate<2 then return end
    setBlock(false);S.LastAttack=now
    S.PendingAttack={Time=now,Kind=kind,Observed=false}
    if kind=="ultimate"then native.TryPunch:Fire({IsUltimate=true});S.LastUltimate=now
    elseif kind=="heavy"then native.TryPunch:Fire({IsHeavy=true})
    else native.TryPunch:Fire()end
    S.Attacks+=1
    local generation=S.Generation
    task.delay(.1,function()if generation==S.Generation then releasePunch()end end)
end
local function step()
    local now=os.clock();S.Desired=Vector3.zero
    local c=LP.Character;local h,r=live(c)
    local _,cd,occupied,pd=stateFor(LP.Name)
    if not h or not cd or not occupied then setBlock(false);releaseTarget();S.Status="Waiting for character combat state";return end
    if currentCharacter~=c then releaseTarget();currentCharacter=c;releasePunch();blockCommand=nil end
    local actualGuard=flag(cd,"Blocking")or flag(occupied,"Blocking")
    if blockCommand and actualGuard and not S.GuardObserved then S.GuardObserved=true;S.ConfirmedGuards+=1 end
    if blockCommand and not actualGuard and guardRequestedAt and now-guardRequestedAt>.3 then
        S.RejectedGuards+=1;setBlock(false)
    end
    if S.PendingDash then
        local pending=S.PendingDash
        if pending.Character~=c or now-pending.Time>.5 then S.PendingDash=nil
        elseif flag(cd,"Dashing")or flag(occupied,"Dashing")or c:GetAttribute("LocalDashTime")~=pending.Before then
            S.ConfirmedDodges+=1;S.PendingDash=nil
        end
    end
    if UIS:GetFocusedTextBox()then setBlock(false);S.Status="Paused while typing";return end
    local menu=workspace:FindFirstChild("CurrentMenu")
    if menu and menu.Value~=""then setBlock(false);releaseTarget();S.Status="Paused while menu is open";return end
    local target=resolveOpponent(value(cd,"Opponent"))
    local oh,other=live(target)
    if not target or target==c or not oh or not other or not target.PrimaryPart then
        setBlock(false);releaseTarget();S.Status="Waiting for active match opponent";return
    end
    local _,ocd,ooccupied,opd=stateFor(target.Name)
    if not ocd then setBlock(false);S.Status="Opponent state unavailable";return end
    local styleName=value(pd,"Style","Basic");local opponentStyle=value(opd,"Style","Basic")
    bindTarget(target,opponentStyle);bindOwn(c,styleName)
    local forced=flag(occupied,"ForceMove")or c:GetAttribute("Rooted")or c:GetAttribute("SpecialHoldRooted")
    local blocked=forced or flag(cd,"Cutscene")or flag(cd,"Stunned")or flag(occupied,"Stunned")or flag(occupied,"Spectating")
        or flag(pd,"Disable")or flag(cd,"Toxic")or value(cd,"Health",100)<=0 or c:GetAttribute("StaminaBroken")
    if blocked then S.WasRecovering=true;setBlock(false);S.Decision="recover";S.Status="Waiting for stun / knockdown / cutscene recovery";return end
    if S.WasRecovering then S.WakeupGuardUntil=now+.18;S.WasRecovering=false end
    if flag(ocd,"Cutscene")or value(ocd,"Health",100)<=0 then setBlock(false);S.Status="Waiting for opponent recovery";return end
    if not flag(cd,"Equipped")then
        if now-S.LastEquip>1 then native.TrySwitchEquip:Fire();S.LastEquip=now end
        S.Status="Waiting for native combat equip";return
    end
    local locked=occupied:FindFirstChild("LockedOn")
    if locked and locked.Value~=target then
        if not lockLease then lockLease={Slot=locked,Original=locked.Value,Target=target}end
        locked.Value=target
    end
    local delta=other.Position-r.Position;local flat=Vector3.new(delta.X,0,delta.Z)
    local distance=flat.Magnitude
    if distance<.01 or distance>80 then setBlock(false);S.Status="Opponent outside controlled range";return end
    local toward=flat.Unit;local side=toward:Cross(Vector3.yAxis)
    local facing=other.CFrame.LookVector:Dot(-toward)>.35 and math.abs(delta.Y)<5
    local threatening,fresh,selected=false,false,nil
    local opponentRecovering,opening,windup=false,0,false
    local ownInfo=styles[styleName]or styles.Basic
    local lightInfo=ownInfo.DefaultPunchInfo or {}
    local heavyInfo=ownInfo.HeavyAttacks and ownInfo.HeavyAttacks.DefaultPunchInfo or {}
    local ultimateInfo=ownInfo.UltimateInfo and ownInfo.UltimateInfo.DefaultPunchInfo or {}
    local dashInfo=ownInfo.DashInfo and ownInfo.DashInfo.DefaultInfo or {}
    local coreInfo=ownInfo.CoreInfo or {}
    local lightStartup=tonumber(lightInfo.Startup)or .2
    local heavyStartup=tonumber(heavyInfo.Startup)or .5
    local ultimateStartup=tonumber(ultimateInfo.Startup)or .65
    S.BlockDebounce=tonumber(coreInfo.BlockDebounce)or .3
    local dashInterval=math.clamp((tonumber(dashInfo.DashDelay)or .65)+(tonumber(dashInfo.DashStartup)or .05),.35,1.5)
    for i=#S.Threats,1,-1 do
        local t=S.Threats[i];local tr=t.Track
        if not tr.IsPlaying or now>t.Expires then table.remove(S.Threats,i)
        else
            local eta=(t.Profile.Contact-tr.TimePosition)/math.max(.1,tr.Speed)
            local recovering=phases.IsInRecovery(tr)==true
            if recovering then
                opponentRecovering=true
                opening=math.max(opening,math.max(0,((tonumber(tr.Length)or t.Profile.Recovery)-tr.TimePosition)/math.max(.1,tr.Speed)))
            end
            if not recovering and facing and distance<=t.Profile.Reach+1.5 and eta>0 and eta<=lightStartup+.15 then windup=true end
            if not recovering and facing and distance<=t.Profile.Reach+1.5 and eta<=.24 and eta>=-.15 then
                threatening=true
                if not selected or eta<selected.Eta then selected={Threat=t,Eta=eta};fresh=not t.Defended end
            end
        end
    end
    if not threatening and target:GetAttribute("Punching")and facing and distance<5.5 and #S.Threats==0 then threatening=true end
    local stamina=value(cd,"Stamina",0)/math.max(1,value(cd,"MaxStamina",100))
    local healthRatio=value(cd,"Health",100)/math.max(1,value(cd,"MaxHealth",100))
    local reserve=healthRatio<.3 and .8 or .65
    if stamina<.3 or healthRatio<.3 and stamina<.55 then S.RecoveringStamina=true
    elseif stamina>=reserve then S.RecoveringStamina=false end
    local ownBlock=value(cd,"BlockEnergy",0)/math.max(1,value(cd,"MaxBlockEnergy",50))
    local reach=math.clamp(((ownInfo.HitboxInfo and ownInfo.HitboxInfo.Size and ownInfo.HitboxInfo.Size.Z)or 2.9)+2.2,3.8,8)
    local ownPunch=flag(occupied,"Punching")
    local movementLocked=phases.IsMovementLocked(c)
    local staminaPoints=value(cd,"Stamina",0)
    local dashCost=tonumber(dashInfo.Stamina)or 10
    local reserveCost=dashCost+3
    local threatKind=selected and selected.Threat.Profile.Kind or "Unknown"
    local snapshot={Match=true,Disabled=false,Threat=threatening,FreshThreat=fresh,
        CanDash=not flag(occupied,"Dashing")and not ownPunch and not movementLocked and now-S.LastDash>dashInterval
            and not c:HasTag("DashDisabled")and not c:GetAttribute("NoDash"),
        CanBlock=flag(occupied,"CanBlock")and not ownPunch and not movementLocked and now>=nextGuardAt
            and not c:HasTag("BlockDisabled")and not coreInfo.NoBlock and not c:GetAttribute("NoBlock")
            and not c:GetAttribute("BlockBroken")and not c:GetAttribute("DempseyRolling")and not c:GetAttribute("SlowMo"),
        ThreatKind=threatKind,Windup=windup or(now<(S.WakeupGuardUntil or 0)and facing and distance<=reach+2),Opening=opening,HeavyStartup=heavyStartup,UltimateStartup=ultimateStartup,
        CanAffordDash=staminaPoints>=dashCost+5,
        CanAffordLight=staminaPoints>=(tonumber(lightInfo.Stamina)or 10)+reserveCost,
        CanAffordHeavy=staminaPoints>=(tonumber(heavyInfo.Stamina)or 20)+reserveCost,
        CanAffordUltimate=staminaPoints>=(tonumber(ultimateInfo.Stamina)or 20)+reserveCost,
        RestDistance=reach+3,
        Stamina=stamina,RecoveringStamina=S.RecoveringStamina,Block=ownBlock,Health=value(cd,"Health",100)/math.max(1,value(cd,"MaxHealth",100)),
        Distance=distance,Reach=reach,CanPunch=flag(occupied,"CanPunch")and not flag(occupied,"Dashing")and not ownPunch,
        OpponentVulnerable=flag(ocd,"Stunned")or opponentRecovering,
        OpponentBlocking=flag(ocd,"Blocking")or flag(ooccupied,"Blocking"),
        OpponentBlock=value(ocd,"BlockEnergy",50)/math.max(1,value(ocd,"MaxBlockEnergy",50)),
        OpponentDashing=flag(ocd,"Dashing")or flag(ooccupied,"Dashing"),Ultimate=value(cd,"UltimateEnergy",0)}
    local decision=Policy.Decide(snapshot);S.Decision=decision
    local direction=Vector3.zero
    local sign=math.floor(now/1.2)%2==0 and 1 or -1
    if decision=="approach"then direction=toward
    elseif decision=="retreat"or decision=="space"then direction=-toward+side*.25*sign
    elseif decision=="circle"then direction=side*sign*.35
    elseif decision=="dodge"then direction=side*sign end
    local candidates={direction}
    if decision=="dodge"then candidates={direction,-direction,-toward}
    elseif decision=="approach"or decision=="retreat"or decision=="space"then
        candidates={direction,direction+side*.7,direction-side*.7}
    elseif decision=="circle"then candidates={direction,-direction}end
    S.Desired=direction.Magnitude>.05 and chooseMove(candidates,r,target)or Vector3.zero
    if decision=="block"then setBlock(true)
    elseif decision=="dodge"then
        setBlock(false)
        if S.Desired.Magnitude>.1 then
            if selected then selected.Threat.Defended=true end
            S.LastDash=now;S.Dodges+=1;S.PendingDash={Character=c,Time=now,Before=c:GetAttribute("LocalDashTime")};native.TryDash:Fire()
        elseif snapshot.CanBlock then setBlock(true)end
    else
        setBlock(false)
        if decision=="light"or decision=="heavy"or decision=="ultimate"then
            local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances={workspace:FindFirstChild("Live")or c};params.RespectCanCollide=true
            if not workspace:Raycast(r.Position,delta,params)then requestPunch(decision,now)end
        end
    end
    S.Status=decision.." · "..target.Name..string.format(" · %.1f studs · %d%% stamina",distance,stamina*100)
end
local function setupNative()
    local folder=RS:FindFirstChild("MobileEvents");assert(folder,"Native action interfaces unavailable")
    local actions={}
    for _,name in ipairs({"TryPunch","TryDash","SetBlock","TrySwitchEquip"})do
        local event=folder:FindFirstChild(name);assert(event and event:IsA("BindableEvent"),"Native action changed: "..name);actions[name]=event
    end
    native=actions
    local modules=RS:FindFirstChild("Modules");assert(modules,"Combat modules unavailable")
    styles=require(modules:FindFirstChild("Styles"));phases=require(modules.Combat:FindFirstChild("AttackAnimationPhases"))
    broadcast=require(modules:FindFirstChild("BroadcastCamera"))
    local playerModule=LP.PlayerScripts:FindFirstChild("PlayerModule");assert(playerModule,"Native movement module unavailable")
    controls=require(playerModule):GetControls();originalMove=controls.GetMoveVector;rawMove=rawget(controls,"GetMoveVector")
    assert(type(originalMove)=="function","Native movement interface changed")
    moveShim=function(self,...)
        if not S.Enabled or not currentTarget or UIS:GetFocusedTextBox()then return originalMove(self,...)end
        local _,_,forcedOccupied=stateFor(LP.Name)
        local c=LP.Character
        if flag(forcedOccupied,"ForceMove")or c and(c:GetAttribute("Rooted")or c:GetAttribute("SpecialHoldRooted"))then return originalMove(self,...)end
        local desired=S.Desired
        local _,_,occupied=stateFor(LP.Name)
        local locked=value(occupied,"LockedOn")
        local x=broadcast.GetCombatMoveVector(Vector3.xAxis,locked)
        local z=broadcast.GetCombatMoveVector(Vector3.zAxis,locked)
        local det=x.X*z.Z-z.X*x.Z
        if math.abs(det)<.01 then return Vector3.zero end
        local vector=Vector3.new((desired.X*z.Z-desired.Z*z.X)/det,0,(x.X*desired.Z-x.Z*desired.X)/det)
        if flag(occupied,"ReverseInputs")then vector=-vector end
        return vector.Magnitude>1 and vector.Unit or vector
    end
    controls.GetMoveVector=moveShim
end
function S:SetEnabled(valueOn)
    if self.Destroyed then return end
    if valueOn~=true then
        self.Enabled=false;self.Generation+=1
        if connection then connection:Disconnect();connection=nil end
        pcall(setBlock,false);pcall(releasePunch);releaseTarget()
        if ownConnection then ownConnection:Disconnect();ownConnection=nil end
        ownBoundCharacter=nil;ownStyle=nil
        if controls and controls.GetMoveVector==moveShim then controls.GetMoveVector=rawMove end
        controls=nil;originalMove=nil;moveShim=nil;self.Status="Off";self.Desired=Vector3.zero
        return
    end
    if self.Enabled then return end
    local ok,err=pcall(setupNative)
    if not ok then self:SetEnabled(false);error(err,0)end
    self.Enabled=true;self.Generation+=1;blockCommand=nil;self.Status="Waiting for active match"
    local elapsed=0
    connection=Run.Heartbeat:Connect(function(dt)
        elapsed+=dt;if elapsed<.05 then return end;elapsed=0
        local started=os.clock();local ok,message=pcall(step)
        local ms=(os.clock()-started)*1000;self.MaxStepMs=math.max(self.MaxStepMs,ms)
        if not ok or ms>50 then
            self:SetEnabled(false);self.Status=not ok and("Stopped: "..tostring(message):sub(1,120))or"Stopped: timing guard"
            warn("[UBG Auto Combat] "..self.Status)
        end
    end)
end
function S:GetSnapshot()return {Version=self.Version,Enabled=self.Enabled,Status=self.Status,Attacks=self.Attacks,Dodges=self.Dodges,Blocks=self.Blocks,Decision=self.Decision,MaxStepMs=self.MaxStepMs,ConfirmedAttacks=self.ConfirmedAttacks,ConfirmedDodges=self.ConfirmedDodges,ConfirmedGuards=self.ConfirmedGuards,RejectedGuards=self.RejectedGuards,BlockedRoutes=self.BlockedRoutes}end
function S:Destroy()
    if self.Destroyed then return end;self:SetEnabled(false);self.Destroyed=true
    if env.__ALLEN_UBG_COMBAT==self then env.__ALLEN_UBG_COMBAT=nil end
end
env.__ALLEN_UBG_COMBAT=S
return S

]====],
AutoQTE=[====[
-- Native combat/struggle shrinking-ring QTEs. Starts OFF, hub switch only.
-- Does not synthesize keys, hook functions, change timing data or replay remotes.
local Policy=(function()
local Policy={}
function Policy.Phase(elapsed,duration)
    if type(elapsed)~="number" or type(duration)~="number" or elapsed~=elapsed or duration~=duration
        or duration<=0 or duration==math.huge then return "invalid" end
    local opens,closes=duration/2.15,duration/1.75
    if elapsed>=closes then return "expired" end
    if elapsed<(opens+closes)*.5 then return "wait" end
    return "hit"
end
return Policy

end)()
assert(game.GameId==7008097940,"Open Ink Game to use Auto QTE")
local Players=game:GetService("Players")
local LP=Players.LocalPlayer
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local env=getgenv()
if env.__ALLEN_INK_AUTO_QTE then env.__ALLEN_INK_AUTO_QTE:Destroy()end
local State={HubOnly=true,Enabled=false,Destroyed=false,Hits=0,Skipped=0,Errors=0,Status="Off",Generation=0,
    Seen=setmetatable({},{__mode="k"})}
local native,connection
local function loadModule()
    local modules=RS:FindFirstChild("Modules")
    local script=modules and modules:FindFirstChild("HBGQTE")
    assert(script and script:IsA("ModuleScript"),"Native ring QTE module is unavailable")
    local module=require(script)
    assert(type(module)=="table" and type(module.ActiveButtons)=="table" and type(module.Pressed)=="function",
        "The native QTE interface changed")
    return module
end
local function visible(object)
    local pg=LP:FindFirstChildOfClass("PlayerGui")
    if typeof(object)~="Instance" or not object:IsA("GuiObject") or not pg or not object:IsDescendantOf(pg)then return false end
    local current=object
    while current and current~=pg do
        if current:IsA("GuiObject") and not current.Visible then return false end
        if current:IsA("ScreenGui") and not current.Enabled then return false end
        current=current.Parent
    end
    return current==pg
end
local function valid(data)
    if type(data)~="table" or not visible(data.Inner) or not visible(data.Outer)then return false end
    if data.Outer:GetAttribute("PressedOnce") or data.Inner:GetAttribute("Failed") or data.Inner:GetAttribute("Tweening")then return false end
    local c=LP.Character;local h=c and c:FindFirstChildOfClass("Humanoid")
    if not h or h.Health<=0 or c:FindFirstChild("Dead")then return false end
    if data.Tag and (typeof(data.Tag)~="Instance" or data.Tag.Parent~=c)then return false end
    return true
end
function State:Step()
    if not self.Enabled or self.Destroyed then return end
    local active=0
    for key,data in pairs(native.ActiveButtons)do
        if type(data)=="table" and not self.Seen[data] and valid(data)then
            active+=1
            local phase=Policy.Phase(type(data.StartedAt)=="number" and tick()-data.StartedAt or nil,data.Duration)
            if phase=="hit"then
                self.Seen[data]=true
                local generation=self.Generation
                local character=LP.Character
                task.spawn(function()
                    if not self.Enabled or generation~=self.Generation or character~=LP.Character
                        or native.ActiveButtons[key]~=data or not valid(data)
                        or Policy.Phase(tick()-data.StartedAt,data.Duration)~="hit"then return end
                    local ok,err=pcall(native.Pressed,false,data)
                    if ok then
                        if data.Outer:GetAttribute("PressedOnce") and not data.Inner:GetAttribute("Failed")then self.Hits+=1 end
                    else
                        self.Errors+=1;self:SetEnabled(false)
                        self.Status="Stopped: "..tostring(err):sub(1,120)
                        warn("[Allen Auto QTE] "..tostring(err))
                    end
                end)
            elseif phase=="expired" or phase=="invalid"then
                self.Seen[data]=true;self.Skipped+=1
            end
        end
    end
    if self.Enabled then self.Status=active>0 and "Timing native ring prompt" or "Waiting for combat / struggle QTE"end
end
function State:SetEnabled(value)
    if self.Destroyed then return end
    value=value==true
    if self.Enabled==value then return end
    if value then native=loadModule()end
    self.Enabled=value;self.Generation+=1
    if connection then connection:Disconnect();connection=nil end
    self.Seen=setmetatable({},{__mode="k"})
    if value then
        self.Status="Waiting for combat / struggle QTE"
        connection=RunService.RenderStepped:Connect(function()
            local ok,err=pcall(self.Step,self)
            if not ok then self.Errors+=1;self:SetEnabled(false);self.Status="Stopped: "..tostring(err):sub(1,120);warn("[Allen Auto QTE] "..tostring(err))end
        end)
    else self.Status="Off"end
end
function State:GetSnapshot()
    return {Enabled=self.Enabled,Status=self.Status,Hits=self.Hits,Skipped=self.Skipped,Errors=self.Errors}
end
function State:Destroy()
    if self.Destroyed then return end
    self:SetEnabled(false);self.Destroyed=true;native=nil
    if env.__ALLEN_INK_AUTO_QTE==self then env.__ALLEN_INK_AUTO_QTE=nil end
end
env.__ALLEN_INK_AUTO_QTE=State
return State

]====],


DalgonaAuto=[====[
local MODE="auto"
-- Headless Dalgona controls. MODE is supplied by the hub build.
-- Uses the validated native Dalgona frame; no remote hooks or input injection.
assert(game.GameId==7008097940,"Open Ink Game to use Dalgona")
assert(type(getconnections)=="function" and debug and type(debug.getupvalues)=="function"
    and type(debug.setupvalue)=="function" and type(debug.info)=="function",
    "Dalgona requires connection and upvalue APIs supported by this executor")
local env=getgenv()
local Players=game:GetService("Players")
local LP=Players.LocalPlayer
local RunService=game:GetService("RunService")
local function connectionAlive(connection)
    if not connection then return false end
    local ok,value=pcall(function()return connection.Connected end)
    -- Executor descriptors may omit Connected; the native cookie is validated below.
    return not ok or value~=false
end
local M=env.__ALLEN_DALGONA_MANAGER
if M and not M.Destroyed and (not M.ConnectionCompat or not M.StopsWhenOff or not M.OneShotAuto) then
    M.Destroyed=true
    pcall(M.DropContext,M)
    if M.Connection then pcall(function()M.Connection:Disconnect()end)end
    for mode,c in pairs(M.Controllers or {})do
        c.Enabled=false;c.Destroyed=true
        local key="__ALLEN_DALGONA_"..mode
        if env[key]==c then env[key]=nil end
    end
    env.__ALLEN_DALGONA_MANAGER=nil;M=nil
end
if not M or M.Destroyed then
    M={Controllers={},Context=nil,NextScan=0,Destroyed=false,ConnectionCompat=true,StopsWhenOff=true,OneShotAuto=true}
    env.__ALLEN_DALGONA_MANAGER=M
    local I={Cookie=3,Outline=6,Player=9,LighterReady=11,LighterModel=12,LighterViewport=13,
        LighterCamera=14,OpenTrack=20,CloseTrack=22,Flame=23,LighterGeneration=24,
        LighterOpen=25,Character=27,Progress=35,Total=36,Allowance=37,Finishing=39,
        Cracks=40,CrackFunction=41,Completed=42,Remote=45,CloseLighter=65,Guard=79}
    local function is(value,class)
        return typeof(value)=="Instance" and value:IsA(class)
    end
    local function enabled(mode)
        local c=M.Controllers[mode];return c and c.Enabled and not c.Destroyed
    end
    local function active()
        local c=LP.Character
        local h=c and c:FindFirstChildOfClass("Humanoid")
        local values=workspace:FindFirstChild("Values")
        local current=values and values:FindFirstChild("CurrentGame")
        return current and current.Value=="Dalgona" and h and h.Health>0 and not c:FindFirstChild("Dead")
    end
    local function write(context,index,value)
        debug.setupvalue(context.Function,index,value)
    end
    local function valid(context)
        return context and connectionAlive(context.Connection) and context.Cookie.Parent and context.Outline.Parent
            and context.Character==LP.Character
    end
    local function releaseGuard(context)
        if context and context.GuardOwned then
            local ok,u=pcall(debug.getupvalues,context.Function)
            if ok and u[I.Guard]==true then pcall(write,context,I.Guard,context.OriginalGuard) end
            context.GuardOwned=false
        end
    end
    local function releaseLighter(context)
        if M.LighterSet then
            if LP:GetAttribute("HasLighter")==true then LP:SetAttribute("HasLighter",M.OriginalLighter) end
            M.LighterSet=false;M.OriginalLighter=nil
        end
        if not context or not context.LighterOwned then return end
        context.LighterOwned=false
        -- Invalidate native animation timers before clearing our temporary lighter.
        local u=debug.getupvalues(context.Function)
        write(context,I.LighterGeneration,(u[I.LighterGeneration] or 0)+2)
        write(context,I.LighterOpen,nil)
        local close=u[I.CloseLighter]
        if type(close)=="function" then
            local values=debug.getupvalues(close)
            local sound=values[8] -- u62, validated against the native close-lighter closure.
            if is(sound,"Sound") then sound:Stop();sound:Destroy();debug.setupvalue(close,8,nil) end
        end
        for _,index in ipairs({I.OpenTrack,I.CloseTrack}) do
            local track=u[index]
            if is(track,"AnimationTrack") then track:Stop(0);track:Destroy() end
            write(context,index,nil)
        end
        for _,index in ipairs({I.LighterModel,I.LighterViewport,I.LighterCamera,I.Flame}) do
            local object=u[index]
            if typeof(object)=="Instance" then object:Destroy() end
            write(context,index,nil)
        end
        write(context,I.LighterReady,nil)
    end
    function M:DropContext()
        local context=self.Context
        pcall(releaseGuard,context);pcall(releaseLighter,context)
        self.Context=nil
    end
    local function scan()
        for _,connection in ipairs(getconnections(RunService.RenderStepped)) do
            local readable,f=pcall(function()return connection.Function end)
            if readable and type(f)=="function" and connectionAlive(connection) then
                local ok,source=pcall(debug.info,f,"s")
                if ok and tostring(source):find("DalgonaClient",1,true) then
                    local success,u=pcall(debug.getupvalues,f)
                    if success and is(u[I.Cookie],"Model") and is(u[I.Outline],"Model")
                        and u[I.Outline].Name==u[I.Cookie].Name.."Outline" and u[I.Player]==LP
                        and u[I.Character]==LP.Character and is(u[I.Remote],"RemoteEvent")
                        and type(u[I.Progress])=="number" and type(u[I.Total])=="number"
                        and u[I.Total]>0 and u[I.Progress]>=0 and u[I.Progress]<=u[I.Total]
                        and type(u[I.Allowance])=="number" and type(u[I.CrackFunction])=="function"
                        and type(u[I.CloseLighter])=="function" and type(u[I.LighterGeneration])=="number" then
                        local crack=debug.getupvalues(u[I.CrackFunction])
                        -- A second closure validates the same outline, cookie, crack counter and remote.
                        if crack[15]==u[I.Cookie] and crack[18]==u[I.Outline] and crack[10]==u[I.Remote]
                            and crack[4]==u[I.Cracks] then
                            return {Function=f,Connection=connection,Cookie=u[I.Cookie],Outline=u[I.Outline],
                                Character=u[I.Character],Shape=u[I.Cookie].Name,BoundAt=os.clock(),
                                Fear=is(crack[5],"NumberValue") and crack[5] or nil,AutoSubmitted=false}
                        end
                    end
                end
            end
        end
    end
    function M:Step()
        if not (enabled("auto") or enabled("lighter") or enabled("anticrack")) or not active() then
            if self.Context or self.LighterSet then self:DropContext() end
            for _,c in pairs(self.Controllers) do if c.Enabled then c.Status="Waiting for Dalgona" end end
            return
        end
        if not valid(self.Context) then
            self:DropContext()
            if os.clock()<self.NextScan then return end
            -- Bound executor introspection when only Auto-complete is running.
            if enabled("auto") and not enabled("lighter") and not enabled("anticrack") then
                local c=self.Controllers.auto
                c.ScanAttempts=(c.ScanAttempts or 0)+1
                if c.ScanAttempts>10 then
                    c:SetEnabled(false)
                    c.Status="Stopped: native controller unavailable; retry during Dalgona"
                    return
                end
            end
            self.NextScan=os.clock()+1;self.Context=scan()
        end
        local context=self.Context
        if not context then
            for _,c in pairs(self.Controllers) do if c.Enabled then c.Status="Waiting for native cookie controller" end end
            return
        end
        -- Avoid repeatedly reading native state during the initial wait.
        if enabled("auto") and not enabled("lighter") and not enabled("anticrack")
            and os.clock()-context.BoundAt<.35 then return end
        local u=debug.getupvalues(context.Function)
        if enabled("anticrack") then
            if not context.GuardOwned then context.OriginalGuard=u[I.Guard];context.GuardOwned=true end
            write(context,I.Guard,true)
            if context.Fear and context.Fear.Value~=0 then context.Fear.Value=0 end
            self.Controllers.anticrack.Status="Wrong-click protection · "..context.Shape
        else releaseGuard(context) end
        if enabled("lighter") then
            if not self.LighterSet then
                self.OriginalLighter=LP:GetAttribute("HasLighter");self.LighterSet=true
                context.LighterOwned=not u[I.LighterReady] and self.OriginalLighter~=true
                LP:SetAttribute("HasLighter",true)
            end
            self.Controllers.lighter.Status=u[I.LighterReady] and "Native lighter ready · hold to use" or "Enabling native lighter"
        elseif self.LighterSet then releaseLighter(context) end
        if enabled("auto") then
            local c=self.Controllers.auto
            local remaining=workspace:GetAttribute("CurrentGameTime")
            if u[I.Finishing] or u[I.Completed] then
                c:SetEnabled(false)
                c.Status=context.AutoSubmitted and "Native completion triggered · awaiting server result" or "Cookie already finished"
            elseif type(remaining)=="number" and remaining<=0 then
                c:SetEnabled(false)
                c.Status="Dalgona timer ended"
            elseif not context.AutoSubmitted and os.clock()-context.BoundAt>=.35 then
                -- The game's next frame performs its own Completed request, visuals and cleanup.
                write(context,I.Progress,u[I.Total])
                context.AutoSubmitted=true;c.Requests+=1
                -- Stop inspecting this closure before native UI teardown.
                c:SetEnabled(false)
                c.Status="Completion requested · "..context.Shape.." · auto stopped"
            end
        end
    end
    local elapsed=0
    local function onFrame(dt)
        if M.Destroyed then return end
        elapsed+=dt;if elapsed<.05 then return end;elapsed=0
        local ok,err=pcall(M.Step,M)
        if not ok then
            for _,c in pairs(M.Controllers)do c.Enabled=false;c.Status="Stopped: "..tostring(err):sub(1,120)end
            M:DropContext();M:SyncEngine();warn("[Allen Dalgona] "..tostring(err))
        end
    end
    function M:SyncEngine()
        local running=enabled("auto")or enabled("lighter")or enabled("anticrack")
        if not running then
            if self.Connection then self.Connection:Disconnect();self.Connection=nil end
            elapsed=0
            if self.Context or self.LighterSet then self:DropContext()end
        elseif not self.Connection then
            elapsed=0;self.Connection=RunService.Heartbeat:Connect(onFrame)
        end
    end
    function M:Create(mode)
        local key="__ALLEN_DALGONA_"..mode
        if self.Controllers[mode] then
            self.Controllers[mode]:SetEnabled(false)
            self.Controllers[mode].Destroyed=true
        end
        local c={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Requests=0}
        function c:SetEnabled(value)
            if self.Destroyed then return end
            value=value==true
            if self.Enabled==value then return end
            self.Enabled=value
            if not self.Enabled then
                if mode=="anticrack" then releaseGuard(M.Context) end
                if mode=="lighter" then releaseLighter(M.Context) end
                self.Status="Off"
            else self.Status="Waiting for Dalgona";self.ScanAttempts=0;M.NextScan=0 end
            M:SyncEngine()
            if self.Enabled then
                local ok,err=pcall(M.Step,M)
                if not ok then
                    self.Enabled=false;self.Status="Stopped: "..tostring(err):sub(1,120)
                    M:DropContext();M:SyncEngine();error(err,0)
                end
            end
        end
        function c:GetSnapshot() return {Enabled=self.Enabled,Status=self.Status,Requests=self.Requests} end
        function c:Destroy()
            if self.Destroyed then return end
            self:SetEnabled(false);self.Destroyed=true
            if M.Controllers[mode]==self then M.Controllers[mode]=nil end
            if env[key]==self then env[key]=nil end
            if not next(M.Controllers) then
                M:DropContext();M.Destroyed=true;if M.Connection then M.Connection:Disconnect();M.Connection=nil end
                if env.__ALLEN_DALGONA_MANAGER==M then env.__ALLEN_DALGONA_MANAGER=nil end
            end
        end
        self.Controllers[mode]=c;env[key]=c
        return c
    end
end
return M:Create(MODE)
]====],
DalgonaLighter=[====[
local MODE="lighter"
-- Headless Dalgona controls. MODE is supplied by the hub build.
-- Uses the validated native Dalgona frame; no remote hooks or input injection.
assert(game.GameId==7008097940,"Open Ink Game to use Dalgona")
assert(type(getconnections)=="function" and debug and type(debug.getupvalues)=="function"
    and type(debug.setupvalue)=="function" and type(debug.info)=="function",
    "Dalgona requires connection and upvalue APIs supported by this executor")
local env=getgenv()
local Players=game:GetService("Players")
local LP=Players.LocalPlayer
local RunService=game:GetService("RunService")
local function connectionAlive(connection)
    if not connection then return false end
    local ok,value=pcall(function()return connection.Connected end)
    -- Executor descriptors may omit Connected; the native cookie is validated below.
    return not ok or value~=false
end
local M=env.__ALLEN_DALGONA_MANAGER
if M and not M.Destroyed and (not M.ConnectionCompat or not M.StopsWhenOff) then
    M.Destroyed=true
    pcall(M.DropContext,M)
    if M.Connection then pcall(function()M.Connection:Disconnect()end)end
    for mode,c in pairs(M.Controllers or {})do
        c.Enabled=false;c.Destroyed=true
        local key="__ALLEN_DALGONA_"..mode
        if env[key]==c then env[key]=nil end
    end
    env.__ALLEN_DALGONA_MANAGER=nil;M=nil
end
if not M or M.Destroyed then
    M={Controllers={},Context=nil,NextScan=0,Destroyed=false,ConnectionCompat=true,StopsWhenOff=true}
    env.__ALLEN_DALGONA_MANAGER=M
    local I={Cookie=3,Outline=6,Player=9,LighterReady=11,LighterModel=12,LighterViewport=13,
        LighterCamera=14,OpenTrack=20,CloseTrack=22,Flame=23,LighterGeneration=24,
        LighterOpen=25,Character=27,Progress=35,Total=36,Allowance=37,Finishing=39,
        Cracks=40,CrackFunction=41,Completed=42,Remote=45,CloseLighter=65,Guard=79}
    local function is(value,class)
        return typeof(value)=="Instance" and value:IsA(class)
    end
    local function enabled(mode)
        local c=M.Controllers[mode];return c and c.Enabled and not c.Destroyed
    end
    local function active()
        local c=LP.Character
        local h=c and c:FindFirstChildOfClass("Humanoid")
        local values=workspace:FindFirstChild("Values")
        local current=values and values:FindFirstChild("CurrentGame")
        return current and current.Value=="Dalgona" and h and h.Health>0 and not c:FindFirstChild("Dead")
    end
    local function write(context,index,value)
        debug.setupvalue(context.Function,index,value)
    end
    local function valid(context)
        return context and connectionAlive(context.Connection) and context.Cookie.Parent and context.Outline.Parent
            and context.Character==LP.Character
    end
    local function releaseGuard(context)
        if context and context.GuardOwned then
            local ok,u=pcall(debug.getupvalues,context.Function)
            if ok and u[I.Guard]==true then pcall(write,context,I.Guard,context.OriginalGuard) end
            context.GuardOwned=false
        end
    end
    local function releaseLighter(context)
        if M.LighterSet then
            if LP:GetAttribute("HasLighter")==true then LP:SetAttribute("HasLighter",M.OriginalLighter) end
            M.LighterSet=false;M.OriginalLighter=nil
        end
        if not context or not context.LighterOwned then return end
        context.LighterOwned=false
        -- Invalidate native animation timers before clearing our temporary lighter.
        local u=debug.getupvalues(context.Function)
        write(context,I.LighterGeneration,(u[I.LighterGeneration] or 0)+2)
        write(context,I.LighterOpen,nil)
        local close=u[I.CloseLighter]
        if type(close)=="function" then
            local values=debug.getupvalues(close)
            local sound=values[8] -- u62, validated against the native close-lighter closure.
            if is(sound,"Sound") then sound:Stop();sound:Destroy();debug.setupvalue(close,8,nil) end
        end
        for _,index in ipairs({I.OpenTrack,I.CloseTrack}) do
            local track=u[index]
            if is(track,"AnimationTrack") then track:Stop(0);track:Destroy() end
            write(context,index,nil)
        end
        for _,index in ipairs({I.LighterModel,I.LighterViewport,I.LighterCamera,I.Flame}) do
            local object=u[index]
            if typeof(object)=="Instance" then object:Destroy() end
            write(context,index,nil)
        end
        write(context,I.LighterReady,nil)
    end
    function M:DropContext()
        local context=self.Context
        pcall(releaseGuard,context);pcall(releaseLighter,context)
        self.Context=nil
    end
    local function scan()
        for _,connection in ipairs(getconnections(RunService.RenderStepped)) do
            local readable,f=pcall(function()return connection.Function end)
            if readable and type(f)=="function" and connectionAlive(connection) then
                local ok,source=pcall(debug.info,f,"s")
                if ok and tostring(source):find("DalgonaClient",1,true) then
                    local success,u=pcall(debug.getupvalues,f)
                    if success and is(u[I.Cookie],"Model") and is(u[I.Outline],"Model")
                        and u[I.Outline].Name==u[I.Cookie].Name.."Outline" and u[I.Player]==LP
                        and u[I.Character]==LP.Character and is(u[I.Remote],"RemoteEvent")
                        and type(u[I.Progress])=="number" and type(u[I.Total])=="number"
                        and u[I.Total]>0 and u[I.Progress]>=0 and u[I.Progress]<=u[I.Total]
                        and type(u[I.Allowance])=="number" and type(u[I.CrackFunction])=="function"
                        and type(u[I.CloseLighter])=="function" and type(u[I.LighterGeneration])=="number" then
                        local crack=debug.getupvalues(u[I.CrackFunction])
                        -- A second closure validates the same outline, cookie, crack counter and remote.
                        if crack[15]==u[I.Cookie] and crack[18]==u[I.Outline] and crack[10]==u[I.Remote]
                            and crack[4]==u[I.Cracks] then
                            return {Function=f,Connection=connection,Cookie=u[I.Cookie],Outline=u[I.Outline],
                                Character=u[I.Character],Shape=u[I.Cookie].Name,BoundAt=os.clock(),
                                Fear=is(crack[5],"NumberValue") and crack[5] or nil,AutoSubmitted=false}
                        end
                    end
                end
            end
        end
    end
    function M:Step()
        if not (enabled("auto") or enabled("lighter") or enabled("anticrack")) or not active() then
            if self.Context or self.LighterSet then self:DropContext() end
            for _,c in pairs(self.Controllers) do if c.Enabled then c.Status="Waiting for Dalgona" end end
            return
        end
        if not valid(self.Context) then
            self:DropContext()
            if os.clock()<self.NextScan then return end
            self.NextScan=os.clock()+.5;self.Context=scan()
        end
        local context=self.Context
        if not context then
            for _,c in pairs(self.Controllers) do if c.Enabled then c.Status="Waiting for native cookie controller" end end
            return
        end
        local u=debug.getupvalues(context.Function)
        if enabled("anticrack") then
            if not context.GuardOwned then context.OriginalGuard=u[I.Guard];context.GuardOwned=true end
            write(context,I.Guard,true)
            if context.Fear and context.Fear.Value~=0 then context.Fear.Value=0 end
            self.Controllers.anticrack.Status="Wrong-click protection · "..context.Shape
        else releaseGuard(context) end
        if enabled("lighter") then
            if not self.LighterSet then
                self.OriginalLighter=LP:GetAttribute("HasLighter");self.LighterSet=true
                context.LighterOwned=not u[I.LighterReady] and self.OriginalLighter~=true
                LP:SetAttribute("HasLighter",true)
            end
            self.Controllers.lighter.Status=u[I.LighterReady] and "Native lighter ready · hold to use" or "Enabling native lighter"
        elseif self.LighterSet then releaseLighter(context) end
        if enabled("auto") then
            local c=self.Controllers.auto
            local remaining=workspace:GetAttribute("CurrentGameTime")
            if u[I.Finishing] or u[I.Completed] then
                c.Status=context.AutoSubmitted and "Native completion triggered · awaiting server result" or "Cookie already finished"
            elseif type(remaining)=="number" and remaining<=0 then
                c.Status="Dalgona timer ended"
            elseif not context.AutoSubmitted and os.clock()-context.BoundAt>=.35 then
                -- The game's next frame performs its own Completed request, visuals and cleanup.
                write(context,I.Progress,u[I.Total])
                context.AutoSubmitted=true;c.Requests+=1
                c.Status="Completing "..context.Shape
            end
        end
    end
    local elapsed=0
    local function onFrame(dt)
        if M.Destroyed then return end
        elapsed+=dt;if elapsed<.05 then return end;elapsed=0
        local ok,err=pcall(M.Step,M)
        if not ok then
            for _,c in pairs(M.Controllers)do c.Enabled=false;c.Status="Stopped: "..tostring(err):sub(1,120)end
            M:DropContext();M:SyncEngine();warn("[Allen Dalgona] "..tostring(err))
        end
    end
    function M:SyncEngine()
        local running=enabled("auto")or enabled("lighter")or enabled("anticrack")
        if not running then
            if self.Connection then self.Connection:Disconnect();self.Connection=nil end
            elapsed=0
            if self.Context or self.LighterSet then self:DropContext()end
        elseif not self.Connection then
            elapsed=0;self.Connection=RunService.Heartbeat:Connect(onFrame)
        end
    end
    function M:Create(mode)
        local key="__ALLEN_DALGONA_"..mode
        if self.Controllers[mode] then
            self.Controllers[mode]:SetEnabled(false)
            self.Controllers[mode].Destroyed=true
        end
        local c={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Requests=0}
        function c:SetEnabled(value)
            if self.Destroyed then return end
            value=value==true
            if self.Enabled==value then return end
            self.Enabled=value
            if not self.Enabled then
                if mode=="anticrack" then releaseGuard(M.Context) end
                if mode=="lighter" then releaseLighter(M.Context) end
                self.Status="Off"
            else self.Status="Waiting for Dalgona";M.NextScan=0 end
            M:SyncEngine()
            if self.Enabled then
                local ok,err=pcall(M.Step,M)
                if not ok then
                    self.Enabled=false;self.Status="Stopped: "..tostring(err):sub(1,120)
                    M:DropContext();M:SyncEngine();error(err,0)
                end
            end
        end
        function c:GetSnapshot() return {Enabled=self.Enabled,Status=self.Status,Requests=self.Requests} end
        function c:Destroy()
            if self.Destroyed then return end
            self:SetEnabled(false);self.Destroyed=true
            if M.Controllers[mode]==self then M.Controllers[mode]=nil end
            if env[key]==self then env[key]=nil end
            if not next(M.Controllers) then
                M:DropContext();M.Destroyed=true;if M.Connection then M.Connection:Disconnect();M.Connection=nil end
                if env.__ALLEN_DALGONA_MANAGER==M then env.__ALLEN_DALGONA_MANAGER=nil end
            end
        end
        self.Controllers[mode]=c;env[key]=c
        return c
    end
end
return M:Create(MODE)
]====],
DalgonaAntiCrack=[====[
local MODE="anticrack"
-- Headless Dalgona controls. MODE is supplied by the hub build.
-- Uses the validated native Dalgona frame; no remote hooks or input injection.
assert(game.GameId==7008097940,"Open Ink Game to use Dalgona")
assert(type(getconnections)=="function" and debug and type(debug.getupvalues)=="function"
    and type(debug.setupvalue)=="function" and type(debug.info)=="function",
    "Dalgona requires connection and upvalue APIs supported by this executor")
local env=getgenv()
local Players=game:GetService("Players")
local LP=Players.LocalPlayer
local RunService=game:GetService("RunService")
local function connectionAlive(connection)
    if not connection then return false end
    local ok,value=pcall(function()return connection.Connected end)
    -- Executor descriptors may omit Connected; the native cookie is validated below.
    return not ok or value~=false
end
local M=env.__ALLEN_DALGONA_MANAGER
if M and not M.Destroyed and (not M.ConnectionCompat or not M.StopsWhenOff) then
    M.Destroyed=true
    pcall(M.DropContext,M)
    if M.Connection then pcall(function()M.Connection:Disconnect()end)end
    for mode,c in pairs(M.Controllers or {})do
        c.Enabled=false;c.Destroyed=true
        local key="__ALLEN_DALGONA_"..mode
        if env[key]==c then env[key]=nil end
    end
    env.__ALLEN_DALGONA_MANAGER=nil;M=nil
end
if not M or M.Destroyed then
    M={Controllers={},Context=nil,NextScan=0,Destroyed=false,ConnectionCompat=true,StopsWhenOff=true}
    env.__ALLEN_DALGONA_MANAGER=M
    local I={Cookie=3,Outline=6,Player=9,LighterReady=11,LighterModel=12,LighterViewport=13,
        LighterCamera=14,OpenTrack=20,CloseTrack=22,Flame=23,LighterGeneration=24,
        LighterOpen=25,Character=27,Progress=35,Total=36,Allowance=37,Finishing=39,
        Cracks=40,CrackFunction=41,Completed=42,Remote=45,CloseLighter=65,Guard=79}
    local function is(value,class)
        return typeof(value)=="Instance" and value:IsA(class)
    end
    local function enabled(mode)
        local c=M.Controllers[mode];return c and c.Enabled and not c.Destroyed
    end
    local function active()
        local c=LP.Character
        local h=c and c:FindFirstChildOfClass("Humanoid")
        local values=workspace:FindFirstChild("Values")
        local current=values and values:FindFirstChild("CurrentGame")
        return current and current.Value=="Dalgona" and h and h.Health>0 and not c:FindFirstChild("Dead")
    end
    local function write(context,index,value)
        debug.setupvalue(context.Function,index,value)
    end
    local function valid(context)
        return context and connectionAlive(context.Connection) and context.Cookie.Parent and context.Outline.Parent
            and context.Character==LP.Character
    end
    local function releaseGuard(context)
        if context and context.GuardOwned then
            local ok,u=pcall(debug.getupvalues,context.Function)
            if ok and u[I.Guard]==true then pcall(write,context,I.Guard,context.OriginalGuard) end
            context.GuardOwned=false
        end
    end
    local function releaseLighter(context)
        if M.LighterSet then
            if LP:GetAttribute("HasLighter")==true then LP:SetAttribute("HasLighter",M.OriginalLighter) end
            M.LighterSet=false;M.OriginalLighter=nil
        end
        if not context or not context.LighterOwned then return end
        context.LighterOwned=false
        -- Invalidate native animation timers before clearing our temporary lighter.
        local u=debug.getupvalues(context.Function)
        write(context,I.LighterGeneration,(u[I.LighterGeneration] or 0)+2)
        write(context,I.LighterOpen,nil)
        local close=u[I.CloseLighter]
        if type(close)=="function" then
            local values=debug.getupvalues(close)
            local sound=values[8] -- u62, validated against the native close-lighter closure.
            if is(sound,"Sound") then sound:Stop();sound:Destroy();debug.setupvalue(close,8,nil) end
        end
        for _,index in ipairs({I.OpenTrack,I.CloseTrack}) do
            local track=u[index]
            if is(track,"AnimationTrack") then track:Stop(0);track:Destroy() end
            write(context,index,nil)
        end
        for _,index in ipairs({I.LighterModel,I.LighterViewport,I.LighterCamera,I.Flame}) do
            local object=u[index]
            if typeof(object)=="Instance" then object:Destroy() end
            write(context,index,nil)
        end
        write(context,I.LighterReady,nil)
    end
    function M:DropContext()
        local context=self.Context
        pcall(releaseGuard,context);pcall(releaseLighter,context)
        self.Context=nil
    end
    local function scan()
        for _,connection in ipairs(getconnections(RunService.RenderStepped)) do
            local readable,f=pcall(function()return connection.Function end)
            if readable and type(f)=="function" and connectionAlive(connection) then
                local ok,source=pcall(debug.info,f,"s")
                if ok and tostring(source):find("DalgonaClient",1,true) then
                    local success,u=pcall(debug.getupvalues,f)
                    if success and is(u[I.Cookie],"Model") and is(u[I.Outline],"Model")
                        and u[I.Outline].Name==u[I.Cookie].Name.."Outline" and u[I.Player]==LP
                        and u[I.Character]==LP.Character and is(u[I.Remote],"RemoteEvent")
                        and type(u[I.Progress])=="number" and type(u[I.Total])=="number"
                        and u[I.Total]>0 and u[I.Progress]>=0 and u[I.Progress]<=u[I.Total]
                        and type(u[I.Allowance])=="number" and type(u[I.CrackFunction])=="function"
                        and type(u[I.CloseLighter])=="function" and type(u[I.LighterGeneration])=="number" then
                        local crack=debug.getupvalues(u[I.CrackFunction])
                        -- A second closure validates the same outline, cookie, crack counter and remote.
                        if crack[15]==u[I.Cookie] and crack[18]==u[I.Outline] and crack[10]==u[I.Remote]
                            and crack[4]==u[I.Cracks] then
                            return {Function=f,Connection=connection,Cookie=u[I.Cookie],Outline=u[I.Outline],
                                Character=u[I.Character],Shape=u[I.Cookie].Name,BoundAt=os.clock(),
                                Fear=is(crack[5],"NumberValue") and crack[5] or nil,AutoSubmitted=false}
                        end
                    end
                end
            end
        end
    end
    function M:Step()
        if not (enabled("auto") or enabled("lighter") or enabled("anticrack")) or not active() then
            if self.Context or self.LighterSet then self:DropContext() end
            for _,c in pairs(self.Controllers) do if c.Enabled then c.Status="Waiting for Dalgona" end end
            return
        end
        if not valid(self.Context) then
            self:DropContext()
            if os.clock()<self.NextScan then return end
            self.NextScan=os.clock()+.5;self.Context=scan()
        end
        local context=self.Context
        if not context then
            for _,c in pairs(self.Controllers) do if c.Enabled then c.Status="Waiting for native cookie controller" end end
            return
        end
        local u=debug.getupvalues(context.Function)
        if enabled("anticrack") then
            if not context.GuardOwned then context.OriginalGuard=u[I.Guard];context.GuardOwned=true end
            write(context,I.Guard,true)
            if context.Fear and context.Fear.Value~=0 then context.Fear.Value=0 end
            self.Controllers.anticrack.Status="Wrong-click protection · "..context.Shape
        else releaseGuard(context) end
        if enabled("lighter") then
            if not self.LighterSet then
                self.OriginalLighter=LP:GetAttribute("HasLighter");self.LighterSet=true
                context.LighterOwned=not u[I.LighterReady] and self.OriginalLighter~=true
                LP:SetAttribute("HasLighter",true)
            end
            self.Controllers.lighter.Status=u[I.LighterReady] and "Native lighter ready · hold to use" or "Enabling native lighter"
        elseif self.LighterSet then releaseLighter(context) end
        if enabled("auto") then
            local c=self.Controllers.auto
            local remaining=workspace:GetAttribute("CurrentGameTime")
            if u[I.Finishing] or u[I.Completed] then
                c.Status=context.AutoSubmitted and "Native completion triggered · awaiting server result" or "Cookie already finished"
            elseif type(remaining)=="number" and remaining<=0 then
                c.Status="Dalgona timer ended"
            elseif not context.AutoSubmitted and os.clock()-context.BoundAt>=.35 then
                -- The game's next frame performs its own Completed request, visuals and cleanup.
                write(context,I.Progress,u[I.Total])
                context.AutoSubmitted=true;c.Requests+=1
                c.Status="Completing "..context.Shape
            end
        end
    end
    local elapsed=0
    local function onFrame(dt)
        if M.Destroyed then return end
        elapsed+=dt;if elapsed<.05 then return end;elapsed=0
        local ok,err=pcall(M.Step,M)
        if not ok then
            for _,c in pairs(M.Controllers)do c.Enabled=false;c.Status="Stopped: "..tostring(err):sub(1,120)end
            M:DropContext();M:SyncEngine();warn("[Allen Dalgona] "..tostring(err))
        end
    end
    function M:SyncEngine()
        local running=enabled("auto")or enabled("lighter")or enabled("anticrack")
        if not running then
            if self.Connection then self.Connection:Disconnect();self.Connection=nil end
            elapsed=0
            if self.Context or self.LighterSet then self:DropContext()end
        elseif not self.Connection then
            elapsed=0;self.Connection=RunService.Heartbeat:Connect(onFrame)
        end
    end
    function M:Create(mode)
        local key="__ALLEN_DALGONA_"..mode
        if self.Controllers[mode] then
            self.Controllers[mode]:SetEnabled(false)
            self.Controllers[mode].Destroyed=true
        end
        local c={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Requests=0}
        function c:SetEnabled(value)
            if self.Destroyed then return end
            value=value==true
            if self.Enabled==value then return end
            self.Enabled=value
            if not self.Enabled then
                if mode=="anticrack" then releaseGuard(M.Context) end
                if mode=="lighter" then releaseLighter(M.Context) end
                self.Status="Off"
            else self.Status="Waiting for Dalgona";M.NextScan=0 end
            M:SyncEngine()
            if self.Enabled then
                local ok,err=pcall(M.Step,M)
                if not ok then
                    self.Enabled=false;self.Status="Stopped: "..tostring(err):sub(1,120)
                    M:DropContext();M:SyncEngine();error(err,0)
                end
            end
        end
        function c:GetSnapshot() return {Enabled=self.Enabled,Status=self.Status,Requests=self.Requests} end
        function c:Destroy()
            if self.Destroyed then return end
            self:SetEnabled(false);self.Destroyed=true
            if M.Controllers[mode]==self then M.Controllers[mode]=nil end
            if env[key]==self then env[key]=nil end
            if not next(M.Controllers) then
                M:DropContext();M.Destroyed=true;if M.Connection then M.Connection:Disconnect();M.Connection=nil end
                if env.__ALLEN_DALGONA_MANAGER==M then env.__ALLEN_DALGONA_MANAGER=nil end
            end
        end
        self.Controllers[mode]=c;env[key]=c
        return c
    end
end
return M:Create(MODE)
]====],
GlassFinish=[====[
local MODE="finish"
-- Independent headless Glass Bridge switches. MODE is supplied by the hub build.
-- Geometry is local; original glass attributes and native connections are untouched.
assert(game.GameId==7008097940,"Open Ink Game to use Glass Bridge")
local LP=game:GetService("Players").LocalPlayer
local RunService=game:GetService("RunService")
local env=getgenv()
local M=env.__ALLEN_GLASS_MANAGER
if M and not M.Destroyed and not M.StopsWhenOff then
    local old=M
    local list={}for _,c in pairs(old.Controllers or{})do list[#list+1]=c end
    for _,c in ipairs(list)do if type(c.Destroy)=="function"then pcall(c.Destroy,c)end end
    if old.Connection then pcall(function()old.Connection:Disconnect()end)end
    if type(old.Reset)=="function"then pcall(old.Reset,old)end
    old.Destroyed=true;env.__ALLEN_GLASS_MANAGER=nil;M=nil
end
if not M or M.Destroyed then
    M={Controllers={},Records={},Rows={},Map=nil,Holder=nil,Folder=nil,Destroyed=false,Elapsed=0,StopsWhenOff=true}
    env.__ALLEN_GLASS_MANAGER=M
    local function enabled(mode)local c=M.Controllers[mode];return c and c.Enabled and not c.Destroyed end
    local function character()
        local c=LP.Character;local h=c and c:FindFirstChildOfClass("Humanoid")
        local r=c and c:FindFirstChild("HumanoidRootPart")
        if c and h and r and h.Health>0 and not c:FindFirstChild("Dead") then return c,h,r end
    end
    local function active()
        local values=workspace:FindFirstChild("Values")
        local current=values and values:FindFirstChild("CurrentGame")
        return current and current.Value=="GlassBridge" and not workspace:GetAttribute("GLASSBRIDGEOVER")
    end
    local function remove(record,key)
        if record[key] then record[key]:Destroy();record[key]=nil end
    end
    function M:Reset()
        if self.Folder then self.Folder:Destroy() end
        self.Folder=nil;self.Map=nil;self.Holder=nil;self.Floor=nil;self.Geometry=nil
        self.LastSafe=nil;self.LastCharacter=nil;self.Teleported=nil
        table.clear(self.Records);table.clear(self.Rows)
    end
    local function collisionPart(name,size,cf,parent)
        local p=Instance.new("Part");p.Name=name;p.Size=size;p.CFrame=cf
        p.Anchored=true;p.CanCollide=true;p.CanTouch=false;p.CanQuery=false
        p.Transparency=1;p.CastShadow=false;p.Locked=true;p.Parent=parent
        return p
    end
    function M:Scan()
        local rows={}
        for _,row in ipairs(self.Holder:GetChildren()) do
            local index=tonumber(row.Name:match("^ClonedPanel(%d+)$"))
            if index then
                local sum=Vector3.zero;local count=0
                for _,model in ipairs(row:GetChildren())do
                    local part=model:IsA("Model") and model.PrimaryPart
                    if part and part:IsA("BasePart") and part.Name=="glasspart" then
                        local record=self.Records[part]
                        if not record then
                            record={Part=part,Model=model,CFrame=part.CFrame,Size=part.Size,Row=index}
                            self.Records[part]=record
                        end
                        record.Fake=part:GetAttribute("exploitingisevil")==true
                        sum+=record.CFrame.Position;count+=1
                    end
                end
                if count>0 then rows[#rows+1]={Index=index,Center=sum/count} end
            end
        end
        table.sort(rows,function(a,b)return a.Index<b.Index end)
        self.Rows=rows
        if #rows<2 then return end
        local first,last=rows[1].Center,rows[#rows].Center
        local delta=Vector3.new(last.X-first.X,0,last.Z-first.Z)
        if delta.Magnitude<5 then return end
        local direction=delta.Unit
        local right=direction:Cross(Vector3.yAxis)
        local center=(first+last)*.5
        local width,minY,maxY=0,math.huge,-math.huge
        for _,record in pairs(self.Records)do
            local p=record.CFrame.Position
            local half=math.abs(record.CFrame.RightVector:Dot(right))*record.Size.X*.5
                +math.abs(record.CFrame.LookVector:Dot(right))*record.Size.Z*.5
            width=math.max(width,math.abs((p-center):Dot(right))+half)
            local top=p.Y+record.Size.Y*.5
            minY=math.min(minY,top);maxY=math.max(maxY,top)
        end
        local spacing=delta.Magnitude/math.max(1,rows[#rows].Index-rows[1].Index)
        self.Geometry={Direction=direction,Right=right,Center=center,SurfaceY=minY,MaxY=maxY,
            Width=width*2+8,Length=delta.Magnitude+spacing*2,Spacing=spacing,Last=last}
    end
    function M:FindFinish()
        local g=self.Geometry;local finish=self.Map and self.Map:FindFirstChild("End")
        if not g or not finish or not finish:IsA("Model") then return nil,"Waiting for native End platform" end
        local cf=finish:GetBoundingBox()
        local center=cf.Position
        local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances={finish};params.IgnoreWater=true
        local _,h,r=character();if not r then return nil,"Waiting for character" end
        for _,forward in ipairs({0,-g.Spacing*.5,g.Spacing*.5,g.Spacing})do
            for _,side in ipairs({0,g.Width*.2,-g.Width*.2})do
                local p=center+g.Direction*forward+g.Right*side
                local hit=workspace:Raycast(Vector3.new(p.X,g.SurfaceY+12,p.Z),Vector3.new(0,-30,0),params)
                if hit and hit.Normal.Y>=.85 and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide
                    and math.min(hit.Instance.Size.X,hit.Instance.Size.Z)>=4
                    and math.abs(hit.Position.Y-g.SurfaceY)<3 then
                    local height=math.max(3,h.HipHeight+r.Size.Y*.5)+.3
                    local point=hit.Position+Vector3.new(0,height,0)
                    return CFrame.lookAt(point,point+g.Direction),"Native End platform"
                end
            end
        end
        return nil,"No solid landing found on End platform"
    end
    function M:VisualsAndPads()
        local fake,safe,pads=0,0,0
        for _,record in pairs(self.Records)do
            if record.Fake then fake+=1 else safe+=1 end
            if enabled("reveal") and record.Model:IsDescendantOf(self.Holder) then
                if not record.Highlight then
                    local h=Instance.new("Highlight");h.Name="GlassMarker";h.Adornee=record.Model
                    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop;h.FillTransparency=.55;h.OutlineTransparency=0
                    h.Parent=self.Folder;record.Highlight=h
                end
                local color=record.Fake and Color3.fromRGB(255,65,75) or Color3.fromRGB(65,235,125)
                record.Highlight.FillColor=color;record.Highlight.OutlineColor=color
            else remove(record,"Highlight")end
            if enabled("walkfake") and record.Fake then
                if not record.Pad then
                    record.Pad=collisionPart("FakeGlassSupport",Vector3.new(record.Size.X+.2,.25,record.Size.Z+.2),
                        record.CFrame*CFrame.new(0,record.Size.Y*.5+.4,0),self.Folder)
                end
                pads+=1
            else remove(record,"Pad")end
        end
        if enabled("reveal") then self.Controllers.reveal.Status="Green: safe "..safe.." · red: fake "..fake end
        if enabled("walkfake") then self.Controllers.walkfake.Status="Local fake-glass supports: "..pads end
    end
    function M:CatchFloor()
        local g=self.Geometry
        if enabled("antifall") and g and g.MaxY-g.SurfaceY<2 then
            if not self.Floor then
                local center=Vector3.new(g.Center.X,g.SurfaceY-.6,g.Center.Z)
                self.Floor=collisionPart("BridgeCatchFloor",Vector3.new(g.Width,.4,g.Length),
                    CFrame.lookAt(center,center+g.Direction),self.Folder)
            end
            self.Controllers.antifall.Status="Local catch floor active"
        else
            if self.Floor then self.Floor:Destroy();self.Floor=nil end
            if enabled("antifall") then self.Controllers.antifall.Status="Waiting for flat bridge geometry" end
        end
    end
    function M:Recover()
        if not enabled("antifall") or not self.Geometry then return end
        local c,h,r=character();if not r then return end
        if self.LastCharacter~=c then self.LastCharacter=c;self.LastSafe=nil end
        if c:FindFirstChild("Ragdoll") then return end
        local g=self.Geometry
        local relative=CFrame.lookAt(g.Center,g.Center+g.Direction):PointToObjectSpace(r.Position)
        if math.abs(relative.X)>g.Width*.5+8 or math.abs(relative.Z)>g.Length*.5+8 then return end
        if r.Position.Y<g.SurfaceY-2 and self.LastSafe and os.clock()-(self.LastRecovery or 0)>.5 then
            self.LastRecovery=os.clock();c:PivotTo(self.LastSafe)
            r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
            self.Controllers.antifall.Recoveries+=1
        elseif r.Position.Y>=g.SurfaceY+2 and r.Position.Y<=g.SurfaceY+7 and h.FloorMaterial~=Enum.Material.Air then
            self.LastSafe=c:GetPivot()
        end
    end
    function M:Step()
        local any=false;for _,c in pairs(self.Controllers)do if c.Enabled then any=true;break end end
        local map=workspace:FindFirstChild("GlassBridge")
        local holder=map and map:FindFirstChild("GlassHolder")
        if not any or not active() or not holder then
            if self.Map then self:Reset()end
            for _,c in pairs(self.Controllers)do if c.Enabled then c.Status="Waiting for Glass Bridge" end end
            return
        end
        if map~=self.Map or holder~=self.Holder then
            self:Reset();self.Map=map;self.Holder=holder
            self.Folder=Instance.new("Folder");self.Folder.Name="AllenGlassBridge";self.Folder.Parent=workspace
        end
        self:Scan();self:VisualsAndPads();self:CatchFloor()
        if enabled("finish") then
            local c,h,r=character();local s=self.Controllers.finish
            if c and self.Teleported==c then s.Status="Teleported to End platform"
            elseif c and not LP:GetAttribute("IsGuard") then
                local target,reason=self:FindFinish()
                if target and self.Geometry and math.abs(r.Position.Y-self.Geometry.SurfaceY)<100 then
                    c:PivotTo(target);r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
                    self.Teleported=c;s.Status="Teleported to End platform";s.Teleports+=1
                else s.Status=reason or "Waiting for bridge participation" end
            else s.Status="Waiting for living character" end
        end
    end
    function M:Refresh()
        local ok,err=pcall(self.Step,self)
        if not ok then
            for _,c in pairs(self.Controllers)do c.Enabled=false;c.Status="Stopped: "..tostring(err):sub(1,100)end
            self:Reset();self:SyncEngine();warn("[Allen Glass Bridge] "..tostring(err))
        end
    end
    local function onFrame(dt)
        if M.Destroyed then return end
        M.Elapsed+=dt
        if M.Elapsed>=.25 then M.Elapsed=0;M:Refresh() end
        if M.Map then
            local ok,err=pcall(M.Recover,M)
            if not ok then local c=M.Controllers.antifall;if c then c.Enabled=false;c.Status="Recovery stopped: "..tostring(err):sub(1,90)end;M:SyncEngine()end
        end
    end
    function M:SyncEngine()
        local running=false
        for _,c in pairs(self.Controllers)do running=running or(c.Enabled and not c.Destroyed)end
        if not running then
            if self.Connection then self.Connection:Disconnect();self.Connection=nil end
            self.Elapsed=0;self:Reset()
        elseif not self.Connection then
            self.Elapsed=0;self.Connection=RunService.Heartbeat:Connect(onFrame)
        end
    end
    function M:Create(mode)
        local key="__ALLEN_GLASS_"..mode
        local previous=self.Controllers[mode]
        if previous then previous:SetEnabled(false);previous.Destroyed=true end
        local c={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Recoveries=0,Teleports=0}
        function c:SetEnabled(value)
            if self.Destroyed then return end
            value=value==true
            if self.Enabled==value then return end
            self.Enabled=value
            if mode=="finish" then M.Teleported=nil end
            M:SyncEngine()
            if M.Connection then M:Refresh()end
            if not self.Enabled then self.Status="Off" end
        end
        function c:GetSnapshot()
            return {Enabled=self.Enabled,Status=self.Status,Recoveries=self.Recoveries,Teleports=self.Teleports}
        end
        function c:InspectFinish() return M:FindFinish() end
        function c:Destroy()
            if self.Destroyed then return end
            self:SetEnabled(false);self.Destroyed=true
            if M.Controllers[mode]==self then M.Controllers[mode]=nil end
            if env[key]==self then env[key]=nil end
            if not next(M.Controllers)then
                M:Reset();M.Destroyed=true;if M.Connection then M.Connection:Disconnect();M.Connection=nil end
                if env.__ALLEN_GLASS_MANAGER==M then env.__ALLEN_GLASS_MANAGER=nil end
            end
        end
        self.Controllers[mode]=c;env[key]=c;return c
    end
end
return M:Create(MODE)
]====],
GlassReveal=[====[
local MODE="reveal"
-- Independent headless Glass Bridge switches. MODE is supplied by the hub build.
-- Geometry is local; original glass attributes and native connections are untouched.
assert(game.GameId==7008097940,"Open Ink Game to use Glass Bridge")
local LP=game:GetService("Players").LocalPlayer
local RunService=game:GetService("RunService")
local env=getgenv()
local M=env.__ALLEN_GLASS_MANAGER
if M and not M.Destroyed and not M.StopsWhenOff then
    local old=M
    local list={}for _,c in pairs(old.Controllers or{})do list[#list+1]=c end
    for _,c in ipairs(list)do if type(c.Destroy)=="function"then pcall(c.Destroy,c)end end
    if old.Connection then pcall(function()old.Connection:Disconnect()end)end
    if type(old.Reset)=="function"then pcall(old.Reset,old)end
    old.Destroyed=true;env.__ALLEN_GLASS_MANAGER=nil;M=nil
end
if not M or M.Destroyed then
    M={Controllers={},Records={},Rows={},Map=nil,Holder=nil,Folder=nil,Destroyed=false,Elapsed=0,StopsWhenOff=true}
    env.__ALLEN_GLASS_MANAGER=M
    local function enabled(mode)local c=M.Controllers[mode];return c and c.Enabled and not c.Destroyed end
    local function character()
        local c=LP.Character;local h=c and c:FindFirstChildOfClass("Humanoid")
        local r=c and c:FindFirstChild("HumanoidRootPart")
        if c and h and r and h.Health>0 and not c:FindFirstChild("Dead") then return c,h,r end
    end
    local function active()
        local values=workspace:FindFirstChild("Values")
        local current=values and values:FindFirstChild("CurrentGame")
        return current and current.Value=="GlassBridge" and not workspace:GetAttribute("GLASSBRIDGEOVER")
    end
    local function remove(record,key)
        if record[key] then record[key]:Destroy();record[key]=nil end
    end
    function M:Reset()
        if self.Folder then self.Folder:Destroy() end
        self.Folder=nil;self.Map=nil;self.Holder=nil;self.Floor=nil;self.Geometry=nil
        self.LastSafe=nil;self.LastCharacter=nil;self.Teleported=nil
        table.clear(self.Records);table.clear(self.Rows)
    end
    local function collisionPart(name,size,cf,parent)
        local p=Instance.new("Part");p.Name=name;p.Size=size;p.CFrame=cf
        p.Anchored=true;p.CanCollide=true;p.CanTouch=false;p.CanQuery=false
        p.Transparency=1;p.CastShadow=false;p.Locked=true;p.Parent=parent
        return p
    end
    function M:Scan()
        local rows={}
        for _,row in ipairs(self.Holder:GetChildren()) do
            local index=tonumber(row.Name:match("^ClonedPanel(%d+)$"))
            if index then
                local sum=Vector3.zero;local count=0
                for _,model in ipairs(row:GetChildren())do
                    local part=model:IsA("Model") and model.PrimaryPart
                    if part and part:IsA("BasePart") and part.Name=="glasspart" then
                        local record=self.Records[part]
                        if not record then
                            record={Part=part,Model=model,CFrame=part.CFrame,Size=part.Size,Row=index}
                            self.Records[part]=record
                        end
                        record.Fake=part:GetAttribute("exploitingisevil")==true
                        sum+=record.CFrame.Position;count+=1
                    end
                end
                if count>0 then rows[#rows+1]={Index=index,Center=sum/count} end
            end
        end
        table.sort(rows,function(a,b)return a.Index<b.Index end)
        self.Rows=rows
        if #rows<2 then return end
        local first,last=rows[1].Center,rows[#rows].Center
        local delta=Vector3.new(last.X-first.X,0,last.Z-first.Z)
        if delta.Magnitude<5 then return end
        local direction=delta.Unit
        local right=direction:Cross(Vector3.yAxis)
        local center=(first+last)*.5
        local width,minY,maxY=0,math.huge,-math.huge
        for _,record in pairs(self.Records)do
            local p=record.CFrame.Position
            local half=math.abs(record.CFrame.RightVector:Dot(right))*record.Size.X*.5
                +math.abs(record.CFrame.LookVector:Dot(right))*record.Size.Z*.5
            width=math.max(width,math.abs((p-center):Dot(right))+half)
            local top=p.Y+record.Size.Y*.5
            minY=math.min(minY,top);maxY=math.max(maxY,top)
        end
        local spacing=delta.Magnitude/math.max(1,rows[#rows].Index-rows[1].Index)
        self.Geometry={Direction=direction,Right=right,Center=center,SurfaceY=minY,MaxY=maxY,
            Width=width*2+8,Length=delta.Magnitude+spacing*2,Spacing=spacing,Last=last}
    end
    function M:FindFinish()
        local g=self.Geometry;local finish=self.Map and self.Map:FindFirstChild("End")
        if not g or not finish or not finish:IsA("Model") then return nil,"Waiting for native End platform" end
        local cf=finish:GetBoundingBox()
        local center=cf.Position
        local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances={finish};params.IgnoreWater=true
        local _,h,r=character();if not r then return nil,"Waiting for character" end
        for _,forward in ipairs({0,-g.Spacing*.5,g.Spacing*.5,g.Spacing})do
            for _,side in ipairs({0,g.Width*.2,-g.Width*.2})do
                local p=center+g.Direction*forward+g.Right*side
                local hit=workspace:Raycast(Vector3.new(p.X,g.SurfaceY+12,p.Z),Vector3.new(0,-30,0),params)
                if hit and hit.Normal.Y>=.85 and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide
                    and math.min(hit.Instance.Size.X,hit.Instance.Size.Z)>=4
                    and math.abs(hit.Position.Y-g.SurfaceY)<3 then
                    local height=math.max(3,h.HipHeight+r.Size.Y*.5)+.3
                    local point=hit.Position+Vector3.new(0,height,0)
                    return CFrame.lookAt(point,point+g.Direction),"Native End platform"
                end
            end
        end
        return nil,"No solid landing found on End platform"
    end
    function M:VisualsAndPads()
        local fake,safe,pads=0,0,0
        for _,record in pairs(self.Records)do
            if record.Fake then fake+=1 else safe+=1 end
            if enabled("reveal") and record.Model:IsDescendantOf(self.Holder) then
                if not record.Highlight then
                    local h=Instance.new("Highlight");h.Name="GlassMarker";h.Adornee=record.Model
                    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop;h.FillTransparency=.55;h.OutlineTransparency=0
                    h.Parent=self.Folder;record.Highlight=h
                end
                local color=record.Fake and Color3.fromRGB(255,65,75) or Color3.fromRGB(65,235,125)
                record.Highlight.FillColor=color;record.Highlight.OutlineColor=color
            else remove(record,"Highlight")end
            if enabled("walkfake") and record.Fake then
                if not record.Pad then
                    record.Pad=collisionPart("FakeGlassSupport",Vector3.new(record.Size.X+.2,.25,record.Size.Z+.2),
                        record.CFrame*CFrame.new(0,record.Size.Y*.5+.4,0),self.Folder)
                end
                pads+=1
            else remove(record,"Pad")end
        end
        if enabled("reveal") then self.Controllers.reveal.Status="Green: safe "..safe.." · red: fake "..fake end
        if enabled("walkfake") then self.Controllers.walkfake.Status="Local fake-glass supports: "..pads end
    end
    function M:CatchFloor()
        local g=self.Geometry
        if enabled("antifall") and g and g.MaxY-g.SurfaceY<2 then
            if not self.Floor then
                local center=Vector3.new(g.Center.X,g.SurfaceY-.6,g.Center.Z)
                self.Floor=collisionPart("BridgeCatchFloor",Vector3.new(g.Width,.4,g.Length),
                    CFrame.lookAt(center,center+g.Direction),self.Folder)
            end
            self.Controllers.antifall.Status="Local catch floor active"
        else
            if self.Floor then self.Floor:Destroy();self.Floor=nil end
            if enabled("antifall") then self.Controllers.antifall.Status="Waiting for flat bridge geometry" end
        end
    end
    function M:Recover()
        if not enabled("antifall") or not self.Geometry then return end
        local c,h,r=character();if not r then return end
        if self.LastCharacter~=c then self.LastCharacter=c;self.LastSafe=nil end
        if c:FindFirstChild("Ragdoll") then return end
        local g=self.Geometry
        local relative=CFrame.lookAt(g.Center,g.Center+g.Direction):PointToObjectSpace(r.Position)
        if math.abs(relative.X)>g.Width*.5+8 or math.abs(relative.Z)>g.Length*.5+8 then return end
        if r.Position.Y<g.SurfaceY-2 and self.LastSafe and os.clock()-(self.LastRecovery or 0)>.5 then
            self.LastRecovery=os.clock();c:PivotTo(self.LastSafe)
            r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
            self.Controllers.antifall.Recoveries+=1
        elseif r.Position.Y>=g.SurfaceY+2 and r.Position.Y<=g.SurfaceY+7 and h.FloorMaterial~=Enum.Material.Air then
            self.LastSafe=c:GetPivot()
        end
    end
    function M:Step()
        local any=false;for _,c in pairs(self.Controllers)do if c.Enabled then any=true;break end end
        local map=workspace:FindFirstChild("GlassBridge")
        local holder=map and map:FindFirstChild("GlassHolder")
        if not any or not active() or not holder then
            if self.Map then self:Reset()end
            for _,c in pairs(self.Controllers)do if c.Enabled then c.Status="Waiting for Glass Bridge" end end
            return
        end
        if map~=self.Map or holder~=self.Holder then
            self:Reset();self.Map=map;self.Holder=holder
            self.Folder=Instance.new("Folder");self.Folder.Name="AllenGlassBridge";self.Folder.Parent=workspace
        end
        self:Scan();self:VisualsAndPads();self:CatchFloor()
        if enabled("finish") then
            local c,h,r=character();local s=self.Controllers.finish
            if c and self.Teleported==c then s.Status="Teleported to End platform"
            elseif c and not LP:GetAttribute("IsGuard") then
                local target,reason=self:FindFinish()
                if target and self.Geometry and math.abs(r.Position.Y-self.Geometry.SurfaceY)<100 then
                    c:PivotTo(target);r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
                    self.Teleported=c;s.Status="Teleported to End platform";s.Teleports+=1
                else s.Status=reason or "Waiting for bridge participation" end
            else s.Status="Waiting for living character" end
        end
    end
    function M:Refresh()
        local ok,err=pcall(self.Step,self)
        if not ok then
            for _,c in pairs(self.Controllers)do c.Enabled=false;c.Status="Stopped: "..tostring(err):sub(1,100)end
            self:Reset();self:SyncEngine();warn("[Allen Glass Bridge] "..tostring(err))
        end
    end
    local function onFrame(dt)
        if M.Destroyed then return end
        M.Elapsed+=dt
        if M.Elapsed>=.25 then M.Elapsed=0;M:Refresh() end
        if M.Map then
            local ok,err=pcall(M.Recover,M)
            if not ok then local c=M.Controllers.antifall;if c then c.Enabled=false;c.Status="Recovery stopped: "..tostring(err):sub(1,90)end;M:SyncEngine()end
        end
    end
    function M:SyncEngine()
        local running=false
        for _,c in pairs(self.Controllers)do running=running or(c.Enabled and not c.Destroyed)end
        if not running then
            if self.Connection then self.Connection:Disconnect();self.Connection=nil end
            self.Elapsed=0;self:Reset()
        elseif not self.Connection then
            self.Elapsed=0;self.Connection=RunService.Heartbeat:Connect(onFrame)
        end
    end
    function M:Create(mode)
        local key="__ALLEN_GLASS_"..mode
        local previous=self.Controllers[mode]
        if previous then previous:SetEnabled(false);previous.Destroyed=true end
        local c={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Recoveries=0,Teleports=0}
        function c:SetEnabled(value)
            if self.Destroyed then return end
            value=value==true
            if self.Enabled==value then return end
            self.Enabled=value
            if mode=="finish" then M.Teleported=nil end
            M:SyncEngine()
            if M.Connection then M:Refresh()end
            if not self.Enabled then self.Status="Off" end
        end
        function c:GetSnapshot()
            return {Enabled=self.Enabled,Status=self.Status,Recoveries=self.Recoveries,Teleports=self.Teleports}
        end
        function c:InspectFinish() return M:FindFinish() end
        function c:Destroy()
            if self.Destroyed then return end
            self:SetEnabled(false);self.Destroyed=true
            if M.Controllers[mode]==self then M.Controllers[mode]=nil end
            if env[key]==self then env[key]=nil end
            if not next(M.Controllers)then
                M:Reset();M.Destroyed=true;if M.Connection then M.Connection:Disconnect();M.Connection=nil end
                if env.__ALLEN_GLASS_MANAGER==M then env.__ALLEN_GLASS_MANAGER=nil end
            end
        end
        self.Controllers[mode]=c;env[key]=c;return c
    end
end
return M:Create(MODE)
]====],
GlassAntiFall=[====[
local MODE="antifall"
-- Independent headless Glass Bridge switches. MODE is supplied by the hub build.
-- Geometry is local; original glass attributes and native connections are untouched.
assert(game.GameId==7008097940,"Open Ink Game to use Glass Bridge")
local LP=game:GetService("Players").LocalPlayer
local RunService=game:GetService("RunService")
local env=getgenv()
local M=env.__ALLEN_GLASS_MANAGER
if M and not M.Destroyed and not M.StopsWhenOff then
    local old=M
    local list={}for _,c in pairs(old.Controllers or{})do list[#list+1]=c end
    for _,c in ipairs(list)do if type(c.Destroy)=="function"then pcall(c.Destroy,c)end end
    if old.Connection then pcall(function()old.Connection:Disconnect()end)end
    if type(old.Reset)=="function"then pcall(old.Reset,old)end
    old.Destroyed=true;env.__ALLEN_GLASS_MANAGER=nil;M=nil
end
if not M or M.Destroyed then
    M={Controllers={},Records={},Rows={},Map=nil,Holder=nil,Folder=nil,Destroyed=false,Elapsed=0,StopsWhenOff=true}
    env.__ALLEN_GLASS_MANAGER=M
    local function enabled(mode)local c=M.Controllers[mode];return c and c.Enabled and not c.Destroyed end
    local function character()
        local c=LP.Character;local h=c and c:FindFirstChildOfClass("Humanoid")
        local r=c and c:FindFirstChild("HumanoidRootPart")
        if c and h and r and h.Health>0 and not c:FindFirstChild("Dead") then return c,h,r end
    end
    local function active()
        local values=workspace:FindFirstChild("Values")
        local current=values and values:FindFirstChild("CurrentGame")
        return current and current.Value=="GlassBridge" and not workspace:GetAttribute("GLASSBRIDGEOVER")
    end
    local function remove(record,key)
        if record[key] then record[key]:Destroy();record[key]=nil end
    end
    function M:Reset()
        if self.Folder then self.Folder:Destroy() end
        self.Folder=nil;self.Map=nil;self.Holder=nil;self.Floor=nil;self.Geometry=nil
        self.LastSafe=nil;self.LastCharacter=nil;self.Teleported=nil
        table.clear(self.Records);table.clear(self.Rows)
    end
    local function collisionPart(name,size,cf,parent)
        local p=Instance.new("Part");p.Name=name;p.Size=size;p.CFrame=cf
        p.Anchored=true;p.CanCollide=true;p.CanTouch=false;p.CanQuery=false
        p.Transparency=1;p.CastShadow=false;p.Locked=true;p.Parent=parent
        return p
    end
    function M:Scan()
        local rows={}
        for _,row in ipairs(self.Holder:GetChildren()) do
            local index=tonumber(row.Name:match("^ClonedPanel(%d+)$"))
            if index then
                local sum=Vector3.zero;local count=0
                for _,model in ipairs(row:GetChildren())do
                    local part=model:IsA("Model") and model.PrimaryPart
                    if part and part:IsA("BasePart") and part.Name=="glasspart" then
                        local record=self.Records[part]
                        if not record then
                            record={Part=part,Model=model,CFrame=part.CFrame,Size=part.Size,Row=index}
                            self.Records[part]=record
                        end
                        record.Fake=part:GetAttribute("exploitingisevil")==true
                        sum+=record.CFrame.Position;count+=1
                    end
                end
                if count>0 then rows[#rows+1]={Index=index,Center=sum/count} end
            end
        end
        table.sort(rows,function(a,b)return a.Index<b.Index end)
        self.Rows=rows
        if #rows<2 then return end
        local first,last=rows[1].Center,rows[#rows].Center
        local delta=Vector3.new(last.X-first.X,0,last.Z-first.Z)
        if delta.Magnitude<5 then return end
        local direction=delta.Unit
        local right=direction:Cross(Vector3.yAxis)
        local center=(first+last)*.5
        local width,minY,maxY=0,math.huge,-math.huge
        for _,record in pairs(self.Records)do
            local p=record.CFrame.Position
            local half=math.abs(record.CFrame.RightVector:Dot(right))*record.Size.X*.5
                +math.abs(record.CFrame.LookVector:Dot(right))*record.Size.Z*.5
            width=math.max(width,math.abs((p-center):Dot(right))+half)
            local top=p.Y+record.Size.Y*.5
            minY=math.min(minY,top);maxY=math.max(maxY,top)
        end
        local spacing=delta.Magnitude/math.max(1,rows[#rows].Index-rows[1].Index)
        self.Geometry={Direction=direction,Right=right,Center=center,SurfaceY=minY,MaxY=maxY,
            Width=width*2+8,Length=delta.Magnitude+spacing*2,Spacing=spacing,Last=last}
    end
    function M:FindFinish()
        local g=self.Geometry;local finish=self.Map and self.Map:FindFirstChild("End")
        if not g or not finish or not finish:IsA("Model") then return nil,"Waiting for native End platform" end
        local cf=finish:GetBoundingBox()
        local center=cf.Position
        local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances={finish};params.IgnoreWater=true
        local _,h,r=character();if not r then return nil,"Waiting for character" end
        for _,forward in ipairs({0,-g.Spacing*.5,g.Spacing*.5,g.Spacing})do
            for _,side in ipairs({0,g.Width*.2,-g.Width*.2})do
                local p=center+g.Direction*forward+g.Right*side
                local hit=workspace:Raycast(Vector3.new(p.X,g.SurfaceY+12,p.Z),Vector3.new(0,-30,0),params)
                if hit and hit.Normal.Y>=.85 and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide
                    and math.min(hit.Instance.Size.X,hit.Instance.Size.Z)>=4
                    and math.abs(hit.Position.Y-g.SurfaceY)<3 then
                    local height=math.max(3,h.HipHeight+r.Size.Y*.5)+.3
                    local point=hit.Position+Vector3.new(0,height,0)
                    return CFrame.lookAt(point,point+g.Direction),"Native End platform"
                end
            end
        end
        return nil,"No solid landing found on End platform"
    end
    function M:VisualsAndPads()
        local fake,safe,pads=0,0,0
        for _,record in pairs(self.Records)do
            if record.Fake then fake+=1 else safe+=1 end
            if enabled("reveal") and record.Model:IsDescendantOf(self.Holder) then
                if not record.Highlight then
                    local h=Instance.new("Highlight");h.Name="GlassMarker";h.Adornee=record.Model
                    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop;h.FillTransparency=.55;h.OutlineTransparency=0
                    h.Parent=self.Folder;record.Highlight=h
                end
                local color=record.Fake and Color3.fromRGB(255,65,75) or Color3.fromRGB(65,235,125)
                record.Highlight.FillColor=color;record.Highlight.OutlineColor=color
            else remove(record,"Highlight")end
            if enabled("walkfake") and record.Fake then
                if not record.Pad then
                    record.Pad=collisionPart("FakeGlassSupport",Vector3.new(record.Size.X+.2,.25,record.Size.Z+.2),
                        record.CFrame*CFrame.new(0,record.Size.Y*.5+.4,0),self.Folder)
                end
                pads+=1
            else remove(record,"Pad")end
        end
        if enabled("reveal") then self.Controllers.reveal.Status="Green: safe "..safe.." · red: fake "..fake end
        if enabled("walkfake") then self.Controllers.walkfake.Status="Local fake-glass supports: "..pads end
    end
    function M:CatchFloor()
        local g=self.Geometry
        if enabled("antifall") and g and g.MaxY-g.SurfaceY<2 then
            if not self.Floor then
                local center=Vector3.new(g.Center.X,g.SurfaceY-.6,g.Center.Z)
                self.Floor=collisionPart("BridgeCatchFloor",Vector3.new(g.Width,.4,g.Length),
                    CFrame.lookAt(center,center+g.Direction),self.Folder)
            end
            self.Controllers.antifall.Status="Local catch floor active"
        else
            if self.Floor then self.Floor:Destroy();self.Floor=nil end
            if enabled("antifall") then self.Controllers.antifall.Status="Waiting for flat bridge geometry" end
        end
    end
    function M:Recover()
        if not enabled("antifall") or not self.Geometry then return end
        local c,h,r=character();if not r then return end
        if self.LastCharacter~=c then self.LastCharacter=c;self.LastSafe=nil end
        if c:FindFirstChild("Ragdoll") then return end
        local g=self.Geometry
        local relative=CFrame.lookAt(g.Center,g.Center+g.Direction):PointToObjectSpace(r.Position)
        if math.abs(relative.X)>g.Width*.5+8 or math.abs(relative.Z)>g.Length*.5+8 then return end
        if r.Position.Y<g.SurfaceY-2 and self.LastSafe and os.clock()-(self.LastRecovery or 0)>.5 then
            self.LastRecovery=os.clock();c:PivotTo(self.LastSafe)
            r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
            self.Controllers.antifall.Recoveries+=1
        elseif r.Position.Y>=g.SurfaceY+2 and r.Position.Y<=g.SurfaceY+7 and h.FloorMaterial~=Enum.Material.Air then
            self.LastSafe=c:GetPivot()
        end
    end
    function M:Step()
        local any=false;for _,c in pairs(self.Controllers)do if c.Enabled then any=true;break end end
        local map=workspace:FindFirstChild("GlassBridge")
        local holder=map and map:FindFirstChild("GlassHolder")
        if not any or not active() or not holder then
            if self.Map then self:Reset()end
            for _,c in pairs(self.Controllers)do if c.Enabled then c.Status="Waiting for Glass Bridge" end end
            return
        end
        if map~=self.Map or holder~=self.Holder then
            self:Reset();self.Map=map;self.Holder=holder
            self.Folder=Instance.new("Folder");self.Folder.Name="AllenGlassBridge";self.Folder.Parent=workspace
        end
        self:Scan();self:VisualsAndPads();self:CatchFloor()
        if enabled("finish") then
            local c,h,r=character();local s=self.Controllers.finish
            if c and self.Teleported==c then s.Status="Teleported to End platform"
            elseif c and not LP:GetAttribute("IsGuard") then
                local target,reason=self:FindFinish()
                if target and self.Geometry and math.abs(r.Position.Y-self.Geometry.SurfaceY)<100 then
                    c:PivotTo(target);r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
                    self.Teleported=c;s.Status="Teleported to End platform";s.Teleports+=1
                else s.Status=reason or "Waiting for bridge participation" end
            else s.Status="Waiting for living character" end
        end
    end
    function M:Refresh()
        local ok,err=pcall(self.Step,self)
        if not ok then
            for _,c in pairs(self.Controllers)do c.Enabled=false;c.Status="Stopped: "..tostring(err):sub(1,100)end
            self:Reset();self:SyncEngine();warn("[Allen Glass Bridge] "..tostring(err))
        end
    end
    local function onFrame(dt)
        if M.Destroyed then return end
        M.Elapsed+=dt
        if M.Elapsed>=.25 then M.Elapsed=0;M:Refresh() end
        if M.Map then
            local ok,err=pcall(M.Recover,M)
            if not ok then local c=M.Controllers.antifall;if c then c.Enabled=false;c.Status="Recovery stopped: "..tostring(err):sub(1,90)end;M:SyncEngine()end
        end
    end
    function M:SyncEngine()
        local running=false
        for _,c in pairs(self.Controllers)do running=running or(c.Enabled and not c.Destroyed)end
        if not running then
            if self.Connection then self.Connection:Disconnect();self.Connection=nil end
            self.Elapsed=0;self:Reset()
        elseif not self.Connection then
            self.Elapsed=0;self.Connection=RunService.Heartbeat:Connect(onFrame)
        end
    end
    function M:Create(mode)
        local key="__ALLEN_GLASS_"..mode
        local previous=self.Controllers[mode]
        if previous then previous:SetEnabled(false);previous.Destroyed=true end
        local c={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Recoveries=0,Teleports=0}
        function c:SetEnabled(value)
            if self.Destroyed then return end
            value=value==true
            if self.Enabled==value then return end
            self.Enabled=value
            if mode=="finish" then M.Teleported=nil end
            M:SyncEngine()
            if M.Connection then M:Refresh()end
            if not self.Enabled then self.Status="Off" end
        end
        function c:GetSnapshot()
            return {Enabled=self.Enabled,Status=self.Status,Recoveries=self.Recoveries,Teleports=self.Teleports}
        end
        function c:InspectFinish() return M:FindFinish() end
        function c:Destroy()
            if self.Destroyed then return end
            self:SetEnabled(false);self.Destroyed=true
            if M.Controllers[mode]==self then M.Controllers[mode]=nil end
            if env[key]==self then env[key]=nil end
            if not next(M.Controllers)then
                M:Reset();M.Destroyed=true;if M.Connection then M.Connection:Disconnect();M.Connection=nil end
                if env.__ALLEN_GLASS_MANAGER==M then env.__ALLEN_GLASS_MANAGER=nil end
            end
        end
        self.Controllers[mode]=c;env[key]=c;return c
    end
end
return M:Create(MODE)
]====],
GlassWalkFake=[====[
local MODE="walkfake"
-- Independent headless Glass Bridge switches. MODE is supplied by the hub build.
-- Geometry is local; original glass attributes and native connections are untouched.
assert(game.GameId==7008097940,"Open Ink Game to use Glass Bridge")
local LP=game:GetService("Players").LocalPlayer
local RunService=game:GetService("RunService")
local env=getgenv()
local M=env.__ALLEN_GLASS_MANAGER
if M and not M.Destroyed and not M.StopsWhenOff then
    local old=M
    local list={}for _,c in pairs(old.Controllers or{})do list[#list+1]=c end
    for _,c in ipairs(list)do if type(c.Destroy)=="function"then pcall(c.Destroy,c)end end
    if old.Connection then pcall(function()old.Connection:Disconnect()end)end
    if type(old.Reset)=="function"then pcall(old.Reset,old)end
    old.Destroyed=true;env.__ALLEN_GLASS_MANAGER=nil;M=nil
end
if not M or M.Destroyed then
    M={Controllers={},Records={},Rows={},Map=nil,Holder=nil,Folder=nil,Destroyed=false,Elapsed=0,StopsWhenOff=true}
    env.__ALLEN_GLASS_MANAGER=M
    local function enabled(mode)local c=M.Controllers[mode];return c and c.Enabled and not c.Destroyed end
    local function character()
        local c=LP.Character;local h=c and c:FindFirstChildOfClass("Humanoid")
        local r=c and c:FindFirstChild("HumanoidRootPart")
        if c and h and r and h.Health>0 and not c:FindFirstChild("Dead") then return c,h,r end
    end
    local function active()
        local values=workspace:FindFirstChild("Values")
        local current=values and values:FindFirstChild("CurrentGame")
        return current and current.Value=="GlassBridge" and not workspace:GetAttribute("GLASSBRIDGEOVER")
    end
    local function remove(record,key)
        if record[key] then record[key]:Destroy();record[key]=nil end
    end
    function M:Reset()
        if self.Folder then self.Folder:Destroy() end
        self.Folder=nil;self.Map=nil;self.Holder=nil;self.Floor=nil;self.Geometry=nil
        self.LastSafe=nil;self.LastCharacter=nil;self.Teleported=nil
        table.clear(self.Records);table.clear(self.Rows)
    end
    local function collisionPart(name,size,cf,parent)
        local p=Instance.new("Part");p.Name=name;p.Size=size;p.CFrame=cf
        p.Anchored=true;p.CanCollide=true;p.CanTouch=false;p.CanQuery=false
        p.Transparency=1;p.CastShadow=false;p.Locked=true;p.Parent=parent
        return p
    end
    function M:Scan()
        local rows={}
        for _,row in ipairs(self.Holder:GetChildren()) do
            local index=tonumber(row.Name:match("^ClonedPanel(%d+)$"))
            if index then
                local sum=Vector3.zero;local count=0
                for _,model in ipairs(row:GetChildren())do
                    local part=model:IsA("Model") and model.PrimaryPart
                    if part and part:IsA("BasePart") and part.Name=="glasspart" then
                        local record=self.Records[part]
                        if not record then
                            record={Part=part,Model=model,CFrame=part.CFrame,Size=part.Size,Row=index}
                            self.Records[part]=record
                        end
                        record.Fake=part:GetAttribute("exploitingisevil")==true
                        sum+=record.CFrame.Position;count+=1
                    end
                end
                if count>0 then rows[#rows+1]={Index=index,Center=sum/count} end
            end
        end
        table.sort(rows,function(a,b)return a.Index<b.Index end)
        self.Rows=rows
        if #rows<2 then return end
        local first,last=rows[1].Center,rows[#rows].Center
        local delta=Vector3.new(last.X-first.X,0,last.Z-first.Z)
        if delta.Magnitude<5 then return end
        local direction=delta.Unit
        local right=direction:Cross(Vector3.yAxis)
        local center=(first+last)*.5
        local width,minY,maxY=0,math.huge,-math.huge
        for _,record in pairs(self.Records)do
            local p=record.CFrame.Position
            local half=math.abs(record.CFrame.RightVector:Dot(right))*record.Size.X*.5
                +math.abs(record.CFrame.LookVector:Dot(right))*record.Size.Z*.5
            width=math.max(width,math.abs((p-center):Dot(right))+half)
            local top=p.Y+record.Size.Y*.5
            minY=math.min(minY,top);maxY=math.max(maxY,top)
        end
        local spacing=delta.Magnitude/math.max(1,rows[#rows].Index-rows[1].Index)
        self.Geometry={Direction=direction,Right=right,Center=center,SurfaceY=minY,MaxY=maxY,
            Width=width*2+8,Length=delta.Magnitude+spacing*2,Spacing=spacing,Last=last}
    end
    function M:FindFinish()
        local g=self.Geometry;local finish=self.Map and self.Map:FindFirstChild("End")
        if not g or not finish or not finish:IsA("Model") then return nil,"Waiting for native End platform" end
        local cf=finish:GetBoundingBox()
        local center=cf.Position
        local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances={finish};params.IgnoreWater=true
        local _,h,r=character();if not r then return nil,"Waiting for character" end
        for _,forward in ipairs({0,-g.Spacing*.5,g.Spacing*.5,g.Spacing})do
            for _,side in ipairs({0,g.Width*.2,-g.Width*.2})do
                local p=center+g.Direction*forward+g.Right*side
                local hit=workspace:Raycast(Vector3.new(p.X,g.SurfaceY+12,p.Z),Vector3.new(0,-30,0),params)
                if hit and hit.Normal.Y>=.85 and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide
                    and math.min(hit.Instance.Size.X,hit.Instance.Size.Z)>=4
                    and math.abs(hit.Position.Y-g.SurfaceY)<3 then
                    local height=math.max(3,h.HipHeight+r.Size.Y*.5)+.3
                    local point=hit.Position+Vector3.new(0,height,0)
                    return CFrame.lookAt(point,point+g.Direction),"Native End platform"
                end
            end
        end
        return nil,"No solid landing found on End platform"
    end
    function M:VisualsAndPads()
        local fake,safe,pads=0,0,0
        for _,record in pairs(self.Records)do
            if record.Fake then fake+=1 else safe+=1 end
            if enabled("reveal") and record.Model:IsDescendantOf(self.Holder) then
                if not record.Highlight then
                    local h=Instance.new("Highlight");h.Name="GlassMarker";h.Adornee=record.Model
                    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop;h.FillTransparency=.55;h.OutlineTransparency=0
                    h.Parent=self.Folder;record.Highlight=h
                end
                local color=record.Fake and Color3.fromRGB(255,65,75) or Color3.fromRGB(65,235,125)
                record.Highlight.FillColor=color;record.Highlight.OutlineColor=color
            else remove(record,"Highlight")end
            if enabled("walkfake") and record.Fake then
                if not record.Pad then
                    record.Pad=collisionPart("FakeGlassSupport",Vector3.new(record.Size.X+.2,.25,record.Size.Z+.2),
                        record.CFrame*CFrame.new(0,record.Size.Y*.5+.4,0),self.Folder)
                end
                pads+=1
            else remove(record,"Pad")end
        end
        if enabled("reveal") then self.Controllers.reveal.Status="Green: safe "..safe.." · red: fake "..fake end
        if enabled("walkfake") then self.Controllers.walkfake.Status="Local fake-glass supports: "..pads end
    end
    function M:CatchFloor()
        local g=self.Geometry
        if enabled("antifall") and g and g.MaxY-g.SurfaceY<2 then
            if not self.Floor then
                local center=Vector3.new(g.Center.X,g.SurfaceY-.6,g.Center.Z)
                self.Floor=collisionPart("BridgeCatchFloor",Vector3.new(g.Width,.4,g.Length),
                    CFrame.lookAt(center,center+g.Direction),self.Folder)
            end
            self.Controllers.antifall.Status="Local catch floor active"
        else
            if self.Floor then self.Floor:Destroy();self.Floor=nil end
            if enabled("antifall") then self.Controllers.antifall.Status="Waiting for flat bridge geometry" end
        end
    end
    function M:Recover()
        if not enabled("antifall") or not self.Geometry then return end
        local c,h,r=character();if not r then return end
        if self.LastCharacter~=c then self.LastCharacter=c;self.LastSafe=nil end
        if c:FindFirstChild("Ragdoll") then return end
        local g=self.Geometry
        local relative=CFrame.lookAt(g.Center,g.Center+g.Direction):PointToObjectSpace(r.Position)
        if math.abs(relative.X)>g.Width*.5+8 or math.abs(relative.Z)>g.Length*.5+8 then return end
        if r.Position.Y<g.SurfaceY-2 and self.LastSafe and os.clock()-(self.LastRecovery or 0)>.5 then
            self.LastRecovery=os.clock();c:PivotTo(self.LastSafe)
            r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
            self.Controllers.antifall.Recoveries+=1
        elseif r.Position.Y>=g.SurfaceY+2 and r.Position.Y<=g.SurfaceY+7 and h.FloorMaterial~=Enum.Material.Air then
            self.LastSafe=c:GetPivot()
        end
    end
    function M:Step()
        local any=false;for _,c in pairs(self.Controllers)do if c.Enabled then any=true;break end end
        local map=workspace:FindFirstChild("GlassBridge")
        local holder=map and map:FindFirstChild("GlassHolder")
        if not any or not active() or not holder then
            if self.Map then self:Reset()end
            for _,c in pairs(self.Controllers)do if c.Enabled then c.Status="Waiting for Glass Bridge" end end
            return
        end
        if map~=self.Map or holder~=self.Holder then
            self:Reset();self.Map=map;self.Holder=holder
            self.Folder=Instance.new("Folder");self.Folder.Name="AllenGlassBridge";self.Folder.Parent=workspace
        end
        self:Scan();self:VisualsAndPads();self:CatchFloor()
        if enabled("finish") then
            local c,h,r=character();local s=self.Controllers.finish
            if c and self.Teleported==c then s.Status="Teleported to End platform"
            elseif c and not LP:GetAttribute("IsGuard") then
                local target,reason=self:FindFinish()
                if target and self.Geometry and math.abs(r.Position.Y-self.Geometry.SurfaceY)<100 then
                    c:PivotTo(target);r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
                    self.Teleported=c;s.Status="Teleported to End platform";s.Teleports+=1
                else s.Status=reason or "Waiting for bridge participation" end
            else s.Status="Waiting for living character" end
        end
    end
    function M:Refresh()
        local ok,err=pcall(self.Step,self)
        if not ok then
            for _,c in pairs(self.Controllers)do c.Enabled=false;c.Status="Stopped: "..tostring(err):sub(1,100)end
            self:Reset();self:SyncEngine();warn("[Allen Glass Bridge] "..tostring(err))
        end
    end
    local function onFrame(dt)
        if M.Destroyed then return end
        M.Elapsed+=dt
        if M.Elapsed>=.25 then M.Elapsed=0;M:Refresh() end
        if M.Map then
            local ok,err=pcall(M.Recover,M)
            if not ok then local c=M.Controllers.antifall;if c then c.Enabled=false;c.Status="Recovery stopped: "..tostring(err):sub(1,90)end;M:SyncEngine()end
        end
    end
    function M:SyncEngine()
        local running=false
        for _,c in pairs(self.Controllers)do running=running or(c.Enabled and not c.Destroyed)end
        if not running then
            if self.Connection then self.Connection:Disconnect();self.Connection=nil end
            self.Elapsed=0;self:Reset()
        elseif not self.Connection then
            self.Elapsed=0;self.Connection=RunService.Heartbeat:Connect(onFrame)
        end
    end
    function M:Create(mode)
        local key="__ALLEN_GLASS_"..mode
        local previous=self.Controllers[mode]
        if previous then previous:SetEnabled(false);previous.Destroyed=true end
        local c={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Recoveries=0,Teleports=0}
        function c:SetEnabled(value)
            if self.Destroyed then return end
            value=value==true
            if self.Enabled==value then return end
            self.Enabled=value
            if mode=="finish" then M.Teleported=nil end
            M:SyncEngine()
            if M.Connection then M:Refresh()end
            if not self.Enabled then self.Status="Off" end
        end
        function c:GetSnapshot()
            return {Enabled=self.Enabled,Status=self.Status,Recoveries=self.Recoveries,Teleports=self.Teleports}
        end
        function c:InspectFinish() return M:FindFinish() end
        function c:Destroy()
            if self.Destroyed then return end
            self:SetEnabled(false);self.Destroyed=true
            if M.Controllers[mode]==self then M.Controllers[mode]=nil end
            if env[key]==self then env[key]=nil end
            if not next(M.Controllers)then
                M:Reset();M.Destroyed=true;if M.Connection then M.Connection:Disconnect();M.Connection=nil end
                if env.__ALLEN_GLASS_MANAGER==M then env.__ALLEN_GLASS_MANAGER=nil end
            end
        end
        self.Controllers[mode]=c;env[key]=c;return c
    end
end
return M:Create(MODE)
]====],
HNS=[====[
return function(MODE)
-- Allen Scripts Hide & Seek suite. MODE is supplied by the hub build.
-- Scoped map index, native movement/actions, reversible local modifications.
assert(game.GameId==7008097940,"Open Ink Game to use Hide & Seek")
local Players=game:GetService("Players")
local LP=Players.LocalPlayer
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local Pathfinding=game:GetService("PathfindingService")
local validModes={exits=true,doors=true,players=true,keys=true,stairs=true,spikes=true,collect=true,dodge=true,stamina=true,follow=true,hitboxes=true,teleport=true,disablespikes=true}
assert(validModes[MODE],"Unsupported Hide & Seek feature")
assert(MODE~="dodge","DODGE! is disabled while investigating crash and timeout reports")
local env=getgenv()
local KnifePolicy=(function()
local Policy={}
-- Estimated knife volume: exact caller-supplied HitboxSize/CFrameOffset is unavailable.
function Policy.InAttackBox(forward,lateral,height,range)
    return forward>0 and forward<=range and math.abs(lateral)<=3.5 and math.abs(height)<=5
end
function Policy.Prediction(x,z)
    if x~=x or z~=z or math.abs(x)==math.huge or math.abs(z)==math.huge then return 0,0 end
    x*=.1;z*=.1
    local length=math.sqrt(x*x+z*z)
    if length>10 then x=x/length*10;z=z/length*10 end
    return x,z
end
return Policy

end)()
local M=env.__ALLEN_HNS_MANAGER
if M and not M.Destroyed and not M.StopsWhenOff then
    local old=M
    local list={}for _,c in pairs(old.Controllers or{})do list[#list+1]=c end
    for _,c in ipairs(list)do if type(c.Destroy)=="function"then pcall(c.Destroy,c)end end
    if old.Connection then pcall(function()old.Connection:Disconnect()end)end
    if type(old.Reset)=="function"then pcall(old.Reset,old)end
    old.Destroyed=true;env.__ALLEN_HNS_MANAGER=nil;M=nil
end
if not M or M.Destroyed then
    M={Controllers={},StopsWhenOff=true,Generation=0,Connections={},Animators={},Targets={},Doors={},Exits={},Keys={},Stairs={},Spikes={},
        Originals={},Covers={},Elapsed=0,RouteClock=0,Threats={},LastDodge=0,NextPeers=0}
    env.__ALLEN_HNS_MANAGER=M
    local colors={Blue=Color3.fromRGB(65,155,255),Red=Color3.fromRGB(255,65,75),Green=Color3.fromRGB(70,235,135),
        Yellow=Color3.fromRGB(255,205,65),White=Color3.fromRGB(220,220,230)}
    local function enabled(mode)local c=M.Controllers[mode];return c and c.Enabled and not c.Destroyed end
    local function live(p)
        if not p then return end
        local c=p.Character;local h=c and c:FindFirstChildOfClass("Humanoid");local r=c and c:FindFirstChild("HumanoidRootPart")
        if c and h and r and h.Health>0 and not c:FindFirstChild("Dead") then return c,h,r end
    end
    local function active()
        local values=workspace:FindFirstChild("Values");local current=values and values:FindFirstChild("CurrentGame")
        return current and current.Value=="HideAndSeek" and not workspace:GetAttribute("HIDEANDSEEKOVER")
    end
    local function hunter(p)return p:GetAttribute("IsHunter")==true end
    local function hider(p)return p:GetAttribute("IsHider")==true and p:GetAttribute("HNSDidEscape")~=true end
    local function nearest(predicate,maxRange)
        local _,_,r=live(LP);if not r then return end
        local target,distance=nil,maxRange or math.huge
        for _,p in ipairs(Players:GetPlayers())do
            local _,_,other=live(p)
            if p~=LP and other and predicate(p) then
                local d=(other.Position-r.Position).Magnitude
                if d<distance then target=p;distance=d end
            end
        end
        return target,distance
    end
    local function objectPart(object)
        if object:IsA("BasePart") then return object end
        if object:IsA("Model") then return object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart",true)end
    end
    local function restore(mode)
        local records=M.Originals[mode]
        if not records then return end
        for object,properties in pairs(records)do for property,record in pairs(properties)do
            pcall(function()if object[property]==record.Value then object[property]=record.Original end end)
        end end
        M.Originals[mode]=nil
    end
    local function set(mode,object,property,value)
        local records=M.Originals[mode] or {};M.Originals[mode]=records
        local values=records[object] or {};records[object]=values
        if not values[property] then values[property]={Original=object[property],Value=value}end
        values[property].Value=value;object[property]=value
    end
    local function clearMarks(c)
        if not c then return end
        for _,mark in pairs(c.Marks)do mark:Destroy()end;table.clear(c.Marks)
    end
    local function restoreEquipment()
        local lease=M.DodgeEquipment;M.DodgeEquipment=nil
        if not lease then return end
        local c,h=live(LP)
        if c==lease.Character and lease.Tool.Parent==c then
            if lease.Previous and lease.Previous.Parent==lease.Backpack then h:EquipTool(lease.Previous)
            elseif not lease.Previous then h:UnequipTools()end
        end
    end
    function M:Reset()
        if self.FinishCollection then self.FinishCollection()end
        self.KeyVisited=nil;self.NextKeyAt=nil
        self.Generation+=1
        restoreEquipment()
        if self.Moving then local _,h=live(LP);if h then h:Move(Vector3.zero,false)end end
        self.Moving=false
        for _,connection in ipairs(self.Connections)do connection:Disconnect()end;table.clear(self.Connections)
        for _,connection in pairs(self.Animators)do connection:Disconnect()end;table.clear(self.Animators)
        for _,c in pairs(self.Controllers)do clearMarks(c)end
        restore("hitboxes");restore("disablespikes")
        if self.Folder then self.Folder:Destroy()end
        self.Folder=nil;self.Map=nil;self.Motion=nil;self.RoutePending=false;self.Teleported=nil
        self.EvadeUntil=nil;self.DodgeItemUntil=nil
        for _,name in ipairs({"Targets","Doors","Exits","Keys","Stairs","Spikes","Threats","Covers"})do table.clear(self[name])end
    end
    local function inDoor(v)
        while v and v~=M.Map do
            if v.Name=="FullDoorAnimated" or v.Name=="EXITDOOR" or v:GetAttribute("KeyNeeded")~=nil then return true end
            v=v.Parent
        end
        return false
    end
    local function index(v)
        if not v.Parent then return end
        if v:IsA("Model") then
            if v.Name=="EXITDOOR" then M.Exits[v]=true end
            if v.Name=="FullDoorAnimated" then M.Doors[v]=true end
        end
        if v:IsA("Model") or v:IsA("BasePart") then
            local name=v.Name:lower()
            if M.Map and v:IsDescendantOf(M.Map) then
                if name:find("stair",1,true) then M.Stairs[v]=true end
                if name:find("spike",1,true) then M.Spikes[v]=true end
            end
            local keyName=name:find("key",1,true) and not name:find("hole",1,true) and not name:find("holder",1,true)
                and not name:find("needed",1,true) and not name:find("prompt",1,true)
            if keyName and not inDoor(v) and not v:FindFirstAncestor("Live") then
                local parent=v.Parent
                if not (parent and parent.Name:lower():find("key",1,true)) then M.Keys[v]=true end
            end
        elseif v:IsA("ProximityPrompt") and not inDoor(v) then
            if (v.ObjectText.." "..v.ActionText):lower():find("key",1,true) then
                local object=v:FindFirstAncestorOfClass("Model") or v.Parent
                if object==M.Map then object=v.Parent end
                if object and objectPart(object) then M.Keys[object]=true end
            end
        end
    end
    local function watch(root)
        if not root then return end
        local generation=M.Generation
        M.Connections[#M.Connections+1]=root.DescendantAdded:Connect(index)
        task.spawn(function()
            for i,v in ipairs(root:GetDescendants())do
                if M.Destroyed or M.Generation~=generation then return end
                index(v);if i%256==0 then task.wait()end
            end
        end)
    end
    local function mark(mode,objects,color)
        local c=M.Controllers[mode];if not c then return end
        if not c.Enabled then clearMarks(c);return end
        local seen,n={},0
        for object in pairs(objects)do
            if object:IsDescendantOf(workspace) and objectPart(object) and n<180 then
                n+=1;seen[object]=true
                local h=c.Marks[object]
                if not h then
                    h=Instance.new("Highlight");h.Name="AllenHNSHighlight";h.Adornee=object
                    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop;h.FillTransparency=.75;h.OutlineTransparency=0
                    h.Parent=M.Folder;c.Marks[object]=h
                end
                local value=type(color)=="function" and color(object) or color
                h.FillColor=value;h.OutlineColor=value
                if mode=="players" then
                    local player=Players:GetPlayerFromCharacter(object)
                    local head=object:FindFirstChild("Head")or object:FindFirstChild("HumanoidRootPart")
                    local tag=h:FindFirstChild("PlayerName")
                    if player and head and head:IsA("BasePart")then
                        if not tag then
                            tag=Instance.new("BillboardGui");tag.Name="PlayerName"
                            tag.Size=UDim2.fromOffset(240,44);tag.StudsOffset=Vector3.new(0,3,0)
                            tag.AlwaysOnTop=true;tag.Parent=h
                            local label=Instance.new("TextLabel");label.Name="NameLabel"
                            label.Size=UDim2.fromScale(1,1);label.BackgroundTransparency=1
                            label.Font=Enum.Font.GothamBold;label.TextSize=14
                            label.TextStrokeColor3=Color3.new(0,0,0);label.TextStrokeTransparency=.2
                            label.Parent=tag
                        end
                        tag.Adornee=head;tag.Enabled=true
                        tag.NameLabel.Text=player.DisplayName==player.Name and player.Name or player.DisplayName.." (@"..player.Name..")"
                        tag.NameLabel.TextColor3=value
                    elseif tag then tag:Destroy()end
                end
            elseif not object.Parent then objects[object]=nil end
        end
        for object,h in pairs(c.Marks)do if not seen[object]then h:Destroy();c.Marks[object]=nil end end
        c.Status=n.." highlighted"
    end
    local function safeDirection(point,from)
        local direction=Vector3.new(point.X-from.X,0,point.Z-from.Z)
        if direction.Magnitude<.1 then return nil end
        direction=direction.Unit
        local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances={workspace:FindFirstChild("Live") or LP.Character};params.IgnoreWater=true
        local floor=workspace:Raycast(from+direction*4,Vector3.new(0,-12,0),params)
        local wall=workspace:Raycast(from,direction*4,params)
        if not floor or wall or floor.Instance.Name:lower():find("spike",1,true) then return nil end
        return direction
    end
    local function route(owner,target,point)
        local _,_,r=live(LP);if not r or M.RoutePending then return end
        if os.clock()-(M.RouteClock or 0)<1.5 and M.Motion and M.Motion.Target==target then return end
        M.RouteClock=os.clock();M.RoutePending=true
        local generation=M.Generation;local origin=r.Position
        task.spawn(function()
            local path=Pathfinding:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=true,WaypointSpacing=5})
            local ok=pcall(path.ComputeAsync,path,origin,point)
            if generation~=M.Generation then return end
            M.RoutePending=false
            if not enabled(owner)then return end
            if ok and path.Status==Enum.PathStatus.Success then
                M.Motion={Owner=owner,Target=target,Waypoints=path:GetWaypoints(),Index=2}
            else M.Motion=nil;M.Controllers[owner].Status="No walkable route found" end
        end)
    end
    local function knifeAttacker(p)
        if not p or p==LP then return false end
        local c=live(p)
        return c and c:FindFirstChild("Knife") and (not active() or hunter(p))
    end
    local function aimedKnifeThreat(attacker)
        local threat=M.Threats[attacker]
        if type(threat)~="table" or threat.Expires<=os.clock() or not threat.Track.IsPlaying
            or threat.Character~=attacker.Character or not knifeAttacker(attacker)then return false end
        local c,_,other=live(attacker);local _,_,r=live(LP)
        if not c or not r or not c:FindFirstChild("Knife")then return false end
        local offset=r.Position-other.Position
        -- Geometry gate: estimated oriented attack volume versus actual local body parts.
        -- HB caller dimensions are unavailable; these are explicitly estimated, not server hitboxes.
        local box=other.CFrame*CFrame.new(0,0,-threat.Range/2)
        local overlap=OverlapParams.new();overlap.FilterType=Enum.RaycastFilterType.Include
        overlap.FilterDescendantsInstances={LP.Character}
        local intersecting=false
        local body={HumanoidRootPart=true,Head=true,Torso=true,UpperTorso=true,LowerTorso=true,
            ["Right Arm"]=true,["Left Arm"]=true,["Right Leg"]=true,["Left Leg"]=true}
        for _,part in ipairs(workspace:GetPartBoundsInBox(box,Vector3.new(7,10,threat.Range),overlap))do
            if body[part.Name]then intersecting=true;break end
        end
        if not intersecting then return false end
        local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances={workspace:FindFirstChild("Live") or c,LP.Character}
        params.IgnoreWater=true;params.RespectCanCollide=true
        return workspace:Raycast(other.Position,offset,params)==nil
    end
    local function onCooldown(c,tool)
        for _,child in ipairs(c:GetChildren())do
            if not child:IsA("Tool")then
                local id=child:GetAttribute("CD")
                if id and (id==tool.Name or id==tool:GetAttribute("Require"))then return true end
            end
        end
        return false
    end
    local function evade(attacker)
        if not enabled("dodge") or os.clock()-M.LastDodge<.55 then return end
        if not aimedKnifeThreat(attacker)then return end
        local threat=M.Threats[attacker]
        if not threat or threat.Attempted then return end
        local c,h,r=live(LP);local _,_,other=live(attacker)
        if not r or not other or c:FindFirstChild("Ragdoll") or c:FindFirstChild("DisableMovement")then return end
        local bag=LP:FindFirstChildOfClass("Backpack")
        local tool=c:FindFirstChild("DODGE!") or bag and bag:FindFirstChild("DODGE!")
        if not tool or not tool:IsA("Tool")then M.Controllers.dodge.Status="DODGE! item required";return end
        if onCooldown(c,tool)then M.Controllers.dodge.Status="DODGE! cooldown";return end
        -- Consume the swing before scheduling input: failures never retry this attack.
        threat.Attempted=true
        M.LastDodge=os.clock()
        M.Controllers.dodge.Status="Attempting DODGE! hotbar input"
        local generation=M.Generation
        task.defer(function()
            if generation~=M.Generation or not enabled("dodge")then return end
            if M.Threats[attacker]~=threat or not aimedKnifeThreat(attacker)then
                M.EvadeUntil=nil;restoreEquipment();M.Controllers.dodge.Status="Knife threat no longer aimed at you";return
            end
            if c~=LP.Character then return end
            if onCooldown(c,tool)then M.Controllers.dodge.Status="DODGE! cooldown";return end
            local ok,err=pcall(function()
                local input=game:GetService("UserInputService")
                assert(not input:GetFocusedTextBox(),"Close the text box before dodging")
                local gui=LP:FindFirstChildOfClass("PlayerGui")
                local hotbar=gui and gui:FindFirstChild("Hotbar")
                hotbar=hotbar and hotbar:FindFirstChild("Backpack")
                hotbar=hotbar and hotbar:FindFirstChild("Hotbar")
                local slot
                if hotbar then for _,button in ipairs(hotbar:GetChildren())do
                    local label=button:FindFirstChild("ToolName")
                    if button:IsA("GuiButton") and button.Visible and label and label.Text==tool.Name then
                        slot=button;break
                    end
                end end
                assert(slot,"DODGE! must be visible in the hotbar")
                local vim=game:GetService("VirtualInputManager")
                local number=slot:FindFirstChild("Number")
                local names={['1']='One',['2']='Two',['3']='Three',['4']='Four',['5']='Five',
                    ['6']='Six',['7']='Seven',['8']='Eight',['9']='Nine',['0']='Zero',['E']='E',['T']='T',['Y']='Y'}
                local key=number and names[number.Text]
                if input.KeyboardEnabled and key then
                    local code=Enum.KeyCode[key]
                    vim:SendKeyEvent(true,code,false,game)
                    task.delay(.03,function()pcall(function()vim:SendKeyEvent(false,code,false,game)end)end)
                else
                    local center=slot.AbsolutePosition+slot.AbsoluteSize/2
                    local top=gui:GetGuiObjectsAtPosition(center.X,center.Y)[1]
                    assert(top and (top==slot or top:IsDescendantOf(slot)),"DODGE! hotbar button is covered")
                    vim:SendMouseButtonEvent(center.X,center.Y,0,true,game,0)
                    task.delay(.03,function()pcall(function()
                        vim:SendMouseButtonEvent(center.X,center.Y,0,false,game,0)
                    end)end)
                end
                local state=M.Controllers.dodge
                state.Status="Input sent · checking dodge cooldown"
                task.delay(.45,function()
                    if generation~=M.Generation or not enabled("dodge") or c~=LP.Character then return end
                    if onCooldown(c,tool)then
                        state.Actions+=1;state.Status="DODGE! cooldown observed"
                    else state.Status="Input unconfirmed · no dodge cooldown observed"end
                    M.DodgeStatusUntil=os.clock()+3
                end)
            end)
            if not ok then M.Controllers.dodge.Status="DODGE! unavailable: "..tostring(err):sub(1,110);M.DodgeStatusUntil=os.clock()+5;warn("[DODGE INPUT ERROR] "..tostring(err))end
        end)
    end
    local function peers()
        local objects={}
        for _,p in ipairs(Players:GetPlayers())do
            local c,_,r=live(p)
            if p~=LP and c then
                objects[c]=true
                if enabled("dodge") and knifeAttacker(p)then
                    local animator=c:FindFirstChildOfClass("Humanoid") and c:FindFirstChildOfClass("Humanoid"):FindFirstChildOfClass("Animator")
                    if animator and not M.Animators[animator]then
                        M.Animators[animator]=animator.AnimationPlayed:Connect(function(track)
                            local id=track.Animation and track.Animation.AnimationId:match("%d+")
                            local profile=M.AttackIds and M.AttackIds[id]
                            if enabled("dodge") and profile then
                                M.Threats[p]={Track=track,Character=c,Range=profile.Range,
                                    Expires=os.clock()+math.clamp(.6/math.max(.2,track.Speed),.2,.9)}
                                -- Animation identifies a swing; the geometry poll decides whether to press.
                            end
                        end)
                    end
                end
            end
        end
        for animator,connection in pairs(M.Animators)do
            if not animator:IsDescendantOf(workspace) or not enabled("dodge")then connection:Disconnect();M.Animators[animator]=nil end
        end
        if not active()then return end
        mark("players",objects,function(c)
            local p=Players:GetPlayerFromCharacter(c)
            return p and hider(p) and colors.Blue or p and hunter(p) and colors.Red or colors.White
        end)
    end
    local function loadAttacks()
        M.AttackIds={}
        local a=RS:FindFirstChild("Animations");a=a and a:FindFirstChild("Abilities")
        local knife=a and a:FindFirstChild("Knife")
        if knife then for _,v in ipairs(knife:GetDescendants())do
            if v:IsA("Animation") and not v.Name:lower():find("victim",1,true) and (v.Name:lower():find("swing") or v.Name:lower():find("stab") or v.Name:lower():find("slash"))then
                local id=v.AnimationId:match("%d+")
                if id then M.AttackIds[id]={Range=v.Name:lower():find("lunge",1,true) and 14 or 8}end
            end
        end end
    end
    local function spikes()
        if not enabled("disablespikes")then
            restore("disablespikes");for object,cover in pairs(M.Covers)do cover:Destroy();M.Covers[object]=nil end;return
        end
        local n=0
        for object in pairs(M.Spikes)do if object:IsDescendantOf(M.Map) then
            local parent=object.Parent;local nested=false
            while parent and parent~=M.Map do if M.Spikes[parent]then nested=true;break end;parent=parent.Parent end
            if not nested then
                n+=1
                local parts=object:IsA("BasePart") and {object} or object:GetDescendants()
                for _,part in ipairs(parts)do if part:IsA("BasePart")then
                    set("disablespikes",part,"CanTouch",false);set("disablespikes",part,"CanCollide",false)
                    set("disablespikes",part,"LocalTransparencyModifier",1)
                end end
                if not M.Covers[object]then
                    local cf,size
                    if object:IsA("Model")then cf,size=object:GetBoundingBox()else cf,size=object.CFrame,object.Size end
                    if size.X<120 and size.Z<120 and size.Y<30 then
                        local cover=Instance.new("Part");cover.Name="LocalSpikeCover";cover.Anchored=true;cover.CanCollide=true
                        cover.CanTouch=false;cover.Transparency=1;cover.CastShadow=false
                        cover.Size=Vector3.new(size.X+.5,.4,size.Z+.5);cover.CFrame=cf*CFrame.new(0,size.Y*.5+.5,0)
                        cover.Parent=M.Folder;M.Covers[object]=cover
                    end
                end
            end
        end end
        M.Controllers.disablespikes.Status=n.." local spike groups disabled · server hazards may apply"
    end
    local function hitboxes()
        if not enabled("hitboxes")then restore("hitboxes");return end
        local keep,n={},0
        for _,p in ipairs(Players:GetPlayers())do
            local _,_,r=live(p)
            if p~=LP and r and (hunter(LP) and hider(p) or hider(LP) and hunter(p))then
                keep[r]=true;n+=1
                set("hitboxes",r,"Size",Vector3.new(6,6,6));set("hitboxes",r,"CanCollide",false)
                set("hitboxes",r,"Transparency",.7);set("hitboxes",r,"Color",colors.Red)
            end
        end
        local records=M.Originals.hitboxes
        if records then for object,values in pairs(records)do if not keep[object]then
            for property,record in pairs(values)do pcall(function()if object[property]==record.Value then object[property]=record.Original end end)end
            records[object]=nil
        end end end
        M.Controllers.hitboxes.Status=n.." local hitboxes · server range applies"
    end
    local function finishCollection()
        local trip=M.KeyTrip;M.KeyTrip=nil
        if not trip then return end
        if trip.Prompt then pcall(function()trip.Prompt:InputHoldEnd()end)end
        local c,_,r=live(LP)
        if c==trip.Character and r then
            c:PivotTo(trip.Origin)
            r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
        end
        M.NextKeyAt=os.clock()+.4
    end
    M.FinishCollection=finishCollection
    local function collect()
        if not enabled("collect")then finishCollection();return false end
        local c,h,r=live(LP);if not r then finishCollection();return false end
        local s=M.Controllers.collect
        local trip=M.KeyTrip
        if trip then
            M.Motion=nil
            if c~=trip.Character or not active() or not trip.Key.Parent or os.clock()>=trip.ReturnAt then
                finishCollection();s.Status="Returned from key pickup";return true
            end
            if not trip.Attempted and os.clock()>=trip.PickupAt then
                trip.Attempted=true
                local prompt=trip.Key:FindFirstChildWhichIsA("ProximityPrompt",true)
                local distance=(trip.Part.Position-r.Position).Magnitude
                if prompt and prompt.Enabled and distance<=prompt.MaxActivationDistance then
                    -- Hold through the native prompt interface without replaying its remote.
                    trip.Prompt=prompt;prompt:InputHoldBegin()
                    trip.ReturnAt=os.clock()+math.clamp(prompt.HoldDuration,0,5)+.25
                    s.Actions+=1;s.Status="Attempting dropped-key pickup"
                elseif distance<=5 and type(firetouchinterest)=="function" and trip.Part:FindFirstChildOfClass("TouchTransmitter")then
                    firetouchinterest(r,trip.Part,0);firetouchinterest(r,trip.Part,1)
                    trip.ReturnAt=os.clock()+.3;s.Actions+=1;s.Status="Attempting key touch pickup"
                else trip.ReturnAt=os.clock()+.3;s.Status="Waiting for native key pickup" end
            end
            return true
        end
        if os.clock()<(M.NextKeyAt or 0)then return true end
        if c:FindFirstChild("Ragdoll") or c:FindFirstChild("DisableMovement")then
            s.Status="Waiting for movement recovery";return true
        end
        M.KeyVisited=M.KeyVisited or setmetatable({},{__mode="k"})
        local best,part,distance=nil,nil,math.huge
        for object in pairs(M.Keys)do
            local p=object.Parent and objectPart(object)
            if p and not M.KeyVisited[object] and object:IsDescendantOf(workspace)then
                local d=(p.Position-r.Position).Magnitude
                if d<distance then best=object;part=p;distance=d end
            end
        end
        if not best then s.Status="Waiting for new dropped keys";return false end
        M.Motion=nil;M.KeyVisited[best]=true
        local now=os.clock()
        M.KeyTrip={Character=c,Origin=c:GetPivot(),Key=best,Part=part,PickupAt=now+.2,ReturnAt=now+1}
        c:PivotTo(CFrame.new(part.Position+Vector3.new(0,2.5,0))*r.CFrame.Rotation)
        r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
        s.Status="Teleported to dropped key · will return"
        return true
    end
    function M:Step()
        local any=false;for _,c in pairs(self.Controllers)do if c.Enabled then any=true;break end end
        local map=workspace:FindFirstChild("HideAndSeekMap")
        -- DODGE! is also usable in private-server lobby tests. Other HNS modes stay gated.
        if any and enabled("dodge") and (not active() or not map)then
            if self.Map then self:Reset()end
            if not self.AttackIds then loadAttacks()end
            local c=live(LP);local bag=LP:FindFirstChildOfClass("Backpack")
            local tool=c and (c:FindFirstChild("DODGE!") or bag and bag:FindFirstChild("DODGE!"))
            if tool then
                peers()
                for attacker,threat in pairs(self.Threats)do
                    if threat.Expires<=os.clock() or not threat.Track.IsPlaying then self.Threats[attacker]=nil
                    elseif aimedKnifeThreat(attacker)then evade(attacker)end
                end
                if os.clock()-(self.LastDodge or 0)>.6 and os.clock()>(self.DodgeStatusUntil or 0)then self.Controllers.dodge.Status="Watching attack-box overlap · outside Hide & Seek"end
            else self.Controllers.dodge.Status="DODGE! item required"end
            for mode,state in pairs(self.Controllers)do if mode~="dodge"and state.Enabled then state.Status="Waiting for Hide & Seek"end end
            return
        end
        if not any or not active() or not map then
            if self.Map then self:Reset()end
            for _,c in pairs(self.Controllers)do if c.Enabled then c.Status="Waiting for Hide & Seek"end end
            return
        end
        if self.Map~=map then
            self:Reset();self.Map=map;self.Folder=Instance.new("Folder");self.Folder.Name="AllenHideAndSeek";self.Folder.Parent=workspace
            watch(map);watch(workspace:FindFirstChild("Effects"));loadAttacks()
        end
        local c,h,r=live(LP)
        if enabled("stamina")then
            local value=c and c:FindFirstChild("StaminaVal")
            if value and value:IsA("NumberValue")then if value.Value<100 then value.Value=100 end;self.Controllers.stamina.Status="Client stamina kept at 100"
            else self.Controllers.stamina.Status="Waiting for native sprint stamina value"end
        end
        mark("exits",self.Exits,colors.Green);mark("doors",self.Doors,colors.Yellow)
        mark("keys",self.Keys,colors.Yellow);mark("stairs",self.Stairs,colors.White);mark("spikes",self.Spikes,colors.Red)
        peers();spikes();hitboxes()
        if not r then return end
        if enabled("dodge")then
            for attacker,threat in pairs(self.Threats)do
                if threat.Expires<=os.clock() or not threat.Track.IsPlaying then self.Threats[attacker]=nil
                elseif aimedKnifeThreat(attacker)then evade(attacker)end
            end
            if os.clock()-(self.LastDodge or 0)>.6 and os.clock()>(self.DodgeStatusUntil or 0)then self.Controllers.dodge.Status="Watching attack-box overlap · one press per swing"end
        end
        local collecting=collect()
        if not collecting and enabled("follow")then
            local target=nearest(hider,180)
            if target then local _,_,other=live(target);route("follow",target,other.Position);self.Controllers.follow.Status="Following "..target.DisplayName
            else self.Controllers.follow.Status="Waiting for nearby blue-team hider"end
        end
        if not collecting and enabled("teleport")then
            local s=self.Controllers.teleport
            if self.Teleported==c then s.Status="Teleported to hider"
            else
                local target=nearest(hider,math.huge)
                local _,_,other=target and live(target)
                -- Unpack explicitly: Lua's boolean expression only preserves the first return.
                if target then local _,_,root=live(target);other=root end
                if other then
                    local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude;params.FilterDescendantsInstances={workspace:FindFirstChild("Live") or c}
                    for _,offset in ipairs({other.CFrame.RightVector*4,-other.CFrame.RightVector*4,-other.CFrame.LookVector*4})do
                        local p=other.Position+offset
                        local hit=workspace:Raycast(p+Vector3.new(0,4,0),Vector3.new(0,-14,0),params)
                        if hit and hit.Normal.Y>.7 and not hit.Instance.Name:lower():find("spike",1,true)
                            and not workspace:Raycast(other.Position,offset,params)then
                            local point=hit.Position+Vector3.new(0,math.max(3,h.HipHeight+r.Size.Y*.5)+.2,0)
                            c:PivotTo(CFrame.lookAt(point,Vector3.new(other.Position.X,point.Y,other.Position.Z)))
                            r.AssemblyLinearVelocity=Vector3.zero;self.Teleported=c;s.Actions+=1;s.Status="Teleported near "..target.DisplayName;break
                        end
                    end
                    if self.Teleported~=c then s.Status="No safe landing beside hider"end
                else s.Status="Waiting for living hider"end
            end
        end
    end
    local renderName="AllenHNS_"..game:GetService("HttpService"):GenerateGUID(false)
    local function renderStep()
        if M.Destroyed then return end
        if (not M.Map or not active()) and not enabled("dodge")then return end
        local c,h,r=live(LP);if not r then return end
        if c:FindFirstChild("Ragdoll") or c:FindFirstChild("Stun") or c:FindFirstChild("DisableMovement")then
            if M.Moving then h:Move(Vector3.zero,false);M.Moving=false end;return
        end
        if enabled("dodge") and M.EvadeUntil and os.clock()<M.EvadeUntil then h:Move(M.EvadeDirection,false);M.Moving=true;return end
        local motion=M.Motion
        if motion and enabled(motion.Owner)then
            local waypoint=motion.Waypoints[motion.Index]
            while waypoint and (r.Position-waypoint.Position).Magnitude<3 do motion.Index+=1;waypoint=motion.Waypoints[motion.Index]end
            if waypoint then
                local direction=safeDirection(waypoint.Position,r.Position)
                if direction then h:Move(direction,false);if waypoint.Action==Enum.PathWaypointAction.Jump then h.Jump=true end;M.Moving=true;return end
                M.Controllers[motion.Owner].Status="Route blocked · stopped"
            end
            M.Motion=nil
        end
        if M.Moving then h:Move(Vector3.zero,false);M.Moving=false end
    end
    local function onFrame(dt)
        if M.Destroyed then return end
        M.Elapsed+=dt;if M.Elapsed<.1 then return end;M.Elapsed=0
        local ok,err=pcall(M.Step,M)
        if not ok then for _,c in pairs(M.Controllers)do c.Enabled=false;c.Status="Stopped: "..tostring(err):sub(1,110)end;M:Reset();M:SyncEngine();warn("[Allen HNS] "..tostring(err))end
    end
    function M:SyncEngine()
        local running=false
        for _,c in pairs(self.Controllers)do running=running or(c.Enabled and not c.Destroyed)end
        local motion=enabled("collect")or enabled("follow")or enabled("teleport")or enabled("dodge")
        if motion and not self.RenderBound then
            RunService:BindToRenderStep(renderName,Enum.RenderPriority.Input.Value+2,renderStep);self.RenderBound=true
        elseif not motion and self.RenderBound then
            RunService:UnbindFromRenderStep(renderName);self.RenderBound=false
            if self.Moving then local _,h=live(LP);if h then h:Move(Vector3.zero,false)end;self.Moving=false end
        end
        if not running then
            if self.Connection then self.Connection:Disconnect();self.Connection=nil end
            self.Elapsed=0;self:Reset()
        elseif not self.Connection then
            self.Elapsed=0;self.Connection=RunService.Heartbeat:Connect(onFrame)
        end
    end
    function M:Create(mode)
        local key="__ALLEN_HNS_"..mode
        local previous=self.Controllers[mode];if previous then previous:SetEnabled(false);previous.Destroyed=true end
        local s={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Marks={},Actions=0}
        function s:SetEnabled(value)
            if self.Destroyed then return end
            value=value==true
            if self.Enabled==value then return end
            self.Enabled=value
            if mode=="collect"then
                if not self.Enabled then finishCollection()else M.KeyVisited=nil end
            end
            if mode=="teleport"then M.Teleported=nil end
            if not self.Enabled then
                clearMarks(self);restore(mode)
                if M.Motion and M.Motion.Owner==mode then M.Motion=nil end
                if mode=="dodge"then M.EvadeUntil=nil;restoreEquipment()end
            end
            M:SyncEngine()
            local ok,err=true,nil
            if M.Connection then ok,err=pcall(M.Step,M)end
            if not ok then self.Enabled=false;M:Reset();M:SyncEngine();self.Status="Stopped: "..tostring(err):sub(1,110);error(err,0)end
            if not self.Enabled then self.Status="Off"end
        end
        function s:GetSnapshot()return {Enabled=self.Enabled,Status=self.Status,Actions=self.Actions}end
        function s:Destroy()
            if self.Destroyed then return end
            self:SetEnabled(false);self.Destroyed=true
            if M.Controllers[mode]==self then M.Controllers[mode]=nil end
            if env[key]==self then env[key]=nil end
            if not next(M.Controllers)then M:Reset();M.Destroyed=true;if M.Connection then M.Connection:Disconnect();M.Connection=nil end;RunService:UnbindFromRenderStep(renderName);M.RenderBound=false
                if env.__ALLEN_HNS_MANAGER==M then env.__ALLEN_HNS_MANAGER=nil end
            end
        end
        self.Controllers[mode]=s;env[key]=s;return s
    end
end
return M:Create(MODE)

end

]====],
}
-- Allen Scripts Hub general hub. Feature sources are bundled by the build script.
local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local LP=Players.LocalPlayer
local env=getgenv()
-- Restore the retired opponent-body expander, including standalone copies.
do
    local retired=env.__ALLEN_SKY_hitboxes
    if retired and type(retired.Destroy)=="function" then retired:Destroy() end
end
for _,key in ipairs({"__ALLEN_CANDY_ESP","__ALLEN_HALLOWEEN_SHOOT","__ALLEN_MATCH_bloodmoon","__ALLEN_MATCH_candy","__ALLEN_JUMP_ROPE","__ALLEN_ROPE_balance","__ALLEN_ROPE_bridge","__ALLEN_ROPE_antifall","__ALLEN_ROPE_fake","__ALLEN_ROPE_cutscene","__ALLEN_ROPE_disable","__ALLEN_ROPE_finish"})do
    local retired=env[key]
    if type(retired)=="table" and type(retired.Destroy)=="function"then pcall(retired.Destroy,retired)end
    env[key]=nil
end
if env.__ALLEN_GENERAL_HUB then env.__ALLEN_GENERAL_HUB:Destroy() end
if env.__ALLEN_SCRIPTS_HUB then env.__ALLEN_SCRIPTS_HUB:Destroy() end
local hub={Version="2026-11-27-r58",Destroyed=false,Connections={},Controllers={},Busy={},Rows={}}
hub.FeatureAttempts,hub.FeatureErrors={},{}
function hub:ReportFeatureError(feature,code,message)
    if self.Destroyed then return end
    local id=feature.Id or feature.Name or "hub"
    message=tostring(message or "Unknown script error")
    self.FeatureErrors[id]={Code=code,Message=message,Attempt=self.FeatureAttempts[id]or 0}
    env.__ALLEN_LAST_ERROR={Code=code,Feature=feature.Name or id,Message=message,Time=os.time()}
    warn("[Allen Scripts Hub]["..code.."]["..(feature.Name or id).."] "..message)
    if self.OnFeatureError then
        pcall(self.OnFeatureError,feature,code,message)
    else
        pcall(function()game:GetService("StarterGui"):SetCore("SendNotification",{
            Title="Allen Scripts Hub · "..code,Text=(feature.Name or id)..": "..message:sub(1,160),Duration=10})end)
    end
end
local INK,FF,ROSU,DUELS,MMM,SHINDO,BFNF,FNP,BLADE,UBG,HAJIME=7008097940,2404080894,3405992067,10766630653,2802559498,1511883870,2443177453,10258128048,4777817887,4730278139,10769763567
if game.GameId==HAJIME then
    -- Clear a console left by the former automatic route; launching is explicit now.
    local previous=env.HajimeRisingHub
    if type(previous)=="table" and type(previous.Unload)=="function" then pcall(previous.Unload) end
end
local FORSAKEN=6331902150
local gameName=game.GameId==FORSAKEN and "Forsaken" or game.GameId==HAJIME and "Hajime Rising" or game.GameId==INK and "Ink Game" or game.GameId==FF and "Funky Friday" or game.GameId==ROSU and "rosu!mania" or game.GameId==DUELS and "Funky Duels" or game.GameId==MMM and "Monday Morning Misery" or game.GameId==SHINDO and "Shindo Life" or game.GameId==BFNF and "Basically FNF: Remix" or game.GameId==FNP and "Friday Night Partying" or game.GameId==BLADE and "Blade Ball" or game.GameId==UBG and "Untitled Boxing Game" or game.GameId==8366716517 and "Sky Fighters" or "Other experience"
local note="Build r56 · all features OFF."
local ffFolder,ffActor
local factories={}
local function execute(name,mode)
    if mode then
        if not factories[name]then local fn,err=loadstring(SOURCES[name]);assert(fn,err);factories[name]=fn()end
        if name=="SkyCombat" then
            if not factories.SkyHitPrediction then
                local fn,err=loadstring(SOURCES.SkyHitPrediction);assert(fn,err);factories.SkyHitPrediction=fn()
            end
            return factories[name](mode,factories.SkyHitPrediction)
        end
        if name=="Match" then
            if not factories.SkyPowerThreats then
                local fn,err=loadstring(SOURCES.SkyPowerThreats);assert(fn,err);factories.SkyPowerThreats=fn()
            end
            return factories[name](mode,factories.SkyPowerThreats)
        end
        return factories[name](mode)
    end
    local fn,err=loadstring(SOURCES[name]);assert(fn,err);return fn()
end
local function localController(id,key)
    local current=hub.Controllers[id]
    if not current or current.Destroyed then current=env[key] end
    if current and not current.Destroyed and current.HubOnly and type(current.SetEnabled)=="function" then hub.Controllers[id]=current;return current end
end
local function prepareFF()
    if ffFolder and ffFolder.Parent then
        if not ffFolder:GetAttribute("Error") then return end
        ffFolder:Destroy();ffFolder=nil
    end
    assert(type(run_on_actor)=="function","This executor does not support Actor execution")
    ffActor=LP:WaitForChild("PlayerScripts"):FindFirstChild("ClientActor")
    assert(ffActor,"Funky Friday client is not ready")
    ffFolder=Instance.new("Folder");ffFolder.Name="AllenHubFFStatus";ffFolder.Parent=LP:WaitForChild("PlayerGui")
    ffFolder:SetAttribute("Ready",false)
    ffFolder:SetAttribute("DesiredEnabled",false)
    run_on_actor(ffActor,SOURCES.FFBridge)
end
local features={
    {Id="forsakenconsole",Section="Forsaken",Category="Forsaken",Name="Forsaken Feature Library",Subtitle="Search, favorites · generators, gears, ESP, aim and character controls",Game=FORSAKEN,Action=true},
    {Id="hajimeconsole",Section="Hajime Rising",Category="Hajime Rising",Name="Hajime Rising",Subtitle="Dark console · training, punching bags and configuration profiles",Game=HAJIME,Action=true},
    {Id="silentaim",Section="Jailbreak",Category="Aim",Name="Silent Aim",Subtitle="Jailbreak projectile adapter",Game=245662005,Source="SilentAim"},
    {Id="sky_safeplatforms",Section="Sky Fighters",Category="Movement",Name="Safe Platforms",Subtitle="Whole-arena solid stud floor · partly transparent",Game=8366716517,Key="__ALLEN_SKY_safeplatforms",Source="SkyPlatforms"},
    {Id="sky_antifall",Section="Sky Fighters",Category="Movement",Name="Anti Fall",Subtitle="Returns to recently verified safe ground",Game=8366716517,Key="__ALLEN_SKY_antifall",Source="SkyProtection"},
    {Id="sky_aura",Section="Sky Fighters",Category="Combat",Name="Kill Aura",Subtitle="All six fighting styles · equipped native attacks",Game=8366716517,Key="__ALLEN_SKY_aura",Source="SkyCombat",Mode="aura"},
    {Id="match_dodgeitem",Section="Sky Fighters",Category="Combat",Name="Auto Dodge",Subtitle="Melee timing + power warnings · native cooldowns",Game=8366716517,Key="__ALLEN_MATCH_dodgeitem",Source="Match",Mode="dodgeitem"},
    {Id="match_esp",Section="Sky Fighters",Category="Alerts",Name="Player ESP",Subtitle="Player highlights",Game=8366716517,Key="__ALLEN_MATCH_esp",Source="Match",Mode="esp"},
    {Id="match_dodge",Section="Sky Fighters",Category="Combat",Name="Attack Warnings",Subtitle="Native hitboxes · all current fighting styles",Game=8366716517,Key="__ALLEN_MATCH_dodge",Source="Match",Mode="dodge"},
    {Id="match_combat",Section="Sky Fighters",Category="Combat",Name="Full Auto Combat",Subtitle="Adaptive combat · map navigation · auto QTE · jumps",Game=8366716517,Key="__ALLEN_MATCH_combat",Source="Match",Mode="combat"},
    {Id="match_qte",Section="Sky Fighters",Category="Minigames",Name="Auto QTE",Subtitle="Native shrinking-circle prompt timing",Game=8366716517,Key="__ALLEN_MATCH_qte",Source="Match",Mode="qte"},
    {Id="match_rewards",Section="Sky Fighters",Category="Utility",Name="Auto Claim Playtime Rewards",Subtitle="Claims eligible playtime rewards",Game=8366716517,Key="__ALLEN_MATCH_rewards",Source="Match",Mode="rewards"},
    {Id="match_cooldown",Section="Sky Fighters",Category="Alerts",Name="Cooldown Display",Subtitle="Native dash readiness and available power timers",Game=8366716517,Key="__ALLEN_MATCH_cooldown",Source="Match",Mode="cooldown"},
    {Id="staresp",Section="Ink Game",Category="Alerts",Name="Star ESP",Subtitle="Collectible stars · lightweight outline and distance",Badge="Christmas",Game=INK,Key="__ALLEN_STAR_ESP",Source="StarESP"},
    {Id="ornamentesp",Section="Ink Game",Category="Alerts",Name="Ornament ESP",Subtitle="Native ornament pickups · distance labels",Badge="Christmas",Game=INK,Key="__ALLEN_ORNAMENT_ESP",Source="OrnamentESP"},
    {Id="inkantilag",Section="Ink Game",Category="Utility",Name="Anti Lag",Subtitle="Reduce visual effects and shadows · OFF restores settings",Game=INK,Key="__ALLEN_INK_ANTI_LAG",Source="InkAntiLag"},
    {Id="instantinteract",Section="Ink Game",Category="Utility",Name="Instant Interact",Subtitle="Remove local prompt holds · normal range",Game=INK,Key="__ALLEN_INSTANT_INTERACT",Source="InstantInteract"},
    {Id="pa",Section="Project: Afternight",Category="Rhythm",Name="Auto Play",Subtitle="Native botplay · taps and holds · game scoring rules",Badge="New",Game=4557322431,Key="__ALLEN_PA_AUTOPLAY",Source="PA"},
    {Id="ubgcombat",Section="Untitled Boxing Game",Category="Combat",Name="Auto Combat",Subtitle="Timed counters · stamina-aware defense · safe footwork",Badge="New",Game=UBG,Key="__ALLEN_UBG_COMBAT",Source="UBGCombat"},
    {Id="bladeparry",Section="Blade Ball",Category="Combat",Name="Auto Parry",Subtitle="Disabled after BAC anti-cheat kick",Badge="Testing",Unavailable=true,Game=BLADE,Key="__BLADE_AUTO_PARRY",Source="BladeParry"},
    {Id="bladebeep",Section="Blade Ball",Category="Alerts",Name="Red Ball Beep",Subtitle="Short sound when the ball turns red · manual parry",Badge="Blade Ball",Game=BLADE,Key="__BLADE_BALL_BEEP",Source="BladeBeep"},
    {Id="fnp",Section="Friday Night Partying",Category="Rhythm",Name="Auto Play",Subtitle="Native taps, sustains and chords · skips harmful notes",Badge="Friday Night Partying",Game=FNP,Key="__FNP_AUTOPLAY",Source="FNP"},
    {Id="bfnf",Section="Basically FNF: Remix",Category="Rhythm",Name="Auto Play",Subtitle="Native taps, holds and chords · local lanes",Badge="Basically FNF: Remix",Game=BFNF,Key="__BFNF_AUTOPLAY",Source="BFNF"},
    {Id="shindo",Section="Shindo Life",Category="Movement",Name="Auto Dodge + Auto Block",Subtitle="Native movement · automatic power guard",Badge="Shindo Life",Game=SHINDO,Key="__SHINDO_AUTO_DODGE",Source="Shindo"},
    {Id="perm_guard",Section="Ink Game",Category="Utility",Name="Perm Guard",Subtitle="Sets the local perm-guard flag; does not purchase the gamepass",Game=INK,Source="PermGuard"},
    {Id="unlock_dash",Section="Ink Game",Category="Movement",Name="Unlock Dash",Subtitle="Sets Faster Sprint to level 6 locally",Game=INK,Source="UnlockDash"},
    {Id="inkinjuries",Section="Ink Game",Category="Movement",Name="Remove Injuries",Subtitle="Red Light only · removes local injured walking and crawling",Game=INK,Source="RemoveInjuries"},
    {Id="inkrlgl",Section="Ink Game",Category="Movement",Name="Red Light, Green Light Auto Stop",Subtitle="Manual movement · stops on red until finish",Badge="Ink Game",Game=INK,Key="__ALLEN_INK_RLGL",Source="RLGL"},
    {Id="dalgonaauto",Section="Ink Game",Category="Minigames",Name="Auto-complete Dalgona",Subtitle="Triggers native cookie completion · one attempt per cookie",Badge="Ink Game",Game=INK,Key="__ALLEN_DALGONA_auto",Source="DalgonaAuto"},
    {Id="dalgonalighter",Section="Ink Game",Category="Minigames",Name="Dalgona Lighter",Subtitle="Temporary client-side native lighter · hold to use",Badge="Ink Game",Game=INK,Key="__ALLEN_DALGONA_lighter",Source="DalgonaLighter"},
    {Id="dalgonaanticrack",Section="Ink Game",Category="Minigames",Name="Dalgona Anti-crack",Subtitle="Wrong-click protection and fear control · timer still applies",Badge="Ink Game",Game=INK,Key="__ALLEN_DALGONA_anticrack",Source="DalgonaAntiCrack"},
    {Id="glassfinish",Section="Ink Game",Category="Minigames",Name="Finish Teleport",Subtitle="Glass Bridge · finds a solid landing on the End platform",Badge="Ink Game",Game=INK,Key="__ALLEN_GLASS_finish",Source="GlassFinish"},
    {Id="glassreveal",Section="Ink Game",Category="Minigames",Name="Reveal Safe / Fake Glass",Subtitle="Glass Bridge · green: safe · red: fake",Badge="Ink Game",Game=INK,Key="__ALLEN_GLASS_reveal",Source="GlassReveal"},
    {Id="glassantifall",Section="Ink Game",Category="Minigames",Name="Anti Fall",Subtitle="Glass Bridge · local catch floor and fall recovery",Badge="Ink Game",Game=INK,Key="__ALLEN_GLASS_antifall",Source="GlassAntiFall"},
    {Id="glasswalkfake",Section="Ink Game",Category="Minigames",Name="Walk on Fake Glass",Subtitle="Glass Bridge · temporary local supports above fake panes",Badge="Ink Game",Game=INK,Key="__ALLEN_GLASS_walkfake",Source="GlassWalkFake"},
    {Id="ff",Section="Funky Friday",Category="Rhythm",Name="Auto Play",Subtitle="Taps, holds and chords · native lane timing",Badge="Funky Friday",Game=FF},
    {Id="duels",Section="Funky Duels",Category="Rhythm",Name="Auto Play",Subtitle="Native taps, holds and chords · skips hurt notes",Badge="Funky Duels",Game=DUELS,Key="__FUNKY_DUELS_AUTOPLAY",Source="Duels"},
    {Id="mmm",Section="Monday Morning Misery",Category="Rhythm",Name="Auto Play",Subtitle="Native taps and holds · local lanes",Badge="Monday Morning Misery",Game=MMM,Key="__MMM_AUTOPLAY",Source="MMM"},
    {Id="rosu",Section="rosu!mania",Category="Rhythm",Name="Auto Play",Subtitle="Native taps, holds and releases · local charts",Badge="rosu!mania",Game=ROSU,Key="__ROSU_AUTOPLAY",Source="Rosu"},
}
features[#features+1]={Id="inktug",Section="Ink Game",Category="Minigames",Name="Auto Pull",Subtitle="Tug of War · native QTE timing",Badge="Ink Game",Game=INK,Key="__INK_TUG_AUTO_PULL",Source="Tug"}
features[#features+1]={Id="inkqte",Section="Ink Game",Category="Combat",Name="Auto QTE",Subtitle="Times native combat / struggle ring prompts",Badge="Ink Game",Game=INK,Key="__ALLEN_INK_AUTO_QTE",Source="AutoQTE"}
local hnsFeatures={
    {"players","Player ESP","Blue: hiders · red: seekers"},
    {"dodge","Auto Dodge (DODGE!)","Estimated knife-box overlap · one press per swing"},
}
for _,item in ipairs(hnsFeatures)do
    features[#features+1]={Id="hns_"..item[1],Section="Ink Game",Category="Minigames",Name=item[2],Subtitle=item[1]=="dodge" and "Knife + weak fists · dash prediction · one activation per swing" or item[3],Badge="Hide & Seek",Game=INK,Key="__ALLEN_HNS_"..item[1],Source=item[1]=="dodge" and "IsolatedDodge" or "HNS",Mode=item[1]~="dodge" and item[1] or nil}
end
local gameCategories={"All"}
local knownCategories={}
for _,feature in ipairs(features)do
    if not knownCategories[feature.Section]then
        knownCategories[feature.Section]=true;gameCategories[#gameCategories+1]=feature.Section
    end
end
local function snapshot(feature)
    if feature.Id=="match_qte" or feature.Id=="match_dodgeitem" then
        local full=env.__ALLEN_MATCH_combat
        if full and full.Enabled and not full.Destroyed then return {Enabled=feature.Id=="match_qte" and full.QTEEnabled or feature.Id=="match_dodgeitem" and full.ItemDodgeEnabled,Status="Managed by Full Auto Combat"}end
    end
    if feature.MobileUnsupported and UIS.TouchEnabled then return {Enabled=false,Status="Disabled on mobile after crash report"}end
    if feature.PCOnly and not UIS.KeyboardEnabled then return {Enabled=false,Status="PC only"} end
    if feature.Unavailable then return {Enabled=false,Status="Unavailable"} end
    if feature.Game and feature.Game~=game.GameId then return {Enabled=false,Status="Open "..feature.Section} end
    if feature.Id=="forsakenconsole" then
        local app=hub.ForsakenApp or env.AllensForsaken
        local running=type(app)=="table" and not app.Destroyed and app.Ready==true
        return {Enabled=running,Status=running and "Library running · click to re-execute" or "Click Launch to open the Forsaken library"}
    end
    if feature.Id=="hajimeconsole" then
        local app=hub.HajimeApp
        local running=type(app)=="table" and app.Alive==true
        return {Enabled=running,Status=running and "Console running · click to re-execute" or "Click Launch to open the console"}
    end
    if feature.Id=="ff" then
        if not ffFolder or not ffFolder.Parent then return {Enabled=false,Status="Not loaded"} end
        return {Enabled=ffFolder:GetAttribute("Enabled")==true,Status=ffFolder:GetAttribute("Status") or "Loading engine",
            Hits=ffFolder:GetAttribute("Hits"),Ready=ffFolder:GetAttribute("Ready"),Error=ffFolder:GetAttribute("Error")}
    end
    local current=localController(feature.Id,feature.Key)
    if not current then return {Enabled=false,Status="Not loaded"} end
    if type(current.GetSnapshot)=="function" then
        local ok,value=pcall(current.GetSnapshot,current)
        if ok and type(value)=="table" then value.Status=value.Status or value.LastReason or (value.Enabled and "On" or "Off");value.Hits=value.Hits or value.Presses;return value end
        return {Enabled=current.Enabled==true,Status="Cannot read script state",
            SnapshotError=ok and "Script returned an invalid status" or tostring(value)}
    end
    return {Enabled=current.Enabled==true,Status=current.Enabled and "On" or "Off"}
end
local function change(feature)
    if hub.Destroyed or hub.Busy[feature.Id] then return end
    if feature.PCOnly and not UIS.KeyboardEnabled then note="This aimlock is PC only.";return end
    if feature.MobileUnsupported and UIS.TouchEnabled then note="This feature is disabled on mobile after crash reports.";return end
    if feature.Unavailable then note="This script has not been completed.";return end
    if feature.Game and feature.Game~=game.GameId then note="Open "..feature.Section.." to use this feature.";return end
    hub.Busy[feature.Id]=true
    hub.FeatureAttempts[feature.Id]=(hub.FeatureAttempts[feature.Id]or 0)+1
    hub.FeatureErrors[feature.Id]=nil
    local attempt=hub.FeatureAttempts[feature.Id]
    task.delay(20,function()
        if not hub.Destroyed and hub.Busy[feature.Id] and hub.FeatureAttempts[feature.Id]==attempt then
            hub:ReportFeatureError(feature,"ASH-START-003","Still starting after 20 seconds. The script may be waiting for the game or a download.")
        end
    end)
    task.spawn(function()
        local ok,err=pcall(function()
            if feature.Id=="forsakenconsole" then
                local url="https://raw.githubusercontent.com/Allen10111/allen-scripts/main/allens_forsaken.lua"
                local source=game:HttpGet(url.."?_="..tostring(os.time()).."-"..tostring(math.random(100000,999999)))
                if hub.Destroyed then return end
                assert(type(source)=="string" and source:find("%S"),"Forsaken download was empty")
                local beginning=source:sub(1,512):lower():gsub("^%s+","")
                assert(not beginning:match("^<!doctype%s+html") and not beginning:match("^<html[%s>]"),"Forsaken download returned an HTML page")
                assert(type(loadstring)=="function","This executor does not provide loadstring")
                local run,compileError=loadstring(source,"AllenScripts/Forsaken")
                assert(run,"Forsaken compilation failed: "..tostring(compileError))
                if hub.Destroyed then return end
                local ok,result=pcall(run)
                local app=env.AllensForsaken
                if not ok or hub.Destroyed then
                    if type(app)=="table" and type(app.Destroy)=="function" then pcall(app.Destroy,app) end
                    if not ok then error(result,0) end
                    return
                end
                assert(type(app)=="table" and app.Ready==true and not app.Destroyed,"Forsaken did not initialize")
                hub.ForsakenApp=app
                if app.Gui then
                    app.Gui.DisplayOrder=hub.Gui.DisplayOrder+10
                    app.Gui.Enabled=true
                    local childPanel=app.Gui:FindFirstChild("Panel")
                    if childPanel then childPanel.Visible=true end
                end
            elseif feature.Id=="hajimeconsole" then
                local url="https://raw.githubusercontent.com/Allen10111/allen-scripts/main/hajime_rising.lua"
                local source=game:HttpGet(url.."?_="..tostring(os.time()).."-"..tostring(math.random(100000,999999)))
                if hub.Destroyed then return end
                assert(type(source)=="string" and source:find("%S"),"Hajime Rising download was empty")
                local beginning=source:sub(1,512):lower():gsub("^%s+","")
                assert(not beginning:match("^<!doctype%s+html") and not beginning:match("^<html[%s>]"),"Hajime Rising download returned an HTML page")
                assert(type(loadstring)=="function","This executor does not provide loadstring")
                local run,compileError=loadstring(source,"AllenScripts/HajimeRising")
                assert(run,"Hajime Rising compilation failed: "..tostring(compileError))
                if hub.Destroyed then return end
                local app=run()
                if hub.Destroyed then
                    if type(app)=="table" and type(app.Unload)=="function" then pcall(app.Unload) end
                    return
                end
                assert(type(app)=="table" and app.Alive==true and type(app.Set)=="function","Hajime Rising did not initialize")
                hub.HajimeApp=app
                app.Set("Visible",true)
                app.Set("Minimized",false)
                if app.Gui and hub.Gui then app.Gui.DisplayOrder=hub.Gui.DisplayOrder+10 end
            elseif feature.Id=="ff" then
                prepareFF()
                local deadline=os.clock()+12
                while not hub.Destroyed and ffFolder.Parent and not ffFolder:GetAttribute("Ready") and not ffFolder:GetAttribute("Error") and os.clock()<deadline do task.wait(.1) end
                if hub.Destroyed then return end
                assert(ffFolder:GetAttribute("Ready"),ffFolder:GetAttribute("Error") or "Autoplay engine did not initialize")
                ffFolder:SetAttribute("DesiredEnabled",not ffFolder:GetAttribute("DesiredEnabled"))
            else
                local current=localController(feature.Id,feature.Key)
                if not current then
                    local loaded=execute(feature.Source,feature.Mode)
                    if type(loaded)=="table" and type(loaded.SetEnabled)=="function" and loaded.HubOnly then
                        hub.Controllers[feature.Id]=loaded
                    end
                    current=localController(feature.Id,feature.Key)
                end
                assert(current,"Feature did not initialize")
                if hub.Destroyed then current:Destroy();return end
                if current.Gui then current.Gui.Enabled=false end
                local wanted=not snapshot(feature).Enabled
                current:SetEnabled(wanted)
                local result=snapshot(feature)
                assert(not result.SnapshotError and (result.Enabled==true)==wanted,
                    current.LastError or result.SnapshotError or result.Status or "Script did not reach the requested state")
            end
            note=feature.Name.." updated."
        end)
        if not ok then note=tostring(err):sub(1,140);hub:ReportFeatureError(feature,"ASH-START-001",err) end
        hub.Busy[feature.Id]=nil
    end)
end
-- Black tabbed library, inspired by the visible Ringta window layout.
local C={BG=Color3.fromRGB(7,7,8),Panel=Color3.fromRGB(13,13,15),Card=Color3.fromRGB(23,23,26),
    Selected=Color3.fromRGB(31,31,35),Line=Color3.fromRGB(39,39,43),Text=Color3.fromRGB(242,242,245),
    Muted=Color3.fromRGB(145,145,155),Accent=Color3.fromRGB(230,230,235)}
local function create(class,props,parent)
    local o=Instance.new(class);for k,v in pairs(props)do o[k]=v end;o.Parent=parent;return o
end
local function rounded(o,r)create("UICorner",{CornerRadius=UDim.new(0,r)},o);return o end
local function label(parent,value,size)
    return create("TextLabel",{Text=value,Font=Enum.Font.Gotham,TextSize=size or 13,TextColor3=C.Text,
        TextXAlignment=Enum.TextXAlignment.Left,BackgroundTransparency=1,BorderSizePixel=0},parent)
end
local function button(parent,value)
    return rounded(create("TextButton",{Text=value,Font=Enum.Font.Gotham,TextSize=14,TextColor3=C.Text,
        BackgroundColor3=C.Card,AutoButtonColor=false,BorderSizePixel=0},parent),8)
end
local function place(o,x,y,w,h)o.Position=UDim2.fromOffset(x,y);o.Size=UDim2.fromOffset(w,h)end
local function connect(signal,fn)local c=signal:Connect(fn);hub.Connections[#hub.Connections+1]=c;return c end
local gui=create("ScreenGui",{Name="AllenScriptsGeneralHub",ResetOnSpawn=false,IgnoreGuiInset=false,DisplayOrder=1000010},nil)
pcall(function()gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets end)
local mounted=false
if game.GameId==HAJIME then
    -- CoreGui protection can persist after reparenting on this executor.
    gui.Parent=LP:WaitForChild("PlayerGui");mounted=true
elseif type(gethui)=="function" then mounted=pcall(function()gui.Parent=gethui();assert(gui.Parent)end)end
if not mounted then gui.Parent=LP:WaitForChild("PlayerGui")end
hub.Gui=gui
local root=create("Frame",{Name="SafeArea",BackgroundTransparency=1,Size=UDim2.fromScale(1,1)},gui)
local window=rounded(create("Frame",{Name="Window",BackgroundColor3=C.BG,BorderSizePixel=0,Size=UDim2.fromOffset(720,520)},root),16)
create("UIStroke",{Color=C.Line,Thickness=1},window)
local header=create("Frame",{Name="DragHandle",BackgroundTransparency=1,Active=true},window)
local logo=label(window,"◇",30)
local title=label(window,"ALLEN SCRIPTS HUB",15);title.Font=Enum.Font.GothamBold
local subtitle=label(window,"SCRIPT LIBRARY · BUILD R56",10);subtitle.TextColor3=C.Muted
local minimize=button(window,"—");minimize.Name="Minimize"
local maximize=button(window,"□");maximize.Name="Maximize"
local close=button(window,"×");close.Name="Close"
for _,b in ipairs({minimize,maximize,close})do b.BackgroundTransparency=1;b.TextSize=19 end
local launcher=button(root,"AS");launcher.Name="OpenHub";launcher.Font=Enum.Font.GothamBold
place(launcher,18,220,46,46)
create("UIStroke",{Color=C.Line,Thickness=1},launcher)
local gameSelect=button(window,gameName.."  v");gameSelect.Name="ChooseGame";gameSelect.TextSize=12
launcher.Visible=false
connect(window:GetPropertyChangedSignal("Visible"),function()launcher.Visible=not window.Visible end)
local tabsButton=button(window,"Tabs");tabsButton.Name="OpenTabs"
local sidebar=create("ScrollingFrame",{Name="Tabs",BackgroundTransparency=1,BorderSizePixel=0,
    ScrollBarThickness=3,ScrollBarImageColor3=C.Muted,Active=true,ScrollingEnabled=true,
    ScrollingDirection=Enum.ScrollingDirection.Y,CanvasSize=UDim2.new()},window)
local navCaption=label(sidebar,"FEATURES",10);navCaption.TextColor3=C.Muted
local panel=rounded(create("Frame",{Name="ContentPanel",BackgroundColor3=C.Panel,BorderSizePixel=0},window),12)
local pageIcon=label(panel,"◇",19)
local pageTitle=label(panel,"Home",15);pageTitle.Font=Enum.Font.GothamMedium
local pageLine=create("Frame",{BackgroundColor3=C.Line,BorderSizePixel=0},panel)
local search=rounded(create("TextBox",{Name="Search",Text="",PlaceholderText="Search games or scripts…",ClearTextOnFocus=false,
    BackgroundColor3=C.BG,BorderSizePixel=0,TextColor3=C.Text,PlaceholderColor3=C.Muted,TextSize=12,
    TextXAlignment=Enum.TextXAlignment.Left,Font=Enum.Font.Gotham},panel),8)
create("UIPadding",{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,36)},search)
local clearSearch=button(panel,"×");clearSearch.BackgroundTransparency=1
local results=label(panel,"Main Features",12);results.TextColor3=C.Muted
local scroll=create("ScrollingFrame",{Name="Features",BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=4,
    ScrollBarImageColor3=C.Muted,Active=true,ScrollingEnabled=true,ScrollingDirection=Enum.ScrollingDirection.Y,
    AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new()},panel)
create("UIListLayout",{Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder},scroll)
create("UIPadding",{PaddingBottom=UDim.new(0,10)},scroll)
local empty=label(panel,"No matching scripts",13);empty.TextColor3=C.Muted;empty.TextXAlignment=Enum.TextXAlignment.Center
local footer=label(window,"All features start OFF",10);footer.TextColor3=C.Muted;footer.TextTruncate=Enum.TextTruncate.AtEnd
local dismiss=create("TextButton",{Name="DismissMenu",Text="",BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=.25,
    Size=UDim2.fromScale(1,1),Visible=false,BorderSizePixel=0,ZIndex=20},window)
local gameMenu=rounded(create("ScrollingFrame",{Name="Games",BackgroundColor3=C.Panel,BorderSizePixel=0,
    ScrollBarThickness=4,Active=true,ScrollingEnabled=true,ScrollingDirection=Enum.ScrollingDirection.Y,
    Visible=false,ZIndex=30,CanvasSize=UDim2.fromOffset(0,#gameCategories*44+12)},window),10)
create("UIStroke",{Color=C.Line,Thickness=1},gameMenu)
local categoryButtons,sectionButtons,navButtons={},{},{}
local selectedGame=knownCategories[gameName] and gameName or "All"
local selectedTab="Home"
local compact,drawerOpen,gamesOpen,expanded=false,false,false,false
local panelWidth,panelHeight=720,520
local panelPosition,availableSize,previewSize,previewTouch
local render,layout,buildNavigation
local function matches(feature,query,onlyCurrent,universe)
    if onlyCurrent and feature.Game and feature.Game~=universe then return false end
    local hay=(feature.Section.." "..feature.Name.." "..feature.Subtitle.." "..feature.Category):lower():gsub("[^%w]","")
    for term in query:lower():gmatch("%w+")do if not hay:find(term,1,true)then return false end end
    return true
end
local function inTab(f)
    if selectedTab=="Home" then return true end
    if selectedTab=="Red Light" then return f.Id=="inkrlgl" or f.Id=="inkinjuries" end
    if selectedTab=="Dalgona" then return f.Id:sub(1,7)=="dalgona" end
    if selectedTab=="Glass Bridge" then return f.Id:sub(1,5)=="glass" end
    if selectedTab=="Hide & Seek" then return f.Id=="hns_dodge" or f.Id=="hns_players" end
    if selectedTab=="Tug of War" then return f.Id=="inktug" end
    if selectedTab=="Auto QTE" then return f.Id=="inkqte" end
    return f.Category==selectedTab
end
local function chooseGame(name)
    if name~="All" and not knownCategories[name] then return end
    selectedGame=name;selectedTab="Home";gamesOpen=false;drawerOpen=false
    search.Text="";scroll.CanvasPosition=Vector2.zero
    buildNavigation();layout();render()
end
for index,name in ipairs(gameCategories)do
    local b=button(gameMenu,name=="All" and "All games" or name)
    place(b,6,6+(index-1)*44,218,40);b.ZIndex=31;b.TextXAlignment=Enum.TextXAlignment.Left
    create("UIPadding",{PaddingLeft=UDim.new(0,12)},b)
    categoryButtons[name]=b
    connect(b.Activated,function()chooseGame(name)end)
end
local sectionLabels={Alerts="ESP",Aim="Aim Assist",Rhythm="Music Games",Utility="Tools",Features="Scripts",Minigames="Game Modes",["Auto QTE"]="Quick-Time Events",["Red Light"]="Red Light, Green Light"}
buildNavigation=function()
    for _,b in ipairs(navButtons)do b:Destroy()end
    table.clear(navButtons);table.clear(sectionButtons)
    local tabs={{"Home","◇"}}
    if selectedGame=="Forsaken" then
        tabs[#tabs+1]={"Forsaken","◇"}
    elseif selectedGame=="Hajime Rising" then
        tabs[#tabs+1]={"Hajime Rising","◇"}
    elseif selectedGame=="Ink Game" then
        tabs[#tabs+1]={"Red Light","◉"};tabs[#tabs+1]={"Dalgona","◇"};tabs[#tabs+1]={"Glass Bridge","◇"};tabs[#tabs+1]={"Hide & Seek","◇"};tabs[#tabs+1]={"Tug of War","◇"};tabs[#tabs+1]={"Combat","◇"};tabs[#tabs+1]={"Movement","↗"}
    else
        for _,name in ipairs({"Aim","Movement","Rhythm","Alerts","Combat","Minigames","Utility","Hajime Rising","Forsaken"})do
            local found=false
            for _,f in ipairs(features)do if f.Category==name and (selectedGame=="All" or f.Section==selectedGame)then found=true;break end end
            if found then tabs[#tabs+1]={name,"◇"} end
        end
    end
    for index,item in ipairs(tabs)do
        local name=item[1]
        local b=button(sidebar,item[2].."   "..(sectionLabels[name] or name))
        b.TextXAlignment=Enum.TextXAlignment.Left;b.BackgroundTransparency=1
        create("UIPadding",{PaddingLeft=UDim.new(0,12)},b)
        b.Name="Tab_"..name;navButtons[#navButtons+1]=b;sectionButtons[name]=b
        connect(b.Activated,function()
            selectedTab=name;drawerOpen=false;search.Text="";scroll.CanvasPosition=Vector2.zero;render()
        end)
    end
    sidebar.CanvasSize=UDim2.fromOffset(0,36+#navButtons*44)
end
for index,feature in ipairs(features)do
    local card=rounded(create("Frame",{Name=feature.Id,BackgroundColor3=C.Card,BorderSizePixel=0,
        LayoutOrder=index,Size=UDim2.new(1,-6,0,96)},scroll),10)
    local name=label(card,feature.Name,14);name.Font=Enum.Font.GothamMedium;name.TextWrapped=true
    local desc=label(card,feature.Subtitle,11);desc.TextColor3=C.Muted;desc.TextWrapped=true
    local state=label(card,"Off",11);state.TextColor3=C.Muted;state.TextTruncate=Enum.TextTruncate.AtEnd
    local toggle=rounded(create("TextButton",{Name="Switch",Text="",AutoButtonColor=false,BackgroundColor3=C.Line,BorderSizePixel=0},card),16)
    local knob=rounded(create("Frame",{Name="Thumb",BackgroundColor3=C.Text,BorderSizePixel=0},toggle),12)
    toggle:FindFirstChildOfClass("UICorner").CornerRadius=UDim.new(1,0)
    knob:FindFirstChildOfClass("UICorner").CornerRadius=UDim.new(1,0)
    local caption=label(card,"OFF",9);caption.TextXAlignment=Enum.TextXAlignment.Center;caption.TextColor3=C.Muted
    if feature.Action then
        toggle.Name="Launch";toggle.Text="Launch";toggle.Font=Enum.Font.GothamMedium;toggle.TextSize=12
        toggle:FindFirstChildOfClass("UICorner").CornerRadius=UDim.new(0,8)
        knob.Visible=false;caption.Visible=false
    end
    hub.Rows[#hub.Rows+1]={Feature=feature,Card=card,Title=name,Description=desc,State=state,Toggle=toggle,Knob=knob,Label=caption}
    if feature.Id=="silentaim" and game.GameId==feature.Game then
        local row=hub.Rows[#hub.Rows]
        row.FovLess=button(card,"−")
        row.FovMore=button(card,"+")
        row.FovValue=label(card,"",11)
        local function adjust(amount)
            env.__ALLEN_SILENT_AIM_RADIUS=math.clamp((env.__ALLEN_SILENT_AIM_RADIUS or 150)+amount,50,350)
            render()
        end
        connect(row.FovLess.Activated,function()adjust(-25)end)
        connect(row.FovMore.Activated,function()adjust(25)end)
    end
    connect(toggle.Activated,function()change(feature);render()end)
end
render=function()
    gameSelect.Text=(selectedGame=="All" and "All games" or selectedGame).."  v"
    local query=search.Text
    pageTitle.Text=query~="" and "Search results" or selectedTab=="Home" and (selectedGame=="All" and "Home" or selectedGame) or selectedTab
    local n=0
    for _,row in ipairs(hub.Rows)do
        local f=row.Feature
        row.Card.Visible=matches(f,query,false,game.GameId) and (query~="" or ((selectedGame=="All" or f.Section==selectedGame) and inTab(f)))
        if row.Card.Visible then n+=1 end
        local q=snapshot(f);local busy=hub.Busy[f.Id]
        local unavailable=f.Unavailable or f.MobileUnsupported and UIS.TouchEnabled or f.PCOnly and not UIS.KeyboardEnabled or f.Game and f.Game~=game.GameId
        if f.Action then
            row.Toggle.Text=busy and "Loading…" or unavailable and "Unavailable" or q.Enabled and "Re-execute" or "Launch"
            row.Toggle.BackgroundColor3=unavailable and C.Line or C.Accent
            row.Toggle.TextColor3=unavailable and C.Muted or C.BG
            row.Toggle.AutoButtonColor=not unavailable and not busy
        else
            row.Toggle.BackgroundColor3=q.Enabled and C.Accent or C.Line
            row.Knob.BackgroundColor3=q.Enabled and C.BG or unavailable and C.Muted or C.Text
            row.Knob.Position=UDim2.fromOffset(q.Enabled and row.OnX or 4,4)
            row.Label.Text=busy and "…" or unavailable and "N/A" or q.Enabled and "ON" or "OFF"
        end
        row.Toggle.Active=not unavailable and not busy
        if row.FovValue then row.FovValue.Text="FOV  "..tostring(env.__ALLEN_SILENT_AIM_RADIUS or 150).." px" end
        row.State.Text=busy and "Loading…" or (q.Status or "Off")..(q.Hits and " · "..q.Hits.." hits" or "")
    end
    for name,b in pairs(sectionButtons)do
        b.BackgroundTransparency=selectedTab==name and 0 or 1
        b.BackgroundColor3=C.Selected;b.TextColor3=selectedTab==name and C.Text or C.Muted
    end
    for name,b in pairs(categoryButtons)do b.BackgroundColor3=selectedGame==name and C.Selected or C.Panel end
    results.Text=(query=="" and "Main Features" or "Search Results").."  ·  "..n
    empty.Visible=n==0;clearSearch.Visible=query~=""
    gameMenu.Visible=gamesOpen
    sidebar.Visible=not compact or drawerOpen
    sidebar.BackgroundColor3=compact and C.Panel or C.BG
    sidebar.BackgroundTransparency=compact and 0 or 1
    sidebar.ZIndex=compact and 30 or 1
    for _,o in ipairs(sidebar:GetDescendants())do if o:IsA("GuiObject")then o.ZIndex=compact and 31 or 2 end end
    dismiss.Visible=gamesOpen or compact and drawerOpen
    footer.Text=note
end
local function positionPanel(position)
    local size=availableSize or root.AbsoluteSize
    panelPosition=Vector2.new(math.clamp(position.X,8,math.max(8,size.X-panelWidth-8)),math.clamp(position.Y,8,math.max(8,size.Y-panelHeight-8)))
    window.Position=UDim2.fromOffset(panelPosition.X,panelPosition.Y)
end
layout=function()
    local size=previewSize or root.AbsoluteSize
    if size.X<200 or size.Y<200 then return end
    if not previewSize and UIS.OnScreenKeyboardVisible and UIS.OnScreenKeyboardPosition.Y>root.AbsolutePosition.Y+200 then
        size=Vector2.new(size.X,math.min(size.Y,UIS.OnScreenKeyboardPosition.Y-root.AbsolutePosition.Y))
    end
    availableSize=size
    compact=previewSize and previewTouch or UIS.TouchEnabled or size.X<760 or size.Y<600
    local w,h
    if compact then w=math.min(430,size.X-20);h=math.min(430,size.Y-28,math.floor(size.Y*.9))
    else w=expanded and math.min(940,size.X-32) or 720;h=expanded and math.min(700,size.Y-32) or 520 end
    panelWidth,panelHeight=w,h;window.Size=UDim2.fromOffset(w,h)
    place(header,0,0,w-142,58);place(logo,18,14,30,32)
    place(title,55,14,w-205,20);place(subtitle,55,34,w-205,16)
    local control=compact and 38 or 32
    place(minimize,w-control*3-12,12,control,control);place(maximize,w-control*2-8,12,control,control);place(close,w-control-4,12,control,control)
    tabsButton.Visible=compact
    local px,py,pw,ph
    if compact then
        place(gameSelect,12,64,w-116,38);place(tabsButton,w-96,64,84,38)
        place(sidebar,12,112,190,h-150);place(navCaption,12,8,160,20)
        px,py,pw,ph=10,112,w-20,h-126
        place(gameMenu,12,106,230,math.min(300,h-122))
    else
        place(gameSelect,14,76,186,36);place(sidebar,10,126,194,h-164);place(navCaption,12,4,165,20)
        px,py,pw,ph=214,70,w-228,h-106
        place(gameMenu,14,116,230,math.min(330,h-132))
    end
    for index,b in ipairs(navButtons)do place(b,4,32+(index-1)*44,compact and 180 or 186,38)end
    place(panel,px,py,pw,ph)
    place(pageIcon,16,11,22,26);place(pageTitle,44,11,pw-60,26);place(pageLine,0,47,pw,1)
    place(search,14,60,pw-28,36);place(clearSearch,pw-46,62,30,32)
    place(results,16,105,pw-32,20)
    place(scroll,14,135,pw-24,math.max(12,ph-145));place(empty,20,135,pw-40,50)
    place(footer,16,h-28,w-32,18)
    results.Visible=not compact
    if compact then
        place(pageIcon,12,7,22,24);place(pageTitle,38,7,pw-50,24);place(pageLine,0,37,pw,1)
        place(search,12,46,pw-24,32);place(clearSearch,pw-44,46,30,32)
        place(scroll,12,90,pw-22,math.max(12,ph-98));place(empty,18,90,pw-36,40)
        place(footer,16,h-13,w-32,12);footer.TextSize=9
    else footer.TextSize=10 end
    local cw=pw-30
    for _,row in ipairs(hub.Rows)do
        local rh=(compact and 110 or 104)+(row.FovValue and 38 or 0)
        row.Card.Size=UDim2.new(1,-6,0,rh)
        local controlSpace=row.Feature.Action and 142 or 90
        place(row.Title,14,9,cw-controlSpace,compact and 34 or 34);row.Title.TextSize=compact and 14 or 16
        place(row.Description,14,compact and 45 or 44,cw-controlSpace,compact and 30 or 30);row.Description.TextSize=compact and 11 or 12
        place(row.State,14,rh-23,cw-28,16)
        if row.FovValue then
            place(row.FovLess,14,rh-61,32,28)
            place(row.FovValue,54,rh-61,85,28)
            place(row.FovMore,142,rh-61,32,28)
        end
        local sw,sh=compact and 56 or 48,compact and 44 or 28
        if row.Feature.Action then sw,sh=110,compact and 44 or 34 end
        place(row.Toggle,cw-sw-12,compact and 43 or 40,sw,sh);place(row.Label,cw-sw-12,17,sw,15)
        row.Knob.Size=UDim2.fromOffset(sh-8,sh-8);row.OnX=sw-sh+4
    end
    positionPanel(panelPosition or Vector2.new((size.X-w)/2,(size.Y-h)/2))
    render()
end
connect(search:GetPropertyChangedSignal("Text"),function()scroll.CanvasPosition=Vector2.zero;render()end)
connect(clearSearch.Activated,function()search.Text="";search:ReleaseFocus()end)
connect(gameSelect.Activated,function()gamesOpen=not gamesOpen;drawerOpen=false;render()end)
connect(tabsButton.Activated,function()drawerOpen=not drawerOpen;gamesOpen=false;render()end)
connect(dismiss.Activated,function()drawerOpen=false;gamesOpen=false;render()end)
connect(minimize.Activated,function()window.Visible=false end)
connect(maximize.Activated,function()expanded=not expanded;panelPosition=nil;layout()end)
connect(close.Activated,function()hub:Destroy()end)
connect(launcher.Activated,function()window.Visible=not window.Visible end)
local drag
connect(header.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
        drag={Input=input,Start=input.Position,Position=panelPosition or Vector2.zero}
    end
end)
connect(UIS.InputChanged,function(input)
    if drag and (input==drag.Input or drag.Input.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseMovement)then
        local d=input.Position-drag.Start;positionPanel(drag.Position+Vector2.new(d.X,d.Y))
    end
end)
connect(UIS.InputEnded,function(input)
    if drag and (input==drag.Input or input.UserInputType==Enum.UserInputType.MouseButton1 and drag.Input.UserInputType==Enum.UserInputType.MouseButton1)then drag=nil end
end)
connect(UIS.WindowFocusReleased,function()drag=nil end)
connect(UIS.InputBegan,function(input,processed)
    if processed or UIS:GetFocusedTextBox()then return end
    local forsaken=hub.ForsakenApp
    if forsaken and not forsaken.Destroyed and forsaken.State and input.KeyCode==forsaken.State.Hotkey then return end
    local child=hub.HajimeApp
    if child and child.Alive then
        local config=child.State and child.State.Config
        if child.CapturingKey or child.KeyCapturedAt and os.clock()-child.KeyCapturedAt<0.2
            or config and config.ToggleKey==input.KeyCode.Name then return end
    end
    if input.KeyCode==Enum.KeyCode.RightShift then window.Visible=not window.Visible
    end
end)
function hub:Destroy()
    if self.Destroyed then return end
    self.Destroyed=true
    local forsaken=self.ForsakenApp
    self.ForsakenApp=nil
    if type(forsaken)=="table" and type(forsaken.Destroy)=="function" then pcall(forsaken.Destroy,forsaken) end
    local child=self.HajimeApp
    self.HajimeApp=nil
    if type(child)=="table" and type(child.Unload)=="function" then pcall(child.Unload) end
    for _,c in ipairs(self.Connections)do c:Disconnect()end
    for _,c in pairs(self.Controllers)do if not c.Destroyed then pcall(c.Destroy,c)end end
    if ffFolder then ffFolder:Destroy();ffFolder=nil end
    gui:Destroy()
    if env.__ALLEN_GENERAL_HUB==self then env.__ALLEN_GENERAL_HUB=nil end
end
for _,f in ipairs(features)do
    local c=f.Key and env[f.Key]
    if c and type(c.Destroy)=="function" then pcall(c.Destroy,c)end
end
if game.GameId==FF and type(run_on_actor)=="function" then
    local actor=LP:WaitForChild("PlayerScripts"):FindFirstChild("ClientActor")
    if actor then run_on_actor(actor,[[local s=getgenv().__FF_AUTOPLAY;if s and not s.Destroyed then s:Destroy()end]])end
end
env.__ALLEN_GENERAL_HUB=hub
hub.Features=features;hub.Search=search;hub.Matches=matches;hub.CategoryButtons=categoryButtons;hub.SectionButtons=sectionButtons
hub.SelectGame=function(_,name)chooseGame(name)end
hub.SelectTab=function(_,name)if sectionButtons[name]then selectedTab=name;search.Text="";scroll.CanvasPosition=Vector2.zero;render()end end
hub.PreviewLayout=function(_,width,height)previewSize=Vector2.new(width,height);previewTouch=true;panelPosition=nil;layout()end
hub.RestoreLayout=function()previewSize=nil;previewTouch=nil;panelPosition=nil;layout()end
hub.GetFeatureSnapshot=function(_,id)for _,f in ipairs(features)do if f.Id==id then return snapshot(f)end end end
hub.LaunchHajime=function()for _,f in ipairs(features)do if f.Id=="hajimeconsole" then change(f);return end end end
hub.LaunchForsaken=function()for _,f in ipairs(features)do if f.Id=="forsakenconsole" then change(f);return end end end
buildNavigation();layout()
task.defer(layout)
task.spawn(function()
    local size,keyboard
    while not hub.Destroyed do
        if window.Visible then render()end
        if root.AbsoluteSize~=size or keyboard~=UIS.OnScreenKeyboardVisible then size=root.AbsoluteSize;keyboard=UIS.OnScreenKeyboardVisible;layout()end
        task.wait(.25)
    end
end)
print("[Allen Scripts Hub] Black tabbed hub loaded; features OFF.")



-- Allen Scripts Hub presentation adapter for MoroElite (GUI2222).
do
    -- Games with their own interface launch directly without a hub menu.
    local dedicated
    for _,feature in ipairs(features)do
        if feature.Action and feature.Game==game.GameId then dedicated=feature;break end
    end
    if dedicated then
        gui.Enabled=false;window.Visible=false
        change(dedicated)
        hub.AutoDetectedGame=dedicated.Section
        task.spawn(function()
            while not hub.Destroyed and hub.Busy[dedicated.Id]do task.wait(.1)end
            if not hub.Destroyed and not snapshot(dedicated).Enabled then
                warn("[Allen Scripts Hub] "..tostring(note))
            end
        end)
        return hub
    end
    local libraryFactory, libraryError=loadstring(SOURCES.AllenInterface,"AllenScripts/MoroElite")
    assert(libraryFactory,libraryError)
    local library=libraryFactory()
    library.Folder="AllenScriptsUI"
    if hub.Destroyed then library:Unload();return end
    local ui=library:CreateWindow({
        Title="Allen Scripts Hub",Subtitle="Allen10111 · "..gameName,
        Logo=false,Art=false,MenuArt=false,OpenControl="Button",
        ToggleKey=Enum.KeyCode.RightShift,TopButtons={"bell","settings"},
        LoaderSound=false,NotifySound=false,Blur=false,
        TeleportUrl="https://raw.githubusercontent.com/Allen10111/allen-scripts/main/allen_scripts_hub.lua",
        ExecuteOnTeleport=false,
    })
    hub.Interface=ui;hub.InterfaceLibrary=library
    hub.ErrorNotifications=assert(loadstring(SOURCES.ErrorNotifications,"AllenScripts/ErrorNotifications"))()(hub,ui)
    ui.Gui.Name="AllenScriptsHub"
    ui.Gui.DisplayOrder=gui.DisplayOrder
    hub.Gui=ui.Gui
    gui.Enabled=false
    window.Visible=false
    local originalDestroy=hub.Destroy
    function hub:Destroy()
        if self.Destroyed then return end
        originalDestroy(self)
        if not self.UnloadingInterface then
            self.UnloadingInterface=true
            library:Unload()
        end
    end
    library:OnUnload(function()
        hub.UnloadingInterface=true
        if not hub.Destroyed then originalDestroy(hub) end
    end)
    local sections,tabs,controls={},{},{}
    local names,seen={},{}
    local function addName(name)
        if name and not seen[name] then seen[name]=true;names[#names+1]=name end
    end
    addName(gameName~="Other experience" and gameName or nil)
    addName("Universal")
    for _,feature in ipairs(features)do addName(feature.Section)end
    local sectionLabels={Alerts="ESP",Aim="Aim Assist",Rhythm="Music Games",Utility="Tools",Features="Scripts",Minigames="Game Modes",["Auto QTE"]="Quick-Time Events",["Red Light"]="Red Light, Green Light"}
    local icons={Movement="footprints",Combat="swords",Alerts="eye",Minigames="gamepad-2",
        Utility="wrench",Rhythm="music",Aim="crosshair",Forsaken="library",
        ["Hajime Rising"]="flame"}
    local function group(feature)
        if feature.Id:find("^hns_")then return "Hide & Seek" end
        if feature.Id=="inktug"then return "Tug of War" end
        if feature.Id=="inkqte"then return "Combat" end
        if feature.Id=="inkrlgl" or feature.Id=="inkinjuries" then return "Red Light" end
        if feature.Id:find("^dalgona")then return "Dalgona" end
        if feature.Id:find("^glass")then return "Glass Bridge" end
        return feature.Category or "Features"
    end
    local function unavailable(feature)
        return feature.Unavailable or feature.Game and feature.Game~=game.GameId
            or feature.PCOnly and not UIS.KeyboardEnabled
            or feature.MobileUnsupported and UIS.TouchEnabled
    end
    local function activate(feature)
        if hub.Destroyed then return end
        if unavailable(feature) then
            ui:Notify({Title=feature.Name,Text=snapshot(feature).Status or "Unavailable in this experience",Type="warning",Sound=false})
            return
        end
        change(feature)
    end
    local function activateDalgona(feature)
        if hub.Destroyed then return end
        local function notify(text,kind)
            if not hub.Destroyed then
                ui:Notify({Title=feature.Name,Text=text,Type=kind,Sound=false})
            end
        end
        if unavailable(feature) then notify("Unavailable in this experience","warning");return end
        if hub.Busy[feature.Id] then notify("Starting, please wait…","info");return end
        local q=snapshot(feature)
        if q.Enabled then notify("Already working · "..tostring(q.Status or "Enabled"),"success");return end
        change(feature)
        notify("Starting…","info")
        task.spawn(function()
            local deadline=os.clock()+20
            while not hub.Destroyed and hub.Busy[feature.Id] and os.clock()<deadline do task.wait(.05) end
            if hub.Destroyed then return end
            if hub.Busy[feature.Id] then notify("Still loading; try again shortly","warning");return end
            local result=snapshot(feature)
            if result.Enabled then
                notify("Working · "..tostring(result.Status or "Enabled"),"success")
            else
                hub:ReportFeatureError(feature,"ASH-START-001",result.Status or note or "Could not start")
            end
        end)
    end
    local supported=false
    for _,feature in ipairs(features)do
        if feature.Section==gameName and not feature.Action then supported=true;break end
    end
    hub.AutoDetectedGame=supported and gameName or nil
    if supported then
        local groups={}
        for _,feature in ipairs(features)do if feature.Section==gameName or feature.Section=="Universal" then
            local key=feature.Section=="Universal" and "Utility" or group(feature)
            if not groups[key] then
                local page=ui:CreateTab({Name=sectionLabels[key] or key,Icon=icons[key] or "layout-grid"})
                tabs[key]=page
                page.RightCol.Frame.Visible=false
                page.LeftCol.Frame.Size=UDim2.new(1,0,0,0)
                groups[key]=page:Column("left"):CreateSection({Name=sectionLabels[key] or key,Icon=icons[key] or "sliders-horizontal"})
            end
            local section=groups[key]
            if key=="Dalgona" then
                section:AddButton({Name=feature.Name,Description=feature.Subtitle,
                    Tooltip="Start "..feature.Name,NoConfig=true,
                    Callback=function()activateDalgona(feature)end})
            elseif feature.Action then
                section:AddButton({Name=feature.Name,Description=feature.Subtitle,
                    Tooltip="Launch or re-execute "..feature.Name,NoConfig=true,
                    Callback=function()activate(feature)end})
            else
                local control=section:AddToggle({Name=feature.Name,Description=feature.Subtitle,
                    Tooltip=feature.Section.." · "..(feature.Subtitle or ""),Default=false,Flag="Allen.Feature."..feature.Id,NoFastMenu=true,
                    Callback=function(value) task.spawn(function() while hub.Busy[feature.Id] and not hub.Destroyed do task.wait(.05) end; if not hub.Destroyed and snapshot(feature).Enabled~=(value==true) then activate(feature) end end) end})
                controls[#controls+1]={Feature=feature,Control=control}
            end
            if feature.Id=="silentaim" then
                section:AddSlider({Name="Silent Aim FOV",Min=50,Max=350,Default=150,Suffix=" px",Flag="Allen.SilentAim.FOV",
                    Callback=function(v)env.__ALLEN_SILENT_AIM_RADIUS=v end})
            end
            if feature.Id=="bfnf" then
                local attach=assert(loadstring(SOURCES.BFNFControls,"AllenScripts/BFNFControls"))()
                hub.BFNFControls=attach(section,env,library)
            end
            if feature.Id=="match_dodgeitem" then
                local attach=assert(loadstring(SOURCES.SkyDodgeControls,"AllenScripts/SkyDodgeControls"))()
                hub.SkyDodgeControls=attach(section,env)
            end
            if feature.Id=="sky_aura" then
                local attach=assert(loadstring(SOURCES.SkyCombatControls,"AllenScripts/SkyCombatControls"))()
                hub.SkyCombatControls=hub.SkyCombatControls or {}
                hub.SkyCombatControls[feature.Mode]=attach(section,env,feature.Mode)
            end
        end end

        sections[gameName]=groups
        ui:AddSettingsTab()
    else
        local tab=ui:CreateTab({Name="Unsupported Game",Icon="info"})
        tabs.Unsupported=tab
        tab.RightCol.Frame.Visible=false;tab.LeftCol.Frame.Size=UDim2.new(1,0,0,0)
        local message=tab:Column("left"):CreateSection({Name="Allen Scripts Hub"})
        message:AddLabel("This game is not supported yet.")
    end

    ui:AddSettingsTab()
    -- Universal controls stay available even when the experience has no game-specific page.
    do
        local ok,result=pcall(function()
            local code=game:HttpGet("https://raw.githubusercontent.com/Allen10111/allen-scripts/main/ui/universal_tab.lua?t="..tostring(os.time()))
            if hub.Destroyed then return end
            return assert(loadstring(code,"AllenScripts/Universal"))()(ui,library)
        end)
        if ok and result then hub.Universal=result;tabs.Universal=result.Tab
        elseif not ok and not hub.Destroyed then
            ui:Notify({Title="Universal",Text="Could not load the Universal tab. Re-execute to retry.",Type="warning",Sound=false})
            warn("[Allen Scripts Hub Universal] "..tostring(result))
        end
    end
    -- Shared opt-in Script Users tab; loaded for every supported game UI.
    do
        local closed=false
        library:OnUnload(function()closed=true end)
        task.spawn(function()
            local ok,err=pcall(function()
                local code=game:HttpGet("https://raw.githubusercontent.com/Allen10111/allen-scripts/main/ui/script_users.lua?t="..tostring(os.time()))
                if closed then return end
                local attach=assert(loadstring(code,"AllenScripts/ScriptUsers"))()
                attach(ui,library)
            end)
            if not ok and not closed then
                ui:Notify({Title="Script Users",Text="Could not load the online panel. Re-execute to retry.",Type="warning",Sound=false})
                warn("[Allen Scripts Hub presence] "..tostring(err))
            end
        end)
    end
    local profile=ui:GetProfileTab():Column("right"):CreateSection({Name="Allen Scripts Hub",Icon="sparkles"})
    profile:AddLabel("Allen Scripts Hub · Allen10111")
    profile:AddLabel("github.com/Allen10111/allen-scripts")
    profile:AddLabel("Interface: MoroElite by Morozhka144 / GUI2222")
    profile:AddStat({Name="Hub status",Get=function()return note~="" and note or "Ready"end})
    profile:AddButton({Name="Unload Allen Scripts Hub",NoConfig=true,Callback=function()hub:Destroy()end})
    library.Folder="AllenScriptsUI"
    ui.Watermark.Visible=true
    hub.InterfaceControls=controls
    hub.GameTabs=tabs
    hub.SelectGame=function()return false end
    hub.SelectTab=function(_,name)if tabs[name]then ui:SelectTab(tabs[name])end end
    local first=tabs.Combat or tabs.Movement or tabs["Red Light"] or tabs.Universal
    if not first then for _,tab in pairs(tabs)do first=tab;break end end
    if first then ui:SelectTab(first)end
    task.spawn(function()
        while not hub.Destroyed do
            for _,entry in ipairs(controls)do
                if not hub.Busy[entry.Feature.Id] then
                    local q=snapshot(entry.Feature)
                    entry.Control:Set(q.Enabled==true,true)
                end
            end
            for _,feature in ipairs(features)do
                if (feature.Section==gameName or feature.Section=="Universal")and not hub.Busy[feature.Id]then
                    local ok,q=pcall(snapshot,feature)
                    if not ok or type(q)~="table"then q={Enabled=false,SnapshotError=tostring(q)}end
                    hub.ErrorNotifications:Observe(feature,q,localController(feature.Id,feature.Key))
                end
            end
            task.wait(.35)
        end
    end)
end
return hub
