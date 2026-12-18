-- Ink Game reversible visual optimization. No instance deletion or physics changes.
assert(game.GameId==7008097940,"Open Ink Game")
local E=getgenv()local key="__ALLEN_INK_ANTI_LAG"
if E[key]then E[key]:Destroy()end
local Run=game:GetService("RunService")
local Lighting=game:GetService("Lighting")
local S={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Count=0}
local leases=setmetatable({},{__mode="k"})
local connections={}local queue={}local cursor=1 local generation=0
local function set(obj,property,value)
 local ok,before=pcall(function()return obj[property]end)
 if not ok or before==value then return end
 local record=leases[obj]
 if not record then record={}leases[obj]=record end
 if record[property]then return end
 local changed=pcall(function()obj[property]=value end)
 if changed then record[property]={Before=before,Applied=value};S.Count+=1 end
end
local function apply(obj)
 if obj:IsA("BasePart")then set(obj,"CastShadow",false)
 elseif obj:IsA("ParticleEmitter")or obj:IsA("Trail")or obj:IsA("Beam")or obj:IsA("Light")or obj:IsA("PostEffect")then
  set(obj,"Enabled",false)
 end
end
local function restore()
 for _,c in ipairs(connections)do c:Disconnect()end table.clear(connections)
 table.clear(queue);cursor=1
 for obj,properties in pairs(leases)do
  for property,record in pairs(properties)do
   pcall(function()
    -- Preserve a newer value written by the game or another setting.
    if obj[property]==record.Applied then obj[property]=record.Before end
   end)
  end
 end
 table.clear(leases);S.Count=0
end
function S:SetEnabled(value)
 value=value==true and not self.Destroyed
 if value==self.Enabled then return end
 generation+=1;self.Enabled=false;restore()
 self.Enabled=value
 if not value then self.Status="Off · visuals restored";return end
 local token=generation
 set(Lighting,"GlobalShadows",false)
 local function added(obj)if self.Enabled and generation==token then queue[#queue+1]=obj end end
 connections[#connections+1]=workspace.DescendantAdded:Connect(added)
 connections[#connections+1]=Lighting.DescendantAdded:Connect(added)
 connections[#connections+1]=Run.Heartbeat:Connect(function()
  if not self.Enabled or generation~=token then return end
  local deadline=os.clock()+.001
  local processed=0
  while cursor<=#queue and processed<200 do
   local obj=queue[cursor];queue[cursor]=false;cursor+=1;processed+=1
   if obj and obj.Parent then pcall(apply,obj)end
   if processed>=20 and os.clock()>=deadline then break end
  end
  if cursor>#queue then table.clear(queue);cursor=1 end
  self.Status=(cursor<=#queue and "Optimizing · "or "Active · ")..self.Count.." visual settings reduced"
 end)
 task.spawn(function()
  for _,scope in ipairs({workspace,Lighting})do
   if not self.Enabled or generation~=token then return end
   local objects=scope:GetDescendants()
   for i,obj in ipairs(objects)do
    if not self.Enabled or generation~=token then return end
    added(obj)
    if i%500==0 then task.wait()end
   end
  end
 end)
 self.Status="Optimizing visuals"
end
function S:GetSnapshot()return{Enabled=self.Enabled,Status=self.Status,Count=self.Count}end
function S:Destroy()
 if self.Destroyed then return end
 self:SetEnabled(false);self.Destroyed=true
 if E[key]==self then E[key]=nil end
end
E[key]=S
return S
