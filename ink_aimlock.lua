-- Ink Game camera aimlock. No shooting or server damage changes.
assert(game.GameId==7008097940,"Open Ink Game")
local E=getgenv()local key="__ALLEN_INK_AIMLOCK"
if E[key]then E[key]:Destroy()end
local Players=game:GetService("Players")local LP=Players.LocalPlayer
local Run=game:GetService("RunService")local UIS=game:GetService("UserInputService")
local config=type(E.__ALLEN_INK_AIMLOCK_CONFIG)=="table"and E.__ALLEN_INK_AIMLOCK_CONFIG or{}
local ranges={Range={100,1,500},FOV={150,30,400},Smoothing={0,0,100}}
local choices={TargetPart={Head=true,Chest=true,["Body Center"]=true},BindMode={Always=true,Hold=true,Toggle=true}}
local booleans={TeamCheck=false,WallCheck=true,Highlight=true}
local function finite(v)local n=tonumber(v)return n and n==n and math.abs(n)<math.huge and n or nil end
for k,r in pairs(ranges)do config[k]=math.clamp(finite(config[k])or r[1],r[2],r[3])end
for k,r in pairs(choices)do if not r[config[k]]then config[k]=k=="TargetPart"and"Head"or"Toggle"end end
for k,v in pairs(booleans)do if type(config[k])~="boolean"then config[k]=v end end
local function keyName(value)
 if typeof(value)=="EnumItem"then value=value.Name end
 if value=="None"then return value end
 if type(value)~="string"then return end
 local ok,k=pcall(function()return Enum.KeyCode[value]end)
 if ok and k and k~=Enum.KeyCode.Unknown then return k.Name end
 if value=="MouseButton1"or value=="MouseButton2"or value=="MouseButton3"then return value end
end
config.BindKey=keyName(config.BindKey)or"MouseButton2"
config.Activation=nil
E.__ALLEN_INK_AIMLOCK_CONFIG=config
local S={HubOnly=true,Enabled=false,Destroyed=false,Config=config,Status="Off",Checks=0,Errors=0,VisualVersion=2}
local target
local highlight
local nextAcquireAt=0
local sightParams=RaycastParams.new()
sightParams.FilterType=Enum.RaycastFilterType.Exclude
sightParams.RespectCanCollide=true
local sightOwn,sightOther
local function hideHighlight()
 if highlight then highlight.Visible=false;highlight.Adornee=nil end
end
local function destroyHighlight()
 if highlight then highlight:Destroy();highlight=nil end
end
local function prepareHighlight()
 if highlight then return end
 -- A single-part SelectionBox avoids the full-character Highlight render pass.
 highlight=Instance.new("SelectionBox");highlight.Name="AllenAimlockTarget"
 highlight.Color3=Color3.fromRGB(255,240,120)
 highlight.SurfaceTransparency=1;highlight.LineThickness=.04
 highlight.Visible=false;highlight.Parent=workspace
end
local function showHighlight(character)
 if not config.Highlight then hideHighlight();return end
 local part=character and(character:FindFirstChild("UpperTorso")or character:FindFirstChild("Torso")or character:FindFirstChild("HumanoidRootPart"))
 if not(part and part:IsA("BasePart"))then hideHighlight();return end
 prepareHighlight()
 if highlight.Adornee~=part then highlight.Adornee=part end
 if not highlight.Visible then highlight.Visible=true end
end
local bindName="AllenInkAimlock"
local function partFor(c)
 if config.TargetPart=="Head"then return c:FindFirstChild("Head")or c:FindFirstChild("HumanoidRootPart")end
 if config.TargetPart=="Chest"then return c:FindFirstChild("UpperTorso")or c:FindFirstChild("Torso")or c:FindFirstChild("HumanoidRootPart")end
 return c:FindFirstChild("HumanoidRootPart")
end
local function valid(player,camera,locked,bestScore)
 if player==LP or player.Parent~=Players then return end
 if config.TeamCheck and LP.Team and player.Team==LP.Team and not LP.Neutral and not player.Neutral then return end
 local c=player.Character local h=c and c:FindFirstChildOfClass("Humanoid")local part=c and partFor(c)
 if not(c and c.Parent and h and h.Health>0 and part and part:IsA("BasePart"))or c:FindFirstChildOfClass("ForceField")then return end
 local mine=LP.Character local own=mine and mine:FindFirstChild("HumanoidRootPart")
 if not own or(own.Position-part.Position).Magnitude>config.Range then return end
 local score=0
 if not locked then
  local point,onScreen=camera:WorldToViewportPoint(part.Position)
  if not onScreen or point.Z<=0 then return end
  local dx,dy=point.X-camera.ViewportSize.X/2,point.Y-camera.ViewportSize.Y/2
  score=dx*dx+dy*dy
  if score>config.FOV*config.FOV or(bestScore and score>=bestScore)then return end
 end
 if config.WallCheck then
  if sightOwn~=mine or sightOther~=c then
   sightOwn,sightOther=mine,c;sightParams.FilterDescendantsInstances={mine,c}
  end
  if workspace:Raycast(camera.CFrame.Position,part.Position-camera.CFrame.Position,sightParams)then return end
 end
 return part,score
end
local function clearTarget(reason)nextAcquireAt=0;target=nil;S.Target=nil;S.Status=reason;hideHighlight()end
local function pauseTarget(reason)
 S.Target=target and target.Name or nil;S.Status=reason
 local c=target and target.Parent==Players and target.Character
 local h=c and c:FindFirstChildOfClass("Humanoid")
 if c and c.Parent and h and h.Health>0 then showHighlight(c)else hideHighlight()end
end
function S:Step(dt)
 if not self.Enabled or self.Destroyed then return end self.Checks+=1
 if UIS:GetFocusedTextBox()then pauseTarget("Paused while typing");return end
 if config.BindMode~="Always"and E.__ALLEN_INK_AIMLOCK_BIND_ACTIVE~=true then clearTarget(config.BindMode=="Hold"and"Hold aimlock key"or"Press aimlock key");return end
 local camera=workspace.CurrentCamera
 if not camera then pauseTarget("Waiting for camera");return end
 local ownHumanoid=LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
 if not ownHumanoid or ownHumanoid.Health<=0 then pauseTarget("Waiting for character");return end
 local part=target and valid(target,camera,true)
 if target and not part then pauseTarget("Keeping lock · waiting for locked player");return end
 if not target then
  local now=os.clock()
  if now<nextAcquireAt then pauseTarget("Waiting for visible targets");return end
  nextAcquireAt=now+.05
  local best
  for _,player in ipairs(Players:GetPlayers())do local p,score=valid(player,camera,false,best)
   if p and(not best or score<best)then target,part,best=player,p,score end
  end
 end
 if not part then pauseTarget("Waiting for visible targets");return end
 local position=camera.CFrame.Position
 if(part.Position-position).Magnitude<.01 then pauseTarget("Target too close to camera");return end
 local desired=CFrame.lookAt(position,part.Position)
 local alpha=config.Smoothing<=0 and 1 or 1-math.exp(-math.clamp(dt or 1/60,0,.1)*(120-config.Smoothing*1.1))
 camera.CFrame=camera.CFrame:Lerp(desired,alpha)
 showHighlight(target.Character)
 self.Target=target.Name;self.Status="Locked · "..target.DisplayName
end
function S:SetOption(name,value)
 local range=ranges[name]
 if range then local n=finite(value)if not n then return false,"Expected a finite number"end config[name]=math.clamp(n,range[2],range[3])
 elseif name=="BindKey"then local k=keyName(value)if not k then return false,"Unknown input key"end config.BindKey=k
 elseif choices[name]then if not choices[name][value]then return false,"Unknown option"end config[name]=value
 elseif booleans[name]~=nil then if type(value)~="boolean"then return false,"Expected a boolean"end config[name]=value
 else return false,"Unknown Aimlock setting"end
 if self.Enabled then pauseTarget(target and"Keeping current player locked"or"Waiting for visible targets")else clearTarget("Off")end;return true
end
function S:SetBindActive(value)E.__ALLEN_INK_AIMLOCK_BIND_ACTIVE=value==true;if value then nextAcquireAt=0 else clearTarget("Waiting for aimlock key")end end
function S:SetEnabled(value)
 if value==true and self.Enabled and not self.Destroyed then return end
 Run:UnbindFromRenderStep(bindName)
 self.Enabled=value==true and not self.Destroyed and UIS.KeyboardEnabled and UIS.MouseEnabled
 if value==true and not self.Enabled and not self.Destroyed then clearTarget("PC only · keyboard and mouse required");destroyHighlight();return end
 clearTarget(self.Enabled and"Waiting for visible targets"or"Off")
 if not self.Enabled then destroyHighlight();return end
 if config.Highlight then prepareHighlight()end
 Run:BindToRenderStep(bindName,Enum.RenderPriority.Camera.Value+1,function(dt)
  local ok,err=xpcall(function()self:Step(dt)end,debug.traceback)
  if not ok then self.Errors+=1;self.LastError=tostring(err);self:SetEnabled(false);self.Status="Stopped · "..tostring(err):sub(1,100)end
 end)
end
function S:GetSnapshot()return{Enabled=self.Enabled,Status=self.Status,Target=self.Target,Checks=self.Checks,Errors=self.Errors,LastError=self.LastError,BindKey=config.BindKey,BindMode=config.BindMode,BindActive=E.__ALLEN_INK_AIMLOCK_BIND_ACTIVE==true}end
function S:Destroy()if self.Destroyed then return end self:SetEnabled(false);self.Destroyed=true;if E[key]==self then E[key]=nil end end
E[key]=S
return S
