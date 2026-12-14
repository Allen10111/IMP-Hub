-- Shared image loader for the Helluva Boss chrome. Artwork sources are in assets/helluva/SOURCES.md.
-- Inlined into moroelite_allen.lua so startup never needs another Lua download.
return function(library, kit, assets)
    local FS, httpGet, isImage = kit.FS, kit.httpGet, kit.isImage
    local cache, busy, failed = {}, {}, {}
    return function(win, key, label, allow)
        local spec = assets[key]
        if not spec then return end
        label.Visible = false
        label:SetAttribute("HelluvaImagePreloaded", false)
        task.spawn(function()
            local function current()
                return library.Window == win and win.Gui and win.Gui.Parent and label.Parent
                    and (not allow or allow())
            end
            if not current() then return end
            while busy[key] do
                task.wait(0.05)
                if not current() then return end
            end
            local id = cache[key]
            if not id and not failed[key] then
                busy[key] = true
                local ok, result = pcall(function()
                    local customAsset = getcustomasset or getsynasset
                    if type(customAsset) ~= "function" then return nil end
                    local folder = library.Folder .. "/HelluvaBoss"
                    local path = folder .. "/v2-" .. spec.File
                    if not isImage(FS.read(path)) then
                        local mirror = "https://raw.githubusercontent.com/Allen10111/allen-scripts/main/ui/assets/helluva/" .. spec.File
                        local body = httpGet(mirror)
                        if not isImage(body) then body = httpGet(spec.Url) end
                        if not isImage(body) then return nil end
                        FS.mkdirs(folder)
                        if not FS.write(path, body) then return nil end
                    end
                    return customAsset(path)
                end)
                id = ok and type(result) == "string" and result ~= "" and result or nil
                cache[key], failed[key], busy[key] = id, not id, nil
            end
            if id and current() then
                label.Image = id
                -- Hidden banner panels may defer decoding. Preload the content ID,
                -- then recheck ownership because a clip change can happen while yielding.
                local preloaded = false
                if spec.Preload and kit.preload then
                    local ok, ready = pcall(kit.preload, id)
                    preloaded = ok and ready == true
                end
                if current() and label.Image == id then
                    label.Visible = true
                    label:SetAttribute("HelluvaImagePreloaded", preloaded)
                    label:SetAttribute("HelluvaImageLoaded", true)
                end
            elseif current() then
                label:SetAttribute("HelluvaImageLoaded", false)
            end
        end)
    end
end
