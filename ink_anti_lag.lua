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
