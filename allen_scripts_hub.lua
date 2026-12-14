-- Compatibility entry point for existing IMP Hub loadstrings.
return assert(loadstring(game:HttpGet("https://raw.githubusercontent.com/Allen10111/IMP-Hub/main/imp_hub.lua?t=" .. tostring(os.time())), "IMPHub/Compatibility"))()
