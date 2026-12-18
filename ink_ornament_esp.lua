-- Native Ink Game ornament pickup ESP. Decorative ornaments are excluded.
assert(game.GameId==7008097940,"Open Ink Game")
local E=getgenv()
local key="__ALLEN_ORNAMENT_ESP"
if E[key]then E[key]:Destroy()end
local P=game:GetService("Players").LocalPlayer
local Run=game:GetService("RunService")
local S={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Count=0}
local markers,connections={},{}
local folder
local generation=0
local function clear()
 generation+=1
 for _,c in ipairs(connections)do c:Disconnect()end table.clear(connections)
 if folder then folder:Destroy();folder=nil end table.clear(markers)
 S.Count=0
end
local function add(prompt)
 if not folder or not folder.Parent or not S.Enabled or markers[prompt]or not prompt:IsA("ProximityPrompt")or prompt.ObjectText~="Pickup Ornament"then return end
 if prompt:FindFirstAncestor("Live")then return end
 local model=prompt:FindFirstAncestorOfClass("Model")
 local part=prompt.Parent
 if part and part:IsA("Attachment")then part=part.Parent end
 if not(part and part:IsA("BasePart"))then part=model and(model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart",true))end
 if not part then return end
 local highlight=Instance.new("Highlight")
 highlight.Adornee=model or part;highlight.FillColor=Color3.fromRGB(255,70,120)
 highlight.OutlineColor=Color3.fromRGB(255,240,160);highlight.FillTransparency=.35
 highlight.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop;highlight.Parent=folder
 local gui=Instance.new("BillboardGui")
 gui.ResetOnSpawn=false;gui.Adornee=part;gui.AlwaysOnTop=true;gui.Size=UDim2.fromOffset(180,30);gui.StudsOffset=Vector3.new(0,2,0);gui.Parent=folder
 local label=Instance.new("TextLabel")
 label.Size=UDim2.fromScale(1,1);label.BackgroundTransparency=1;label.TextColor3=Color3.fromRGB(255,180,200)
 label.TextStrokeTransparency=.2;label.Font=Enum.Font.GothamBold;label.TextSize=14;label.Text="Ornament";label.Parent=gui
 markers[prompt]={Highlight=highlight,Gui=gui,Text=label,Part=part}
end
local function scan()
 local token=generation
 task.spawn(function()
  local objects=workspace:GetDescendants()
  for i,x in ipairs(objects)do
   if not S.Enabled or S.Destroyed or token~=generation then return end
   add(x)
   if i%300==0 then task.wait()end
  end
 end)
end
local function ensureFolder()
 local playerGui=P:FindFirstChildOfClass("PlayerGui")
 if not playerGui then return false end
 if folder and folder.Parent==playerGui then return true end
 generation+=1
 if folder then folder:Destroy()end
 for _,m in pairs(markers)do m.Highlight:Destroy();m.Gui:Destroy()end
 table.clear(markers)
 folder=Instance.new("ScreenGui");folder.Name="AllenOrnamentESP"
 folder.ResetOnSpawn=false;folder.IgnoreGuiInset=true;folder.Parent=playerGui
 scan()
 return true
end
local function refresh()
 if not S.Enabled then return end
 if not ensureFolder()then S.Count=0;S.Status="Waiting for PlayerGui";return end
 local root=P.Character and P.Character:FindFirstChild("HumanoidRootPart")
 local count=0
 local rebuild={}
 for prompt,m in pairs(markers)do
  if not prompt:IsDescendantOf(workspace)or not m.Part:IsDescendantOf(workspace)or prompt.ObjectText~="Pickup Ornament"then
   m.Highlight:Destroy();m.Gui:Destroy();markers[prompt]=nil
  elseif not m.Gui.Parent or not m.Highlight.Parent or not m.Text.Parent then
   m.Highlight:Destroy();m.Gui:Destroy();markers[prompt]=nil;rebuild[#rebuild+1]=prompt
  else
   m.Highlight.Enabled=prompt.Enabled;m.Gui.Enabled=prompt.Enabled
   if prompt.Enabled then count+=1 end
   local distance=root and math.floor((root.Position-m.Part.Position).Magnitude)
   m.Text.Text=distance and("Ornament · "..distance.." studs")or"Ornament"
  end
 end
 for _,prompt in ipairs(rebuild)do add(prompt)end
 S.Count=count;S.Status=count.." ornament pickups marked"
end
function S:SetEnabled(value)
 value=value==true and not self.Destroyed
 if self.Enabled==value then return end
 clear();self.Enabled=value
 if not self.Enabled then self.Status="Off";return end
 ensureFolder()
 connections[#connections+1]=P.CharacterAdded:Connect(function()task.defer(function()if self.Enabled then refresh()end end)end)
 connections[#connections+1]=workspace.DescendantAdded:Connect(function(x)
  if x:IsA("ProximityPrompt")then task.defer(function()if self.Enabled and x:IsDescendantOf(workspace)then add(x)end end)end
 end)
 local elapsed=0
 connections[#connections+1]=Run.Heartbeat:Connect(function(dt)elapsed+=dt;if elapsed>=.25 then elapsed=0;refresh()end end)
 refresh()
end
function S:GetSnapshot()return{Enabled=self.Enabled,Status=self.Status,Count=self.Count}end
function S:Destroy()if self.Destroyed then return end self:SetEnabled(false);self.Destroyed=true;if E[key]==self then E[key]=nil end end
E[key]=S
return S
