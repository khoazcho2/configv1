--[[
    ================================================================
      HQ HUB  v2.1  ·  BLOX FRUITS
      Farm tiền + Auto Bounty Hunt + AIMBOT / SKILL AIM  ·  UI mượt
      ----------------------------------------------------------------
      Cách dùng:
        1. Copy toàn bộ script
        2. Dán vào executor (Delta / Fluxus / Arceus X / Codex /
           Hydrogen / Wave / Solara ...) -> Execute
        3. Menu hiện ra, bật "Auto Farm" hoặc "Auto Bounty Hunt"
        4. Tab AIMBOT -> bật "Skill Aim" (mặc định đã bật):
           sài chiêu nào (Z X C V, đánh tay, súng) cũng bay vào địch
      Bật/tắt menu: nút tròn HQ bên trái  hoặc  phím RightShift
      ----------------------------------------------------------------
      AIMBOT / SKILL AIM:
        - AimBot      : khoá camera vào đối thủ (mượt, có FOV, predict)
        - Skill Aim   : bấm chiêu là tự ngắm địch trước khi chiêu bắn
        - Magic Bullet: bẻ điểm ngắm trong FireServer về đúng người
        - Auto Combo  : tự sài Z X C V khi mục tiêu trong tầm
      ----------------------------------------------------------------
      Tối ưu:
        - 1 vòng Heartbeat duy nhất, chia 3 nhịp (20Hz / 4Hz / 1Hz)
        - Không quét cả Workspace mỗi frame
        - Không tạo instance trong vòng lặp nóng
        - Tween/Highlight dùng lại, không new liên tục
    ================================================================
]]

--==================== GUARD ====================
if getgenv then
    if getgenv().HQ_UNLOAD then pcall(getgenv().HQ_UNLOAD) end
    getgenv().HQ_UNLOAD = nil
end

--==================== SERVICES ====================
local Players        = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService     = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService   = game:GetService("TweenService")
local Workspace      = game:GetService("Workspace")
local VirtualUser    = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")

local LP = Players.LocalPlayer

local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
local CommF = Remotes and Remotes:FindFirstChild("CommF_")
local CommE = Remotes and Remotes:FindFirstChild("CommE")

--==================== PLACE IDS ====================
local BF_PLACES = {
    [2753915549] = "Sea 1",
    [4442272183] = "Sea 2",
    [7449423635] = "Sea 3",
}
local SeaName = BF_PLACES[game.PlaceId] or "Không xác định"

--==================== STATE ====================
local S = {
    AutoFarm     = false,
    FarmRange    = 150,
    AttackDelay  = 0.10,
    AutoCollect  = false,
    AutoChest    = false,
    BountyHunt   = false,
    BountyFollow = true,
    MinBounty    = 0,
    LockName     = nil,
    ReturnAfter  = false,
    KillAura     = false,
    AuraRange    = 26,
    AutoStats    = false,
    StatName     = "Melee",
    AutoBuso     = false,
    AntiAfk      = true,
    EspPlayers   = false,
    Speed        = 16,
    JumpPower    = 50,
    HopNoTarget  = false,

    -- AIMBOT / SKILL AIM
    AimBot        = false,
    SkillAim      = true,
    MagicBullet   = true,
    AimRange      = 400,
    AimFov        = 0,
    AimSmooth     = 0.45,
    AimPart       = "Head",
    AimPred       = true,
    AimHold       = false,
    AutoSkill     = false,
    SkillDelay    = 0.35,
    SkillRange    = 60,
    AutoEquipFruit= true,
    SkillTP       = false,
}

local EnemyList   = {}
local FarmTarget  = nil
local BountyTarget = nil
local LastAttack  = 0
local SavedCF     = nil
local Running     = true
local Conn        = {}
local EspTags     = {}

local function addConn(c)
    table.insert(Conn, c)
    return c
end

--==================== LOW LEVEL HELPERS ====================
local function getChar()
    return LP.Character
end

local function hrp()
    local c = LP.Character
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart")
end

local function hum()
    local c = LP.Character
    if not c then return nil end
    return c:FindFirstChildOfClass("Humanoid")
end

local function alive(model)
    if not model or not model.Parent then return false end
    local h = model:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0
end

local function setPos(pos)
    local root = hrp()
    if not root or not pos then return end
    root.CFrame = CFrame.new(pos.X, pos.Y + 2.2, pos.Z)
    if root.AssemblyLinearVelocity then
        root.AssemblyLinearVelocity = Vector3.zero
    end
end

local function setCF(cf)
    local root = hrp()
    if not root or not cf then return end
    root.CFrame = cf
    if root.AssemblyLinearVelocity then
        root.AssemblyLinearVelocity = Vector3.zero
    end
end

local function faceTo(pos)
    local root = hrp()
    if not root or not pos then return end
    root.CFrame = CFrame.new(root.Position, Vector3.new(pos.X, root.Position.Y, pos.Z))
end

local function flat(a, b)
    local d = a - b
    return Vector3.new(d.X, 0, d.Z).Magnitude
end

-- TP sát mục tiêu (lùi 3 studs) + xoay mặt, chỉ 1 lần ghi CFrame
local function engage(targetRoot)
    local root = hrp()
    if not root or not targetRoot then return end
    local tp = targetRoot.Position
    local dir = root.Position - tp
    dir = Vector3.new(dir.X, 0, dir.Z)
    if dir.Magnitude < 0.5 then
        dir = Vector3.new(0, 0, 3)
    else
        dir = dir.Unit * 3
    end
    local finalPos = tp + dir + Vector3.new(0, 2.2, 0)
    local lookAt = Vector3.new(tp.X, tp.Y + 1.5, tp.Z)
    if (finalPos - lookAt).Magnitude > 0.3 then
        root.CFrame = CFrame.lookAt(finalPos, lookAt)
    else
        root.CFrame = CFrame.new(finalPos)
    end
    if root.AssemblyLinearVelocity then
        root.AssemblyLinearVelocity = Vector3.zero
    end
end

local function invoke(name, ...)
    if not CommF then return nil end
    local ok, res = pcall(CommF.InvokeServer, CommF, name, ...)
    if ok then return res end
    return nil
end

local function fire(name, ...)
    if not CommE then return false end
    return (pcall(CommE.FireServer, CommE, name, ...))
end

--==================== BOUNTY ====================
local BOUNTY_PATHS = {
    {"Bounty"}, {"Data", "Bounty"}, {"leaderstats", "Bounty"},
    {"Stats", "Bounty"}, {"PlayerData", "Bounty"}, {"PlayerStats", "Bounty"},
}

local function getBounty(plr)
    for i = 1, #BOUNTY_PATHS do
        local path = BOUNTY_PATHS[i]
        local obj = plr
        local ok = true
        for j = 1, #path do
            obj = obj and obj:FindFirstChild(path[j])
            if not obj then ok = false break end
        end
        if ok and obj then
            local v = obj.Value
            if type(v) == "number" then return v end
            if type(obj) == "number" then return obj end
        end
    end
    local attr = plr:GetAttribute("Bounty")
    if type(attr) == "number" then return attr end
    return nil
end

--==================== ENEMY CACHE (4Hz) ====================
local function refreshEnemies()
    local out = {}
    local n = 0
    local myChar = LP.Character

    local function scan(container)
        local kids = container:GetChildren()
        for i = 1, #kids do
            local v = kids[i]
            if v:IsA("Model") and v ~= myChar and v.Parent then
                local h = v:FindFirstChildOfClass("Humanoid")
                if h and h.Health > 0 then
                    local r = v:FindFirstChild("HumanoidRootPart")
                    if r and not Players:GetPlayerFromCharacter(v) then
                        n = n + 1
                        out[n] = v
                    end
                end
            end
        end
    end

    local ef = Workspace:FindFirstChild("Enemies")
    if ef then scan(ef) end
    scan(Workspace)

    EnemyList = out
end

local function nearestEnemy(maxRange)
    local root = hrp()
    if not root then return nil end
    local best, bestD = nil, nil
    local p = root.Position
    for i = 1, #EnemyList do
        local m = EnemyList[i]
        local r = m:FindFirstChild("HumanoidRootPart")
        if r then
            local d = (p - r.Position).Magnitude
            if (not maxRange or d <= maxRange) and (not bestD or d < bestD) then
                best, bestD = m, d
            end
        end
    end
    return best
end

--==================== COMBAT ====================
local function attack()
    local now = os.clock()
    if now - LastAttack < S.AttackDelay then return end
    LastAttack = now

    local c = LP.Character
    if not c then return end

    local tool = c:FindFirstChildOfClass("Tool")
    if tool then
        pcall(tool.Activate, tool)
        return
    end

    if mouse1click then
        pcall(mouse1click)
    end
end

--==================== FARM ====================
local function farmStep()
    local root = hrp()
    if not root then return end

    local t = FarmTarget
    if not (t and t.Parent and alive(t)) then
        FarmTarget = nearestEnemy(S.FarmRange)
        if not FarmTarget then FarmTarget = nearestEnemy(nil) end
        t = FarmTarget
    end
    if not t then return end

    local tr = t:FindFirstChild("HumanoidRootPart")
    if not tr then return end

    local d = flat(root.Position, tr.Position)
    if d > 5 then
        engage(tr)
    elseif d > 0.1 then
        faceTo(tr.Position)
    end

    attack()
end

--==================== BOUNTY HUNT ====================
local function validTarget(plr)
    if not plr or plr == LP then return false end
    local c = plr.Character
    if not c then return false end
    local h = c:FindFirstChildOfClass("Humanoid")
    local r = c:FindFirstChild("HumanoidRootPart")
    return h ~= nil and h.Health > 0 and r ~= nil
end

local function pickBountyTarget()
    local root = hrp()
    if not root then return nil end

    if S.LockName then
        local locked = Players:FindFirstChild(S.LockName)
        if validTarget(locked) then return locked end
        S.LockName = nil
    end

    local best, bestD = nil, nil
    local p = root.Position
    local list = Players:GetPlayers()

    for i = 1, #list do
        local plr = list[i]
        if validTarget(plr) then
            local b = getBounty(plr)
            local pass = true
            if S.MinBounty > 0 then
                pass = (b ~= nil and b >= S.MinBounty)
            end
            if pass then
                local r = plr.Character.HumanoidRootPart
                local d = (p - r.Position).Magnitude
                if not bestD or d < bestD then
                    best, bestD = plr, d
                end
            end
        end
    end
    return best
end

local wasHunting = false

local function bountyStep()
    local root = hrp()
    if not root then return end

    if not validTarget(BountyTarget) then
        if wasHunting then
            wasHunting = false
            if S.ReturnAfter and SavedCF then
                setCF(SavedCF)
                return
            end
        end
        BountyTarget = pickBountyTarget()
    end

    local t = BountyTarget
    if not validTarget(t) then return end
    wasHunting = true

    local tr = t.Character.HumanoidRootPart
    local d = flat(root.Position, tr.Position)

    if S.BountyFollow and d > 5 then
        engage(tr)
    elseif d > 0.1 then
        faceTo(tr.Position)
    end

    attack()
end

--==================== KILL AURA ====================
local function auraStep()
    local root = hrp()
    if not root then return end
    local best, bestD = nil, nil
    local p = root.Position
    for i = 1, #EnemyList do
        local m = EnemyList[i]
        local r = m:FindFirstChild("HumanoidRootPart")
        if r then
            local d = (p - r.Position).Magnitude
            if d <= S.AuraRange and (not bestD or d < bestD) then
                best, bestD = m, d
            end
        end
    end
    if best then
        local r = best:FindFirstChild("HumanoidRootPart")
        if r then
            faceTo(r.Position)
            attack()
        end
    end
end

--==================== COLLECT ====================
local DROP_NAMES = {Money = true, Beli = true, Coin = true, Cash = true, Drop = true, Fragments = true}

local function collectStep()
    local root = hrp()
    if not root then return end
    local myPos = root.Position

    local containers = {Workspace}
    local drops = Workspace:FindFirstChild("Drops")
    if drops then containers[#containers + 1] = drops end

    for i = 1, #containers do
        local kids = containers[i]:GetChildren()
        for j = 1, #kids do
            local v = kids[j]
            if v:IsA("BasePart") and DROP_NAMES[v.Name] then
                if (myPos - v.Position).Magnitude < 4000 then
                    setPos(v.Position)
                    return
                end
            end
        end
    end
end

--==================== CHEST (quét chia khúc, không khựng) ====================
local ChestList = {}
local chestScanning = false

local function startChestScan()
    if chestScanning then return end
    chestScanning = true

    task.spawn(function()
        local acc = {}
        local root = hrp()
        if not root then
            chestScanning = false
            return
        end
        local myPos = root.Position
        local count = 0

        for _, d in pairs(Workspace:GetDescendants()) do
            if not Running then break end
            count = count + 1
            if count % 800 == 0 then task.wait() end
            if d:IsA("BasePart") then
                local n = d.Name
                if n == "Chest" or n == "Chest1" or n == "Chest2" or n == "Chest3" then
                    local dist = (myPos - d.Position).Magnitude
                    if dist < 6000 then
                        acc[#acc + 1] = d
                    end
                end
            end
        end

        table.sort(acc, function(a, b)
            return (myPos - a.Position).Magnitude < (myPos - b.Position).Magnitude
        end)
        ChestList = acc
        chestScanning = false
    end)
end

local function chestStep()
    if #ChestList == 0 then return end
    local root = hrp()
    if not root then return end
    for i = 1, #ChestList do
        local c = ChestList[i]
        if c and c.Parent then
            setPos(c.Position)
            return
        end
    end
end

--==================== ESP ====================
local function espStep()
    local list = Players:GetPlayers()
    for i = 1, #list do
        local p = list[i]
        if p ~= LP and p.Character then
            local tag = EspTags[p]
            if S.EspPlayers then
                if not tag or not tag.Parent then
                    tag = Instance.new("Highlight")
                    tag.Name = "HQ_ESP"
                    tag.FillTransparency = 0.62
                    tag.OutlineTransparency = 0
                    tag.OutlineColor = Color3.fromRGB(255, 255, 255)
                    pcall(function() tag.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop end)
                    tag.Parent = p.Character
                    EspTags[p] = tag
                end
                local b = getBounty(p)
                if S.MinBounty > 0 and b and b >= S.MinBounty then
                    tag.FillColor = Color3.fromRGB(255, 60, 60)
                else
                    tag.FillColor = Color3.fromRGB(80, 175, 255)
                end
            elseif tag then
                tag:Destroy()
                EspTags[p] = nil
            end
        end
    end
end

--==================== MISC STEPS ====================
local lastSpeed, lastJump = -1, -1

local function movementStep()
    local h = hum()
    if not h then return end
    if lastSpeed ~= S.Speed then
        lastSpeed = S.Speed
        pcall(function() h.WalkSpeed = S.Speed end)
    end
    if lastJump ~= S.JumpPower then
        lastJump = S.JumpPower
        pcall(function()
            h.UseJumpPower = true
            h.JumpPower = S.JumpPower
        end)
    end
end

local function statsStep()
    if not S.AutoStats then return end
    invoke("AddPoint", S.StatName, 1)
end

local function busoStep()
    if not S.AutoBuso then return end
    fire("Buso")
end

--==================== ANTI AFK ====================
addConn(LP.Idled:Connect(function()
    if not S.AntiAfk then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(0, 0))
    end)
end))

--==================== SERVER HOP ====================
local function serverHop()
    local ok = pcall(function()
        local Http = game:GetService("HttpService")
        local req = http_request or request or syn and syn.request
        if not req then return end
        local url = "https://games.roblox.com/v1/games/2753915549/servers/Public?limit=100"
        local res = req({Url = url, Method = "GET"})
        local data = Http:JSONDecode(res.Body)
        for _, sv in ipairs(data.data or {}) do
            if sv.playing < sv.maxPlayers and sv.id ~= game.JobId then
                TeleportService:TeleportToPlaceInstance(game.PlaceId, sv.id, LP)
                return
            end
        end
    end)
    return ok
end

--==================== AIMBOT / SKILL AIM ====================
-- Ý tưởng: mọi chiêu (Z X C V, đánh tay, súng) đều lấy hướng từ camera/mouse.
-- 1) Khoá camera vào đối thủ  -> chiêu nào bắn ra cũng về phía nó
-- 2) Magic Bullet: hook FireServer, nếu tham số là 1 điểm Vector3 (điểm ngắm của
--    chiêu) thì ghi đè bằng vị trí đối thủ -> chiêu bay thẳng vào người
-- 3) Auto Combo: tự bấm Z X C V khi mục tiêu trong tầm

local SKILL_KEYS = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V}
local SKILL_SET = {
    [Enum.KeyCode.Z] = true, [Enum.KeyCode.X] = true,
    [Enum.KeyCode.C] = true, [Enum.KeyCode.V] = true,
    [Enum.KeyCode.F] = true,
}

local AimTarget = nil
local SkillIdx  = 0
local LastSkill = 0
local RightDown = false
local MagicHooked = false

local VIM = nil
pcall(function() VIM = game:GetService("VirtualInputManager") end)

local function getCam()
    return Workspace.CurrentCamera
end

-- Player hoặc Model -> Model nhân vật
local function modelOf(t)
    if not t then return nil end
    if typeof(t) == "Instance" and t:IsA("Player") then
        local c = t.Character
        if c and c.Parent and alive(c) then return c end
        return nil
    end
    if typeof(t) == "Instance" and t:IsA("Model") and t.Parent and alive(t) then
        return t
    end
    return nil
end

local function aimPartOf(model)
    if not model then return nil end
    if S.AimPart == "HumanoidRootPart" then
        return model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Head")
    end
    return model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
end

local function predictPos(part)
    if not part then return nil end
    local p = part.Position
    if S.AimPred then
        local v = part.AssemblyLinearVelocity
        if v and v.Magnitude > 1 then
            p = p + v * 0.12
        end
    end
    return p
end

local function fovOK(pos)
    if not S.AimFov or S.AimFov <= 0 then return true end
    local c = getCam()
    if not c then return true end
    local dir = pos - c.CFrame.Position
    if dir.Magnitude < 1 then return true end
    local ang = math.deg(math.acos(math.clamp(dir.Unit:Dot(c.CFrame.LookVector), -1, 1)))
    return ang <= S.AimFov * 0.5
end

local function refreshAimTarget()
    local root = hrp()
    if not root then
        AimTarget = nil
        return
    end
    local myPos = root.Position

    -- 1) player đang khoá (tab PLAYERS -> HUNT)
    if S.LockName then
        local locked = Players:FindFirstChild(S.LockName)
        if modelOf(locked) then
            AimTarget = locked
            return
        end
        S.LockName = nil
    end

    -- 2) mục tiêu bounty đang bám
    if validTarget(BountyTarget) then
        AimTarget = BountyTarget
        return
    end

    local best, bestD = nil, nil

    local function consider(cand, model)
        local part = aimPartOf(model)
        if not part then return end
        local p = predictPos(part)
        local d = (myPos - p).Magnitude
        if d > S.AimRange then return end
        if not fovOK(p) then return end
        if not bestD or d < bestD then
            best, bestD = cand, d
        end
    end

    -- 3) người chơi gần nhất
    local list = Players:GetPlayers()
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP then
            local m = modelOf(plr)
            if m then consider(plr, m) end
        end
    end

    -- 4) không có người thì lấy quái gần nhất
    if not best then
        for i = 1, #EnemyList do
            local m = EnemyList[i]
            if m and m.Parent then consider(m, m) end
        end
    end

    AimTarget = best
end

local function aimCameraAt(part)
    local c = getCam()
    if not c or not part then return end
    local p = predictPos(part)
    if not p then return end
    local goal = CFrame.new(c.CFrame.Position, p)
    local k = math.clamp(S.AimSmooth, 0.05, 1)
    if k >= 0.99 then
        c.CFrame = goal
    else
        c.CFrame = c.CFrame:Lerp(goal, k)
    end
end

-- xoay nhân vật về phía mục tiêu (giữ nguyên vị trí)
local function faceTarget(part)
    local root = hrp()
    if not root or not part then return end
    local p = predictPos(part)
    local dx, dz = p.X - root.Position.X, p.Z - root.Position.Z
    if (dx * dx + dz * dz) < 0.09 then return end
    local look = Vector3.new(root.Position.X + dx, root.Position.Y, root.Position.Z + dz)
    root.CFrame = CFrame.lookAt(root.Position, look)
end

local function aimActive()
    if not (S.AimBot or S.SkillAim) then return false end
    if S.AimHold and not RightDown then return false end
    return true
end

local function aimRender()
    if not Running then return end
    if not aimActive() then return end
    local m = modelOf(AimTarget)
    if not m then return end
    local part = aimPartOf(m)
    if not part then return end
    aimCameraAt(part)
end

local function pressKey(kc)
    if keypress then
        local ok = pcall(keypress, kc)
        if ok then return true end
        ok = pcall(keypress, kc.Value)
        if ok then return true end
    end
    if VIM then
        return (pcall(function()
            VIM:SendKeyEvent(true, kc, false, game)
            task.delay(0.06, function()
                pcall(function() VIM:SendKeyEvent(false, kc, false, game) end)
            end)
        end))
    end
    return false
end

local function equipFruit()
    local c = LP.Character
    if not c then return false end
    local holding = c:FindFirstChildOfClass("Tool")
    if holding and holding.Name == "Blox Fruit" then return true end
    local h = hum()
    if not h then return false end
    local bag = LP:FindFirstChild("Backpack")
    local containers = {c, bag}
    for i = 1, #containers do
        local cont = containers[i]
        if cont then
            local kids = cont:GetChildren()
            for j = 1, #kids do
                local obj = kids[j]
                if obj:IsA("Tool") and obj.Name == "Blox Fruit" then
                    pcall(function() h:EquipTool(obj) end)
                    return true
                end
            end
        end
    end
    return false
end

local function skillStep()
    if not S.AutoSkill then return end
    local now = os.clock()
    if now - LastSkill < S.SkillDelay then return end
    local m = modelOf(AimTarget)
    local root = hrp()
    if not m or not root then return end
    local part = aimPartOf(m)
    if not part then return end
    if (root.Position - part.Position).Magnitude > S.SkillRange then return end

    LastSkill = now
    if S.SkillTP and (root.Position - part.Position).Magnitude > 8 then
        engage(part)
    end
    if S.AutoEquipFruit then equipFruit() end
    if S.SkillAim then
        aimCameraAt(part)
        faceTarget(part)
    end
    SkillIdx = SkillIdx % #SKILL_KEYS + 1
    pressKey(SKILL_KEYS[SkillIdx])
end

-- Magic Bullet: ghi đè điểm ngắm trong FireServer
local function installMagicHook()
    if MagicHooked then return end
    if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
        return false
    end
    local ok = pcall(function()
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            if method ~= "FireServer" or not (S.SkillAim and S.MagicBullet) or not Running then
                return oldNamecall(self, ...)
            end
            local m = modelOf(AimTarget)
            local part = m and aimPartOf(m)
            local root = hrp()
            if not part or not root then return oldNamecall(self, ...) end
            if not pcall(function() return self:IsA("RemoteEvent") end) then
                return oldNamecall(self, ...)
            end
            local aimPos = predictPos(part)
            local args = table.pack(...)
            local changed = false
            for i = 1, args.n do
                local v = args[i]
                if typeof(v) == "Vector3" then
                    local d = (v - root.Position).Magnitude
                    if d >= 2 and d <= 120 then
                        args[i] = aimPos
                        changed = true
                    end
                end
            end
            if changed then
                return oldNamecall(self, table.unpack(args, 1, args.n))
            end
            return oldNamecall(self, ...)
        end)
    end)
    MagicHooked = ok
    return ok
end

if S.MagicBullet then pcall(installMagicHook) end

if RunService.BindToRenderStep then
    pcall(function()
        RunService:BindToRenderStep("HQ_AIM", Enum.RenderPriority.Camera.Value + 1, aimRender)
    end)
end

-- bấm chiêu tay -> ngắm trước 1 nhịp
addConn(UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        RightDown = true
        return
    end
    if SKILL_SET[input.KeyCode] and S.SkillAim then
        local m = modelOf(AimTarget)
        local part = m and aimPartOf(m)
        if part then
            aimCameraAt(part)
            faceTarget(part)
        end
    end
end))

addConn(UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        RightDown = false
    end
end))

--==================== MAIN LOOP (1 connection) ====================
local accFast, accMid, accSlow, accAim = 0, 0, 0, 0
local NoTargetTime = 0

addConn(RunService.Heartbeat:Connect(function(dt)
    if not Running then return end

    accFast = accFast + dt
    accMid = accMid + dt
    accSlow = accSlow + dt
    accAim = accAim + dt

    -- 20Hz: di chuyển + đánh
    if accFast >= 0.05 then
        accFast = 0
        if S.AutoFarm then farmStep() end
        if S.BountyHunt then bountyStep() end
        if S.KillAura then auraStep() end
        if S.AutoSkill then skillStep() end
    end

    -- 10Hz: chọn mục tiêu để ngắm
    if accAim >= 0.10 then
        accAim = 0
        if S.AimBot or S.SkillAim or S.AutoSkill then
            refreshAimTarget()
        else
            AimTarget = nil
        end
    end

    -- 4Hz: cache quái + nhặt tiền + rương
    if accMid >= 0.25 then
        accMid = 0
        refreshEnemies()
        if S.AutoCollect then collectStep() end
        if S.AutoChest then
            if #ChestList == 0 then startChestScan() else chestStep() end
        end
    end

    -- 1Hz: ESP + stats + speed
    if accSlow >= 1 then
        accSlow = 0
        espStep()
        statsStep()
        busoStep()
        movementStep()
        if S.BountyHunt and S.HopNoTarget and not validTarget(BountyTarget) then
            NoTargetTime = NoTargetTime + 1
            if NoTargetTime >= 10 then
                NoTargetTime = 0
                serverHop()
            end
        else
            NoTargetTime = 0
        end
        if UI and UI.refreshDirty then UI.refreshDirty = false; UI.rebuildPlayers() end
        if UI and UI.updateStatus then UI.updateStatus() end
    end
end))

--==================== UI ====================
local ACCENT = Color3.fromRGB(255, 58, 58)
local BG     = Color3.fromRGB(16, 16, 21)
local CARD   = Color3.fromRGB(27, 27, 35)
local CARD2  = Color3.fromRGB(35, 35, 45)
local TEXT   = Color3.fromRGB(236, 236, 246)
local DIM    = Color3.fromRGB(145, 145, 162)
local GREEN  = Color3.fromRGB(70, 200, 120)

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do
        local ok = pcall(function() o[k] = v end)
        if not ok then end
    end
    if parent then o.Parent = parent end
    return o
end

local gui = Instance.new("ScreenGui")
gui.Name = "HQ_BF_MENU"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
do
    local ok = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if not ok then gui.Parent = LP:WaitForChild("PlayerGui") end
end

local W, H = 480, 348

local main = mk("Frame", {
    Size = UDim2.new(0, W, 0, H),
    Position = UDim2.new(0, 70, 0, 90),
    BackgroundColor3 = BG,
    BorderSizePixel = 0,
    ClipsDescendants = false,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 12)}, main)
mk("UIStroke", {Color = ACCENT, Thickness = 1.3, Transparency = 0.4}, main)

-- header
local header = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 36),
    BackgroundColor3 = CARD,
    BorderSizePixel = 0,
}, main)
mk("UICorner", {CornerRadius = UDim.new(0, 12)}, header)

mk("Frame", {
    Size = UDim2.new(0, 3, 1, -16),
    Position = UDim2.new(0, 0, 0, 8),
    BackgroundColor3 = ACCENT,
    BorderSizePixel = 0,
}, header)

mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1, -180, 1, 0),
    Position = UDim2.new(0, 14, 0, 0),
    Text = "HQ HUB  ·  BLOX FRUITS",
    TextColor3 = TEXT,
    TextSize = 14,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)

mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(0, 110, 1, 0),
    Position = UDim2.new(1, -170, 0, 0),
    Text = SeaName,
    TextColor3 = GREEN,
    TextSize = 11,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Right,
}, header)

local closeBtn = mk("TextButton", {
    Size = UDim2.new(0, 28, 0, 22),
    Position = UDim2.new(1, -34, 0, 7),
    BackgroundColor3 = Color3.fromRGB(58, 28, 32),
    Text = "X",
    TextColor3 = TEXT,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
}, header)
mk("UICorner", {CornerRadius = UDim.new(0, 6)}, closeBtn)

local minBtn = mk("TextButton", {
    Size = UDim2.new(0, 28, 0, 22),
    Position = UDim2.new(1, -66, 0, 7),
    BackgroundColor3 = CARD2,
    Text = "-",
    TextColor3 = TEXT,
    TextSize = 14,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
}, header)
mk("UICorner", {CornerRadius = UDim.new(0, 6)}, minBtn)

-- status bar
local statusBar = mk("Frame", {
    Size = UDim2.new(1, -20, 0, 26),
    Position = UDim2.new(0, 10, 0, 42),
    BackgroundColor3 = CARD,
    BorderSizePixel = 0,
}, main)
mk("UICorner", {CornerRadius = UDim.new(0, 6)}, statusBar)

local statusDot = mk("Frame", {
    Size = UDim2.new(0, 6, 0, 6),
    Position = UDim2.new(0, 10, 0.5, -3),
    BackgroundColor3 = GREEN,
}, statusBar)
mk("UICorner", {CornerRadius = UDim.new(1, 0)}, statusDot)

local statusLabel = mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1, -30, 1, 0),
    Position = UDim2.new(0, 24, 0, 0),
    Text = "Sẵn sàng",
    TextColor3 = DIM,
    TextSize = 12,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, statusBar)

-- tabs
local TAB_NAMES = {"FARM", "BOUNTY", "AIMBOT", "TOOLS", "PLAYERS"}
local TAB_W = math.floor(((W - 20) - 6 * (#TAB_NAMES - 1)) / #TAB_NAMES)
local tabBar = mk("Frame", {
    Size = UDim2.new(1, -20, 0, 28),
    Position = UDim2.new(0, 10, 0, 74),
    BackgroundTransparency = 1,
}, main)
mk("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, tabBar)

local pages, tabBtns = {}, {}

for i = 1, #TAB_NAMES do
    local name = TAB_NAMES[i]
    local b = mk("TextButton", {
        Size = UDim2.new(0, TAB_W, 1, 0),
        BackgroundColor3 = CARD,
        Text = name,
        TextColor3 = DIM,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
        LayoutOrder = i,
        BorderSizePixel = 0,
    }, tabBar)
    mk("UICorner", {CornerRadius = UDim.new(0, 7)}, b)
    tabBtns[name] = b

    local page = mk("ScrollingFrame", {
        Size = UDim2.new(1, -20, 1, -118),
        Position = UDim2.new(0, 10, 0, 108),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = ACCENT,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        Visible = false,
    }, main)
    mk("UIListLayout", {
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, page)
    pages[name] = page
end

local function selectTab(name)
    for n, p in pairs(pages) do
        local active = (n == name)
        p.Visible = active
        tabBtns[n].TextColor3 = active and ACCENT or DIM
        tabBtns[n].BackgroundColor3 = active and CARD2 or CARD
    end
end

for name, b in pairs(tabBtns) do
    b.MouseButton1Click:Connect(function()
        selectTab(name)
    end)
end

-- components
local function addToggle(parent, label, default, onChange)
    local row = mk("TextButton", {
        Size = UDim2.new(1, -6, 0, 32),
        BackgroundColor3 = CARD,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        ClipsDescendants = false,
    }, parent)
    mk("UICorner", {CornerRadius = UDim.new(0, 7)}, row)

    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -76, 1, 0),
        Position = UDim2.new(0, 11, 0, 0),
        Text = label,
        TextColor3 = TEXT,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)

    local pill = mk("Frame", {
        Size = UDim2.new(0, 38, 0, 19),
        Position = UDim2.new(1, -48, 0.5, -9),
        BackgroundColor3 = CARD2,
        BorderSizePixel = 0,
    }, row)
    mk("UICorner", {CornerRadius = UDim.new(1, 0)}, pill)

    local knob = mk("Frame", {
        Size = UDim2.new(0, 13, 0, 13),
        Position = UDim2.new(0, 3, 0.5, -6),
        BackgroundColor3 = TEXT,
        BorderSizePixel = 0,
    }, pill)
    mk("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)

    local value = default and true or false

    local function render()
        pill.BackgroundColor3 = value and ACCENT or CARD2
        knob.Position = value and UDim2.new(1, -16, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
    end
    render()

    row.MouseButton1Click:Connect(function()
        value = not value
        render()
        if onChange then pcall(onChange, value) end
    end)

    return {
        Set = function(v) value = v; render(); if onChange then pcall(onChange, v) end end,
        Get = function() return value end,
    }
end

local function addNumber(parent, label, default, onEnter)
    local row = mk("Frame", {
        Size = UDim2.new(1, -6, 0, 32),
        BackgroundColor3 = CARD,
        BorderSizePixel = 0,
    }, parent)
    mk("UICorner", {CornerRadius = UDim.new(0, 7)}, row)

    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -110, 1, 0),
        Position = UDim2.new(0, 11, 0, 0),
        Text = label,
        TextColor3 = TEXT,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)

    local box = mk("TextBox", {
        Size = UDim2.new(0, 82, 0, 22),
        Position = UDim2.new(1, -93, 0.5, -11),
        BackgroundColor3 = CARD2,
        Text = tostring(default),
        TextColor3 = TEXT,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, row)
    mk("UICorner", {CornerRadius = UDim.new(0, 5)}, box)

    box.FocusLost:Connect(function()
        local n = tonumber(box.Text)
        if n then
            if onEnter then pcall(onEnter, n) end
        else
            box.Text = tostring(default)
        end
    end)

    return box
end

local function addText(parent, label, default, onEnter)
    local row = mk("Frame", {
        Size = UDim2.new(1, -6, 0, 32),
        BackgroundColor3 = CARD,
        BorderSizePixel = 0,
    }, parent)
    mk("UICorner", {CornerRadius = UDim.new(0, 7)}, row)

    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0.48, 0, 1, 0),
        Position = UDim2.new(0, 11, 0, 0),
        Text = label,
        TextColor3 = TEXT,
        TextSize = 11,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)

    local box = mk("TextBox", {
        Size = UDim2.new(0, 128, 0, 22),
        Position = UDim2.new(1, -139, 0.5, -11),
        BackgroundColor3 = CARD2,
        Text = tostring(default),
        TextColor3 = TEXT,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, row)
    mk("UICorner", {CornerRadius = UDim.new(0, 5)}, box)

    box.FocusLost:Connect(function()
        if box.Text ~= "" and onEnter then pcall(onEnter, box.Text) end
    end)

    return box
end

local function addButton(parent, label, onClick, color)
    local b = mk("TextButton", {
        Size = UDim2.new(1, -6, 0, 30),
        BackgroundColor3 = color or CARD,
        Text = label,
        TextColor3 = TEXT,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, parent)
    mk("UICorner", {CornerRadius = UDim.new(0, 7)}, b)
    b.MouseButton1Click:Connect(function()
        if onClick then pcall(onClick) end
    end)
    return b
end

--==================== PAGE: FARM ====================
addToggle(pages.FARM, "Auto Farm  (đánh quái lấy tiền)", false, function(v)
    S.AutoFarm = v
    FarmTarget = nil
end)

addNumber(pages.FARM, "Bán kính farm (studs)", S.FarmRange, function(n)
    S.FarmRange = math.clamp(n, 10, 3000)
end)

addNumber(pages.FARM, "Tốc độ đánh (giây)", S.AttackDelay, function(n)
    S.AttackDelay = math.clamp(n, 0.05, 2)
end)

addToggle(pages.FARM, "Auto Collect  (nhặt tiền rơi)", false, function(v)
    S.AutoCollect = v
end)

addToggle(pages.FARM, "Auto Chest  (đi mở rương)", false, function(v)
    S.AutoChest = v
    if not v then ChestList = {} end
end)

addToggle(pages.FARM, "Auto Stats  (tự cộng điểm)", false, function(v)
    S.AutoStats = v
end)

addText(pages.FARM, "Chỉ số: Melee / Sword / Gun / Defense / Blox Fruit", S.StatName, function(txt)
    S.StatName = txt
end)

--==================== PAGE: BOUNTY ====================
addToggle(pages.BOUNTY, "Auto Bounty Hunt  (tự săn bounty)", false, function(v)
    S.BountyHunt = v
    BountyTarget = nil
end)

addToggle(pages.BOUNTY, "Bám theo mục tiêu (follow)", true, function(v)
    S.BountyFollow = v
end)

addNumber(pages.BOUNTY, "Bounty tối thiểu (0 = mọi người)", S.MinBounty, function(n)
    S.MinBounty = math.max(0, math.floor(n))
end)

addToggle(pages.BOUNTY, "Lưu vị trí & quay về sau khi săn", false, function(v)
    S.ReturnAfter = v
    if v then
        local root = hrp()
        if root then SavedCF = root.CFrame end
    end
end)

addButton(pages.BOUNTY, "TP tới player gần nhất", function()
    local p = pickBountyTarget()
    if p and p.Character then
        setPos(p.Character.HumanoidRootPart.Position)
    end
end, Color3.fromRGB(46, 28, 33))

addButton(pages.BOUNTY, "Bỏ khoá mục tiêu", function()
    S.LockName = nil
    BountyTarget = nil
end)

addButton(pages.BOUNTY, "Quay lại vị trí đã lưu", function()
    if SavedCF then setCF(SavedCF) end
end)

addToggle(pages.BOUNTY, "Tự hop server khi hết mục tiêu (10s)", false, function(v)
    S.HopNoTarget = v
    NoTargetTime = 0
end)

addButton(pages.BOUNTY, "Hop server ngay", function()
    serverHop()
end)

--==================== PAGE: AIMBOT ====================
addToggle(pages.AIMBOT, "AimBot  (khoá camera vào đối thủ)", false, function(v)
    S.AimBot = v
    if not v and not S.SkillAim and not S.AutoSkill then AimTarget = nil end
end)

addToggle(pages.AIMBOT, "Skill Aim  (sài chiêu gì cũng trúng)", true, function(v)
    S.SkillAim = v
    if not v and not S.AimBot and not S.AutoSkill then AimTarget = nil end
end)

addToggle(pages.AIMBOT, "Magic Bullet  (bẻ điểm ngắm về địch)", true, function(v)
    S.MagicBullet = v
    if v then pcall(installMagicHook) end
end)

addNumber(pages.AIMBOT, "Tầm ngắm (studs)", S.AimRange, function(n)
    S.AimRange = math.clamp(n, 10, 2000)
end)

addNumber(pages.AIMBOT, "FOV (độ · 0 = không giới hạn)", S.AimFov, function(n)
    S.AimFov = math.clamp(n, 0, 360)
end)

addNumber(pages.AIMBOT, "Độ mượt (0.1 mượt · 1 = bám cứng)", S.AimSmooth, function(n)
    S.AimSmooth = math.clamp(n, 0.05, 1)
end)

addText(pages.AIMBOT, "Bộ phận: Head / HumanoidRootPart", S.AimPart, function(txt)
    if txt == "Head" or txt == "HumanoidRootPart" then
        S.AimPart = txt
    end
end)

addToggle(pages.AIMBOT, "Đoán hướng chạy (predict)", true, function(v)
    S.AimPred = v
end)

addToggle(pages.AIMBOT, "Chỉ ngắm khi giữ chuột phải", false, function(v)
    S.AimHold = v
end)

addToggle(pages.AIMBOT, "Auto Combo  (tự sài chiêu Z X C V)", false, function(v)
    S.AutoSkill = v
    SkillIdx = 0
    LastSkill = 0
end)

addNumber(pages.AIMBOT, "Delay chiêu (giây)", S.SkillDelay, function(n)
    S.SkillDelay = math.clamp(n, 0.1, 3)
end)

addNumber(pages.AIMBOT, "Tầm sài chiêu (studs)", S.SkillRange, function(n)
    S.SkillRange = math.clamp(n, 5, 200)
end)

addToggle(pages.AIMBOT, "Tự cầm Blox Fruit khi sài chiêu", true, function(v)
    S.AutoEquipFruit = v
end)

addToggle(pages.AIMBOT, "Áp sát trước khi sài chiêu", false, function(v)
    S.SkillTP = v
end)

addButton(pages.AIMBOT, "Ngắm thử mục tiêu gần nhất", function()
    refreshAimTarget()
    local m = modelOf(AimTarget)
    local part = m and aimPartOf(m)
    if part then
        aimCameraAt(part)
        faceTarget(part)
    end
end)

addButton(pages.AIMBOT, "Bỏ khoá ngắm", function()
    S.LockName = nil
    AimTarget = nil
end)

--==================== PAGE: TOOLS ====================
addToggle(pages.TOOLS, "Kill Aura  (đánh gần, không TP)", false, function(v)
    S.KillAura = v
end)

addNumber(pages.TOOLS, "Bán kính Aura", S.AuraRange, function(n)
    S.AuraRange = math.clamp(n, 5, 200)
end)

addToggle(pages.TOOLS, "ESP Player  (viền người chơi)", false, function(v)
    S.EspPlayers = v
end)

addToggle(pages.TOOLS, "Auto Buso  (haki)", false, function(v)
    S.AutoBuso = v
end)

addToggle(pages.TOOLS, "Anti AFK", true, function(v)
    S.AntiAfk = v
end)

addNumber(pages.TOOLS, "WalkSpeed", S.Speed, function(n)
    S.Speed = math.clamp(n, 8, 250)
end)

addNumber(pages.TOOLS, "JumpPower", S.JumpPower, function(n)
    S.JumpPower = math.clamp(n, 30, 400)
end)

addButton(pages.TOOLS, "Tắt tất cả chức năng", function()
    S.AutoFarm = false
    S.BountyHunt = false
    S.KillAura = false
    S.AutoCollect = false
    S.AutoChest = false
    S.AutoStats = false
    S.AutoBuso = false
    S.AimBot = false
    S.AutoSkill = false
    FarmTarget = nil
    BountyTarget = nil
    AimTarget = nil
    ChestList = {}
end, Color3.fromRGB(52, 26, 26))

--==================== PAGE: PLAYERS ====================
local playerHolder = mk("Frame", {
    Size = UDim2.new(1, -6, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
}, pages.PLAYERS)
mk("UIListLayout", {
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, playerHolder)

local function rebuildPlayers()
    for _, c in ipairs(playerHolder:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
    local order = 0
    local list = Players:GetPlayers()
    for i = 1, #list do
        local p = list[i]
        if p ~= LP then
            order = order + 1
            local b = getBounty(p)

            local row = mk("Frame", {
                Size = UDim2.new(1, 0, 0, 30),
                BackgroundColor3 = CARD,
                BorderSizePixel = 0,
                LayoutOrder = order,
            }, playerHolder)
            mk("UICorner", {CornerRadius = UDim.new(0, 7)}, row)

            mk("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(0.52, 0, 1, 0),
                Position = UDim2.new(0, 10, 0, 0),
                Text = p.Name .. (b and ("  ·  " .. tostring(b)) or ""),
                TextColor3 = TEXT,
                TextSize = 11,
                Font = Enum.Font.GothamMedium,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)

            local tpB = mk("TextButton", {
                Size = UDim2.new(0, 54, 0, 22),
                Position = UDim2.new(1, -124, 0.5, -11),
                BackgroundColor3 = Color3.fromRGB(38, 60, 86),
                Text = "TP",
                TextColor3 = TEXT,
                TextSize = 11,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
            }, row)
            mk("UICorner", {CornerRadius = UDim.new(0, 5)}, tpB)

            local huntB = mk("TextButton", {
                Size = UDim2.new(0, 62, 0, 22),
                Position = UDim2.new(1, -66, 0.5, -11),
                BackgroundColor3 = ACCENT,
                Text = "HUNT",
                TextColor3 = Color3.fromRGB(255, 255, 255),
                TextSize = 11,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
            }, row)
            mk("UICorner", {CornerRadius = UDim.new(0, 5)}, huntB)

            tpB.MouseButton1Click:Connect(function()
                if p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                    setPos(p.Character.HumanoidRootPart.Position)
                end
            end)

            huntB.MouseButton1Click:Connect(function()
                S.LockName = p.Name
                BountyTarget = p
                S.BountyHunt = true
            end)
        end
    end
end

addButton(pages.PLAYERS, "Làm mới danh sách", rebuildPlayers)
rebuildPlayers()

addConn(Players.PlayerAdded:Connect(function()
    task.delay(1, function() UI.refreshDirty = true end)
end))
addConn(Players.PlayerRemoving:Connect(function(p)
    EspTags[p] = nil
    task.delay(0.5, function() UI.refreshDirty = true end)
end))

--==================== UI LOGIC ====================
selectTab("FARM")

local minimized = false

minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    main.Size = minimized and UDim2.new(0, W, 0, 36) or UDim2.new(0, W, 0, H)
    for _, c in ipairs(main:GetChildren()) do
        if c ~= header and c:IsA("GuiObject") then
            c.Visible = not minimized
        end
    end
    minBtn.Text = minimized and "+" or "-"
end)

--===========================================================
-- STATUS UPDATE (chỉ đổi text khi khác -> không giật layout)
--===========================================================
local lastStatus = ""

local function updateStatus()
    local parts = {}
    if S.AutoFarm then
        parts[#parts + 1] = "FARM"
    end
    if S.BountyHunt then
        if BountyTarget then
            parts[#parts + 1] = "HUNT:" .. BountyTarget.Name
        else
            parts[#parts + 1] = "HUNT"
        end
    end
    if S.KillAura then parts[#parts + 1] = "AURA" end
    if S.AutoChest then parts[#parts + 1] = "CHEST" end
    if S.AimBot or S.SkillAim then
        if AimTarget then
            parts[#parts + 1] = "AIM:" .. AimTarget.Name
        else
            parts[#parts + 1] = "AIM"
        end
    end
    if #parts == 0 then
        parts[1] = "Sẵn sàng"
    end
    parts[#parts + 1] = "quái:" .. tostring(#EnemyList)

    local txt = table.concat(parts, "  |  ")
    if txt ~= lastStatus then
        lastStatus = txt
        statusLabel.Text = txt
        statusDot.BackgroundColor3 = (S.AutoFarm or S.BountyHunt) and ACCENT or GREEN
    end
end

UI = {
    refreshDirty = false,
    rebuildPlayers = rebuildPlayers,
    updateStatus = updateStatus,
}

--==================== DRAG ====================
do
    local dragging, dragInput, dragStart, startPos
    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
        end
    end)
    header.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    addConn(UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end
    end))
    addConn(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

--==================== FLOAT BUTTON ====================
local floatBtn = mk("TextButton", {
    Size = UDim2.new(0, 44, 0, 44),
    Position = UDim2.new(0, 12, 0.5, -22),
    BackgroundColor3 = ACCENT,
    Text = "HQ",
    TextColor3 = Color3.fromRGB(255, 255, 255),
    TextSize = 13,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
    BorderSizePixel = 0,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(1, 0)}, floatBtn)

local floatDragging = false
do
    local startPos, dragStart
    floatBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            floatDragging = true
            dragStart = input.Position
            startPos = floatBtn.Position
        end
    end)
    addConn(UserInputService.InputChanged:Connect(function(input)
        if floatDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            floatBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))
    addConn(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            floatDragging = false
        end
    end))
end

floatBtn.MouseButton1Click:Connect(function()
    main.Visible = not main.Visible
end)

addConn(UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        main.Visible = not main.Visible
    end
end))

--==================== CLOSE ====================
local function unload()
    Running = false
    pcall(function()
        if RunService.UnbindFromRenderStep then
            RunService:UnbindFromRenderStep("HQ_AIM")
        end
    end)
    for _, c in ipairs(Conn) do
        pcall(function() c:Disconnect() end)
    end
    Conn = {}
    for _, tag in pairs(EspTags) do
        pcall(function() tag:Destroy() end)
    end
    pcall(function() gui:Destroy() end)
end

closeBtn.MouseButton1Click:Connect(unload)

if getgenv then
    getgenv().HQ_UNLOAD = unload
end

print("[HQ HUB v2.1] loaded | " .. SeaName .. " | quái: " .. tostring(#EnemyList))
updateStatus()
