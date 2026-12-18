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
