local SRC = [====[
local genv = (getgenv and getgenv()) or _G
if genv.NishXmas and genv.NishXmas.Stop then pcall(genv.NishXmas.Stop) end
if not game:IsLoaded() then game.Loaded:Wait() end
local Players = game:GetService("Players")
while not Players.LocalPlayer do task.wait() end
local CURRENT_SEA = ({ [2753915549] = 1, [85211729168715] = 1, [4442272183] = 2, [79091703265657] = 2, [7449423635] = 3, [100117331123089] = 3 })[game.PlaceId]
if not CURRENT_SEA then return end
local C0 = type(genv.XmasConfig) == "table" and genv.XmasConfig or nil
pcall(function() if not C0 then C0 = game:GetService("HttpService"):JSONDecode(readfile("Nish/Xmas.json")) end end)
if type(C0) ~= "table" then C0 = {} end
local Cfg = { On = C0.On ~= false, Team = C0.Team == "Pirates" and "Pirates" or "Marines", Weapon = C0.Weapon == "Sword" and "Sword" or "Melee", Speed = math.clamp(tonumber(C0.Speed) or 350, 50, 350), Deliver = C0.Deliver ~= false, Boxes = C0.Boxes ~= false, Krampus = C0.Krampus ~= false, CallKr = C0.CallKr ~= false, Swap = C0.Swap ~= false, SwapTurn = C0.SwapTurn == true, Dodge = C0.Dodge ~= false, WindAt = type(C0.WindAt) == "table" and C0.WindAt or nil,
	Hook = type(C0.Hook) == "string" and C0.Hook or "", HookOn = C0.HookOn ~= false, Hourly = C0.Hourly ~= false, GiftDo = C0.GiftDo == "Store" and "Store" or "Open", HourDone = type(C0.HourDone) == "string" and C0.HourDone or "", RollEnds = type(C0.RollEnds) == "table" and C0.RollEnds or {}, HookPic = type(C0.HookPic) == "string" and C0.HookPic or "", Boost = C0.Boost == true, KingLate = C0.KingLate == true, HomeAt = type(C0.HomeAt) == "table" and C0.HomeAt or {}, Roll = C0.Roll == true, RollKind = C0.RollKind == "Normal" and "Normal" or "Xmas" }
local TweenLib = (function()
	local M = {}

	local Players           = game:GetService("Players")
	local RS                = game:GetService("ReplicatedStorage")
	local RunService        = game:GetService("RunService")
	local CollectionService = game:GetService("CollectionService")

	local LP = Players.LocalPlayer
	local alive = true

	M.NormalMax = 200
	M.FastMin, M.FastMax = 200, 350
	M.MaxSpeed = M.FastMax
	M.NormalSpeed = 200
	M.FastSpeed = 350
	M.Fast = false
	M.Speed = M.NormalSpeed

	M.FastSafe = 200
	local FAST = { Accel = 36, RollbackSec = 5, RollbackDist = 8, Floor = 120, StepMax = 18 }
	local fastRollbackUntil = 0

	local RegisterAttack, RegisterHit, CombatUtil
	local attackOK = false
	M.AttackStatus = "加载中"

	task.spawn(function()
		for n = 1, 60 do
		local okUtil, util = pcall(function() return require(RS:WaitForChild("Modules", 15):WaitForChild("CombatUtil", 15)) end)
		if okUtil then CombatUtil = util end
		local mods = RS:FindFirstChild("Modules")
		local net = mods and mods:WaitForChild("Net", 15)
		RegisterAttack = net and net:WaitForChild("RE/RegisterAttack", 15)
		local okHit, hit = pcall(function() return require(net):RemoteEvent("RegisterHit", true) end)
		if not (okHit and hit) then
			okHit, hit = pcall(function() return require(RS.Mouse):RemoteEvent("RegisterHit", true) end)
		end
		RegisterHit = okHit and hit or nil
		attackOK = CombatUtil ~= nil and RegisterAttack ~= nil and RegisterHit ~= nil
		M.AttackStatus = attackOK and "已加载"
			or ("没加载到:" .. (CombatUtil and "" or "CombatUtil ") .. (RegisterAttack and "" or "RE/RegisterAttack ") .. (RegisterHit and "" or "RegisterHit"))
		if attackOK or n == 1 then print("[Attack] 无动画攻击 " .. M.AttackStatus) end
		if attackOK then break end
		task.wait(3)
		end
	end)

	local HITTABLE = {
		RightUpperArm=true, RightLowerArm=true, RightHand=true,
		RightUpperLeg=true, RightLowerLeg=true, RightFoot=true,
		LeftUpperArm=true,  LeftLowerArm=true,  LeftHand=true,
		LeftUpperLeg=true,  LeftLowerLeg=true,  LeftFoot=true,
		UpperTorso=true,    LowerTorso=true,    Head=true,
	}

	local function getChar()
		return LP.Character
	end

	local function getHRP()
		local c = getChar()
		return c and c:FindFirstChild("HumanoidRootPart")
	end

	local function bladeHits(radius, includePlayers)
		local hrp = getHRP()
		if not hrp then return {} end
		local out = {}
		local function scan(container)
			if not container then return end
			for _, v in ipairs(container:GetChildren()) do
				local ehrp = v ~= LP.Character and v:FindFirstChild("HumanoidRootPart")
				if ehrp and v:IsDescendantOf(workspace) then
					local r = Players:GetPlayerFromCharacter(v) and radius / 1.5 or radius
					local points = { ehrp.Position }
					if ehrp.Size.Y > 5 then
						table.insert(points, (ehrp.CFrame * CFrame.new(0, -ehrp.Size.Y * 1.5 + 3, 0)).Position)
					end
					for _, pt in ipairs(points) do
						if (pt - hrp.Position).Magnitude < 10 + r + ehrp.Size.X / 2 then
							for _, p in ipairs(v:GetChildren()) do
								if p:IsA("BasePart") and (p.Position - hrp.Position).Magnitude <= r + ehrp.Size.X / 2 then
									table.insert(out, p)
								end
							end
							break
						end
					end
				end
			end
		end
		scan(workspace:FindFirstChild("Enemies"))
		if includePlayers then scan(workspace:FindFirstChild("Characters")) end
		return out
	end

	function M.AttackAOE(radius, includePlayers)
		if not getHRP() or not CombatUtil then return nil end
		radius = radius or 80
		local list, seen = {}, {}
		local myPlayer = Players:GetPlayerFromCharacter(LP.Character)
		local mySummon = LP.Character and LP.Character:FindFirstChild("Summoner")
		for _, p in ipairs(bladeHits(radius, includePlayers)) do
			local rig = CombatUtil:GetRigOfHitPart(p)
			if rig and not seen[rig] and HITTABLE[p.Name] and CombatUtil:IsVulnerable(rig) then
				local summoner = rig:FindFirstChild("Summoner")
				local mine = (rig == LP.Character)
					or (mySummon and rig == mySummon.Value.Character)
					or (myPlayer and summoner and summoner.Value == myPlayer)
				if not mine then
					table.insert(list, { rig, p })
					seen[rig] = true
				end
			end
		end
		return #list > 0 and list or nil
	end

	M.Struck = setmetatable({}, { __mode = "k" })
	M.AttackRadius = 80
	M.NoAnim = false

	local animIdx = 0
	function M.AttackAnim(radius)
		if not attackOK then return false end
		local char = getChar()
		if not char then return false end
		local stun = char:FindFirstChild("Stun")
		if stun and stun.Value ~= 0 then return false end
		local tool = char:FindFirstChildOfClass("Tool")
		if not tool then return false end
		local hits = M.AttackAOE(radius or M.AttackRadius, false)
		if not hits then return false end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum then return false end
		local ok, fired = pcall(function()
			local rig = hum.RootPart and hum.RootPart.Parent
			local cache = CombatUtil:GetMovesetAnimCache(hum)
			if not cache then return false end
			local wname = CombatUtil:GetWeaponName(tool)
			local data = CombatUtil:GetWeaponData(wname)
			if not data or not CombatUtil:CanAttack(rig, data.WeaponType) then return false end
			animIdx = animIdx + 1
			if animIdx > #data.Moveset.Basic then animIdx = 1 end
			local anim = cache[CombatUtil:GetPureWeaponName(wname) .. "-basic" .. animIdx]
			if not anim then return false end
			local mult = anim:GetAttribute("SpeedMult") or 1
			RegisterAttack:FireServer(anim.Length / mult)
			for _, h in ipairs(hits) do M.Struck[h[1]] = tick() end
			RegisterHit:FireServer(table.remove(hits, 1)[2], hits)
			anim:Play(0.1, 1, mult)
			return true
		end)
		return ok and fired == true
	end

	function M.DoAttack(radius)
		if M.NoAnim then return M.Attack(radius) end
		return M.AttackAnim(radius)
	end

	function M.HitParts(parts, len, combo)
		if not attackOK then return false end
		if combo then RegisterAttack:FireServer(len, combo) else RegisterAttack:FireServer(len) end
		for _, p in ipairs(parts) do RegisterHit:FireServer(p) end
		return true
	end

	function M.AttackSome(want, radius)
		if not attackOK then return false end
		local char = getChar()
		local stun = char and char:FindFirstChild("Stun")
		if not char or stun and stun.Value ~= 0 then return false end
		local hits = {}
		for _, h in ipairs(M.AttackAOE(radius or M.AttackRadius, false) or {}) do
			if want(h[1]) then hits[#hits + 1] = h end
		end
		if #hits == 0 then return false end
		for _, h in ipairs(hits) do M.Struck[h[1]] = tick() end
		RegisterAttack:FireServer(0)
		RegisterHit:FireServer(table.remove(hits, 1)[2], hits)
		return true
	end

	function M.Attack(radius)
		if not attackOK then return false end
		local char = getChar()
		if not char then return false end
		local stun = char:FindFirstChild("Stun")
		if stun and stun.Value ~= 0 then return false end

		local hits = M.AttackAOE(radius or M.AttackRadius, false)
		if not hits then return false end

		for _, h in ipairs(hits) do M.Struck[h[1]] = tick() end
		RegisterAttack:FireServer(0)
		RegisterHit:FireServer(table.remove(hits, 1)[2], hits)
		return true
	end

	local current  = nil
	local activeCo = nil
	local lastTP, lastCF = 0, nil
	local charSpeed = { cap = 1000, nextRaise = 0 }

	local tagUntil, tagging = 0, false
	local function markTeleporting()
		tagUntil = tick() + 1.5
		if not tagging then
			tagging = true
			pcall(function() CollectionService:AddTag(LP, "Teleporting") end)
		end
	end

	task.spawn(function()
		while alive do
			task.wait(0.1)
			if tagging and tick() >= tagUntil then
				pcall(function() CollectionService:RemoveTag(LP, "Teleporting") end)
				tagging = false
			end
		end
		if tagging then
			pcall(function() CollectionService:RemoveTag(LP, "Teleporting") end)
			tagging = false
		end
	end)

	local wall = { Off = {}, Parts = {}, At = 0, Need = 0 }
	local noTp = 0
	M.Soft = false
	function M.Pass() wall.Need = tick() + 0.3 end
	function M.Bounced() if M.Soft then noTp = tick() + 2 end end
	function M.Trust() noTp = 0 end
	function M.Near() return M.Soft and tick() < noTp and 0 or M.TpDist end
	local function solid()
		for part in pairs(wall.Off) do pcall(function() if part.Parent then part.CanCollide = true end end) end
		wall.Off = {}
	end
	wall.Conn = RunService.Stepped:Connect(function()
		local c = getChar()
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		if not hrp or not (current or tick() < wall.Need or hrp:FindFirstChild("FloatForce")) then
			if next(wall.Off) then solid() end
			return
		end
		wall.At = wall.At + 1
		if c ~= wall.Char or wall.At > 20 then
			if c ~= wall.Char then wall.Off = {} end
			wall.Char, wall.At, wall.Parts = c, 0, {}
			for _, part in ipairs(c:GetDescendants()) do
				if part:IsA("BasePart") then wall.Parts[#wall.Parts + 1] = part end
			end
		end
		for _, part in ipairs(wall.Parts) do
			if part.CanCollide then
				wall.Off[part] = true
				part.CanCollide = false
			end
		end
	end)

	local function ensureFloat(hrp)
		if hrp:FindFirstChild("FloatForce") then return end
		local bv = Instance.new("BodyVelocity")
		bv.Name = "FloatForce"
		bv.Velocity = Vector3.zero
		bv.MaxForce = Vector3.new(100000, 100000, 100000)
		bv.P = 10000
		bv.Parent = hrp
	end

	function M.CancelTweenOnly()
		if activeCo and coroutine.status(activeCo) == "suspended" then
			pcall(coroutine.close, activeCo)
		end
		if current then pcall(function() current.Cancel() end) end
		activeCo = nil
		current = nil
		getgenv().Tween = nil
	end

	M.TpDist = 100
	M.SnapDist = 15
	M.KeepFacing = false
	function M.Cancel()
		M.Unhold()
		M.CancelTweenOnly()
		getgenv().noclip = false

		local char = getChar()
		if char then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hrp then
				local ff = hrp:FindFirstChild("FloatForce")
				if ff then ff:Destroy() end
			end
			local h = char:FindFirstChildOfClass("Humanoid")
			if h then h.PlatformStand = false end
		end
	end

	function M.SetNormalSpeed(n)
		M.NormalSpeed = math.clamp(tonumber(n) or M.NormalMax, 1, M.NormalMax)
		if not M.Fast then M.Speed = M.NormalSpeed end
	end
	function M.SetFastSpeed(n)
		M.FastSpeed = math.clamp(tonumber(n) or M.FastMax, M.FastMin, M.FastMax)
		if M.Fast then M.Speed = M.FastSpeed end
	end
	function M.Pulled()
		fastRollbackUntil = tick() + FAST.RollbackSec
		charSpeed.cap = math.min(charSpeed.cap, M.FastSafe)
		charSpeed.nextRaise = fastRollbackUntil
	end
	function M.SetSpeed(n)
		if M.Fast then M.SetFastSpeed(n) else M.SetNormalSpeed(n) end
	end
	function M.SetFast(on)
		M.Fast = on and true or false
		M.Speed = M.Fast and M.FastSpeed or M.NormalSpeed
	end
	function M.LiveSpeed()
		if M.Fast and tick() < fastRollbackUntil then return math.min(M.Speed, M.FastSafe) end
		return M.Speed
	end

	M.TurnTime = 1
	local function rotOf(cf) return cf - cf.Position end
	local function ease(a) return a * a * (3 - 2 * a) end
	local function along(x, total)
		local a, b = math.min(120 / math.max(total, 1), 0.25), math.min(60 / math.max(total, 1), 0.25)
		local v = 1 / (1 - (a + b) / 2)
		if x < a then return v * x * x / (2 * a) end
		if x > 1 - b then return 1 - v * (1 - x) * (1 - x) / (2 * b) end
		return v * (x - a / 2)
	end
	local function angOf(fromRot, toRot)
		local dl = math.clamp(fromRot.LookVector:Dot(toRot.LookVector), -1, 1)
		local du = math.clamp(fromRot.UpVector:Dot(toRot.UpVector), -1, 1)
		return math.max(math.acos(dl), math.acos(du))
	end
	local function turnSeconds(fromRot, toRot)
		local ang = angOf(fromRot, toRot)
		if ang < 0.01 then return 0, ang end
		return ang / math.pi * M.TurnTime, ang
	end

	function M.TurnStep(fromRot, toRot, dt, speed)
		local ang = angOf(fromRot, toRot)
		if ang < 0.01 then return toRot end
		local rate = speed and math.rad(speed) or math.pi / math.max(M.TurnTime, 0.05)
		local a = rate * (tonumber(dt) or 1 / 60) / ang
		if a >= 1 then return toRot end
		return fromRot:Lerp(toRot, a)
	end
	M.RotOf = rotOf

	local function startTween(hrp, goal, maxSpeed, arriveDist, blink)
		arriveDist = tonumber(arriveDist) or 2.5

		if current and tick() - lastTP < 1 and goal == lastCF then
			return current
		end
		M.CancelTweenOnly()
		lastTP, lastCF = tick(), goal

		local char = hrp.Parent
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return nil end

		local stopped = false
		local ctrl = {}
		local co

		local function cleanup()
			if activeCo == co then activeCo = nil end
			if current == ctrl then current = nil end
			if getgenv().Tween == ctrl then getgenv().Tween = nil end
		end

		ctrl.Pause   = function() stopped = true end
		ctrl.Cancel  = function() stopped = true; cleanup() end
		ctrl.Destroy = function() ctrl.Cancel() end

		co = coroutine.create(function()
			local from = hrp.Position
			local target = goal.Position
			local remaining = (target - from).Magnitude
			local bestDist = math.huge
			local lastProgress = tick()
			local moving = true
			local prevPos, prevDist
			local lastDir

			local startRot, goalRot = rotOf(hrp.CFrame), rotOf(goal)
			if M.KeepFacing then goalRot = startRot end
			local turnTime = turnSeconds(startRot, goalRot)
			local turnStart = tick()
			local total = blink and 0 or math.max(remaining - M.TpDist, 1)
			local turned = 0

			while not stopped do
				local c = getChar()
				local h = c and c:FindFirstChildOfClass("Humanoid")
				if c ~= char or hrp.Parent ~= c or not h or h.Health <= 0 or h.Sit
				   or hrp.Anchored or (remaining <= arriveDist and turned >= 1) then
					break
				end

				local dt = RunService.Heartbeat:Wait()
				local now = hrp.Position
				local remainNow = (target - now).Magnitude
				local fast = M.Fast

				if fast and prevPos and lastDir and (now - prevPos):Dot(lastDir) < -FAST.RollbackDist then
					if tick() >= fastRollbackUntil then
						print(("[Tween] Fast Tween 被往回拉 %.0f 格,5 秒内最高 %d"):format(-(now - prevPos):Dot(lastDir), M.FastSafe))
					end
					fastRollbackUntil = tick() + FAST.RollbackSec
					charSpeed.cap = math.min(charSpeed.cap, M.FastSafe)
					charSpeed.nextRaise = fastRollbackUntil
				end

				if remainNow < bestDist - 5 then
					bestDist, lastProgress = remainNow, tick()
				else
					moving = (tick() - lastProgress <= 2.5)
					if moving and prevPos and prevDist and remainNow > prevDist + 40 then
						if fast then
							charSpeed.cap = math.max(charSpeed.cap * 0.7, FAST.Floor)
							charSpeed.nextRaise = tick() + 3
						else
							charSpeed.cap = math.max(charSpeed.cap * 0.8, 60)
							charSpeed.nextRaise = tick() + 1
						end
						print(("[Tween] 被服务器拉回 %.0f 格,速度先降到 %.0f"):format(remainNow - prevDist, charSpeed.cap))
						from = now
					else
						from = (moving and prevPos and (now - prevPos).Magnitude > 40) and now or from
					end
				end

				local top = fast and M.LiveSpeed() or M.Speed
				charSpeed.cap = math.min(charSpeed.cap, top)
				if fast then charSpeed.cap = math.max(charSpeed.cap, math.min(FAST.Floor, top)) end

				local dir = target - from
				local dist = dir.Magnitude
				local maxStep = math.min(charSpeed.cap * dt, fast and FAST.StepMax or 120)

				if dist > maxStep and tick() >= charSpeed.nextRaise then
					if fast then
						charSpeed.cap = math.min(charSpeed.cap + FAST.Accel * math.min(dt, 0.07), top)
					else
						charSpeed.cap = math.min(charSpeed.cap * 1.2, top)
						charSpeed.nextRaise = tick() + 1
					end
				end
				lastDir = dist > 0.05 and dir / dist or nil

				local nextPos
				if blink or dist <= maxStep or dist <= 0.05 then
					nextPos = target
				else
					nextPos = from + dir / dist * maxStep
				end
				remaining = (target - nextPos).Magnitude

				if blink then
					turned = turnTime > 0 and ease(math.min((tick() - turnStart) / turnTime, 1)) or 1
				else
					local byDist = total > 0 and math.clamp(1 - (remaining - M.TpDist) / total, 0, 1) or 1
					turned = math.max(turned, along(byDist, total))
				end

				markTeleporting()
				getgenv().noclip = true

				hrp.CFrame = CFrame.new(nextPos) * startRot:Lerp(goalRot, turned)
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero

				prevPos, prevDist = nextPos, remainNow
				from = nextPos
			end

			if not stopped and hrp.Parent == getChar()
			   and (goal.Position - hrp.Position).Magnitude <= arriveDist then
				hrp.CFrame = goal
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
			end
			cleanup()
		end)

		activeCo = co
		current = ctrl
		getgenv().Tween = ctrl

		if not coroutine.resume(co) then
			ctrl.Cancel()
			return nil
		end
		return ctrl
	end

	local holdConn = nil
	local holdTurnEnd = 0
	function M.Unhold()
		if holdConn then
			holdConn:Disconnect()
			holdConn = nil
		end
	end

	function M.Turning()
		return holdConn ~= nil and tick() < holdTurnEnd
	end

	function M.Hold(cf, useRot)
		M.CancelTweenOnly()
		M.Unhold()
		local char = getChar()
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		if typeof(cf) ~= "CFrame" then cf = hrp.CFrame end
		ensureFloat(hrp)

		local pos = cf.Position
		local startRot, goalRot = rotOf(hrp.CFrame), rotOf(cf)
		if M.KeepFacing and not useRot then goalRot = startRot end
		local turnTime = turnSeconds(startRot, goalRot)
		if (hrp.Position - pos).Magnitude < M.SnapDist then turnTime = 0 end
		local t0 = tick()
		holdTurnEnd = t0 + turnTime
		local at, back, set = pos, false, nil
		if M.Soft and tick() < noTp then
			local d = (hrp.Position - pos).Magnitude
			if d > M.SnapDist and d <= 150 then at, back = hrp.Position, true end
		end
		local function place(dt)
			local now = hrp.Position
			if M.Soft and set and (now - set).Magnitude > 12 and (now - pos).Magnitude <= 150 then
				at, back = now, true
				M.Bounced()
			end
			if back then
				local v = pos - at
				local step = math.max(M.LiveSpeed(), 50) * (dt or 1 / 60)
				if v.Magnitude <= step then at, back = pos, false else at = at + v / v.Magnitude * step end
			end
			set = at
			local a = turnTime > 0 and ease(math.min((tick() - t0) / turnTime, 1)) or 1
			hrp.CFrame = CFrame.new(at) * startRot:Lerp(goalRot, a)
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		end
		place()
		local conn
		conn = RunService.Heartbeat:Connect(function(dt)
			if hrp.Parent == nil or hrp.Parent ~= getChar() then
				conn:Disconnect()
				if holdConn == conn then holdConn = nil end
				return
			end
			place(dt)
		end)
		holdConn = conn
	end

	local SUB_CENTER = Vector3.new(11538.6, -2154.7, 9827.31)
	local SUB_R = 3000
	local SUB_WORKER = CFrame.new(-16269.4082, 23.9799957, 1371.66235, -0.999388933, 0, -0.0349550731, 0, 1, 0, 0.0349550731, 0, -0.999388933)
	local SUB_BACK = CFrame.new(11427.9189, -2156.36401, 9726.24023, -0.929097056, 0, 0.369835705, 0, 1, 0, -0.369835705, 0, -0.929097056)
	local subLastUse = 0
	local function netRF(name)
		local mods = game:GetService("ReplicatedStorage"):FindFirstChild("Modules")
		local net = mods and mods:FindFirstChild("Net")
		return net and net:FindFirstChild(name)
	end
	local DOORS = {
		[1] = {
			name = "水下城",
			isInside = function(p) return p.X > 50000 end,
			outside = CFrame.new(4050.75, -0.88, -1813.22) * CFrame.Angles(0, math.rad(135), 0),
			inside = CFrame.new(61170.24, -0.73, 1953.59) * CFrame.Angles(0, math.rad(180), 0),
			enter = { Vector3.new(61163.8515625, 11.6796875, 1819.7841796875), Vector3.new(61170.24, -0.73, 1953.59) },
			exit = { Vector3.new(3864.8515625, 6.6796875, -1926.2141113281), Vector3.new(4050.75, -0.88, -1813.22) },
		},
		[2] = {
			name = "诅咒船",
			isInside = function(p) return p.Z > 25000 end,
			outside = CFrame.new(-6501.48, 83.79, -123.65) * CFrame.Angles(0, math.rad(210), 0),
			inside = CFrame.new(920.48, 125.4, 32842.46),
			enter = { Vector3.new(923.21252441406, 126.9760055542, 32852.83203125), Vector3.new(920.48, 125.4, 32842.46) },
			exit = { Vector3.new(-6508.5581054688, 89.034996032715, -132.83953857422), Vector3.new(-6501.48, 83.79, -123.65) },
		},
	}
	local function useDoor(list, isInside, wantInside)
		for _, v in ipairs(list) do
			pcall(function() game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("requestEntrance", v) end)
			for _ = 1, 15 do
				task.wait(0.1)
				local h = getHRP()
				if h and isInside(h.Position) == wantInside then return end
			end
		end
	end

	local function portalFor(cf, hrp)
		if not hrp then return nil end
		local door = DOORS[CURRENT_SEA]
		if door then
			local tIn, pIn = door.isInside(cf.Position), door.isInside(hrp.Position)
			if tIn and not pIn then
				return door.outside, function() useDoor(door.enter, door.isInside, true) end, "走传送门进" .. door.name
			elseif pIn and not tIn then
				return door.inside, function() useDoor(door.exit, door.isInside, false) end, "走传送门出" .. door.name
			end
			return nil
		end
		if CURRENT_SEA ~= 3 then return nil end
		local tIn = (cf.Position - SUB_CENTER).Magnitude <= SUB_R
		local pIn = (hrp.Position - SUB_CENTER).Magnitude <= SUB_R
		if tIn and not pIn then
			return SUB_WORKER, function()
				pcall(function() netRF("RF/SubmarineWorkerSpeak"):InvokeServer("TravelToSubmergedIsland") end)
				pcall(function()
					game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("SetLastSpawnPoint", "SubmergedIsland")
				end)
			end, "坐潜艇去水下城"
		elseif pIn and not tIn then
			return SUB_BACK, function()
				pcall(function() netRF("RF/SubmarineTransportation"):InvokeServer("GetAvailableLocations") end)
				pcall(function() netRF("RF/SubmarineTransportation"):InvokeServer("InitiateTeleport", "Tiki Outpost") end)
			end, "坐潜艇回 Tiki Outpost"
		end
		return nil
	end
	M.PortalFor = portalFor

	function M.ToTarget(cf, near)
		if typeof(cf) ~= "CFrame" then return end
		M.Unhold()
		local char = getChar()
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum then return end

		if hum.Sit then
			M.Cancel()
			task.wait(0.1)
			getgenv().noclip = false
			pcall(function()
				local vim = game:GetService("VirtualInputManager")
				vim:SendKeyEvent(true, "Space", false, game)
				task.wait()
				vim:SendKeyEvent(false, "Space", false, game)
			end)
			task.wait(0.1)
			local fx = hrp:FindFirstChild("EffectsSY")
			if fx then fx:Destroy() end
			hum.Jump = true
			task.wait(0.1)
			hrp.CFrame = hrp.CFrame * CFrame.new(0, 10, 0)
			return
		end

		ensureFloat(hrp)

		local pcf, use, what = portalFor(cf, hrp)
		if pcf then
			if (pcf.Position - hrp.Position).Magnitude < 8 then
				if tick() - subLastUse > 4 then
					subLastUse = tick()
					M.CancelTweenOnly()
					print("[Tween] " .. what)
					task.spawn(use)
				end
				return
			end
			cf = pcf
		end

		local dist = (cf.Position - hrp.Position).Magnitude

		if dist < M.SnapDist then
			M.CancelTweenOnly()
			markTeleporting()
			hrp.CFrame = M.KeepFacing and (CFrame.new(cf.Position) * rotOf(hrp.CFrame)) or cf
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			return nil
		end

		if hrp.Position.Y < -60 and hrp.Position.Y > -100 then
			hrp.CFrame = hrp.CFrame * CFrame.new(0, 20, 0)
		end

		return startTween(hrp, cf, M.Speed)
	end

	M.Tween = M.ToTarget

	function M.AttackReady() return attackOK end

	local function unstick()
		M.CancelTweenOnly()
		local char = getChar()
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			local seat = hum.SeatPart
			local weld = seat and seat:FindFirstChild("SeatWeld")
			if weld then weld:Destroy() end
			hum.Sit = false
			hum.Jump = true
		end
		charSpeed.cap, charSpeed.nextRaise = math.max(M.Speed, 18), 0
	end

	function M.MoveTo(cf, stop, arriveDist, timeout)
		arriveDist = arriveDist or 3
		local deadline = tick() + (timeout or 90)
		local best, bestAt = math.huge, tick()
		local lastGoal, tps, tpAt = cf, 0, nil
		while alive and tick() < deadline do
			if stop and stop() then break end
			local hrp = getHRP()
			if hrp then
				local goal = portalFor(cf, hrp) or cf
				if goal ~= lastGoal then
					lastGoal = goal
					best, bestAt = math.huge, tick()
					deadline = math.max(deadline, tick() + (hrp.Position - goal.Position).Magnitude / math.max(M.Speed, 50) * 2 + 30)
				end
				local d = (hrp.Position - goal.Position).Magnitude
				if goal == cf and d <= arriveDist then return true end
				if goal ~= cf and d < 8 then bestAt = tick() end
				if d < best - 5 then
					best, bestAt = d, tick()
				elseif tick() - bestAt > 3 then
					print(("[Tween] 卡住了(离目标 %d),重新出发"):format(math.floor(d)))
					unstick()
					task.wait(0.3)
					best, bestAt = math.huge, tick()
				end
				if tpAt and d > 12 then
					if tick() - tpAt < 1 then M.Bounced() end
					tpAt = nil
				end
				if goal == cf and d <= M.Near() and tps < 4 then
					tps, tpAt = tps + 1, tick()
					M.CancelTweenOnly()
					M.Unhold()
					ensureFloat(hrp)
					markTeleporting()
					hrp.CFrame = cf
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.AssemblyAngularVelocity = Vector3.zero
				elseif not current then M.ToTarget(cf) end
			end
			task.wait(0.03)
		end
		if current then M.Cancel() end
		return false
	end

	function M.Shutdown()
		alive = false
		wall.Conn:Disconnect()
		solid()
		M.Unhold()
		local hrp = getHRP()
		if current or (hrp and hrp:FindFirstChild("FloatForce")) then M.Cancel() end
	end

	return M
end)()
local RunS = game:GetService("RunService")
local RS, CS, UIS = game:GetService("ReplicatedStorage"), game:GetService("CollectionService"), game:GetService("UserInputService")
local LP = Players.LocalPlayer
local X = { On = Cfg.On, Live = true, Boxes = 0, Mobs = 0, Gain = 0, Sent = 0, Log = {}, Candy = nil, Max = 5000, Say = "准备中", Began = tick() }
genv.NishXmas = X
local conns = {}
local function on(sig, fn)
	local c = sig:Connect(fn)
	conns[#conns + 1] = c
	return c
end
local function speed()
	TweenLib.SetFastSpeed(math.max(Cfg.Speed, 200))
	TweenLib.SetNormalSpeed(Cfg.Speed)
	TweenLib.SetFast(Cfg.Speed > 200)
end
speed()
local Http = game:GetService("HttpService")
function X.Save()
	pcall(function()
		if makefolder and not (isfolder and isfolder("Nish")) then makefolder("Nish") end
		writefile("Nish/Xmas.json", Http:JSONEncode(Cfg))
	end)
end
function X.Set(on)
	X.On, Cfg.On = on, on
	if not on then TweenLib.Cancel() end
	X.Save()
end

local function rem(name)
	local r = RS:FindFirstChild("Remotes")
	return r and r:FindFirstChild(name)
end
local function invoke(...)
	local r, a = rem("CommF_"), { ... }
	if not r then return nil end
	local ok, v = pcall(function() return r:InvokeServer(table.unpack(a)) end)
	return ok and v or nil
end
local function body()
	local c = LP.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health > 0 then return r, h, c end
end
local function running() return X.On and X.Live end
local note
local function clock() return workspace:GetServerTimeNow() end
local function off() return not running() or body() == nil or X.Kick == true or X.Flee == true and not X.Fleeing or X.Rush == true and not X.InHour end
local function inside()
	local r = body()
	return r ~= nil and r.Position.Y < -5000
end
local function hold(cf) if not off() then TweenLib.Hold(cf, true) end end

local function candy(n)
	n = tonumber(n)
	if not n then return end
	if X.Candy and n > X.Candy then X.Gain = X.Gain + n - X.Candy end
	X.Candy = n
end
local heardAt, askAt, candyId = -9, -9, 591
local bag, named, was
local function readBag()
	if bag == nil then
		local m = RS:FindFirstChild("ItemReplicationService")
		if not m then return end
		local ok, v = pcall(require, m)
		if not ok or type(v) ~= "table" then return end
		bag = v
	end
	local n, have = 0, 0
	local function look(it)
		if type(it) ~= "table" or it.ItemId == nil then return end
		n = n + 1
		if tostring(it.ItemId) == tostring(candyId) then have = have + (tonumber(it.Value) or 0) end
	end
	local ok = pcall(function()
		local items = bag:GetItems(bag.KEYS.QUANTITY)
		if type(items) == "function" then
			for a, b in items do look(type(b) == "table" and b or a) end
		else
			for _, it in pairs(items) do look(it) end
		end
	end)
	if not ok or n == 0 and tick() - X.Began < 6 then return end
	if have == 0 and n > 0 and not named then
		named = true
		pcall(function()
			local IC = require(RS:WaitForChild("ItemConfig", 2))
			local items, k = bag:GetItems(bag.KEYS.QUANTITY), 0
			local function check(it)
				k = k + 1
				if k % 150 == 0 then task.wait() end
				local good, c = pcall(function() return IC.match(it.ItemId):unwrap() end)
				if good and c and c.Display and c.Display.Name == "Candy" then candyId, have = it.ItemId, tonumber(it.Value) or 0 end
			end
			if type(items) == "function" then for a, b in items do check(type(b) == "table" and b or a) end
			else for _, it in pairs(items) do check(it) end end
		end)
	end
	if have ~= was then was = have candy(have) end
	return true
end
local function askCandy()
	if readBag() then return true end
	if tick() - askAt < 3 then return end
	askAt = tick()
	local list = invoke("getInventory")
	if type(list) ~= "table" or heardAt > askAt then return end
	local n = 0
	for _, it in pairs(list) do if type(it) == "table" and it.Name == "Candy" then n = tonumber(it.Count) or 0 end end
	candy(n)
	return true
end
task.spawn(function()
	local e = RS:WaitForChild("Remotes", 60)
	e = e and e:WaitForChild("CommE", 60)
	if not e then return end
	on(e.OnClientEvent, function(what, it)
		if type(it) == "table" and it.Name == "Candy" and tonumber(it.Count) then
			X.Max = tonumber(it.MaxCount) or X.Max
			heardAt = tick()
			candyId = it.ItemId or candyId
			candy(it.Count)
		elseif what == "Notify" and type(it) == "string" and it:find("<Candy>", 1, true) then
			local at, n = tick(), tonumber(it:match("%((%d+)x%)")) or 0
			task.delay(0.25, function()
				if at - heardAt < 1 and heardAt - at < 1 or not X.Live then return end
				if not askCandy() and X.Candy then candy(X.Candy + n) end
			end)
		end
	end)
end)
task.spawn(function()
	while X.Live do
		task.spawn(askCandy)
		task.wait(X.Candy and 1 or 0.2)
	end
end)

task.spawn(function()
	while X.Live do
		if not LP.Team or LP.Team.Name ~= Cfg.Team and not inside() and not (X.On and X.Busy and body() and X.Busy()) then
			invoke("SetTeam", Cfg.Team)
			task.wait(LP.Team and LP.Team.Name ~= Cfg.Team and 1.5 or 0.5)
		end
		task.wait(0.2)
	end
end)
task.spawn(function()
	local ken = 0
	while X.Live do
		task.wait(1)
		local _, _, c = body()
		if c and X.On then
			if not c:FindFirstChild("HasBuso") then invoke("Buso") end
			local e = rem("CommE")
			if e and tick() - ken > 3 and CS:HasTag(c, "Ken") and not c:FindFirstChild("KenDisabled") and LP:GetAttribute("KenActive") ~= true then
				ken = tick()
				pcall(function() e:FireServer("Ken", true) end)
			end
		end
	end
end)
on(LP.Idled, function()
	pcall(function()
		local v = game:GetService("VirtualUser")
		v:CaptureController()
		v:ClickButton2(Vector2.new(0, 0))
	end)
end)

local function equip()
	local _, h, c = body()
	if not h or h.Sit or X.Carry then return end
	local bag = LP:FindFirstChildOfClass("Backpack")
	local function has(o, tip)
		for _, t in ipairs(o and o:GetChildren() or {}) do if t:IsA("Tool") and t.ToolTip == tip then return t end end
	end
	local want = Cfg.Weapon == "Sword" and "Sword" or "Melee"
	if has(c, want) then return end
	local t = has(bag, want)
	if not t then
		local other = want == "Sword" and "Melee" or "Sword"
		if has(c, other) then return end
		t = has(bag, other)
	end
	if t then
		local now = c:FindFirstChildOfClass("Tool")
		if now and now ~= t then pcall(function() h:UnequipTools() end) end
		h:EquipTool(t)
	end
end
local ARMS = { Melee = true, Sword = true, Gun = true, ["Blox Fruit"] = true }
local function wrongArm()
	local _, _, c = body()
	local now = c and c:FindFirstChildOfClass("Tool")
	local want = Cfg.Weapon == "Sword" and "Sword" or "Melee"
	if not now or not ARMS[now.ToolTip] or now.ToolTip == want or now:GetAttribute("OriginalName") then return false end
	for _, t in ipairs(LP:FindFirstChildOfClass("Backpack") and LP:FindFirstChildOfClass("Backpack"):GetChildren() or {}) do if t:IsA("Tool") and t.ToolTip == want then return true end end
	return false
end
task.spawn(function()
	while X.Live do
		task.wait(0.25)
		if X.On and wrongArm() then pcall(equip) end
	end
end)

local skipUntil = setmetatable({}, { __mode = "k" })
local function skipped(o) return (skipUntil[o] or 0) > tick() end
local function alive(m)
	local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
	return h and r and h.Health > 0 and r or nil
end
local NAMES = { ["Raid Elf"] = true, ["Snowman"] = true, ["Boxed Snowman"] = true, ["Present Goon"] = true, ["Runaway Elf"] = true }
local fromBox = setmetatable({}, { __mode = "k" })
local hunt = nil
function X.Busy() return hunt ~= nil or X.Doing or X.Riding ~= nil and X.Riding() end
local function giftMob(pos, far)
	local f, best, bd = workspace:FindFirstChild("Enemies"), nil, far
	for _, m in ipairs(f and f:GetChildren() or {}) do
		local owner = m:GetAttribute("LocalEnemy")
		if (fromBox[m] or CS:HasTag(m, "ChristmasGiftMob") or NAMES[m.Name]) and (owner == nil or owner == LP.Name) then
			local r = alive(m)
			local d = r and (r.Position - pos).Magnitude
			if d and d < bd then best, bd = m, d end
		end
	end
	return best
end
local function idle(b) return b.Parent ~= nil and b:GetAttribute("GiftBoxState") == "Idle" end
local function boxes()
	local f, t = workspace:FindFirstChild("ChristmasGiftBoxes"), {}
	for _, b in ipairs(f and f:GetChildren() or {}) do
		if b:IsA("Model") and idle(b) and not skipped(b) then t[#t + 1] = b end
	end
	return t
end
local function middle(b)
	local cf, size = b:GetBoundingBox()
	return cf.Position, size.Y
end
local function nearBox(pos)
	local best, bd, n = nil, math.huge, 0
	for _, b in ipairs(boxes()) do
		n = n + 1
		local at = b:GetPivot().Position
		local d = (at - pos).Magnitude
		if d < bd and not (X.Guarded and X.Guarded(at)) then best, bd = b, d end
	end
	X.Left = n
	return best, bd
end

local function stay(cf)
	local r = body()
	if not r then return end
	local d = (r.Position - cf.Position).Magnitude
	if d >= TweenLib.SnapDist then TweenLib.ToTarget(cf)
	else hold(cf) end
end

local function toward(at, look)
	local r = body()
	if not r then return CFrame.new(at) end
	local p, to = r.Position, look or at
	if (Vector3.new(to.X, 0, to.Z) - Vector3.new(p.X, 0, p.Z)).Magnitude < 8 then
		local v = r.CFrame.LookVector
		to = p + Vector3.new(v.X, 0, v.Z + 0.001)
	end
	local rot = TweenLib.RotOf(CFrame.lookAt(p, Vector3.new(to.X, p.Y, to.Z)))
	return CFrame.new(at) * rot
end
local aura = setmetatable({}, { __mode = "k" })
local function owned(m, r)
	if m:GetAttribute("LocalEnemy") == LP.Name then return true end
	if isnetworkowner then
		local ok, v = pcall(isnetworkowner, r)
		if ok then return v == true end
	end
	local f = workspace:FindFirstChild("Characters")
	for _, c in ipairs(f and f:GetChildren() or {}) do
		local h = c.Name ~= LP.Name and c:FindFirstChild("HumanoidRootPart")
		if h and (h.Position - r.Position).Magnitude <= 300 then return false end
	end
	return true
end
local function needHit(m)
	local h = m:FindFirstChildOfClass("Humanoid")
	local r = alive(m)
	if not h or not r then return false end
	local a = aura[m]
	if not a then
		a = { Hp = h.Health, Next = 0, N = 0 }
		aura[m] = a
	end
	if not a.Hit then return true end
	return X.NoAura or tick() - a.Hit > 1.5 or not owned(m, r)
end
local function mineMob(m) return fromBox[m] or CS:HasTag(m, "ChristmasGiftMob") or NAMES[m.Name] or m:GetAttribute("LocalEnemy") == LP.Name end
local one = nil
local function pickOne(m)
	local me = body()
	if not me then return nil end
	local function ok(o)
		local r = o and o.Parent and alive(o)
		local a = r and aura[o]
		return r and (r.Position - me.Position).Magnitude < 75 and not (a and a.Skip and tick() < a.Skip) and needHit(o) and r or nil
	end
	if one and one ~= m and not mineMob(one) then one = nil end
	if ok(one) then
		local a = aura[one]
		a.From = a.From or tick()
		if a.Hit or tick() - a.From < 1 then return one end
		a.Skip, a.From = tick() + 1, nil
	end
	one = nil
	if ok(m) then one = m return one end
	local f, best, bd = workspace:FindFirstChild("Enemies"), nil, math.huge
	for _, o in ipairs(f and f:GetChildren() or {}) do
		local r = ok(o)
		if r then
			local d = (r.Position - me.Position).Magnitude + (mineMob(o) and 0 or 1000)
			if d < bd then best, bd = o, d end
		end
	end
	one = best
	return one
end
local function finishOff()
	if X.NoAura then return end
	if sethiddenproperty then pcall(sethiddenproperty, LP, "SimulationRadius", 5000) end
	local t = tick()
	for m in pairs(TweenLib.Struck) do
		local a, r = aura[m], alive(m)
		local h = a and r and m:FindFirstChildOfClass("Humanoid")
		if h then
			if not a.Hit and h.Health < a.Hp then a.Hit = t end
			if a.Hit and t >= a.Next and owned(m, r) then
				a.N = a.N + 1
				a.Next = t + (a.N % 4 == 0 and 1.5 or 0.12)
				X.AuraUsed = t
				pcall(function() h:ChangeState(Enum.HumanoidStateType.Dead) end)
			end
		end
	end
end
local counted = setmetatable({}, { __mode = "k" })
local function tally(m)
	local function one(o)
		local h = not counted[o] and o:FindFirstChildOfClass("Humanoid")
		if not counted[o] and (h and h.Health <= 0 or o == m and (not h or not o.Parent)) then
			counted[o] = true
			X.Mobs = X.Mobs + 1
		end
	end
	for o in pairs(TweenLib.Struck) do pcall(one, o) end
	pcall(one, m)
end
local function fight(m, boss)
	local up = 20
	local flying, rot, set = true, nil, nil
	X.Say = "打 " .. m.Name
	TweenLib.CancelTweenOnly()
	TweenLib.Unhold()
	local hb = RunS.Heartbeat:Connect(function(dt)
		local me, _, c = body()
		local r = m.Parent and m:FindFirstChild("HumanoidRootPart")
		if not flying or not running() or not me or not r then set = nil return end
		rot = rot or TweenLib.RotOf(CFrame.lookAt(Vector3.zero, Vector3.new(me.CFrame.LookVector.X, 0, me.CFrame.LookVector.Z + 0.001)))
		local to = r.Position + Vector3.new(0, up, 0)
		local delta = to - me.Position
		local dist = delta.Magnitude
		if set and (me.Position - set).Magnitude > 12 then TweenLib.Bounced() end
		local step = dist <= TweenLib.Near() and dist + 1 or math.max(TweenLib.LiveSpeed(), 50) * dt
		if dist > 150 then set = nil return end
		set = dist <= step and to or me.Position + delta / dist * step
		me.CFrame = CFrame.new(set) * rot
		me.AssemblyLinearVelocity, me.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		TweenLib.Pass()
	end)
	conns[#conns + 1] = hb
	while not off() and m.Parent do
		local r = alive(m)
		if not r then break end
		if not boss and hunt then hunt.At, hunt.T = r.Position, tick() end
		equip()
		local me, hum = body()
		if boss and hum then
			local hp = hum.Health / math.max(hum.MaxHealth, 1)
			if hp < 0.3 then up = 100 elseif hp > 0.7 then up = 20 end
		end
		if me and (me.Position - r.Position).Magnitude > 150 then
			flying = false
			TweenLib.MoveTo(toward(r.Position + Vector3.new(0, up, 0)), function() return off() or alive(m) == nil end, 4, 60)
			TweenLib.CancelTweenOnly()
			TweenLib.Unhold()
			rot, flying = nil, true
		else
			local ok, o = pcall(pickOne, m)
			if ok and o then pcall(TweenLib.AttackSome, function(x) return x == o end, TweenLib.AttackRadius) end
			pcall(finishOff)
		end
		task.wait(0.03)
	end
	hb:Disconnect()
	hold()
	local h = m:FindFirstChildOfClass("Humanoid")
	tally(m)
	if not m.Parent or not h or h.Health <= 0 then return true end
	return false
end

X.Riding = function() return false end
local way, combo = 1, 0
local function swing(b)
	local g = b:FindFirstChild("GiftBox") or b
	local parts = {}
	for _, p in ipairs(g:GetDescendants()) do if p:IsA("BasePart") and CS:HasTag(p, "M1HitRegistry") then parts[#parts + 1] = p end end
	if #parts == 0 then
		for _, p in ipairs(g:GetDescendants()) do if p:IsA("BasePart") then parts[#parts + 1] = p end end
	end
	combo = combo % 4 + 1
	if way == 1 then
		TweenLib.HitParts({ g:FindFirstChild("BoxBody") or parts[1] }, 0)
		return 0.05
	elseif way == 2 then
		TweenLib.HitParts(parts, 0.4, combo)
		return 0.42
	end
	pcall(function()
		local v = game:GetService("VirtualUser")
		v:CaptureController()
		v:ClickButton1(Vector2.new(-1, 1))
	end)
	return 0.42
end
local function openBox(b)
	local r = body()
	if not r then return end
	local mid, tall = middle(b)
	local top = toward(mid + Vector3.new(0, tall / 2 + 3.5, 0))
	X.Say = string.format("飞去礼物盒(%d 格)", math.floor((r.Position - mid).Magnitude))
	local far = (r.Position - mid).Magnitude
	local lookAt, flew, swap = tick(), tick(), false
	local ok = TweenLib.MoveTo(top, function()
		if off() or X.Riding() or not idle(b) or X.Reset and X.LeftSend == 0 and Cfg.Deliver and clock() > X.Reset + 3 then return true end
		if tick() - lookAt > 0.4 then
			lookAt = tick()
			local me = body()
			if me then
				local d = (me.Position - mid).Magnitude
				X.Say = string.format("飞去礼物盒(%d 格)", math.floor(d))
				local n, nd = nearBox(me.Position)
				if n and n ~= b and nd < d - 25 then swap = true return true end
			end
		end
	end, 4, far / 100 + 30)
	if not ok then
		if not off() and idle(b) and not swap and tick() - flew > far / 100 + 25 then
			local me = body()
			local n = me and nearBox(me.Position)
			if n == b then skipUntil[b] = tick() + 60 end
		end
		return
	end
	mid, tall = middle(b)
	top = toward(mid + Vector3.new(0, tall / 2 + 3.5, 0))
	X.Say, X.Doing = "打礼物盒", true
	local function spot() return way == 3 and CFrame.lookAt(mid + Vector3.new(0, 0, 5.5), mid) or top end
	hold(spot())
	local t0, hits, moved, tries = tick(), b:GetAttribute("GiftBoxHits") or 0, tick(), 0
	while not off() and idle(b) and tick() - t0 < 10 do
		equip()
		local n = b:GetAttribute("GiftBoxHits") or 0
		if n > hits then hits, moved = n, tick()
		elseif tick() - moved > 1.8 then
			way, moved, tries = way % 3 + 1, tick(), tries + 1
			if tries >= 3 then break end
			hold(spot())
		end
		task.wait(swing(b))
	end
	if off() then return end
	if idle(b) then
		if wrongArm() then skipUntil[b] = tick() + 1 way = 1 note("手上不是选的武器,换好再打这个盒子") return end
		skipUntil[b] = tick() + 40
		note("这个盒子打不动,先放 40 秒")
		return
	end
	X.Boxes = X.Boxes + 1
	local flag = b.Parent and b:GetAttribute("GiftBoxMob")
	if not flag then return end
	local f = workspace:FindFirstChild("Enemies")
	if f then
		local old = {}
		for _, m in ipairs(f:GetChildren()) do old[m] = true end
		task.spawn(function()
			local t1 = tick()
			while X.Live and tick() - t1 < 6 do
				for _, m in ipairs(f:GetChildren()) do
					if not old[m] then
						local h = alive(m)
						if h then
							old[m] = true
							if (h.Position - mid).Magnitude < 45 then fromBox[m] = true end
						end
					end
				end
				task.wait(0.2)
			end
		end)
	end
	hunt = { At = mid, T = tick(), Tries = 0, Born = tick() }
	X.Say = "等怪出来"
	t0 = tick()
	while not off() and tick() - t0 < 2.2 do
		local m = giftMob(mid, 60)
		if m then fight(m) return end
		task.wait(0.03)
	end
	if not off() then hunt = nil end
end
local function finishHunt()
	local h = hunt
	local r = body()
	if not h or not r then return false end
	if tick() - h.T > 120 or h.Tries >= 4 then hunt = nil return false end
	local far_ = (r.Position - h.At).Magnitude > 60
	if far_ then
		h.Tries = h.Tries + 1
		X.Say = "回去打剩下的怪"
		local ok = TweenLib.MoveTo(toward(h.At + Vector3.new(0, 20, 0)), function() return off() or X.Riding() or giftMob(h.At, 120) ~= nil end, 20, (r.Position - h.At).Magnitude / 100 + 30)
		if off() or X.Riding() then return true end
		if not ok and giftMob(h.At, 120) == nil then return true end
		h.T = math.max(h.T, tick() - 100)
	end
	local t0 = tick()
	local wait_ = far_ and 1 or math.max(2 - (tick() - (h.Born or 0)), 0.1)
	repeat
		local m = giftMob(h.At, 120)
		if m then fight(m) return true end
		task.wait(0.03)
	until off() or tick() - t0 > wait_
	if not off() then hunt = nil end
	return true
end

note = function(...)
	local t = {}
	for i, v in ipairs({ ... }) do t[i] = tostring(v) end
	if #X.Log >= 400 then table.remove(X.Log, 1) end
	do X.Log[#X.Log + 1] = string.format("%.1f %s", tick() - X.T0, table.concat(t, " ")) end
end
X.T0 = tick()
local MOUTHS = {}
for x, y, z in ([[
-1016.8,59.2,-14457.1 -997.2,50.6,-14333.5 -925.3,43.7,-14341.5 -1034.9,59.4,-14659 -970.3,53.8,-14753.1 -1053.4,82.3,-14754.6
-926.7,43.6,-14562.4 -871.6,52.5,-14678.8 -917.7,44.8,-14447.7 -845.9,68,-14628.1 -814.3,50.6,-14499.4 -1296,59.9,-14520.2
-1239.9,78.4,-14768.4 -1192.1,68.1,-14476 -1358.5,69.8,-14621.7 -1293,59.9,-14558.4 -1264.8,52.7,-14426.1]]):gmatch("(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+)") do
	MOUTHS[#MOUTHS + 1] = Vector3.new(tonumber(x), tonumber(y), tonumber(z))
end
local VASE, CANNON, BUTTON = Vector3.new(-14.3, 3.4, 42.5), Vector3.new(28.7, 18.7, 65.4), Vector3.new(3.1, 4.4, 90.3)
local KING = Vector3.new(4.5, 3.2, 36.5)
local GLOBE, OUTSIDE = Vector3.new(-31, -4.5, 65.5), Vector3.new(-20.5, 2, 65.9)
local SHOTS = { [0] = "Hit", "Hit", "Broken", "Freed" }
local function flat(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2) end
local room, resting, closed = nil, {}, 0
local WAIT = { Say = 1, Reply = 1.3, Late = 2.2, Grab = 0.8, Hop = 0.7, Reveal = 3.4, Grow = 0.6, Try = 3.7, Inspect = 1.5, Rage = 2, Hook = 2.3, Show = 1, Toss = 2, Cradle = 2.3, Chuckle = 2.8 }
local function spot(v)
	local e = room and room.Exit or X.LastExit
	return e and e.Position + v or Vector3.new(0, -1e5, 0)
end
function X.Riding() return room ~= nil and not room.Out end
local function newRoom() room = { T = tick(), Last = tick(), Tries = 0, Step = 0, Owe = {} } return room end
local function send(...)
	local e = rem("ChristmasEvent")
	if e then e:FireServer(...) end
end
local function answer(r, id, v, after)
	task.delay(after, function()
		if room ~= r then return end
		if off() then r.Owe[#r.Owe + 1] = { id, v } return end
		note("回", id, v)
		send("RoomHouse", id, v)
	end)
end
local function quick(r, id, v, slow, often)
	local step = r.Step
	answer(r, id, v, 0)
	for _, t in ipairs(often and { 0.25, 0.5, 0.75, 1, 1.25, 1.6, 2, 2.6, 3.2 } or { math.max(slow, 0.9), slow + 2.5 }) do
		task.delay(t, function()
			if room == r and r.Step == step and not off() then
				note("补一次", id)
				send("RoomHouse", id, v)
			end
		end)
	end
end
local function myRoomPart(name, model)
	local m = workspace:FindFirstChild("Map")
	local f = m and m:FindFirstChild("ChristmasChimneyRooms")
	local r, best, bd = body(), nil, 200
	for _, o in ipairs(f and r and f:GetChildren() or {}) do
		local p = o:FindFirstChild(name)
		local q = p and (p:IsA("BasePart") and p or model and p:FindFirstChildWhichIsA("BasePart", true))
		local d = q and (q.Position - r.Position).Magnitude
		if d and d < bd then best, bd = p, d end
	end
	return best
end
local function sit(how, seat)
	local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
	local e = net and net:FindFirstChild("RE/ServerSeat")
	if e then e:FireServer(how, seat) end
	local _, h = body()
	if h and how == "Stand" then h.Sit = false end
end
local function stepTo(r, to)
	if r.NoTp or off() then return end
	local me = body()
	local at = to + Vector3.new(0, 1, 0)
	if not me or me.Anchored or (me.Position - at.Position).Magnitude > TweenLib.TpDist then return end
	note("tp 到指定的地方")
	TweenLib.CancelTweenOnly()
	TweenLib.Unhold()
	task.spawn(function()
		for _ = 1, 3 do
			local b = body()
			if room ~= r or off() or not b then return end
			b.CFrame = at
			b.AssemblyLinearVelocity, b.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			task.wait()
		end
	end)
end
local FX = {}
local function globeRoom()
	local m = workspace:FindFirstChild("Map")
	local f = m and m:FindFirstChild("ChristmasChimneyRooms")
	local me = body()
	for _, o in ipairs(f and me and f:GetChildren() or {}) do
		local g = o:FindFirstChild("SnowGlobe")
		local b = g and g:FindFirstChild("Bubble")
		local dome = b and b:FindFirstChild("Dome")
		local n = o:FindFirstChild("Luxury Boat Dealer")
		local h = n and n:FindFirstChild("HumanoidRootPart")
		if dome and h and (dome.Position - me.Position).Magnitude < 200 then return dome, h end
	end
end
function FX.Deck()
	local ps = LP:FindFirstChild("PlayerScripts")
	local c = ps and ps:FindFirstChild("ChristmasLocal")
	local fx = c and c:FindFirstChild("HouseFx")
	local g = fx and fx:FindFirstChild("SnowGlobe")
	local ups = getupvalues or debug and debug.getupvalues
	if not g or not ups then return end
	if not FX.Mod then
		FX.Mod = require(g)
		FX.Glass, FX.Captive = require(g:FindFirstChild("Glass")), require(g:FindFirstChild("Captive"))
	end
	for _, v in pairs(ups(FX.Mod.Grow)) do
		local show = type(v) == "table" and rawget(v, "Show")
		if type(show) == "table" and type(show.Deck) == "table" then return show.Deck end
	end
end
function FX.Shot(n)
	local ok, err = pcall(function()
		local k = FX.Deck()
		if not k then return end
		if n < 2 then
			k.Hits = n + 1
			k.Captive.Jolted = os.clock()
			FX.Glass.crack(k.Glass, n + 1)
		elseif n == 2 then
			k.Hits = 3
			FX.Glass.burst(k.Glass)
		else
			local p = k.Captive
			p.Goal, p.Ducking, p.Running, p.Free = nil, false, false, true
			p.Look = Vector3.new(0.18, 0, -0.98).Unit
			FX.Captive.put(p, k.Glass.Base, Vector3.new(29.8, 0, -3))
			FX.Out = true
		end
	end)
	if not ok and not FX.Bad then FX.Bad = true note("雪花球画面", err) end
end
function FX.Free()
	pcall(function()
		local dome, h = globeRoom()
		if not dome or flat(h.Position, dome.Position) > 16 then return end
		local base = dome.CFrame * CFrame.new(0, -13.2, 0)
		local at = base * Vector3.new(29.8, 2.35, -3)
		h.CFrame = CFrame.lookAt(at, base * Vector3.new(29.98, 2.35, -3.98))
		note("把球里的人放出来")
	end)
end
local function heard(what, a, b, c, d)
	if what == "ChimneyArrive" then
		if a == "Ride" then
			TweenLib.Cancel()
			local r = newRoom()
			r.Exit = typeof(c) == "CFrame" and c or nil
			r.Walk = typeof(b) == "CFrame" and r.Exit and r.Exit.Position + Vector3.new(0, 5, 22) or nil
			X.LastExit = r.Exit
			note("进房间")
		elseif a == "Pop" and room then room.Out = true end
	elseif what == "ChimneyCancel" then
		X.CancelAt = tick()
		note("服务器不让跳", a)
	elseif what == "ChimneyLeave" and room then
		room.Gone = true
		TweenLib.Cancel()
	elseif what == "ChimneyRest" and typeof(a) == "Instance" then
		resting[a] = tonumber(b)
		for i, p in ipairs(MOUTHS) do if (a.Position - p).Magnitude < 12 then resting[i] = tonumber(b) end end
	elseif what == "RoomFx" and a == "Candy" and room and typeof(b) == "Vector3" and (tonumber(c) or 0) >= 10 then
		local me = body()
		if me and (me.Position - b).Magnitude < 150 then room.Pay = room.Pay or tick() end
	elseif what == "RoomScene" and room then
		local r = room
		r.Last = tick()
		if a == "Ring" or a == "Free" then r.Landed = true end
		if a == "Ring" or a == "Free" or a == "Finish" or a == "End" then r.Step = r.Step + 1 end
		if a == "Ring" then
			if type(c) == "table" and typeof(c.Spot) == "CFrame" then
				local who = type(c.Parts) == "table" and c.Parts[1]
				r.Ring = { Id = b, At = c.Spot.Position, R = tonumber(d) or 5, T = tick(), Npc = typeof(who) == "Instance" and who or nil }
				r.Main = r.Ring.Npc or r.Main
				note("圈", b, r.Ring.R)
				if r.House == "SnowGlobe" and r.Fired == 4 then FX.Free() end
			else r.Ring = nil end
		elseif a == "Free" then
			if typeof(c) == "CFrame" then r.Exit, X.LastExit = c, c end
			r.Busy = false
			if r.Done and not r.Gone then r.GoneAt, r.Again = nil, nil end
		elseif a == "Hold" or a == "Walk" then
			r.Busy = true
			local to = a == "Walk" and b or c
			if typeof(to) == "CFrame" then stepTo(r, to) end
		elseif a == "Finish" then
			if typeof(b) == "CFrame" then r.Exit = b end
			r.Done, r.Fin = true, true
			note("做完了")
		elseif a == "Objective" and type(b) == "string" then
			note("要做", b)
			if b:find("All done", 1, true) then r.Done, r.Fin = true, true end
			if b:find("Dodge", 1, true) then r.Dodge = true end
			r.Fired = tonumber(b:match("red X.-(%d)/%d")) or r.Fired
		elseif a == "End" then r.Out = true end
	elseif what == "RoomHouse" and type(b) == "string" then
		if not room then return end
		local r, id = room, c
		r.House, r.Last = a, tick()
		if b == "Guide" then
			r.Ring, r.Seat = nil, tick()
			note("去坐大炮")
		elseif b == "Shake" then
			r.Cannon = nil
			sit("Stand")
		elseif b == "Press" or b == "Calm" or b == "Alarm" and d == false then r.Button = nil
		elseif b == "Tired" then r.Dodge = nil
		elseif b == "Lash" then r.Dodge = true
		elseif b == "Hits" or b == "Alarm" then r.Button = true end
		if type(id) ~= "number" then return end
		r.Step = r.Step + 1
		note(a, b, id, type(d) == "string" and d or "")
		if b == "Cannon" then
			local n = math.min(r.Fired or 0, 3)
			r.Cans = (r.Cans or 0) + 1
			r.Seat, r.Cannon = nil, id
			if n == 0 and (r.Skip or 0) < 2 then
				r.Skip = (r.Skip or 0) + 1
				task.spawn(function() FX.Shot(2) FX.Shot(3) end)
				quick(r, id, SHOTS[3], 1.05, true)
				return
			end
			r.Fired = n + 1
			task.spawn(FX.Shot, n)
			if r.Cans > 9 then answer(r, id, SHOTS[n], 1.05)
			else quick(r, id, SHOTS[n], 1.05, n >= 2) end
		elseif b == "Lash" then
			local t = type(d) == "table" and d or {}
			local n = type(t.Chains) == "table" and #t.Chains / 2 or 1
			answer(r, id, false, (tonumber(t.Tell) or 1.2) + (tonumber(t.Step) or 0) * math.max(n - 1, 0) + 0.25)
		elseif b == "Hits" then answer(r, id, 0, tonumber(d) or 1.5)
		elseif b == "Errand" then
			r.Errand, r.Broke = { Id = id, T = tick() }, true
		elseif WAIT[b] then
			if b == "Grow" then r.Fired = 4 task.delay(0.7, FX.Free) end
			quick(r, id, true, WAIT[b], b == "Late" or b == "Show" or b == "Grab" or b == "Toss" or b == "Hop" or b == "Cradle" or b == "Chuckle")
			if b == "Say" or b == "Reply" then r.Who = r.Who or type(d) == "string" and d or nil end
		else
			local mark = r.Last
			task.delay(6, function()
				if room == r and r.Last == mark then
					answer(r, id, true, 0)
					task.wait(4)
					if room == r and r.Last == mark then answer(r, id, "Passed", 0) end
				end
			end)
		end
	end
end
task.spawn(function()
	local rs = RS:WaitForChild("Remotes", 60)
	local e = rs and rs:WaitForChild("ChristmasEvent", 60)
	if not e or not X.Live then return end
	on(e.OnClientEvent, function(...)
		local ok, err = pcall(heard, ...)
		if not ok then note("出错", err) end
	end)
end)
local function askSanta()
	X.AskAt = tick()
	local r = rem("ChristmasSanta")
	local ok, v = pcall(function() return r:InvokeServer("Status") end)
	if ok and type(v) == "table" then
		X.LeftSend, X.Reset, X.Socks = tonumber(v.Left), tonumber(v.Reset), tonumber(v.Owned) or 0
		note("圣诞老人", "还能送", v.Left, "袜子", v.Owned)
	end
end
function X.Count(name, have)
	local t, all, was = {}, true, X.TreeFull
	for _, it in ipairs(X.Mats or {}) do
		if it[1] == name then it[2] = have end
		local sock = it[1]:find("Stocking", 1, true)
		if sock then X.Socks = it[2] end
		t[#t + 1] = (sock and "袜" or "球") .. math.min(it[2], it[3]) .. "/" .. it[3]
		if it[2] < it[3] then all = false end
	end
	if #t == 0 then return end
	X.Tree, X.TreeFull = table.concat(t, " "), all
	if all and not was then
		note("材料齐了", X.Tree)
		if name then X.TreeAt = nil end
	end
end
local function askTree()
	local r = rem("ChristmasTreeElf")
	local ok, v = pcall(function() return r:InvokeServer("Status") end)
	if not ok or type(v) ~= "table" or type(v.Items) ~= "table" then return end
	X.Mats = {}
	for _, it in ipairs(v.Items) do X.Mats[#X.Mats + 1] = { tostring(it.Item), tonumber(it.Have) or 0, tonumber(it.Need) or 0 } end
	X.Count()
	X.TreeOpen = v.Open == true
	X.KrState = type(v.Fight) == "string" and v.Fight or type(v.Fight) == "table" and tostring(v.Fight.State or v.Fight.Status or v.Fight[1]) or nil
end
local function canSend()
	if not Cfg.Deliver or tick() < closed then return false end
	if X.AskAt == nil or X.Reset and clock() > X.Reset + 2 and tick() - X.AskAt > 20 or tick() - X.AskAt > 600 then askSanta() end
	return X.LeftSend ~= nil and X.LeftSend > 0
end
local function mouthAt(p)
	for _, m in ipairs(CS:GetTagged("ChristmasChimneyMouth")) do
		if m:IsDescendantOf(workspace) and (m.Position - p).Magnitude < 12 then return m end
	end
end
local function chimney(pos)
	local best, bd, used = nil, math.huge, {}
	local function try(at, m, key)
		if m then used[m] = true end
		if (resting[key] or 0) >= clock() or m and ((resting[m] or 0) >= clock() or m:GetAttribute("Open") == false) then return end
		local d = (at - pos).Magnitude + (m and 0 or 1000 * math.min(X.NoMouth or 0, 1))
		if d < bd then best, bd = { At = at, Key = key }, d end
	end
	for i, p in ipairs(CURRENT_SEA == 3 and MOUTHS or {}) do try(p, mouthAt(p), i) end
	for _, m in ipairs(CS:GetTagged("ChristmasChimneyMouth")) do
		if not used[m] and m:IsDescendantOf(workspace) then try(m.Position, m, m) end
	end
	return best
end
local function mine()
	local f = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(f and f:GetChildren() or {}) do
		if m:GetAttribute("LocalEnemy") == LP.Name and alive(m) and not skipped(m) then return m end
	end
end
local function go(at, near)
	local here = body()
	local want = typeof(at) == "CFrame" and at.Position or at
	if not (room and room.NoTp) and here and (here.Position - want).Magnitude <= TweenLib.Near() then
		if off() or room == nil or room.Out or room.Gone then return false end
		local to = typeof(at) == "CFrame" and at or CFrame.new(at)
		hold(to)
		local t0 = tick()
		while not off() and room and not room.Gone and tick() - t0 < 0.12 do task.wait(0.03) end
		local me = body()
		if me and (me.Position - to.Position).Magnitude < 12 then return true end
		if not me or room == nil or room.Gone then return false end
	end
	local tp = TweenLib.TpDist
	if room and room.NoTp then TweenLib.TpDist = 0 end
	local ok = TweenLib.MoveTo(typeof(at) == "CFrame" and at or CFrame.new(at), function() return off() or room == nil or room.Out or room.Gone end, near or 4, 15)
	TweenLib.TpDist = tp
	return ok
end
local function front(npc)
	local b = npc.CFrame
	local look = b.LookVector
	if math.abs(look.Y) > 0.7 then look = Vector3.new(b.UpVector.X, 0, b.UpVector.Z) end
	local pos = b.Position + look * 3 + Vector3.new(0, 3, 0)
	return CFrame.lookAt(pos, Vector3.new(b.Position.X, pos.Y, b.Position.Z))
end
local function npcIn(name)
	local m = workspace:FindFirstChild("Map")
	local f = m and m:FindFirstChild("ChristmasChimneyRooms")
	local me = body()
	for _, o in ipairs(f and me and f:GetChildren() or {}) do
		local n = o:FindFirstChild(name)
		local h = n and n:FindFirstChild("HumanoidRootPart")
		if h and (h.Position - me.Position).Magnitude < 150 then return h end
	end
end
local BOSS = { RichMan = "Spoiled Rich Man", SnowGlobe = "Luxury Boat Dealer", Inspector = "Chimney Inspector", Zioles = "Zioles" }
local function talker(r)
	local npc = r.Ring and r.Ring.Npc or r.Main
	if npc and npc:IsDescendantOf(workspace) then return npc end
	npc = BOSS[r.House] and npcIn(BOSS[r.House]) or r.Who and npcIn(r.Who) or nil
	if npc == nil and r.Ring then
		local m = workspace:FindFirstChild("Map")
		local f = m and m:FindFirstChild("ChristmasChimneyRooms")
		local bd = r.Ring.R + 8
		for _, o in ipairs(f and f:GetChildren() or {}) do
			for _, n in ipairs(o:GetChildren()) do
				local h = n:FindFirstChild("HumanoidRootPart")
				local d = h and (h.Position - r.Ring.At).Magnitude
				if d and d < bd then npc, bd = h, d end
			end
		end
	end
	r.Main = npc
	return npc
end
local function myRoom()
	local m = workspace:FindFirstChild("Map")
	local f = m and m:FindFirstChild("ChristmasChimneyRooms")
	local r = body()
	for _, o in ipairs(f and r and f:GetChildren() or {}) do
		local a = o:FindFirstChild("GiftAnchor")
		if a and (a.Position - r.Position).Magnitude < 150 then return o, a end
	end
end
local function vase(r)
	local o = myRoom()
	local ming = o and o:FindFirstChild("RichManMing")
	local part = ming and (ming:FindFirstChild("MingVase") or ming:FindFirstChildWhichIsA("BasePart", true))
	X.Say = "打花瓶引开管家"
	if not part then
		go(spot(VASE))
		hold(CFrame.new(spot(VASE)))
		return false
	end
	equip()
	local how = ({ 0, 1, 0, 1, 2 })[r.Tries % 5 + 1]
	local at = how == 0 and flat(spot(VASE), part.Position) < 14 and spot(VASE) or part.Position + Vector3.new(0, 1, how == 0 and 5 or 4)
	local face = CFrame.lookAt(at, Vector3.new(part.Position.X, at.Y, part.Position.Z))
	local parts = { part }
	if how == 1 then
		for _, p in ipairs(ming:GetDescendants()) do if p:IsA("BasePart") and p ~= part then parts[#parts + 1] = p end end
	end
	note("打花瓶", how)
	go(face)
	hold(face)
	for i = 1, 5 do
		if off() or room ~= r or r.Errand then break end
		equip()
		if how == 2 then
			pcall(function()
				local v = game:GetService("VirtualUser")
				v:CaptureController()
				v:ClickButton1(Vector2.new(-1, 1))
			end)
			task.wait(0.15)
		else TweenLib.HitParts(parts, 0.4, i % 4 + 1) end
		local t0 = tick()
		while r.Errand == nil and room == r and not off() and tick() - t0 < 0.3 do task.wait(0.03) end
	end
	return true
end
local function noBox(r)
	local hid, watch, seen = {}, {}, nil
	local function shut(o)
		if o.Enabled then hid[o] = true o.Enabled = false end
	end
	local function hook(g)
		seen = g
		local function one(o)
			if not o:IsA("ScreenGui") then return end
			shut(o)
			watch[#watch + 1] = o:GetPropertyChangedSignal("Enabled"):Connect(function() if o.Enabled then shut(o) end end)
		end
		one(g)
		for _, o in ipairs(g:GetDescendants()) do one(o) end
		watch[#watch + 1] = g.DescendantAdded:Connect(function(o) pcall(one, o) end)
	end
	while running() and room == r and not r.Out do
		pcall(function()
			local p = LP:FindFirstChildOfClass("PlayerGui")
			local g = p and p:FindFirstChild("DialogueGui")
			if g and g ~= seen then hook(g) end
			if g then shut(g) end
		end)
		RunS.Heartbeat:Wait()
	end
	for _, c in ipairs(watch) do pcall(function() c:Disconnect() end) end
	for o in pairs(hid) do pcall(function() o.Enabled = true end) end
end
local function around(r, at)
	local me = body()
	if not me or not r.Exit or math.abs(me.Position.Z - at.Z) < 14 then return end
	local side = r.Exit.Position.X + (me.Position.X >= r.Exit.Position.X and 45 or -45)
	note("从墙外面绕过摆锤")
	X.Say = "绕过摆锤"
	for _, v in ipairs({ Vector3.new(side, at.Y, me.Position.Z), Vector3.new(side, at.Y, at.Z) }) do
		if not r.Button or room ~= r or off() then return end
		go(v, 1)
	end
end
local function inRoom()
	TweenLib.TpDist, TweenLib.Soft = 100, false
	if room == nil then
		local t0 = tick()
		while not off() and room == nil and tick() - t0 < 2.5 and inside() do
			if myRoom() then break end
			task.wait(0.1)
		end
		if room == nil and inside() and not off() and not myRoom() then
			note("掉到地图下面了,重生")
			local _, h = body()
			if h then h.Health = 0 end
			task.wait(6)
			return
		end
	end
	local r = room or newRoom()
	r.Exit = r.Exit or X.LastExit
	if r.Paused then
		r.T, r.Last, r.GoneAt, r.Again, r.Paused = tick(), tick(), nil, nil, nil
		if r.Ring then r.Ring.T = tick() end
	end
	for _, o in ipairs(r.Owe) do
		note("补回", o[1], o[2])
		send("RoomHouse", o[1], o[2])
	end
	r.Owe = {}
	speed()
	task.spawn(noBox, r)
	local c0, freed = X.Candy, false
	local function release() if not freed then freed = true TweenLib.Cancel() end end
	local function park()
		if r.Gone or r.Done or r.Cannon or not r.Landed and tick() - r.T < 6 then return end
		if r.Talked then
			release()
			return
		end
		local me = body()
		if me and r.Exit and flat(me.Position, r.Exit.Position) < 14 then
			note("离开出口")
			go(r.Exit.Position + Vector3.new(0, 5, 22), 2)
			r.Parked = nil
		end
		if freed == true or not r.Parked then hold() end
		r.Parked, freed = true, nil
	end
	while running() and body() and not r.Out and tick() - r.T < 200 do
		if room ~= r then break end
		X.Say = "送礼物 " .. (r.House or "")
		local at_ = body()
		if at_ and r.Exit and not r.Gone and at_.Position.Y < r.Exit.Position.Y - 12 then
			note("掉到地板下面,拉回来")
			hold(CFrame.new(r.Exit.Position + Vector3.new(0, 5, 22)))
		end
		local m = mine()
		if X.Candy then
			local add = X.Candy - (r.Candy or X.Candy)
			if add >= 10 then r.Pay = r.Pay or tick() end
			r.Candy = X.Candy
		end
		if X.Candy and c0 and X.Candy > c0 and not r.Paid then
			r.Paid = tick()
			X.Sent = X.Sent + 1
			note("拿到糖果", X.Candy - c0, r.House)
		end
		if r.Pay and not r.Done then
			r.Done = true
			if not r.Paid then
				r.Paid = tick()
				X.Sent = X.Sent + 1
				note("拿到报酬", r.House)
			end
			TweenLib.Cancel()
		end
		if r.Paid and not r.Done and tick() - math.max(r.Paid, r.Last) > 15 and tick() - r.T > 25 and not m and not r.Ring then r.Done = true end
		if tick() - r.Last > ((r.House or r.Ring) and 35 or 20) and not m and not r.Done then
			note("卡住了,出去", r.House)
			if X.AuraUsed and X.AuraUsed > r.T then X.NoAura = true end
			r.Done, r.Stuck = true, true
		end
		if m and not r.Pay then
			r.Last = tick()
			fight(m)
			r.Last, freed = tick(), false
		elseif r.Done then
			X.Say = "从烟囱出去"
			if not r.Exit then
				local _, h = body()
				if h then h.Health = 0 end
				task.wait(6)
				break
			end
			local out = CFrame.new(r.Exit.Position + Vector3.new(0, 3.5, 0))
			if r.Gone then freed = nil
			elseif r.GoneAt == nil then
				r.GoneAt = tick()
				go(out, 1)
				if not r.Gone then hold(out) end
			elseif tick() - r.GoneAt > 14 then
				note("出不去,重生")
				local _, h = body()
				if h then h.Health = 0 end
				task.wait(6)
				break
			elseif tick() - r.GoneAt > 2.5 and not r.Again then
				r.Again, freed = true, false
				go(r.Exit.Position + Vector3.new(0, 3.5, 6))
				go(out, 1)
				release()
			end
		elseif r.Errand then
			local e = r.Errand
			X.Say = "等管家去扶花瓶"
			freed = false
			local king = r.Ring and r.Ring.At or spot(KING) - Vector3.new(0, 5, 0)
			local gate = r.Exit and r.Exit.Position or king - Vector3.new(0, 0, 80)
			local back = Vector3.new(gate.X - king.X, 0, gate.Z - king.Z).Unit
			local away = king + back * 19 + Vector3.new(0, 5, 0)
			local out, into = r.Ring and king + back * 10.9 + Vector3.new(0, 5, 0) or away, king + back * 7 + Vector3.new(0, 6.5, 0)
			local function look(v) return CFrame.lookAt(v, Vector3.new(king.X, v.Y, king.Z)) end
			local function same() return running() and body() ~= nil and room == r and r.Errand == e and not off() end
			local slow = Cfg.KingLate or (r.Early or 0) > 0
			local need = 5.7 + math.max((r.Early or 0) - 1, 0) * 1.7
			local guard = npcIn("Butler")
			local from, was, still = guard and guard.Position, guard and guard.Position, tick()
			if tick() - e.T < 9.5 then
				go(look(out), 1)
				if same() then hold(look(out)) end
				while same() and tick() - e.T < need do
					if not slow and guard and guard.Parent then
						local p = guard.Position
						if flat(p, was) > 0.4 then was, still = p, tick() end
						if flat(p, from) > 15 and tick() - still > 0.25 and tick() - e.T > 1.2 then break end
					end
					task.wait(0.03)
				end
			end
			local step, t0, asks = r.Step, tick(), 0
			if same() and t0 - e.T < 11 then
				X.Say = "去国王那里"
				note("管家走开了,过去", e.Id, string.format("%.1f", t0 - e.T), slow and "慢的" or "快的")
				hold(look(into))
				while same() and r.Step == step and tick() - t0 < 3 do
					if asks < 1 and tick() - t0 > 1 then
						asks = 1
						note("回", e.Id, "Passed")
						send("RoomHouse", e.Id, "Passed")
					end
					RunS.Heartbeat:Wait()
				end
			end
			if room == r and r.Errand == e and running() and not off() then
				if r.Step == step and t0 - e.T >= 11 then r.Errand, r.Broke = nil, nil
				elseif r.Step == step then
					r.Early = (r.Early or 0) + 1
					note("国王不认,重打花瓶", r.Early)
					if not slow then
						Cfg.KingLate = true
						X.Save()
					end
					r.Errand, r.Broke, r.HitAt = nil, nil, tick() + 4.5
					go(look(away), 1)
				else
					note("国王认了", string.format("%.1f", tick() - e.T))
					r.Errand = nil
				end
			end
			if room == r and r.Broke then
				r.Talked, freed = true, false
				release()
			end
		elseif r.Dodge and not r.Busy then
			X.Say = "躲铁链"
			TweenLib.CancelTweenOnly()
			TweenLib.Unhold()
			local me = body()
			local mid = me and flat(me.Position, spot(KING)) < 70 and spot(KING) or me and me.Position or spot(KING)
			local turn = me and math.atan2(me.Position.Z - mid.Z, me.Position.X - mid.X) or 0
			local hb = RunS.Heartbeat:Connect(function(dt)
				local b, _, c = body()
				if not b or not running() then return end
				turn = turn + 70 / 24 * dt
				local to = Vector3.new(mid.X + math.cos(turn) * 24, mid.Y + 14, mid.Z + math.sin(turn) * 24)
				local v = to - b.Position
				local m, step = v.Magnitude, 110 * dt
				b.CFrame = CFrame.new(m <= step and to or b.Position + v / m * step)
				b.AssemblyLinearVelocity, b.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
				TweenLib.Pass()
			end)
			conns[#conns + 1] = hb
			while r.Dodge and not r.Busy and room == r and not off() and not r.Out and tick() - r.Last < 20 do task.wait(0.05) end
			hb:Disconnect()
			r.Dodge, freed = r.Dodge and off() or nil, false
			hold()
		elseif r.Button and not r.Busy then
			X.Say = "按按钮关警报"
			local parts = {}
			local b = myRoomPart("InspectorButton", true)
			for _, p in ipairs(b and b:GetDescendants() or {}) do if p:IsA("BasePart") then parts[#parts + 1] = p end end
			if b and b:IsA("BasePart") then parts[#parts + 1] = b end
			local p = parts[1] and parts[1].Position or spot(BUTTON) + Vector3.new(0, 0, 3)
			local at = flat(spot(BUTTON), p) < 9 and spot(BUTTON) or p + Vector3.new(0, 1, -4)
			local me = body()
			if me and (me.Position - at).Magnitude > 1.5 then
				around(r, at)
				go(at, 1)
				hold(CFrame.lookAt(at, Vector3.new(p.X + 0.01, at.Y, p.Z)))
			end
			if r.Button and room == r and not off() then
				r.Press = (r.Press or 0) + 1
				if r.Press == 1 then note("按按钮", #parts) end
				equip()
				if #parts > 0 then TweenLib.HitParts(parts, 0.4, r.Press % 4 + 1) end
				if r.Press % 3 == 0 then pcall(function()
					local v = game:GetService("VirtualUser")
					v:CaptureController()
					v:ClickButton1(Vector2.new(-1, 1))
					for _, o in ipairs(b and b:GetDescendants() or {}) do
						if o:IsA("ProximityPrompt") and fireproximityprompt then fireproximityprompt(o)
						elseif o:IsA("ClickDetector") and fireclickdetector then fireclickdetector(o) end
					end
					if firetouchinterest and parts[1] then firetouchinterest(me, parts[1], 0) firetouchinterest(me, parts[1], 1) end
				end) end
				task.wait(0.4)
			end
		elseif r.Seat and not r.Busy then
			X.Say = "坐上大炮"
			local mark, seat = r.Seat, myRoomPart("CannonSeat")
			local _, h = body()
			local function wait(n)
				local t0 = tick()
				while r.Seat == mark and room == r and not off() and tick() - t0 < n do task.wait(0.05) end
				return r.Seat ~= mark or room ~= r or off()
			end
			if h and not h.Sit then
				go(seat and seat.Position + Vector3.new(0, 1.5, 0) or spot(CANNON), 1)
				if not h.Sit then TweenLib.Cancel() end
				freed = true
			end
			if not wait(0.4) and h and h.Parent then
				seat = seat or myRoomPart("CannonSeat")
				if seat and not h.Sit then
					note("帮它坐")
					pcall(function() seat:Sit(h) end)
				end
				if seat and not wait(0.4) then sit("Sit", seat) end
				wait(3)
			end
		elseif r.Ring and not r.Busy and tick() - r.Ring.T > 0.05 then
			local g = r.Ring
			freed = false
			if r.House == nil then
				local o = myRoom()
				if o and o:FindFirstChild("RichManMing") then r.House = "RichMan" end
			end
			if r.House == "RichMan" and not r.Broke and (r.Tries < 9 or (r.Asks or 0) >= 2) then
				if r.Tries >= 9 then r.Tries, r.Asks = 0, 0 end
				while r.HitAt and tick() < r.HitAt and r.Errand == nil and room == r and not off() do task.wait(0.05) end
				if r.Errand == nil and room == r and not off() and vase(r) then r.Tries = r.Tries + 1 end
				local t0 = tick()
				while r.Errand == nil and room == r and not off() and tick() - t0 < 0.4 do task.wait(0.03) end
			else
				local ball, out = spot(GLOBE), spot(OUTSIDE)
				local globe = flat(g.At, ball) < 6
				local who = not globe and talker(r)
				local at = globe and CFrame.lookAt(out, Vector3.new(ball.X, out.Y, ball.Z)) or who and front(who) or nil
				if who and flat(who.Position, g.At) > math.max(g.R, 5) + 3 then
					at = CFrame.lookAt(g.At + Vector3.new(0, 5, -3), Vector3.new(g.At.X, g.At.Y + 5, g.At.Z))
				end
				if at then
					go(at, 1)
					if r.Ring == g then hold(at) end
				end
				local t0 = tick()
				while r.Ring == g and not off() and room == r and tick() - t0 < 0.1 do task.wait(0.03) end
				if at and r.Ring == g and room == r and not off() then
					r.Asks = (r.Asks or 0) + 1
					if r.Asks == 5 then r.NoTp = true note("tp 不认,这一家改成飞") end
					note("回圈", g.Id)
					send("RoomRing", g.Id)
					t0 = tick()
					while r.Ring == g and not off() and room == r and tick() - t0 < 0.8 do task.wait(0.03) end
				end
				if at and r.Ring ~= g then
					r.Talked, freed, r.Asks = true, false, 0
					release()
				end
			end
		else
			park()
			local o, a = myRoom()
			local p = o and a and a:FindFirstChildOfClass("ProximityPrompt")
			if p and p.Enabled and not r.Busy and tick() - (r.Pressed or 0) > 2 then
				r.Pressed = tick()
				go(a.Position + Vector3.new(0, 2, -5), 1)
				hold(CFrame.new(a.Position + Vector3.new(0, 2, -5)))
				note("按", p.ActionText)
				pcall(function() if fireproximityprompt then fireproximityprompt(p) else p:InputHoldBegin() task.wait(0.2) p:InputHoldEnd() end end)
			end
		end
		task.wait(0.03)
	end
	if not running() and room == r and not r.Out and inside() then r.Paused = true return end
	if r.Out then X.JustOut, X.OutAt = true, tick() note("出来了") end
	if room == r then room = nil end
	speed()
	if not running() then return end
	local t0 = tick()
	while inside() and running() and tick() - t0 < 6 do task.wait(0.03) end
	t0 = tick()
	while running() and tick() - t0 < 1 do
		local b = body()
		if not b or not b.Anchored then break end
		RunS.Heartbeat:Wait()
	end
	X.FreeAt = tick()
	if not inside() then hold() end
	if r.Fin and not r.Paid then r.Paid, X.Sent = tick(), X.Sent + 1 end
	if r.Paid and X.LeftSend then X.LeftSend = math.max(X.LeftSend - 1, 0) end
	X.Bad = r.Paid and 0 or (X.Bad or 0) + 1
	if X.Bad >= 3 then closed, X.Bad = tick() + 600, 0 note("连着三次没送成,先打盒子") end
	if r.Paid and (X.LeftSend or 0) > 0 then
		task.spawn(function() task.wait(1) askSanta() end)
	else askSanta() end
	task.spawn(askTree)
end
local function arrived()
	local t0 = tick()
	while not off() and not inside() and tick() - t0 < 8 do task.wait(0.03) end
	if off() then return end
	if inside() then inRoom() else note("没进到房间") room = nil end
end
local ride = {}
task.spawn(function()
	local rs = RS:WaitForChild("Remotes", 60)
	local e = rs and rs:WaitForChild("ChristmasSleigh", 60)
	if not e or not X.Live then return end
	on(e.OnClientEvent, function(what, at)
		if what == "Begin" then
			ride.Begin = tick()
			TweenLib.Cancel()
		elseif what == "Arrive" and typeof(at) == "CFrame" then ride.To, ride.Arrive = at.Position, tick()
		elseif what == "Cancel" and not ride.Mine then ride.Cancel = tick() end
	end)
end)
local function rideCode()
	local fn, st
	local ok, err = pcall(function()
		local ups = getupvalues or debug and debug.getupvalues
		for _, v in pairs(ups(require(LP.PlayerScripts.ChristmasLocal.SleighRide).start)) do
			if type(v) == "table" then
				if type(rawget(v, "abort")) == "function" and type(rawget(v, "finish")) == "function" then fn = v end
				if type(rawget(v, "Generation")) == "number" then st = v end
			end
		end
	end)
	if fn and st then return fn, st end
	if not X.NoRideCode then
		X.NoRideCode = true
		note("拿不到雪橇的代码", ok and "" or tostring(err):sub(1, 90))
	end
end
local function dropRide(e, fn, st)
	local how
	if fn then
		local ok, err = pcall(function()
			local r = st.Ride
			if r then r.Home = CFrame.new(ride.To + Vector3.new(0, 1.5, 0)) end
			fn.abort(false)
		end)
		how = ok and "中断" or nil
		if not ok then note("中断出错", tostring(err):sub(1, 90)) end
	elseif firesignal then
		ride.Mine = true
		if pcall(firesignal, e.OnClientEvent, "Cancel") then how = "代叫" end
		task.delay(0.5, function() ride.Mine = nil end)
	end
	note("下雪橇", how or "执行器不支持,等它放完")
	if not how then return end
	for _, t in ipairs({ 0, 0.6, 2, 5.2 }) do
		task.delay(t, function() if X.Live then e:FireServer("Done") end end)
	end
end
local function sleigh()
	local e = rem("ChristmasSleigh")
	if not e then return false end
	local called = tick()
	X.Say = "坐雪橇去圣诞岛"
	ride.Begin, ride.To, ride.Arrive, ride.Cancel = nil, nil, nil, nil
	local locked, asked = nil, false
	local fn, st = rideCode()
	for i = 1, 2 do
		if i == 2 then TweenLib.Cancel() task.wait(1) end
		if off() then return false end
		e:FireServer("Call")
		local t0 = tick()
		while not ride.Begin and not off() and tick() - t0 < 1.5 do task.wait(0.1) end
		if ride.Begin then break end
	end
	note("雪橇", ride.Begin and "来了" or "没来")
	if not ride.Begin then return false end
	local t0 = tick()
	while not off() and tick() - t0 < 30 do
		if ride.Cancel and not ride.To then
			note("雪橇被取消", asked and "以后不催" or "")
			if asked and not X.NoHurry then
				X.NoHurry = true
				task.wait(1)
				return sleigh()
			end
			return false
		end
		local now_ = body()
		if locked == nil and now_ and now_.Anchored then locked = tick() end
		if locked and fn and not asked and not X.NoHurry and not ride.To and tick() - locked > 3.8 then
			asked = true
			note("催它出发")
			e:FireServer("Depart")
		end
		if ride.To then
			local w = tick()
			while not off() and not fn and tick() - w < 1.2 do
				local b = body()
				if b and (b.Position - ride.To).Magnitude > 150 and tick() - ride.Arrive > 0.25 then task.wait(0.12) break end
				task.wait()
			end
			dropRide(e, fn, st)
			local b, h = body()
			if h and h.Sit then h.Sit = false h.Jump = true end
			local at, t1 = CFrame.new(ride.To + Vector3.new(0, 12, 0)), tick()
			while not off() and tick() - t1 < 9 do
				hold(at)
				task.wait(0.1)
				TweenLib.Unhold()
				local t2, free = tick(), true
				while free and tick() - t2 < 0.26 do
					task.wait()
					local me = body()
					free = me ~= nil and not me.Anchored and (me.Position - at.Position).Magnitude < 10
				end
				if free then break end
			end
			hold(at)
			X.JustOut = true
			X.RideT = math.clamp(tick() - called, 6, 16)
			note(string.format("雪橇一共 %.1f 秒,其中下来 %.1f 秒", tick() - called, tick() - t1))
			return true
		end
		task.wait(0.03)
	end
	return ride.To ~= nil
end
local function pole()
	local w = workspace:FindFirstChild("_WorldOrigin")
	local l = w and w:FindFirstChild("Locations")
	local p = l and l:FindFirstChild("North Pole")
	return p and p.Position or CURRENT_SEA == 3 and Vector3.new(-1042, 23, -14511) or nil
end
function X.ByRide(pos, bd)
	local p = pole()
	if not p or tick() < (X.NoRide or 0) or not rem("ChristmasSleigh") or (p - pos).Magnitude < 1500 then return false end
	local ld = math.huge
	for _, b in ipairs(boxes()) do ld = math.min(ld, (b:GetPivot().Position - p).Magnitude) end
	local speed = math.max(TweenLib.LiveSpeed(), 50)
	local fly, go_ = bd / speed, (X.RideT or 8) + ld / speed
	if go_ + 1 >= fly then return false end
	note(string.format("坐雪橇去礼物盒:飞要 %.0f 秒,雪橇 %.0f 秒", fly, go_))
	return true
end
local function dive(m)
	local me = body()
	if not me then return false end
	local rot = TweenLib.RotOf(me.CFrame)
	TweenLib.Cancel()
	me.CFrame = CFrame.new(m.Position + Vector3.new(0, 5, 0)) * rot
	me.AssemblyLinearVelocity = Vector3.new(0, -25, 0)
	local t0 = tick()
	while not off() and room == nil and tick() - t0 < 0.6 do
		RunS.Heartbeat:Wait()
		local b = body()
		if not b then return false end
		if b.Anchored then return true end
		if b.Position.Y < m.Position.Y - 5 then break end
		b.CFrame = CFrame.new(m.Position.X, b.Position.Y, m.Position.Z) * rot
	end
	return room ~= nil
end
local function deliver()
	TweenLib.TpDist, TweenLib.Soft = 100, false
	local r = body()
	if not r then return end
	local c, p = chimney(r.Position), pole()
	local to = c and c.At or p
	if tick() > (X.NoRide or 0) and (to == nil or (to - r.Position).Magnitude > 1500) then
		if sleigh() then return end
		if off() then return end
		X.NoRide = tick() + 60
		r = body()
		if not r then return end
	end
	if not c and p and (p - r.Position).Magnitude > 500 then
		X.Say = "去圣诞岛送礼物"
		TweenLib.MoveTo(toward(p + Vector3.new(0, 90, 0)), function()
			local b = body()
			return off() or chimney(b.Position) ~= nil
		end, 30, (r.Position - p).Magnitude / 100 + 60)
		return
	end
	if not c then
		X.Wait = (X.Wait or 0) + 1
		if X.Wait > 60 then X.Wait, closed = 0, tick() + 300 return end
		hold()
		X.Say = "等烟囱"
		task.wait(0.5)
		return
	end
	X.Wait = 0
	room = nil
	X.Say = string.format("去跳烟囱(还能送 %d 次)", X.LeftSend or 0)
	local top = c.At + Vector3.new(0, 1.2, 0)
	if X.JustOut and (r.Position - top).Magnitude < 3000 then TweenLib.Trust() hold(CFrame.new(top))
	elseif not TweenLib.MoveTo(toward(top), function()
		local m = mouthAt(c.At)
		return off() or room ~= nil or m ~= nil and m:GetAttribute("Open") == false
	end, 4, (r.Position - c.At).Magnitude / 100 + 60) or room then return end
	X.JustOut = nil
	X.Doing = true
	if room then TweenLib.Cancel() return end
	hold(CFrame.new(top))
	local t1, m = tick(), mouthAt(c.At)
	while not m and not off() and room == nil and tick() - t1 < 2.5 do task.wait() m = mouthAt(c.At) end
	if off() then return end
	if room then TweenLib.Cancel() return end
	if not m then
		resting[c.Key] = clock() + 120
		X.NoMouth = (X.NoMouth or 0) + 1
		note("没有烟囱", c.Key)
		if X.NoMouth >= 8 then closed, X.NoMouth = tick() + 300, 0 end
		return
	end
	X.NoMouth = 0
	hold(CFrame.new(m.Position + Vector3.new(0, 1.2, 0)))
	local t2, sent, n = tick(), nil, 0
	local diving = false
	local from = math.max(t2 + 0.1, (X.FreeAt or 0) + 0.2)
	while not off() and room == nil and tick() - t2 < 8 do
		local b = body()
		if diving and b and not b.Anchored then
			diving, sent = false, nil
			from = tick() + 0.25
			hold(CFrame.new(m.Position + Vector3.new(0, 1.2, 0)))
		end
		if b and not diving and sent == nil and tick() >= from and (X.NoDive or 0) < 3 and n < 3 then
			n = n + 1
			diving = dive(m)
			if diving then
				sent, X.NoDive = tick(), 0
				note("游戏自己跳", n)
			else
				X.NoDive = (X.NoDive or 0) + 1
				note("掉下去没反应", n)
				hold(CFrame.new(m.Position + Vector3.new(0, 1.2, 0)))
				from = tick() + 0.12
			end
		elseif b and (b.Position - m.Position).Magnitude < 14 and tick() >= from and (sent == nil or tick() - sent > (diving and 2 or 1.1)) then
			sent, n = tick(), n + 1
			note("直接说跳", n)
			send("ChimneyJump", m, clock() - 0.4)
		end
		task.wait()
	end
	if room and sent then note(string.format("%.2f 秒进去", tick() - sent), X.OutAt and tick() - X.OutAt < 8 and string.format("出来到进去 %.2f 秒", tick() - X.OutAt) or "") end
	if room == nil and not off() then
		resting[m] = clock() + 60
		X.JumpBad = (X.JumpBad or 0) + 1
		note("跳不进去")
		if X.JumpBad >= 6 then closed, X.JumpBad = tick() + 120, 0 end
		return
	end
	if off() then return end
	X.JumpBad = 0
	resting[m] = math.max(resting[m] or 0, clock() + 20)
	arrived()
end

do
local function dataNum(name)
	local d = LP:FindFirstChild("Data")
	local v = d and d:FindFirstChild(name)
	local ok, x = pcall(function() return v.Value end)
	return ok and tonumber(x) or nil
end
local function fruits()
	local t = {}
	for _, c in ipairs({ LP:FindFirstChild("Backpack"), LP.Character }) do
		for _, o in ipairs(c and c:GetChildren() or {}) do
			if o:IsA("Tool") and not tostring(o.Name):find("Holiday Gift", 1, true) and (o:GetAttribute("OriginalName") or tostring(o.Name):find(" Fruit", 1, true)) then t[#t + 1] = o end
		end
	end
	return t
end
local function within(sec, fn, ...)
	local out, a = nil, table.pack(...)
	task.spawn(function() out = table.pack(pcall(fn, table.unpack(a, 1, a.n))) end)
	local t0 = tick()
	while not out and tick() - t0 < sec do task.wait(0.05) end
	if not out then return false, "没有回" end
	return table.unpack(out, 1, out.n)
end
local function flatText(v, depth)
	if type(v) ~= "table" then return tostring(v) end
	if (depth or 0) > 3 then return "…" end
	local t = {}
	for k, x in pairs(v) do
		if #t >= 14 then t[#t + 1] = "…" break end
		t[#t + 1] = (type(k) == "number" and "" or tostring(k) .. "=") .. flatText(x, (depth or 0) + 1)
	end
	return "{" .. table.concat(t, ", ") .. "}"
end
local TIER = {
	{ "Common", "白果", 0xE6E6E6, "Rocket Spin Blade Spring Bomb Smoke Spike" },
	{ "Uncommon", "蓝果", 0x4A90FF, "Flame Ice Sand Dark Eagle Diamond" },
	{ "Rare", "紫果", 0xA05CFF, "Light Rubber Ghost Magma" },
	{ "Legendary", "粉果", 0xFF6FB5, "Quake Buddha Love Creation Spider Sound Phoenix Portal Lightning Pain Blizzard" },
	{ "Mythical", "红果", 0xFF3B3B, "Gravity Mammoth T-Rex Dough Shadow Venom Gas Spirit Tiger Yeti Magnet Kitsune Control Dragon" },
}
local OLD = { Leopard = "Tiger", Rumble = "Lightning", Falcon = "Eagle", Chop = "Blade", Barrier = "Creation", Revive = "Ghost", String = "Spider", Door = "Portal", Kilo = "Rocket", Paw = "Pain", Bird = "Phoenix" }
local RANK = {}
for t, o in ipairs(TIER) do
	local k = 0
	for n in o[4]:gmatch("%S+") do k = k + 1 RANK[n] = { t, k } end
end
local function tidy(n)
	n = tostring(n):gsub(" Fruit$", ""):gsub("%s*%[.-%]%s*$", "")
	local half = #n % 2 == 1 and n:sub(1, (#n - 1) / 2) or nil
	if half and n == half .. "-" .. half then n = half end
	return OLD[n] or n
end
local info
local function rank(n)
	if RANK[n] then return RANK[n][1], RANK[n][2] end
	for k, v in pairs(RANK) do if (" " .. n .. " "):gsub("[%(%):]", " "):find(" " .. k .. " ", 1, true) then return v[1], v[2] end end
	if info == nil then local ok, v = pcall(function() return require(RS:FindFirstChild("FruitInfo")).List end) info = ok and type(v) == "table" and v or false end
	local r = info and (info[n] or info[n .. "-" .. n])
	r = type(r) == "table" and r.Rarity
	r = type(r) == "table" and r.Name or r
	for t, o in ipairs(TIER) do if r == o[1] or r == t - 1 then return t, 0 end end
	return 0, 0
end
local function stored()
	local out = {}
	local function put(n, c)
		n = tidy(n)
		out[n] = (out[n] or 0) + (tonumber(c) or 1)
	end
	pcall(function()
		local IRS, IC = require(RS:WaitForChild("ItemReplicationService", 2)), require(RS:WaitForChild("ItemConfig", 2))
		local items, k = IRS:GetItems(IRS.KEYS.QUANTITY), 0
		local function check(it)
			k = k + 1
			if k % 150 == 0 then task.wait() end
			if type(it) ~= "table" or (tonumber(it.Value) or 0) <= 0 then return end
			local good, c = pcall(function() return IC.match(it.ItemId):unwrap() end)
			if good and c and c.Display and c.Display.Category == "Blox Fruit" then put(c.Display.Name or c.Index and c.Index.StorageKey or it.ItemId, it.Value) end
		end
		if type(items) == "function" then for a, b in items do check(type(b) == "table" and b or a) end
		else for _, it in pairs(items) do check(it) end end
	end)
	if next(out) == nil then
		local list = invoke("getInventory")
		for _, it in pairs(type(list) == "table" and list or {}) do if type(it) == "table" and it.Type == "Blox Fruit" then put(it.Name, it.Count) end end
	end
	local L = {}
	for n, c in pairs(out) do
		local t, k = rank(n)
		L[#L + 1] = { n, c, t, k }
	end
	table.sort(L, function(a, b)
		if a[3] ~= b[3] then return a[3] > b[3] end
		if a[4] ~= b[4] then return a[4] > b[4] end
		return a[1] < b[1]
	end)
	return L
end
local function short(t, n)
	t = tostring(t)
	if #t <= n then return t end
	while n > 0 and (t:byte(n + 1) or 0) >= 128 and (t:byte(n + 1) or 0) < 192 do n = n - 1 end
	return t:sub(1, n) .. "…"
end
local ICON = "iVBORw0KGgoAAAANSUhEUgAAAGAAAABgCAYAAADimHc4AAAIqUlEQVR42u2d32tkRRbHP/f27dldCIEkG1DGJdn0jJmFRXzyQZb1QUR2no3MS1D8C5rOw/wLgZDkRX2bN4lvMvgqAXVB8BdINAQdgw6rmaC7iTsTTHr61j370FVtzd3b6U76/qhO34JiMjf3pqq+31NVp06dOuVRbPJ1jnS202XgL8DTwJPALPAYMA2M6WynI51/BvaB74FvgC+AHeDHM5SdW/IKKtMHJNbwJ4BngeeAZ4AaMJFSmYfALvAJ8AHwEfBDjAxP10e4oMkDKrFnM0AdeF9Lr8RyBIQ6K52jhPfs98175ruk9490mXVdBztVChLM3IAPgOvA7QTQQ6DVB9BnzYaYli4jTsZtXafgohFhAz8GvAZsxQBonSKpWeXIItt+vqXrONalDUMp9YFu1B2roaoA0HuRoaxnd3Sdg2HsDbbE/AP4NDbEKAdA75ZVbIj6VLdhKHqDLfWPA28NEfC9iHhLt8nZ3uBbP98A9qyGDBPwSUSY+u/ptiW12Ykh53fA67HJVS5Ittvyum6rE0OSmaRqwMfWcBNdIPDjk7XottZiGBQG/t/10v+iSX2v3rCv214ICVX978vAsSX5MiLZtPVYY2Bjkhv4N2KTlYxYttt8Iy8Sghj4akTBT9KSbmQ9HJk/vGAVHo0w+HE7k2hsMiHBqFt/A05Kye/aE040RqmqqGbB8WfgpxEe8/udE37SWKWyWDPmhUvA5yOo7ZxXO/pcYzaw2cKMZW+OkJ6f1jrhzUHnAzOGvVSCf24SXuo1H3g9xv0/Al8BU64ZoBxPZq/7P8BfgX/Hnvct/W+X4/7A88HbZ9WKzIvPl+CnRsLz/ZJgXEaq1t5tJgR4nie+74vv++J5Xu7g5FR+aO01Vy33l55azytZgl+pVPp6llXOuXyD4StJWpGX8PMfaHuS/Ul/mMnEGwQBMzNtl5y7d+8ShmG+tvT8yo80tv+i7el3rJ9LN+l/NQvp9zyv09UbjYbs7OxIs9mUZrMpOzs70mg0BMhsSOi3fPu9DHrBq6etDTz9i52YgSnV8XZjY0O6pY2Njc5wkCYIZyk/o3nBGC53NMZeN83nxSxsPUEQCCD1el1ERJrNpiilJIoiiaJIlFLy8OFDERFZX1/vfJMWCP2U32w2RUSkXq8/8k0GtqIXkzQi8593NVOttLt+tVqV3d1dUUqJUipRAg0Jq6urqZHQb/nm+e7urlSr1SyGopbG9t04Ab7lDn5s2bhTKdj3fQFkbm5OwjAUEZEoiroOA61WK1USTPm1Wq0DfFL55plSSmq12iPfprhvYLYxLxvsfUs3XQB+ryeM1B2PLl26RKVS6Us7CcOQRqPB6uoqYRhSqVTwPO8iOCmHGuMFa83V6QEfZqH9GCman5//P2k7LaXVExwagmxsP4zb1h4Hfk17+BmEgDRJcGQStrH91XJ17LiXZLLyHYSAtEhwQA1N6gUv2wS8kZXNf1AC0iShwIVY0l7BGzYBn2W115sGAVloR0EQSK1Wk1qtltVw02s98JkB/zHglyzG/zQJSJOEgo2BBuNfNPa8kBX4aROQtnZUqVRSN3uckYQXfOCps26XFZnSWCeY95VSKKXwPK+vNUoGW5ZPBcD8sK1obBIAlpaWCIIApRQipx/z9X0fpRQA4+PjANy/f7/zuyjKVQ7nAd7LcvPlPENQN1vRoMORqcvCwoJsbm7K/v6+7O/vy+bmpiwsLGRhfuilir6H9nrIzNvtvHNA2iSYeqysrHT9WysrK3mRYLD+Cn47z1XoJGye7e3tya1btx4Bd1ASjIazuLjYsbqGYdhZCYdh2LHELi4u5qEVRda5Mx64RMDBwYF4nifLy8upkWA0nu3tbVFKdayydgrDUJRSsr293dGMMtSODNYPyHq8OysBh4eHMjU1JYCsra0NTIKR5NnZ2c7vTyu/1WrJzMxMnvOBWwQcHBzI5ORkR/pWV1cHIqFarQogV69e7Ws/QETk2rVro03AxMTEIxbJQUnwPE8mJyfl4OCgLwLm5+dLAsy3g5KwtrYmgExNTcnh4aGTBDg3CRsCzEQ4KAnLy8vieZ5LPaAzCQeagDFXV70iglKKIAhYWloCoNFoEIYhQRD0tWK+efMm09PTnJycuNa8B84sxLr1ANt4dt6e0M+iLuce0FmI+cC9bq5yLveEtbW1joT3SgXYeHo2R/97zwe+GxYj3KAkOJi+84Gvh8kSOggJDqavfdq+60N1/OgCkGCw3vKBL4H/akchKUnIZfz3NOZf+rTDrnw7DBPxBSHBYPwtsG+6wsfDtC055CRENuaGgA8oLpTxqJHg2ZgbAv5J22u3Mqyxk4eEBNEYH2vMOxHE7/Gbo1BUNJC9NtaHmITIcoS7F3dPfyfLibhft5Hx8XEmJyfP9E3aJGToCm+wfSfJPb3QAxr2AYkrV64MbIs5q+3IlB+GoczNzeV2QANXjihl4Z+fRILZfHfpiJITh/Sy8s+3SVhfX++Q4NohPWeOqWbhn2+8IgBnj6niykHtrNxBjBC4dlC7DFXgUKiCMlhHAcE6ynA1joWrKQM2FRywqQxZlnPIsjJon6NB+8qwlTmFrSwDtzocuLUMXexA6OIyeHfBwbvL8PUOhK8vL3Bw4AKH8goTB64wobzEp/hLfMprrBy4xqq8yM2Bi9zKqwwduMqwvMzTofuFy+tsKS90HukLncsrzR3uDQHwGnAnoaGRQ5OrLRh3dJ2DYZH6fnrDmG7UVsIElzcZBvS4orCl6zg2jFLfT28wPeI6cBs4SljgtDKwMxl7TSthwXik63I9plIOrdT3SwTADFAH3k8gw5bU0NJIoj6AVtZ3Se8f6TLrug4UBbxXEBG+BZhJTwDPAs8Bz+iFzkRKZR4Cu8AntE+mfAT8EFMpPYssLjIB8fWDrxse37C+TNuT7GngSWCWdqDTaT1Gx+NbHOn8szYTfA98A3xB29PvxzOUnVv6H6xBARfQXDKfAAAAAElFTkSuQmCC"
local function hooked() return type(Cfg.Hook) == "string" and Cfg.Hook:match("^https://[%w%.]*discord[%w]*%.com/api/webhooks/%d+/[%w_%-]+$") ~= nil end
local function report(title, text, fruit)
	if not hooked() then return false, "没有网址" end
	local req = request or http_request or (syn and syn.request) or (http and http.request) or (fluxus and fluxus.request)
	if not req then return false, "执行器不支持" end
	local hand = {}
	for _, o in ipairs(fruits()) do hand[#hand + 1] = "`" .. tidy(o.Name) .. "`" end
	local list = stored()
	local groups, order = {}, {}
	for _, o in ipairs(list) do
		local g = groups[o[3]]
		if not g then
			g = {}
			groups[o[3]] = g
			order[#order + 1] = o[3]
		end
		g[#g + 1] = "`" .. o[1] .. "`" .. (o[2] > 1 and " ×" .. math.floor(o[2]) or "")
	end
	local fields = {
		{ name = "糖果", value = "**" .. tostring(X.Candy or "?") .. "**", inline = true },
		{ name = "身上的果", value = #hand > 0 and short(table.concat(hand, " "), 900) or "没有", inline = true },
	}
	for _, t in ipairs(order) do
		local o = TIER[t]
		if t == 0 or t >= 4 then
		fields[#fields + 1] = { name = o and o[2] or "其他", value = short(table.concat(groups[t], "  "), 1000), inline = false }
		end
	end
	local color = 1
	if fruit then
		local t = rank(tidy(fruit))
		if TIER[t] then text, color = TIER[t][2] .. " · " .. text, TIER[t][3] end
	end
	local function good(ok, r)
		local code = ok and type(r) == "table" and tonumber(r.StatusCode) or nil
		return ok and type(r) == "table" and (code == nil or code >= 200 and code < 300), code or r
	end
	local id = Cfg.Hook:match("/webhooks/(%d+)/")
	if Cfg.HookPic ~= id and not X.PicBad then
		local ok, r = within(15, req, { Url = Cfg.Hook, Method = "PATCH", Headers = { ["Content-Type"] = "application/json" }, Body = Http:JSONEncode({ name = "Nish", avatar = "data:image/png;base64," .. ICON }) })
		local fine, code = good(ok, r)
		note("Discord 换头像", fine, code)
		if fine then Cfg.HookPic = id X.Save() else X.PicBad = true end
	end
	local ok, r = within(12, req, { Url = Cfg.Hook, Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = Http:JSONEncode({ username = "Nish", embeds = { {
		title = title, description = text, color = color, fields = fields,
		footer = { text = LP.Name },
		timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
	} } }) })
	local fine, code = good(ok, r)
	note("Discord", fine, code)
	return fine, code
end
function X.TestHook()
	return report("连上了", "以后抽到的东西会发到这里。")
end
local SELLER = "Blox Fruit Gacha"
local gained, told, rolling_ = {}, {}, false
task.spawn(function()
	local e = RS:WaitForChild("Remotes", 60)
	e = e and e:WaitForChild("CommE", 60)
	if not e then return end
	on(e.OnClientEvent, function(what, it, why)
		if what == "ItemChanged" and type(it) == "table" and it.Name == "Christmas Stocking" then
			X.Socks, X.SockMax = tonumber(it.Count) or X.Socks, tonumber(it.MaxCount) or X.SockMax
		end
		if what == "ItemChanged" and type(it) == "table" and it.Type == "Holiday Gift" then X.GiftMax = tonumber(it.MaxCount) or X.GiftMax end
		if what == "ItemChanged" and type(it) == "table" and tonumber(it.Count) then pcall(X.Count, it.Name, tonumber(it.Count)) end
		if what == "ItemChanged" and type(it) == "table" and it.Name and it.Name ~= "Candy" and why ~= "equip" then gained[#gained + 1] = { tick(), tostring(it.Name), tostring(it.Type or "") } end
		if what == "Notify" and type(it) == "string" and it:find("nwrapped", 1, true) then X.Unwrapped = it:gsub("<Color=[^>]*>", ""):match("<([^<>]+)>") or "东西" end
		if what == "Notify" and type(it) == "string" and X.GiftSay then X.GiftSay(it) end
		if what == "Notify" and type(it) == "string" and rolling_ then
			local t = it:gsub("<Color=[^>]*>", "")
			local n = (t:find("btained", 1, true) or t:find("nlocked", 1, true) or t:find("eceived", 1, true)) and (t:match("<([^<>]+)>") or t:match("^%a+ (.+)$"))
			note("抽果时游戏说", t:sub(1, 120))
			if n then told[#told + 1] = { tick(), n, t:lower():find("background", 1, true) and "Background" or t:lower():find("title", 1, true) and "Title" or "" } end
		end
	end)
	local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
	for _, n in ipairs({ "RE/SpinGacha", "RE/GachaNetworkRE" }) do
		local r = net and net:FindFirstChild(n)
		if r then on(r.OnClientEvent, function(...)
			if not rolling_ then return end
			local L = {}
			for _, v in ipairs({ ... }) do L[#L + 1] = X.FlatText(v) end
			note(n, table.concat(L, " | "):sub(1, 900))
		end) end
	end
end)
local function backs()
	local f = RS.Remotes:FindFirstChild("GetProfileBackgroundList")
	if not f then return nil end
	local ok, L = within(4, function() return f:InvokeServer() end)
	if not ok or type(L) ~= "table" then return nil end
	local out = {}
	for k, v in pairs(L) do
		local n = type(v) == "string" and v or type(v) == "table" and (v.DisplayName or v.Name or v.Title) or k
		out[tostring(n)] = flatText(v)
	end
	return out
end
local KIND = { title = "称号", aura = "光环", skin = "皮肤", accessor = "饰品", sword = "剑", gun = "枪", emote = "动作" }
local function kind(t)
	t = tostring(t):lower()
	for k, v in pairs(KIND) do if t:find(k, 1, true) then return v .. " " end end
	return ""
end
function X.Gained() return gained end
local function seller()
	local me = body()
	local best, bm, bd = nil, nil, math.huge
	for _, root in ipairs({ workspace, RS }) do
		local f = root:FindFirstChild("NPCs")
		for _, m in ipairs(f and f:GetChildren() or {}) do
			if m.Name == SELLER then
				local ok, q = pcall(function() return m:GetPivot().Position end)
				local d = ok and q and me and (q - me.Position).Magnitude or math.huge
				if d < bd then best, bm, bd = q, root == workspace and m or nil, d end
			end
		end
	end
	if best then return best, bm end
	if CURRENT_SEA == 3 then return Vector3.new(-12488.6, 337.3, -7445.7) end
end
local function boxNames() return Cfg.RollKind == "Xmas" and { "Winter26Gacha" } or { "ZiolesGacha", "DLCBoxData" } end
local function coolLeft(c)
	local t = type(c) == "table" and type(c.Cooldown) == "table" and tonumber(c.Cooldown.TimeEnds)
	return t and math.max(t - clock(), 0) or 0
end
local function peek()
	local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
	local rf = net and net:FindFirstChild("RF/GachaNetworkRF")
	if not rf then return 60 end
	local ok, c = within(6, function() return rf:InvokeServer({ Context = "Check", BoxName = boxNames()[1], SpokeNPC = SELLER }) end)
	local left = ok and coolLeft(c) or 0
	if left > 0 then return left end
	local ok2, cd = within(6, function() return RS.Remotes.CommF_:InvokeServer("Cousin", "CheckTime", boxNames()[1]) end)
	return ok2 and type(cd) == "string" and cd:find("%d") and 300 or 0
end
local function coolSave(left)
	Cfg.RollEnds[LP.UserId .. "_" .. Cfg.RollKind] = math.floor(clock() + left)
	X.Save()
end
local function coolSaved()
	local t = tonumber(Cfg.RollEnds[LP.UserId .. "_" .. Cfg.RollKind])
	return t and math.clamp(t - clock(), 0, 86400) or 0
end
local function afford()
	if Cfg.RollKind == "Xmas" then
		if (X.Candy or 0) < (X.RollPrice or 250) then return "糖果不够" end
	else
		local lv = dataNum("Level") or 0
		if lv < 50 then return "要 50 级" end
		if (dataNum("Beli") or 0) < math.floor((25000 + 150 * (lv - 1)) * 0.8) then return "钱不够" end
	end
end
local function rollOnce()
	local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
	local rf = net and net:FindFirstChild("RF/GachaNetworkRF")
	if not rf then return "找不到抽果的接口" end
	local xmas = Cfg.RollKind == "Xmas"
	local coin0, beli0 = X.Candy or 0, dataNum("Beli") or 0
	local poor = afford()
	if poor then return poor end
	local had, t1 = {}, tick()
	for _, o in ipairs(fruits()) do had[o] = true end
	local function got() for _, o in ipairs(fruits()) do if not had[o] then return o.Name end end end
	local function changed(sec)
		local t0 = tick()
		repeat
			if got() or xmas and (X.Candy or coin0) <= coin0 - 50 or not xmas and (dataNum("Beli") or beli0) <= beli0 - 15000 then return true end
			task.wait(0.1)
		until tick() - t0 > sec
		return false
	end
	local said, good, box = {}, false, nil
	local bg0 = backs()
	told, X.RollFruit = {}, nil
	for _, b in ipairs(boxNames()) do
		local ok1, c = within(6, function() return rf:InvokeServer({ Context = "Check", BoxName = b, SpokeNPC = SELLER }) end)
		local _, cd = within(6, function() return RS.Remotes.CommF_:InvokeServer("Cousin", "CheckTime", b) end)
		said[#said + 1] = b .. " 先问 " .. flatText(c) .. " 时间 " .. flatText(cd)
		if type(cd) == "string" and cd:find("%d") then X.RollSaid = table.concat(said, "\n") return "冷却中 " .. cd end
		local left = coolLeft(c)
		if left > 2 then X.RollSaid = table.concat(said, "\n") coolSave(left) return "冷却中 " .. math.ceil(left / 60) .. " 分钟", false, left end
		if ok1 and c ~= nil then
			task.wait(0.2)
			local ok, a, d = within(8, function() return rf:InvokeServer({ Context = "Purchase", BoxName = b }) end)
			said[#said + 1] = b .. " 买 " .. tostring(ok) .. " " .. flatText(a) .. " " .. flatText(d)
			print("[Xmas] 抽果", b, ok, flatText(a), flatText(d))
			good = ok and (a == true or a == 1) or changed(2)
		end
		if good then box = b break end
	end
	X.RollSaid = table.concat(said, "\n")
	note("抽果", X.RollSaid)
	if not good then return "没抽成" end
	X.Rolled = (X.Rolled or 0) + 1
	changed(2)
	local out, seen = {}, { candy = true }
	local function add(n, k)
		if not n then return end
		n = tidy(n)
		if seen[n:lower()] then return end
		seen[n:lower()] = true
		out[#out + 1] = kind(k or "") .. n
	end
	local t2 = tick()
	repeat
		for _, o in ipairs(fruits()) do if not had[o] then X.RollFruit = X.RollFruit or o.Name add(o.Name) end end
		task.wait(0.1)
	until tick() - t2 > 2
	local bg1 = bg0 and backs()
	for n, v in pairs(bg1 or {}) do if bg0[n] ~= v then seen[tidy(n):lower()] = true end end
	for _, L in ipairs({ gained, told }) do for _, g in ipairs(L) do
		if g[1] >= t1 and not tostring(g[3]):lower():find("background", 1, true) then add(g[2], g[3]) end
	end end
	local name = #out > 0 and table.concat(out, "、") or nil
	local left = 0
	for _ = 1, 3 do
		local ok1, c = within(6, function() return rf:InvokeServer({ Context = "Check", BoxName = box, SpokeNPC = SELLER }) end)
		left = ok1 and coolLeft(c) or 0
		if left > 2 then break end
		task.wait(0.5)
	end
	note("下次抽果", left > 2 and math.ceil(left / 60) .. " 分钟后" or "问不到,先当成 " .. (xmas and 60 or 120) .. " 分钟")
	coolSave(left > 2 and left or xmas and 3600 or 7200)
	gained, told = {}, {}
	if xmas then
		local spent = coin0 - (X.Candy or coin0)
		if spent >= 50 and spent <= 1000 then X.RollPrice = spent end
	end
	X.RollQuiet = name == nil
	return name and "抽到 " .. name or "抽过了", true
end
local storeTry = setmetatable({}, { __mode = "k" })
local function storeAll()
	for _, o in ipairs(fruits()) do
		local n = storeTry[o]
		if not n or n[1] < 2 and tick() - n[2] > 2 then
			storeTry[o] = { (n and n[1] or 0) + 1, tick() }
			X.FruitAt = tick()
			if X.NoAsk then X.NoAsk(3) end
			local base = tostring(o.Name):gsub(" Fruit$", "")
			invoke("StoreFruit", o:GetAttribute("OriginalName") or base .. "-" .. base, o)
		end
	end
end
X.StoreAll, X.Report, X.Fruits = storeAll, report, fruits
local rolling, rollAt, rollBad = false, 0, 0
local function rollNow()
	rolling = true
	rolling_ = true
	local ok, say, good, left = pcall(rollOnce)
	rolling_ = false
	X.Roll = ok and say or "抽果出错"
	if not ok then note("抽果出错", say) end
	if good then
		rollAt, rollBad = tick() + math.max(coolSaved(), 60) + 3, 0
		pcall(storeAll)
		task.spawn(function()
			task.wait(3)
			if Cfg.HookOn and not X.RollQuiet then report(X.Roll, Cfg.RollKind == "Xmas" and "圣诞抽果" or "普通抽果", X.RollFruit) end
		end)
	elseif left then rollAt = tick() + left + 3
	else
		rollBad = rollBad + 1
		rollAt = tick() + math.min(300 * rollBad, 1800)
	end
	rolling = false
	return good
end
local SEA0 = tostring(CURRENT_SEA)
local SEA = LP.UserId .. "_" .. SEA0
local function spawnNow()
	local d = LP:FindFirstChild("Data")
	local function read(n)
		local ok, v = pcall(function() return d[n].Value end)
		return ok and v ~= nil and tostring(v) or ""
	end
	return read("SpawnPoint"), read("LastSpawnPoint")
end
local function near(p, r)
	local b = body()
	return b ~= nil and (b.Position - p).Magnitude < r
end
local function mobNear(pos)
	local f, best = workspace:FindFirstChild("Enemies"), math.huge
	for _, m in ipairs(f and f:GetChildren() or {}) do
		local r = alive(m)
		if r then best = math.min(best, (r.Position - pos).Magnitude) end
	end
	return best
end
local function goHome(p)
	local k = Cfg.HomeAt[SEA]
	if k == nil then
		local h = spawnNow()
		for n, v in pairs(Cfg.HomeAt) do
			if type(v) == "table" and v.Home == h and h ~= "" and (n == SEA0 or tostring(n):match("_(%d+)$") == SEA0) then k = v end
		end
	end
	if type(k) ~= "table" or tick() < (X.HomeBad or 0) then return false end
	if k.Home ~= spawnNow() then
		Cfg.HomeAt[SEA] = nil
		X.Save()
		return false
	end
	X.Say = "回 home point"
	TweenLib.CancelTweenOnly()
	TweenLib.Unhold()
	local put, hp, hitAt = nil, nil, -99
	local con = on(RunS.Heartbeat, function()
		local r, h = body()
		if not r then put = nil return end
		if hp and h.Health < hp - 1 then hitAt = tick() end
		hp = h.Health
		if not put then return end
		if off() or (r.Position - put.Position).Magnitude > 120 then put = nil return end
		r.CFrame = put
		r.AssemblyLinearVelocity = Vector3.zero
		TweenLib.Pass()
	end)
	local function rise(n)
		put = nil
		local r = body()
		if not r then return end
		X.Say = "先躲开旁边的怪,再回 home"
		TweenLib.TpDist, TweenLib.Soft = 100, false
		TweenLib.MoveTo(CFrame.new(r.Position + Vector3.new(0, n, 0)), off, 5, 8)
		TweenLib.CancelTweenOnly()
		TweenLib.Unhold()
		r = body()
		if off() or not r then return end
		put = CFrame.new(r.Position)
		local t0 = tick()
		while not off() and tick() - hitAt < 1.5 and tick() - t0 < 6 do task.wait(0.1) end
		X.Say = "回 home point"
	end
	local function finish(v)
		put = nil
		con:Disconnect()
		return v
	end
	local r0 = body()
	put = CFrame.new(r0.Position)
	task.wait(0.15)
	if off() or not body() then return finish(false) end
	if mobNear(r0.Position) < 200 or tick() - hitAt < 1 then rise(300) end
	local from, hits, i = body() and body().Position or r0.Position, 0, 0
	while i < 2 do
		if off() then return finish(false) end
		if i == 1 then
			pcall(function() RS.Modules.Net:FindFirstChild("RE/OnAnalyticsActivity"):FireServer("HUD/Button/Home") end)
			if k.Last ~= "" then within(5, function() return RS.Remotes.CommF_:InvokeServer("SetLastSpawnPoint", k.Last) end) end
		end
		local t1 = tick()
		local ok, v = within(6, function() return RS.Remotes.CommF_:InvokeServer("TeleportToSpawn") end)
		local t0 = tick()
		while not off() and tick() - t0 < 4 and not near(p, 3000) and hitAt < t1 do task.wait(0.1) end
		local hit = hitAt >= t1 and not near(p, 3000)
		note("回 home", i + 1, ok, flatText(v), near(p, 3000) and "到了" or hit and "被打断了" or "没到")
		if near(p, 3000) then
			finish()
			task.wait(0.3)
			return true
		end
		if off() then return finish(false) end
		if hit and hits < 4 then
			hits = hits + 1
			rise(400)
			if near(p, 3000) then return finish(true) end
			from = body() and body().Position or from
		else i = i + 1 end
	end
	local r = body()
	finish()
	if r and (r.Position - from).Magnitude < 600 then
		X.HomeBad = tick() + 180
		return false
	end
	X.HomeBad = tick() + 3600
	Cfg.HomeAt[SEA] = false
	X.Save()
	return false
end
local function homeNpc(p)
	local best, bm, bd = nil, nil, 900
	for _, root in ipairs({ workspace, RS }) do
		local f = root:FindFirstChild("NPCs")
		for _, m in ipairs(f and f:GetChildren() or {}) do
			local n = m.Name:lower():gsub("[^%a]", "")
			if n:find("sethome", 1, true) or n:find("homepoint", 1, true) or n:find("spawnpoint", 1, true) or n:find("setspawn", 1, true) then
				local ok, q = pcall(function() return m:GetPivot().Position end)
				local d = ok and q and (q - p).Magnitude or math.huge
				if d < bd then best, bm, bd = q, root == workspace and m or nil, d end
			end
		end
	end
	return best, bm
end
local function setHome(p)
	local h0 = spawnNow()
	local k = Cfg.HomeAt[SEA]
	if type(k) == "table" and k.Home == h0 or (X.HomeTry or 0) >= 3 then return end
	X.HomeTry = (X.HomeTry or 0) + 1
	X.Say = "设 home point"
	local q, npc = homeNpc(p)
	if q then
		if not TweenLib.MoveTo(toward(q + Vector3.new(0, 3, 4)), function() return off() or X.Riding() end, 6, 30) then return end
		local t0 = tick()
		while not off() and not npc and tick() - t0 < 3 do
			task.wait(0.1)
			q, npc = homeNpc(p)
		end
		local h = npc and npc:FindFirstChild("HumanoidRootPart")
		hold(h and front(h) or nil)
		task.wait(0.4)
		local e = npc and rem("OnTalkToNPC")
		if e then pcall(function() e:FireServer(npc) end) end
		task.wait(0.2)
	end
	if off() then return end
	local ok, v = within(6, function() return RS.Remotes.CommF_:InvokeServer("SetSpawnPoint") end)
	task.wait(0.8)
	local h, l = spawnNow()
	note("设 home", npc and npc.Name or q and "没加载" or "没找到 NPC", ok, flatText(v), "以前", h0, "现在", h, "最后", l)
	if ok then
		Cfg.HomeAt[SEA] = { Home = h, Last = l }
		X.Save()
	end
end
local visiting = false
local function visit_()
	local p = seller()
	if not p then X.RollVisit, rollAt = nil, tick() + 600 note("找不到抽果的 NPC") return end
	if (body().Position - p).Magnitude > 3000 then goHome(p) end
	if off() or not body() then return end
	p = seller() or p
	X.Say = "去抽果"
	note("去抽果", math.floor((body().Position - p).Magnitude), "格")
	if not TweenLib.MoveTo(toward(p + Vector3.new(0, 3, 4)), function() return off() or X.Riding() or not Cfg.Roll end, 8, (body().Position - p).Magnitude / 100 + 60) then
		if not off() and Cfg.Roll and not X.Riding() then X.RollVisit, rollAt = nil, tick() + 300 note("飞不到抽果那里") end
		return
	end
	hold()
	local t0, npc = tick(), nil
	while not off() and not npc and tick() - t0 < 5 do
		p, npc = seller()
		task.wait(0.1)
	end
	if off() then return end
	local h = npc and npc:FindFirstChild("HumanoidRootPart")
	hold(h and front(h) or CFrame.lookAt(p + Vector3.new(0, 1, 4), p + Vector3.new(0, 1, 0)))
	X.RollVisit = nil
	for i = 1, 3 do
		task.wait(i == 1 and 0.5 or 1.2)
		if off() or not Cfg.Roll then return end
		local e = npc and rem("OnTalkToNPC")
		if e then pcall(function() e:FireServer(npc) end) end
		task.wait(0.2)
		if rollNow() or not tostring(X.RollSaid):find("next to the gacha", 1, true) then break end
		rollBad = math.max(rollBad - 1, 0)
	end
	note("抽果结果", X.Roll)
	if not off() then setHome(p) end
end
local function visitSeller()
	visiting = true
	local ok, err = pcall(visit_)
	visiting = false
	if not ok then X.RollVisit, rollAt = nil, tick() + 300 note("去抽果出错", err) end
end
task.spawn(function()
	local kind = nil
	while X.Live do
		task.wait(1)
		if X.On and Cfg.Roll and LP.Team and body() then
			if kind ~= Cfg.RollKind then
				kind, rollAt, rollBad, X.RollVisit = Cfg.RollKind, 0, 0, nil
				local left = coolSaved()
				if left > 0 then X.Roll, rollAt = "冷却中 " .. math.ceil(left / 60) .. " 分钟", tick() + left + 3 note("抽果", X.Roll) end
			end
			if tick() >= rollAt and not X.RollVisit and not rolling and not visiting and (X.Candy ~= nil or kind == "Normal") then
				local poor = afford()
				if poor then X.Roll, rollAt = poor, tick() + 20
				else
					local wait_ = peek()
					if wait_ > 2 then
						X.Roll, rollAt = "冷却中 " .. math.ceil(wait_ / 60) .. " 分钟", tick() + math.min(wait_, 1800) + 3
						note("抽果", X.Roll)
					else X.RollVisit = true end
				end
			end
			pcall(storeAll)
		else kind, X.RollVisit = nil, nil end
	end
end)
X.VisitSeller, X.Within, X.FlatText = visitSeller, within, flatText
task.spawn(function()
	while X.Live do
		task.wait(0.3)
		if X.On and Cfg.Roll and not rolling and not X.Opening and body() then pcall(storeAll) end
	end
end)
function X.Precious()
	for _, o in ipairs(fruits()) do
		local n = tidy(o:GetAttribute("OriginalName") or o.Name)
		local t = rank(n)
		if t >= 4 or t == 0 then return n end
	end
end
function X.NearMan(pos)
	local best, who = math.huge, nil
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p ~= LP and p.Character
		local h = c and c:FindFirstChild("HumanoidRootPart")
		local d = h and (h.Position - pos).Magnitude
		if d and d < best then best, who = d, p end
	end
	return best, who
end
local label_, labelAt = nil, -99
local function combat()
	if not (label_ and label_.Parent) and tick() - labelAt > 20 then
		labelAt = tick()
		local g = LP:FindFirstChild("PlayerGui")
		label_ = g and g:FindFirstChild("InCombat", true)
	end
	local ok, v = pcall(function() return label_.Visible end)
	return ok and v == true
end
local function mobBy(pos)
	local f = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(f and f:GetChildren() or {}) do
		local r = alive(m)
		if r and (r.Position - pos).Magnitude < 70 then return true end
	end
	return false
end
function X.Ignore() return X.HitAt ~= nil and tick() - X.HitAt < 20 and not (Cfg.Dodge and X.Precious()) end
task.spawn(function()
	local char, last = nil, nil
	while X.Live do
		task.wait(0.12)
		local r, h, c = body()
		if not r then char, X.Flee = nil, nil
		else
			local lost = c == char and last - h.Health or 0
			char, last = c, h.Health
			if lost > 1 and X.On and r.Position.Y > -5000 then
				local d, p = X.NearMan(r.Position)
				if p and d < (combat() and 1500 or mobBy(r.Position) and 120 or 600) then
					if tick() - (X.HitAt or -99) > 10 then note("被玩家打", p.Name, math.floor(d), "格", "掉血", math.floor(lost), combat() and "战斗中" or "") end
					X.HitAt, X.Foe = tick(), p
					if Cfg.Dodge and not X.Flee and room == nil and not r.Anchored and not X.Riding() and X.Precious() then X.Flee = true end
				end
			end
		end
	end
end)
function X.Escape()
	X.Fleeing, X.Doing = true, true
	TweenLib.TpDist, TweenLib.Soft = 100, false
	TweenLib.CancelTweenOnly()
	local name, calm = X.Precious(), nil
	note("往上躲", name, X.Foe and X.Foe.Name)
	while not off() and Cfg.Dodge and X.Precious() do
		local r, h = body()
		if not r then break end
		local d = X.NearMan(r.Position)
		if d < 2000 then
			calm = nil
			X.Say = string.format("被玩家打,身上有 %s,往上飞(离最近的 %d 格)", name, math.floor(d))
			TweenLib.MoveTo(toward(r.Position + Vector3.new(0, 1500, 0)), function()
				local me = body()
				return off() or not Cfg.Dodge or me == nil or X.NearMan(me.Position) >= 2060
			end, 5, 12)
			hold()
		else
			calm = calm or tick()
			X.Say = "躲在上面,等他走开"
			hold()
			if tick() - calm > 6 and h.Health / h.MaxHealth > 0.7 and not combat() or tick() - calm > 45 then break end
			task.wait(0.2)
		end
	end
	note("躲完了")
	X.FoeTill = tick() + 90
	X.Flee, X.Fleeing = nil, nil
end
function X.Guarded(p)
	if not Cfg.Dodge or not X.Foe or tick() > (X.FoeTill or 0) or not X.Precious() then return false end
	local c = X.Foe.Character
	local h = c and c:FindFirstChild("HumanoidRootPart")
	return h ~= nil and (h.Position - p).Magnitude < 500
end
end

local gate = {}
task.spawn(function()
	local rs = RS:WaitForChild("Remotes", 60)
	local e = rs and rs:WaitForChild("ChristmasKrampusGate", 60)
	if not e or not X.Live then return end
	local function dig(v, depth)
		if typeof(v) == "CFrame" then return v.Position elseif typeof(v) == "Vector3" then return v end
		if typeof(v) == "table" and depth < 3 then for _, x in pairs(v) do local p = dig(x, depth + 1) if p then return p end end end
	end
	on(e.OnClientEvent, function(...)
		gate.Bad, gate.Next = 0, nil
		for _, v in ipairs({ ... }) do gate.At = dig(v, 0) or gate.At end
		X.TreeAt = nil
	end)
end)
local function krampus(far)
	local r = body()
	if not r then return end
	for _, f in ipairs({ workspace:FindFirstChild("Enemies") or workspace, workspace }) do
		for _, m in ipairs(f:GetChildren()) do
			if m.ClassName == "Model" and m.Name:lower():find("krampus", 1, true) then
				local h = alive(m)
				if h and (h.Position - r.Position).Magnitude < far then return m end
			end
		end
	end
end
local function door()
	if tick() - (gate.Look or 0) > 3 or gate.Model and not gate.Model:IsDescendantOf(workspace) then
		gate.Look = tick()
		gate.Model = workspace:FindFirstChild("ChristmasKrampusGate", true) or workspace:FindFirstChild("KrampusGate", true)
	end
	if not gate.Model then return end
	local ok, p = pcall(function() return gate.Model:IsA("BasePart") and gate.Model.Position or gate.Model:GetPivot().Position end)
	return ok and p or nil
end
local function phase()
	local ok, v = pcall(function() return workspace:GetAttribute("ChristmasKrampusFight") end)
	v = ok and type(v) == "string" and v or nil
	if v then gate.Live = true end
	if gate.Live then return v end
	return X.KrState == "Fighting" and "Open" or X.KrState
end
task.spawn(function()
	local old, first = nil, true
	while X.Live do
		task.wait(0.25)
		local v = phase()
		if v ~= old or first and X.KrState ~= nil then
			if v == "Open" then
				gate.Bad, gate.Next = 0, nil
				gate.OpenAt = not first and tick() or nil
			elseif v ~= "Full" then gate.OpenAt = nil if v == "Cleared" then gate.Been = nil end end
			if v ~= old then note("Krampus 状态", old or "没有", "→", v or "没有") X.TreeAt = nil end
			old, first, gate.Old = v, false, v
		elseif first and X.TreeOpen ~= nil then first = false end
	end
end)
X.KrPhase = phase
local function calling()
	if not Cfg.Krampus or tick() < (gate.Next or 0) then return false end
	if X.KrState == "Full" or phase() ~= "Open" or gate.Old ~= "Open" then return false end
	if gate.Been and tick() - gate.Been < 120 then return true end
	local r = body()
	if not r then return false end
	local d = (Vector3.new(-1284.2, 41.9, -14689.1) - r.Position).Magnitude
	local way = d > 1500 and tick() > (X.NoRide or 0) and 8 or d / math.max(TweenLib.LiveSpeed(), 50)
	return tick() - (gate.OpenAt or -99) > 14 - way
end
local function missed(why)
	gate.Bad = (gate.Bad or 0) + 1
	gate.Next = tick() + (gate.Bad >= 2 and 600 or 20)
	note("Krampus", why, X.KrState)
end
local function elf()
	local f = workspace:FindFirstChild("NPCs")
	local m = f and f:FindFirstChild("Tree Elf")
	local ok, p = pcall(function() return m:GetPivot().Position end)
	return ok and p or nil
end
local function join()
	TweenLib.TpDist, TweenLib.Soft = 100, false
	local r = body()
	if not r then return end
	X.Say = "去 Krampus 的传送门"
	local p = door() or pole()
	if not p then gate.Next = tick() + 120 return end
	if (p - r.Position).Magnitude > 1500 and tick() > (X.NoRide or 0) then
		if sleigh() then return end
		if off() then return end
		X.NoRide = tick() + 60
	end
	if not door() then
		TweenLib.MoveTo(toward(elf() or p + Vector3.new(0, 60, 0)), function() return off() or X.Riding() or door() ~= nil or phase() ~= "Open" end, 12, 90)
		hold()
		local t0 = tick()
		while not off() and door() == nil and tick() - t0 < 12 do task.wait(0.3) end
		if off() or phase() ~= "Open" then return end
		if not door() then missed("没看到传送门") return end
	end
	local at = door()
	local close = math.huge
	local d0 = (body() or r).Position
	d0 = (d0 - at).Magnitude
	local function entered()
		local me = body()
		if not me then return false end
		local d = (me.Position - at).Magnitude
		close = math.min(close, d)
		return me.Position.Y < -5000 or close < 60 and d > 250 or d > math.max(d0, 100) + 400
	end
	local ok = TweenLib.MoveTo(toward(at + Vector3.new(0, 2, 0)), function() return off() or X.Riding() or entered() or door() == nil or phase() ~= "Open" end, 4, 90)
	if not ok and not entered() then
		if not off() and phase() == "Open" then missed("飞不到门") end
		return
	end
	TweenLib.Cancel()
	local t0, gone, last = tick(), false, nil
	local hb = RunS.Heartbeat:Connect(function()
		local me = body()
		if gone or not me then return end
		if entered() or last and (me.Position - last).Magnitude > 60 then gone = true return end
		local t = tick() - t0
		local k, a = 8 * math.sin(t * 3), math.floor(t / 2.1) * math.pi / 4
		last = at + Vector3.new(math.cos(a) * k, 2, math.sin(a) * k)
		TweenLib.Pass()
		me.CFrame = CFrame.new(last) * TweenLib.RotOf(me.CFrame)
		me.AssemblyLinearVelocity, me.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	end)
	conns[#conns + 1] = hb
	local asked = 1.2
	while not off() and not gone and phase() == "Open" and tick() - t0 < 9 do
		task.wait(0.05)
		if tick() - t0 > asked then
			asked = asked + 1.5
			pcall(function() RS.Remotes.ChristmasKrampusGate:FireServer("Enter") end)
		end
	end
	hb:Disconnect()
	task.wait(0.3)
	if entered() then
		gate.In, gate.Char, gate.Bad = tick(), LP.Character, 0
		note("Krampus", "进去了")
	elseif phase() == "Open" then missed("进不去") end
end
do
local zones = {}
local function arenaAt(b)
	local w = workspace:FindFirstChild("Map")
	local a = w and w:FindFirstChild("KrampusArena")
	local c = a and a:GetAttribute("KrampusArenaCenter")
	c = typeof(c) == "Vector3" and c or Vector3.new(-1042, -9980.8, -14517)
	if b and flat(b, c) > 420 then c = Vector3.new(b.X, b.Y - 9, b.Z) end
	return c, a
end
local function owner(v)
	if typeof(v) == "Instance" then return v end
	if type(v) == "table" then for _, x in pairs(v) do if typeof(x) == "Instance" then return x end end end
end
local function addZone(at, p)
	if typeof(p.OriginCF) ~= "CFrame" then return end
	local len = (tonumber(p.ChargeTime) or 1) + (tonumber(p.WarnTime) or 0) + (tonumber(p.HoldTime) or 0)
	local left = tonumber(at) and at + len - clock() or len
	local z = { Cf = p.OriginCF, Hit = tick() + math.clamp(left, 0.05, len), R = tonumber(p.Radius), W = tonumber(p.Width), L = tonumber(p.Length) }
	local o = owner(p.OriginPart)
	if o then
		if LP.Character and o:IsDescendantOf(LP.Character) then z.Me = true else z.Part = o end
	end
	z.Raw = z.R or z.W or 0
	if z.R then
		z.R = z.R + (z.R < 25 and 26 or z.R > 41 and z.R < 43 and 24 or 13)
		z.Stay = p.Radius > 60 and not o and 1.2 or 0.4
	else
		z.W, z.L, z.Stay = (z.W or 20) / 2 + 13, (z.L or 200) + 24, (z.W or 20) < 30 and 1.2 or 0.7
	end
	zones[#zones + 1] = z
	X.Zones = (X.Zones or 0) + 1
end
task.spawn(function()
	local rs = RS:WaitForChild("Remotes", 60)
	local e = rs and rs:WaitForChild("FX", 60)
	if not e or not X.Live then return end
	on(e.OnClientEvent, function(at, info, p)
		if type(info) == "table" and info.Name == "BossIndicatorV2" and type(p) == "table" and X.Dueling then addZone(at, p) end
	end)
end)
local function inZone(z, x, y, bx, by)
	local c = z.Part and z.Part.Parent and z.Part.Position or z.Cf.Position
	local dx, dy = x - c.X, y - c.Z
	if z.R then
		local d = math.sqrt(dx * dx + dy * dy)
		return d < z.R and z.R - d or nil
	end
	if not z.Dx then
		local v = z.Cf.LookVector
		local ox, oy = c.X - bx, c.Z - by
		local n, m = math.sqrt(v.X * v.X + v.Z * v.Z), math.sqrt(ox * ox + oy * oy)
		local vx, vy = n > 0.3 and v.X / n or 0, n > 0.3 and v.Z / n or 0
		if m > 2 and m < 45 and vx * ox / m + vy * oy / m < 0.6 then vx, vy = ox / m, oy / m end
		if vx == 0 and vy == 0 then vy = 1 end
		z.Dx, z.Dy = vx, vy
	end
	local along, side = dx * z.Dx + dy * z.Dy, math.abs(dx * z.Dy - dy * z.Dx)
	if along < -14 or along > z.L or side > z.W then return nil end
	return z.W - side + 1
end
local function lead(z)
	if TweenLib.Near() < 50 then return 0.85 end
	if z.Raw > 47 and z.Raw < 49 then return 0.85 end
	if z.Raw > 60 then return 0.85 end
	return math.clamp(0.32 + (X.Ping or 0.15), 0.45, 0.8)
end
local RINGS = { 13, 22, 32, 44, 58, 76, 95, 115, 140, 170, 200 }
local function choose(b, look, me, low, was)
	local mid = arenaAt(b)
	local now = tick()
	local soon, later, lure = {}, {}, nil
	for i = #zones, 1, -1 do
		local z = zones[i]
		if now > z.Hit + z.Stay then table.remove(zones, i)
		elseif z.Me then
			if z.Hit - now < 0.6 and z.Hit > now then lure = z.R - 8 end
		elseif z.Hit - now < lead(z) then soon[#soon + 1] = z
		else later[#later + 1] = z end
	end
	local back = math.atan2(-look.Z, -look.X)
	local best, bc = nil, math.huge
	local function try(x, y, r, turn)
		local cx, cy = x - mid.X, y - mid.Z
		if cx * cx + cy * cy > 235 * 235 then return end
		local c = r + turn * (r < 60 and 7 or 1)
		if lure then c = math.abs(r - lure) * 2 + turn end
		if low and r < 110 then c = c + 300 end
		local mx, my = x - me.X, y - me.Z
		local go_ = math.sqrt(mx * mx + my * my)
		c = c + go_ * 0.12 + (go_ > 95 and (go_ - 95) * 1.5 or 0)
		if was and (was.X - x) ^ 2 + (was.Z - y) ^ 2 < 36 then c = c - 8 end
		if c >= bc then return end
		for _, z in ipairs(soon) do
			local d = inZone(z, x, y, b.X, b.Z)
			if d then c = c + 1000 + d * 10 end
		end
		if c >= bc then return end
		for _, z in ipairs(later) do if inZone(z, x, y, b.X, b.Z) then c = c + 6 end end
		if c < bc then best, bc = Vector3.new(x, 0, y), c end
	end
	for _, r in ipairs(RINGS) do
		if not low and not lure and bc < r then break end
		for i = 0, 23 do
			local turn = i <= 12 and i or 24 - i
			local a = back + i * math.pi / 12
			try(b.X + math.cos(a) * r, b.Z + math.sin(a) * r, r, turn * math.pi / 12)
		end
	end
	return best, bc < 900
end
local BLOW = "136219838802189"
local function blowing(m)
	local ok, v = pcall(function()
		for _, t in ipairs(m:FindFirstChildOfClass("Humanoid"):FindFirstChildOfClass("Animator"):GetPlayingAnimationTracks()) do
			if tostring(t.Animation and t.Animation.AnimationId):find(BLOW, 1, true) then return true end
		end
		return false
	end)
	return ok and v == true
end
local badIce = {}
local function ice(me)
	local _, a = arenaAt()
	local z = a and a:FindFirstChild("Blizzard")
	if not z then return nil, false end
	local wind = z:GetAttribute("Wind")
	if typeof(wind) ~= "Vector3" or wind.Magnitude < 0.1 then return nil, true end
	wind = wind.Unit
	local best, bd, who = nil, math.huge, nil
	for _, v in ipairs(z:GetChildren()) do
		if v.ClassName == "Vector3Value" and not badIce[v] then
			local own = v:GetAttribute("Owner")
			if own == nil or own == LP.UserId then
				local at = v.Value + wind * 12
				at = Vector3.new(at.X, v.Value.Y + 3.2, at.Z)
				local d = (at - me).Magnitude - (own ~= nil and 1000 or 0)
				if d < bd then best, bd, who = at, d, v end
			end
		end
	end
	return best, true, who
end
local function shelters(b)
	local mid, a = arenaAt()
	local L = {}
	local function add(name, p) L[#L + 1] = { name, p } end
	local w = Cfg.WindAt
	if type(w) == "table" and tonumber(w[1]) and tonumber(w[2]) and tonumber(w[3]) then add("上次没事的地方", mid + Vector3.new(w[1], w[2], w[3])) end
	add("左边", mid + Vector3.new(-81.5, 3.2, 12.3))
	add("左边远一点", mid + Vector3.new(-81.9, 5, 101.4))
	add("地板下面", mid + Vector3.new(0, -13, 60))
	add("出口的柱子后面", mid + Vector3.new(-35.3, 4, 238))
	local f = a and a:FindFirstChild("Cover")
	local C = {}
	for _, o in ipairs(f and f:GetChildren() or {}) do
		local ok, cf, size = pcall(function() return o:GetBoundingBox() end)
		if ok and size and math.min(size.X, size.Z) > 14 and size.Y > 16 then
			local p = cf.Position
			local dx, dy = p.X - b.X, p.Z - b.Z
			local d = math.sqrt(dx * dx + dy * dy)
			local far = d > 1 and (d + math.max(size.X, size.Z) / 2 + 2) / d or 1
			local at = Vector3.new(b.X + dx * far, mid.Y + 3.5, b.Z + dy * far)
			if d > 20 and flat(at, mid) < 262 then C[#C + 1] = { o.Name .. "后面", at, math.min(size.X, size.Z) } end
		end
	end
	table.sort(C, function(x, y) return x[3] > y[3] end)
	for i = 1, math.min(#C, 6) do L[#L + 1] = C[i] end
	return L
end
function X.Duel(m)
	X.Dueling, zones = true, {}
	X.Say = "打 " .. m.Name
	TweenLib.CancelTweenOnly()
	TweenLib.Unhold()
	local goal, face, set, was = nil, nil, nil, nil
	local low, windAt, hurt = false, nil, nil
	local spots, at_, there, blow, fails, block = nil, 1, nil, nil, 0, nil
	local lost, dodged, hp0, state = 0, 0, nil, "背后"
	local hb = RunS.Heartbeat:Connect(function(dt)
		local me = body()
		if not goal or not running() or not me then set = nil return end
		local to = goal
		local delta = to - me.Position
		local dist = delta.Magnitude
		if set and (me.Position - set).Magnitude > 14 then TweenLib.Bounced() end
		local step = dist <= TweenLib.Near() and dist + 1 or math.max(TweenLib.LiveSpeed(), 50) * dt
		set = dist <= step and to or me.Position + delta / dist * step
		local f = face and Vector3.new(face.X, set.Y, face.Z) or set + Vector3.new(0, 0, 1)
		me.CFrame = (f - set).Magnitude > 1 and CFrame.lookAt(set, f) or CFrame.new(set)
		me.AssemblyLinearVelocity, me.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		TweenLib.Pass()
	end)
	conns[#conns + 1] = hb
	local ok, err = pcall(function()
		while running() and body() and m.Parent and not X.Kick do
			TweenLib.TpDist, TweenLib.Soft = 100, false
			local r = alive(m)
			if not r then break end
			equip()
			local me, hum = body()
			if me and hum then
				local hp = hum.Health / math.max(hum.MaxHealth, 1)
				if hp > 0.7 then low = false
				elseif hp < 0.35 and hum.Health > 0 and not low and Cfg.Dodge and X.Precious() then
					low, X.Keep = true, X.Precious()
					note("血少,身上有", X.Keep, "不重置,离远回血", math.floor(hum.Health))
				elseif hp < 0.35 and hum.Health > 0 and not low then
					X.Keep = nil
					note("血少,重置", math.floor(hum.Health), "/", math.floor(hum.MaxHealth), "Krampus 还剩", math.floor((m:FindFirstChildOfClass("Humanoid") or hum).Health))
					X.Say = "血少,重置再进来"
					goal = nil
					hum.Health = 0
					local t0 = tick()
					while running() and LP.Character and hum.Parent and body() and tick() - t0 < 3 do task.wait(0.1) end
					if not body() then return end
					low = true
				end
				if hp0 and hum.Health < hp0 - 100 then
					lost = lost + hp0 - hum.Health
					hurt = tick()
					note("被打到", math.floor(hp0 - hum.Health), state, "离他", math.floor(flat(me.Position, r.Position)), "红圈", #zones)
				end
				hp0 = hum.Health
				local b, mid = r.Position, arenaAt(r.Position)
				local okp, ping = pcall(function() return LP:GetNetworkPing() end)
				X.Ping = okp and tonumber(ping) or nil
				X.KrAt = b
				local safe_, real, crystal = ice(me.Position)
				local wind = real or flat(b, mid) > 230 and (windAt ~= nil or workspace:FindFirstChild("KrampusWind") ~= nil)
				face = b
				if real and windAt == nil and flat(b, mid) < 230 and flat(b, me.Position) < 80 and safe_ then
					local _, a_ = arenaAt()
					local z_ = a_ and a_:FindFirstChild("Blizzard")
					local st = z_ and tonumber(z_:GetAttribute("Starts"))
					if st and st - clock() > 1.6 then wind = false end
				end
				if wind then
					if windAt == nil then
						windAt, hurt, spots, at_, there, blow, fails, block, badIce = tick(), nil, shelters(b), 1, nil, nil, 0, nil, {}
						note("暴风雪来了", safe_ and "有冰晶" or "没看到冰晶,先去" .. spots[1][1])
					end
					if safe_ then
						if block ~= crystal then
							block, there, hurt = crystal, nil, nil
							note("躲到冰晶后面", math.floor(safe_.X), math.floor(safe_.Y), math.floor(safe_.Z))
						end
						goal = safe_
						if (me.Position - goal).Magnitude > 6 then there = nil
						else
							there = there or tick()
							if hurt and hurt > there + 0.6 then
								note("这块冰晶后面还是掉血,换一块")
								badIce[crystal], block, hurt = true, nil, nil
							end
						end
					elseif block and not real then
					else
					block = nil
					goal = spots[at_][2]
					local now = tick()
					if (me.Position - goal).Magnitude > 6 then there, blow = nil, nil
					else
						there = there or now
						if not blowing(m) then blow = nil else blow = blow or now end
						if hurt and hurt > there + 0.35 then
							note("在", spots[at_][1], "还是掉血,换地方")
							fails = fails + 1
							if spots[at_][1] == "上次没事的地方" and fails == 1 then Cfg.WindAt = nil end
							at_, there, blow, hurt = at_ % #spots + 1, nil, nil, nil
							goal = spots[at_][2]
						elseif blow and now - math.max(blow, there) > 1.3 and not spots[at_].Good then
							spots[at_].Good = true
							local mid_ = arenaAt()
							local d = goal - mid_
							Cfg.WindAt = { d.X, d.Y, d.Z }
							X.Save()
							note("在", spots[at_][1], "没有掉血,记住了", math.floor(goal.X), math.floor(goal.Y), math.floor(goal.Z))
						end
					end
					end
					state, X.Say = "躲暴风雪", "躲暴风雪"
				else
					if windAt then note("暴风雪停了") end
					windAt = nil
					local look = r.CFrame.LookVector
					local p, safe = choose(b, look, me.Position, low, was)
					if p then
						was = p
						local d = flat(p, b)
						goal = Vector3.new(p.X, math.max(b.Y, mid.Y + 8) + (d > 60 and 10 or 3), p.Z)
						local now_ = low and (X.Keep and "身上有 " .. X.Keep .. ",躲着回血" or "重置不了,躲着回血") or d < 20 and "背后" or "躲技能"
						if now_ == "躲技能" and state ~= now_ then dodged = dodged + 1 end
						state = now_
						X.Say = state == "背后" and "打 " .. m.Name or state
					end
				end
				if (me.Position - r.Position).Magnitude < 80 then pcall(TweenLib.AttackSome, function(x) return x == m end, TweenLib.AttackRadius) end
			end
			task.wait(0.03)
		end
	end)
	hb:Disconnect()
	X.Dueling, zones = nil, {}
	note("Krampus 这一场:躲了", dodged, "次,掉血", math.floor(lost), "红圈", X.Zones or 0, ok and "" or tostring(err):sub(1, 90))
	local h = m:FindFirstChildOfClass("Humanoid")
	if not body() then return false end
	hold()
	return not m.Parent or not h or h.Health <= 0
end
function X.LeaveArena(at)
	local mid, a = arenaAt()
	local floor = mid.Y + 3.7
	X.Say = "捡 Krampus 掉的东西"
	local c = at and Vector3.new(at.X, floor, at.Z) or nil
	local t0 = tick()
	local put, gone = nil, false
	local function go(p)
		local r = body()
		if not r then return end
		if put and (r.Position - put).Magnitude > 150 then gone = true return end
		put = p
		r.CFrame = CFrame.new(p)
		r.AssemblyLinearVelocity = Vector3.zero
		TweenLib.Pass()
	end
	local new, names, seen = {}, {}, 0
	local function rootOf(o)
		local top = o
		while top.Parent and top.Parent ~= workspace and (top.Parent.ClassName == "Model" or top.Parent.ClassName == "Tool") do top = top.Parent end
		return top
	end
	local sure, fresh = 0, tick()
	local pics, kinds = {}, {}
	pcall(function()
		local M = require(game:GetService("ReplicatedFirst").Spritesheets).MAP_WITH_EXT
		pics.candy, pics.sock = M["Candy1.png"], M["Christmas Stocking1.png"]
	end)
	local function same(img, e)
		if type(e) ~= "table" or e.Image == nil or tostring(e.Image) ~= tostring(img.Image) then return false end
		for _, k in ipairs({ "ImageRectOffset", "ImageRectSize" }) do
			if typeof(e[k]) == "Vector2" and (e[k] - img[k]).Magnitude > 1 then return false end
		end
		return true
	end
	local function kindOf(v)
		if v.Kind or not v.Img then return v.Kind end
		pcall(function()
			local k0 = v.Kind
			if same(v.Img, pics.candy) then v.Kind = "candy"
			elseif same(v.Img, pics.sock) or v.Img.Image == "" and v.Img:FindFirstChildOfClass("Frame") then v.Kind = "sock"
			elseif tick() - v.T > 1.5 then v.Kind = "other" end
			if v.Kind and not k0 then kinds[v.Kind] = (kinds[v.Kind] or 0) + 1 end
		end)
		return v.Kind
	end
	local function skip(v)
		local k = kindOf(v)
		return k == "candy" and X.Full() or k == "sock" and (X.Socks or 0) >= (X.SockMax or 99)
	end
	local function came(o)
		if seen > 600 then return end
		pcall(function()
			local pic = o:IsA("ImageLabel") or o:IsA("ImageButton")
			local q = o
			if pic then
				local g = o:FindFirstAncestorWhichIsA("BillboardGui") or o:FindFirstAncestorWhichIsA("SurfaceGui")
				q = g and g.Adornee or g and g:FindFirstAncestorWhichIsA("BasePart")
			elseif tick() - t0 < 2.5 then return end
			if not q or not q:IsA("BasePart") or q.Size.Magnitude > 24 then return end
			local top = rootOf(q)
			if top:FindFirstChildOfClass("Humanoid") or LP.Character and q:IsDescendantOf(LP.Character) then return end
			local v = new[q] or new[top]
			if not v then
				seen = seen + 1
				v = { P = q, T = tick(), N = 0 }
				new[pic and q or top] = v
				names[top.Name] = (names[top.Name] or 0) + 1
			end
			if pic and not v.Pic then v.Pic, v.Img, sure, fresh = true, o, sure + 1, tick() end
		end)
	end
	local con = on(workspace.DescendantAdded, came)
	local pg = LP:FindFirstChild("PlayerGui")
	local sig2 = pg and pg.DescendantAdded
	local con2 = sig2 and on(sig2, came)
	local picked, candy0 = 0, X.Candy or 0
	local function nextOne(pos, all)
		local best, bd, k = nil, math.huge, 0
		for o, v in pairs(new) do
			local ok, p = pcall(function() return v.P:IsDescendantOf(workspace) and v.P.Position end)
			if not ok or not p then
				if v.N > 0 then picked = picked + 1 end
				new[o] = nil
			elseif v.N < (kindOf(v) == "other" and 2 or 3) and (v.Pic or sure == 0) and not skip(v) and tick() - v.T > 0.15 and tick() > (v.Again or 0) and p.Y > mid.Y - 10 and p.Y < mid.Y + 30 and flat(p, mid) < 245 then
				k = k + 1
				if all then all[k] = v end
				local d = flat(p, pos)
				if d < bd then best, bd = v, d end
			end
		end
		return best, k
	end
	hold()
	while not off() and inside() and tick() - t0 < 12 and not (sure > 0 and (nextOne(mid) ~= nil or tick() - fresh > 1)) and (sure > 0 or nextOne(mid) == nil or tick() - t0 < 8) do task.wait(0.1) end
	TweenLib.CancelTweenOnly()
	TweenLib.Unhold()
	local got0, t1, idle_ = #X.Gained(), tick(), tick()
	local function waiting()
		for _, v in pairs(new) do if v.N > 0 and tick() < (v.Again or 0) and not skip(v) then return true end end
		return false
	end
	local e0 = a and a:FindFirstChild("ExitPortal")
	local gate_ = e0 and e0:FindFirstChild("Core") and e0.Core.Position or mid + Vector3.new(0, 15.5, 222)
	local function plan(from)
		local left, L = {}, {}
		nextOne(from, left)
		local at = from
		while #left > 0 do
			local bi, bd = 1, math.huge
			for i, v in ipairs(left) do
				local d = flat(v.P.Position, at)
				if d < bd then bi, bd = i, d end
			end
			L[#L + 1] = table.remove(left, bi)
			at = L[#L].P.Position
		end
		local n = #L
		if n > 60 then return L end
		local function P(i) return i < 1 and from or i > n and gate_ or L[i].P.Position end
		for _ = 1, 12 do
			local better = false
			for i = 1, n - 1 do
				for j = i + 1, n do
					if flat(P(i - 1), P(j)) + flat(P(i), P(j + 1)) < flat(P(i - 1), P(i)) + flat(P(j), P(j + 1)) - 0.5 then
						local x, y = i, j
						while x < y do
							L[x], L[y] = L[y], L[x]
							x, y = x + 1, y - 1
						end
						better = true
					end
				end
			end
			if not better then break end
		end
		return L
	end
	local route, planned, rest_ = {}, -1, 0
	while not off() and not gone and inside() and tick() - t1 < 40 do
		local dt = RunS.Heartbeat:Wait()
		local me = body()
		if not me then break end
		local at = put or me.Position
		if fresh > planned or #route == 0 then
			local ok, L = pcall(plan, at)
			route, planned = ok and L or {}, tick()
		end
		local room_ = math.max(TweenLib.LiveSpeed(), 50) * dt
		local pos, busy = at, #route > 0
		while tick() >= rest_ and room_ > 0 and route[1] do
			local v = route[1]
			local ok, p = pcall(function() return v.P:IsDescendantOf(workspace) and v.P.Position end)
			if not ok or not p or skip(v) then table.remove(route, 1)
			else
				local to = Vector3.new(p.X, floor, p.Z)
				local d = to - pos
				if d.Magnitude > room_ then pos, room_ = pos + d.Unit * room_, 0
				else
					pos, room_ = to, 0
					table.remove(route, 1)
					v.N, v.Again = v.N + 1, tick() + 0.8
					if v.N > 1 then rest_ = tick() + 0.12 end
				end
			end
		end
		go(pos)
		if busy then idle_ = tick()
		elseif not waiting() and tick() - fresh > 1 and (sure > 0 or tick() - idle_ > 1.5) then break end
	end
	nextOne(mid)
	con:Disconnect()
	if con2 then con2:Disconnect() end
	local L = {}
	for n, k in pairs(names) do if #L < 25 then L[#L + 1] = n .. "x" .. k end end
	local left_ = 0
	for _, v in pairs(new) do if v.Pic and skip(v) then left_ = left_ + 1 end end
	note("掉出来的:", table.concat(L, " "), "有图片的", sure, "糖果", kinds.candy or 0, "袜子", kinds.sock or 0, "别的", kinds.other or 0, "满了不捡", left_, "用了", math.floor((tick() - t1) * 10) / 10, "秒 捡到", picked, "进背包", #X.Gained() - got0)
	if picked + left_ == 0 then X.LootCode = true end
	if left_ == 0 and picked == 0 and #X.Gained() == got0 and (X.Candy or 0) <= candy0 then
		local t2 = tick()
		while c and not off() and not gone and inside() and tick() - t2 < 14 do
			local k = tick() - t2
			local rr, aa = 4 + k * 4, k * 3.4
			local p = Vector3.new(c.X + math.cos(aa) * rr, floor, c.Z + math.sin(aa) * rr)
			if flat(p, mid) < 240 then go(p) end
			RunS.Heartbeat:Wait()
		end
	end
	X.Say = "从 Krampus 那里出去"
	local e = a and a:FindFirstChild("ExitPortal")
	local core = e and e:FindFirstChild("Core")
	local door_ = core and core.Position or mid + Vector3.new(0, 15.5, 222)
	if not gone and inside() then TweenLib.MoveTo(CFrame.new(door_.X, floor + 3, door_.Z - 14), function() return off() or not inside() end, 5, 30) end
	TweenLib.CancelTweenOnly()
	TweenLib.Unhold()
	t0 = tick()
	put = nil
	while not off() and not gone and inside() and tick() - t0 < 12 do
		local k = (tick() - t0) % 0.8 / 0.8
		go(Vector3.new(door_.X, floor + 3, door_.Z - 14 + 28 * k))
		RunS.Heartbeat:Wait()
	end
	TweenLib.Cancel()
	note("Krampus", inside() and "出不来" or "出来了")
	if X.LootCode and decompile and writefile and not inside() then
		X.LootCode = nil
		task.spawn(function()
			pcall(function()
				if isfile and isfile("Nish/xmas_loot_code.txt") then return end
				local out = {}
				for _, n in ipairs({ "CandySpillView", "GhostChaseFx" }) do
					local f = LP.PlayerScripts:FindFirstChild("HalloweenLocal")
					local m = f and f:FindFirstChild(n)
					if m then
						local ok, v = X.Within(20, function() return decompile(m) end)
						out[#out + 1] = "===== " .. n .. "\n" .. tostring(ok and v)
					end
				end
				writefile("Nish/xmas_loot_code.txt", table.concat(out, "\n"))
			end)
		end)
	end
end
function X.Full() return X.Candy ~= nil and X.Candy >= (X.Max or 5000) end
function X.CanSwap()
	if not Cfg.Swap or not Cfg.Deliver or CURRENT_SEA ~= 3 or X.LeftSend ~= 0 or X.Full() or tick() < (X.SwapNext or 0) then return false end
	if X.Reset and X.Reset - clock() < 180 then return false end
	local n = X.Socks or 0
	if n < 10 then return false end
	return not (Cfg.Krampus and Cfg.CallKr) or Cfg.SwapTurn or n >= 20 and not X.CanCall()
end
local function restock()
	local ok, v = pcall(function() return require(LP.PlayerScripts.ChristmasLocal.SantaConfig) end)
	local c = ok and type(v) == "table" and v.COMMANDS
	if ok then note("圣诞老人的设置", X.FlatText(v)) end
	for k, x in pairs(type(c) == "table" and c or {}) do
		if type(x) == "string" and (tostring(k) .. x):lower():find("restock", 1, true) then return x end
	end
	for _, x in pairs(type(c) == "table" and c or {}) do
		if type(x) == "string" and x ~= "Status" then return x end
	end
	return "Restock"
end
function X.Swap()
	TweenLib.TpDist, TweenLib.Soft = 100, false
	X.Say = "找圣诞老人换礼物"
	local r = body()
	if not r then return end
	local f = workspace:FindFirstChild("NPCs")
	local m = f and f:FindFirstChild("Santa Claus")
	local ok, p = pcall(function() return m:GetPivot().Position end)
	p = ok and p or Vector3.new(-1042, 22.3, -14511)
	if (p - r.Position).Magnitude > 1500 and tick() > (X.NoRide or 0) then
		if sleigh() then X.JustOut = nil return end
		if off() then return end
		X.NoRide = tick() + 60
	end
	if not TweenLib.MoveTo(toward(p + Vector3.new(0, 3, 6)), off, 3, 120) then
		if not off() then X.SwapNext = tick() + 120 end
		return
	end
	hold(CFrame.lookAt(p + Vector3.new(0, 3, 6), p + Vector3.new(0, 3, 0)))
	task.wait(0.6)
	askSanta()
	if off() or not X.CanSwap() then return end
	local cmd = restock()
	local ok2, v = X.Within(8, function() return rem("ChristmasSanta"):InvokeServer(cmd) end)
	task.wait(0.5)
	askSanta()
	local good = (X.LeftSend or 0) > 0
	note("袜子换礼物", cmd, ok2, X.FlatText(v), good and "换到了" or "没换成", "还能送", X.LeftSend)
	X.SwapNext = tick() + (good and 20 or 600)
	X.TreeAt = nil
	if good then Cfg.SwapTurn = false X.Save() end
end
function X.CanCall()
	return Cfg.Krampus and Cfg.CallKr and X.TreeFull and X.TreeOpen and X.KrState == nil and X.KrPhase() == nil and tick() > (X.CallNext or 0) and CURRENT_SEA == 3 and not X.HourSoon(300)
end
function X.CallKrampus()
	local function fail(why, sec)
		X.CallNext = tick() + (sec or 120)
		note("叫 Krampus", why)
	end
	TweenLib.TpDist, TweenLib.Soft = 100, false
	X.Say = "去找 Tree Elf 交材料"
	local r = body()
	if not r then return end
	local p = elf() or Vector3.new(-1311, 31.7, -14694.5)
	if (p - r.Position).Magnitude > 1500 and tick() > (X.NoRide or 0) then
		if sleigh() then X.JustOut = nil return end
		if off() then return end
		X.NoRide = tick() + 60
	end
	if not TweenLib.MoveTo(toward(p + Vector3.new(0, 4, 6)), function() return off() end, 3, 120) then
		if not off() then fail("飞不过去") end
		return
	end
	hold(CFrame.lookAt(p + Vector3.new(0, 4, 6), p + Vector3.new(0, 4, 0)))
	task.wait(0.6)
	askTree()
	if off() or not X.CanCall() then return end
	local e = rem("ChristmasTreeElf")
	X.Express = nil
	local ok, v = X.Within(8, function() return e:InvokeServer("Summon") end)
	local t0 = tick()
	while not off() and not X.Express and tick() - t0 < 3 do task.wait(0.1) end
	note("交材料", ok, X.FlatText(v), X.Express and "开始了" or "没反应")
	X.TreeAt = nil
	if not X.Express then fail("没叫成") return end
	X.CallNext = tick() + 60
	X.Socks = math.max((X.Socks or 0) - 10, 0)
	Cfg.SwapTurn = true
	X.Save()
	TweenLib.Cancel()
	X.Say = "等 Krampus 出来"
	t0 = tick()
	while running() and body() and not inside() and tick() - t0 < 45 do task.wait(0.1) end
	if inside() then
		gate.In, gate.Char, gate.Bad = tick(), LP.Character, 0
		note("Krampus", "进来了")
	else note("Krampus", "没有被送进去") end
end
task.spawn(function()
	local rs = RS:WaitForChild("Remotes", 60)
	local e = rs and rs:WaitForChild("ChristmasKrampusExpress", 60)
	if not e or not X.Live then return end
	on(e.OnClientEvent, function(what) if what == "Begin" then X.Express = tick() end end)
end)
end
local function arena()
	gate.Char = gate.Char or LP.Character
	if gate.Char ~= LP.Character then
		gate.In, gate.Char, gate.Next, X.TreeAt = nil, nil, nil, nil
		gate.Been = tick()
		note("Krampus", "死了,出来了")
		return
	end
	local m = krampus(2000)
	if m then
		gate.In = tick()
		if X.Duel(m) then
			gate.In, gate.Char, gate.Next = nil, nil, tick() + 60
			X.TreeAt = nil
			note("Krampus", "打死了")
			if inside() then X.LeaveArena(X.KrAt) end
		end
		return
	end
	X.Say = "等 Krampus 出来"
	if tick() - gate.In > 45 then gate.In, gate.Char, gate.Next = nil, nil, tick() + 60 end
	task.wait(0.3)
end

local function rest()
	local r, h = body()
	if not r or h.Health / h.MaxHealth > 0.3 or X.Ignore() then return end
	X.Say = "血少,上去回血"
	local t0 = tick()
	TweenLib.MoveTo(CFrame.new(r.Position + Vector3.new(0, 180, 0)), off, 5, 10)
	hold()
	while not off() and tick() - t0 < 30 do
		local _, h2 = body()
		if h2 and h2.Health / h2.MaxHealth > 0.75 then return end
		task.wait(0.3)
	end
end
do
local MID = Vector3.new(-1054.5, 23.2, -14531.4)
local function hourKey() return LP.UserId .. ":" .. math.floor((clock() + 120) / 3600) end
function X.HourSoon(sec)
	if not Cfg.Hourly or CURRENT_SEA ~= 3 or (X.HourMiss or 0) >= 2 or Cfg.HourDone == hourKey() then return false end
	local t = clock() % 3600
	return t > 3600 - sec or t < 150
end
local function giftTool()
	local f = X.GiftFull
	if f and f.Parent and (f.Parent == LP.Character or f.Parent == LP:FindFirstChild("Backpack")) then return f end
	for _, w in ipairs({ LP.Character or false, LP:FindFirstChild("Backpack") or false }) do
		for _, o in ipairs(w and w:GetChildren() or {}) do
			if o.ClassName == "Tool" and o.Name:find("Holiday Gift", 1, true) then return o end
		end
	end
end
local tried, whose_ = {}, {}
local function whose(o)
	local out = 0
	local function look(v, key)
		if v == nil or out == 1 then return end
		if v == LP or v == LP.UserId or tostring(v) == tostring(LP.UserId) then out = 1 return end
		for _, p in ipairs(Players:GetPlayers()) do
			local hit = v == p or v == p.UserId or tostring(v) == tostring(p.UserId)
			if not hit and type(v) == "string" and #v < 80 then
				hit = v == p.Name or v == p.DisplayName or key == "text" and (#p.Name > 3 and v:find(p.Name, 1, true) or p.DisplayName and #p.DisplayName > 3 and v:find(p.DisplayName, 1, true))
			end
			if hit then out = p == LP and 1 or -1 if out == 1 then return end end
		end
		if type(key) == "string" and (key:lower():find("owner") or key:lower():find("userid")) and tonumber(v) and tonumber(v) > 0 then out = -1 end
	end
	pcall(function()
		local all = o:GetDescendants()
		table.insert(all, 1, o)
		for i, d in ipairs(all) do
			if i > 200 then break end
			for k, v in pairs(d:GetAttributes()) do look(v, k) end
			if d:IsA("ValueBase") then look(d.Value, d.Name)
			elseif d:IsA("TextLabel") then look(d.Text, "text")
			elseif d:IsA("ProximityPrompt") then look(d.ObjectText, "text") look(d.ActionText, "text") end
		end
	end)
	return out
end
local fly_ = {}
local function landed(top, p)
	local o = fly_[top]
	if not o then
		fly_[top] = { P = p, T = tick(), First = tick() }
		return false
	end
	if (o.P - p).Magnitude > 1.2 then o.P, o.T = p, tick() end
	return tick() - o.T > 0.3 or tick() - o.First > 8
end
local function promptAt(q)
	local ok, p = pcall(function() return q.Parent:IsA("Attachment") and q.Parent.WorldPosition or q.Parent:IsA("BasePart") and q.Parent.Position or q.Parent:GetPivot().Position end)
	return ok and p or nil
end
local function giftCount()
	local n = 0
	for _, w in ipairs({ LP.Character or false, LP:FindFirstChild("Backpack") or false }) do
		for _, o in ipairs(w and w:GetChildren() or {}) do if o.ClassName == "Tool" and o.Name:find("Holiday Gift", 1, true) then n = n + 1 end end
	end
	return n
end
local function chase(q, top, patient)
	local p = promptAt(q)
	local r = body()
	if not p or not r then return false end
	local had, kept = giftCount(), X.Kept
	local function got_() return giftCount() > had or X.Kept > kept end
	local function gone_() return off() or not q:IsDescendantOf(workspace) end
	if (r.Position - p).Magnitude > 100 then
		TweenLib.MoveTo(toward(p + Vector3.new(0, 3, 0)), function()
			local a, b = body(), promptAt(q)
			return gone_() or not a or not b or (a.Position - b).Magnitude < 95
		end, 3, 15)
	end
	TweenLib.CancelTweenOnly()
	TweenLib.Unhold()
	local t0, rot, jump, nextPress, n, down = tick(), nil, true, 0, 0, nil
	while tick() - t0 < 15 do
		if got_() then return true end
		if gone_() then
			local t1 = tick()
			while not off() and tick() - t1 < 0.8 do if got_() then return true end task.wait(0.03) end
			return false
		end
		local dt = math.min(tonumber(RunS.Heartbeat:Wait()) or 1 / 60, 0.1)
		r, p = body(), promptAt(q)
		if r and p then
			rot = rot or TweenLib.RotOf(CFrame.lookAt(Vector3.zero, Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z + 0.001)))
			local to = p + Vector3.new(0, 3, 0)
			local v = to - r.Position
			local step = math.max(TweenLib.LiveSpeed(), 50) * dt
			local near = v.Magnitude <= step + 1
			if jump and v.Magnitude <= 100 then near = true end
			jump = false
			r.CFrame = CFrame.new(near and to or r.Position + v.Unit * step) * rot
			r.AssemblyLinearVelocity, r.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			TweenLib.Pass()
			if landed(top, p) and near then down = down or tick() end
			if near and tick() > nextPress then
				n = n + 1
				local hold_ = not fireproximityprompt or n % 4 == 0
				nextPress = tick() + 0.25 + (hold_ and (tonumber(q.HoldDuration) or 0) + 0.15 or 0)
				task.spawn(function() pcall(function()
					if hold_ then q:InputHoldBegin() task.wait((q.HoldDuration or 0) + 0.15) q:InputHoldEnd()
					else fireproximityprompt(q) end
				end) end)
			end
			if down and tick() - down > (patient and 2.2 or 0.9) then break end
		elseif not r then return false end
	end
	return got_()
end
local function present()
	local f = workspace:FindFirstChild("_WorldOrigin")
	local r = body()
	local best, bs, at, top, n = nil, math.huge, nil, nil, 0
	for _, o in ipairs(f and r and f:GetChildren() or {}) do
		if o.Name == "Present" then
			n = n + 1
			local w = whose(o)
			if whose_[o] == nil then
				local L = {}
				pcall(function() for k, v in pairs(o:GetAttributes()) do L[#L + 1] = tostring(k) .. "=" .. tostring(v) end end)
				note("看到礼物", w == 1 and "我的" or w == -1 and "别人的" or "看不出是谁的", table.concat(L, " "):sub(1, 200))
			end
			whose_[o] = w
			for _, q in ipairs(w >= 0 and o:GetDescendants() or {}) do
				if q:IsA("ProximityPrompt") and q.Enabled ~= false then
					local p = promptAt(q)
					local d = p and (p - r.Position).Magnitude + (tried[o] or 0) * 10000 - w * 1e6 or math.huge
					if d < bs then best, bs, at, top = q, d, p, o end
				end
			end
		end
	end
	return best, at, top, n
end
local busy, seen_, nextTry, fails = false, setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
function X.GiftReady()
	local o = giftTool()
	if not o or tick() < (X.GiftNext or 0) then return false end
	if Cfg.GiftDo == "Store" then return X.GiftFull == o end
	return Cfg.Hourly
end
local ask_ = { On = false, Till = 0, Keep = false }
local function askWindow()
	local p = LP:FindFirstChildOfClass("PlayerGui")
	local g = p and p:FindFirstChild("DialogueGui")
	return g, g and g:FindFirstChild("DialogueWindow", true)
end
local function askPress(want)
	local _, w = askWindow()
	local best, bn = nil, -1
	for _, o in ipairs(w and w:GetDescendants() or {}) do
		local n = o:IsA("GuiObject") and tonumber(o.Name:match("^Option(%d+)$"))
		local b = n and (o:FindFirstChild("Button") or o:FindFirstChildWhichIsA("GuiButton", true))
		if b then
			local t = {}
			for _, x in ipairs(b:GetDescendants()) do if x:IsA("TextLabel") then t[#t + 1] = { x.AbsolutePosition.X, x.Text } end end
			table.sort(t, function(a, c) return a[1] < c[1] end)
			for i, x in ipairs(t) do t[i] = x[2] end
			local s = table.concat(t):gsub("<[^>]*>", ""):gsub("%s", ""):lower()
			if want and s:find(want, 1, true) or not want and n > bn then best, bn = b, n end
		end
	end
	if not best then return false end
	pcall(function()
		for _, k in ipairs({ "Activated", "MouseButton1Click" }) do
			local sig = best[k]
			if firesignal then firesignal(sig)
			elseif getconnections then for _, c in ipairs(getconnections(sig)) do c:Fire() end end
		end
	end)
	return true
end
function X.NoAsk(sec)
	ask_.Till = math.max(ask_.Till, tick() + sec)
	if ask_.On then return end
	ask_.On = true
	task.spawn(function()
		local DC, hid, clean, pressAt = nil, nil, tick(), tick()
		task.spawn(function() pcall(function() DC = require(RS:FindFirstChild("DialogueController")) end) end)
		while X.Live do
			pcall(function()
				local g, w = askWindow()
				if g and g.Enabled then hid = g g.Enabled = false end
				local up = w ~= nil
				if type(DC) == "table" and DC.getActiveDialogue and DC.getActiveDialogue() ~= nil then
					up = true
					if not ask_.Keep then DC.close() end
				elseif w and not ask_.Keep and tick() - clean > 1.2 and tick() - pressAt > 1 then
					pressAt = tick()
					askPress(nil)
				end
				if not up then clean = tick() elseif not ask_.Seen then ask_.Seen = true note("弹窗出来了,自动关掉") end
			end)
			if tick() > ask_.Till and (tick() - clean < 0.1 or tick() > ask_.Till + 20) then break end
			RunS.Heartbeat:Wait()
		end
		if hid then pcall(function() hid.Enabled = true end) end
		ask_.On, ask_.Till = false, 0
	end)
end
local function gone(o) return o.Parent == nil or o.Parent ~= LP.Character and o.Parent ~= LP:FindFirstChild("Backpack") end
X.Kept = 0
local function fullText(t)
	t = tostring(t):gsub("<Color=[^>]*>", ""):lower()
	return t:find("only store", 1, true) or t:find("can't store", 1, true) or t:find("cannot store", 1, true) or t:find("storage", 1, true) and t:find("full", 1, true) or t:find("maximum", 1, true)
end
function X.GiftSay(t)
	if busy and fullText(t) and tick() - (X.FruitAt or -9) > 3 then
		X.GiftFull = busy
		note("礼物盒存到上限了", tostring(t):sub(1, 120))
	end
end
local function stock(o)
	local id, n, seen = o:GetAttribute("ItemId"), 0, false
	pcall(function()
		local IRS = require(RS:WaitForChild("ItemReplicationService", 2))
		local function look(it)
			if type(it) ~= "table" or it.ItemId == nil then return end
			seen = true
			if tostring(it.ItemId) == tostring(id) then n = n + (tonumber(it.Value) or 0) end
		end
		local items = IRS:GetItems(IRS.KEYS.QUANTITY)
		if type(items) == "function" then for a, b in items do look(type(b) == "table" and b or a) end
		else for _, it in pairs(items) do look(it) end end
	end)
	return id and seen and n or nil
end
local function grab(o)
	local _, h, c = body()
	if not h or h.Sit or c ~= LP.Character then return false end
	X.Carry = true
	if o.Parent ~= c then
		pcall(function() h:EquipTool(o) end)
		local t0 = tick()
		while o.Parent ~= c and X.Live and tick() - t0 < 1 do task.wait(0.03) end
		task.wait(0.15)
	end
	return o.Parent == c
end
function X.StoreGift()
	local o = giftTool()
	if not o or busy or X.GiftFull == o then return end
	busy, X.GiftFull = o, nil
	X.NoAsk(3)
	pcall(function()
		if seen_[o] == nil then
			seen_[o] = true
			local t = {}
			for k, v in pairs(o:GetAttributes()) do t[#t + 1] = tostring(k) .. "=" .. tostring(v) end
			for _, c in ipairs(o:GetChildren()) do t[#t + 1] = c.Name .. "[" .. c.ClassName .. "]" end
			note("礼物盒的样子", o.Name, table.concat(t, " "):sub(1, 400))
		end
		X.Unwrapped = nil
		for i = 1, 2 do
			if not grab(o) then nextTry[o] = tick() + 1.5 return end
			X.NoAsk(3)
			local ev = o:FindFirstChild("ConsumeEvent")
			if i == 2 and ev then X.Within(4, function() return ev:InvokeServer("Display") end) task.wait(0.3) end
			local ok, v = X.Within(6, function() return rem("CommF_"):InvokeServer("StoreHolidayGift") end)
			if type(v) == "string" and fullText(v) then X.GiftFull = o end
			local t0 = tick()
			while not gone(o) and X.GiftFull ~= o and tick() - t0 < 1.2 do task.wait(0.03) end
			local n = not gone(o) and stock(o) or nil
			note("存礼物盒", o.Name, "第", i, "次", ok, X.FlatText(v), gone(o) and "存好了" or X.GiftFull == o and "满了" or "没存进去", "仓库里", n or "?", "最多", X.GiftMax or 5)
			if gone(o) or X.GiftFull == o or not X.Live then return end
			if n and n >= (X.GiftMax or 5) or i == 2 and n == nil then X.GiftFull = o return end
		end
		fails[o] = (fails[o] or 0) + 1
		if fails[o] >= 3 then X.GiftFull = o return end
		nextTry[o] = tick() + 10
	end)
	ask_.Keep, X.Carry = false, nil
	X.NoAsk(3)
	if X.Unwrapped then pcall(X.StoreAll) end
	if gone(o) then X.Kept = X.Kept + 1
	elseif X.GiftFull == o then X.GiftNext = 0 end
	busy = false
end
local function openGift()
	local o = giftTool()
	if not o then return end
	X.NoAsk(8)
	if not grab(o) then X.GiftNext = tick() + 1.5 return end
	local c, name, ev = LP.Character, o.Name, o:FindFirstChild("ConsumeEvent")
	if not ev then X.GiftNext = tick() + 30 note("礼物打不开", name, "没有 ConsumeEvent") return end
	X.Unwrapped = nil
	local n0 = #X.Fruits()
	local function say(w) return X.Within(6, function() return ev:InvokeServer(w) end) end
	say("Display")
	task.wait(0.6)
	local ok, v = say("Use")
	local t0 = tick()
	local again = false
	while running() and X.Unwrapped == nil and tick() - t0 < 6 do
		if not again and tick() - t0 > 0.6 and o.Parent == c then again = true task.spawn(say, "Display") end
		task.wait(0.1)
	end
	local got = X.Unwrapped
	note("开礼物", name, ok, X.FlatText(v), got or "没开出来")
	if not got then X.GiftNext = tick() + 6 return end
	X.GiftNext = tick() + 1
	X.Carry = nil
	t0 = tick()
	while running() and #X.Fruits() <= n0 and tick() - t0 < 3 do task.wait(0.05) end
	pcall(X.StoreAll)
	t0 = tick()
	while running() and #X.Fruits() > n0 and tick() - t0 < 0.5 do task.wait(0.05) end
	note("存果", #X.Fruits() <= n0 and "存好了" or "没空间,留在身上")
	X.NoAsk(3)
	task.spawn(function()
		task.wait(3)
		if Cfg.HookOn then X.Report("礼物开到 " .. got, "整点礼物", got) end
	end)
end
function X.OpenGift()
	X.Opening = true
	local ok, e = pcall(openGift)
	if not ok then note("开礼物出错", e) X.GiftNext = tick() + 10 end
	X.Opening, X.Carry = nil, nil
end
local function canOpen() local _, h = body() return h ~= nil and not h.Sit and not rolling and not inside() and not gate.In end
task.spawn(function()
	while X.Live do
		task.wait(0.15)
		local o = X.On and not busy and not X.Opening and body() and giftTool()
		if o then
			if Cfg.GiftDo == "Store" and X.GiftFull ~= o then
				if tick() > (nextTry[o] or 0) then X.StoreGift() end
			elseif X.GiftReady() and canOpen() then
				if X.GiftFull == o then
					note("存满了,直接打开", o.Name)
					X.GiftFull, nextTry[o] = nil, tick() + 30
				end
				X.OpenGift()
			end
		end
	end
end)
function X.HourLead()
	local r = body()
	if not r then return 10 end
	local d = (MID - r.Position).Magnitude
	if d > 1500 and tick() > (X.NoRide or 0) then return 10 end
	return math.clamp(d / math.max(TweenLib.LiveSpeed(), 50) + 5, 10, 90)
end
task.spawn(function()
	while X.Live do
		task.wait(0.15)
		local r = body()
		local go = X.On and r and room == nil and r.Position.Y > -5000 and not gate.In and not r.Anchored and not X.Flee and X.Say ~= "坐雪橇去圣诞岛" and X.HourSoon(X.HourLead()) or false
		if go and not X.Rush and not X.InHour then note("快整点了,放下手上的事:", X.Say) end
		X.Rush = go
	end
end)
function X.HourGift()
	local key = hourKey()
	TweenLib.TpDist, TweenLib.Soft = 100, false
	X.Say = "去等整点礼物"
	local r = body()
	if not r then return end
	if (MID - r.Position).Magnitude > 1500 and tick() > (X.NoRide or 0) then
		if sleigh() then X.JustOut = nil return end
		if off() then return end
		X.NoRide = tick() + 60
	end
	if not TweenLib.MoveTo(toward(MID + Vector3.new(0, 25, 0)), off, 5, 100) then return end
	local got, seen, kept = 0, false, X.Kept
	tried, whose_, fly_ = {}, {}, {}
	while not off() and Cfg.Hourly do
		local t = (clock() + 120) % 3600 - 120
		if t > 150 or t < -110 then break end
		if X.Kept > kept then got = got + 1 break end
		local q, p, top = present()
		if q then
			seen = true
			X.Say = "捡整点礼物"
			local k = tried[top] or 0
			tried[top] = k + 1
			if chase(q, top, k > 0) then
				got = got + 1
				note("捡到整点礼物", got, math.floor(p.X), math.floor(p.Y), math.floor(p.Z), "这个试了", k + 1, "次")
				break
			elseif not off() then note("这个礼物拿不起来,换下一个", k + 1) end
		else
			X.Say = "等整点礼物"
			hold()
			task.wait(0.15)
		end
	end
	if off() then return end
	if got > 0 or not Cfg.Hourly then X.HourMiss = 0
	else
		X.HourMiss = seen and 0 or (X.HourMiss or 0) + 1
		note("这个整点没拿到礼物", seen and "看到了但是没捡起来" or "没看到礼物", X.HourMiss)
	end
	if Cfg.Hourly then Cfg.HourDone = key X.Save() end
end
end
local function step()
	X.Doing, X.InHour = false, nil
	TweenLib.TpDist, TweenLib.Soft = 50, true
	local r = body()
	if not r and gate.In then gate.In, gate.Char, gate.Next, X.TreeAt = nil, nil, nil, nil gate.Been = tick() end
	if not LP.Team or not r then X.Say = LP.Team and "等人物出来" or "选阵营" task.wait(0.5) return end
	if X.Flee then X.Escape() return end
	if not TweenLib.AttackReady() then X.Say = "攻击还在加载" task.wait(0.5) return end
	X.Began = X.Began or tick()
	if X.Candy == nil and tick() - X.Began < 3 then X.Say = "看有多少糖果" task.wait(0.2) return end
	if gate.In or Cfg.Krampus and krampus(500) then gate.In, X.Doing = gate.In or tick(), true arena() return end
	if room and not inside() and tick() - room.T < 10 then arrived() return end
	if inside() then inRoom() return end
	rest()
	r = body()
	if not r then return end
	equip()
	if X.TreeAt == nil or tick() - X.TreeAt > (X.KrState == "Cleared" and 6 or Cfg.Krampus and 40 or 300) then
		X.TreeAt = tick()
		task.spawn(askTree)
	end
	if X.HourSoon(math.max(X.HourLead(), X.Going and 35 or 0)) then
		X.InHour, X.Going = true, false
		X.HourGift()
		X.InHour = nil
		return
	end
	if calling() and not X.HourSoon(240) then join() return end
	local can = canSend()
	if Cfg.Krampus and Cfg.CallKr and X.Full() then
		if X.Tree == nil then
			local t0 = tick()
			while X.Tree == nil and not off() and tick() - t0 < 2 do task.wait(0.1) end
		end
		if X.CanCall() then X.Going = false X.CallKrampus() return end
		if Cfg.Boxes and nearBox(r.Position) then can = false end
	end
	if not can then X.Going = false end
	if not X.Going and Cfg.Boxes then
		local m = giftMob(r.Position, 250)
		if m then
			hunt = hunt or { At = r.Position, T = tick(), Tries = 0 }
			fight(m)
			return
		end
		if hunt and finishHunt() then return end
	end
	if not can and X.CanSwap() then X.Swap() return end
	if not can and X.CanCall() then X.CallKrampus() return end
	if X.RollVisit and not X.Going and not X.HourSoon(40) then X.VisitSeller() return end
	if can and not X.HourSoon(35) then X.Going = true deliver() return end
	if not Cfg.Boxes then X.Say = "等下一批礼物" hold() task.wait(1) return end
	local b, bd = nearBox(r.Position)
	if b and X.ByRide(r.Position, bd) then
		if sleigh() then X.JustOut = nil return end
		X.NoRide = tick() + 120
		if off() then return end
		r = body()
		b = r and nearBox(r.Position)
	end
	if b then openBox(b) return end
	X.Say = "没有盒子了,等刷新"
	hold()
	task.wait(0.5)
end
task.spawn(function()
	local f, old = "Nish/kaitun_log.txt", nil
	if not writefile then return end
	pcall(function() if isfile and isfile(f) then writefile("Nish/kaitun_log_old.txt", readfile(f)) end end)
	while X.Live do
		task.wait(15)
		local last = #X.Log .. tostring(X.Log[#X.Log])
		if last ~= old then
			old = last
			pcall(function()
				if makefolder and not (isfolder and isfolder("Nish")) then makefolder("Nish") end
				writefile(f, string.format("圣诞记录\n现在:%s | 开着 %s | 糖果 %s / %s | 还能送 %s | 出错 %s\n%s", tostring(X.Say), tostring(X.On), tostring(X.Candy), tostring(X.Max), tostring(X.LeftSend), tostring(X.Err), table.concat(X.Log, "\n")))
			end)
		end
	end
end)
task.spawn(function()
	local last, at, mark = nil, tick(), nil
	local idle_ = { ["等下一批礼物"] = true, ["等整点礼物"] = true, ["没有盒子了,等刷新"] = true, ["等烟囱"] = true, ["等 Krampus 出来"] = true, ["坐雪橇去圣诞岛"] = true, ["血少,上去回血"] = true }
	local told = nil
	while X.Live do
		task.wait(1)
		local b = X.On and body()
		if X.Say ~= told and (idle_[X.Say] or idle_[told]) then note(idle_[X.Say] and "停着:" or "接着做:", X.Say, "糖果", X.Candy, "/", X.Max) end
		told = X.Say
		local now = table.concat({ X.Boxes, X.Mobs, X.Sent, X.Candy or 0, room and room.Last or 0 }, " ")
		if not b or X.Fleeing or idle_[X.Say] or X.Say:sub(1, 4) == "打 " or last == nil or (b.Position - last).Magnitude > 4 or now ~= mark then
			last, at, mark = b and b.Position or nil, tick(), now
		elseif tick() - at > 20 then
			note("卡住了,重新开始", X.Say)
			X.Kick = true
			local _, h = body()
			local deep = inside()
			room, hunt, gate.In, gate.Char = nil, nil, nil, nil
			TweenLib.Cancel()
			local keep = deep and X.Precious()
			if keep then note("身上有", keep, "不重置") pcall(function() RS.Remotes.CommF_:InvokeServer("TeleportToSpawn") end)
			elseif deep and h then h.Health = 0 end
			task.wait(1.5)
			X.Kick, last = nil, nil
		end
	end
end)
task.spawn(function()
	while X.Live do
		if X.On then
			local ok, e = pcall(step)
			if not ok then
				warn("[Xmas] " .. tostring(e))
				X.Err = tostring(e)
				task.wait(1)
			end
			task.wait()
		else task.wait(0.3) end
	end
end)

do
	local Lighting = game:GetService("Lighting")
	local RS = game:GetService("ReplicatedStorage")
	local PlayersS = game:GetService("Players")
	local RunS = game:GetService("RunService")
	local Terrain = workspace:FindFirstChildOfClass("Terrain")
	local LV = { On = false, Taken = {}, Conns = {} }
	local function isLava(v)
		local n = v.Name
		if n == "Lava" then return true end
		if n == "LavaParts" then
			local p = v.Parent
			local gp = p and p.Parent
			return p ~= nil and (p.Name == "CircleIsland" or p.Name == "GhostShipInterior") and gp ~= nil and gp.Name == "Map"
		end
		return false
	end
	local function take(v)
		if not LV.On or not v.Parent or not isLava(v) then return end
		local parent = v.Parent
		if pcall(function() v.Parent = nil end) then
			table.insert(LV.Taken, { Obj = v, Parent = parent })
		end
	end
	function LV.Start()
		if LV.On then return end
		LV.On = true
		task.spawn(function()
			for _, root in ipairs({ workspace, RS }) do
				local ok, list = pcall(function() return root:GetDescendants() end)
				if ok then
					for i = 1, #list do
						if not LV.On then return end
						local v = list[i]
						local n = v.Name
						if n == "Lava" or n == "LavaParts" then pcall(take, v) end
						if i % 4000 == 0 then task.wait() end
					end
				end
			end
		end)
		for _, root in ipairs({ workspace, RS }) do
			table.insert(LV.Conns, root.DescendantAdded:Connect(function(v)
				local n = v.Name
				if n == "Lava" or n == "LavaParts" then task.defer(function() pcall(take, v) end) end
			end))
		end
	end
	function LV.Stop()
		LV.On = false
		for _, c in ipairs(LV.Conns) do pcall(function() c:Disconnect() end) end
		LV.Conns = {}
		for _, t in ipairs(LV.Taken) do
			pcall(function() t.Obj.Parent = t.Parent end)
		end
		LV.Taken = {}
	end
	local FG = { On = false, Run = 0, Taken = {}, Fog = nil }
	local function clearFog()
		if FG.Fog == nil then FG.Fog = { Lighting.FogStart, Lighting.FogEnd } end
		Lighting.FogEnd = 9e9
		for _, name in ipairs({ "LightingLayers", "Sky" }) do
			local v = Lighting:FindFirstChild(name)
			if v then
				v.Parent = nil
				table.insert(FG.Taken, v)
			end
		end
		for _, v in ipairs(Lighting:GetChildren()) do
			if v:IsA("Atmosphere") and v.Name ~= "NishGraySky" and v.Name ~= "NishMood" then
				v.Parent = nil
				table.insert(FG.Taken, v)
			end
		end
	end
	function FG.Start()
		if FG.On then return end
		FG.On = true
		FG.Run = FG.Run + 1
		local my = FG.Run
		task.spawn(function()
			while FG.On and FG.Run == my do
				pcall(clearFog)
				task.wait(1)
			end
		end)
	end
	function FG.Stop()
		if not FG.On then return end
		FG.On = false
		FG.Run = FG.Run + 1
		pcall(function()
			for _, v in ipairs(FG.Taken) do
				if not Lighting:FindFirstChild(v.Name) then v.Parent = Lighting end
			end
			if FG.Fog then Lighting.FogStart, Lighting.FogEnd = FG.Fog[1], FG.Fog[2] end
		end)
		FG.Taken, FG.Fog = {}, nil
	end
	local WT = { On = false, Run = 0, Saved = setmetatable({}, { __mode = "k" }), Conns = {}, Watched = setmetatable({}, { __mode = "k" }) }
	local WEFFECT = { ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true, Sparkles = true }
	local WORDS = { "foam", "wave", "ripple", "splash", "whitecap", "waterfx", "watereffect" }
	local function wsave(obj, prop, val)
		local t = WT.Saved[obj]
		if not t then t = {} WT.Saved[obj] = t end
		if t[prop] == nil then
			local ok, old = pcall(function() return obj[prop] end)
			if not ok then return end
			t[prop] = { old }
		end
		pcall(function() if obj[prop] ~= val then obj[prop] = val end end)
	end
	local function keep(obj, props)
		local function apply() if WT.On then for p, val in pairs(props) do wsave(obj, p, val) end end end
		apply()
		for p in pairs(props) do
			pcall(function()
				table.insert(WT.Conns, obj:GetPropertyChangedSignal(p):Connect(function() task.defer(apply) end))
			end)
		end
	end
	local gone = setmetatable({}, { __mode = "k" })
	local function vanish(v)
		if gone[v] or not WT.On then return end
		gone[v] = true
		if v:IsA("Texture") or v:IsA("Decal") then keep(v, { Texture = "", Transparency = 1 })
		elseif v:IsA("SurfaceAppearance") then wsave(v, "Parent", nil)
		elseif v:IsA("SurfaceGui") or v:IsA("BillboardGui") then wsave(v, "Enabled", false)
		elseif v:IsA("ImageLabel") or v:IsA("ImageButton") then keep(v, { ImageTransparency = 1 })
		elseif WEFFECT[v.ClassName] then wsave(v, "Enabled", false)
		elseif v:IsA("MeshPart") then keep(v, { Transparency = 1, LocalTransparencyModifier = 1, TextureID = "" })
		elseif v:IsA("BasePart") then keep(v, { Transparency = 1, LocalTransparencyModifier = 1 }) end
	end
	local function waterName(v)
		local n = v.Name:lower()
		if n == "waterbase-plane" then return false end
		for _, w in ipairs(WORDS) do if n:find(w, 1, true) then return true end end
		return false
	end
	local function watch(v)
		if WT.Watched[v] or not WT.On then return end
		if waterName(v) then WT.Watched[v] = true pcall(vanish, v) return end
		local props
		if v:IsA("Texture") then props = { "OffsetStudsU", "OffsetStudsV", "Texture", "StudsPerTileU", "StudsPerTileV" }
		elseif v:IsA("MeshPart") then props = { "TextureID" }
		elseif v:IsA("Decal") then props = { "Texture" }
		elseif (v:IsA("ImageLabel") or v:IsA("ImageButton")) and v:FindFirstAncestorWhichIsA("SurfaceGui") then props = { "ImageRectOffset", "Position" } end
		if not props then return end
		WT.Watched[v] = true
		local n, conns = 0, {}
		for _, p in ipairs(props) do
			local ok, c = pcall(function()
				return v:GetPropertyChangedSignal(p):Connect(function()
					n = n + 1
					if n >= 3 then
						for _, x in ipairs(conns) do x:Disconnect() end
						pcall(vanish, v)
					end
				end)
			end)
			if ok then conns[#conns + 1] = c table.insert(WT.Conns, c) end
		end
	end
	function WT.Start()
		if WT.On then return end
		WT.On = true
		WT.Run = WT.Run + 1
		local my = WT.Run
		task.spawn(function()
			local hookedWC = setmetatable({}, { __mode = "k" })
			while WT.On and WT.Run == my do
				pcall(function()
					local wo = workspace:FindFirstChild("_WorldOrigin")
					local wc = wo and wo:FindFirstChild("WaterCFrame")
					if wc and not hookedWC[wc] then
						hookedWC[wc] = true
						pcall(vanish, wc)
						for _, v in ipairs(wc:GetDescendants()) do pcall(vanish, v) end
						table.insert(WT.Conns, wc.DescendantAdded:Connect(function(v) pcall(vanish, v) end))
					end
					local cam = workspace.CurrentCamera
					for _, v in ipairs(cam and cam:GetChildren() or {}) do
						if v:IsA("BasePart") and (v.Size.X >= 200 or v.Size.Z >= 200) then
							pcall(vanish, v)
							for _, d in ipairs(v:GetDescendants()) do pcall(vanish, d) end
						end
					end
				end)
				task.wait(2)
			end
		end)
		task.spawn(function()
			local ok, list = pcall(function() return workspace:GetDescendants() end)
			if not ok then return end
			local t0 = os.clock()
			for i = 1, #list do
				if not (WT.On and WT.Run == my) then return end
				pcall(watch, list[i])
				if i % 64 == 0 and os.clock() - t0 > 0.003 then task.wait() t0 = os.clock() end
			end
		end)
	end
	function WT.Stop()
		if not WT.On then return end
		WT.On = false
		WT.Run = WT.Run + 1
		for _, c in ipairs(WT.Conns) do pcall(function() c:Disconnect() end) end
		WT.Conns = {}
		for obj, t in pairs(WT.Saved) do
			for prop, w in pairs(t) do pcall(function() obj[prop] = w[1] end) end
		end
		WT.Saved = setmetatable({}, { __mode = "k" })
		WT.Watched = setmetatable({}, { __mode = "k" })
		gone = setmetatable({}, { __mode = "k" })
	end
	local FB = { Kept = {}, On = {}, Saved = {}, Conns = {} }
	local EFFECT = { ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true, Sparkles = true, Explosion = true }
	local LIGHT = { PointLight = true, SpotLight = true, SurfaceLight = true }
	local KEEP = { Locations = true, CannonBall = true }
	local ZERO, CLEAR
	pcall(function() ZERO, CLEAR = NumberRange.new(0), NumberSequence.new(1) end)

	local function set(flag, obj, prop, val)
		local reg = FB.Saved[flag]
		if not reg then reg = setmetatable({}, { __mode = "k" }) FB.Saved[flag] = reg end
		local t = reg[obj]
		if not t then t = {} reg[obj] = t end
		if t[prop] == nil then
			if prop == "Parent" then FB.Kept[obj] = true end
			local ok, old = pcall(function() return obj[prop] end)
			if not ok then return end
			t[prop] = { old }
		end
		pcall(function() if obj[prop] ~= val then obj[prop] = val end end)
	end
	local function restore(flag)
		local reg = FB.Saved[flag]
		FB.Saved[flag] = nil
		if not reg then return end
		local n = 0
		for obj, t in pairs(reg) do
			n = n + 1
			if n % 1500 == 0 then task.wait() end
			for prop, w in pairs(t) do
				pcall(function() obj[prop] = w[1] end)
			end
		end
	end

	local mClass = setmetatable({}, { __mode = "k" })
	local function classModel(m)
		local c = mClass[m]
		if c ~= nil then return c or nil end
		if m:FindFirstChildOfClass("Humanoid") then
			c = (m == LP.Character and "local") or (PlayersS:GetPlayerFromCharacter(m) and "player") or "npc"
		else
			c = false
		end
		mClass[m] = c
		return c or nil
	end
	local function owner(v)
		local m = v.Parent
		while m and m ~= workspace do
			if m:IsA("Camera") or m.Name == "NishServer" then return "ignore" end
			if m:IsA("Model") then local c = classModel(m) if c then return c end end
			m = m.Parent
		end
		return "map"
	end
	local worldOrigin = nil
	local function inWorldOrigin(v)
		worldOrigin = worldOrigin or workspace:FindFirstChild("_WorldOrigin")
		return worldOrigin ~= nil and v:IsDescendantOf(worldOrigin)
	end

	FB.Mine = function(v)
		local p = v.Parent
		if v.Name == "NishAngel" or (p and p.Name == "NishAngel") then return true end
		local f = workspace:FindFirstChild("NishFx")
		local s = workspace:FindFirstChild("NishServer")
		return f ~= nil and v:IsDescendantOf(f) or s ~= nil and v:IsDescendantOf(s)
	end
	local function killFx(flag, v)
		if FB.Mine(v) then return end
		local cn = v.ClassName
		if cn == "ParticleEmitter" then set(flag, v, "Enabled", false) if ZERO then set(flag, v, "Lifetime", ZERO) end
		elseif cn == "Trail" or cn == "Beam" then set(flag, v, "Enabled", false) if CLEAR then set(flag, v, "Transparency", CLEAR) end
		elseif cn == "Explosion" then set(flag, v, "Visible", false)
		elseif LIGHT[cn] then set(flag, v, "Enabled", false) set(flag, v, "Brightness", 0)
		else set(flag, v, "Enabled", false) end
	end

	local APPLY = {}
	APPLY.Effects = function(v)
		if EFFECT[v.ClassName] and not inWorldOrigin(v) and owner(v) ~= "local" then killFx("Effects", v) end
	end
	APPLY.Highlight = function(v) if v.ClassName == "Highlight" then set("Highlight", v, "Enabled", false) end end
	APPLY.Lights = function(v) if LIGHT[v.ClassName] then killFx("Lights", v) end end
	APPLY.Textures = function(v)
		local cn = v.ClassName
		if cn == "Decal" or cn == "Texture" then
			local p = v.Parent
			if p and p:IsA("BasePart") and owner(p) ~= "map" then return end
			set("Textures", v, "Transparency", 1)
		elseif cn == "MeshPart" then
			if v.TextureID ~= "" and owner(v) == "map" then set("Textures", v, "TextureID", "") end
		elseif cn == "SurfaceAppearance" then
			local p = v.Parent
			if p and owner(p) == "map" then set("Textures", v, "Parent", nil) end
		end
	end
	APPLY.MeshLow = function(v)
		if v:IsA("MeshPart") or v:IsA("UnionOperation") then set("MeshLow", v, "RenderFidelity", Enum.RenderFidelity.Performance) end
	end
	APPLY.SelfFx = function(v)
		local c = LP.Character
		if not c or not v:IsDescendantOf(c) then return end
		if EFFECT[v.ClassName] or LIGHT[v.ClassName] or v.ClassName == "Highlight" then killFx("SelfFx", v)
		elseif v:IsA("ForceField") then set("SelfFx", v, "Visible", false) end
	end
	APPLY.SkillFx = function(v)
		if not inWorldOrigin(v) then return end
		local p = v
		while p and p ~= worldOrigin do if KEEP[p.Name] then return end p = p.Parent end
		if EFFECT[v.ClassName] or LIGHT[v.ClassName] or v.ClassName == "Highlight" then killFx("SkillFx", v) end
	end
	APPLY.Post = function(v)
		if v:IsA("PostEffect") then set("Post", v, "Enabled", false)
		elseif v:IsA("Atmosphere") and v.Name ~= "NishGraySky" and v.Name ~= "NishMood" then set("Post", v, "Density", 0) set("Post", v, "Haze", 0) set("Post", v, "Glare", 0) end
	end
	local SCAN = { "Effects", "Highlight", "Lights", "Textures", "MeshLow", "SelfFx", "SkillFx" }
	local ALL = { "Quality", "Shadows", "LowWater", "Grass", "Post", "Effects", "Highlight", "Lights", "Textures", "MeshLow", "SelfFx", "SkillFx" }
	local function applyAll(v)
		for _, f in ipairs(SCAN) do pcall(APPLY[f], v) end
	end
	local want, now, busy = false, false, false
	local function hook()
		if #FB.Conns > 0 then return end
		local list, from, run = {}, 1, false
		FB.Conns[1] = workspace.DescendantAdded:Connect(function(v)
			list[#list + 1] = v
			if run then return end
			run = true
			task.defer(function()
				local t0 = os.clock()
				while list[from] and want do
					local o = list[from]
					list[from] = false
					from = from + 1
					if o.Parent then
						applyAll(o)
						if WT.On then pcall(watch, o) end
					end
					if from % 16 == 0 and os.clock() - t0 > 0.002 then task.wait() t0 = os.clock() end
				end
				list, from, run = {}, 1, false
			end)
		end)
		FB.Conns[2] = Lighting.DescendantAdded:Connect(function(v) if want then pcall(APPLY.Post, v) end end)
	end
	local GLOBAL = {}
	GLOBAL.Quality = {
		on = function()
			pcall(function() set("Quality", settings().Rendering, "QualityLevel", Enum.QualityLevel.Level01) end)
			pcall(function() set("Quality", UserSettings():GetService("UserGameSettings"), "SavedQualityLevel", Enum.SavedQualitySetting.QualityLevel1) end)
			pcall(function() set("Quality", game:GetService("Lighting"), "EnvironmentDiffuseScale", 0) end)
			pcall(function() set("Quality", game:GetService("Lighting"), "EnvironmentSpecularScale", 0) end)
			pcall(function() set("Quality", game:GetService("SoundService"), "AmbientReverb", Enum.ReverbType.NoReverb) end)
			if sethiddenproperty then pcall(sethiddenproperty, game:GetService("Lighting"), "Technology", Enum.Technology.Compatibility) end
		end,
	}
	GLOBAL.MeshLow = {
		on = function() pcall(function() set("MeshLowG", settings().Rendering, "MeshPartDetailLevel", Enum.MeshPartDetailLevel.Level04) end) end,
		off = function() restore("MeshLowG") end,
	}
	GLOBAL.Shadows = {
		on = function()
			set("Shadows", game:GetService("Lighting"), "GlobalShadows", false)
			set("Shadows", game:GetService("Lighting"), "ShadowSoftness", 0)
		end,
	}
	GLOBAL.LowWater = {
		on = function()
			if not Terrain then return end
			set("LowWater", Terrain, "WaterWaveSize", 0)
			set("LowWater", Terrain, "WaterWaveSpeed", 0)
			set("LowWater", Terrain, "WaterReflectance", 0)
			set("LowWater", Terrain, "WaterTransparency", 0)
		end,
	}
	GLOBAL.Grass = {
		on = function()
			if Terrain and sethiddenproperty then pcall(sethiddenproperty, Terrain, "Decoration", false) end
			local cl = Terrain and Terrain:FindFirstChildOfClass("Clouds")
			if cl then set("Grass", cl, "Enabled", false) end
			pcall(function() set("Grass", workspace, "GlobalWind", Vector3.new(0, 0, 0)) end)
		end,
		off = function()
			if Terrain and sethiddenproperty then pcall(sethiddenproperty, Terrain, "Decoration", true) end
			restore("Grass")
		end,
	}
	GLOBAL.Post = {
		on = function()
			hook()
			for _, v in ipairs(game:GetService("Lighting"):GetDescendants()) do pcall(APPLY.Post, v) end
		end,
	}
	local function scan(root)
		local ok, list = pcall(function() return root:GetDescendants() end)
		if not ok then return end
		local t0 = os.clock()
		for i = 1, #list do
			if not want then return end
			if list[i].Parent then applyAll(list[i]) end
			if i % 64 == 0 and os.clock() - t0 > 0.003 then task.wait() t0 = os.clock() end
		end
	end
	local function start()
		for _, f in ipairs(ALL) do FB.On[f] = true end
		hook()
		for _, f in ipairs(ALL) do if GLOBAL[f] and GLOBAL[f].on then pcall(GLOBAL[f].on) end end
		FG.Start()
		scan(workspace)
		local un = RS:FindFirstChild("Unloaded")
		if un and want then scan(un) end
		if not want then return end
		LV.Start()
		WT.Start()
	end
	local function stop()
		for _, f in ipairs(ALL) do FB.On[f] = false end
		for _, c in ipairs(FB.Conns) do pcall(function() c:Disconnect() end) end
		FB.Conns = {}
		LV.Stop()
		FG.Stop()
		WT.Stop()
		for _, f in ipairs(ALL) do
			if GLOBAL[f] and GLOBAL[f].off then pcall(GLOBAL[f].off) end
			restore(f)
		end
		FB.Kept = {}
	end
	function X.Boost(on)
		want = on and true or false
		if busy then return end
		busy = true
		task.spawn(function()
			while now ~= want do
				now = want
				local ok, err = pcall(now and start or stop)
				if not ok then warn("[Nish] FPS boost: " .. tostring(err)) end
			end
			busy = false
		end)
	end
	if Cfg.Boost then task.delay(5, function() if X.Live and Cfg.Boost then X.Boost(true) end end) end
end
local function un85(str)
	local map, out = {}, {}
	for i, c in ipairs({ ("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ.-:+=^!/*?&<>()[]{}@%$#"):byte(1, -1) }) do map[c] = i - 1 end
	for i = 1, #str, 5 do
		local a, b, c, d, e = str:byte(i, i + 4)
		local v = (((map[a] * 85 + map[b]) * 85 + (map[c] or 84)) * 85 + (map[d] or 84)) * 85 + (map[e] or 84)
		local s4 = string.pack(">I4", v)
		out[#out + 1] = e and s4 or s4:sub(1, d and 3 or c and 2 or 1)
	end
	return table.concat(out)
end
local TITLE_FONT = "0096101e^S00riPpG5]4t<$Nu0003V0001bv@kT[0$CyL000dX0000)xjk>202CRw006d<0000gxkz<9L91CD000j5005?QxK$Q.0}?R:0002i0000SxLp%=2!g590002>0000AxL?<o*B.9j0004!0008)y&r/(PY%SX000eO0004EzddWd0[49V0003p0000wzEEx[jbNA*0065V0007/AbP/t%dooD006dF0000w0096100961=1kOguK]o(02(4700000W[#h400000>qM}W%7qoi1><b<0000000000000000096119KUf000g-%7qps1>&}S0000000000000000002j009610kezw015Ya0000200000015Ya0SSi20000000Av60GWo+0001f0aV6f0e{[*0aV6f0e{[k0qVV}0SSxd0000200Ao400ri30000000000002qYpG4mz03zpw19KUf000az02kFl009610005(16+*a03zmx0Ruu(0CIJl0G^uf0X<V=0)Q+=0Xae(19%}h0$b7A0x{F*0C}/h0HA+V0)7Aa0]i*^0xHgp0-n]e0zAEK0U+QG0<hHN0FyBx0=d?u0/u@V0($tL0.@Ze0+ztR0!ZKp0/)r30+8bW0DFd=0FZSN0T!$?0/)ru0Xsrj0&M7+1apc]0)Z?F0>ecX0!QD!0]r[90ZV>c0Y{w40*&}%0&D1q0xya]0^1yW0*%200U>WA1dYz70(1YF0>ecU0(Ub[0>56T0[WFf0:kL(0*%2p0&k>B0>XG)1hU2/0(Ubv0/N920Y6!S0M+r40Vz410P0^U0?PCZ0!{Wp0-e(10)Z?F0>ecX0!QD!0]r[90ZV>c0Y{w40*&}%0&D1q0xya]0^1yW0*%200U>WA1dYz70(1YF0>ecU0(Ub[0>56T0[WFf0:kL<0*%2p0&k>B0>XG)1hU2/0(Ubv0/N920Y6!S0Sq#u0Vp$Z0Yy1<0{oK90G^uc0XKDV0*J.}0/N940J=tz1bM#:0^jM91Mxyw0H%b11e#mG1=@YA1Mxyw0-n{!0D[B?0]i*+0B#e60C?.e0-e(60@z@R0(Uch0zrzC0wjtN0oj4A1HFct1e#mN10)]P15e:31gn930&D210)Z?F0)Z?F0)Z?F0)Z?F0)Z?F0)Z?F1r^-J0!QD!0ZV>c0ZV>c0ZV>c0ZV>c0xyaX0xya[0xya[0xya[1bl=*0(1YF0>ecU0>ecU0>ecU0>ecT0>ecU0*0xa0>ecU0&k>B0&k>B0&k>B0&k>B0/N920*iI@1onz50)Z?F0)Z?F0)Z?F0)Z?F0)Z?F0)Z?F1r^-J0!QD!0ZV>c0ZV>c0ZV>c0ZV>c0xyaX0xya[0xya[0xya[0+zt20(1YF0>ecU0>ecU0>ecU0>ecT0>ecU0]i?D0>ecU0&k>B0&k>B0&k>B0&k>B0/N920*iI@0/N920000100ri40000c00Ao!0000a00&Ma00idH0hxK}0rr900000w0h6s*0iVw4%kr}T%gXJD0096100&M8000000097c0at>p000000000(0hxM]0PTrP13lP#1c0z(1s<Rk1H!J]1Qkb)1=SYh208%(2oi#c2J(vG2:CX.2}Ds23ag9C3q?ew3S)!A3)#EC49/qq4ttn%4Sh=J4=!c@51j4N5qpXC5Hd)O5=rnZ61[}/6ib.a6Ixde6-w+v6[v4D78E-F7gXh%7C=>#7UPY&7)bWH8g0g68sOLG8M1Da8<88#94@qb9s9Wn9M/Aw9+3hWa6oR.apoldaFx}ZaX:bFa}(fjbv@aub.deSc1[QLcrqKgdhBv2duM80dTJVjd&fZUe7u9Bef#&PeIO&=e@.I^fJZ3Hf?0?ugheJIgOV^1h1&!Jht/v:hZZM9i3phbipn!kiMKl#i]A7%jk&qvjP4uDj)>HxkgI(gkKZ{Ek/k[0lo4rClTi1Qm3Zn9mD)oRm^&&&ne+4hnFsWjn-roso5Ao{ozqa[o..tqp7{xMpzlJUpX)[Dq58@-qrQ[#00rhG%j^S@1et&n04!fJ0vxcvci:X+0%Y2C7zW=57b!9n12&a+0r%q#gcL:#hzb4UcjQ7TobZqwarH>3cl%Pq1Rhy+fb$=y1Rh$lgA3Me@+.^7fbt=I5D-dp5f-5ogB9Rou>KH^3L1mzQnBFx9utK@4*rdA6*dzuNOaOC@pqQ00s][.2[d}08WuVO86]m:01Pc90Y*C]02$$$000V<hA9/4cNHh/cmpbA2mZ?v1@w4kh-rMgj{9-4hz)xucmg8!2mZ?v1@w3<h-wIX8W=#+3K3Ol6+R]h86Gd?7Ajj#2}M=t4?Y@Y4Krku3iQIk5E{03fba)zdK+(xg7$#Gb)6wCh69I/e*Z@w6a(8&4H0>1usl!Oci:LO1oGtM5hDpd8w9X/4&V314K9OJsZ1Ywcj6.R0%eD7%hLa30<&4]0a(jK0003Thyy9Vbq}Cshyo^#2l>wq1{Lq<h-r0gci<.V2l>wq1{L>+12&1u1{Utp2l>wG78w?z1%9*Z7b!9fhA9JLhWfD>1{L>V78E-Ah-rMMhA0GLhyy9VcPi>whz$^A1{Utp2r1F0hz$R#84c&V5eMGc2[d4JasnPI5Hd&dkQ3Qx4KSUN4?oJ*ej{{31}RjX9vhQc2NH.Ui2-Up4J3&B0%YCT5FL/X2O4a.j%f}e1PXVa10eu[6Ba)W4JEhw7ypGQ5el902]9*<i}9E/2oD8L2O4dYkMQoO4IPx*4Hr^{5Ilr*a1P0Ti0fr^bPXN68xpjUx/VIb2Ng?O5G88Z1Tb#G2NyXu4?/{51R8s)8winX0$(UxcKf>Z4hocU6:LW13Ku?EaX<Y[1P!=q5E/uY1{2&ka{d]-b0l}I2l=kha{FkK00ibx%f@9R1haXw000Vp1{Utp2l>}W9S(SK1%$VAe=(jZ1@v%&78vX<1{UtF7zX[/hA0GfgCZ^I0YJ1&0W/rwj{8Pp6=3#U1%9*Z7b[zVh-r0gcmpYfh-r0gci<.V?v}dzjwVX3eH}]oj%psvbqzk33)3Gj3>rpX7=ifm0S-uvbnp^]1Rp$v3K[KEd&X<ab1bAQ6:Uo/arH{}1pkhj3(Ho89UwR!3i{Oj4iMJ62myXybo!SK3(/uj0sx8Sz-fZ:aS8WM8WV&L3kToW3iyzp3j^N*86xv%7y?YU5EFWN8BU+H6^a?mc{6js9tp4Sdie%51pM296+}(g6:Lf=4>fa-5/iCD6:$)j6Fz&<9Xess00Jt^%mlr(162sZ09oel0d1RB0x8nLci>1.cNHh/cNHe/ci:X+0U#N/78E-47zX}[12Q&LhX2]{1@n0<7b[zX6db4Ncmg8!1{URu78vY478E-Bj{9-4cij>$6=3#U1{MC4co19<0tVBP1{UtpcNH=ghA9/40[em#9337ulQA%NiV/mK5&7Nzgzh5)7yp&+9Ue]p6*je^aR+qksT=yTz^14@6cdU%4hR/Gze0uJ0U=pTf=pVX5*x7M4ga6]5H!FNe/k&K4GVXj@MCSO0r@Yqeen)74H9T=7Y?IV1{kkt6e6$k0S-Vp2nXr%0?Z/ea$aVSeGCl31T$Ve4I]uM3K[g-w[9b09%@w+1Qud.hA<FJ4HA[tN#@aDc]8LB0$uC/D4ZM.@&cUV5doiS0%]tJkUaKmh4x%30%]$Ve&tTf6Er!n1r[S#i2$yJ2NsK07CNoM@.iFod(d@3i0PWn6!*Qxd<tSb00Anq%lP(N19BPm09xkh001qX7AJVqhA0GLhyx*#cPi>wj{05Ucl<Yt1{LqVcmpYfh-r0ge=(jZ4G=}u1@m%<78vX<1{Utp78vYc0Yz$}11bAOj{9.V76T%F1{L.B1$7-Pcn)^#76hX)2[E^+6akP@5FtcW5fqF<4g9ET3iHRw5d/Y$eePoY7C]>JlKcvfjuCXIbT%{J4?GcO8Y5X>3OCc)8w&&oeH<yZj@Wpo1sUD1aU2bY69]0+5evnDn]kjF0wDOPgb]WG3K)vy0r-&t3LK9Z9UwU?2OwpbbOyR26D[5eiV/wdcpsF7bp9<62m8t0g-^=4jWyw38w9(DarS{mkP?0.1Q+OG0OdJEi1NkM6:ks9eHH@vcJp4>7.N5-8ab>@hVJ*U00-N10yWaZ02+?q6fVHShA0AHcNHe/ci>1.2l>$W7b[d&4K98q2)pzA4K8Yy6aMurcjHOw6Eszt0=X=biY!k(6:kc!4&(c7fE6X5qx3}?0T5Pb00ib{%k0^71jd2Y000Vx0U#N/7b[cfcNHe#hA9JwcEV1ca1fb>oc>tV3m)ejlny-gdfDtS)E5}qeGj-[2OxXqZRiMQA54y]%dPFz0xymO02CRn0vxcvci:U&7zW+@0%Y2D7b[zV0u@a-rtunP1o/UW0t^sMc(1mmg^twc3iGJVu>iwy4I]TIRLZ2DCQ:Zp2p.Tj+gV*@%lfK(0*:1p07^d<0x8qLci<.V2r1F0hyo^#2l>wqcmg8!ci<.>78vX<1{Utp7AJSlgb.3H1{Lqp9S^b[hA9JLhX)eB7bEZ8hz#{fcmpYf0=oz87c<}}c>(*}2[FshdgW1e3kjJ$dP4Mwbp(FkhcRyB0tb?:bnp?AeeFA<0%w&w91-$#1QU+C5*XtHaTe0w0#97Has*p<aQxnm9s8-J1qSQdeKQK0ehHGY4<hGi2[^){c{X<-9$wL&5Fb/&5dw^M8w0=j8XJw-1qAjKb[g>8bm>p]5frOC3k9st%g5bA0+?.n06g8W0wVLXcmg8!cNG6RhA9JvcNHe/ci:XV1{Utp2l>wG78vYc0Yz$}hA7*A2l>$W78E-Ah-rMMhz$R977HPP3>i[3gFF8=1{$LF5hUpt9s05)4Nta=5/Re:bm>d(4?Gc=gA3A10S%U.a}>.51QC!LjAQV@4IPG%6D)IV0V9v36=vO}9%@n!5Hy<B0$tIr5!+%l5c@QC0rJxe10fihbm$s{2NHXHcswUm0@@r4%b3+%0iMrT02LXo7D}{Whyo^#cmpbA2l>wq1@w3<h-rMN3lyld2[3+C6d:}o910GD8w1ecd&5WlA%:3nb[Q.b4IoM^3iQ#2wIk2g2l$nh2(<@a%7hpi0HJ{F02LXo0%PLS78E-4h-rMMhz#{fcmpb!bo^Q0x!Z>y9#kOp6?>@n84D#X6aUT07CY=ttlkAzhwW>W7y*S-69XEG85aRu78vbZ4GDFf%kB1u0k5rc022tjcK7Q[h.)L#h-rJKcmpbI0V?vN9W})vbPmi@1PY[#a2k8SnF-V<4GN7P7ZQY.7Cuj62Pj]*00ibm%jdk[1b^d50003DcmpbB4H07w7zW=578vY4hA9/6h-rJI0TGL]8896Jn(nFRhX3e%0TYqB9#kUe2O/Z8t2!il4*9%?bm=4Pdt0$ZLxv@-5En)K2[^QN2n5n9I<ooCc(iy900rhK%l*2d1783G05sJO0vxcvci:X+1qR^?78E-47zX[/j{9eVci>q42l>wq4G!7h0Yz#30%feWwJqkGbSepL83gM*5h+mHp9.&2dlprU3>0s+.XrT-0s]OFc[N7!78Wt+4gU3HhuKNgbmaO)94L@QGNX7@94RHg5^5pIa#kBZT4jWcmG#srgheB5uo]Rp2rC^]gbJStec2UJ%mccR0AGq904d:D0x8nLcmg8!ci:UV1{Lqp1@m%<4G=}u78E-47zX[/j{p%X3jX0}iuwXD5F2i.e!Fr&3MoY&9tYj/0T].VfbLPt1QC[+aT50g!exqt6DmqX0Toby8+zm+6a+VYlZ%o/b]N*j3>0mA3k1?fFqn-100ib7%l6I>1783#001@w12&yBcmpzF2l>wq1{L?U7zW=AhA9/47zWF-2l>wF78F1]7AJSoh:ds5hz#{fcmpb!2l>y*e).KG7-1h43(6sjnMNSBJ4+XF1RzgVgbgx{88J@)3>jdxu#y6z3<M[y2m84W76$iQ6c4=dsytFY7yZSN6:$J)7A=?waY8iucN7&xll)y7b[QB]zbq8]7y*MN2lCwB7+D^p2)&!1zF%kp2[^):2mhaV5^wKC1owSf4H-WC0$k!McjZ.10rAx800ib4%l6I/17Is80003ThA9/3cmpzE1{URu2l>$=0Yz#312zXG77HxJ1@w3<h-qA/78v8U2mZ!ZcNHeB1{L?U7zW=xgb.6Hhyo:#cme+xf&5/baQe(gbsU6+8ZE<mg7UuH5&qNa6B#od91iC+3(R@$v<&rssUz6M6BtcH5!+%iiyLCto=<VG0#hOwIA+3]hwWhlb{<rT0F.vu8wLFgr4GEF4*raxasF&SaS}me1{>!D5F2fQ4>/}e9$x+OfA}W-5c%m3c>)vi0$=mT2nmmI5/zoxdLr}9lpsi:5FCcC%gnl(0!*.&0673E0003ThA9JvcOtGGci:X+1QtkE7zW=578w?!hA7*B1@n0<78E-Ah-rMMhA0GLhyx*#cNG0X12*z*2l>wl7AkaB3K^{:g=El49u(sxmOlirhXMV64IQJj6^TRArXj%<1R8m.fbboq1Q=B!7CuQy4*rjA3Lrq696=}+b]4TsgIcVusFd>%9teU$92w!+1}}$Eqc3T>aR#Bs7Cuym0T5Ym1ZJ(48X9k/1QbhCfN2$!0S-xl6CzM5bnIB}ogZo[I:NWM00ibl%mDC216kE)0003ThA9JLcNHe/ci<.V2l>zq1{UtF7zW=59S!kUhA0uD78E-42nvvE4GW$8e=(jZ1@w3>78w?)12&a+cNH5@hutB1F&+1+2N7Fx5<5:Oq-LHsh4x<34&uo12mI7R5dQ326cmwZ3JQ?H3MZ/UcjRsHcL3){0vYNzkrh+dc<?WPm]AL3bM-u05c&sH8w+dCeDV7Z4gs!2Q^b}z3Li)V1{Ueh1Q22j1p3a!7bcBk7ZyP?2){Xs2[4mQb@l[H0urKw6KN7NegK<700rhC%lG!617.D.06g8W0x8?{hyo!711bAx1{Lqx0#A0X7zW=AhA9/4cP0BScNHeBj{8Pp1{UtpcNHYc0s*=cnF}<M3)E2C5d]Y>5!5u3m&hpd6dk%{eL4(M6cf7:8uQx?gBB4%IvH<Ra}tT$7-U%!8uF}<G/*d)4*AHM3J*Fi1}p]uWwYizcoTaj5dP3I5doakpfGs?e*}$Q3jtq#aqj[Z4nFSrg7K:xdGxCH%lfHw0!7kT05axM0s/hp1@n0<78E-Ah:ds5hyo^#cmpb!bmT!X1{L>+0#zZ*h:drADOO]dn/O9s5!=(l7zWo7v@llB6-!)Ra@p[wa2OB(A4hId5c-:Y69/sc7zw.&j{4xCK=>+(7-Tb19195Q5LG42P*{1M7.XRx8v((P3>J*J5/7&[85AO]3K3Op2Npti%hUf90^B/Z03Rz006peX0x8?.cmpb!2l>wq1@n0+0%Y2C7zW=AhA9JLcmg8#hu+c61{UtpcOtDTg=ErJ6by=ScmgSe0-f^B6egT)El{XMbpLiubs11a0%I+de[50:a%4%kixYGh@]1Ra0s/ISlM3gw2).bdL0qlN6BbTz0TZhAmNn4EaShteks{w.7b4KcaWoPS4HiN%cNzwUpa4hKUmI)6b[?WG2M>II4gS%]kMN=pydw{[j3S=E%jmkm0ZlY@044X8000Vp2l>wF78E-47zX[/j{9e+11bAx1{Lqx0#zZ*7zW=B1$828hA9/47zW+<2eA#C3Kc.w2P1^78y2$]J+Z-T0VJ{/fFMx?g..o2cKym>ohb)oya7Fx5^eHE3)u@A5FCPYaoqHMpZvHs3KdaL3jvgIgm1/nl[H?/e!]3a3MfA{twwdmi.Qv]1cU5w1S]oN93mf<6B1*#ojd-3%iH-70q((}022tU000Vp9S!bMj{0V3h8V^ecjQ7V1%9*Z7b!9fe=)yE4GWsC5*n!y7:Qdl1oX-KefD&07^!xk8yc7Ik)WR]4<q@mfE4njMkRg[4?PV#3K):*h4o&#8.g&:7Bf}j0%*7[4j0et2NpLGaPIGz%eD300jJ2E02tL:000*012&a+cOtD82l>wq1@w4lhz$TU12zX@0YJ1&0W/r80:k)C78c@.b}P/R9tnI+cj{Upegq8DJ%lKJe/tML77gfB2n/0oaV7zPIvgZYe!/iV8X0I!3k2TLhZ5Ow0rJVhIxBY26bqMi4h7lzcjpj<bqYx3%k:l?0K8Si04E%G0x8?-cmpb!1{Lqx0%Yqr2l>[S7zW/578E-Ah-rPMcmpb!cPi<-LnsAk7:oCa9vq:Ai5SJ95FtuJ0%eJa4]F@*783#Y1{bwI9zOpGzunY36Chxd3<V}B2)}H^7ZZG!aTmK42Np.B2P=eO3KdjVc>^v75f?(ae=U>M%kB3[0ZlVP02LX<000V<hwWb!cNHe/cmpb!1{Lqp1@w3<7zW=5hA0GLhyx*#cNH5+4GV>t1@w3<7zW=%yU0Ix5cSjC2[O^AC6Xu!6C?5Y7Z*/]6>tH77y*VN4gJ}1f(RkNf++ld3k:iZ9rz#C1P!-m6ChD4aP}@J0s5/h6C.rf5FLMe5ebcD3><f[5G.2Q2N}4w78do94?G6F00ibY0l+F%0=F5&0003TcmpzFcNG351@n0@0#zZ*7x$6G1{L>V78E-4h-rMMj{9-4huzhh5ecN3urwx+8W3iz1Q25q4?6^UcpJwm4H&)Ycj{[c5J>Is3LiZL1QCLrQ.%*M6!7EL3Kc?F6/lHg4gisx4Jt#[d?-d35e3h@4fu?Nc(i0>2[mjMcia2E%lP^q0+}*+05sKA001@00Yzz&2QQ]K0%Y2m2l>wF78E-Ah:ds1g8pVw1{URu2l>}G1%9*Z7b!9fh8Niy0W/r80!g}udJnx)bqzkvh.llY8Z(vWnMEGtG!:hF1Rzh0x^jDFeId+I90ls4oc3O?e=#g:jou3lcL!E32M+kz9#DaTckBVf6Bk0UdM]yfbpb3gpG/E<eGLl94Q@9GaR>N(6:C-)cM:3m6DH146ehQDg-vv07A%.b0%Z7>0%]FD7zWU?2)p$^00rhC0009T14@R%0bqGl0x8?.cmpb!4G=}u9S^b[7b[cfcNHe/e^0EN1VFQE7AJU.1{URucNHYm12&a@cmg8!cmpbI0Tw]J0V8RghX)hBj]$-{11bY5hA9/47zW8/8u?{nsV}s:Bx}ix5gZ>9iZ^N93<c+CfbCft9W8miegR$X0s/(MC.Fjhj0Cam3<Wv?boNv00s/+P1oOYh6+Z<39vK(UiU8=ebS3C&ne@QcaXa%=@]K!tcmfog4*rdB3NWzH2OEd$m3AvzaR$U5gGex/yOM5B5etiN1p$[J6:jWu0r-Mf7:?sot@=hxndMBEh9<=6lk?HCdH=T!5FNM2i$qYm5!UJ(d*=X3jx%<6o/j703KEN#3<)4Zpxp!^x?G/S0UuFfbQC-e83g6z00rh5%lY@k18!e]06g8Wb]dmj78vY47bEZ7h6$G*h-r0ge^0EF1{URu2l(jJ7zW=57b!9fhA9JLcPi>w1@n0V1{7z11{t5x7-a.w8v(&H1pbhl5G./vh9-PzfB]TssXP.q0sxCF5fzt$7ygG(6GIC2fi]$c0S<#UY^Vw<92n++0$C@A:&H$Z9v80%4H-TB1r[^T.n:5P6=vL<2Ny>y2Ng>-lNJxVMs3)*p[{[<3ig5d%jvqh0<8Mw04[mk07W7&0x8?{j{9eVcmpzE4GV>B0%Y2K0V8Q/7AJSoh:ds5hz#{fcm7Mdh:doU7zWFZ2r1EQ78E.@0TyRw0PkdS7-1Cp3K3[>bo6P[Abxbj0Uk}Q0%ePj5EPTi9Uoea8XTF[pE=rIa{wlb@)qh&4L7dibM[k)mp*6VlnxO=1rxQ9gZsP[E?r$t6dU*@9w{Ur8xe>?8yc4(TeRTN6bRw{3(o][2)ZOn1QMa(dI<c<eHB1)hc}^E6AX^N5h=KgYa25J5df0#dj2AKo-Ld]%g!P{0+qyM07D}*b{&<3cOtDUh:drW78vb?7AJU{7cR^Uj{9e+11bY6cNG354G)K-78vY478E-I0YJ1}h-q#-*fV{tc(0H24gJ!4i5RD+2MU2g5/@UF5FLPS0%P8p0%5Ab4&D2{gb}xocrqPMq92<86=EPv8Y?Wa7b4f=4JECv5D*D2jx8:]i8KfvfMpqU1{^4d5!#oh9tF+X0TGnw5?L*[7zF8p9$O(06+pxG79>FQHk*[fd&Z2D3kS^C1ptXD6G^S.dGxCI%i}260&u6h02LXY000Vm1%9*Z78vY4h:du>cOtG91}@)Mh-qA!2mZ?EiS/G]5^/Nc95]-+O]WBy4JDT1AD#Usu(p<El0tJp10*AR0#Q#<86xXb2]1r*8XKb%C7$^5hBHB(1RSiXuv@if6^u4eem@H100ibv%lP>.17}P%000Vm1@n0<78E-4h-rMMhz#{fcmpb!2l>wqhA0GLhA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpbB4G!d!0UVdX9$Y2jc{ieF8WV-O4gAQ^95pIE2O4b3ElnFU2N7UC3M{Akjrt4L4[zdj9s@tS3jNLbjB80Z10mzN8ZV4c7yHMT3jv:X1RhpWbnp+00S@=n962bI6BL9R7zFkh6BU0y1oZO<eEz%)1qhQ?cM1Ao0Uk$Z00ibu%m3d-17?J&0003Thyx?0e^0sd0%YOK1p2RR7AJSoh-rMMhA0GLhyx*#cNG651{W4Ah-rL}a07){1rdTU5FU*sDV<fP0%/FO6B$iK851!Uaoq(>6fgd{8XihT4gB1ba3gFP6+i-+0<&7x8y)xH5EwKv3j^^Uf[LEHFOb@v91i8=2l$(1I+KP}2)g+Q6EKOs0%5MchEX9x4GDFf%g59?0+hsH09f710x{Pkcmg8)11bAua{FkR4G)K-78vY47zX[/hA0GLcmpb!cNHeB1{Lqx0#zZ*hX2{qe=){&j{8Pp78E-46:tA&78vY4huD+V2l+be1SOZ0eI/p65!#cidIsZzk{={M8v!FunLH:jbSGfT2($RA6:$Z8a@%Ga6D!d$1qs6-5f@OI5!#k^4?PEkix4SV2lU5e0rAl9k$h.90P1wwg=b{}kPpjK6aL9D1}Rm[BCkZgC}y0?4J(8.4ho$is@FU53(/Y<3K3Xu2M>kp4?gJM10GVM5^wO7r+i%Ez=wp)0#.*W6BLoZ3nT<M0U2bg%hL980>enF06*I:0x8nLcmg8!1{Utp2l>wqhA0GLhyo:#cmg8!1{URu2l>}W78vY4hA9JLh-rMM1{Lqp78F1[hz)V20<q>q8xp{Ya0y}bfbV9ldIK9s0%eYt4&X7.9uCE{7z[531@4<!h5NqA1pbXMdP4V65cJp(dhj0B4?{/Ui0eaU91@@92NH!WrNCK-1{Fa$isMVl5d5%>2[4d:rl97&mh^fO3L0yC3k1$qmf:h8i:K6SbmB.Z0solm.O<1=00ibm%lxXn16>)G0003DcmpbA2mZ[x1@n0<78E-Ah:dy7hynCb8+q4)9%&q[85K1@0S@@H6!ZEz5D@EU9V#QH4Hivz8wjd#2[m[dEt<txzZcev3KWBH1{$}]BaG9$Bs!BK00ibr%kB8)17?JZ000/JhA9/4h-rMvcmpb!cNG354H1jbcmpb/ci:XV78F1]IC4w5eket?83o)A5dY^M9V(Kf2]K^dcmxPC3<lVPboE9]1}RaYdME}I6bqHmXBL*)6a+VY5/.e.4iv:7P{Z9}0rT]epa)e4bq8Ff7B*WI00ibh%lG/(18v)a0003-12&a@cNHe/cl<Yt4G=}]hA9JLcmg8!cmpbA2mZ[x1@n0@0Yz[]hA8VV7zW=BhA0GLhyy9V0zC4Nttk[E1QCLT78mz(5GjILvK.%h4*h}t5!t{MarqNg3kKx>5deBtc[MhX8v^2!4hyPHcjp+J8wah676+A.dLrvPfdHvrt{ZTy78[>t5/8P{w[->)Gei@I5dY9Xap5n.94#&6M56A8b{S)63JQRCeP9(@jVj+#9s8(K3i{[M5Fu#!mf0q*%g59#0I])m04[lKb@NUecmg8!ci<.V2r&kGhyo^#cmpbA2mZ[x1@n0<78F1[hA9JL0E(f@2lULC3({rvp+Aq9djC@q4h{fRa0hNi4JMJa6B>iF5!L{15Ee*Z9U{>(dfZm%5Hw563JZzo2T$8EKusB36a#q>2[4+fDw401yBo#A4IxM=1QCnk1}hvH00ibj%lfS#18v)x000VF78F1]7zW/5j{0Vb12*X(2l>}W78vY4hA9/6h-r0gcmg8!4GV>B0%ZBXh7!$Ucmg8!1{URw6:tA&78vY4hA9/4Yalh41QLOG3MZY95deTC5h=Wt9Uxzf5^evG7znzr8winX93V*UcjZE{9v$zzbp$e+7z!!Ud?Am82)gqn5f8JloeX1r2)?mU5dF<C5/zxp7z)+/1p(g-0Qjdcnd=QF2)pOv0%5Pn3NoweDnEZjB6/$a9T-q+1QkIJbwIW+Hi+G@b[pRg3KN1Uj1.{+t2([YC0D]K6cn2a2[vTP1Rz}iDY0&pAvhUA3<)HG1Q+}[zHNxw00ibk%lx:e16$%)0003L11bAxcNHe/ci:X+1QtkE7zW=57b!9n12?n67zW/57zX}[12&a+cOtGGci:XV1{6I/78dq-1@XNgmKoc42mzs-6aUxJ0Ul4.f=g/w1o/wL7yHV[9VU.6eheXm1}Svvg8yi39t6ha7.m-j2PU#cm(b6$s@!}q4h6A:2Od$kHldKEwe=Bc3L0QI2mg$/vr3VUg?Qe[a1E{n2[edIXX=0K8yl174HJyy2O4><@R#{1%j48m0^K(X0384{0003DcmpbA2mZ>L7zW=578vY4hA9/4cNHeB78vS01{URucOtDUh:drB9u]bRemx+WpC%f]7-i=u8Ze38iANW>q7&s=2Qvw76a+P-dk0j/7z)n-4H$6EgY[Hjcj6[%8.D5UG[am$94RNi5D&pMa2Gp.T4s<hmfVmqf(X<bvl#7w2r(j2fed3rf-RgP%j^Op0>enw03}R2001@w12&yCcNHe/cmfi82mZ[x1%9*Z7b!9fhA9JLh:doU7zWFZXJCjTuM{jf7y7fRiu/FttW}kFcjgm(3>9TM1}@sr8x6j(2O/oe9s%I!iva+k97jL[5g]>ba@8T.hxLd+cl9*67B7BA1ZcIGK-zoSaqCs<1QU!%yv%/khv{A34gB1qml{[P%j4830^jVU04O4v001q(cmp$VcNHe/cmg8!1{URv78E-47zW=57b!8!78E-BhA0GLhyeLPe^13<hA9/378E-41{Lqp2l>wq1@w3<0W[J{5gGKV1QUIUcl^7.emx.WpC%c]7-i=u8Zd%8bTJEO2N8t55*O861PD:+6Ch8/0r-&/c>[9Q90MPH2m.7L9#(<Ab]M%}cj.jhh&r=WjUf2z8ZU<@92*FHEUAq]e/VzL5FtfE1pUCq1SvQG3KNgOvIe}Kb@Xjsoo}<^eE@Ho8C0X4b27634g9Q^2O3?o%ki>z0>!XN05KWw001@00#zZ*h-rMMhz#{n11b#+h-r3gcmpb!1{Lqx2l$CG7zW=57b!9fhwm#bgCP:Z4GV>[hNKC*kS/&ch5l/x5!t9V896-p7Ju5)7yZ{obp)$&HDVd:6Cp]=3i{Rl4IGH98Y67&3M17omJBM01%uDLmh3:cau}[v5etuM0%Gex6Ch3qiYXfmBvvYEkuxfZ6bJLD2rt>5BAz7<6=Fe43j3>u3j]am0N?X(91+w6lL&7h00ia*%loU+19KVv001wJ6=4P37b[zVh-rn>cNHf712&aN77HxJ1@w4kh:ds5g+F?Scmg8!ci:UV4G=}u9S^c01QtkUcOtD8qXGi.qj7fxrY?Sm5do{Km[jNo3<[13c>E460%/nx0sBS08vD]*5!k0A2]ac}s$H^Ofd4bNmMJ4a4fvv%8Yp!4hZF[v9dp=%b}gm.3LKd0ofAsS94rMR9wYu1eIFaTg=vlAbNB[.8yWl&5Mpv&3ksmrk%Mw1aTwuD9wd)f0%/FB7c>F!a$c5HhX)bRcl<JF2nOvp3ju}v00ibG%lx-/17}P!0003Thyx*#cNHe+4G=}u1@w3<7zW=BhA0G70%Y2K1Vwq612&a@0!IH41{V4X3l76GM7a426atoSbny[n84[?F4&#P30%w@Ea$s=P4*0j!dLhw&tMRRv5F(uz7yZ-N3Lj0X1Rhy+kOU1u1{Cknm4Z0dfCtxt4H-WB2[xL9V9WEl2(<@a%i}2n0?PN605KVQcL^El78E-Ah:ds5hz#)ecOtD82mZ[+cmg[Uh-r3gcmpbA2mZ?J6CZ&-eeZGLeK*%tp^^C/0%eVq4JvX]c&%!#b}yS98X@}/6=[Oh5JgK^9V#Kg5*ne86j@jh4J>@T4g%OcXBkE/6a+VX5fRL)9Zlf<NSQ}420MvpE0ELicLEEa3K!4vHLyywi:&0?%kTdp0(UmN04X9I0x8LicOtD82l>kme^0EFcNHe+a{F&05/hr07zW=57b!9n1P(sy0tlH?6d1!u2Tr-73LK6Z1{)Qnf=.qA0V0Zt1$7Yujr(6$4I?2/j#+d@=k4Pz7yHS-1Q#9o@>sH^M5o@zkO%>m78$J$SFIDL5FbS-2[m.2A!og3Bn#pw%jdeh1l/]00at<c6eR(Oh-rn&cNHe/ci:X?9S^b[78E-47zW=57b!9n12*]n0V8Q/7AJU{7b!9n1VFs$cNHe/ci:X+1Qvi[h8D]!cNHe/ci:X+1eD251PXS92[^:!js89=0rJDh1Qbtv0#hT>iuG4R3>1shfC:%12)gqE91A=38wjep3kb9Okr.gE3<4jWeF/JJ4?6Wkf!$D#1pktr0s6bC8Z=TD9sJGnj3rPGjCwb)8vW=e8vl]^2Np$+iFAxIkS@)i92/d?4*r4u6D6RGuO0A]m)4I3bmjIT1{Ukl3kj>aEt9h{e/DFX5Gq8!2oK:NtXO7)f/%=2qv%AP5dw:J4H9dD78?7BKn]mY%e(sL0>5hF07c.^0vxcvcmg8!cl<-Vbo^u%1@wr.7x$6G1{L!-0#z.ihA0Gf78E-47zX}/cNHe/hA0GLhyx*#cNHe+a{OqR0wtfn5dQ3i5G?P82NpOu9sJt=b}yU^m%c3Z1PYqTapY+obuD=CfanBl8-xD57AD6%on+Xv3k0+07yH#^6+&ci0-p:VdifSp0rAi77A:&1u$Ro0QC@U{2mhp/7ZI02dSW)zt[E[*0%F&jbswOzsFm}]e/LMZ5^FWUfnoDc%h>r10*r.805axM0x8?.cmpzE1{Utp2pp=Be=(jZ1{L>+0#zdC2l>}W78vY4hA9JLh:drBGA?+-3jdm}e*}2.xF{!+7z4JFiuGdE3LC3BfCL082lCwJ7bM<D5^nTW5Idl/lJUyw7zEI<4<&7{8c%QIr*(b[9$wwO1RR?mFRO$xmr6*@8X9e^1{LtEhGIkIIH]^E00ib3%kKeR17zl]0003f0%Y2K0V8Q/7AJSoh-rMMhz#{fcmpbB1{Lq<5&RZbcNHe/cme%c0%Y2m7AJU{78w?!hutG)Bz1C!2ltbw2nXA[2[W{)6G?yv8w0eS5EYvjdm>*)^}GH12NgUC3MHiDE0P=:6BLiK4?GlQ6F7dEnDLeFOS[NL3(6x^2nd<Z1QLqj1R8yU0$VdUbOIs91Q+S-0s12&dhJQC8Y67!0%]zH3i}aU3(Zf62]s0N2NHFi%k:jv0NH{T05jDNb{<@^ci<.V2r&kGhA0GLhyx*#cNHeB1{Lqp2mZ?v1@n0<78E-4h-rMMgbYd]2NH}NfCbxs3)c-x6c/*:8wrwW4H&^&8y/hHgyj^Abo3<<5dPf&4Ip9dbt63@4KhMd5G}qU0S+AxK=R<h2lL8v7-aIn7zW2L1QtkXo$O6wlldlX3L<3R2)yIw1RpUm%k<pq0Kz(G03qgv6db4h1@wr:7zW=57b[cfcOtMIe^4vYhxL0>3[9?*g+xjD7-jLI8vV@Zb}7n<apnnU4hw$V2lB]dh8f#UQloWz7-iqU1P/hDepS>PMv{$66B>AH00ib5%loS:17zl+0003Tcmpb!cNHeB1{Lqp1@m%<78w?!hA89F2l>wq1@w3<7zW=BhA0GLhA9/40IY&45E]V*5G@ePwHOGb2P0)Sa07[g4If)g9TS]L7B{sg6:>A&8x.u>aRK$?dLANVX!=z66cdL@3<3Ot2M#7[d?&^e0%5J9l6vE>irP={3M{363>9HD1QCnj6aNmaWZ2(l%m3bf0V}J304O3H0tWNve^0EN11bAxcNG354G=}u7zW=57bEZ8hA0Gf78E-578u@E7y*PP6=dL?0Te&r2OwB06D!bspE^CV6=vM45F2oX3mn[l5*dU{cM1rlASDT:axz&WfaO^e4*-Z:4*@yOcrTzD93cmq8X9w?eONdgzZuXo1Q1/a%k%tk0]:fN022tj7A<LT0YJ1}cme%va{FnR1{Utz0!?j44g07t2M+LK@CAw=1Qb2g2*&XY5!$-Y6+yVL4g%6*4iCMJ09GAz0Y*FB02CRn6cmk(7b!8=hz#)fe^0EF1{UtpsSQHFw?T@O9U5IW5?3ZTo^7f6bOZ*)Fd%W>ed&f@5DJmM7yH)aeIOdN0tC>*00rh5%lY@k18!e]06g8Wb]dmj78vY47bEZ7h6$G*h-r0ge^0EF1{URu2l(jJ7zW=57b!9fhA9JLcPi>w1@n0V1{7z11{t5x7-a.w8v(&H1pbhl5G./vh9-PzfB]TssXP.q0sxCF5fzt$7ygG(6GIC2fi]$c0S<#UY^Vw<92n++0$C@A:&H$Z9v80%4H-TB1r[^T.n:5P6=vL<2Ny>y2Ng>-lNJxVMs3)*p[{[<3ig5d%jvqh0<8Mw04[mk07W7&0x8?{j{9eVcmpzE4GV>B0%Y2K0V8Q/7AJSoh:ds5hz#{fcm7Mdh:doU7zWFZ2r1EQ78E.@0TyRw0PkdS7-1Cp3K3[>bo6P[Abxbj0Uk}Q0%ePj5EPTi9Uoea8XTF[pE=rIa{wlb@)qh&4L7dibM[k)mp*6VlnxO=1rxQ9gZsP[E?r$t6dU*@9w{Ur8xe>?8yc4(TeRTN6bRw{3(o][2)ZOn1QMa(dI<c<eHB1)hc}^E6AX^N5h=KgYa25J5df0#dj2AKo-Ld]%g!P{0+qyM07D}*b{&<3cOtDUh:drW78vb?7AJU{7cR^Uj{9e+11bY6cNG354G)K-78vY478E-I0YJ1}h-q#-*fV{tc(0H24gJ!4i5RD+2MU2g5/@UF5FLPS0%P8p0%5Ab4&D2{gb}xocrqPMq92<86=EPv8Y?Wa7b4f=4JECv5D*D2jx8:]i8KfvfMpqU1{^4d5!#oh9tF+X0TGnw5?L*[7zF8p9$O(06+pxG79>FQHk*[fd&Z2D3kS^C1ptXD6G^S.dGxCI%i}260&u6h02LXY000Vm1%9*Z78vY4h:du>cOtG91}@)Mh-qA!2mZ?EiS/G]5^/Nc95]-+O]WBy4JDT1AD#Usu(p<El0tJp10*AR0#Q#<86xXb2]1r*8XKb%C7$^5hBHB(1RSiXuv@if6^u4eem@H100ibv%lP>.17}P%000Vm1@n0<78E-4h-rMMhz#{fcmpb!2l>wqhA0GLhA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpbB4G!d!0UVdX9$Y2jc{ieF8WV-O4gAQ^95pIE2O4b3ElnFU2N7UC3M{Akjrt4L4[zdj9s@tS3jNLbjB80Z10mzN8ZV4c7yHMT3jv:X1RhpWbnp+00S@=n962bI6BL9R7zFkh6BU0y1oZO<eEz%)1qhQ?cM1Ao0Uk$Z00ibu%m3d-17?J&0003Thyx?0e^0sd0%YOK1p2RR7AJSoh-rMMhA0GLhyx*#cNG651{W4Ah-rL}a07){1rdTU5FU*sDV<fP0%/FO6B$iK851!Uaoq(>6fgd{8XihT4gB1ba3gFP6+i-+0<&7x8y)xH5EwKv3j^^Uf[LEHFOb@v91i8=2l$(1I+KP}2)g+Q6EKOs0%5MchEX9x4GDFf%g59?0+hsH09f710x{Pkcmg8)11bAua{FkR4G)K-78vY47zX[/hA0GLcmpb!cNHeB1{Lqx0#zZ*hX2{qe=){&j{8Pp78E-46:tA&78vY4huD+V2l+be1SOZ0eI/p65!#cidIsZzk{={M8v!FunLH:jbSGfT2($RA6:$Z8a@%Ga6D!d$1qs6-5f@OI5!#k^4?PEkix4SV2lU5e0rAl9k$h.90P1wwg=b{}kPpjK6aL9D1}Rm[BCkZgC}y0?4J(8.4ho$is@FU53(/Y<3K3Xu2M>kp4?gJM10GVM5^wO7r+i%Ez=wp)0#.*W6BLoZ3nT<M0U2bg%hL980>enF06*I:0x8nLcmg8!1{Utp2l>wqhA0GLhyo:#cmg8!1{URu2l>}W78vY4hA9JLh-rMM1{Lqp78F1[hz)V20<q>q8xp{Ya0y}bfbV9ldIK9s0%eYt4&X7.9uCE{7z[531@4<!h5NqA1pbXMdP4V65cJp(dhj0B4?{/Ui0eaU91@@92NH!WrNCK-1{Fa$isMVl5d5%>2[4d:rl97&mh^fO3L0yC3k1$qmf:h8i:K6SbmB.Z0solm.O<1=00ibm%lxXn16>)G0003DcmpbA2mZ[x1@n0<78E-Ah:dy7hynCb8+q4)9%&q[85K1@0S@@H6!ZEz5D@EU9V#QH4Hivz8wjd#2[m[dEt<txzZcev3KWBH1{$}]BaG9$Bs!BK00ibr%kB8)17?JZ000/JhA9/4h-rMvcmpb!cNG354H1jbcmpb/ci:XV78F1]IC4w5eket?83o)A5dY^M9V(Kf2]K^dcmxPC3<lVPboE9]1}RaYdME}I6bqHmXBL*)6a+VY5/.e.4iv:7P{Z9}0rT]epa)e4bq8Ff7B*WI00ibh%lG/(18v)a0003-12&a@cNHe/cl<Yt4G=}]hA9JLcmg8!cmpbA2mZ[x1@n0@0Yz[]hA8VV7zW=BhA0GLhyy9V0zC4Nttk[E1QCLT78mz(5GjILvK.%h4*h}t5!t{MarqNg3kKx>5deBtc[MhX8v^2!4hyPHcjp+J8wah676+A.dLrvPfdHvrt{ZTy78[>t5/8P{w[->)Gei@I5dY9Xap5n.94#&6M56A8b{S)63JQRCeP9(@jVj+#9s8(K3i{[M5Fu#!mf0q*%g59#0I])m04[lKb@NUecmg8!ci<.V2r&kGhyo^#cmpbA2mZ[x1@n0<78F1[hA9JL0E(f@2lULC3({rvp+Aq9djC@q4h{fRa0hNi4JMJa6B>iF5!L{15Ee*Z9U{>(dfZm%5Hw563JZzo2T$8EKusB36a#q>2[4+fDw401yBo#A4IxM=1QCnk1}hvH00ibj%lfS#18v)x000VF78F1]7zW/5j{0Vb12*X(2l>}W78vY4hA9/6h-r0gcmg8!4GV>B0%ZBXh7!$Ucmg8!1{URw6:tA&78vY4hA9/4Yalh41QLOG3MZY95deTC5h=Wt9Uxzf5^evG7znzr8winX93V*UcjZE{9v$zzbp$e+7z!!Ud?Am82)gqn5f8JloeX1r2)?mU5dF<C5/zxp7z)+/1p(g-0Qjdcnd=QF2)pOv0%5Pn3NoweDnEZjB6/$a9T-q+1QkIJbwIW+Hi+G@b[pRg3KN1Uj1.{+t2([YC0D]K6cn2a2[vTP1Rz}iDY0&pAvhUA3<)HG1Q+}[zHNxw00ibk%lx:e16$%)0003L11bAxcNHe/ci:X+1QtkE7zW=57b!9n12?n67zW/57zX}[12&a+cOtGGci:XV1{6I/78dq-1@XNgmKoc42mzs-6aUxJ0Ul4.f=g/w1o/wL7yHV[9VU.6eheXm1}Svvg8yi39t6ha7.m-j2PU#cm(b6$s@!}q4h6A:2Od$kHldKEwe=Bc3L0QI2mg$/vr3VUg?Qe[a1E{n2[edIXX=0K8yl174HJyy2O4><@R#{1%j48m0^K(X0384{0003DcmpbA2mZ>L7zW=578vY4hA9/4cNHeB78vS01{URucOtDUh:drB9u]bRemx+WpC%f]7-i=u8Ze38iANW>q7&s=2Qvw76a+P-dk0j/7z)n-4H$6EgY[Hjcj6[%8.D5UG[am$94RNi5D&pMa2Gp.T4s<hmfVmqf(X<bvl#7w2r(j2fed3rf-RgP%j^Op0>enw03}R2001@w12&yCcNHe/cmfi82mZ[x1%9*Z7b!9fhA9JLh:doU7zWFZXJCjTuM{jf7y7fRiu/FttW}kFcjgm(3>9TM1}@sr8x6j(2O/oe9s%I!iva+k97jL[5g]>ba@8T.hxLd+cl9*67B7BA1ZcIGK-zoSaqCs<1QU!%yv%/khv{A34gB1qml{[P%j4830^jVU04O4v001q(cmp$VcNHe/cmg8!1{URv78E-47zW=57b!8!78E-BhA0GLhyeLPe^13<hA9/378E-41{Lqp2l>wq1@w3<0W[J{5gGKV1QUIUcl^7.emx.WpC%c]7-i=u8Zd%8bTJEO2N8t55*O861PD:+6Ch8/0r-&/c>[9Q90MPH2m.7L9#(<Ab]M%}cj.jhh&r=WjUf2z8ZU<@92*FHEUAq]e/VzL5FtfE1pUCq1SvQG3KNgOvIe}Kb@Xjsoo}<^eE@Ho8C0X4b27634g9Q^2O3?o%ki>z0>!XN05KWw001@00#zZ*h-rMMhz#{n11b#+h-r3gcmpb!1{Lqx2l$CG7zW=57b!9fhwm#bgCP:Z4GV>[hNKC*kS/&ch5l/x5!t9V896-p7Ju5)7yZ{obp)$&HDVd:6Cp]=3i{Rl4IGH98Y67&3M17omJBM01%uDLmh3:cau}[v5etuM0%Gex6Ch3qiYXfmBvvYEkuxfZ6bJLD2rt>5BAz7<6=Fe43j3>u3j]am0N?X(91+w6lL&7h00ia!%loU?1bu>M001wJ7zW/57b[zVh-rn>cNHf712&aN77HxJ1@w4kh:ds5g+F?Scmg8!ci:UV4G=}u9S^c01QtkUcOtD8qXYunek.*jjxsM&3j)N]ksXl+7yQS<b}fAt5D-pD3JZY)85S?<6+.5W0soIQa6Qrri4#V/b$y3E2[l}Md&YA<j#T+%3(<Z@4<-RL:{F^@b${G70urNz6=]g+eIn:$6/v{dfc{]m1Sn^ye!Rhq3KWT-k14ZQ4<JtD6c5Xq2)gCB2]t)2p:vFZlob!@djcqY7yg/#h3%Y)1][S7%i}2l0&#Gp051rL0x8?-cmg8!cl<052l>wG78vY47b[cfhX2]{1%9}ah:ds5hz$R*9$5nT8wAI$a3k:SL@/S/3>1o{6D!nahxrqH84)2O3kT)oa@Q%[4KAOR6!@}{Z5!(.8A5xv3JZXE6BUcQ7zYmJ6:U6F2l^I/OqYcn8X-+<3ipCynVn]3r0rNd00ibG%lP(W17qf^001wZ78E-57b!9n12&a@cmg8)0Tn(t1T+Szj{9-4cNHe/ci:X+0#hH=1Rrj5i:aa8bqA1.jSTXb1}Ig.k@*s{3)3YBfeKQ-4*rW?bm>CB8AeYW9%-G58w0M]93#dr1{kqD9dko+J%#:l4*-^<4?6HyO$?-%li^YUuuQZwg^9i190(#Y9ybymF&U@300ibW%k9)%17?J:0003Te=)yM0Tn(l0TysWcNHh/cl<Ys7zWS178vY478E-Ah:dxDYA[PKaqtFnaSpRJEl[qP5dX%Klk}T19T@e^hZnIOb{tw}bpi)oi6GI=e=%rla@?yb3>STL5$Y9pKX7*}D[^(63KvH!=hKY07=-ft6BCcQ7+6GSII30J00ibI%k:vE17.Ev000V?j{0V3e=)yEcmpbA2nwiX7zW=578vY478E-Ah:ds56DNq(78vYc0#z.hh:dy7hz#{fcmpbA2mZ[xj{9V0e=)yEcmpbA2mZ<i0%F&e0rJMu4&NLRaqK$V1{+wo4g04J7-CyR7Ai+<bR7L+2m7Rr1q&9*7z^#5ar?d9gc4M.jq!Le7zOIrarz44bp+G7f+</$2Ngqm4?xQb9uude5hMyh0r$VuDT[379##ma4?P6L5*fh*I&o[:yBHkx2Ny}A0%YITo<g)Pbt7D*6+}@20%Y2n0%G2Bdq<M/FoAK-g8pDv3K)s.7Fd>CzF.9&D#q*]4&bY+1}7[B2mIv^zIBkM00ib4%jdmW18O390003Dcmpb!cNHe+bo!uR2l>wG9S)h.1{Utp6=)C[7b[cfhX)eB78vY4h-r3gcmpYfh-rMwcmg8!cl<Yt1{L8Y6^<L5cl<9B4&>]X2m8sU3>jHkfC)r5bm1CN6DFqacM17fhxTTY5GR(HgaTjZnH^w>hwcue4Lez777g&>dRO@YgHhBIblX8G0r:hYaxh-YgG{Lk3>-^K8xfI086gnGk$1#<7.)bR1QlhsTZ>Lcknt^&7bDNd2P2dG00ibw%ks3y18!e[0003Thyo:#e=(jZ1{LqVcmpzE1{Utp7AJU{1{Lqp78E-47zX[/hA0GT0%jbX2MUns5g]H.2@DrN8.@iv8:3b58vD]=eIF<[3>9vx4I/*p7-B1<3M6Ebuq%n[:}bv66akr$7xUKXV@Qj@jrLZQ0%eSt8-Sz7Hcd[Ad&Gup2[WvC2OYgrlQcDWz#Y>s%e=mX0-5]c06Qw.0s/hp1%9*Z78vYc0Yz$}hA9JLcNHe/ci<.V2r0hNhz#{fcmpb!2mZ?v1{L>+0#zZ*h-rL{fGKq*q5oDr2[EmS9UwX<7912JJZaG]2M$.F6GmEjc12bn6A[:D3K)E-9YFE)Av?>j2)H[K4*A.08y4/PL$mEgEKLWu5!CoX7Z{MO1owVo84lPU6ChP7aQe8T33#WSE?%KI5?a+o5DI$u4h60M5eL-]92F$#3<u[y00ibx%kKd^17zl[001q(cmpbB1{Lq@12&a@h-rMwcmg8!2l>wq1{Lqp1{Utp2l>$W78E-47x$6G1@n0<78E-4h-rMMgbYeL1Q$>PeFf9q3)l/y6Eb{+9s@FW3>j1ddQ<$J8u*^26cPmFbm+7#5E]oX2[vgy4IPA[4Io%ebs%0@4KhMd5G}qU0S+AxL8}{h2lL8v7-aIneDC>Q2lL!Snt]X}1{LwV6F*yj3iAd&c(<Gx3L<3R3i*Xy1RpUm03.DM0H%m{03qgv0vxcvci:X+1QtkE7zW=57b!9n1VFs^0DPhs8xQ7e3({Dj8XStQ4hPT77A9?*2oCfvdi]uf3<gF.6BLoU9wJ+VW4-c%7-J?*4H9aB5?nNaS?Cq68Y!$W%gFx%0MCjJ06ZC-0x8nLcmg8!ci<.V2l>wG78vY47b[cfhX2]{4G=}u9S^b[7b[cfh-rMMhA0GT11bAxcNH5@huxDP0$(7Y4Io<8iB%SN90##:4I6Q44Jk/*bQalo7+^uS0%e&x69X<:86zo>aqC1!9$]OPeFXW03>0+56^rZ<7AKt99s-.>0Te]p1qR^?cL^Hc0%5J9l6vE>irGG)3<M$N8w&X/3J{Rs1PYnDgK@a50%YCO6E<!AkxW2c%h>x>0@r0d051rL0wVL(hA9Jwcl<Yt4G!7h11bAxbo^Q02l>$WgCQ)Aj{0I}9S^b[76jgOo!P(R0u-m3bo^pd8Yn?}egSg:bs9B>p!:aX4GMV6cMJp79uU!5e?!:.8b78WarS)67.vb]1S4%!0rJ=B69X)P8Z^iI7.XOo5FU(.3>AQR5Dz!j%iH.#0Dwjk02>[>001wZ78E-Ah:ds5hyo^#cmpbA2mZ?v1@mj$e=)mw4GV>t9S^b[j]#9ejSksU2Oepea}1R+85LdH8w-L!b}7hQ2O3($0$(+f8YygE69FEu6d1XzivC:M4I]oO3kUEPMx:PPapX?]1QtzMl5}1:kntgv0V%cv5FMle3>B^ma{!R:9XEA[015XO0Srbp08rH]0vw3QcOtDUh:drW78vS078E-47zX[/j{9eVcmpf0hA9JvcNG651{VsR2mZ!J7zW=51{L>F78E-Ah-rMMgzR(chA0GLcioSddM!*:5cAjD3mdbH4H@Tz0s75b8vM=L1{s#d0tuH/2mgLwa%OPK3(PS[hxaUKci+B%aRs.R0rKh+6CyPK4g04UmIMT/4gJyu3kk0Q3iR?xn*LYWl[erycL)3%2pp(b1Rh1JaTwrA9w56n7aP$ImhE0}9:76b7bg&tKt4s*2).7FbT&pL1RzIg9rD/-4LwXqaohxx%geg00WN}+0bISn6e?:c1{Lqp1{Utp7zW=578w?/1{Lqp78E-47AJSoh-rMMj{05Ucmg8!ci<.V2r1F0hA0GLhyx*#cNH5Zci(E+gCP:ZcNHe/cmpb!cPi>whyo^#cmpbA2l>wq1{Lqp1@w3<7zW=H4Jt(X2M(tsaqky%2]BcZ9VbK]2lL8w5/hG02m?K>7cEpo4?F{E1oYhy3M*ouq7R}Y2p&>b7y*YO4gA?25*Oe9bQjMXed8K&2[wV$7yQPZ2NQ$V8C81>aQOU@4LgQa6C?8Y7Z{(}0OEIP0U^9#0%]bk78drb4?P9J1s32C86YR77yHxL1P!(p84lPK2N}dNb[Z>00S@Yl8AeSs1oFPk6a=k$aoqHs0r%?ZaRV760rAlwh5WwM6a#q>2[4+8w&G?}1P]CP5?azb3ig5b%i7D30*J>a0b?&q6e{a12l>wq1{L>V78E-4h-rMM1@m{T78E-47zX[/hA0GLhA9JLcNHe/cl<YY2r1F0g8qUYhyx*#cNHe/j{9-4hyo:#e=(jZ1{LqVcmpzFcNG351{L>+0#zdC2l>wG78vY47d{:)1{lhvaRCy}2]B9Y9t/4]2($5e4I/*p7-B1<1Q+F-qy&K[2N7UD5?aCt6aL(&8A5MJ5cSjD2)H>E95Pn(3Kl}r2)?d}e**#.x/c?=76>uX6+qrC9VCE{4iuVp5G05k6by(W7yHY[0vd)+ckcE/1P]FM4<IO}2)pqh0rJu88xfd)5E5BB6De?F0%wVb3>T0<5GQ@N5*Od(0U2!O9UX[>1s^qvj@s?E6Cy&+ckM+4u9)TkNMIb$5EOWC0%eSt8.1@#vLv&^0S<2J5HF552(<@b03zlO0H%m{03qh90003DcmpbA2mZ[x1@n0<78E-Ah:dy7hynIMcmpbA2mZ[x1@n0<78E-Ah:dy7hynDC8AePS9%@z/3Kl>v1oYhL6ET>t5Ee:T4H-^V4giGj88r6H9s8#Y2N7tm0%e]F5*!zk5cSBL3KEgK3Kv7wAt62]3L1gnmL=zxi4t{<4HAWL2mRB$i4VHikRB5$@N?X[3jdaTeJUB9b}ZzV8W=]Y1{LCFa$$q^dk&K&7YTKq%fR*Q1f.)&0at>R001wJ7zW/57b[zVhX[to12&a<1sCJyj{9-478vwY2l>$WhA9/4h-9xGcmg8!cmpb!1{Lqp1{VF4cNHeA1{URu2l(jJ7AJU-1%$YI0To@60Yz$}hwW5G0V8Q/7AJU-1%$YI12{$@0wdirpCLQ5cjy}sjY<&]3Lr:{k1w9.7yHS[cmGJu5DSmE3<3({7-J?>7zNF:2O!3]tp{{Pf^^wRm<4{v1rxAOcjza!ivLjx1Sn<hcsP?65fc9#4<&XM0vYlp0#R{)cjf+Q1{LVgef)>E7.drWitTRmh)iP54>74j0S-#SckcK:0uATA6=]j^e?O<#6/F3gfEm2n1re*zfa?nt3jvN+jWRKQ5d]H2ckdyN5EFNB5EGpub)1bH2)gCB2]k=$o^g#SkSoA0jtOz]6=/7p3J*QQa4]9:4IxoQ4L6aW3[jW.880xW2[WEZ5*wOG00icZ1g[Q<1B{E^04m*E0r%ODh.)L#h-rMMhyo^#4GV!r9S!nQj{0V3h8DTccjQ7TA@(^?bOQ}n7y{PG0%5ABbo5fS6-MeO5e#(e6DXb10To?}8y#%y1r!Qe8v==U78Wz:4g9>94g0mTckvsy8W#/U78Nt!5e)hh2)?E%00AnZ%h>G?1oXYy05KW]0003L10Y010#qW*78E-4j{9-c0WX0V0%YqqcmpzEj{hVy1QcjS2l(Ld0Yz#30#zZ*6+?z#78vY4hA9JLcNHe/cmg8!1{URt78E-47zW=57b!9fhA9Jv1La&IN4uP+*pi2f2@-+{iz^Pq+^AP+a0Q!iK@uwGoE-kCDY.PnsRJq=DYBK!j:gKneck-[brlG39$F[+2)}1:c)]Gn2lt5VfbUi52NyCj6DFe)di7L[i87.891aee7DrS:lL*B+4H-yu)Mj#Md{4?A:&vvgj@bjR4ky!7oe.uJBPecZm)G0D948m97.{IjMZ0kkfBXvJrCch!D<ZA1k))/Bk1WaCqa8(p1%$b(3<O7c3iZ>F8CIs{eeF%w1oG8LfPRV:fCU=p2OEgv5E]v792xZ$00rhh0uzh*18d-]06*I:0x8?{hyo!711bA12mZ?v1@n0<78E-4h-rMM1{Lqp78E-47zX[/hA0GLh-rMwcmg8!1Vwm$1{Lqp1{3^$9sShS5EGT99%&R}5fjkdi$?@42N}*+4J2V{iunwi0S@Yr4J=8(3<l+G3)cG42M+el1}pH>c0h&g77quL0Yh]JcLl$01}.BS0%O&p8Cr}7ap/t05fqk?0rJAe10xle5!UJS3J*Lr3)wF30rJoe4H:6Y7.ncedjOEL0TeM9%i*$Q1fIYy04v[E0009978F1]7zX[/hyo!711bAyhA0GLhyx*#cNHeB1{Lqp1{Utp1Qk.U9S)h]hA9JLcOtGGcmg8#hA9JLcNHe/cme%41{Utp2l>wX1RII1ur*zL5Gg=O0T5Sh2[vwqoHKB-4H@{YcLEgi5<H}C783@T2M-Y+4?*A$swZdM83HfB0T5Yl4gBHNcpSRv5dYiZbn7Xb6HmsJ7.)qY3&#e46a2s1a@}0]1}Iw15EF%N2lL?=6F6}66Ch3b4H@NF94&3k5!>{8e/kld6dj$A2)yIz5?:!64g9mw3(Y-(d?&m55FVS54G^4TeF[:96ChU(01e+!%l6Tu18O2+0a=d]0mp/C0vX4p0zSU%0BL)cb@NUuhz#{fcmpb!1{Lqx0%Y2C7zW=578w?)12&a@cNHevhyo^#cmpbA2l>wq1{Lq<hA9JvcNHe/ci:X+0%Y2C7zW=57b!9fhA9JLhWfD>1@n0@0Yz]10%6eM7zW=578wXYhA9k&hA9DtcNHe/ci:X+0%Y2C7zW=57b!9fhA9JL0rSJw7zW=578w?!hA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpb!2o<uShA0GLhA9JLcNHe/cl<051Vwm^cmg8!cl<052l>wG78vY47b[cfhX2]{1@n0<7b[zVh-rL@hz#{fcmpb!2l>wqj{9-4cmpb!cNG354G=}u78E-47zW=BhA0GLhA9JKg::Q%cNG354G=}u7zW=BgbYp]hA9JL7zWFZ1Vwm$6C.F?1{D[27zWhWhz$ZU7a6Lnd*Vw47-D>7B1dta6+*&R4g<f{7zXbm89o]q6Dn1}0vmV>1p2RPfbtuu1}&9)9xULU8v=&P6C&Iv7-9q.6=dX@1RhgRdIrEa0TYzEav44R3JZOWap]Fb3>jHhc&T5E1{a@r5Fui25^!Tw1{a&d4hQ3Nhx:jJ9yA4J5^P0V4I/u-4H9pQ5H}L%HIN843L16.3M{SDx!*zg1{thq2Pay8l)J3E2}YKr77pxI2)Z!N78!.u4J2Wju[A940%5Vj3[i-ir.@Wz7x%%E6+gM^7B%uyzy=k52mzBZ5eM2&c(0424*&svdJP=:0TGLV8X0#Vx+*^N1}g+E6bhSMa{!#17yQDP5!)br6CQ/X7.^CY0s/LK6+gM<as{(A6d:K]3<)^X5!$ST85<y#3lG-%3L0{N-s0p!jYhE^7=1XY/DSN20Tf/n0K+9Y1Q5ac3j:oC5Eo128w<Xf5EF^U4i!LxnGwAO3>0NI2($hj4Iox-4J=C#aP^l84HAEL1Q1@ud@mfD1oHkN9s-L=3j^pz1RAn0ygO.55c-vB0%w=m8:#7R1Q2@86+?t!0%FYf2RP}cwbPaoaRb4<0%FYg2}xp/r38OW1Qbnn0UkUZs6wVG6:$uJ1{j#g2[Ol[2NHOd@*<So2N.4C1Qkem4*Jgy3KNNQ3i{Rl1o/tU5En:F1p2wz6:>uN0rJuygzZl21oF&s3LT3=0Tx5ugxE*&4Jt=X1{a@l3i*Lq3>1i^3K3Xn1oG&Gr81qE6Ba<E5H?0[u[qu.@pp0{3KEBK2)Hzi1oP=pml}>23<WaE1o!#saY}]D91iz+2[3}v1Qb8t>NGD^3<u>z1}gUv0$2I+cl-<g1owM92m?U36CgxO2P1A#od-%-bUxx+1q8aH3k1Y@6c)LX%k:j51Tj6L02+?]0a(jL0003L10Y010#qW*78E-4j{9-c0WX0V0%YqqcmpzEj{hVy1Qb}H7zW=BhA0GLhyy9VcPi>whyx*#cNHeA1{URw2l(jJ7zX[/hz#jbgCPZZ77HxJhz$Y?b.zzPl37+&IBE[h8Ci1^.P*rjK$mX10vi*DiZVN<k5>}it#$eydop!QNO2.!xhybW@H:/TfF0!OcLl?24gimG6E>QY5(A/<5dw{}8x-0+vj.{76C7-X0%e&I9UPd}0$2Vzj1g<.0%PL#pCSE$0}5cYodK89Yue8)dN1Q&7y-8$BXsSzE@$W!bs+0T6c5wg3(xZ*Go}*Svk5b$j5]{hzCz35d<UPn1o!&e3KEpL5gx7X6Eu:n9X/lg8Y]I2cku+NvS=G&6+}I@1{Lho3[tfRsq.FN4j<m?5INh+00ib&1kr(x1H4>B000Vp7AJU{78w?!hA9JLcOtGGcl<YA0WGME2NyUz3(prdrMnz^4*@Ky0Te(Lgb<z%wDWO)k[jb42m.:^2n!l.0UVT+1{kexh3:T500rhE0Yp0U18v(Q051rL0vxcvci:X+0U#N/78E-47zX[/j{9eVci>N[1{URucOtDUh:drA9tyBP7D8{Ti#Xtr2P:G<fC+@<7:pNH1pbeCzWW0O2NpUM8YPm}4fu!v2PsZ715Psk0%e=n7cUbL84d2W2N7kh2N.q8juKF>78u@*aTW*obnZ^<0U#>65Fcfb5Dz!j%f?$B0=Ol906g9.0003Phyx*#cNHh/2r1F0hyo^#cmpbA2l>wq1{Lqx0#zZ*7zW=BhA0F#1{UtG78vY4hA9JLh-rMcgbZHbcmpb+4H07w1@w3<7zW=Bj{q0X7y*YQ3>i>5g![k!2mpUH5h>Bw9s08]4NLp?2[WKE1QMy=6b.S7g-DP30%6OYbng>71QC?Mk6Fp*4g0gD3>$cWupN7zr6y)i2NRW=5F#rIpDf%(uJFB.6ChM7a{4/E87VHr8wiV93KvyVct2pw4g01t3j^ETg.pl81Q28ja2BVR6aCDU2)Rd)wh:X{@!p<]5fqDa0rJxe3jWvz5!L:d4I5^E3LiWK1P!V8%dGDl0Bt>u06Qw.6fVHSj{05Ue=#s.1{UtF7zX[/j{8Pp4G)1v78E-47AJSoh:ds5hz#{fcmpbB1{O=.jVj(54ho3M4HTHlhY:!U9t5F/96$IOarqp82OwKIm[U6r2NH>X3<l>C6aLWokrY[]3iZLx2[E%&iSUuUh90Yo7aH:.7y}S93<E5cgAWOv2($UI9twXZ1T#J7n<%Wd84c({2M$qk0rSDh2)Hzj2N?7V3kSZz1onA5%dGDw0z&(h07^d<6e?:cj{05Ue=(jZ4G=}u78F1[hA9JLgCP:Z4GV>t7zW=BhwN8A76T%F1{MC4ci<.V78vY47bEZ7h-rMvcmpb!:SreH4?]9T78wzHcLd7zb{9H21pCLWa%EBdc>uT*2m&K*jSj>Ciun[Q3<D}q3K^}xhXW$X1Qtbs4Lp^ig/>?h4*9W^4ibBh4JD5&c[)K#85S..0%GtQ91rq&3jdaz1{>UL2NIK$dhi4ca0pZ?0$bnB7-J]52oj6M3J{+A5EP%basX3QeIdXB3JHec0a2=E0ZcXE02CRn0vxcvcme%c0%Y2m78wnk7b[zV0ZcR%6EtyBaX+)nc>MK/4GNXa6!<iaqV}Q(cKHK*4Jm5NdIAga6aj*M3KEy@fFAFc%kK4V0@Jde06HqZ1R%0Pj{9-4cmpzE1{URwcOtDUh:ds5hyx?0ci:X+1QtkE7zW=57b!9fhA8x!0xz-3bqJa=j%71n92?d6c<6(2cm*&c8XAX+2)*?P92O$}h-9Mr9%-ShbPWZi0%e#G6!Qvx4*idP4JmFw0$t?ZE7nTa8xow3aRa#5kaXKrBWurpcP$iQct3*<7cK2(5^]9*n#F>%R<GT+8vD(X1{LwAfNMp%4fcwe%mDt+0<R[i06{O+hWfD>78w?)12&521uejO7y*PN6C-R>12&yGcOtJa2l>wq1{L?U7zW=51{PbL3jl!z92*:^9rN30b{Krh7-SXY86ZHN8uZJ?95Yt*1oGeN9V=mk1{MeyrA-KacnnED6ak0U4g$xs2lHwOxep591QtFJ9#UtWBCUxM5^Po>6>z(QEQrS%3iZUz6DXh9nmlsNxhQI*6E+jx0U#+4r6zuWfdN.Pf=7uL0096M0Axdq0Xsr=000Vp9S!nQj{0V3hA9DtcNGr8f-?}feeYoK8XJkO0S:V0aVpX-0Mt%b9s&h.7-J!/4*<mk4HABYdGxCH%e(qX0k[>Y02U+p7D}{Whz)xucmg8!2mZ?v1@w3<h-sOy9VVa72MUIC9UQ4m3)D]t3LB%4aRk<03))IS6b}b-6:>=:86Z4!lP#k82M+8f0SSi3%lxXl0nN-.03.Ez6e?f+e^0EF1{Utp2l>}W4G=}u78E-47zX[/j{fyv2[NyX85S.[5EY3*3j44S2[^ZP0rJJm4(a.c3<3UK9V>E:5FkxP3>9EB1QkFHeen^d4jU*[p-6&V2Ny}z1Qtz=CZ$2s00Jtk%lx/b16$%)09/IG0e**S0wjE4cmg8!cmpbA2mZ[L1@n0<78E-Ah:ds59S)h]7zW/5h:ds5hyo!711bA12l>wUcmg8!1{URt78E-47zW=57b!9n11bAx0r%tY0#zZ*h-rMMhz#{n11bAua}sUP78v8U2l>wWcmgPbhA9/40ECm{7.W8V8Y{B#b{aup2[WZT3i*Ly7z!?A8wi8O4g%iV4<Aeu4?*MHe&A>yb}pwU2m8v-8w<q4arQ[bf-[P[h69L>6d=o*0UL.U4IHDgaV72WfDgl31RQ/9fcpx00r&/zhww/*qYc5J1Q1@j1@X%BxK+fCbm1IP2l>U!5EwZF2l>?R6AHYWz!Sw}cmoln77gxU9YeRkK:*)X8xxg}4f^4z5Hp!8D{fx1uS4%@5FkrTcpUL.YH<7*5^]fR1{thw9C+U.2NZ.o2).kbkrY>>4*rgw0rJGl5&hHb7y?hVO^vaV2lLhr77yDX5^nsE7ypoG2mJ3=3jN1&0Uua=3MHz}0t2OC7Z*Y/5!1:w%jNEY1e#uu04O4G0003TcmpzFcNG351@n0@0#zZ*7x$6G1{L>V78E-4h-rMMj{9-4b@N7$e^0EF1{UtF7zW=578vX<1{Utp7zW=578w?!hA9JLh-rL{ZY$z+emq<*bnh0$0Te-h2mp$IcRU%REjC^n4IQl56C?uyDR+7Y3Ku[C0Qo}26dNr]ruS4}0%F-d2Od:#n*V#SeE&m25Hw2577@-UqwQ5O2Om3j850t(djceB1{U.Pg.y983i{Uy8XA-l69/fZ5*E!]0TP.)7x:%H4gjl(850t>dKuhB1{U.Pg.yDl2mRQ-6E<+36aU:23>imz87usb4?/H300Jtg%k9[*17?JX0at>Y0fd3V0vxcra%[V:2mZ[x1{UtF7zX[^g=3)67b!9n1VFs$12-4@hyo!711bA12mZ?v1@d**78vY47b[cfhWfD>1@n0<78E-Ah-rMMhA0GLhyx*#cNF<LcmpzFcNG351{Lqp78EC.6:tA&78vY4hA9/40x8?{1{Lqp1{j&f1P!Ye2{p@MDwW=kweVc:0rSSi0rJre5G8c8Ae6HiB$1jpoC5xS1QbCz9V#Ee6b7(@l{<3H2)Q?S4H<f-8z&At3iytn4H<A^5EFWD6+7V[4I5<E1o]2p@J=Um5Exu]83{@/3KW{W2N}TS3<)dt2[dw35F2lJ1RRZ<0zjRsfaF*cau/(o3K3Rtd<#PVGn+s)925$<5c@Ex0S&Pp0tcF^Cy:%IaRL{}>qcu/4If0K4?x6J1P]bGlp:S!4HSTM4JkY-0rJxd105<45FblN2)gqm3M.?*0rAi42[dgP3(5*#5FkxP4gAKB1QkFHeen^e4jU*[p-6&V2Ny}A1o]n+D4gbr()t{.cqM2>1onA7%fI:^12Zl[04d+T0e**S0vxcra%[V:2mZ[x1{UtF7zX[^g=3)67b!9n1VFs$13M/Cj{05Ue=#s.1{UtF7zX!Zh:drW77HDL1@n0<78E-4h:ds5hz#{fcmpbB1{L8^cmpzFcNG351{Lqp78EC.6:tA&9S)h]hA9/40@Srb0S-GiatCx(IJif%8wrkO1pkkj0S&Vu84X3hG]}jndhAxk9xMeh4?fiT1}g!Xd(eh3ruq.Q4&MJj7.m-e7y7iUdM{i)a}K$+2]%xV6DmVzjuBt?2)pwt2N}W^hVtuk3k0N.8w@?{5EO{=2Ny[S2mQ$y0sobt78N![4*&vw6bII*3>0jv3m^IGzI9)#w/IG%2OmmC0%eJe4GNd+wP@YHw*4*e@AQ9>gCY*Yb{:(L4JMn<1QEpz9tX[=5E]Y(1{LkRh9<I(7Z?b!3MxuS1Qb2m2Ngqh2NZ}Q2]0yv0%k}z5EO^L3<^1t1}Ip%6+R2!dQ(ZX7.WL*1pbkq0T5Yod%VR&00Js{%k9{S1crHF0b8wb0il816e?:cj{05Ue=(jZ1{Lqp7AJSoh-rMIg8yYo0Tw]l7zW=Bhxz]81{MC4ci<.<7zW=xgb.6Hcmpb!b{<@-a%[V:2mZ[x1{UtF7zX[^g=3)67b!9n1VFs$12-4@hyo!711bA12mZ?v1@d**78vY47b[cfhWfD>1@n0<78E-Ah-rMMhA0GLhyx*#cNG0PhA7*A2l>yF9XXfp5=&W-7Cd9:5g{G?4I]G@bQ0Kcc>DW?2O5K!jpRz#7DAJM92X[}8aDO1f+:#@9XQXChc7!t2@r2i0)7SI0S-GhatCx]JfeT58wJtP0%]bi0S&Vu84X3jHM^TvdhJE)5*m.?1}I1Yarp.35!D6Kl{8a&2mzEX4hxu>h5((g0T5-r4ib-/3K3!J4I6J?4*-pu1Qbnj[*4r<4J2V$j{2a49t5-ffG6)*8vlGF3Pe[s6BtfJ1{>UL2NIK#dhh{#4J(?%0S<b[8Yw@42)pUw7-aLuas!^DdHMS?3K3Rtd<#PVGn+s)92f1<5c@Ex0S&Pp0tcF^Cy:%IaRL{}>qcu/4If0K4?x6J1P]bGlp:S!4HSTM4JkY-0rJxd105<45FblN2)gqm3M.?*0rAi42[dgP3(6m0to$Q(c&%IK00ic4%jNJJ1a728080p(0wjAT7y*Y^7AJVqhA0GLhyo:#ci:X+10Y0pcNI1Uh:ds5hypvve=)yE4GV>t6+}A70V8Ro0S?i]h7Y<J2o$@:iYer910x08g^K+.m0HA#4GN7Ge[c4wdK(>Z4JbAK2]Uxu97-HM2lUxf1p=F7867vR7Zf{B6cXwtiv(9JqvslE3L>rXf^Xa<e&#D{c>^^v2Np-gjRO>H3<vpG8wa8h5dPoX9Wh{C5Ilgzhxr)B9w5xF0%w(B9$!X+6aV957ypDN87kE!%e(s?0*r=N05jEz08JT}b]dmj78vY47bEZ7h6$G*h-r0ge^0EF1{URu2l(jJ7zW=57b!9fhA9JL10dKX7b!8=hz#)fcmg8!1{Utp6e?:c1@n0V1{7z11{t5x7-a.w8v(&H1pbhl5G./vh9-PzfB]TssXP.q0sxCF5fzt$7ygG(6GICK9A3iOfCDk-4HJmIp]DU[fc}tAc[!<O0S&AQtFhEO9uk?12M>LHr(@B)m&-&.1}z4F0T6X^otOSVmhlWK3Kv1E1QCqAavvH!6:8@1fFC3&2[4sC3LBo:cr&tq0U+$?@g)Y8nL(fW0$22g%e(s?0<&9>05T:J09f71b]dmj78vY47bEZ7h6$G*h-r0ge^0EF4GV>B1QtkM0V8Q/7zX[/hA0GLhutcKcNHeB4G=}u1@m$i78w?)0%7qrhWg3l1{La40Tw&h6bRJp8x6a!0r-Si0$VN>eI]Zw7:o>i2PL@&jt!-51{25z3>KG&7z^t^9U*Y20Bt<r6^CvCaX#3qc>VW<4ivksf>K/)@.a}JcJTwKfiV4rmi9u-2m7zw5)0b}XjmL+3Kd7H2)7ek5eL^hD4yZ0B1OgB5dn:H4fW1w5G<B*4&2h>9W.pe0s*25eH?zw7zveS5EO)Sehe^Q?cWAUp[{[<3ig5d%e(s?0*0N@05jEV0a(ihb]dmj78vY47bEZ7h6$G*h-r0ge^0EF1{URu2l(jJ7zW=57b!9fhA9JL0tWNve^0EN11bAxcNG354G=}u7zW=57bEZ8hA0Gf78E-578u{ehA7*Q7x$6AP-UG41qqQ*ee/Aq0rAre1{kCV7CdHfdk9v=dQugK7Zp0F5!2r[4hP/^4JVrAL(R{r3J{Uz4?nZy0%P2m3(/-!7.mVHh7YsJ5^]xY3<^jC9yIs:6abi*5GZ}0fi]$c0S<#UY^Vw<92n++0$C@A:&H$Z9v80%4H-TB1r[^T.n:5P6=vL<2Ny>y2Ng>-lNJxV0$tnt4&N&epBczX3>0pF6BLiF5GKqej@a$O5etMY3)OX4gG++t1{CedIc)IVp[{[<3ig5d%e(s?0]ToA05BQ+0bISnb]dmj78vY47bEZ7h6$G*h-r0ge^0EF1{URw2l(jJ7zW=57b!9fhA9JL6ezH8hA9Ducl<Ys2mZ?Xe^0EFcl<YA0Tw]A7bEZ8gcL:}g9cGk76uDMhWg3l1{La30%X@i6bRJp8x6a/0rSMg0$VN>eJ2^xfe9[QjuU+-eF59!3k9:U9$o252N}*?iHdVzlm9@V78dL{7.cVY6+Z-.ar.*q8zA0yjV>z83irac76k6-843=%bP)vr)K}/[0T5MTtd(vN9uk?12M>LHr(@B)m&-&.1}z4F0T6X^gi[C9ESEaR84WeY2N{}y1}.$BcL3{]cnDF(6b7&.3jl[G5!j{K4?w*J3kBTc4?/K54H%6X1{>Xy8#T..U$m=!quEma00Jt7%lY%21CV$k06ylU0a=cgb]dmj78vY47bEZ7h6$G*h-r0ge^0EF1{URw2l(jJ7zW=57b!9fhA9JLcPi>w1@n0V1}}gZ0YI>#0YJ1}h-r0gcjQ7X1%9?8gcL:#hA9DtcNGr80IGM11oYwP7C3Ey4/(Xl2l+kxaqVQ^kQ!uu5f9!}jt!Y41{25z3>KG&7z^t^9U*Y2BUv2G0S@GStiVd#86/[faq+T(0S@D8a0RZRaR>0%0s{a]6CIV94GV!naTF3TaqzHrmi9u-2m7zw5)0b}XjmL+3Kd7H2)7kN8.#X&Hjjg@6=vL<2Ny>y2Ng>-lNJxVMs3)*p[{[<3iF&%cl0x{4&c2?2N}7SfBXr{8yugnck)u{4&l5?3>Tyh4g9sUcJBbH%e(s?0<I[705BQJ09xkr001qX78E-47zW=xgb.0pj{0V3cmpzFcNG354H07w9S^b[78E-Ah-rMMhz$N.cmpbA2mZ!J7zW=578vY4hA9/4cNHevhA0F#78EeV0tVB=6B1^L11bY5hA9/40IGP11oYwP7C3Ey4/(Xl2l>qyaqVQ^kQ!uu5f9!}jt!-51{25z3>KG&7z^t!9tHP10u@jtaSirPfHcYZ6:L][6/cTLi2T7#90MSL75?b:umk<R0XWZT3jEpG2)}Q(9T@O*0sxbt9uMAqdmCl%76+9E4Iz*::HB.XbNT!^3<=$ra@-p.FRFR{e!]ln3Kv1E1QCqAavvH!6:b@(4G(?u3k(rbnGnfM1QCql0%]zLjWRNR5e>y<u:ig0QF.g3184-P6b8(e7:*mi1oGC=dh0pw9$[RQ%fI:]1ww]q0a(jH0003L11bA12mZ[x1{L?U7zW=57b!9fhA9JLhX2{81@n0<7bEZ7h-rMMhz#{fcmpb!2l>wqg=viHhA9JLh-rMwcmg8!ci<.V2r1F0hA0GLhyx*#cNG651{VF1a]%OWhWfD>1{Ld?6!h17c[Ev)b#^]Cpd2)b1p2FB4JU#]7yQ%a9xPY.1QUIr0W5o:dhS{O3oT2d8vDVM3>0v:8-7FD0%/zyi^<gi4HidB3<!0@aV{?W9Up?)jrt7p1QtFBizK(X0rJu4hBq)M5G.AntMWp%4H-TB1r[*vD4yZ0B1OgB5dn:H4fW1w5G<B*4?]u]efkJl92eXY0%eJi8vM=W6CqS85!1*z3j3+s1S5%m3>%6N5eM3d6CH@R0r-J.vj./@2lUUT7BH4L0S%eF0SABkU$v(*quEma00ibm%04OQ191ry000*012&4{h8m6GhA0GLcmpbB1$828hA9/47zW+>6C?!)7zYgoh:dr>e^0EN11bA12mZ>L7zW=578vX@0%Y2D78w?!L)!SM7Zy6>pz>ci5!Li)uPRdl6=3]Y4gU9Lhwu&h0rSDq9XFME6BL9E1{$Lp0rAxn850Yti6nfcrW]}6iW1Xx8v[.B0%/5s8w%p@5gOqn5H1$0cmZUY0TeSu5FNtMa1vQpjx8:]i8KfvfMpqU1{^4d5!#oh9tF+X0TGnw5?L*[7zF8p9$O(06+pxG79>FQHk*[fd&Z2D0S&Aug+*G(9r#SF0S&u6%h+lc0.@)V06HrX000Vm1@n0<78E-4h-rMMhz#{fcmpb!2l>wqhA0GLhA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpbB4G^v=0#z.hhXXedcmpb!cNG351{MI-0UVdX9$Y2jc{ieF8WV-O4gAQ^95pIE2O4b3ElnFU2N7UC3M{Akjrt4L4[zdj9s@tS3jNLbjB80Z6={mVwIs/M9$wRW5(tL[6e7TC5cB0Lxb-fc5/g].3KNmW3<vdQ5*F863<3Ir2PL&E3>%6N5eM3d6CH@R0r-J.vj./@2lUUT7BH4K0rJ=C7Y^XLfFC3&2[4sC3LKr:cr&qp0tC>*00rhw%lP>.1MPLC08&<$69wBO7zW=578w?!hA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpb!2l>wqhA0GLhA9JLcNHe/ci>1.0vxcvcme%41{Utp78wnk7b[zVdpib&5FVx14>e[?GG{E-1QCLC3M*uzrwaQ/2S^w@91reS4gAQ!93NG^5e(6HFij?-1o/bw5ih<#B7>WJ0Uk$>fCcWNqw66r4GNUa6!<lbqV!9txb-fc5/g].3KNmW3<vdQ5*F863<3Ir2PL&E3>%6N5eM3d6CH@R0r-J.vj./@2lUUT7BH4K0rJ=C7Y^XVcKHK*4M4xp3L%D:0tbXC5IbQ&00rhw%lP>.1Z.l)0bqGl69wBO7zW=578w?!hA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpb!2l>wqhA0GLhA9JLcNHe/ci>1.b]ex^e^0EN11bAxcNG354G=}u7zW=578wXYh-rMM78vY47zW=nuJH(M6^11#djvrikPp4l2N}gI9#)4of9&3[i^<ag4g0aD3>1f$b0l[T8v]t*jrj$o1QUXIixROdx-V6.3iHFz5dO*z1o]bn4ib&/7.dMFh7PmI6BLJY2NHUx1%35W3>%3S9t6s{9@PZ<cjQU83KNmG3MoAS4?]T36Cp/Q0$2qNiuO.A3KddU6EKOe3&{wi1t%Qt3jWpz5/IMl7+C:&4?]>A0sPFSl}Zr33>J*P2mzjN2($RUmmouQ7Ai]23Kc!zbu3cHs@!N*1P[-b%h+lc0.@(G06HrW0a#oi69wBO7zW=578w?!hA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpb!2l>wqhA0GLhA9JLcNHe/ci>1.b)Cy(h.)L#h-rMMhyo^#4GV!r9S!nQj{0V3hz)rrcNGr8dpib&5FVx14>e[?GG{E-1QCLC3M*uzrwaQ/2S^w@91reS4gAQ!93NG^5e(6HFij?-1o/bw5ih<#B7>U80U31)6CIVa5cz}n0rBn!8.AiE@(t9J8ZDai9#tv/0T6X[8y#%z10mzN8ZV4c7yHMT3jv:X1RhpWbnp+00S@=n962bI6BL9R7zFkh6BU0y1oZO<eEz%)1qhQ?cM1Ao0Uk$Z{.Us@4GN7Q83{MT2]Cu92NIv}6=een4fl$P7ZQAS2Ptu92)?E%00rh4%lxYC1P[-D05<(T6db4Nci:X+1QtkE7zW=57b!9n1VFs^0uIsV7b!8Qhz#)fe^0EF1{Utp@tOoHary*%85Ke53<3Iw7zXUx8w9bV7-:Xv9$wI-@/Xy4uU7@bf={Aa3iH[&r8VHm6egWD4*9Z.ap5n.9wq&1L7W-#8xxg[4HigB5In6PHK<L08YO)B6FIi)5Ew*S0sGLS3>>9xg8ZS66BMn*00rhm%lxZr1M]+d0672V6db4Nci:X+1QtkE7zW=57b!9n1VFs$cmfxMcmpb!2mZ?v1{L?Uh5l@^j{gN0nfn@}2[4N^77*@R0Ul7.fb+-v1QM1+a0hKl0%eYs^e%)]bRG/OpeU7u5^eKJa21A:w)XBr8wjd#2[m[dEt<txzZcev3KWBH1{$}]BaG9$Bs^}o5d!>Za14yf0s*25eH?zw7.NhS5EO)SeheZS00rhm%lxYM1Y$:D089v)6db4Nci:X+1QtkE7zW=57b!9n1VFs^hX[q0e^0EN11bAxcNG354G=}u7zW=578wXYh-rMM78vY47zW!:8+q4[9TJh>85r?[0S@@H7b3NA5D@ET9uMyC4HizN5EFTB5d]AR0r-Pj1Q(yY4J2V@iYez$5e2u+3Kl$x2NICrcK*:$4Ju030#.^{2NH}Xfmw!xGL@7N9sAk+2l>IEePVF#FPJE.9iPzL4&N&epB3tW3>0pF6BLiF5GKqdknC1O5etMS1}h.PehHAI9r(VH00Ann%lxY]1B{E}05T:E000VVcmpbA2mZ[x1@n0<78E-Ah:dy7hz#)e0r%ODh.)L#h-rJIcmpbI0Te=zh.)L#h-rMMhyo^#4G=FCnfn@}2[4N^7zd5S0$Mg-fb+-v1QM1=a0hNm0%eYs@<z?s8ZDahaqLB*1TkiheftJahW8e<6DXb40%eJ80u-QaefCSe8wjd#2[m[dEt<txzZcev3KWBH1{$}]BaG9$Bs^}o5d!<N7Bp1f0s]}.2[4v:fawi]87cgNhV:H983{MT2]Cu92NIv}00rhl%j^YQ17.DS073U=69Yl*7zW=B2l(jJ7zW=57b[zWcmpzF1{Lqm1{L8^hA9JLh-rMwcmg8!bo]98h-rMf78E-42mZ?xoD>oc88iuI0%x2B3k$xlhz]6rBv^L.8ZeNcD30ZD9WKzV3KW:W89PO$8WM=X5GjgH2OWQ?h.u9T2Npzkcp@gT)*7D*c>=%(Ybq.b5Exc<4Ju32uuR6UFhP![dfQwh75)j{2l6#Iz-E?00S-=B5ge8pbT%3^0s*4X5ItgSw[CrG00rhl%lx:A1D-WH0c4#s0wjE4cmg8!cmpbA2mZ[x1@n0<78E-Ah:ds59S)h]7zW/5h:ds5hyo!711bA12l>wCgb?9Hh-r3gbo^r%4G^}d11bAxbo^Q02l>$WgCQ)Aj{0I}9S^b[76fj078dq-1@XNgmKoc42mzs-6aUxJ0Ul4.f=g/w1o/wL7yHV[9VU.6eheXm1}Svvg8yi39t6ha7.m-j2PV0RhBn-o0S:8K7y?n(1qhyZ1Rz[29$Gqz85kp%fBn6!0xh8o0tc7+3jFg9ap5Pv0y[}:x<8J7cK*X73Kvm:g>}9OE}fGp9sAt^1{UCDbW>Xuj#u[VqxEz35Ew<)m.cyGn/w#*3L0HF1pbFTyYjwCg8.+U5!trR3iQ$O4GN1H4*rpE6^1Uh77IY44IofP2[d4G4fcwg%j48m0^K}f0384{07)j>0vxcvci:X+1qR^?78E-47zX[/j{9eVci>q46+*&S4G!7h0Yz#30%6CB7zX[/6Gd&@cOtGGci:XV1{b!?xe}IKbq-gO90c@]4(tjGp:Oh8c{7oV3>0s=-$Pf#4g:)ue!]ft1pL+IeI]r-}YnTwwIs&N9$wRX5?3ZSoD+65bOZ<)78[Ob2ojWmAEJQ(Bs[K:4IooQ1@ejpMz{]Rejz#im>#/sff9Dcao@cns7K3sxh*O^-$QiYed&f@5DJmM7yH)aeIOdN0tC>*00AnJ%lx-i1MPL605sKB0003DcmpbA2mZ>L7zW=578vY4hA9/4cNHeB78vS01{URucOtDUh:drScmg8!ci<.V2l>wF7af>kh:drB9u]bRemx+WpC%f]7-i=u8Ze38iANW>q7&s=2Qvw76a+P-dk0j/7z)n-4H$6Eg#wuC6EtBBl-T8%0%]Cra2aG:wNwvr78[Ob2ojWmAEJQ(Bs[K:4IooQ1@ejpMz{]Rejz#im>#/sff9Dcao@cns7K3sxh*O^-#VPn6AFX2tp6Z]6aj*M3KEy@fFAFe%j48m0^K@s0384{0abZa0vxcvci:X+1qR^?78E-47zX[/j{9eVci>q46+*&S4G!7h0Yz#312*#NcOtGGe^0EFcmpbA2mZ?v1@w3<7zW=xgb?9HhX)eB78E-40V-E$iv[O-g/31H0Vh:+g-EPmcokfRj5ETt3Kv#$6Cz2!4>fa-6=dX&3>r+0g=jk93iHFz5dO*z0%P2m4ib&/7.dMFh7PmH6akAX2NyOv2PVkX4hf6S9t6p]78[Ob2ojWmAEJQ(Bs[K:4IooQ1@ejpMz{]Rejz#im>#/sff9Dcao@cns7K3sxh*RM0T]OSl}Zo23>J*P2mzjN2($RUmmorP7A9&23i*Xybt{6GsSFH!1P[-b%i}2l0]9{v0384]0at<c0vxcvci:X+1qR^?78E-47zX[/j{9eVci>N[1{URucOtDUh:drSgb?9Hh-8)ebo^v510YA2cNHe+a}sUV1@w4hgb*%L0Y8OM0V8Q/0Vrj}iv!L.g!][E0Vh:+h5^YncokfRi-dHq3Kw2#6CyGT4g:<te!]fs1}g$JeI/k>hBn-o0V8K^8x5.>6+Z-.ar.*q8.S3yjV>z83ipe^9#j>?78WC/bQsGr5&{ag8ZU<@92*FHEUAq]e/VzL5FkcI6^2n#SJePwmmvzJv@TdZvl#7w2r(j2fed3rf--yL8zhWo4*<0N5!UVP4g-%M3jmH&bm+L1cK{Q#4H9jF2m.gy00JtK%lx-i1B{E)05sKA09/H70vxcvci:X+1qR^?78E-47zX[/j{9eVci>q46+*&S4G!7h0Yz#30$$>W0YI>#0YJ1}h8V^ecjQ7X1%9?8gcL:#hA0AHcmpbI0S<w^xe}IKbq-gO90c@]4(tjGp:Oh8c{7oV3>0s=-$Pf#4g:)ue!]ft1pL+IeI]pT0U34[6CzPa4*8>n0V@TaeG>&c-@M.<bOQ[m77HxE1r]cgefCPd78[Ob2ojWmAEJQ(Bs[K:4IooQ1@ejpMz{]Rejz#im>#/sff9Dcao@cns7K3sxh*O^xC-6m4GN7Q83{MT2]Cu92NIv}6=een4fl$P7ZQAS2Ptu92)?E%00ibA0i(O[0.JCM001qXhA9JLh-r3gcmpYfh-rMMhyo^#ci<.V2pp=Bcme%41{UtF7zW=51{Lqp7zW=578w?!hA8x!0IH5u4HT6W6=^&p8xgKK8wAtU1pbhS7Co!@f<(vvcjQF51P]bE7aZpEhX)Xz1QUCr5/ictj#30P3J*$K926Ii3)c8(6:>uZ785wo4*04IhxT1}5EesI6eZBs5^X<U3>:=)86fCg5d[%K7=@/Th2)QU%j47F0*iVu06{PX0abZa0vxYuf/gm82l>wqcmg8!1{URv78E-47x$6G1@w3>7a]U87b!9fhA8x!7zX[/j{9eVcmpYfh-rJI0s/hVcmg8#hA7*A0#qT*4G=}]hA9/40^UgQ1}igb4K8Sdk{v**a#A7N90c@]2PTG:4fW7v0$$[A3K3[O7ZHuX3MRnGiANW>q7&s=1@4Z+aQ[$Y]BAx6e![P#1tjQK0$b.y2M+#aiw}YQ3KWB@g=brf3iHtg2QzhthZn+A1{Va!ePDk[FoiyQ9$e=63kTl=3J{Ln0To2r5E/%12){+s6^2n#SJePhg-4n<6bIh(@NJ#qllDHm2l^(lulRSngxvNWf>>unfE6ajfLsut00rhH%lP(W1MPLt089v)cL^El78E-Ah:ds5hz#)ecOtD82mZ[+cmg[Uh-r3gcmpbA2mZ?J6C.u60#z.hhXXedcmpzFcNG351{LkxeeZGLeK*%tp^^C/0%eVq4JvX]c&%!#b}yS98X@}/6=[Oh5JgK^9V#Kg5*ne86m7Y$us>(9f={(j1qiaZqCwqEfEdtzw/Jccao?]S5GDhd)#E[>5dY6UaRa#5kaXKrBWurqk3&zWC@dVi6c4q^3(}P*HjRDEvfulrfFC3&2[4sC3LKr:6dLN*8v==Z3mt/P%i}2n0?PRR05KWH001wZ78E-57b!9n12&a@cmg8)0Tn(t1T+Szj{9-4cNHe/ci:X+0#hH=0vxcvcme%c0%Y2m78wnk7b[zV1Rrj5i:aa8bqA1.jSTXb1}Ig.k@*s{3)3YBfeKQ-4*rW?bm>CB8AeYW9%-G58w0L-uip-Mb}/(Oo&C4v5D-sH0uT3hfLaP&w/Jccao?]S5GDhd)#E[>5dY6UaRa#5kaXKrBWurqk3&zWC@dVi6c4q^3(}P*HjRDEvfulBcKHK*4Jm5NdIAga6aj*M3KEy@fFAFd%i}2n0?PT605KW:001wZ78E-57b!9n12&a@cmg8)0Tn(t1T+Szj{9-4cNHe/ci:X+0#hH=0tWNve^0EN11bAxcNG354G=}u7zW=578wXYh-rMM78vY47zW+&5g!XWs$Jh*f&gn39S(DF4?oKAivB}q9WJr&g-Ehv1R&765d{/shY:7-2OFp05eb9[5EFQA5FbDR0r-Pj1Q#BY4J2V@j2wF#5FLP^3Kv1w3j4Usc>c<#3(]{3w/Jccao?]S5GDhd)#E[>5dY6UaRa#5kaXKrBWurqk3&zWC@dVi6c4q^3(}P*HjRDEvfnp^3>BmAohu/w5dw{K3LS%P0tctvl{zC68Xr.(1{LFXq.f.d9uks*0@@r6%i}2n0?PQC05KWD09YB6cL^El78E-Ah:ds5hz#)ecOtD82mZ[+cmg[Uh-r3gcmpbA2mZ?J6C.t^9S!nQj{0V3h8DTccjQ7X1@ocMj{0V3hA9JvcNGr81Rrj5i:aa8bqA1.jSTXb1}Ig.k@*s{3)3YBfeKQ-4*rW?bm>CB8AeYW9%-G58w0Nu0t3g{6CIS94GV!SbPwoS69g2}i4tN:7y{PH0S-rzbo5fS6j@jh4J>@T4g%OcXBkE/6a+VX5fRL)9Zlf<NSQ}420MvpE0ELicLEEa3K!4vHLyywi:&bT7Bp1f0s]}.2[4v:fawi]87cgNhV:H983{MT2]Cu92NIv}00rhx%ks3y1MPLp07W7&0x8?.cmpzE1{Utp2pp=Be=(jZ1{L>+0#zdC2l>}W78vY4hA9JLh:drCcmg8!ci>1.2l>wF7af>kh:drBGA?+-3jdm}e*}2.xF{!+7z4JFiuGdE3LC3BfCL082lCwJ7bM<D5^nTW5Idl/lOOSN6EtBBaX>{oc>VQ?4fmOa6!<iaqV+8M7zEI<4<&7{8c%QIr*(b[9$wwO1RR?mFRO$xmr6*@8X9e^1{LtEhGIkIIH]^F*-v*I6AFWZf!B<*3L%D:0tbXC5IbQ&00rhl%lx-816>)X06HqZ6db4Nci:X+1QtkE7zW=57b!9fhA9/4h:dr>cmg8)0Tn(/hA9Jv12-4@j]#Go77HAj97Rd]9TA8*6+?h^0rJ/G7bcTB5cSdu1uHZyt{f[b76+6Pi3Ga#k$Ap62M+hrvgKs*bT%:s0%Y=ixAGd=ap5n.9wq&1L7W-#8xxg[4HigB5Flo44>GO3aqupTgAwORbOR0#2m7RH2]:(.}AeWM4?wWG3(7]>j]+M+%e=m[1mlhN06Hr]0i2}#6fVHSj{05Ue=#s.1{UtF7zX[/j{8Pp4G)1v78E-47zW=Bj{9-4hyx*#cNHeB1{L8Pcl<YYcNG6d1Qtkp1@n0<h8EfEgCP:ZhA9/6h-rL@hA0GT0WYoE0Tn(l1{UtG9S!kUhA0uD7zWFZ2l>wG78w?!78E.<2l>wWcme%41@w3<gCQ<Ehz)rscmi*OiY5t%3>STJ4*%Wqi3f$S8Xrq/9ypON9##d62[OEBlR5yh2)*$-4g0Z&6feow7.c=O0$+!B6+q0t11TSV0S-Jiattr[I&-H38X&CQ1pbhk0TGwR5HhpILzTPl7y:<{f+B{h1R8jWc)*hJd[ZS*6ab^79$e-f4HApy5hm0z4G=}Fg-NnH3KV$M8Bld(e!!V]8yOJhge]Csd*)o%W?Z[-iVn+:dK#qDaq+E<3pV/]8WlSI6a=e$2l>tXjv@gn8X0X[4it=X2l>qr2Npwi2[dgW3K^yA0rSv03K3RtdKMATGn+s)92f1<5c@Ev0S&Ad4GNd+wP@YHw*4*e@RE0w4?6WkfC>Mw2M>emfC>Dn2N*!s2)?mI2Ps<j5^e:O92]7.0TPh=7-9w]2M$It6+?(h9vq%WdKtAf00An6%lY@L1NDay07N2=001qX78E-47zW=xgb.0pj{0V3cmpzFcNG354G=}u9S^b[78E-Ah-rMMhz$TU0#z.hhXXedcmpb!cNG351{L-0hA7*Q7x$6AP-UG41qqQ*ee/Aq0rAre1{kCV7CdHfdk9v=dQugK7Zp0F5!2r[4hP/^4JVrAM7Pc}usU-7f={(j0UOtdk[+)$6+z=Dt{]:Q0XNY<dmCl%76+9E4Iz*::HB.XbNT!^3<=$ra@:g>->1ON84WeY2N{}y1}.$BcL3{]!d:O<ed&f@5DJmL7Z?V{h4xW43mC+Eu:ig0QF.g300An6%lY@}1MPLu08iC]001qX78E-47zW=xgb.0pj{0V3cmpzFcNGr82mZ[x1%9*Z78vY4hA9JLh-rL{cmg8!ci>1.2l>wF7bV<yh:drAhA0F#78EeV0IGM11oYwP7C3Ey4/(Xl2l>nwaqVQ^kQ^J]8wrw@juU!:e!wi/3k9:U9$o252N}*&iH6RK0$D4<fbbN9q=UpV1QUXWf+(APu@Wb0e)Y[b0%gbVY^Vw<92n++0$C@A:&H$Z9v80%4H-TB0TxnM4kJiWHjjg@6=vL<2Ny>y2Ng>-lNJxV1i?(m3krHJ8zJ/[6akP&3JQ?E2[XZxf-o:lU$m=!quEma00An6%lY@I1.mP/09]Op001qX78E-47zW=xgb.0pj{0V3cmpzFcNG354G=}u9S^b[78E-Ah-rMMhz$NKhyy9VcOtGGcmg8!1{URu2l>$W78E-xgb?9HhX)eB78E-40x8?{1@n0V1{7z11{t5x7-a.w8v(&H1pbhl5G./vh9-PzfB]TssXP.q0sxCF5fzt$7ygG(6GIAV9Uw+.1}zdN1owPe2N7RR4H%r^9Y(kh4?PAZ6BLrQ2).Ltdgl^@4Ju03@^lw8c&%CKe)D1rmi9u-2m7zw5)0b}XjmL+3Kd7H2)7kN8+X2!X<WtK5dn:H4fW1w5G<B*4&2fQ0sPFSl}Zr43>J*P2mzjN2($RUmmxxQ7-K233K^B*q.f.c9VUB*1Psf:U$m=!quEma00An6%lY%E1D-Wu0aM1B001qX78E-47zW=xgb.0pj{0V3cmpzFcNG354H07w9S^b[78E-Ah-rMMhz#j7h-rMMg::Q{a{FnZ10YA2cNHe+a}sUV1@d[fgb*%L0Y8OM0V8QOhA0F#78EeV0IxJ11oYwP7C3Ey4/#+l2l+hvaqVQ!kQ!uu4&WR]j2FP31{25z3>KG&7z^t^9UZS1:tMvibMX.}7y?n(1qhB.1Rz>29$Gnz7.]g@fBn6!i35?p5F=k>3)N2u2QF*>tQPTR0XW-<dmCl%76+9E4Iz*::HB.XbNT!^3<=$ra@-p.FRFR{e!]ln3Kv1E1QCqAavvH!6:2^r8zhWp4HJKI1qhsS0sYLI1QUOKa0Rpf5HO4#5E]0K3<N:IA9]>wp[{[<3ig5e%e(s?0>OO<05BQq08S-c001qX78E-47zW=xgb.0pj{0V3cmpzFcNG354H07w9S^b[78E-Ah-rMMhz#{vhA7*Q7x$6S1%9?8gcL:#hA0GLcmpbI0Te=H0YI>#0YJ1@g:TN%4GVW80Tw&h6bRJp8x6a!0r-Sh1q8:)eI]Zwfe9}SjuU!:eF59!3k9:U9$o252N}*&iHa.ut{]:R0XW:x0U31)6CzPa5cz$o0rKt/8.AiF@(k3I8Zu4haqLB*1P/?[8z00BY^Vw<92n++0$C@A:&H$Z9v80%4H-TB1r[^uD4yZ0B1OgB5dn:H4fW1w5G<B*4&7yqU$m=!quEmc/CC}O4fl$P83{MT2]Cu92)?H%6=ehn4GN7R7ZQP.8zqKa2]L8<00Jt7%lY@[1O&3N08AO%0bRYob]dmj78vY47bEZ7h6$G*h-r0ge^0EF1{URw2l(jJ7zW=57b!9fhA9JL0vxcvci:X+0U#N/78E-47zX[/j{9eVcil1.hWg3l1{L8z78mI/2mZ?-e=){&j{7?V0%O(h6bRJp8x6a!0r-Si1q8:)eI]Zwfe9}SjuU!:e!wi/3k9:U9$o252O4<&iH6Q?6GWDQiUTnk9%ik-ap]nz7Bq3Vb@cCA2l>}xq.zx80S&ARs]!%s3KEaD8YY$e4H&BC2)?Q]aIxi)9uk?12M>LHr(@B)m&-&.1}z4F0T6X^gi[C9ESEaR84WeY2N{}y1}.$BcL3{{dg3E!0TYnLmODw[4he)J1{a(k4hI8]lMuTP@chONnL(fW0$2cz0VI^^d?SWD8W#]K86ZNy6dj>n00rhb%l*7:191rM0b?&q0wjE4ci:X+1Qtko78vY478E-Ah-rMMhA0G70#h1Q7zW=xgb.6HhA9JLcNHe/cme%41{V$yh8WuKhA0GLhyx*#cNHeB1{Lq<hA9JLh-rMwcmg8!2l>wqcl<YnhA0F#1{Utp0]>1BgE0ositr=sr-R%.84cML5de)*3L%P/6dB}-NO9!>2M$hK7y8xa87=gTG*uQ+1p2ty2{pfyrw1vV4*UjAj@+4q1Q+.B9##H!9$]Xbm$A=z5D-gw4gCl(Dn#0c0@+8AE(F2Z3[$]*liW]d2)7kN95q!<Hjjg@6=vL<2Ny>y2Ng>-lNJxU3lZ@w6:>#@2lUbg0T/[P1RhpWbnp+00S@=n1o]2CgAl/q3KddU6EKOe3&{wi1t%Qt3jWpz5/IMl7+L<(6+puA3sy5gqkm1>3ig5b%g!NU0+qyM09xj37D}{Wg=viDhA9JLh-r0gci<-5e=){&j{8Pp76+J&9S)h]j{0Vb11bY6cOtGGci:X+1qR^?78E-47y*JL1@w3<h-u{f932>30v*>.95[My114wpqyAm}1pU!If/R696BjZw1qh+daq2p}1{k5p1{j(b1}IN+6F.Tg941Yog/lpS1@e3!hx8-71Q(p!76>E35*d=f.3?UveFwf?0U(pYjr#0#3l89b4f!^?v>]-St@&e}g:0zC873vs1{j]j4HrX0f!%KVboO6t4h/(>0%oq:eQ8@eG([)=dHMpV0Vi:Gd?AZa0S@G900rhw%lP>.1MPLC08&<$69wBO7zW=578w?!hA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpb!2l>wqhA0GLhA9JLcNHe/ci>1.6cmk(7b!8=hz#)fcmg8!1{Utpdpib&5FVx14>e[?GG{E-1QCLC3M*uzrwaQ/2S^w@91reS4gAQ!93NG^5e(6HFij?-1o/bw5ih<#B7(vgqEi]*6FQWt3iH]qSx?gJb[{))9@PZ<cjQU83KNmG3MoAS4?]T36Cp/Q0$2qNiuO.A3KddU6EKOe3&{wi1t%Qt3jWpz5/IMl7+C:&4?]&Yr$)txed&f@5DJmM7yIM]g.6K23mt/P%h+lc0.@)V06HrX000Vm1@n0<78E-4h-rMMhz#{fcmpb!2l>wqhA0GLhA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpbB4G=.Ucmpb!2l>wq1{L?UcL^ERj{9lv0UVdX9$Y2jc{ieF8WV-O4gAQ^95pIE2O4b3ElnFU2N7UC3M{Akjrt4L4[zdj9s@tS3jNLbjB80Z0R(^c6EtBBl-:e#0%]Cra2aG:w)XEs9@PZ<cjQU83KNmG3MoAS4?]T36Cp/Q0$2qNiuO.A3KddU6EKOe3&{wi1t%Qt3jWpz5/IMl7+C:&4?]&Yr#@Z@6AFX2tp6Z]6aj*M3KEy@fFAFd%h+lc0.@]a06Hr%000Vm1@n0<78E-4h-rMMhz#{fcmpb!2l>wqhA0GLhA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpbB4G!0)hyy9VcOtGGcmg8!1{URu2l>$W78E-4gCQ)EhA8x!7zW/57aAO(6a>%35F3rsjCk%s3iZXA3>1c%gf2$k4Htazjra!o1Q$>FarhN/9Uok2m$rYx5cJdz4g>JZD2)W2.vWaS1}RsQ1owSf2N7US4H%r=9xMbf4?PG-5^[%K1Q+IPlN-AT3jE{!9S)FZxb-fc5/g].3KNmW3<vdQ5*F863<3Ir2PL&E3>%6N5eM3d6CH@R0r-J.vj./@2lUUT7BH4K0rJ=C7)s$e4&N&epB3tW3>0pF6BLiF5GKqdknC4O5etMS1}h.PehHDI90=YI00Anx%lP>.1B{Fn08-/f000Vm1@n0<78E-4h-rMMhz#{fcmpb!2l>wqhA0GLhA9JLcNHe/cme%41{W4Ah-rMMhz#{fcmpbB4G!0Y9S!nQj{0V3hA9JvcNGr81Ql1Hh.)L#h-rMKg:TN%4GX7^0UVdX9$Y2jc{ieF8WV-O4gAQ^95pIE2O4b3ElnFU2N7UC3M{Akjrt4L4[zdj9s@tS3jNLbjB80Z0v!cW86/[gaqUN>0rSu6a0RZRaR:{%0s{a{6CIS94fuOla%!cU9$[.$@BW5@4IxM=3jvgG8vM=W6CqS85!1*z3j4RiapF}(1}RN+cLNm60rArahdn6z4HiaH8w:+reDC[-6D3PZck)u{4&c2?2N}7SfBXo]8737mb]Wo]4&b#*2m.1Tfawi]87by=%e=m^0GEr=03qh1000VVcmpbA2mZ[x1@n0<78E-Ah:dy7hynCC0#z.hhWhe#cmpzFcNG351{U2Bnfn@}2[4Q/7zmbT0$Mg-fb+-v1QM1^a0qTn2mHJ{9-DASf+(z+0s/Cs5?c^Uo^7f7bOZ*(8wjd#2[m[dEt<txzZcev3KWBH1{$}]BaG9$Bs!BK0HBGOfF9>y3LryE6bI5<dLiy]4GNmKcJBbF%gXK00OvLr03It5000VVcmpbA2mZ[x1@n0<78E-Ah:dy7hz#)e6db4Ncme%c0%Y2m78w+y7b[zV{.#:Cary*%7-9@13<3Fv7zXUx8w9bV7-KLs9U5nN2n2n+4&3uy6cQaGrvwE.3jO7h6!%rcquE*Iap5n.9wq&1L7W-#8xxg[4HigB5In6PHK<L04hou+0Dxhe3krHJ8zJ/[6akS&3JQ?E2[XZxf8$$N%gXK00HK3)03qhm000VVcmpbA2mZ[x1@n0<78E-Ah:dy7hypu#hyy9VcOtGGcmg8!1{URu2l>$W78E-4gCQ)EhA8x!7zW/57w]axa0qQh3M6-%5!1*z4&l0m8x6g>2]BW8arI6#3$Q1T1o]zH4*q$p1{+wv9s-L@4JNO/d?ia63LS%N2)HUw8:(4.6BLx&5GR2)5*dC^4im9IJfn<jbn}Ng3L0yC3k1>hFRO!#eGkXk0T]OTl}Zr33>J*P2mzjN2($RUmmouQ790(23Kc!zbu3cHsSON/1P[-b%gXK00K-bY03It107W7&6db4Nci:X+1QtkE7zW=57b!9n1VFs$cme-$9S!nQj{0V3h8DTccjQ7X1@ocMj{0V3hA9JvcNGr8}wR%Eary*%7-9#23<3Iw7zXUx8w9bV7-TRt9$wwO2n3)y0t3g}6CzP84GV!TbPwoR69g2}i4tQ:7y{PH0S-rAbo5fR6AYl^ap5n.9wq&1L7W-#8xxg[4HigB5In6PHK<L04hou+0t34[8W#/U78Nt=5/Jzj2)?E%7bdVG4&c2?2N}7SfBXo]872s+%c&#?0*J<(08JV6000Vp7AJU{78w?!hA8x!6^+mj4G=}C0U#N[12Aayh:dr>hA0GLhyy9VcNH5Zbo^vtcOtGGe=(jZ1{L>V7x$6S1{Lqpco19<h-qYUPe4R@1{UFy7a6.03<D+n8z&D!mkDn4arHZ#5EP:qnhz$@k@oz}fEdqn6ETUl4HApv0r&YIedh:<3Kd1y2[mNX5H]mT4i=-05dfyjsRJLib{JY#4IY]{5fqL}0(2453<D!s3(GJV0rSxsd?@u}0S&@OckOjqr7E&p8X-RY6EbySb4kULo9bd@0tlpU1P]2ue=^4o4g@%M0S-x70rJGy9vAcp2Mu$OoAUI=jq]^}6-!sC8Z+Q!%gOD#0]Kiz06*K70003L11bAxcNHe/ci:X+1QtkE7zW=57b!9n12?n67zW/57zX}[12&a+cOtGGci:XV1}@:JhA0GLcNH5Z1{URubq66Ccmf@Y4GV>t7zX!Zh.)L#gCQ0M7zW+!HZK$j5cSmRa0%D6a0.707zWU{2)7es78FXx8wieR5FV8&4iuMh4IyrDe&A[BeIP0%2NqvZ8w:k3ar.1hjaxdPcl@S[7zEU}7.cVY6CySZaS}<q8.S6zjV>z83ipe^9#j>?78WC/bQsGr5&{4-gJc#h9vrcy5/7&X4<0MZKDC368Yx.84H&QE2[XB>AEo@bxj1KUd?Jv13)[DO.N@FVb[ZN}3i*Rs4JPu:0Um48e!X<d3jmay5!UVP4g-%M3jmH&bm+L1cK{Q#4H9jF2m.gy00AnJ%lx-i1MPL605sKD0003DcmpbA2mZ>L7zW=578vY4hA9/4cNHeB78vS01{URucOtDUh:drA9S)h]hA8sdhyo!711bA12l>wl9u]bRemx+WpC%f]7-i=u8Ze38iANW>q7&s=2Qvw76a+P-dk0j/7z)n-4H$6Eh2^v[qEi]*6!{^u3iQ$&r8Myk6e7QC5cAW!cj6[%8.D5UG[am$94RNi5D&pMa2Gp.T4s<hmfVmqf(X<bvl#7w2r(j2fed3rf-/refFC3&2[4sC3LKr:6dLN*8v==Z3mt/Q%j48m0^K}f0384{07W7&0vxcvci:X+1qR^?78E-47zX[/j{9eVci>q46+*&S4G!7h0Yz#30#01dcNHeB1{Lqp1@m$478w?)0%fF!xe}IKbq-gO90c@]4(tjGp:Oh8c{7oV3>0s=-$Pf#4g:)ue!]ft1pL+IeI]rw0Uu4(fCcWMqv%0q4GNUa6!<iaqV^^Ocj6[%8.D5UG[am$94RNi5D&pMa2Gp.T4s<hmfVmqf(X<bvl#7w2r(j2fed3rf-/rocKHK*4M4xp3L%D:0tbXC5IbQ&00AnJ%lx-i1X5Fj05sKY0003DcmpbA2mZ>L7zW=578vY4hA9/4cNHeB78vS01{URucOtDUh:ds57b^J)11bY6cNHe/ci:X+0%Y2D78vY47bEZ8hA0Gf78E-578u@(b4&[!viWQ8hxh=n7.nCxaY6HCssumdfani]bGyGi5dGd0e?N>P7Z7lS4LoH]&$qX31}RsQ1owPe2N7US4H%r=9xMbf4?GxZ5^[%J1QUIQlmAuS3jE{!9rN5@cj6[%8.D5UG[am$94RNi5D&pMa2Gp.T4s<hmfVmqf(X<bvl#7w2r(j2fed3rg3]2J4&E=dp9ZkV3>0pF6BLiF5GKqdj@a}M5eCPS1}h.OehHAH9r(VH00AnI%lx:w1D-W805jEZ0003DcmpbA2mZ>L7zW=578vY4hA9/4cNHeB9S=JJ4G!7h0Yz#30#0BGhA0GJcNH5Z2mZ?Xe^0EFcl<YA0Tw]C7bEZ8gcL:}g9cGk78u@?bwf1!vJ)T7h5=Pl7.nFyaY6HCssujce^&3)b/ZPj0s]RIc[Wa!7z^n:4H>0Cg{]kdcl@Te6C.P91qhB.1Rz>29$Gqz7.]g@fBn6!0xh8o0tc7+3jFg9ap5Pv0#q?52)RB?ePDk[Foiy-edJm71o]O.g)UbwnI0q021Jfyff9Dcao@cns7K3sxh*O^atK&/6a$/.6A/3Y4GN1H4*rpE6^1Uh77IY44IofP2[d4G4fcwh%j48m0^K{00384{07N2]0003DcmpbA2mZ>L7zW=578vY4hA9/4cNHeB78vS01{URucOtDUh:drS1%9?8gcL:#hA0AJcmpbI0Te=H0YI>#0YJ1}h8DTccjQ7U9u]bRemx+WpC%f]7-i=u8Ze38iANW>q7&s=2Qvw76a+P-dk0j/7z)n-4H$6Eg!W@W8yc1gaq+Q>0S@GCbo5iT6-MbN5e#(e6cF520S&GGb]OrS69x0?cj6[%8.D5UG[am$94RNi5D&pMa2Gp.T4s<hmfVmqf(X<bvl#7w2r(j2fed3rf-+@8ck)u{4&c2?2N}7SfBXo]8737mb]Wo]4&b#*2m.1Tfawi]87by^%mcdQ0*S]V03ha}07D}*0wVLXcmg8!bmT>Z1{L>V78E-4h:dxC1%9?8gcL:#hA9JvcNGr80%P!Fh.)L#h-rJKcmpbI0S)xT4HrsF4hpr:vOn<Msu)Jr2)}<*5/zJOq-MK0wb+f.5*n?A7:{vp0%F-bdj(Y5c(sli5G-Cs7Bf[g0%FYLdiyt)6-?5s6ChD4a]}-G2mz4H0$(pYf+s{41Q>$L2N7qhi2<E>5ciyY9sAw(9xjMp3ly!#2Pa)b4fl$O83{V:888Ha2]Ue>00AnJ%eu6.1kr/w08AP40003DhwO27cNG651{VF4cNG354G)K-78vX<1{UtG78E-s0V8Rgh-rMM78vY4hA9/4cNHe/hA0GLh8Csz11bAxcPi>w1{LeB78EC.2r1F0j{7>j3iHFvfDHYF6=/N:d}fXVpC%f]7-iJ05EF%J3iHwz2l$Ru3L%S=2nvK^iVQj.c{7oV3>0mN6bhP05b#hidk0j/2mpO^z-m+a5=@su9632q7Y>6M4LoH]1euh90S-MLgzqX(4h5<I92*FHEUAq]e!Gfl5/}w@5d]oM0%F-g3KvsNbnyH(0%PFZg)UbwnGxS7atTVE5e1((iBLk%2lCblpp::QkMJUw0%pn(x>PgBnfP:2r51vO%i}2n0?PRR05KWH001wZ78E-57b!9n12&a@cmg8)0Tn(t1T+Szj{9-4cNHe/ci:X+0#hH=6cmk(7b!8=hz#)fe^0EF1{Utp1Rrj5i:aa8bqA1.jSTXb1}Ig.k@*s{3)3YBfeKQ-4*rW?bm>CB8AeYW9%-G58w0Nd9-urRfCDk-4HJsKc@:8saRDEO6Ca<@cjRd50$t?ZE7nTa4hfo-2[Ol<3)4Q7QNDr(2l)v#C6[M(jTQ).2[4dZk.>8CiYZWK{y]qned&f@5DJmM7yH)aeIOdN0tC>*00rhH%lP(W1MPLt089v)cL^El78E-Ah:ds5hz#)ecOtD82mZ[+cmg[Uh-r3gcmpbA2mZ?J6CZY@cmpb!2mZ?v1{L?UcL^ERj{7%1eeZGLeK*%tp^^C/0%eVq4JvX]c&%!#b}yS98X@}/6=[Oh5JgK^9V#Kg5*ne869qFx5elAz5*o$FrvFHZ2[u$Tf+(xNuSgLRcjRd50$t?ZE7nTa4hfo-2[Ol<3)4Q7QNDr(2l)v#C6[M(jTQ).2[4dZk.>8CiYZWK{z$W?6AFWZf!B<*3L%D:0tbXC5IbQ&00rhH%lP(W1Z.l^0at<ccL^El78E-Ah:ds5hz#)ecOtD82mZ[+cmg[Uh-r3gcmpbA2mZ?J6CZY+hyy9VcOtGGcmg8!1{URu2l>$W78E-4gCQ)EhA8x!7zW/576Lm289g}MmK6S:l{hN[0ToeB8:MFj0T{a@d>-Z#77QM-9Wqjdhx1H}arH>4aSp[90W[S/0%PtG4*q$p1{+ww91AC}4JNR/edJma3LJ)N2N7Lv9yqd-6BLr&5GUK7cjRd50$t?ZE7nTa4hfo-2[Ol<3)4Q7QNDr(2l)v#C6[M(jTQ).2[4dZk.>8CiYZWKgxv){8BNj]bN+j)3Km4N3KD?C9ySvX78E]36:>iI3)OX4gG>!s2N7qg00AnI%lP(W1B{Fe07W8]001wZ78E-57b!9n12&a@cmg8)0Tn(t1T+Szj{9-4cNHe/ci:X+0#hH=69YGVh.)L#h-rJIcmpbI0Te=zh.)L#h-rMMhyo^#4GV!BeeZGLeK*%tp^^C/0%eVq4JvX]c&%!#b}yS98X@}/6=[Oh5JgK^9V#Kg5*ne86n((58Zu4h9#ty*1TbcgefCPbhW8e<6cF840%eJ80uSK9efLWs93#dr1{kqD9dko+J%#:l4*-^<4?6HyO$?-%li^YUuuQZwg^9i190(#Y9ybymF&U@31df(J8W#/U78Nt=5/Jzj2)?E%7bdVG4&c2?2N}7SfBXo]872s+%h>r10*r=F05ayz0003Thyo:#e=(jZ1{LqVcmpzE1{Utp7AJU{1{Lqp78E-47zX[/hA0GT0%o>%cNHeB4G=}u1@m$478w?)0%jbX2MUns5g]H.2@DrN8.@iv8:3b58vD]=eIF<[3>9vx4I/*p7-B1<3M6Ebuq%oD0Uu4(fCbE6qDtgU0$2FratBP+wNwvq:}bv66akr$7xUKXV@Qj@jrLZQ0%eSt8-Sz7Hcd[Ad&Gup2[WvC2OYgrlQcDWz#[-ncKHK*4Jm5NdIAga6aj*M3KEy@fFAFd%gOD#0=FfD05ayo000VVcmpbA2mZ[x1@n0<78E-Ah-rMMj{9-c11bAxcOtD82r1F0hynI:hA9/378E.@0{*)$a0qQg3kKu<5deBt5eM9o8x6d<0%O(?C5pId6Eav#2m&^r7caVKb)1tN1}a&I91Kq:i3XOh8:Xiu8wjd#2[m[dEt<txzZcev3KWBH1{$}ObOHXth9A5@dLrH$jx0Ht76U0H2[)Q:9r2Z@z.}$n0sGqJjWzmi00Any%ks3y1B{Fa07u(<0003Thyo:#e=(jZ1{LqVcmpzE1{Utp7AJU{1{Lqp78E-47zX[/hA0GT0%5PE0YI>#0YJ1}h8V^ecjQ7X1%9?8gcL:#hz)rrcNGr80!Z^:0sxbAeInBTg?X=^g8yGvjujG43KWO0fFBjI3<M?z78w.z8wihY7.Fr9r73V=0Uca]6CIVa4*8?m0W5ZbefL-b:n(?>bOQ[m77yrHa%[iV9$!T$5eM2]3LaN20#UyKr-UUKarI6}0TfkRidV<tjvKlu8xfd)5E5BB6Gg21kz>5i0EU!i8v==U78Wz:4g9>94g0mTckvsy8W#/U78Nt!5e)hh2)?E%0000b0eZ:U009ie0003p00003009ie0096n0t>!s009ie00icg0wjuO009ie00riB0xZt:009ie00Aoq0t>!s009ie00Jub0Bt:d009ie00SAq0B#fj009ie00@SR0EaOD009ie015-z00003009ie01e=V0I/X$009ie01n&&0NZ$E03zm@0673t0673h05sKd05ayc04X9)09oes0bITE073V]0bhBJ09xjz044W*06{Q70b?<U0cwiY0b?<R0b8vD0aM0K089x30aC}H04[l]06{Q30bIST0ce6N0a#pB0cwiZ03znZ0a=dK0a=dJ0cOuN0aV6Z03znx0bhBO0bhBP03zn=0cXA!04[mW0b}{V0b?<V0ce6T0b}{K0bhBy0bITz0aC{X0aM1E0bRYU0b?<T03znM0bRZA0bhBH03znQ0b.^G0b?<50at>D0b?<U0cwiY0b?<R0b8vD0aM1B0at>p04[mY0b?<O03znN0b?<T03znU0b?<T0a=cM0bhBJ0a(jH04[mA0b?<O0bhBG0at<I06{Qf0bhBO08-/d0a#pO0bITz0ce6j0b?<O0bhBG0at<I06{Qf0bhBO06g9505sKd05ayc05sKb05ayC0b?<O0bhBG0at<[0c!GT0cncw0b?<N0a(i$0at>w0b.^s03zm*03znc0b}{R0cncZ0ce6T0b}{K0a=dO0cXA!04[mp0at>D0b?<U0cwiY0b?<R0b8vD0aM1B0at>p04[mY0b?<O0bRZA0bhBH0cwiV06g9]0b.^G0b?<50at>D0b?<U0cwiY0b?<R0b8vD0aM1B0at>p04[mY0b?<O00ri300000%c%6A00000000000000000000000000000300&Ma01Ybh%nJ63"
local Run = game:GetService("RunService")
local BLACK, CARD, BTN, LINE = Color3.fromRGB(0, 0, 0), Color3.fromRGB(20, 20, 22), Color3.fromRGB(34, 34, 37), Color3.fromRGB(52, 52, 56)
local WHITE, SUB, GREEN = Color3.fromRGB(255, 255, 255), Color3.fromRGB(152, 152, 157), Color3.fromRGB(52, 199, 89)
local MED, BOLD = Enum.Font.GothamMedium, Enum.Font.GothamBold
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function round(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local gui = new("ScreenGui", { Name = "NishXmas", ResetOnSpawn = false, DisplayOrder = 9999, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = LP:WaitForChild("PlayerGui") end
local function view()
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize
	return v and v.X > 50 and v or Vector2.new(844, 390)
end
local function whole(n) return math.floor(n + 0.5) end
local function lerp(a, b, t) return a + (b - a) * t end
local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function apart(x, y, a, b)
	if not b or b.State == "closed" then return x, y end
	local function hit(px, py) return px < b.X + b.W and px + a.W > b.X and py < b.Y + b.H and py + a.H > b.Y end
	if not hit(x, y) then return x, y end
	local v, best, bd = view(), nil, math.huge
	for _, c in ipairs({ { b.X - a.W, y }, { b.X + b.W, y }, { x, b.Y - a.H }, { x, b.Y + b.H } }) do
		local d = math.abs(c[1] - x) + math.abs(c[2] - y)
		if d < bd and c[1] >= 0 and c[2] >= 0 and c[1] + a.W <= v.X and c[2] + a.H <= v.Y then best, bd = c, d end
	end
	if best then return best[1], best[2] end
	return a.X, a.Y
end
local function pop(name, BW, BH, S, R, z)
	local w = { X = 0, Y = 0, Pos = 0, Vel = 0, Goal = 0, Fade = 0, Covers = {}, State = "closed" }
	local FW, FH = whole(BW * S), whole(BH * S)
	w.W, w.H = FW, FH
	local shell = new("Frame", { Name = name, BackgroundColor3 = BLACK, BorderSizePixel = 0, Visible = false, ZIndex = z }, gui)
	local shellC = round(shell, R * S)
	local holder = new("Frame", { Name = name .. "Body", BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = z + 1 }, gui)
	local body_ = new("Frame", { Name = "Content", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(BW, BH) }, holder)
	local scale = new("UIScale", { Scale = S }, body_)
	w.Body, w.Shell = body_, shell
	local function draw(f)
		local fc = math.clamp(f, 0, 1)
		local ww, hh = FW * fc, FH * fc
		local corner = lerp(math.min(ww, hh) / 2, R * S, fc)
		ww, hh = FW - 2 * whole((FW - ww) / 2), FH - 2 * whole((FH - hh) / 2)
		local k = math.min(ww / FW, hh / FH)
		local ax, ay = FW / 2 - 14 * S, FH / 2 - 20 * S
		local function fits(q)
			local ex, ey = ax * q - (ww / 2 - corner), ay * q - (hh / 2 - corner)
			if ex > 0 and ey > 0 and ex * ex + ey * ey > corner * corner then return false end
			local cx, cy = (FW / 2 - 20 * S) * q - (ww / 2 - corner), (FH / 2 - 22 * S) * q - (hh / 2 - corner)
			return cx <= 0 or cy <= 0 or math.sqrt(cx * cx + cy * cy) + 14 * S * q <= corner - 0.5
		end
		if not fits(k) then
			local lo, hi = 0, k
			for _ = 1, 14 do
				local m = (lo + hi) / 2
				if fits(m) then lo = m else hi = m end
			end
			k = lo
		end
		local l, t = w.X + (FW - ww) / 2, w.Y + (FH - hh) / 2
		shell.Visible = f > 0.0005
		shell.Position, shell.Size, shellC.CornerRadius = UDim2.fromOffset(l, t), UDim2.fromOffset(ww, hh), UDim.new(0, corner)
		shell.BackgroundTransparency = 1 - smooth(0, 0.12, fc)
		holder.Visible = w.Fade > 0
		holder.Position, holder.Size = shell.Position, shell.Size
		scale.Scale = S * math.max(k, 0.01)
		body_.Position = UDim2.fromOffset(whole((ww - FW * k) / 2), whole((hh - FH * k) / 2))
	end
	local function rest()
		for _, c in ipairs(w.Covers) do c[1].Visible = false end
		holder.Visible, holder.Position, holder.Size = true, UDim2.fromOffset(w.X, w.Y), UDim2.fromOffset(FW, FH)
		shell.Visible, shell.BackgroundTransparency, shell.Position, shell.Size = true, 0, holder.Position, holder.Size
		shellC.CornerRadius = UDim.new(0, R * S)
		scale.Scale, body_.Position = S, UDim2.fromOffset(0, 0)
	end
	function w.Place(x, y)
		local v = view()
		w.X, w.Y = apart(whole(math.clamp(x, 0, math.max(0, v.X - FW))), whole(math.clamp(y, 0, math.max(0, v.Y - FH))), w, w.Other)
		if w.State == "open" then rest() end
	end
	local going = false
	function w.Go(open, done)
		w.Goal, w.Done = open and 1 or 0, done
		if w.State == (open and "open" or "closed") and not going then
			if done then done() end
			return
		end
		w.State = open and "opening" or "closing"
		if going then return end
		going = true
		task.spawn(function()
			while gui.Parent do
				local dt = math.min(Run.RenderStepped:Wait(), 1 / 30)
				local o = w.Goal == 1
				local goal, om = o and 1 or -0.03, 2 * math.pi / (o and 0.46 or 0.34)
				local a = w.Pos - goal
				local b = w.Vel + om * a
				local ex = math.exp(-om * dt)
				w.Pos, w.Vel = goal + (a + b * dt) * ex, (w.Vel - om * b * dt) * ex
				if o then
					if w.Pos > 0.6 then w.Fade = math.min(1, w.Fade + dt / 0.45) end
					if w.Pos >= 0.996 then w.Pos, w.Vel = 0.996, 0 end
				else w.Fade = math.min(w.Fade, math.clamp((w.Pos - 0.3) / 0.35, 0, 1)) end
				for _, c in ipairs(w.Covers) do
					local v = o and math.clamp((w.Fade - c[2]) / 0.55, 0, 1) or w.Fade
					c[3] = o and math.max(c[3], v) or math.min(c[3], v)
					c[1].BackgroundTransparency = smooth(0, 1, c[3])
					c[1].Visible = c[3] < 1
				end
				if o and w.Pos >= 0.996 and w.Fade >= 1 then
					w.Pos, w.Vel, w.State = 1, 0, "open"
					rest()
					break
				elseif not o and w.Pos <= 0 then
					w.Pos, w.Vel, w.Fade, w.State = 0, 0, 0, "closed"
					shell.Visible, holder.Visible = false, false
					break
				end
				draw(math.max(0, w.Pos) / 0.996)
			end
			going = false
			local f = w.Done
			w.Done = nil
			if f then f() end
		end)
	end
	return w
end
local function drag(o, w, tap)
	local from, start, input, moved
	on(o.InputBegan, function(io)
		if w.State ~= "open" then return end
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			from, start, input, moved = io.Position, { w.X, w.Y }, io, false
		end
	end)
	on(UIS.InputChanged, function(io)
		if not from or io ~= input and io.UserInputType ~= Enum.UserInputType.MouseMovement then return end
		local d = io.Position - from
		if not moved and d.Magnitude < (io.UserInputType == Enum.UserInputType.Touch and 14 or 3) then return end
		if not moved then moved, from = true, io.Position return end
		w.Place(start[1] + d.X, start[2] + d.Y)
	end)
	on(UIS.InputEnded, function(io)
		if not from or io ~= input and io.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		from = nil
		if not moved and tap then tap() end
	end)
end

local BW, BH = 300, 436
local v = view()
local S = math.min(v.Y * 0.82, 440) / BH
local win = pop("Panel", BW, BH, S, 30, 1)
win.Place((v.X - win.W) / 2, (v.Y - win.H) / 2)
local B = win.Body
local function label(parent, text, size, color, x, y, w, h, align, font)
	return new("TextLabel", { BackgroundTransparency = 1, Font = font or MED, Text = text, TextSize = size, TextColor3 = color, TextXAlignment = align or Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) }, parent)
end
local function press(parent, x, y, w, h, color, r)
	local b = new("TextButton", { AutoButtonColor = false, BackgroundColor3 = color, BorderSizePixel = 0, Text = "", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) }, parent)
	round(b, r)
	on(b.InputBegan, function(io) if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then b.BackgroundColor3 = LINE end end)
	on(b.InputEnded, function() b.BackgroundColor3 = color end)
	return b
end
local function glide(sec, fn)
	task.spawn(function()
		local t = 0
		while t < 1 and gui.Parent do
			t = math.min(1, t + Run.RenderStepped:Wait() / sec)
			fn(1 - (1 - t) ^ 3)
		end
	end)
end
local function switch(parent, x, y, w, h, get, set)
	local track = new("TextButton", { AutoButtonColor = false, BorderSizePixel = 0, Text = "", BackgroundColor3 = get() and GREEN or BTN, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) }, parent)
	round(track, h / 2)
	local d = h - 6
	local a, b = 3, w - d - 3
	local knob = new("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, Position = UDim2.fromOffset(get() and b or a, 3), Size = UDim2.fromOffset(d, d) }, track)
	round(knob, d / 2)
	local shown, turn = get(), 0
	local function show()
		local now = get()
		if now == shown then return end
		shown, turn = now, turn + 1
		local my, x0, c0 = turn, knob.Position.X.Offset, track.BackgroundColor3
		glide(0.22, function(t)
			if my ~= turn then return end
			knob.Position = UDim2.fromOffset(lerp(x0, now and b or a, t), 3)
			track.BackgroundColor3 = c0:Lerp(now and GREEN or BTN, t)
		end)
	end
	local function tap()
		set(not get())
		show()
	end
	on(track.MouseButton1Click, tap)
	return show, tap
end

local head = new("Frame", { BackgroundTransparency = 1, Active = true, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(BW, 161) }, B)
drag(head, win)
local TS, SM, G = 96, 19, 11
local TY = G + 0.58 * SM + G - 1
local up = UIS.TouchEnabled and 0.3 or 0.255
label(head, "Kaitun Christmas Event", SM, WHITE, 0, G - up * SM, BW, SM, Enum.TextXAlignment.Center)
label(head, "dsc.gg/APGndsrYs8", SM, WHITE, 0, TY + TS + G - up * SM, BW, SM, Enum.TextXAlignment.Center)
local title = new("TextLabel", { BackgroundTransparency = 1, Text = "NISH", TextColor3 = WHITE, Font = BOLD, TextSize = TS, Position = UDim2.fromOffset(0, TY - 0.0225 * TS), Size = UDim2.fromOffset(BW, TS), TextXAlignment = Enum.TextXAlignment.Center }, head)
pcall(function()
	if not isfile("Nish/KomikaAxis.ttf") then
		if makefolder and not isfolder("Nish") then makefolder("Nish") end
		writefile("Nish/KomikaAxis.ttf", un85(TITLE_FONT))
	end
	writefile("Nish/KomikaAxis.json", Http:JSONEncode({ name = "Nish Komika Axis", faces = { { name = "Regular", weight = 400, style = "normal", assetId = getcustomasset("Nish/KomikaAxis.ttf") } } }))
	title.FontFace = Font.new(getcustomasset("Nish/KomikaAxis.json"), Enum.FontWeight.Regular, Enum.FontStyle.Normal)
	title.Position = UDim2.fromOffset(0.0285 * TS, TY - 0.0225 * TS)
end)

local big = new("Frame", { BackgroundColor3 = CARD, BorderSizePixel = 0, Position = UDim2.fromOffset(14, 162), Size = UDim2.fromOffset(BW - 28, 42) }, B)
round(big, 14)
label(big, "全自动", 17, WHITE, 14, 0, 150, 42, nil, BOLD)
local showMain = switch(big, BW - 28 - 56, 9, 44, 24, function() return X.On end, function(on_) X.Set(on_) end)
local nums = {}
for i, n in ipairs({ "糖果", "送礼物", "盒子 / 怪" }) do
	local c = new("Frame", { BackgroundColor3 = CARD, BorderSizePixel = 0, Position = UDim2.fromOffset(14 + (i - 1) * 92, 210), Size = UDim2.fromOffset(88, 50) }, B)
	round(c, 14)
	nums[i] = label(c, "-", 17, WHITE, 1, 5, 86, 22, Enum.TextXAlignment.Center, BOLD)
	label(c, n, 13, SUB, 1, 27, 86, 18, Enum.TextXAlignment.Center)
end
local list = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = Color3.fromRGB(52, 52, 56), ScrollingDirection = Enum.ScrollingDirection.Y, Position = UDim2.fromOffset(14, 266), Size = UDim2.fromOffset(BW - 28 + 7, BH - 266 - 14) }, B)
local rows = {}
local function lay()
	local y = 0
	for _, o in ipairs(rows) do
		o[1].Position = UDim2.fromOffset(0, y)
		o[1].Size = UDim2.fromOffset(BW - 28, o[2])
		y = y + o[2] + 6
	end
	list.CanvasSize = UDim2.fromOffset(0, y - 6)
end
local function row(name)
	local c = new("Frame", { BackgroundColor3 = CARD, BorderSizePixel = 0, ClipsDescendants = true }, list)
	round(c, 14)
	label(c, name, 16, WHITE, 14, 0, 140, 42)
	rows[#rows + 1] = { c, 42 }
	return c, rows[#rows]
end
local function rowSwitch(name, key)
	local c = row(name)
	switch(c, BW - 28 - 56, 9, 44, 24, function() return Cfg[key] end, function(o)
		Cfg[key] = o
		X.Save()
	end)
end
local function rowInput(name, key, lo, hi, done)
	local c = row(name)
	local box = new("TextBox", { BackgroundColor3 = BTN, BorderSizePixel = 0, Font = MED, TextSize = 16, TextColor3 = WHITE, PlaceholderText = lo .. " - " .. hi, PlaceholderColor3 = SUB, ClearTextOnFocus = false, Text = tostring(Cfg[key]),
		Position = UDim2.fromOffset(BW - 28 - 92, 7), Size = UDim2.fromOffset(80, 28) }, c)
	round(box, 14)
	on(box.FocusLost, function()
		local n = tonumber((box.Text:gsub("[^%d%.]", "")))
		if n then Cfg[key] = whole(math.clamp(n, lo, hi)) end
		box.Text = tostring(Cfg[key])
		X.Save()
		if done then done() end
	end)
end
local function rowDrop(name, key, opts, right, w)
	local c, me = row(name)
	local pill = new("TextButton", { AutoButtonColor = false, BackgroundColor3 = BTN, BorderSizePixel = 0, Font = MED, TextSize = 14, TextColor3 = WHITE, Text = "", TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(BW - 28 - right - w, 7), Size = UDim2.fromOffset(w, 28) }, c)
	round(pill, 14)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 20) }, pill)
	local chev = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Position = UDim2.fromOffset(BW - 28 - right - 14, 21), Size = UDim2.fromOffset(10, 6), ZIndex = 3 }, c)
	for _, a in ipairs({ { 3, 45 }, { 7, -45 } }) do
		round(new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(a[1], 3), Size = UDim2.fromOffset(6, 2), Rotation = a[2], BackgroundColor3 = SUB, BorderSizePixel = 0, ZIndex = 3 }, chev), 1)
	end
	local items, open, turn = {}, false, 0
	local function show()
		for _, o in ipairs(items) do
			local sel = o[2] == Cfg[key]
			o[1].TextColor3, o[1].Font = sel and GREEN or WHITE, sel and BOLD or MED
			if sel then pill.Text = o[3] end
		end
	end
	local function set(o)
		if o == open then return end
		open, turn = o, turn + 1
		local my, h0, r0 = turn, me[2], chev.Rotation
		local h1 = o and 42 + #opts * 27 - 3 + 12 or 42
		local y0 = list.CanvasPosition.Y
		glide(0.22, function(t)
			if my ~= turn then return end
			me[2], chev.Rotation = lerp(h0, h1, t), lerp(r0, o and 180 or 0, t)
			lay()
			if o then
				local need = (c.Position.Y.Offset + h1 - (BH - 266 - 14)) * S
				if need > y0 then list.CanvasPosition = Vector2.new(0, lerp(y0, need, t)) end
			end
		end)
	end
	for i, o in ipairs(opts) do
		local b = new("TextButton", { AutoButtonColor = false, BackgroundColor3 = BTN, BorderSizePixel = 0, Font = MED, TextSize = 14, TextColor3 = WHITE, Text = o[2], TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(12, 42 + (i - 1) * 27), Size = UDim2.fromOffset(BW - 28 - 24, 24) }, c)
		round(b, 8)
		new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, b)
		items[i] = { b, o[1], o[2] }
		on(b.MouseButton1Click, function()
			Cfg[key] = o[1]
			X.Save()
			show()
			set(false)
		end)
	end
	show()
	on(pill.MouseButton1Click, function() set(not open) end)
	return c
end
rowSwitch("打烟囱", "Deliver")
rowSwitch("打礼物盒", "Boxes")
switch(rowDrop("整点礼物", "GiftDo", { { "Open", "直接打开" }, { "Store", "存礼物盒" } }, 64, 88), BW - 28 - 56, 9, 44, 24, function() return Cfg.Hourly end, function(o)
	Cfg.Hourly = o
	X.Save()
end)
rowSwitch("打 Krampus", "Krampus")
rowSwitch("自动召唤 Krampus", "CallKr")
rowSwitch("10 袜子换 8 次礼物", "Swap")
rowSwitch("有粉果以上被打就躲", "Dodge")
switch(rowDrop("自动抽果/存果", "RollKind", { { "Xmas", "圣诞专属" }, { "Normal", "普通抽果" } }, 64, 88), BW - 28 - 56, 9, 44, 24, function() return Cfg.Roll end, function(o)
	Cfg.Roll = o
	X.Save()
end)
do
	local c, me = row("抽果发送webhook")
	me[2] = 78
	local pill = new("Frame", { BackgroundColor3 = BTN, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 39), Size = UDim2.fromOffset(BW - 28 - 12 - 12 - 44 - 12, 28) }, c)
	round(pill, 14)
	local clip = new("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0) }, pill)
	local box = new("TextBox", { BackgroundTransparency = 1, BorderSizePixel = 0, Font = MED, TextSize = 14, TextColor3 = WHITE, PlaceholderText = "粘贴 webhook 网址", PlaceholderColor3 = SUB, ClearTextOnFocus = true, ClipsDescendants = true, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Text = "",
		Size = UDim2.fromScale(1, 1) }, clip)
	switch(c, BW - 28 - 56, 41, 44, 24, function() return Cfg.HookOn end, function(o)
		Cfg.HookOn = o
		X.Save()
	end)
	local function show(t, color) box.Text, box.TextColor3 = t, color or WHITE end
	local function now() if type(Cfg.Hook) == "string" and Cfg.Hook ~= "" then show(Cfg.Hook) else show("") end end
	now()
	on(box.FocusLost, function()
		local t = tostring(box.Text):gsub("%s", "")
		if t == "" then now() return end
		if t == "0" or t == "删除" then Cfg.Hook = "" X.Save() now() return end
		if not t:match("^https://[%w%.]*discord[%w]*%.com/api/webhooks/%d+/[%w_%-]+$") then
			show("网址不对", Color3.fromRGB(255, 105, 97))
			task.delay(2, now)
			return
		end
		Cfg.Hook = t
		X.Save()
		show("在试…", SUB)
		task.spawn(function()
			local ok = X.TestHook()
			show(ok and "发送成功" or "发不出去", ok and GREEN or Color3.fromRGB(255, 105, 97))
			task.wait(1.5)
			if not box:IsFocused() then now() end
		end)
	end)
end
rowInput("飞行速度", "Speed", 50, 350, function() if not inside() then speed() end end)
rowDrop("武器", "Weapon", { { "Melee", "近战" }, { "Sword", "剑" } }, 12, 88)
rowDrop("阵营", "Team", { { "Marines", "海军" }, { "Pirates", "海盗" } }, 12, 88)
switch(row("FPS boost"), BW - 28 - 56, 9, 44, 24, function() return Cfg.Boost end, function(o)
	Cfg.Boost = o
	X.Save()
	X.Boost(o)
end)
local tree = label((row("圣诞树")), "-", 15, SUB, 80, 0, BW - 28 - 94, 42, Enum.TextXAlignment.Right)
local shut = press(list, 0, 0, BW - 28, 42, CARD, 14)
rows[#rows + 1] = { shut, 42 }
local shutText = label(shut, "关闭脚本", 16, Color3.fromRGB(255, 105, 97), 0, 0, BW - 28, 42, Enum.TextXAlignment.Center)
lay()

for i, c in ipairs({ { 22, 9, 150 }, { 14, 160, 46 }, { 14, 208, 54 }, { 10, 264, BH - 264 - 8, 4 } }) do
	win.Covers[i] = { new("Frame", { Name = "Cover", BackgroundColor3 = BLACK, BorderSizePixel = 0, ZIndex = 10, Position = UDim2.fromOffset(c[1], c[2]), Size = UDim2.fromOffset(BW - 2 * c[1] + (c[4] or 0), c[3]) }, B), (i - 1) * 0.15, 0 }
	round(win.Covers[i][1], i == 1 and 26 or 14)
end

local DOT = 50
local ball = new("Frame", { Name = "Ball", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = BLACK, BorderSizePixel = 0, Active = true, ZIndex = 20, Size = UDim2.fromOffset(DOT, DOT) }, gui)
round(ball, DOT / 2)
local ballScale = new("UIScale", { Scale = 1 }, ball)
do
	local w = 22
	local g = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, w), ZIndex = 21 }, ball)
	local t, top = w * 0.24, w * 0.36
	for _, c in ipairs({ { t / 2, w / 2, w, 90 }, { w / 2, w / 2, (w - t) * math.sqrt(2) + t, 45 }, { w - t / 2, (top + w) / 2, w - top, 90 }, { w - t / 2, t / 2, t, 0 } }) do
		round(new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(c[1], c[2]), Size = UDim2.fromOffset(c[3], t), Rotation = c[4], BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 21 }, g), t / 2)
	end
end
local at = { State = "open", X = 16, Y = 64, W = DOT, H = DOT, Other = win }
function at.Place(x, y_)
	local v2 = view()
	at.X, at.Y = apart(math.clamp(x, 0, v2.X - DOT), math.clamp(y_, 0, v2.Y - DOT), at, win)
	ball.Position = UDim2.fromOffset(at.X + DOT / 2, at.Y + DOT / 2)
end
at.Place(16, 64)
win.Other = at
win.Place(win.X, win.Y)
local open = false
local function toggle()
	open = not open
	win.Go(open)
end
drag(ball, at, toggle)
on(UIS.InputBegan, function(io)
	if io.UserInputType == Enum.UserInputType.Keyboard and io.KeyCode == Enum.KeyCode.G and UIS:GetFocusedTextBox() == nil then toggle() end
end)
function X.Stop()
	if not X.Live then return end
	X.On, X.Live = false, false
	pcall(TweenLib.Shutdown)
	pcall(X.Boost, false)
	if genv.NishXmas == X then genv.NishXmas = nil end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	open = false
	win.Go(false, function()
		glide(0.16, function(t)
			ballScale.Scale = math.max(0.01, 1 - t)
			if t >= 1 then gui:Destroy() end
		end)
	end)
end
local sure = -9
on(shut.MouseButton1Click, function()
	if tick() - sure < 3 then X.Stop() return end
	sure = tick()
	shutText.Text = "再点一次就关闭"
	task.delay(3, function() if X.Live then shutText.Text = "关闭脚本" end end)
end)
task.spawn(function()
	while X.Live do
		showMain()
		nums[1].Text = tostring(X.Candy or 0)
		nums[2].Text = X.LeftSend and X.Sent .. " (剩" .. X.LeftSend .. ")" or tostring(X.Sent)
		nums[3].Text = X.Boxes .. " / " .. X.Mobs
		tree.Text = X.TreeFull and (Cfg.CallKr and Cfg.Krampus and (X.Full and X.Full() and "齐了,去刷 Krampus" or "齐了,送完礼物就去刷") or "齐了,去找 Tree Elf 交") or X.Tree or "-"
		tree.TextColor3 = X.TreeFull and GREEN or SUB
		task.wait(0.25)
	end
end)
open = true
win.Go(true)
]====]
local f, err = loadstring(SRC, "NishXmas")
if not f then error("NishXmas: " .. tostring(err)) end
return f()
