local ORIGINAL_URL = "https://rjr-loader.top/script/windui"
local REPO = "https://raw.githubusercontent.com/huoadf/LinoriaLib/main/"

pcall(function()
    local g = getgenv and getgenv().__RJR_LINORIA_GUI
    if g and g.Parent then g:Destroy() end
end)
pcall(function()
    local parent = (type(gethui) == "function" and gethui()) or game:GetService("CoreGui")
    for _, n in ipairs({ "RJR_OpenButton", "RJR_CloseButton" }) do
        local c = parent:FindFirstChild(n)
        if c then c:Destroy() end
    end
end)

local src
do
    local ok, r
    for attempt = 1, 2 do
        ok, r = pcall(function() return game:HttpGet(ORIGINAL_URL) end)
        if ok and type(r) == "string" and #r > 1000 then break end
        task.wait(1)
    end
    if ok and type(r) == "string" and #r > 1000 then
        src = r
    else
        return
    end
end

do
    local plain = 'local WindUI = loadstring(game:HttpGet("https://rjr-loader.top/script/www"))()'
    local i = src:find(plain, 1, true)
    if i then
        src = src:sub(1, i - 1) .. src:sub(i + #plain)
    else
        src = src:gsub("local%s+WindUI%s*=%s*loadstring%s*%b()%s*%(%s*%)", "", 1)
    end
end

do
    local HOP_URL = "https://raw.githubusercontent.com/Chilicly/MainScripts/refs/heads/main/RJRPVPLinoriaLibrary.lua"
    local A = 'if _G.AutoExecuteHop ~= true then return false end'
    local i = src:find(A, 1, true)
    if i then
        local loader = 'loadstring(game:HttpGet(' .. string.format("%q", HOP_URL) .. '))()'
        local B = 'do '
            .. 'local g = (getgenv and getgenv()) or _G; '
            .. 'if not g.__RJR_HopQueued then '
            .. 'local q = (syn and syn.queue_on_teleport) or queue_on_teleport or queueonteleport or (fluxus and fluxus.queue_on_teleport); '
            .. 'if q then g.__RJR_HopQueued = pcall(q, ' .. string.format("%q", loader) .. ') end '
            .. 'end; '
            .. 'return false '
            .. 'end'
        src = src:sub(1, i - 1) .. B .. src:sub(i + #A)
        print("[RJR Hub] 跳服自动重执行已加载")
    end
end

local HEADER = [=====[
local UserInputService = game:GetService("UserInputService")
local LinoriaLib = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/huoadf/LinoriaLib/main/Library.lua"))()
LinoriaLib.NotifyOnError = false
pcall(function()
    getgenv().__RJR_LINORIA_GUI = LinoriaLib.ScreenGui
end)

local ThemeManager
do
    local ok, tm = pcall(function()
        local lib = loadstring(game:HttpGet(
            "https://raw.githubusercontent.com/huoadf/LinoriaLib/main/addons/ThemeManager.lua"))()
        lib:SetLibrary(LinoriaLib)
        return lib
    end)
    if ok then ThemeManager = tm end
end

local __UI_TOTAL = 0

local WindUI = { _Theme = "Dark", _ToggleKey = "G" }

function WindUI:GetThemes()
    local t = { Dark = true, Midnight = true }
    if ThemeManager then
        for name in pairs(ThemeManager.BuiltInThemes) do t[name] = true end
    end
    return t
end

function WindUI:GetCurrentTheme() return WindUI._Theme end

function WindUI:SetTheme(name)
    WindUI._Theme = tostring(name)
    if ThemeManager then
        pcall(function()
            local alias = ({ Dark = "Default", Midnight = "Tokyo Night" })[name] or name
            for key in pairs(ThemeManager.BuiltInThemes) do
                if key:lower() == tostring(alias):lower() then
                    ThemeManager:ApplyTheme(key)
                end
            end
        end)
    end
end

function WindUI:Notify(data)
    data = data or {}
    local title = tostring(data.Title or "")
    local body = tostring(data.Content or data.Description or data.Desc or "")
    pcall(function()
        LinoriaLib:Notify({
            Title = title ~= "" and title or nil,
            Description = body,
            Time = tonumber(data.Duration) or 5,
        })
    end)
end

local function DeadContainer()
    local mk
    mk = function()
        local t = {}
        setmetatable(t, {
            __index = function()
                return function()
                    return setmetatable({ UIElements = {} }, {
                        __index = function() return mk end,
                    })
                end
            end,
        })
        return t
    end
    return mk()
end

local function ValExpose(w, obj)
    return setmetatable(w, {
        __index = function(_, k)
            if k == "Value" and obj then return obj.Value end
        end,
        __newindex = function(_, k, v)
            if k == "Value" and obj then pcall(function() obj:SetValue(v) end) end
        end,
    })
end

function WindUI:CreateWindow(options)
    options = options or {}
    if typeof(options.ToggleKey) == "EnumItem" then
        WindUI._ToggleKey = options.ToggleKey.Name
    end
    local winSize = options.Size or UDim2.fromOffset(580, 550)
    if LinoriaLib.IsMobile then winSize = UDim2.fromOffset(0, 0) end

    local LibWindow
    pcall(function()
        LibWindow = LinoriaLib:CreateWindow({
            Title = options.Title or "RJR Hub",
            Size = winSize,
            AutoShow = true,
            Center = true,
        })
    end)
    if not LibWindow then return DeadContainer() end

    local __Tabs, __TabCount = {}, 0

    local function AttachContainer(target, Group, LibTab)

        function target:Toggle(info)
            info = info or {}
            local tog
            pcall(function()
                __UI_TOTAL += 1
                tog = Group:AddToggle("RJR_" .. __UI_TOTAL, {
                    Text = info.Title or "Toggle",
                    Default = info.Value and true or false,
                    Callback = function(v)
                        if type(info.Callback) == "function" then info.Callback(v) end
                    end,
                })
            end)
            local w = {}
            function w:SetValue(v2)
                pcall(function() tog:SetValue(v2 and true or false) end)
            end
            w.Set = w.SetValue
            function w:Unlock() end
            return ValExpose(w, tog)
        end

        function target:Slider(info)
            info = info or {}
            local v = info.Value or {}
            local mn = tonumber(v.Min) or 0
            local mx = tonumber(v.Max) or 100
            if mx < mn then mn, mx = mx, mn end
            local def = math.clamp(tonumber(v.Default) or mn, mn, mx)
            local sl
            pcall(function()
                __UI_TOTAL += 1
                sl = Group:AddSlider("RJR_" .. __UI_TOTAL, {
                    Text = info.Title or "Slider",
                    Min = mn, Max = mx, Default = def, Rounding = 0,
                    Callback = function(val)
                        if type(info.Callback) == "function" then info.Callback(val) end
                    end,
                })
            end)
            local w = {
                SetValue = function(x)
                    pcall(function() sl:SetValue(x) end)
                end
            }
            return ValExpose(w, sl)
        end

        function target:Dropdown(info)
            info = info or {}
            local isMulti = info.Multi == true
            local defVal = info.Value
            if defVal == "" then defVal = nil end
            if isMulti then
                if type(defVal) == "table" then
                    local arr = {}
                    for _, x in ipairs(defVal) do
                        if type(x) == "string" then
                            table.insert(arr, x)
                        elseif type(x) == "table" then
                            for name, on in pairs(x) do
                                if on then table.insert(arr, name) end
                            end
                        end
                    end
                    defVal = arr
                elseif type(defVal) == "string" and defVal ~= "" then
                    defVal = { defVal }
                else
                    defVal = nil
                end
            end
            local values = info.Values or {}
            if #values == 0 then values = { "无选项" } end
            local dd
            pcall(function()
                __UI_TOTAL += 1
                dd = Group:AddDropdown("RJR_" .. __UI_TOTAL, {
                    Values = values,
                    Default = defVal,
                    Multi = isMulti,
                    Text = info.Title or "Dropdown",
                    AllowNull = (defVal == nil),
                    Callback = function(val)
                        if type(info.Callback) == "function" then info.Callback(val) end
                    end,
                })
            end)
            local w = {}
            function w:SetValue(val)
                pcall(function() if dd then dd:SetValue(val) end end)
            end
            function w:Refresh(newValues, clearSel)
                pcall(function()
                    if not dd then return end
                    if newValues and #newValues > 0 then dd:SetValues(newValues) end
                    if clearSel then dd:SetValue(nil) end
                end)
            end
            return ValExpose(w, dd)
        end

        function target:Button(info)
            info = info or {}
            pcall(function()
                Group:AddButton({
                    Text = info.Title or "Button",
                    Func = function()
                        if type(info.Callback) == "function" then info.Callback() end
                    end,
                })
            end)
        end

        function target:Input(info)
            info = info or {}
            local tb
            pcall(function()
                __UI_TOTAL += 1
                tb = Group:AddInput("RJR_" .. __UI_TOTAL, {
                    Default = tostring(info.Value or ""),
                    Text = info.Title or "Input",
                    Placeholder = info.Placeholder,
                    Finished = false,
                    ClearTextOnFocus = false,
                    Callback = function(txt)
                        if type(info.Callback) == "function" then info.Callback(txt) end
                    end,
                })
            end)
            return ValExpose({}, tb)
        end

        function target:Colorpicker(info)
            info = info or {}
            pcall(function()
                local lb = Group:AddLabel(info.Title or "Color")
                __UI_TOTAL += 1
                lb:AddColorPicker("RJR_" .. __UI_TOTAL, {
                    Default = info.Default or Color3.new(1, 1, 1),
                    Transparency = info.Transparency or 0,
                    Callback = function(c)
                        if type(info.Callback) == "function" then info.Callback(c) end
                    end,
                })
            end)
            return {}
        end

        function target:Keybind(info)
            info = info or {}
            pcall(function()
                local lb = Group:AddLabel(info.Title or info.Desc or "Keybind")
                __UI_TOTAL += 1
                lb:AddKeyPicker("RJR_" .. __UI_TOTAL, {
                    Default = tostring(info.Value or "G"),
                    Mode = "Toggle",
                    Callback = function() end,
                    ChangedCallback = function(newKey)
                        local name = (typeof(newKey) == "EnumItem") and newKey.Name or tostring(newKey)
                        if type(info.Callback) == "function" then info.Callback(name) end
                    end,
                })
            end)
            return {}
        end

        function target:Divider()
            pcall(function() Group:AddDivider() end)
        end

        function target:Section(info)
            info = info or {}
            local sub
            pcall(function()
                sub = LibTab:AddLeftGroupbox("[ " .. tostring(info.Title or "") .. " ]")
            end)
            if not sub then return DeadContainer() end
            local s = {}
            AttachContainer(s, sub, LibTab)
            return s
        end

        function target:Paragraph(info)
            info = info or {}
            pcall(function()
                local title = tostring(info.Title or "")
                local desc = tostring(info.Desc or info.Description or "")
                Group:AddLabel((desc ~= "") and (title .. "\n" .. desc) or title, true)
                for _, btn in ipairs(info.Buttons or {}) do
                    Group:AddButton({
                        Text = btn.Title or "Button",
                        Func = function()
                            if type(btn.Callback) == "function" then btn.Callback() end
                        end,
                    })
                end
            end)
            return { UIElements = {} }
        end

        return target
    end

    local Window = {}

    function Window:Notify(data) WindUI:Notify(data) end

    function Window:SetToggleKey(key)
        if typeof(key) == "EnumItem" then WindUI._ToggleKey = key.Name
        elseif type(key) == "string" then WindUI._ToggleKey = key end
    end

    function Window:SetTheme(name) WindUI:SetTheme(name) end

    function Window:SelectTab(arg)
        local t = (type(arg) == "number") and __Tabs[arg] or arg
        if t and t.LibTab then pcall(function() t.LibTab:ShowTab() end) end
    end

    function Window:Tab(options)
        options = options or {}
        __TabCount += 1
        local title = options.Title or ("Tab" .. __TabCount)
        local LibTab, Group
        pcall(function()
            LibTab = LibWindow:AddTab(title)
            Group = LibTab:AddLeftGroupbox(title)
        end)
        if not LibTab or not Group then return DeadContainer() end
        local Tab = { LibTab = LibTab, Index = __TabCount }
        __Tabs[__TabCount] = Tab
        AttachContainer(Tab, Group, LibTab)
        return Tab
    end

    return Window
end

do
    task.spawn(function()
        local parent
        pcall(function()
            if type(gethui) == "function" then parent = gethui() end
        end)
        if not parent then parent = game:GetService("CoreGui") end
        pcall(function()
            local b = Instance.new("TextButton")
            b.Name = "RJR_OpenButton"; b.Size = UDim2.new(0, 56, 0, 56)
            b.Position = UDim2.new(0, 24, 0.5, -40)
            b.BackgroundColor3 = Color3.fromRGB(255, 68, 68)
            b.Text = "RJR"; b.TextColor3 = Color3.new(1, 1, 1)
            b.Font = Enum.Font.GothamBold; b.TextSize = 16; b.BorderSizePixel = 0
            b.Parent = parent
            local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = b

            local x = Instance.new("TextButton")
            x.Name = "RJR_CloseButton"; x.Size = UDim2.new(0, 56, 0, 34)
            x.Position = UDim2.new(0, 24, 0.5, 22)
            x.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
            x.Text = "✕ 关闭"; x.TextColor3 = Color3.new(1, 1, 1)
            x.Font = Enum.Font.GothamBold; x.TextSize = 13; x.BorderSizePixel = 0
            x.Parent = parent
            local c2 = Instance.new("UICorner"); c2.CornerRadius = UDim.new(0, 8); c2.Parent = x

            local function MakeDraggable(btn)
                local dragging, start, basePos, moved = false, nil, nil, false
                btn.InputBegan:Connect(function(i)
                    if i.UserInputType == Enum.UserInputType.MouseButton1
                        or i.UserInputType == Enum.UserInputType.Touch then
                        dragging, moved = true, false
                        start = Vector2.new(i.Position.X, i.Position.Y)
                        basePos = btn.Position
                    end
                end)
                UserInputService.InputChanged:Connect(function(i)
                    if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
                        or i.UserInputType == Enum.UserInputType.Touch) then
                        local d = Vector2.new(i.Position.X, i.Position.Y) - start
                        if d.Magnitude > 8 then moved = true end
                        btn.Position = UDim2.new(0, basePos.X.Offset + d.X, 0, basePos.Y.Offset + d.Y)
                    end
                end)
                UserInputService.InputEnded:Connect(function(i)
                    if i.UserInputType == Enum.UserInputType.MouseButton1
                        or i.UserInputType == Enum.UserInputType.Touch then
                        dragging = false
                    end
                end)
                btn.MouseButton1Click:Connect(function()
                    if not moved then pcall(function() LinoriaLib:Toggle() end) end
                end)
            end
            MakeDraggable(b)
            x.MouseButton1Click:Connect(function()
                pcall(function() LinoriaLib:Toggle() end)
            end)
        end)
    end)

    UserInputService.InputBegan:Connect(function(input, gp)
        if gp then return end
        if input.UserInputType == Enum.UserInputType.Keyboard
            and input.KeyCode.Name == WindUI._ToggleKey then
            pcall(function() LinoriaLib:Toggle() end)
        end
    end)
end
]=====]

src = HEADER .. "\n" .. src

local fn = loadstring(src, "RJR_Original")
if not fn then return end
pcall(fn)

print("[RJR Hub] 加载完成")
