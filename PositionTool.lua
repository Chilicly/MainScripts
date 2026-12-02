--═══ 位置工具 v10.1：存档=注入器workspace/PosTool文件夹 ═══
--═══ default.json=自动存主档 / 打印另存也进文件夹 / 脏标记不乱闪 ═══
--═══ + 闪烁 + 绿色状态 + 对称UI + 最小化 + 飞行失败解锁 ═══
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

--═══ 配色 ═══
local C_BG    = Color3.new(0, 0, 0)
local C_BTN   = Color3.fromRGB(45, 45, 45)
local C_ON    = Color3.fromRGB(50, 160, 90)
local C_BOX   = Color3.fromRGB(35, 35, 35)
local C_TEXT  = Color3.new(1, 1, 1)
local RADIUS  = 10

local NAME_MAX = 24

local FLASH_DUR = 1.0
local FLASH_TIMES = 3

--═══ 存档路径（注入器 workspace 下的文件夹）═══
-- 注入器workspace/PosTool/default.json = 默认主档
-- 注入器workspace/PosTool/存名_时间戳.json = 打印另存快照
local FOLDER = "PosTool"
local CAN_FILE = (writefile ~= nil and readfile ~= nil)

local function ensureFolder()
    if not CAN_FILE then return end
    local exists = false
    if isfolder then
        local ok, r = pcall(isfolder, FOLDER)
        if ok then exists = r end
    end
    if not exists and makefolder then
        pcall(makefolder, FOLDER)
    end
end

local records = {}
local dirty = false
local locked = false
local STEP = 1
local TURN = 15
local LADDER = {0.1, 0.5, 1, 2, 3, 5}
local LMIN, LMAX = LADDER[1], LADDER[#LADDER]

local PICK_SPEED = 60
local PICK_LIFT = 0
local BACKOFF = 0

local pickMode = false
local alignMode = false
local topMode = false
local edgeMode = false
local autoSave = true
local flying = false
local touchStart, touchPos

local activeTween = nil
local flightLockTouched = false

local lockBtn, recBtn, stepBox, pickBtn, alignBtn, topBtn, edgeBtn, autoBtn
local STORE_NAME = "default"     -- 默认存档名：PosTool/default.json

local function getRoot()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function fmt(n)
    local s = string.format("%.2f", n)
    if s:find("%.") then s = s:gsub("0+$", ""):gsub("%.$", "") end
    return s
end

--═══ 文件路径：全部走 PosTool/ 文件夹 ═══
local function filePath(name)
    return FOLDER .. "/" .. name .. ".json"
end

local function mainFile()
    return filePath(STORE_NAME)
end

local function hasFile(path)
    if isfile then
        local ok, r = pcall(isfile, path)
        if ok then return r end
    end
    local ok, r = pcall(readfile, path)
    return ok and type(r) == "string"
end

-- 写入可视化：「自动存」按钮短暂变「已存」——只在真的写了文件时出现
local saveFlashBusy = false
local function saveFlash()
    if not autoBtn or saveFlashBusy then return end
    saveFlashBusy = true
    task.spawn(function()
        autoBtn.Text = "已存"
        task.wait(0.5)
        autoBtn.Text = "自动存"
        saveFlashBusy = false
    end)
end

-- 写主档：只在数据真的变了(dirty)时才写 → 不记录绝不闪
local function saveNow()
    if not CAN_FILE or not dirty then return end
    ensureFolder()
    local ok = pcall(function()
        writefile(mainFile(), HttpService:JSONEncode(records))
    end)
    if ok then
        dirty = false
        saveFlash()
    end
end

local function commit()
    if autoSave then saveNow() end
end

-- 打印 = 另存快照到 PosTool/ 文件夹（不动主档）+ 打印 + 剪贴板
local function saveAs()
    saveNow()   -- 顺手把主档也保一下，保证快照和主档一致
    if #records == 0 then
        print("[PosTool] 没有记录，无法另存")
        return
    end
    ensureFolder()
    local okd, stamp = pcall(os.date, "%m%d_%H%M%S")
    if not okd or type(stamp) ~= "string" then stamp = tostring(math.floor(os.clock())) end
    local snapFile = filePath(STORE_NAME .. "_" .. stamp)
    local ok = pcall(function()
        writefile(snapFile, HttpService:JSONEncode(records))
    end)
    if ok then
        print("[PosTool] 已另存快照: " .. snapFile .. "（主档不受影响）")
        print("[PosTool] 恢复方法：存名框输入 " .. STORE_NAME .. "_" .. stamp .. " → 点读取")
    else
        print("[PosTool] 另存失败")
    end
    print("===== 全部记录 " .. #records .. " 条 =====")
    local all = table.concat(records, "\n")
    print(all)
    if setclipboard then pcall(setclipboard, all) end
end

-- 读档：传入文件名（不含文件夹前缀）
local function loadNamed(name)
    if not CAN_FILE then return false end
    local p = filePath(name)
    if not hasFile(p) then return false end
    local ok, data = pcall(function()
        return HttpService:JSONDecode(readfile(p))
    end)
    if ok and type(data) == "table" then
        records = {}
        for _, line in ipairs(data) do
            table.insert(records, tostring(line))
        end
        dirty = false
        syncRecBtn()
        return true
    end
    return false
end

--═══ 基础 ═══
local function syncLockBtn()
    if lockBtn then
        lockBtn.BackgroundColor3 = locked and C_ON or C_BTN
    end
end

function syncRecBtn()
    if recBtn then recBtn.Text = "记录(" .. #records .. ")" end
end

local function syncStepBox()
    if stepBox then stepBox.Text = fmt(STEP) end
end

local function syncModeBtns()
    if pickBtn then
        pickBtn.BackgroundColor3 = pickMode and C_ON or C_BTN
    end
    if alignBtn then
        alignBtn.BackgroundColor3 = alignMode and C_ON or C_BTN
    end
    if topBtn then
        topBtn.BackgroundColor3 = topMode and C_ON or C_BTN
    end
    if edgeBtn then
        edgeBtn.BackgroundColor3 = edgeMode and C_ON or C_BTN
    end
    if autoBtn then
        autoBtn.BackgroundColor3 = autoSave and C_ON or C_BTN
    end
end

local function record()
    local r = getRoot()
    if not r then return end
    local cf = r.CFrame
    local p = cf.Position
    local rx, ry, rz = cf:ToOrientation()
    records[#records + 1] = string.format(
        '{ pos = Vector3.new(%.2f, %.2f, %.2f), face = { %.2f, %.2f, %.2f } },',
        p.X, p.Y, p.Z, math.deg(rx), math.deg(ry), math.deg(rz))
    syncRecBtn()
    dirty = true
    commit()
end

local function deleteLast()
    if #records > 0 then
        table.remove(records)
        syncRecBtn()
        dirty = true
        commit()
    end
end

local function clearAll()
    records = {}
    syncRecBtn()
    dirty = true
    commit()
end

local function toggleLock()
    local r = getRoot()
    if not r then return end
    locked = not locked
    r.Anchored = locked
    if flying then
        flightLockTouched = true
        if activeTween then
            pcall(function() activeTween:Cancel() end)
        end
    end
    syncLockBtn()
end

local function ensureLock(r)
    if not locked then
        locked = true
        r.Anchored = true
        syncLockBtn()
    end
end

--═══ 动作执行器：到达保持锁定，未到达恢复起飞前状态 ═══
local function runMotion(buildTween, dur)
    local r = getRoot()
    if not r then return false end
    local wasLocked = locked
    flightLockTouched = false
    locked = true
    r.Anchored = true
    syncLockBtn()

    local tw = buildTween()
    activeTween = tw
    tw:Play()

    local settled = false
    task.delay(dur + 2, function()
        if not settled and tw.PlaybackState ~= Enum.PlaybackState.Completed then
            pcall(function() tw:Cancel() end)
        end
    end)

    pcall(function() tw.Completed:Wait() end)
    settled = true
    activeTween = nil

    local reached = (tw.PlaybackState == Enum.PlaybackState.Completed) and (r.Parent ~= nil)
    if reached then
        locked = true
        if r.Parent then r.Anchored = true end
    else
        if not flightLockTouched then
            locked = wasLocked
        end
        if r.Parent then r.Anchored = locked end
    end
    syncLockBtn()
    return reached
end

local function nudge(f, rt, up)
    local r = getRoot()
    if not r then return end
    ensureLock(r)
    local look = r.CFrame.LookVector
    local flat = Vector3.new(look.X, 0, look.Z)
    flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
    local rv = r.CFrame.RightVector
    local flatR = Vector3.new(rv.X, 0, rv.Z)
    flatR = flatR.Magnitude > 0.01 and flatR.Unit or Vector3.new(1, 0, 0)
    r.CFrame = r.CFrame + flat * (f * STEP) + flatR * (rt * STEP) + Vector3.new(0, up * STEP, 0)
end

local function turn(dir)
    local r = getRoot()
    if not r then return end
    ensureLock(r)
    r.CFrame = r.CFrame * CFrame.Angles(0, math.rad(dir * TURN), 0)
end

local function stepUp()
    for _, v in ipairs(LADDER) do
        if v > STEP + 1e-9 then STEP = v break end
    end
    syncStepBox()
end

local function stepDown()
    local prev
    for _, v in ipairs(LADDER) do
        if v < STEP - 1e-9 then prev = v end
    end
    if prev then STEP = prev end
    syncStepBox()
end

--═══ 命中目标解析 ═══
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function yawTo(fromPos, target)
    local d = target - fromPos
    return math.atan2(-d.X, -d.Z)
end

local function bboxOf(inst)
    if inst:IsA("Model") then
        local ok, cf, size = pcall(inst.GetBoundingBox, inst)
        if ok then return cf, size end
    elseif inst:IsA("BasePart") then
        return inst.CFrame, inst.Size
    end
    return nil, nil
end

local function meaningfulTop(inst)
    local cf, size = bboxOf(inst)
    if not cf then return inst, nil, nil end
    local cur = inst
    for _ = 1, 8 do
        if size.X > 200 or size.Z > 200 then break end
        local p = cur.Parent
        if not p or not p:IsA("Model") then break end
        local pcf, psize = bboxOf(p)
        if not pcf then break end
        if psize.X > size.X * 4 + 0.1
            or psize.Y > size.Y * 4 + 0.1
            or psize.Z > size.Z * 4 + 0.1 then
            break
        end
        cur, cf, size = p, pcf, psize
    end
    return cur, cf, size
end

local function resolveTarget(inst, hitPos)
    if inst:IsA("Terrain") then return nil, hitPos, nil end
    local start = inst
    if inst.Transparency >= 0.95 then
        local m = inst:FindFirstAncestorOfClass("Model")
        if m then start = m end
    end
    local root, cf = meaningfulTop(start)
    if cf then return root, cf.Position, cf end
    return inst, hitPos, nil
end

local function topCenter(root, hitPos)
    if not root then return hitPos end
    local cf, size = bboxOf(root)
    if cf and size then
        return cf.Position + cf.UpVector * (size.Y / 2)
    end
    return hitPos
end

--═══ 选中闪烁 ═══
local flashToken = 0

local function flashTarget(root, hitPos)
    flashToken += 1
    local my = flashToken
    task.spawn(function()
        local obj, isHL
        if root and root.Parent then
            isHL = true
            obj = Instance.new("Highlight")
            obj.Adornee = root
            obj.FillTransparency = 0.25
            obj.OutlineTransparency = 0
            obj.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            obj.FillColor = Color3.new(1, 1, 1)
            obj.OutlineColor = Color3.new(1, 1, 1)
            obj.Parent = workspace
        else
            isHL = false
            obj = Instance.new("Part")
            obj.Shape = Enum.PartType.Ball
            obj.Material = Enum.Material.Neon
            obj.Size = Vector3.new(1.4, 1.4, 1.4)
            obj.CFrame = CFrame.new(hitPos)
            obj.Anchored = true
            obj.CanCollide = false
            obj.CanQuery = false
            obj.CanTouch = false
            obj.Color = Color3.new(1, 1, 1)
            obj.Parent = workspace
        end
        local half = FLASH_DUR / (FLASH_TIMES * 2)
        local white = false
        for _ = 1, FLASH_TIMES * 2 do
            if my ~= flashToken then break end
            if not obj.Parent then break end
            white = not white
            local col = white and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
            local props = isHL
                and { FillColor = col, OutlineColor = col }
                or  { Color = col }
            local tw = TweenService:Create(obj,
                TweenInfo.new(half, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), props)
            tw:Play()
            task.wait(half)
        end
        pcall(function() obj:Destroy() end)
    end)
end

local function edgeYaw(cf, curY)
    local flat = cf.LookVector
    local f = Vector3.new(flat.X, 0, flat.Z)
    if f.Magnitude < 0.01 then
        local rv = cf.RightVector
        f = Vector3.new(rv.X, 0, rv.Z)
        if f.Magnitude < 0.01 then return nil end
    end
    local base = math.atan2(-f.X, -f.Z)
    local best, bestDiff
    for i = 0, 3 do
        local cand = base + i * math.pi / 2
        local diff = math.abs((cand - curY + math.pi) % (2 * math.pi) - math.pi)
        if not bestDiff or diff < bestDiff then bestDiff = diff best = cand end
    end
    return best
end

local function standLift()
    local c = LP.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    local r = c and c:FindFirstChild("HumanoidRootPart")
    if hum and r then
        if hum.RigType == Enum.HumanoidRigType.R15 then
            return r.Size.Y / 2 + hum.HipHeight
        end
        return 3
    end
    return 3
end

local function alignTo(center, scf)
    local r = getRoot()
    if not r or flying then return end
    local _, curY = r.CFrame:ToOrientation()
    local ry
    if edgeMode and scf then
        ry = edgeYaw(scf, curY) or yawTo(r.Position, center)
    else
        local d = center - r.Position
        if Vector3.new(d.X, 0, d.Z).Magnitude < 0.01 then return end
        ry = yawTo(r.Position, center)
    end
    local target = CFrame.new(r.Position) * CFrame.Angles(0, ry, 0)
    local diff = math.abs((ry - curY + math.pi) % (2 * math.pi) - math.pi)
    local dur = math.clamp(diff / math.pi, 0.15, 0.6)
    flying = true
    runMotion(function()
        return TweenService:Create(r,
            TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { CFrame = target })
    end, dur)
    flying = false
end

local function flyToPoint(center, root, hitPos, scf, onTop)
    local r = getRoot()
    if not r or flying then return end
    local _, curY = r.CFrame:ToOrientation()
    local snapY = edgeMode and scf and edgeYaw(scf, curY) or nil
    local targetCF
    if onTop then
        local pos = topCenter(root, hitPos) + Vector3.new(0, standLift(), 0)
        if snapY then
            targetCF = CFrame.new(pos) * CFrame.Angles(0, snapY, 0)
        else
            targetCF = CFrame.new(pos) * (r.CFrame - r.CFrame.Position)
        end
    elseif BACKOFF > 0 then
        local toChar = r.Position - center
        local flat = Vector3.new(toChar.X, 0, toChar.Z)
        flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
        local pos = center + flat * BACKOFF
        pos = Vector3.new(pos.X, r.Position.Y, pos.Z)
        local ry = snapY or yawTo(pos, center)
        targetCF = CFrame.new(pos) * CFrame.Angles(0, ry, 0)
    else
        if snapY then
            targetCF = CFrame.new(center + Vector3.new(0, PICK_LIFT, 0)) * CFrame.Angles(0, snapY, 0)
        else
            targetCF = CFrame.new(center + Vector3.new(0, PICK_LIFT, 0)) * (r.CFrame - r.CFrame.Position)
        end
    end
    local dist = (targetCF.Position - r.Position).Magnitude
    local dur = math.max(dist / PICK_SPEED, 0.05)
    flying = true
    runMotion(function()
        return TweenService:Create(r,
            TweenInfo.new(dur, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
            { CFrame = targetCF })
    end, dur)
    flying = false
end

local function handlePick()
    if flying then return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local m = UIS:GetMouseLocation()
    local ray = cam:ViewportPointToRay(m.X, m.Y)
    rayParams.FilterDescendantsInstances = { LP.Character }
    local hit = workspace:Raycast(ray.Origin, ray.Direction * 10000, rayParams)
    if not hit then return end
    local root, center, scf = resolveTarget(hit.Instance, hit.Position)
    flashTarget(root, hit.Position)
    if pickMode then
        flyToPoint(center, root, hit.Position, scf, false)
    elseif topMode then
        flyToPoint(center, root, hit.Position, scf, true)
    else
        alignTo(center, scf)
    end
end

local function togglePick()
    pickMode = not pickMode
    if pickMode then alignMode = false topMode = false end
    syncModeBtns()
end

local function toggleAlign()
    alignMode = not alignMode
    if alignMode then pickMode = false topMode = false end
    syncModeBtns()
end

local function toggleTop()
    topMode = not topMode
    if topMode then pickMode = false alignMode = false end
    syncModeBtns()
end

local function toggleEdge()
    edgeMode = not edgeMode
    syncModeBtns()
end

local function toggleAuto()
    autoSave = not autoSave
    if autoSave then saveNow() end
    syncModeBtns()
end

--═══ 点选输入 ═══
UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        if pickMode or alignMode or topMode or edgeMode then
            touchStart = os.clock()
            touchPos = Vector2.new(input.Position.X, input.Position.Y)
        end
    end
end)

UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        if touchStart and (pickMode or alignMode or topMode or edgeMode) then
            local dt = os.clock() - touchStart
            local moved = (Vector2.new(input.Position.X, input.Position.Y) - touchPos).Magnitude
            if dt < 0.3 and moved < 15 then
                task.spawn(handlePick)
            end
        end
        touchStart = nil
    end
end)

--═══ 面板 ═══
local sg = Instance.new("ScreenGui")
sg.Name = "PosTool"
sg.ResetOnSpawn = false
-- 覆盖整个屏幕区域，包括顶部系统栏占用的 inset 区域
sg.IgnoreGuiInset = true
sg.DisplayOrder = 10000
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.Parent = LP:WaitForChild("PlayerGui")

local PANEL_W = 52 * 3 + 3 * 2 + 12

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(PANEL_W, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.Position = UDim2.new(0, 8, 0.28, 0)
panel.BackgroundColor3 = C_BG
panel.BackgroundTransparency = 0
panel.Active = true
panel.Parent = sg
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, RADIUS)

local vList = Instance.new("UIListLayout")
vList.Padding = UDim.new(0, 4)
vList.SortOrder = Enum.SortOrder.LayoutOrder
vList.Parent = panel

local pad = Instance.new("UIPadding")
for _, e in ipairs({ "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" }) do
    pad[e] = UDim.new(0, 6)
end
pad.Parent = panel

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 26)
header.BackgroundTransparency = 1
header.LayoutOrder = 0
header.Parent = panel

local title = Instance.new("TextButton")
title.Size = UDim2.new(1, -31, 1, 0)
title.BackgroundColor3 = C_BTN
title.Text = "拖动"
title.TextSize = 13
title.Font = Enum.Font.GothamBold
title.TextColor3 = C_TEXT
title.AutoButtonColor = false
title.Parent = header
Instance.new("UICorner", title).CornerRadius = UDim.new(0, RADIUS)

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(28, 26)
minBtn.Position = UDim2.new(1, -28, 0, 0)
minBtn.BackgroundColor3 = C_BTN
minBtn.Text = "－"
minBtn.TextSize = 16
minBtn.Font = Enum.Font.GothamBold
minBtn.TextColor3 = C_TEXT
minBtn.Parent = header
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, RADIUS)

local dragging, dragStart, startPos
title.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = panel.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
UIS.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        panel.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

local grid = Instance.new("Frame")
grid.Size = UDim2.new(1, 0, 0, 0)
grid.AutomaticSize = Enum.AutomaticSize.Y
grid.BackgroundTransparency = 1
grid.Active = true
grid.LayoutOrder = 1
grid.Parent = panel

local gLayout = Instance.new("UIGridLayout")
gLayout.CellSize = UDim2.fromOffset(52, 34)
gLayout.CellPadding = UDim2.fromOffset(3, 3)
gLayout.SortOrder = Enum.SortOrder.LayoutOrder
gLayout.FillDirectionMaxCells = 3
gLayout.Parent = grid

local minimized = false

--═══ 删除/清空：三秒倒计时确认弹窗 ═══
local activeConfirmDialog = nil
local confirmToken = 0

local function showConfirmDialog(titleText, messageText, confirmText, callback)
    confirmToken += 1
    local myToken = confirmToken

    if activeConfirmDialog then
        pcall(function() activeConfirmDialog:Destroy() end)
        activeConfirmDialog = nil
    end

    local overlay = Instance.new("Frame")
    overlay.Name = "PosToolConfirmOverlay"
    overlay.AnchorPoint = Vector2.new(0, 0)
    overlay.Position = UDim2.fromOffset(0, 0)
    overlay.Size = UDim2.new(1, 0, 1, 0)
    -- 全屏灰色遮罩：保留背景轮廓，但统一压暗；覆盖屏幕四边，不留边缘空隙
    overlay.BackgroundColor3 = Color3.fromRGB(105, 105, 105)
    overlay.BackgroundTransparency = 0.28
    overlay.BorderSizePixel = 0
    overlay.Active = true
    overlay.Selectable = false
    overlay.ZIndex = 1000
    overlay.Parent = sg
    activeConfirmDialog = overlay

    local dialog = Instance.new("Frame")
    dialog.Name = "ConfirmDialog"
    dialog.Size = UDim2.fromOffset(270, 156)
    dialog.AnchorPoint = Vector2.new(0.5, 0.5)
    dialog.Position = UDim2.fromScale(0.5, 0.5)
    dialog.BackgroundColor3 = C_BG
    dialog.BorderSizePixel = 0
    dialog.Active = true
    dialog.ZIndex = 1001
    dialog.Parent = overlay
    Instance.new("UICorner", dialog).CornerRadius = UDim.new(0, RADIUS)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -20, 0, 28)
    title.Position = UDim2.fromOffset(10, 10)
    title.BackgroundTransparency = 1
    title.Text = titleText
    title.TextColor3 = C_TEXT
    title.TextSize = 17
    title.Font = Enum.Font.GothamBold
    title.ZIndex = 1002
    title.Parent = dialog

    local message = Instance.new("TextLabel")
    message.Size = UDim2.new(1, -24, 0, 48)
    message.Position = UDim2.fromOffset(12, 42)
    message.BackgroundTransparency = 1
    message.Text = messageText
    message.TextColor3 = C_TEXT
    message.TextSize = 13
    message.Font = Enum.Font.Gotham
    message.TextWrapped = true
    message.ZIndex = 1002
    message.Parent = dialog

    local cancelBtn = Instance.new("TextButton")
    cancelBtn.Size = UDim2.fromOffset(112, 34)
    cancelBtn.Position = UDim2.fromOffset(14, 108)
    cancelBtn.BackgroundColor3 = C_BTN
    cancelBtn.BorderSizePixel = 0
    cancelBtn.Text = "取消"
    cancelBtn.TextColor3 = C_TEXT
    cancelBtn.TextSize = 14
    cancelBtn.Font = Enum.Font.GothamBold
    cancelBtn.AutoButtonColor = true
    cancelBtn.ZIndex = 1002
    cancelBtn.Parent = dialog
    Instance.new("UICorner", cancelBtn).CornerRadius = UDim.new(0, 7)

    local confirmBtn = Instance.new("TextButton")
    confirmBtn.Size = UDim2.fromOffset(112, 34)
    confirmBtn.Position = UDim2.fromOffset(144, 108)
    confirmBtn.BackgroundColor3 = C_BTN
    confirmBtn.BorderSizePixel = 0
    confirmBtn.Text = "请等待 3 秒"
    confirmBtn.TextColor3 = C_TEXT
    confirmBtn.TextSize = 13
    confirmBtn.Font = Enum.Font.GothamBold
    confirmBtn.AutoButtonColor = false
    confirmBtn.Active = false
    confirmBtn.ZIndex = 1002
    confirmBtn.Parent = dialog
    Instance.new("UICorner", confirmBtn).CornerRadius = UDim.new(0, 7)

    local function closeDialog()
        if myToken ~= confirmToken then return end
        confirmToken += 1
        if activeConfirmDialog == overlay then
            activeConfirmDialog = nil
        end
        pcall(function() overlay:Destroy() end)
    end

    cancelBtn.MouseButton1Click:Connect(closeDialog)
    confirmBtn.MouseButton1Click:Connect(function()
        if myToken ~= confirmToken or not confirmBtn.Active then
            return
        end
        closeDialog()
        callback()
    end)

    task.spawn(function()
        for remaining = 3, 1, -1 do
            task.wait(1)
            if myToken ~= confirmToken or not overlay.Parent then
                return
            end
            if remaining > 1 then
                confirmBtn.Text = "请等待 " .. tostring(remaining - 1) .. " 秒"
            end
        end

        if myToken == confirmToken and overlay.Parent then
            confirmBtn.Text = confirmText
            confirmBtn.BackgroundColor3 = C_ON
            confirmBtn.Active = true
            confirmBtn.AutoButtonColor = true
        end
    end)
end

minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    grid.Visible = not minimized
    minBtn.Text = minimized and "＋" or "－"
end)

local order = 0
local function mkBtn(text, cb, isLabel)
    order += 1
    if isLabel then
        local l = Instance.new("TextLabel")
        l.Size = UDim2.fromOffset(52, 34)
        l.BackgroundColor3 = C_BOX
        l.Text = text
        l.TextSize = 13
        l.Font = Enum.Font.GothamBold
        l.TextColor3 = C_TEXT
        l.LayoutOrder = order
        l.Parent = grid
        Instance.new("UICorner", l).CornerRadius = UDim.new(0, RADIUS)
        return l
    end
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(52, 34)
    b.BackgroundColor3 = C_BTN
    b.Text = text
    b.TextSize = 14
    b.Font = Enum.Font.GothamBold
    b.TextColor3 = C_TEXT
    b.LayoutOrder = order
    b.Parent = grid
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, RADIUS)
    b.MouseButton1Click:Connect(cb)
    return b
end

local function mkBox(initial, placeholder, onDone)
    order += 1
    local b = Instance.new("TextBox")
    b.Size = UDim2.fromOffset(52, 34)
    b.BackgroundColor3 = C_BOX
    b.Text = initial
    b.PlaceholderText = placeholder
    b.TextSize = 14
    b.Font = Enum.Font.GothamBold
    b.TextColor3 = C_TEXT
    b.ClearTextOnFocus = true
    b.ClipsDescendants = true
    b.TextTruncate = Enum.TextTruncate.AtEnd
    b.LayoutOrder = order
    b.Parent = grid
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, RADIUS)
    b.FocusLost:Connect(function() onDone(b) end)
    return b
end

-- 布局（3列）：
-- 行1: 锁定 | 点选 | 对齐
-- 行2: 顶部 | 边齐 | 记录
-- 行3: 打印 | 删 | 清空
-- 行4: 读取 | 自动存 | 步长
-- 行5: [步数] | 退距 | [退距]
-- 行6: 存名 | [存名] | 前
-- 行7: 后 | 左 | 右
-- 行8: 上 | 下 | 左转
-- 行9: 右转 | 步+ | 步-
lockBtn = mkBtn("锁定", toggleLock)
pickBtn = mkBtn("点选", togglePick)
alignBtn = mkBtn("对齐", toggleAlign)
topBtn = mkBtn("顶部", toggleTop)
edgeBtn = mkBtn("边齐", toggleEdge)
recBtn = mkBtn("记录(0)", record)
mkBtn("打印", saveAs)
mkBtn("删", function()
    if #records == 0 then
        print("[PosTool] 没有记录可删除")
        return
    end
    showConfirmDialog(
        "删除确认",
        "确定删除最后一条记录吗？此操作无法自动撤销。",
        "确认删除",
        deleteLast
    )
end)
mkBtn("清空", function()
    if #records == 0 then
        print("[PosTool] 当前没有记录")
        return
    end
    showConfirmDialog(
        "清空确认",
        "确定清空全部 " .. tostring(#records) .. " 条记录吗？此操作无法自动撤销。",
        "确认清空",
        clearAll
    )
end)
mkBtn("读取", function()
    if not CAN_FILE then
        print("[PosTool] 当前执行器不支持文件读取")
        return
    end

    local targetName = STORE_NAME
    local targetPath = filePath(targetName)
    if not hasFile(targetPath) then
        print("[PosTool] 没找到存档，当前记录保持不变: " .. targetPath)
        return
    end

    showConfirmDialog(
        "读取确认",
        "确定读取存档「" .. tostring(targetName) .. "」吗？当前记录会先备份，避免误覆盖。",
        "确认读取",
        function()
            -- 读取前先备份当前内存记录；不覆盖目标存档，也不清空当前记录。
            if #records > 0 then
                ensureFolder()
                local okd, stamp = pcall(os.date, "%m%d_%H%M%S")
                if not okd or type(stamp) ~= "string" then
                    stamp = tostring(math.floor(os.clock() * 1000))
                end
                local backupName = tostring(targetName):sub(1, NAME_MAX) .. "_before_read_" .. stamp
                local backupPath = filePath(backupName)
                local backupOK = pcall(function()
                    writefile(backupPath, HttpService:JSONEncode(records))
                end)
                if not backupOK then
                    print("[PosTool] 读取已取消：当前记录备份失败")
                    return
                end
                print("[PosTool] 读取前备份: " .. backupPath)
            end

            -- loadNamed 只有在 JSON 验证成功后才替换 records；失败时保留当前记录。
            if loadNamed(targetName) then
                print("[PosTool] 已读取 " .. #records .. " 条（" .. targetPath .. "）")
            else
                print("[PosTool] 读取失败，当前记录未更改: " .. targetPath)
            end
        end
    )
end)
autoBtn = mkBtn("自动存", toggleAuto)
mkBtn("步长", nil, true)
stepBox = mkBox(fmt(STEP), "输入", function(b)
    local v = tonumber(b.Text)
    if v then
        v = math.clamp(v, LMIN, LMAX)
        STEP = math.floor(v * 100 + 0.5) / 100
    end
    syncStepBox()
end)
mkBtn("退距", nil, true)
mkBox(fmt(BACKOFF), "格", function(b)
    local v = tonumber(b.Text)
    if v and v >= 0 then BACKOFF = v end
    b.Text = fmt(BACKOFF)
end)
mkBtn("存名", nil, true)
mkBox(STORE_NAME, "default", function(b)
    local n = b.Text
    if n and #n > 0 then
        n = n:sub(1, NAME_MAX)
        if n ~= STORE_NAME then
            -- 切换存档名之前，先把旧档尚未落盘的改动保存到旧路径。
            if autoSave and dirty then
                saveNow()
            end
            STORE_NAME = n
            local loaded = loadNamed(STORE_NAME) -- 有这个档就读取
            if not loaded then
                records = {}
                dirty = false
                syncRecBtn()
                print("[PosTool] 新存档尚不存在，已建立空记录: " .. mainFile())
            end
        end
    end
    b.Text = STORE_NAME
end)
mkBtn("前", function() nudge(1, 0, 0) end)
mkBtn("后", function() nudge(-1, 0, 0) end)
mkBtn("左", function() nudge(0, -1, 0) end)
mkBtn("右", function() nudge(0, 1, 0) end)
mkBtn("上", function() nudge(0, 0, 1) end)
mkBtn("下", function() nudge(0, 0, -1) end)
mkBtn("左转", function() turn(-1) end)
mkBtn("右转", function() turn(1) end)
mkBtn("步+", stepUp)
mkBtn("步-", stepDown)

syncModeBtns()
syncLockBtn()

--═══ 启动：建文件夹 + 自动读取 default ═══
if not CAN_FILE then
    print("[PosTool] ⚠ 当前执行器不支持 writefile，记录只存内存，退出会丢")
else
    ensureFolder()
    if loadNamed(STORE_NAME) then
        print("[PosTool] 已自动恢复 " .. #records .. " 条（" .. mainFile() .. "）")
    end
end

--═══ 心跳：只在有未落盘改动时补写 ═══
task.spawn(function()
    while true do
        task.wait(2)
        if autoSave then saveNow() end
    end
end)
