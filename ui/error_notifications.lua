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
