--═══════════════════════════════════════════════════════════════
-- RJR Hub UI 链接适配脚本
-- 用法（两行合在一条里执行）：
--   getgenv().RJR_UI_URL = "UI库raw链接"
--   loadstring(game:HttpGet("本脚本raw链接"))()
--   不设置 RJR_UI_URL：直接执行原版脚本（原版 WindUI）
--═══════════════════════════════════════════════════════════════
-- v1.6

local ORIGINAL_URL = "https://rjr-loader.top/script/windui"

-- 重新执行前清理旧实例
pcall(function()
    if getgenv().__RJR_CLEANUP then getgenv().__RJR_CLEANUP() end
end)
pcall(function() getgenv().__RJR_HopQueued = nil end) -- 每次执行重新武装跳服注入
pcall(function()
    local parent = (type(gethui) == "function" and gethui()) or game:GetService("CoreGui")
    for _, n in ipairs({ "RJR_OpenButton", "RJR_CloseButton" }) do
        local c = parent:FindFirstChild(n)
        if c then c:Destroy() end
    end
end)

-- 下载原版脚本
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
        print("[RJR Hub] 加载失败")
        return
    end
end

-- 跳服自动重执行注入（原版/适配模式都生效）
do
    local HOP_URL = "https://raw.githubusercontent.com/Chilicly/MainScripts/refs/heads/main/RJRPVPHubUIChanger.lua"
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

--═══════════ 原版模式执行 ═══════════
local function RunOriginal(reason)
    print("[RJR Hub] " .. tostring(reason) .. "，使用原版 WindUI")
    local fn = loadstring(src, "RJR_Original")
    if not fn then
        print("[RJR Hub] 加载失败")
        return
    end
    pcall(fn)
end

--═══════════ 读取用户链接（唯一 UI 来源）═══════════
local UI_URL = (getgenv and getgenv().RJR_UI_URL) or nil
if type(UI_URL) ~= "string" or #UI_URL < 10 then
    RunOriginal("未设置 RJR_UI_URL")
    return
end

-- 只从用户的链接加载 UI 库（失败时打印真实原因）
local Preloaded
do
    local ok, body = pcall(function() return game:HttpGet(UI_URL) end)
    if not ok or type(body) ~= "string" or #body < 100 then
        print("[RJR Hub] UI 库下载失败: " .. tostring(body))
        RunOriginal("UI 库下载失败")
        return
    end
    local ok2, lib = pcall(function() return loadstring(body)() end)
    if not ok2 or type(lib) ~= "table" then
        print("[RJR Hub] UI 库编译失败，脚本返回: " .. tostring(ok2 and type(lib) or lib))
        RunOriginal("UI 库加载失败")
        return
    end
    Preloaded = lib
end

--═══════════ 按接口特征自动识别适配样式（不含任何内置库）═══════════
local STYLE
if type(Preloaded.CreateWindow) ~= "function" then
    RunOriginal("UI 库缺少 CreateWindow，无法适配")
    return
end

local f = {
    ToggleUI      = type(Preloaded.ToggleUI)      == "function",
    DestroyUI     = type(Preloaded.DestroyUI)     == "function",
    Toggle        = type(Preloaded.Toggle)       == "function", -- 部分库要 CreateWindow 后才定义
    IsMobile      = type(Preloaded.IsMobile)      == "boolean",
    Destroy       = type(Preloaded.Destroy)       == "function",
    SetTheme      = type(Preloaded.SetTheme)     == "function",
    Unload        = type(Preloaded.Unload)       == "function",
    SetVisibility = type(Preloaded.SetVisibility) == "function", -- Rayfield 型
    IsVisible     = type(Preloaded.IsVisible)    == "function",  -- Rayfield 型
}
print("[RJR Hub] 库接口检测:",
    "ToggleUI=" .. tostring(f.ToggleUI),
    "DestroyUI=" .. tostring(f.DestroyUI),
    "Toggle=" .. tostring(f.Toggle),
    "IsMobile=" .. tostring(f.IsMobile),
    "Destroy=" .. tostring(f.Destroy),
    "SetTheme=" .. tostring(f.SetTheme),
    "Unload=" .. tostring(f.Unload),
    "SetVisibility=" .. tostring(f.SetVisibility),
    "IsVisible=" .. tostring(f.IsVisible))

if f.ToggleUI and f.DestroyUI then
    STYLE = "A"                  -- ToggleUI / DestroyUI 型
elseif f.Destroy and (f.SetTheme or f.SetVisibility or f.IsVisible) then
    STYLE = "B"                  -- Destroy + SetTheme/SetVisibility/IsVisible 型
elseif f.IsMobile or f.Unload or f.Toggle then
    STYLE = "C"                  -- IsMobile / Unload 型（Toggle 可能是懒定义）
end

if not STYLE then
    RunOriginal("无法识别 UI 库接口")
    return
end

print("[RJR Hub] UI 库适配样式: " .. STYLE)
getgenv().RJR_UI_STYLE = STYLE
getgenv().RJR_UI_SOURCE = Preloaded

--═══════════ 适配模式：移除原版 WindUI 自加载行 ═══════════
do
    local plain = 'local WindUI = loadstring(game:HttpGet("https://rjr-loader.top/script/www"))()'
    local i = src:find(plain, 1, true)
    if i then
        src = src:sub(1, i - 1) .. src:sub(i + #plain)
    else
        src = src:gsub("local%s+WindUI%s*=%s*loadstring%s*%b()%s*%(%s*%)", "", 1)
    end
end

local HEADER = [=====[
local UserInputService = game:GetService("UserInputService")
local BACKEND_NAME = (getgenv and getgenv().RJR_UI_STYLE) or nil
local UI_SOURCE = (getgenv and getgenv().RJR_UI_SOURCE) or nil

local function ValExpose(w, objOrGetter, setter)
    local getter
    if type(objOrGetter) == "function" then
        getter = objOrGetter
    else
        local obj = objOrGetter
        getter = function()
            local ok, v = pcall(function() return obj.Value end)
            if ok then return v end
        end
        setter = function(v)
            pcall(function() obj:SetValue(v) end)
        end
    end
    return setmetatable(w, {
        __index = function(_, k)
            if k == "Value" and getter then return getter() end
        end,
        __newindex = function(_, k, v)
            if k == "Value" and setter then setter(v) end
        end,
    })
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

local BACKENDS = {}

-- 样式 A：ToggleUI / DestroyUI 型接口
BACKENDS.A = {
    Name = "A",
    HandlesKey = false,
}

function BACKENDS.A:Load(source)
    if type(source) ~= "table" then return false end
    self.lib = source
    return true
end

function BACKENDS.A:IsMobile()
    return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

function BACKENDS.A:CreateWindow(opts)
    pcall(function() getgenv().UIToggled = true end) -- 默认展开
    local lw
    pcall(function()
        lw = self.lib:CreateWindow({
            Title = opts.Title or "RJR Hub",
            Desc = "RJR Adapter",
        })
    end)
    if not lw then return nil end
    task.defer(function()
        pcall(function()
            if self.lib.ToggleUI and not getgenv().UIToggled then
                self.lib.ToggleUI()
            end
        end)
    end)
    local win = {}
    function win:AddTab(title)
        local lt
        pcall(function() lt = lw:AddTab(title) end)
        if not lt then return nil end
        local tab = {}
        function tab:AddLeftGroupbox(t2)
            local g
            pcall(function() g = lt:AddLeftGroupbox(t2) end)
            return g
        end
        function tab:AddRightGroupbox(t2)
            local g
            pcall(function() g = lt:AddRightGroupbox(t2) end)
            return g
        end
        function tab:ShowTab() end
        return tab
    end
    return win
end

function BACKENDS.A:Notify(data)
    pcall(function()
        self.lib:Notify({
            Title = data.Title or "",
            Description = data.Content or data.Desc or "",
            Duration = tonumber(data.Duration) or 5,
        }, true) -- bypass=true 强制显示
    end)
end

function BACKENDS.A:Toggle()
    pcall(function()
        if self.lib.ToggleUI then self.lib.ToggleUI() end
    end)
end

function BACKENDS.A:DestroyGui()
    pcall(function()
        if self.lib.DestroyUI then self.lib.DestroyUI() end
    end)
end

function BACKENDS.A:GetThemes()
    return { Dark = true, Midnight = true }
end

function BACKENDS.A:SetTheme(name)
    -- 此类库通过全局配色变量换色，未暴露运行时切换 API，跳过
end

-- 样式 B：Destroy / SetVisibility（Rayfield）等型接口
BACKENDS.B = {
    Name = "B",
    HandlesKey = true,
}

function BACKENDS.B:Load(source)
    if type(source) ~= "table" then return false end
    self.lib = source
    return true
end

function BACKENDS.B:IsMobile()
    return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

function BACKENDS.B:CreateWindow(opts)
    local keybind
    pcall(function() keybind = Enum.KeyCode[opts.ToggleKey or "G"] end)
    local rw
    pcall(function()
        rw = self.lib:CreateWindow({
            Name = opts.Title or "RJR Hub",
            LoadingTitle = opts.Title or "RJR Hub",
            LoadingSubtitle = "RJR Adapter",
            ConfigurationSaving = { Enabled = false },
            KeySystem = false,
            ToggleUIKeybind = (typeof(opts.ToggleKey) == "EnumItem" and opts.ToggleKey) or keybind or Enum.KeyCode.G,
        })
    end)
    if not rw then return nil end
    self._win = rw

    local function GroupHandle(tab)
        local g = {}
        function g:AddToggle(id, info)
            local el
            pcall(function()
                el = tab:CreateToggle({
                    Name = info.Text or "Toggle",
                    CurrentValue = info.Default and true or false,
                    Flag = id,
                    Callback = info.Callback,
                })
            end)
            local h = {}
            function h:SetValue(v)
                pcall(function()
                    if el and el.Set then el:Set(v and true or false) end
                end)
            end
            return ValExpose(h,
                function()
                    local ok, v = pcall(function() return el and el.CurrentValue end)
                    if ok and v ~= nil then return v end
                    local ok2, v2 = pcall(function()
                        local fl = self.lib.Flags and self.lib.Flags[id]
                        return fl and fl.CurrentValue
                    end)
                    return ok2 and v2 or nil
                end,
                function(v) h:SetValue(v) end)
        end

        function g:AddSlider(id, info)
            local el
            pcall(function()
                el = tab:CreateSlider({
                    Name = info.Text or "Slider",
                    Range = { info.Min or 0, info.Max or 100 },
                    Increment = 1,
                    CurrentValue = tonumber(info.Default) or info.Min or 0,
                    Flag = id,
                    Callback = info.Callback,
                })
            end)
            local h = {}
            function h:SetValue(v)
                pcall(function()
                    if el and el.Set then el:Set(v) end
                end)
            end
            return ValExpose(h,
                function()
                    local ok, v = pcall(function() return el and el.CurrentValue end)
                    return ok and v or nil
                end,
                function(v) h:SetValue(v) end)
        end

        function g:AddDropdown(id, info)
            local initial = {}
            do
                local d = info.Default
                if type(d) == "table" then
                    for _, x in ipairs(d) do
                        if type(x) == "string" then table.insert(initial, x) end
                    end
                elseif type(d) == "string" and d ~= "" then
                    table.insert(initial, d)
                end
            end
            local el
            pcall(function()
                el = tab:CreateDropdown({
                    Name = info.Text or "Dropdown",
                    Options = info.Values or {},
                    CurrentOption = initial,
                    MultipleOptions = info.Multi == true,
                    Flag = id,
                    Callback = function(opt)
                        local v = opt
                        if info.Multi ~= true and type(opt) == "table" then v = opt[1] end
                        if info.Callback then info.Callback(v) end
                    end,
                })
            end)
            local h = {}
            function h:SetValue(val)
                pcall(function()
                    if not el or not el.Set then return end
                    if info.Multi == true then
                        local arr = val
                        if type(arr) ~= "table" then arr = { arr } end
                        el:Set(arr)
                    else
                        if type(val) == "table" then val = val[1] end
                        el:Set(val)
                    end
                end)
            end
            function h:SetValues(arr)
                pcall(function()
                    if el and el.Refresh then el:Refresh(arr) end
                end)
            end
            return ValExpose(h,
                function()
                    local ok, v = pcall(function()
                        return el and (el.CurrentOption or el.CurrentValue)
                    end)
                    if ok and v ~= nil then
                        if info.Multi ~= true and type(v) == "table" then v = v[1] end
                        return v
                    end
                    return nil
                end,
                function(v) h:SetValue(v) end)
        end

        function g:AddButton(info)
            pcall(function()
                tab:CreateButton({
                    Name = info.Text or "Button",
                    Callback = info.Func,
                })
            end)
        end

        function g:AddInput(id, info)
            local el
            pcall(function()
                el = tab:CreateInput({
                    Name = info.Text or "Input",
                    PlaceholderText = info.Placeholder or "",
                    NumbersOnly = false,
                    TextRemove = "All",
                    CurrentValue = tostring(info.Default or ""),
                    Flag = id,
                    Callback = info.Callback,
                })
            end)
            local h = {}
            function h:SetValue(v)
                pcall(function()
                    if el and el.Set then el:Set(v) end
                end)
            end
            return ValExpose(h,
                function()
                    local ok, v = pcall(function() return el and el.CurrentValue end)
                    return ok and v or nil
                end,
                function(v) h:SetValue(v) end)
        end

        function g:AddLabel(text, wrap)
            local h = {}
            pcall(function()
                if tab.CreateLabel then tab:CreateLabel(text or "") end
            end)
            function h:AddColorPicker(id, info2)
                pcall(function()
                    tab:CreateColorPicker({
                        Name = text or "Color",
                        Color = info2.Default or Color3.new(1, 1, 1),
                        Flag = id,
                        Callback = info2.Callback,
                    })
                end)
            end
            function h:AddKeyPicker(id, info2)
                pcall(function()
                    tab:CreateKeybind({
                        Name = text or "Keybind",
                        CurrentKeybind = info2.Default or "G",
                        HoldToInteract = false,
                        Flag = id,
                        Callback = function(key)
                            if info2.ChangedCallback then info2.ChangedCallback(key) end
                        end,
                    })
                end)
            end
            return h
        end

        function g:AddDivider()
            pcall(function()
                if tab.CreateDivider then tab:CreateDivider() end
            end)
        end
        return g
    end

    local win = {}
    function win:AddTab(title)
        local rtab
        pcall(function() rtab = rw:CreateTab(title) end)
        if not rtab then return nil end
        local tab = {}
        function tab:AddLeftGroupbox(t2)
            pcall(function()
                if rtab.CreateSection then rtab:CreateSection(t2) end
            end)
            return GroupHandle(rtab)
        end
        function tab:ShowTab()
            pcall(function()
                if rtab.Select then rtab:Select() end
            end)
        end
        return tab
    end
    return win
end

function BACKENDS.B:Notify(data)
    pcall(function()
        self.lib:Notify({
            Title = data.Title or "",
            Content = data.Content or "",
            Duration = tonumber(data.Duration) or 5,
        })
    end)
end

function BACKENDS.B:Toggle()
    pcall(function()
        -- Rayfield 型：SetVisibility + IsVisible 取反切换
        if type(self.lib.SetVisibility) == "function" and type(self.lib.IsVisible) == "function" then
            return self.lib:SetVisibility(not self.lib:IsVisible())
        end
        if type(self.lib.Toggle) == "function" then return self.lib:Toggle() end
        if type(self.lib.ToggleUI) == "function" then return self.lib:ToggleUI() end
        if self._win and type(self._win.ToggleMinimize) == "function" then
            return self._win:ToggleMinimize()
        end
        if self._win and type(self._win.Minimize) == "function" then
            return self._win:Minimize()
        end
    end)
end

function BACKENDS.B:DestroyGui()
    pcall(function()
        if self.lib and self.lib.Destroy then self.lib:Destroy() end
    end)
end

function BACKENDS.B:GetThemes()
    return { Default = true, Dark = true, Light = true, Amethyst = true, Rose = true, Aqua = true, Nord = true }
end

function BACKENDS.B:SetTheme(name)
    pcall(function()
        if self.lib and self.lib.SetTheme then self.lib:SetTheme(name) end
    end)
end

-- 样式 C：IsMobile / Unload 型接口（Toggle 可能是懒定义）
BACKENDS.C = {
    Name = "C",
    HandlesKey = false,
}

function BACKENDS.C:Load(source)
    if type(source) ~= "table" then return false end
    pcall(function() source.NotifyOnError = false end)
    self.lib = source
    return true
end

function BACKENDS.C:IsMobile()
    return self.lib.IsMobile == true
end

function BACKENDS.C:CreateWindow(opts)
    local winSize = opts.Size or UDim2.fromOffset(580, 550)
    if self.lib.IsMobile then winSize = UDim2.fromOffset(0, 0) end
    local lw
    pcall(function()
        lw = self.lib:CreateWindow({
            Title = opts.Title or "RJR Hub",
            Size = winSize,
            AutoShow = true,
            Center = true,
        })
    end)
    if not lw then return nil end
    local win = {}
    function win:AddTab(title)
        local lt
        pcall(function() lt = lw:AddTab(title) end)
        if not lt then return nil end
        local tab = {}
        function tab:AddLeftGroupbox(t2)
            local g
            pcall(function() g = lt:AddLeftGroupbox(t2) end)
            return g
        end
        function tab:ShowTab()
            pcall(function() lt:ShowTab() end)
        end
        return tab
    end
    return win
end

function BACKENDS.C:Notify(data)
    pcall(function()
        self.lib:Notify({
            Title = (data.Title and data.Title ~= "") and data.Title or nil,
            Description = data.Content,
            Time = tonumber(data.Duration) or 5,
        })
    end)
end

function BACKENDS.C:Toggle()
    pcall(function() self.lib:Toggle() end)
end

function BACKENDS.C:DestroyGui()
    pcall(function()
        if self.lib.Unload then
            self.lib:Unload() -- 优先用官方卸载（断开信号连接）
        elseif self.lib.ScreenGui then
            self.lib.ScreenGui:Destroy()
        end
    end)
end

function BACKENDS.C:GetThemes()
    -- 未接入主题插件，不提供运行时换肤
    return {}
end

function BACKENDS.C:SetTheme(name) end

local Backend = BACKENDS[BACKEND_NAME]
if not Backend then
    print("[RJR Hub] 加载失败: 未知样式 " .. tostring(BACKEND_NAME))
    return
end

if not Backend:Load(UI_SOURCE) then
    print("[RJR Hub] 加载失败: 样式 " .. tostring(BACKEND_NAME))
    return
end

pcall(function()
    getgenv().__RJR_CLEANUP = function()
        pcall(function() Backend:DestroyGui() end)
        pcall(function()
            local parent = (type(gethui) == "function" and gethui()) or game:GetService("CoreGui")
            for _, n in ipairs({ "RJR_OpenButton", "RJR_CloseButton" }) do
                local c = parent:FindFirstChild(n)
                if c then c:Destroy() end
            end
        end)
    end
end)

local __UI_TOTAL = 0
local WindUI = { _Theme = "Dark", _ToggleKey = "G" }

function WindUI:GetThemes()
    if Backend and Backend.GetThemes then return Backend:GetThemes() end
    return { Dark = true }
end

function WindUI:GetCurrentTheme()
    return WindUI._Theme
end

function WindUI:SetTheme(name)
    WindUI._Theme = tostring(name)
    if Backend and Backend.SetTheme then Backend:SetTheme(name) end
end

function WindUI:Notify(data)
    data = data or {}
    local title = tostring(data.Title or "")
    local body = tostring(data.Content or data.Description or data.Desc or "")
    if Backend then
        Backend:Notify({
            Title = title,
            Content = body,
            Duration = tonumber(data.Duration) or 5,
        })
    end
end

function WindUI:CreateWindow(options)
    options = options or {}
    if typeof(options.ToggleKey) == "EnumItem" then
        WindUI._ToggleKey = options.ToggleKey.Name
    elseif type(options.ToggleKey) == "string" then
        WindUI._ToggleKey = options.ToggleKey
    end

    if not Backend then return DeadContainer() end

    local winH = Backend:CreateWindow({
        Title = options.Title or "RJR Hub",
        ToggleKey = WindUI._ToggleKey,
    })
    if not winH then return DeadContainer() end

    local __Tabs, __TabCount = {}, 0

    local function AttachContainer(target, Group, tabH)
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
                    Min = mn,
                    Max = mx,
                    Default = def,
                    Rounding = 0,
                    Callback = function(val)
                        if type(info.Callback) == "function" then info.Callback(val) end
                    end,
                })
            end)
            local w = { SetValue = function(x) pcall(function() sl:SetValue(x) end) end }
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
                pcall(function()
                    if dd then dd:SetValue(val) end
                end)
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
            local sub = tabH:AddLeftGroupbox("[ " .. tostring(info.Title or "") .. " ]")
            if not sub then return DeadContainer() end
            local s = {}
            AttachContainer(s, sub, tabH)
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

    function Window:Notify(data)
        WindUI:Notify(data)
    end

    function Window:SetToggleKey(key)
        if typeof(key) == "EnumItem" then
            WindUI._ToggleKey = key.Name
        elseif type(key) == "string" then
            WindUI._ToggleKey = key
        end
    end

    function Window:SetTheme(name)
        WindUI:SetTheme(name)
    end

    function Window:SelectTab(arg)
        local t = (type(arg) == "number") and __Tabs[arg] or arg
        if t and t.tabH then t.tabH:ShowTab() end
    end

    function Window:Tab(options)
        options = options or {}
        __TabCount += 1
        local title = options.Title or ("Tab" .. __TabCount)
        local tabH = winH:AddTab(title)
        if not tabH then return DeadContainer() end
        local Group = tabH:AddLeftGroupbox(title)
        if not Group then return DeadContainer() end
        local Tab = { tabH = tabH, Index = __TabCount }
        __Tabs[__TabCount] = Tab
        AttachContainer(Tab, Group, tabH)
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
                    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                        dragging, moved = true, false
                        start = Vector2.new(i.Position.X, i.Position.Y)
                        basePos = btn.Position
                    end
                end)
                UserInputService.InputChanged:Connect(function(i)
                    if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                        local d = Vector2.new(i.Position.X, i.Position.Y) - start
                        if d.Magnitude > 8 then moved = true end
                        btn.Position = UDim2.new(0, basePos.X.Offset + d.X, 0, basePos.Y.Offset + d.Y)
                    end
                end)
                UserInputService.InputEnded:Connect(function(i)
                    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                        dragging = false
                    end
                end)
                btn.MouseButton1Click:Connect(function()
                    if not moved then
                        pcall(function()
                            if Backend then Backend:Toggle() end
                        end)
                    end
                end)
            end
            MakeDraggable(b)
            x.MouseButton1Click:Connect(function()
                pcall(function()
                    if Backend then Backend:Toggle() end
                end)
            end)
        end)
    end)

    UserInputService.InputBegan:Connect(function(input, gp)
        if gp then return end
        if not (Backend and Backend.HandlesKey) then
            if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode.Name == WindUI._ToggleKey then
                pcall(function()
                    if Backend then Backend:Toggle() end
                end)
            end
        end
    end)
end

print("[RJR Hub] 加载完成 | 样式 " .. tostring(BACKEND_NAME))
]=====]

src = HEADER .. "\n" .. src
local fn = loadstring(src, "RJR_Original")
if not fn then
    print("[RJR Hub] 加载失败")
    return
end
pcall(fn)
