-- Compatibility adapter for older hub wrappers.
return function(hub)
    if type(hub)=="table" and not hub.Destroyed then return hub.TargetDash end
end
