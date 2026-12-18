-- Native dropped-star ESP. Excludes tree ornaments and visual-only client copies.
assert(game.GameId==7008097940,"Open Ink Game")
local E=getgenv()local key="__ALLEN_STAR_ESP"
if E[key]then E[key]:Destroy()end
local P=game:GetService("Players").LocalPlayer
local Run=game:GetService("RunService")
local S={HubOnly=true,Enabled=false,Destroyed=false,Status="Off",Count=0}
local candidates={}local connections={}local scopeConnections={}
local scope,folder
local function disconnect(list)for _,c in ipairs(list)do c:Disconnect()end table.clear(list)end
local function remove(model)
 local m=candidates[model]if not m then return end
 if m.Gui then m.Gui:Destroy()end
 if m.Box then m.Box:Destroy()end
 candidates[model]=nil
end
local function clearScope()
 disconnect(scopeConnections)
 local old={}for model in pairs(candidates)do old[#old+1]=model end
 for _,model in ipairs(old)do remove(model)end
 scope=nil;S.Count=0
end
local function candidate(model)
 if not S.Enabled or candidates[model]then return end
 if not(model:IsA("Model")or model:IsA("BasePart"))then return end
 if not model.Name:match("^DroppedStar_")or model.Name:sub(-7)=="_Client"then return end
 candidates[model]={}
end
local function bindScope()
 local found=workspace:FindFirstChild("Effects")
 if found==scope then return end
 clearScope();scope=found
 if not scope then return end
 scopeConnections[#scopeConnections+1]=scope.ChildAdded:Connect(candidate)
 scopeConnections[#scopeConnections+1]=scope.ChildRemoved:Connect(remove)
 for _,model in ipairs(scope:GetChildren())do candidate(model)end
end
local function refresh()
 local own=P.Character and P.Character:FindFirstChild("HumanoidRootPart")
 local count=0
 for model,m in pairs(candidates)do
  if model.Parent~=scope then remove(model)
  else
   local prompt=model:FindFirstChildWhichIsA("ProximityPrompt",true)
   local part=prompt and prompt.Parent
   if part and part:IsA("Attachment")then part=part.Parent end
   if not(part and part:IsA("BasePart"))then part=nil end
   local active=prompt and part and prompt.Enabled and prompt.ObjectText=="Pickup Ornament"
   if active and not m.Gui then
    local gui=Instance.new("BillboardGui");gui.Name="StarMarker"
    gui.AlwaysOnTop=true;gui.Size=UDim2.fromOffset(160,28)
    gui.StudsOffset=Vector3.new(0,2,0);gui.MaxDistance=10000;gui.Parent=folder
    local text=Instance.new("TextLabel");text.Size=UDim2.fromScale(1,1)
    text.BackgroundTransparency=1;text.TextColor3=Color3.fromRGB(255,225,80)
    text.TextStrokeTransparency=.15;text.Font=Enum.Font.GothamBold;text.TextSize=14;text.Parent=gui
    local box=Instance.new("SelectionBox");box.Name="StarOutline"
    box.Color3=text.TextColor3;box.SurfaceTransparency=1;box.LineThickness=.035;box.Parent=folder
    m.Gui,m.Text,m.Box=gui,text,box
   end
   if m.Gui then
    m.Gui.Enabled=active==true;m.Box.Visible=active==true
    if active then
     m.Gui.Adornee=part;m.Box.Adornee=part
     local distance=own and math.floor((own.Position-part.Position).Magnitude)
     local label=distance and("Star · "..distance.." studs")or"Star"
     if m.Text.Text~=label then m.Text.Text=label end
    else m.Gui.Adornee=nil;m.Box.Adornee=nil end
   end
   if active then count+=1 end
  end
 end
 S.Count=count;S.Status=count.." collectible stars marked"
end
function S:SetEnabled(value)
 value=value==true and not self.Destroyed
 if value==self.Enabled then return end
 self.Enabled=false;disconnect(connections);clearScope()
 if folder then folder:Destroy();folder=nil end
 self.Enabled=value
 if not value then self.Status="Off";return end
 folder=Instance.new("Folder");folder.Name="AllenStarESP";folder.Parent=P.PlayerGui
 bindScope()
 connections[#connections+1]=workspace.ChildAdded:Connect(function(v)if v.Name=="Effects"then bindScope()end end)
 connections[#connections+1]=workspace.ChildRemoved:Connect(function(v)if v==scope then clearScope()end end)
 local elapsed=0
 connections[#connections+1]=Run.Heartbeat:Connect(function(dt)
  elapsed+=dt;if elapsed<.25 then return end;elapsed=0
  bindScope();refresh()
 end)
 refresh()
end
function S:GetSnapshot()return{Enabled=self.Enabled,Status=self.Status,Count=self.Count}end
function S:Destroy()
 if self.Destroyed then return end
 self:SetEnabled(false);self.Destroyed=true
 if E[key]==self then E[key]=nil end
end
E[key]=S
return S
