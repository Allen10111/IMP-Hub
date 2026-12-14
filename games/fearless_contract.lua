-- Built by Olivia — https://discord.gg/ojailbreaks
-- Allen Scripts Hub / Fearless Contract entry point. All gameplay features start OFF.
assert(game.GameId == 10768266283, "Open Fearless Contract first")
-- Keep the interface and controller API on one release revision.
local root = "https://raw.githubusercontent.com/Allen10111/allen-scripts/4ed2b7b838274df00558607d45df051d0cedfbeb/"
local function loadModule(path)
    local source = game:HttpGet(root .. path)
    return assert(loadstring(source, "AllenScripts/" .. path))()
end
local env = type(getgenv) == "function" and getgenv() or _G
local old = env.__ALLEN_GENERAL_HUB
if old and type(old.Destroy) == "function" then old:Destroy() end
local engine = loadModule("fearless_contract.lua")
local library = loadModule("ui/moroelite_allen.lua")
library.Folder = "AllenScriptsUI"
local app = engine.Create()
app.Schema = engine.Schema
local ok, err = pcall(function() loadModule("ui/fearless_contract_interface.lua")(app, library, root) end)
if not ok then app:Destroy(); library:Unload(); error(err, 0) end
env.__ALLEN_GENERAL_HUB = app
print("[Allen Scripts Hub] Fearless Contract loaded; features start OFF.")
return app
