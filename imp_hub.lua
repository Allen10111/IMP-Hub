-- Compatibility entry point for existing IMP Hub loadstrings.
return assert(loadstring(game:HttpGet("https://raw.githubusercontent.com/Allen10111/allen-scripts/main/allen_scripts_hub.lua?t=" .. tostring(os.time())), "AllenScripts/Compatibility"))()
