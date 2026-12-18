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
