-- ============================================================
--   Sharky>Lidor Desync
-- ============================================================

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService       = game:GetService("RunService")
local CoreGui          = game:GetService("CoreGui")
local TweenService     = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do task.wait() end

-- ── Cleanup (safe re-execute) ─────────────────────────────
pcall(function()
    local o = CoreGui:FindFirstChild("SharkyDesyncUI")
    if o then o:Destroy() end
end)
pcall(function()
    for _, v in ipairs(workspace:GetDescendants()) do
        if v.Name == "DesyncVisualizer" or v.Name == "DesyncGui" then
            pcall(function() v:Destroy() end)
        end
    end
end)

-- ── State ─────────────────────────────────────────────────
local desyncEnabled  = false
local unwalkKey      = Enum.KeyCode.K
local raknetHooked   = false

local visualPart, visualGui, visualText   = nil, nil, nil
local hrpAttachment, partAttachment       = nil, nil
local cframeConn, serverPos, lastRealPos  = nil, nil, nil

-- ── Character helpers ─────────────────────────────────────
local function getChar() return LocalPlayer and LocalPlayer.Character or nil end
local function getHRP()  local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") or nil end

-- ── Visualizer ────────────────────────────────────────────
local function destroyVisualizer()
    if cframeConn  then cframeConn:Disconnect(); cframeConn = nil end
    if visualPart  then pcall(function() visualPart:Destroy() end); visualPart = nil end
    visualGui, visualText, hrpAttachment, partAttachment = nil, nil, nil, nil
end

local function attachVisualizer(char)
    destroyVisualizer()
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    serverPos   = hrp.Position
    lastRealPos = hrp.Position

    visualPart               = Instance.new("Part")
    visualPart.Name          = "DesyncVisualizer"
    visualPart.Shape         = Enum.PartType.Ball
    visualPart.Size          = Vector3.new(2.2, 2.2, 2.2)
    visualPart.Color         = Color3.fromRGB(60, 120, 220)
    visualPart.Material      = Enum.Material.SmoothPlastic
    visualPart.Transparency  = desyncEnabled and 0 or 1
    visualPart.CanCollide    = false
    visualPart.CanTouch      = false
    visualPart.CanQuery      = false
    visualPart.CastShadow    = false
    visualPart.Anchored      = true
    visualPart.Locked        = true
    visualPart.TopSurface    = Enum.SurfaceType.Smooth
    visualPart.BottomSurface = Enum.SurfaceType.Smooth
    visualPart.CFrame        = CFrame.new(serverPos + Vector3.new(0, -1, 0))
    visualPart.Parent        = workspace

    partAttachment        = Instance.new("Attachment")
    partAttachment.Parent = visualPart
    hrpAttachment         = Instance.new("Attachment")
    hrpAttachment.Parent  = hrp

    visualGui             = Instance.new("BillboardGui")
    visualGui.Name        = "DesyncGui"
    visualGui.Size        = UDim2.new(0, 200, 0, 50)
    visualGui.StudsOffset = Vector3.new(0, 3, 0)
    visualGui.AlwaysOnTop = true
    visualGui.Enabled     = desyncEnabled
    visualGui.Parent      = visualPart

    visualText                        = Instance.new("TextLabel")
    visualText.Size                   = UDim2.new(1, 0, 1, 0)
    visualText.BackgroundTransparency = 1
    visualText.Font                   = Enum.Font.GothamBlack
    visualText.TextColor3             = Color3.fromRGB(255, 255, 255)
    visualText.TextStrokeColor3       = Color3.new(0, 0, 0)
    visualText.TextStrokeTransparency = 0
    visualText.TextScaled             = false
    visualText.TextSize               = 12
    visualText.Text                   = "SERVER POS\n0.0 studs"
    visualText.Parent                 = visualGui

    cframeConn = hrp:GetPropertyChangedSignal("CFrame"):Connect(function()
        if not hrp or not hrp.Parent then return end
        local cur = hrp.Position
        if not serverPos   then serverPos   = cur end
        if not lastRealPos then lastRealPos = cur end
        if (cur - lastRealPos).Magnitude > 1 then serverPos = cur end
        lastRealPos = cur
    end)
end

-- ── Unwalk ────────────────────────────────────────────────
local function applyUnwalk()
    local c = getChar(); if not c then return end
    local a = c:FindFirstChild("Animate"); if a then a.Disabled = true end
end
local function removeUnwalk()
    local c = getChar(); if not c then return end
    local a = c:FindFirstChild("Animate"); if a then a.Disabled = false end
end

-- ── Enable / Disable ──────────────────────────────────────
local function enableDesync()
    desyncEnabled = true
    if visualPart then visualPart.Transparency = 0 end
    if visualGui  then visualGui.Enabled = true end
    applyUnwalk()
    if not raknetHooked and raknet and raknet.add_send_hook then
        raknetHooked = true
        raknet.add_send_hook(function(packet)
            if not desyncEnabled then return end
            if packet.PacketId == 0x1B then
                local b = packet.AsBuffer
                buffer.writeu32(b, 1, 0xFFFFFFFF)
                packet:SetData(b)
            end
        end)
    end
end

local function disableDesync()
    desyncEnabled = false
    if visualPart then visualPart.Transparency = 1 end
    if visualGui  then visualGui.Enabled = false end
    removeUnwalk()
end

-- ── Character / Render loop ───────────────────────────────
LocalPlayer.CharacterAdded:Connect(function(char)
    local hrp = char:WaitForChild("HumanoidRootPart", 8)
    task.wait(0.1)
    if hrp then attachVisualizer(char) end
    task.wait(0.4)
    if desyncEnabled then applyUnwalk() else removeUnwalk() end
end)

task.spawn(function()
    repeat task.wait() until game:IsLoaded()
    local char = getChar()
    if char and char:FindFirstChild("HumanoidRootPart") then attachVisualizer(char) end

    RunService.RenderStepped:Connect(function()
        local hrp = getHRP()
        if not hrp then return end
        if not visualPart or not visualPart.Parent then attachVisualizer(hrp.Parent); return end
        if hrpAttachment and hrpAttachment.Parent ~= hrp then
            hrpAttachment:Destroy()
            hrpAttachment = Instance.new("Attachment")
            hrpAttachment.Parent = hrp
        end
        if not serverPos then serverPos = hrp.Position end
        visualPart.CFrame = CFrame.new(serverPos + Vector3.new(0, -1, 0))
        if visualText then
            visualText.Text = string.format("SERVER POS\n%.1f studs", (serverPos - hrp.Position).Magnitude)
        end
    end)
end)

-- ── Keybind listener ──────────────────────────────────────
UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == unwalkKey then
        if desyncEnabled then disableDesync() else enableDesync() end
    end
end)

-- ══════════════════════════════════════════════════════════
--   UI
-- ══════════════════════════════════════════════════════════
local function buildUI()

    -- Palette
    local BG     = Color3.fromRGB(11, 11, 17)
    local CARD   = Color3.fromRGB(19, 19, 29)
    local BORDER = Color3.fromRGB(30, 32, 52)
    local ACCENT = Color3.fromRGB(100, 152, 255)
    local GREEN  = Color3.fromRGB(48, 209, 115)
    local RED    = Color3.fromRGB(255, 75, 85)
    local TEXT   = Color3.fromRGB(218, 220, 238)
    local MUTED  = Color3.fromRGB(88, 92, 122)
    local WHITE  = Color3.new(1, 1, 1)

    local function new(cls, props, parent)
        local o = Instance.new(cls)
        for k, v in pairs(props) do o[k] = v end
        if parent then o.Parent = parent end
        return o
    end
    local function rnd(px, p) return new("UICorner",  {CornerRadius = UDim.new(0, px)}, p) end
    local function brd(col, p) return new("UIStroke", {Color = col, Thickness = 1},      p) end
    local function tw(o, t, pr) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), pr):Play() end

    -- ── ScreenGui ─────────────────────────────────────────
    local sg = new("ScreenGui", {Name="SharkyDesyncUI", ResetOnSpawn=false, ZIndexBehavior=Enum.ZIndexBehavior.Sibling}, CoreGui)

    -- ── Panel ─────────────────────────────────────────────
    local panel = new("Frame", {
        Name             = "Panel",
        Size             = UDim2.fromOffset(246, 210),
        Position         = UDim2.fromOffset(60, 90),
        BackgroundColor3 = BG,
        BorderSizePixel  = 0,
        Active           = true,
        ClipsDescendants = true,
    }, sg)
    rnd(12, panel)
    brd(BORDER, panel)

    -- accent top strip
    new("Frame", {Size=UDim2.new(1,0,0,2), BackgroundColor3=ACCENT, BorderSizePixel=0, ZIndex=6}, panel)

    -- ── Header ────────────────────────────────────────────
    local header = new("Frame", {
        Size=UDim2.new(1,0,0,46), Position=UDim2.fromOffset(0,2),
        BackgroundTransparency=1, BorderSizePixel=0
    }, panel)

    new("TextLabel", {
        Size=UDim2.new(1,-46,1,0), Position=UDim2.fromOffset(14,0),
        BackgroundTransparency=1, Text="Sharky>Lidor Desync",
        Font=Enum.Font.GothamBlack, TextSize=13,
        TextColor3=TEXT, TextXAlignment=Enum.TextXAlignment.Left, ZIndex=3,
    }, header)

    -- minimise btn
    local isMin = false
    local FULL_H, MIN_H = 210, 48
    local minBtn = new("TextButton", {
        Size=UDim2.fromOffset(22,22), Position=UDim2.new(1,-30,0.5,-11),
        BackgroundColor3=BORDER, Text="−",
        Font=Enum.Font.GothamBold, TextSize=14,
        TextColor3=MUTED, BorderSizePixel=0, ZIndex=4,
    }, header)
    rnd(6, minBtn)

    minBtn.MouseButton1Click:Connect(function()
        isMin = not isMin
        minBtn.Text = isMin and "+" or "−"
        tw(panel, 0.18, {Size = UDim2.fromOffset(246, isMin and MIN_H or FULL_H)})
    end)

    -- divider
    new("Frame", {
        Size=UDim2.new(1,-28,0,1), Position=UDim2.new(0,14,0,48),
        BackgroundColor3=BORDER, BorderSizePixel=0,
    }, panel)

    -- ── Drag ──────────────────────────────────────────────
    do
        local drag, ds, dp = false, nil, nil
        header.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then
                drag=true; ds=i.Position; dp=panel.Position
            end
        end)
        header.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then drag=false end
        end)
        UserInputService.InputChanged:Connect(function(i)
            if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
                local d = i.Position - ds
                panel.Position = UDim2.fromOffset(dp.X.Offset+d.X, dp.Y.Offset+d.Y)
            end
        end)
    end

    -- ── Body ──────────────────────────────────────────────
    local body = new("Frame", {
        Size=UDim2.new(1,0,1,-52), Position=UDim2.fromOffset(0,52),
        BackgroundTransparency=1, BorderSizePixel=0,
    }, panel)

    new("UIListLayout", {
        Padding=UDim.new(0,6), SortOrder=Enum.SortOrder.LayoutOrder,
        HorizontalAlignment=Enum.HorizontalAlignment.Center,
    }, body)

    new("UIPadding", {
        PaddingLeft=UDim.new(0,12), PaddingRight=UDim.new(0,12), PaddingTop=UDim.new(0,8),
    }, body)

    local function card(h, order)
        local f = new("Frame", {
            Size=UDim2.new(1,0,0,h), BackgroundColor3=CARD,
            BorderSizePixel=0, LayoutOrder=order,
        }, body)
        rnd(8, f)
        brd(BORDER, f)
        return f
    end

    -- ══ Card 1 — Desync toggle ════════════════════════════
    local c1 = card(56, 1)

    new("TextLabel", {
        Size=UDim2.new(1,-80,0,18), Position=UDim2.fromOffset(12,8),
        BackgroundTransparency=1, Text="Desync",
        Font=Enum.Font.GothamBold, TextSize=13,
        TextColor3=TEXT, TextXAlignment=Enum.TextXAlignment.Left,
    }, c1)

    local dot = new("Frame", {
        Size=UDim2.fromOffset(7,7), Position=UDim2.fromOffset(12,32),
        BackgroundColor3=RED, BorderSizePixel=0,
    }, c1)
    rnd(4, dot)

    local statTxt = new("TextLabel", {
        Size=UDim2.new(1,-90,0,14), Position=UDim2.fromOffset(24,30),
        BackgroundTransparency=1, Text="Disabled",
        Font=Enum.Font.Gotham, TextSize=11,
        TextColor3=MUTED, TextXAlignment=Enum.TextXAlignment.Left,
    }, c1)

    local pill = new("Frame", {
        Size=UDim2.fromOffset(42,22), Position=UDim2.new(1,-52,0.5,-11),
        BackgroundColor3=BORDER, BorderSizePixel=0,
    }, c1)
    rnd(11, pill)

    local knob = new("Frame", {
        Size=UDim2.fromOffset(16,16), Position=UDim2.fromOffset(3,3),
        BackgroundColor3=WHITE, BorderSizePixel=0,
    }, pill)
    rnd(8, knob)

    new("TextButton", {
        Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, Text="",
        ZIndex=3,
    }, c1).MouseButton1Click:Connect(function()
        if desyncEnabled then disableDesync() else enableDesync() end
    end)

    local function refreshToggle(on)
        tw(pill,    0.15, {BackgroundColor3 = on and GREEN or BORDER})
        tw(knob,    0.15, {Position = on and UDim2.fromOffset(23,3) or UDim2.fromOffset(3,3)})
        tw(dot,     0.15, {BackgroundColor3 = on and GREEN or RED})
        statTxt.Text       = on and "Active" or "Disabled"
        statTxt.TextColor3 = on and GREEN or MUTED
    end

    -- ══ Card 2 — Keybind ══════════════════════════════════
    local c2 = card(44, 2)

    new("TextLabel", {
        Size=UDim2.new(1,-80,1,0), Position=UDim2.fromOffset(12,0),
        BackgroundTransparency=1, Text="Keybind",
        Font=Enum.Font.GothamBold, TextSize=13,
        TextColor3=TEXT, TextXAlignment=Enum.TextXAlignment.Left,
    }, c2)

    local keyBtn = new("TextButton", {
        Size=UDim2.fromOffset(56,26), Position=UDim2.new(1,-64,0.5,-13),
        BackgroundColor3=BORDER, Text=unwalkKey.Name,
        Font=Enum.Font.GothamBold, TextSize=11,
        TextColor3=ACCENT, BorderSizePixel=0,
    }, c2)
    rnd(6, keyBtn)
    brd(BORDER, keyBtn)

    local listeningKey, keyConn = false, nil
    keyBtn.MouseButton1Click:Connect(function()
        if listeningKey then return end
        listeningKey=true; keyBtn.Text="..."; keyBtn.TextColor3=Color3.fromRGB(255,210,55)
        keyConn = UserInputService.InputBegan:Connect(function(input, gp)
            if gp then return end
            if input.KeyCode ~= Enum.KeyCode.Unknown then
                keyConn:Disconnect()
                unwalkKey=input.KeyCode; keyBtn.Text=input.KeyCode.Name
                keyBtn.TextColor3=ACCENT; listeningKey=false
            end
        end)
    end)

    -- ══ Card 3 — Server distance ══════════════════════════
    local c3 = card(34, 3)

    new("TextLabel", {
        Size=UDim2.new(0.5,0,1,0), Position=UDim2.fromOffset(12,0),
        BackgroundTransparency=1, Text="Server Dist",
        Font=Enum.Font.Gotham, TextSize=12,
        TextColor3=MUTED, TextXAlignment=Enum.TextXAlignment.Left,
    }, c3)

    local distLbl = new("TextLabel", {
        Size=UDim2.new(0.5,-12,1,0), Position=UDim2.new(0.5,0,0,0),
        BackgroundTransparency=1, Text="0.00 st",
        Font=Enum.Font.GothamBold, TextSize=12,
        TextColor3=ACCENT, TextXAlignment=Enum.TextXAlignment.Right,
    }, c3)

    -- ── Live update ───────────────────────────────────────
    RunService.RenderStepped:Connect(function()
        refreshToggle(desyncEnabled)
        local hrp = getHRP()
        if hrp and serverPos then
            local d = (serverPos - hrp.Position).Magnitude
            distLbl.Text       = string.format("%.2f st", d)
            distLbl.TextColor3 = (desyncEnabled and d > 0.5) and GREEN or MUTED
        end
    end)

end

buildUI()
print("[Sharky>Lidor Desync] Loaded — keybind: " .. unwalkKey.Name)
