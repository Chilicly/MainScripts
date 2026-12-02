--═══ 位置工具 v10.1：存档=注入器workspace/PosTool文件夹 ═══
--═══ default.json=自动存主档 / 打印另存也进文件夹 / 脏标记不乱闪 ═══
--═══ + 闪烁 + 绿色状态 + 对称UI + 最小化 + 飞行失败解锁 ═══
-- 重复执行时先清理旧实例，避免 GUI、监听器和自动存档循环叠加
local ENV = (type(getgenv) == "function" and getgenv()) or _G
if type(ENV.__PosToolCleanup) == "function" then
    pcall(ENV.__PosToolCleanup)
end

local RUNNING = true
local Connections = {}
local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(Connections, connection)
    return connection
end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")

local bootstrapCleanup
bootstrapCleanup = function()
    if not RUNNING then return end
    RUNNING = false
    for _, connection in ipairs(Connections) do
        pcall(function() connection:Disconnect() end)
    end
    table.clear(Connections)
    local oldGui = PlayerGui:FindFirstChild("PosTool")
    if oldGui then pcall(function() oldGui:Destroy() end) end
    if ENV.__PosToolCleanup == bootstrapCleanup then
        ENV.__PosToolCleanup = nil
    end
end
ENV.__PosToolCleanup = bootstrapCleanup
local staleGui = PlayerGui:FindFirstChild("PosTool")
if staleGui then
    pcall(function() staleGui:Destroy() end)
end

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
local CAN_FILE = (type(writefile) == "function" and type(readfile) == "function")

local function ensureFolder()
    if not CAN_FILE then return false end
    local exists = false
    if type(isfolder) == "function" then
        local ok, r = pcall(isfolder, FOLDER)
        exists = ok and r == true
    end
    if not exists and type(makefolder) == "function" then
        local ok = pcall(makefolder, FOLDER)
        if not ok then
            -- 某些执行器在文件夹已存在时仍会抛错；继续由写入操作验证
        end
    end
    return true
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

local activeTween = nil
local flightLockTouched = false
local anchoredSnapshots = setmetatable({}, { __mode = "k" })

local function rememberAnchored(part)
    if part and part.Parent and anchoredSnapshots[part] == nil then
        anchoredSnapshots[part] = part.Anchored
    end
end

local lockBtn, recBtn, stepBox, pickBtn, alignBtn, topBtn, edgeBtn, autoBtn
local STORE_NAME = "default"     -- 默认存档名：PosTool/default.json
local syncRecBtn

local function getRoot()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function isFiniteNumber(n)
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function fmt(n)
    if not isFiniteNumber(n) then n = 0 end
    local s = string.format("%.2f", n)
    if s:find("%.") then s = s:gsub("0+$", ""):gsub("%.$", "") end
    return s
end

--═══ 文件路径：全部走 PosTool/ 文件夹 ═══
local function sanitizeStoreName(value, maxLength)
    value = tostring(value or "")
    value = value:gsub("[^%w_%-]", "_")
    value = value:sub(1, maxLength or NAME_MAX)
    if value == "" then value = "default" end
    return value
end

local function filePath(name)
    return FOLDER .. "/" .. sanitizeStoreName(name, 64) .. ".json"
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
    if not RUNNING or not autoBtn or not autoBtn.Parent or saveFlashBusy then return end
    saveFlashBusy = true
    task.spawn(function()
        if not RUNNING then
            saveFlashBusy = false
            return
        end
        autoBtn.Text = "已存"
        task.wait(0.5)
        if RUNNING and autoBtn and autoBtn.Parent then
            autoBtn.Text = "自动存"
        end
        saveFlashBusy = false
    end)
end

-- 写主档：只在数据真的变了(dirty)时才写 → 不记录绝不闪
local function saveNow()
    if not CAN_FILE or not dirty then return false end
    ensureFolder()
    local ok = pcall(function()
        local encoded = HttpService:JSONEncode(records)
        writefile(mainFile(), encoded)
    end)
    if ok then
        dirty = false
        saveFlash()
        return true
    end
    return false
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
    local millis = math.floor((os.clock() % 1) * 1000)
    local snapName = STORE_NAME .. "_" .. stamp .. "_" .. tostring(millis)
    local snapFile = filePath(snapName)
    local ok = CAN_FILE and pcall(function()
        ensureFolder()
        writefile(snapFile, HttpService:JSONEncode(records))
    end) or false
    if ok then
        print("[PosTool] 已另存快照: " .. snapFile .. "（主档不受影响）")
        print("[PosTool] 恢复方法：存名框输入 " .. snapName .. " → 点读取")
    else
        print("[PosTool] 另存失败")
    end
    print("===== 全部记录 " .. #records .. " 条 =====")
    local all = table.concat(records, "\n")
    print(all)
    if type(setclipboard) == "function" then pcall(setclipboard, all) end
end

-- 读档：传入文件名（不含文件夹前缀）
local function loadNamed(name)
    if not CAN_FILE then return false end
    local p = filePath(name)
    if not hasFile(p) then return false end
    local ok, data = pcall(function()
        return HttpService:JSONDecode(readfile(p))
    end)
    if not ok or type(data) ~= "table" then return false end

    local loaded = {}
    local count, maxIndex = 0, 0
    for index, line in pairs(data) do
        if type(index) ~= "number"
            or index < 1
            or index % 1 ~= 0
            or type(line) ~= "string" then
            return false
        end
        count += 1
        if count > 10000 then return false end
        if index > maxIndex then maxIndex = index end
    end
    if maxIndex ~= count then return false end
    for index = 1, maxIndex do
        loaded[index] = data[index]
    end

    records = loaded
    dirty = false
    if syncRecBtn then syncRecBtn() end
    return true
end

--═══ 基础 ═══
local function syncLockBtn()
    if lockBtn then
        lockBtn.BackgroundColor3 = locked and C_ON or C_BTN
    end
end

syncRecBtn = function()
    if recBtn and recBtn.Parent then
        recBtn.Text = "记录(" .. #records .. ")"
    end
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
    rememberAnchored(r)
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
        rememberAnchored(r)
        locked = true
        syncLockBtn()
    end
    -- locked 状态下也校验当前角色根部件，避免重生切换时状态短暂不同步
    rememberAnchored(r)
    if not r.Anchored then
        r.Anchored = true
    end
end

--═══ 动作执行器：到达保持锁定，未到达恢复起飞前状态 ═══
local function runMotion(buildTween, dur)
    local r = getRoot()
    if not r or not RUNNING then return false end

    rememberAnchored(r)
    local wasLocked = locked
    flightLockTouched = false
    locked = true
    r.Anchored = true
    syncLockBtn()

    local buildOK, tw = pcall(buildTween)
    if not buildOK or not tw then
        if not flightLockTouched then locked = wasLocked end
        if r.Parent then r.Anchored = locked end
        syncLockBtn()
        return false
    end

    activeTween = tw
    local settled = false
    local playOK = pcall(function() tw:Play() end)
    if not playOK then
        activeTween = nil
        if not flightLockTouched then locked = wasLocked end
        if r.Parent then r.Anchored = locked end
        syncLockBtn()
        pcall(function() tw:Destroy() end)
        return false
    end

    task.delay(math.max(tonumber(dur) or 0, 0) + 2, function()
        if RUNNING and not settled and activeTween == tw then
            pcall(function() tw:Cancel() end)
        end
    end)

    local waitOK = pcall(function()
        tw.Completed:Wait()
    end)
    settled = true

    local state
    pcall(function() state = tw.PlaybackState end)
    if activeTween == tw then activeTween = nil end

    -- 卸载期间不再写回 Anchored，避免覆盖 cleanup 恢复的原始状态
    if not RUNNING then
        pcall(function() tw:Destroy() end)
        return false
    end

    local sameCharacter = LP.Character ~= nil
        and r.Parent ~= nil
        and r:IsDescendantOf(LP.Character)

    local reached = waitOK
        and state == Enum.PlaybackState.Completed
        and sameCharacter

    if reached then
        locked = true
        if r.Parent then r.Anchored = true end
    else
        if not flightLockTouched then locked = wasLocked end
        if r.Parent then r.Anchored = locked end
    end

    syncLockBtn()
    pcall(function() tw:Destroy() end)
    return reached
end

local function nudge(f, rt, up)
    if flying or not RUNNING then return end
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
    if flying or not RUNNING then return end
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
local flashObjects = {}
local flashTweens = {}

local function flashTarget(root, hitPos)
    flashToken += 1
    local my = flashToken
    task.spawn(function()
        if not RUNNING then return end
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
        flashObjects[obj] = true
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
            local createOK, tw = pcall(function()
                return TweenService:Create(obj,
                    TweenInfo.new(half, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), props)
            end)
            if not createOK or not tw then break end
            flashTweens[tw] = true
            local playOK = pcall(function() tw:Play() end)
            if not playOK then
                flashTweens[tw] = nil
                pcall(function() tw:Destroy() end)
                break
            end
            task.wait(half)
            flashTweens[tw] = nil
            pcall(function() tw:Destroy() end)
        end
        flashObjects[obj] = nil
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
    local ok, result = pcall(function()
        return runMotion(function()
            return TweenService:Create(r,
                TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                { CFrame = target })
        end, dur)
    end)
    flying = false
    if not ok then
        warn("[PosTool] 对齐失败: " .. tostring(result))
    end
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
    local ok, result = pcall(function()
        return runMotion(function()
            return TweenService:Create(r,
                TweenInfo.new(dur, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
                { CFrame = targetCF })
        end, dur)
    end)
    flying = false
    if not ok then
        warn("[PosTool] 移动失败: " .. tostring(result))
    end
end

local function handlePick(screenPosition)
    if flying or not RUNNING then return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local m = screenPosition or UIS:GetMouseLocation()
    local ray = cam:ScreenPointToRay(m.X, m.Y)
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
    if not RUNNING then return end
    pickMode = not pickMode
    if pickMode then alignMode = false topMode = false end
    syncModeBtns()
end

local function toggleAlign()
    if not RUNNING then return end
    alignMode = not alignMode
    if alignMode then pickMode = false topMode = false end
    syncModeBtns()
end

local function toggleTop()
    if not RUNNING then return end
    topMode = not topMode
    if topMode then pickMode = false alignMode = false end
    syncModeBtns()
end

local function toggleEdge()
    if not RUNNING then return end
    edgeMode = not edgeMode
    syncModeBtns()
end

local function toggleAuto()
    if not RUNNING then return end
    autoSave = not autoSave
    if autoSave then saveNow() end
    syncModeBtns()
end

--═══ 点选输入：跟踪同一个鼠标/触摸输入，避免多指误触 ═══
local selectionInput = nil
local selectionStart = 0
local selectionPos = nil

connect(UIS.InputBegan, function(input, gp)
    if not RUNNING or gp then return end
    if selectionInput then return end

    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        if pickMode or alignMode or topMode or edgeMode then
            selectionInput = input
            selectionStart = os.clock()
            selectionPos = Vector2.new(input.Position.X, input.Position.Y)
        end
    end
end)

connect(UIS.InputEnded, function(input)
    if not RUNNING or not selectionInput then return end
    local sameSelection = input == selectionInput
        or (selectionInput.UserInputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseButton1)
    if not sameSelection then return end

    if pickMode or alignMode or topMode or edgeMode then
        local dt = os.clock() - selectionStart
        local moved = selectionPos
            and (Vector2.new(input.Position.X, input.Position.Y) - selectionPos).Magnitude
            or math.huge
        if dt < 0.3 and moved < 15 then
            local clickPosition = Vector2.new(input.Position.X, input.Position.Y)
            task.spawn(function()
                if RUNNING then
                    local ok, err = pcall(handlePick, clickPosition)
                    if not ok then warn("[PosTool] 点选失败: " .. tostring(err)) end
                end
            end)
        end
    end

    selectionInput = nil
    selectionPos = nil
end)

--═══ 面板 ═══
local sg = Instance.new("ScreenGui")
sg.Name = "PosTool"
sg.ResetOnSpawn = false
sg.DisplayOrder = 999
sg.Parent = PlayerGui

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

local dragging, dragStart, startPos, dragInput
connect(title.InputBegan, function(input)
    if not RUNNING or dragging then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragInput = input
        dragStart = input.Position
        startPos = panel.Position
    end
end)
connect(UIS.InputEnded, function(input)
    if not dragging or not dragInput then return end
    local sameDrag = input == dragInput
        or (dragInput.UserInputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseButton1)
    if sameDrag then
        dragging = false
        dragInput = nil
    end
end)
connect(UIS.InputChanged, function(input)
    if not RUNNING or not dragging or not dragInput then return end
    local isMouseMove = dragInput.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement
    local isTouchMove = dragInput.UserInputType == Enum.UserInputType.Touch
        and input == dragInput
    if isMouseMove or isTouchMove then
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
connect(minBtn.MouseButton1Click, function()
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
    connect(b.MouseButton1Click, cb)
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
    connect(b.FocusLost, function() onDone(b) end)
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
mkBtn("删", deleteLast)
mkBtn("清空", clearAll)
mkBtn("读取", function()
    if dirty then
        if not autoSave or not saveNow() then
            warn("[PosTool] 有未保存改动；读取已取消，避免丢失记录")
            return
        end
    end
    if loadNamed(STORE_NAME) then
        print("[PosTool] 已读取 " .. #records .. " 条（" .. mainFile() .. "）")
    else
        print("[PosTool] 没找到存档: " .. mainFile())
    end
end)
autoBtn = mkBtn("自动存", toggleAuto)
mkBtn("步长", nil, true)
stepBox = mkBox(fmt(STEP), "输入", function(b)
    local v = tonumber(b.Text)
    if isFiniteNumber(v) then
        v = math.clamp(v, LMIN, LMAX)
        STEP = math.floor(v * 100 + 0.5) / 100
    end
    syncStepBox()
end)
mkBtn("退距", nil, true)
mkBox(fmt(BACKOFF), "格", function(b)
    local v = tonumber(b.Text)
    if isFiniteNumber(v) and v >= 0 then
        BACKOFF = math.clamp(v, 0, 10000)
    end
    b.Text = fmt(BACKOFF)
end)
mkBtn("存名", nil, true)
mkBox(STORE_NAME, "default", function(b)
    local rawName = tostring(b.Text or "")
    if rawName:match("^%s*$") then
        b.Text = STORE_NAME
        return
    end
    local n = sanitizeStoreName(rawName)
    if n ~= STORE_NAME then
        -- 切换存档前先处理未保存数据，避免 dirty 标记带到新存档并覆盖新文件
        if dirty then
            if not autoSave or not saveNow() then
                warn("[PosTool] 当前存档有未保存改动，保存失败或自动存关闭；已取消切换")
                b.Text = STORE_NAME
                return
            end
        end

        STORE_NAME = n
        records = {}
        dirty = false
        loadNamed(STORE_NAME) -- 有这个档就自动读进来（含快照名）
        syncRecBtn()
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

--═══ 角色生命周期：重生时取消旧角色 Tween，并按锁定状态处理新角色 ═══
connect(LP.CharacterRemoving, function()
    if activeTween then
        pcall(function() activeTween:Cancel() end)
    end
end)

connect(LP.CharacterAdded, function(character)
    task.spawn(function()
        local root = character:WaitForChild("HumanoidRootPart", 10)
        if not RUNNING or not root or LP.Character ~= character then return end
        if locked then
            rememberAnchored(root)
            root.Anchored = true
        end
        syncLockBtn()
    end)
end)

--═══ 统一卸载：断开事件、取消 Tween、恢复本脚本改动的 Anchored 状态 ═══
local cleanupFn
cleanupFn = function()
    if not RUNNING then return end
    if autoSave and dirty then
        pcall(saveNow)
    end
    RUNNING = false
    flashToken += 1
    for tween in pairs(flashTweens) do
        pcall(function() tween:Cancel() end)
        pcall(function() tween:Destroy() end)
        flashTweens[tween] = nil
    end
    for object in pairs(flashObjects) do
        pcall(function() object:Destroy() end)
        flashObjects[object] = nil
    end
    selectionInput = nil
    dragging = false
    dragInput = nil

    if activeTween then
        pcall(function() activeTween:Cancel() end)
        activeTween = nil
    end

    for _, connection in ipairs(Connections) do
        pcall(function() connection:Disconnect() end)
    end
    table.clear(Connections)

    for part, originalAnchored in pairs(anchoredSnapshots) do
        pcall(function()
            if part and part.Parent then
                part.Anchored = originalAnchored
            end
        end)
    end

    if sg and sg.Parent then
        pcall(function() sg:Destroy() end)
    end

    if ENV.__PosToolCleanup == cleanupFn then
        ENV.__PosToolCleanup = nil
    end
end
ENV.__PosToolCleanup = cleanupFn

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
    while RUNNING do
        task.wait(2)
        if RUNNING and autoSave then saveNow() end
    end
end)
