-- Allen Scripts / Helluva Boss. Original cast artwork is loaded by the shared image cache.
return function(win, kit)
    local new, corner, stroke, rgb = kit.new, kit.corner, kit.stroke, kit.rgb
    local Theme = kit.Theme
    local cream = rgb(255, 242, 230)
    local api = {
        Characters = { "Blitzø", "Loona", "Moxxie", "Millie", "Stolas" },
        Banners = {}, BannerOffset = 126, CardReserve = 142, Decorations = true,
        Scenes = {}, AnimationNames = { "Off" }, AnimationName = "Off", AnimationSpeed = 1,
    }
    local animationByName = {}
    for _, clip in ipairs(kit.animations or {}) do
        if type(clip.Name) == "string" and type(clip.Key) == "string" then
            animationByName[clip.Name] = clip
            api.AnimationNames[#api.AnimationNames + 1] = clip.Name
        end
    end
    local cast = {
        ["Blitzø"] = { Key = "blitzo", Name = "BLITZØ", Role = "I.M.P. FOUNDER", Color = rgb(244, 74, 91) },
        Loona = { Key = "loona", Name = "LOONA", Role = "HELLHOUND", Color = rgb(193, 168, 235) },
        Moxxie = { Key = "moxxie", Name = "MOXXIE", Role = "WEAPONS SPECIALIST", Color = rgb(247, 183, 126) },
        Millie = { Key = "millie", Name = "MILLIE", Role = "I.M.P. MUSCLE", Color = rgb(245, 111, 132) },
        Stolas = { Key = "stolas", Name = "STOLAS", Role = "GOETIA PRINCE", Color = rgb(169, 149, 238) },
    }
    local function label(parent, name, value, pos, size, fontSize, color, z)
        return new("TextLabel", {
            Name = name, Parent = parent, Text = value, Position = pos, Size = size,
            TextSize = fontSize, TextColor3 = color, W = "Bold", ZIndex = z or 4,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1, Active = false,
        })
    end
    local function picture(parent, name, pos, size, z, mode, opacity)
        return new("ImageLabel", {
            Name = name, Parent = parent, Position = pos, Size = size, ZIndex = z,
            BackgroundTransparency = 1, ImageColor3 = Color3.new(1, 1, 1),
            ImageTransparency = opacity or 0, ScaleType = mode or Enum.ScaleType.Fit,
            Active = false, Visible = false,
        })
    end
    local atmosphere = new("Frame", {
        Name = "HelluvaAtmosphere", Parent = win.Canvas, Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 1, Active = false,
    })
    local backgroundCast = picture(atmosphere, "HelluvaBackgroundCast", UDim2.new(1, -440, 1, -248),
        UDim2.fromOffset(440, 248), 1, Enum.ScaleType.Fit, 0.94)
    kit.image("cast", backgroundCast)
    api.Atmosphere = atmosphere

    if win._brandLogo then
        local brandLogo = picture(win._brandLogo, "HelluvaBrandLogo", UDim2.fromScale(0.5, 0.5),
            UDim2.fromOffset(45, 45), 6)
        brandLogo.AnchorPoint = Vector2.new(0.5, 0.5)
        local function hideFallback()
            if not brandLogo:GetAttribute("HelluvaImageLoaded") then return end
            for _, sibling in ipairs(win._brandLogo:GetChildren()) do
                if sibling:IsA("TextLabel") then sibling.Visible = false end
            end
        end
        if kit.connect then kit.connect(brandLogo:GetAttributeChangedSignal("HelluvaImageLoaded"), hideFallback) end
        kit.image("logo", brandLogo)
        hideFallback()
    end

    local card = new("Frame", {
        Name = "HelluvaCastCard", Parent = win._side, AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 12, 1, -78), Size = UDim2.new(1, -24, 0, 128),
        BackgroundColor3 = rgb(35, 18, 31), ClipsDescendants = true, ZIndex = 3, Active = false,
    }, { corner(10), stroke(rgb(203, 71, 103), 0.7), new("UIGradient", {
        Color = ColorSequence.new(rgb(48, 24, 43), rgb(23, 15, 27)), Rotation = 18,
    }) })
    api.Card = card
    local portrait = picture(card, "HelluvaCastPortrait", UDim2.fromOffset(0, 0), UDim2.fromOffset(104, 128), 4)
    local eyebrow = label(card, "HelluvaCastEyebrow", "FEATURED CAST", UDim2.fromOffset(106, 23),
        UDim2.new(1, -114, 0, 12), 8, rgb(209, 140, 163))
    local nameLabel = label(card, "HelluvaCastName", "", UDim2.fromOffset(106, 42),
        UDim2.new(1, -114, 0, 23), 16, cream)
    local role = label(card, "HelluvaCastRole", "", UDim2.fromOffset(106, 70),
        UDim2.new(1, -114, 0, 26), 8, rgb(190, 155, 174))
    role.TextWrapped, role.TextYAlignment = true, Enum.TextYAlignment.Top
    local stamp = label(card, "HelluvaCastStamp", "HELLUVA BOSS", UDim2.fromOffset(106, 106),
        UDim2.new(1, -114, 0, 10), 7, rgb(136, 102, 125))
    local castLine = new("Frame", {
        Name = "HelluvaCastAccent", Parent = card, Position = UDim2.new(1, -3, 0, 13),
        Size = UDim2.new(0, 2, 1, -26), BackgroundColor3 = Theme.Accent, ZIndex = 5, Active = false,
    }, { corner("full") })
    local function layout()
        local width = (win.SideW or 212) - 24
        local portraitWidth = math.clamp(math.floor(width * 0.53), 66, 104)
        portrait.Size = UDim2.fromOffset(portraitWidth, 128)
        local left = portraitWidth + 5
        for _, text in ipairs({ eyebrow, nameLabel, role, stamp }) do
            text.Position = UDim2.fromOffset(left, text.Position.Y.Offset)
            text.Size = UDim2.new(1, -left - 8, 0, text.Size.Y.Offset)
        end
        nameLabel.TextSize = width < 150 and 12 or 16
        eyebrow.Visible, stamp.Visible = width >= 150, width >= 150
        role.TextSize = width < 150 and 7 or 8
    end
    api.RefreshLayout = layout
    if kit.connect then kit.connect(card:GetPropertyChangedSignal("AbsoluteSize"), layout) end
    layout()

    function api:SetCharacter(character)
        local spec = cast[character] or cast["Blitzø"]
        self.Character = cast[character] and character or "Blitzø"
        local selected = self.Character
        nameLabel.Text, role.Text, eyebrow.TextColor3 = spec.Name, spec.Role, spec.Color
        portrait.Visible, portrait.Image = false, ""
        portrait:SetAttribute("HelluvaImageLoaded", false)
        portrait.ImageRectOffset = Vector2.zero
        portrait.ImageRectSize = self.Character == "Stolas" and Vector2.new(512, 660) or Vector2.zero
        kit.image(spec.Key, portrait, function()
            return api.Character == selected and portrait.Parent ~= nil
        end)
    end

    local function applyAnimation(scene)
        scene.Generation = (scene.Generation or 0) + 1
        local generation, selected = scene.Generation, api.AnimationName
        local spec = animationByName[selected]
        scene.Player, scene.WasReady = nil, false
        scene.Frame.Visible, scene.Image.Visible = false, false
        scene.Image.Image = ""
        scene.Image:SetAttribute("HelluvaImageLoaded", false)
        scene.Image:SetAttribute("HelluvaImagePreloaded", false)
        if spec and type(kit.spritePlayer) == "function" then
            scene.Player = kit.spritePlayer(scene.Image, spec)
            scene.Player:SetSpeed(api.AnimationSpeed)
            kit.image(spec.Key, scene.Image, function()
                return scene.Generation == generation and api.AnimationName == selected
                    and scene.Image.Parent ~= nil
            end)
        else
            scene.Image.ImageRectOffset, scene.Image.ImageRectSize = Vector2.zero, Vector2.zero
        end
        scene.Layout()
    end
    function api:SetAnimation(name)
        local selected = animationByName[name] and name or "Off"
        if self.AnimationName == selected then return end
        self.AnimationName = selected
        for _, scene in ipairs(self.Scenes) do applyAnimation(scene) end
    end
    function api:SetAnimationSpeed(multiplier)
        local rate = tonumber(multiplier) or 1
        if rate ~= rate or rate == math.huge or rate == -math.huge then rate = 1 end
        self.AnimationSpeed = math.clamp(rate, 0.25, 3)
        for _, scene in ipairs(self.Scenes) do
            if scene.Player then scene.Player:SetSpeed(self.AnimationSpeed) end
        end
    end

    local bannerRails = {}
    function api:BuildBanner(parent)
        local banner = new("Frame", {
            Name = "HelluvaPageBanner", Parent = parent, Position = UDim2.fromOffset(16, 14),
            Size = UDim2.new(1, -32, 0, 112), BackgroundColor3 = rgb(24, 13, 32),
            ClipsDescendants = true, Active = false, ZIndex = 2, Visible = self.Decorations,
        }, { corner(10), stroke(rgb(174, 67, 112), 0.62) })
        local backdrop = picture(banner, "HelluvaBannerBackdrop", UDim2.fromScale(0, 0),
            UDim2.fromScale(1, 1), 2, Enum.ScaleType.Crop, 0.18)
        backdrop.ImageRectOffset, backdrop.ImageRectSize = Vector2.new(310, 0), Vector2.new(522, 468)
        kit.image("backdrop", backdrop)
        new("Frame", {
            Name = "HelluvaBannerShade", Parent = banner, Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = rgb(12, 9, 23), ZIndex = 3, Active = false,
        }, { new("UIGradient", { Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.5, 0.22),
            NumberSequenceKeypoint.new(1, 0.8),
        }) }) })
        local logoTile = new("Frame", {
            Name = "HelluvaLogoTile", Parent = banner, Position = UDim2.fromOffset(10, 8),
            Size = UDim2.fromOffset(96, 96), BackgroundColor3 = rgb(240, 224, 231),
            BackgroundTransparency = 0.08, ZIndex = 4, Active = false,
        }, { corner(7) })
        local logo = picture(logoTile, "HelluvaOriginalLogo", UDim2.fromOffset(3, 3), UDim2.fromOffset(90, 90), 5)
        kit.image("logo", logo)
        local group = picture(banner, "HelluvaBannerCast", UDim2.new(1, -252, 1, -142),
            UDim2.fromOffset(252, 142), 4, Enum.ScaleType.Fit)
        kit.image("cast", group)
        local eyebrow = label(banner, "HelluvaBannerEyebrow", "ALLEN SCRIPTS", UDim2.fromOffset(122, 35),
            UDim2.new(1, -275, 0, 13), 9, rgb(242, 183, 207), 5)
        local title = label(banner, "HelluvaBannerTitle", "ON THE CLOCK", UDim2.fromOffset(121, 54),
            UDim2.new(1, -270, 0, 24), 18, cream, 5)
        local sceneFrame = new("Frame", {
            Name = "HelluvaAnimatedScene", Parent = banner, AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(156, 92),
            BackgroundColor3 = rgb(16, 10, 23), ClipsDescendants = true,
            ZIndex = 6, Visible = false, Active = false,
        }, { corner(8), stroke(rgb(195, 95, 133), 0.58) })
        local sceneImage = picture(sceneFrame, "HelluvaAnimatedImage", UDim2.fromScale(0, 0),
            UDim2.fromScale(1, 1), 7, Enum.ScaleType.Fit)
        local scene = { Frame = sceneFrame, Image = sceneImage, Group = group, Banner = banner, Scroll = parent }
        local function bannerLayout()
            local scale = (win.RootScale and win.RootScale.Scale or 1) * (win.AnimScale and win.AnimScale.Scale or 1)
            local width = banner.AbsoluteSize.X / math.max(scale, 0.1)
            if width <= 0 then width = (win.Size and win.Size.X or 860) - (win.SideW or 212) - 32 end
            local ready = scene.Player ~= nil and sceneImage:GetAttribute("HelluvaImageLoaded") == true
                and (sceneImage.IsLoaded or sceneImage:GetAttribute("HelluvaImagePreloaded") == true)
            scene.CanAnimate, scene.WasReady = width >= 310, ready
            sceneFrame.Visible = ready and scene.CanAnimate
            local showText = width >= 440 and not sceneFrame.Visible
            eyebrow.Visible, title.Visible = showText, showText
            group.Visible = group:GetAttribute("HelluvaImageLoaded") == true and width >= 256
                and not sceneFrame.Visible
        end
        scene.Layout = bannerLayout
        if kit.connect then
            kit.connect(banner:GetPropertyChangedSignal("AbsoluteSize"), bannerLayout)
            kit.connect(group:GetAttributeChangedSignal("HelluvaImageLoaded"), bannerLayout)
            kit.connect(sceneImage:GetAttributeChangedSignal("HelluvaImageLoaded"), bannerLayout)
        end
        bannerLayout()
        local rail = new("Frame", {
            Name = "HelluvaBannerRail", Parent = banner, Position = UDim2.new(0, 0, 1, -2),
            Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Theme.Accent, ZIndex = 6, Active = false,
        }, { new("UIGradient", { Transparency = NumberSequence.new(0, 0.8) }) })
        self.Banners[#self.Banners + 1], bannerRails[#bannerRails + 1] = banner, rail
        self.Scenes[#self.Scenes + 1] = scene
        applyAnimation(scene)
        return banner
    end
    function api:SetDecorations(enabled)
        self.Decorations = enabled ~= false
        atmosphere.Visible, card.Visible = self.Decorations, self.Decorations
        for _, banner in ipairs(self.Banners) do banner.Visible = self.Decorations end
    end
    if kit.onAccent then kit.onAccent(function()
        castLine.BackgroundColor3 = Theme.Accent
        for _, rail in ipairs(bannerRails) do rail.BackgroundColor3 = Theme.Accent end
    end) end
    local function visibleScene(scene)
        if not scene.CanAnimate or not scene.Frame.Visible then return false end
        local object = scene.Banner
        while object and object ~= win.Gui do
            if object:IsA("GuiObject") and not object.Visible then return false end
            object = object.Parent
        end
        if object ~= win.Gui then return false end
        local scroll = scene.Scroll
        if scroll and scroll:IsA("ScrollingFrame") then
            local position, size = scene.Banner.AbsolutePosition, scene.Banner.AbsoluteSize
            local viewport, viewSize = scroll.AbsolutePosition, scroll.AbsoluteWindowSize
            if position.Y + size.Y <= viewport.Y or position.Y >= viewport.Y + viewSize.Y
                or position.X + size.X <= viewport.X or position.X >= viewport.X + viewSize.X then
                return false
            end
        end
        return true
    end
    if kit.connect and kit.Heartbeat then
        kit.connect(kit.Heartbeat, function(dt)
            if api.AnimationName == "Off" then return end
            local open = win.Open and win.Gui and win.Gui.Parent and win.Gui.Enabled and api.Decorations
            for _, scene in ipairs(api.Scenes) do
                if scene.Player and scene.Image.Parent then
                    local ready = scene.Image:GetAttribute("HelluvaImageLoaded") == true
                        and (scene.Image.IsLoaded or scene.Image:GetAttribute("HelluvaImagePreloaded") == true)
                    if ready ~= scene.WasReady then scene.Layout() end
                    scene.Player:Step(dt, not not (open and ready and scene.Image.IsLoaded and visibleScene(scene)))
                end
            end
        end)
    end
    api:SetCharacter("Blitzø")
    return api
end
