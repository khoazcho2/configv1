--[[
    ================================================================
      HQ HUB  v2.4  ·  BLOX FRUITS   (bounty lifecycle + skill aim + PROFILE)
      ----------------------------------------------------------------
      [FIX v2.4] 1) BOUNTY LIFECYCLE
            - target chết / out game / bấm "Bỏ khoá" -> clear target ngay
            - BỎ hẳn TP về T.savedCF khi đang săn; chỉ quay về SAU KILL + 3s
            - Sticky Target 5s (chết hoặc > 600 studs thì mới nhả)
            - Auto Dodge: HP < 30% -> TP ngược ra xa + Buso/Ken ngay, 1.5s sau đánh lại
            - Phát hiện phục kích: player khác trong 60 studs -> đổi target
            - Kill -> log "✔ Kill <tên> (+bounty)" -> chờ 0.5s -> chọn mới
            - Anti Reset: chặn remote ResetCharacter
            - Giới hạn thời gian 1 target, chỉ săn người có bounty > 0
      [FIX v2.4] 2) SKILL AIM
            - AIM.cam() luôn lấy Workspace.CurrentCamera
            - Scriptable khi aim, trả lại CameraType cũ khi ngừng
            - Magic Bullet: hook __namecall chỉ trên CommE / Remotes
              + bẻ Vector3 (2..200 studs), CFrame (LookVector gần hướng),
              + duyệt 1 cấp bảng/array, bỏ qua teleport/join/move/reset
            - B1 pick -> B2 lockCam+look+face -> B3 holdUntil -> B4 press
            - Không có target thì KHÔNG bấm phím + log "no target"
            - Skill Aim Mode: Camera only / Magic Bullet / Both
            - Skill TP trước khi bắn (> 12 studs)
            - Auto Combo Z X C V F, chỉ khi target trong SkillRange
            - Skill Lock Check: bấm mà 0.18s không thấy remote -> log
      [FIX v2.4] 3) PROFILE TAB (tab thứ 7)
            - Avatar, Sea badge, HP bar, Bounty/Beli/Fragments màu riêng
            - COPY ra clipboard (setclipboard/toclipboard)
            - data chưa load -> tự thử lại sau 2s, log chống spam
      NGUYÊN TẮC: mọi call remote/instance đều pcall, mọi truy cập field
      trong PROFILE đều pcall -> không có dòng nào crash script.
      Nhịp: farm 10Hz · aim 6Hz · cache 3Hz · UI 1Hz · ESP 15Hz riêng
      ----------------------------------------------------------------
      Bật/tắt menu: nút tròn HQ bên trái  hoặc  phím RightShift
    ================================================================
]]--[[
    ================================================================
      HQ HUB  v2.5  ·  BLOX FRUITS
      (chống giật + skill đánh địch + bỏ chạy khi yếu máu + ESP 2 lớp)
      ----------------------------------------------------------------
      [FIX v2.5] 1) CHỐNG GIẬT
            - KHÔNG quét Workspace: theo dõi Model bằng DescendantAdded/Removing
            - TP thông minh: chỉ dịch khi xa hơn "HoldDistance", không spam CFrame
            - Camera aim mượt, xoay mặt 6Hz (không ghi CFrame mỗi frame)
            - ESP 15Hz, PROFILE chỉ refresh khi tab đang mở
            - token bucket TP, mọi vòng lặp dùng chỉ số số học (không pairs)
      [FIX v2.5] 2) SKILL ĐÁNH ĐỊCH
            - Auto Combo BẬT mặc định (Z X C V F) khi có target trong tầm
            - mỗi chiêu: pick -> snap camera -> giữ aim -> bấm phím -> đánh tay
            - có "Combo kèm đánh tay" để vừa chiêu vừa chém
      [FIX v2.5] 3) YẾU MÁU -> CHẠY
            - HP <= FleeHp -> FLEE: TP ngược hướng kẻ địch mỗi 0.4s, bật Buso/Ken
            - chỉ quay lại đánh khi HP >= FleeExit hoặc hết thời gian
            - KHÔNG mất bounty, KHÔNG reset, KHÔNG TP về vị trí lưu
      [FIX v2.5] 4) ESP 2 LỚP (đã sửa lỗi "ESP không hiện")
            - Highlight gắn Adornee + BillboardGui tên/khoảng cách/phe + thanh máu
            - mỗi player bọc pcall riêng: 1 người lỗi KHÔNG làm chết cả ESP
            - nhân vật đổi/respawn -> tự tạo lại tag, rời trận -> xoá sạch
            - thêm ESP quái (NPC), tầm ESP, nút Test ESP
      Giữ nguyên toàn bộ chức năng cũ: Farm, Bounty, Haki, Race, Aim, Magic
      Bullet, Stats, Chest, Collect, Anti-AFK, Hop, Player list, PROFILE.
      ----------------------------------------------------------------
      Bật/tắt menu: nút tròn HQ bên trái  hoặc  phím RightShift
    ================================================================
]]

--==================== GUARD ====================
if getgenv then
    local prev = getgenv().HQ_UNLOAD
    if type(prev) == "function" then pcall(prev) end
    getgenv().HQ_UNLOAD = nil
end

--==================== SERVICES ====================
local Players         = game:GetService("Players")
local RS              = game:GetService("ReplicatedStorage")
local RunService      = game:GetService("RunService")
local UIS             = game:GetService("UserInputService")
local TweenService    = game:GetService("TweenService")
local WS              = game:GetService("Workspace")
local VU              = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")
local HttpService     = game:GetService("HttpService")
local LP              = Players.LocalPlayer

local VIM = nil
pcall(function() VIM = game:GetService("VirtualInputManager") end)

--==================== REMOTES ====================
local function findRemote(names)
    local root = RS:FindFirstChild("Remotes")
    local containers = {root, RS}
    for i = 1, #containers do
        local c = containers[i]
        if c then
            for j = 1, #names do
                local r = c:FindFirstChild(names[j])
                if r then return r end
            end
        end
    end
    return nil
end

local CommF = findRemote({"CommF_", "CommF", "CommFunction"})
local CommE = findRemote({"CommE", "CommEvent"})

--==================== PLACE IDS ====================
local BF_PLACES = {
    [2753915549] = "Sea 1",
    [4442272183] = "Sea 2",
    [7449423635] = "Sea 3",
}
local SeaName = BF_PLACES[game.PlaceId] or "Không xác định"

--==================== STATE ====================
local S = {
    -- FARM
    AutoFarm     = false,
    FarmRange    = 150,
    AttackDelay  = 0.10,
    AutoCollect  = false,
    AutoChest    = false,
    -- BOUNTY
    BountyHunt   = false,
    BountyFollow = true,
    MinBounty    = 0,
    LockName     = nil,
    ReturnAfter  = false,
    KillAura     = false,
    AuraRange    = 26,
    AutoStats    = false,
    StatName     = "Melee",
    AntiAfk      = true,
    EspPlayers   = false,
    Speed        = 16,
    JumpPower    = 50,
    HopNoTarget  = false,
    -- [FIX v2.5] HIỆU NĂNG / CHỐNG GIẬT
    HoldDistance   = 12,      -- chỉ TP lại khi xa hơn ngưỡng này
    FaceRate       = 6,       -- Hz xoay mặt theo target
    TickEsp        = 1 / 15,  -- nhịp ESP
    -- [FIX v2.5] ESP
    EspNpc         = false,
    EspNames       = true,
    EspRange       = 2500,
    EspHpBar       = true,
    -- [FIX v2.5] FLEE
    AutoFlee       = true,
    FleeHp         = 30,
    FleeExit       = 45,
    FleeTime       = 6,
    FleeDist       = 45,
    -- [FIX v2.4] BOUNTY LIFECYCLE
    StickyTarget   = true,    -- bám dai
    StickyTime     = 5,       -- giây
    StickyRange    = 600,     -- studs
    MaxTargetTime  = 0,       -- 0 = không giới hạn thời gian 1 target
    OnlyBountyGt0  = false,   -- chỉ săn người có bounty > 0
    AutoDodge      = true,    -- né khi HP thấp
    DodgeHp        = 30,      -- % HP kích hoạt
    DodgeTime      = 1.5,     -- giây đứng ngoài trước khi đánh lại
    DodgeDist      = 60,      -- studs né ra
    AntiReset      = true,    -- chặn remote reset nhân vật
    AmbushRange    = 60,      -- studs phát hiện phục kích
    KillWait       = 0.5,     -- chờ sau kill trước khi chọn target mới
    ReturnDelay    = 3,       -- giây đứng yên sau kill mới được quay về
    -- PHE
    FactionMode       = "Auto",   -- Auto / Marine / Pirate
    OnlyOtherFaction  = true,     -- chỉ săn/đánh người KHÁC phe
    UnknownIsEnemy    = true,     -- người chưa rõ phe thì coi là địch
    -- HAKI
    AutoBuso      = true,
    BusoDelay     = 1.2,
    AutoKen       = true,
    KenDelay      = 1.2,
    AutoRace      = false,
    RaceDelay     = 3,
    RaceKey       = "T",
    -- AIMBOT
    AimBot        = false,
    SkillAim      = true,
    MagicBullet   = true,
    AimRange      = 400,
    AimFov        = 0,
    AimSmooth     = 0.45,
    AimPart       = "Head",
    AimPred       = true,
    AimHold       = false,
    AimOnlyEnemy  = true,
    AimPreferPlayer = true,
    AimWindow     = 0.55,
    AutoSkill     = true,      -- [FIX v2.5] bật mặc định: có target là dùng chiêu
    SkillWithMelee = true,     -- [FIX v2.5] vừa chiêu vừa đánh tay
    SkillDelay    = 0.35,
    SkillRange    = 60,
    AutoEquipFruit= true,
    SkillTP       = false,
    -- [FIX v2.4] SKILL AIM
    SkillMode      = "Both",   -- Camera / Magic / Both
    SkillTPBefore  = false,     -- TP vào trước khi bắn nếu > 12 studs
    SkillLockCheck = true,      -- báo khi bấm mà remote không phát
    -- HIỆU NĂNG
    TPRate        = 6,      -- [FIX v2.5] hạ mặc định cho êm máy
    StopVelocity  = true,
    TickFast      = 0.10,   -- farm/đánh
    TickAim       = 0.15,   -- chọn mục tiêu aim
    TickMid       = 0.30,   -- cache quái, nhặt tiền
    TickSlow      = 1.00,   -- ESP, UI, haki
}

local Hitch = {
    buso = -999,
    ken  = -999,
    race = -999,
}

local Running = true

--==================== UTILS ====================
local U = {}
U.Conn = {}

-- [FIX v2.5] bảng tên drop dùng chung cho tracker + collect
U.DROP_NAMES = {Money = true, Beli = true, Coin = true, Cash = true, Drop = true, Fragments = true}

function U.addConn(c)
    if c then table.insert(U.Conn, c) end
    return c
end

function U.now()
    return os.clock()
end

function U.lower(s)
    return string.lower(tostring(s or ""))
end

function U.has(s, sub)
    return string.find(U.lower(s), U.lower(sub), 1, true) ~= nil
end

function U.S(x, y, z)
    return Vector3.new(x, y, z)
end

-- khoảng cách phẳng (bỏ trục Y)
function U.flat(a, b)
    if not a or not b then return 999999 end
    local d = a - b
    return Vector3.new(d.X, 0, d.Z).Magnitude
end

function U.hrp()
    local c = LP.Character
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart")
end

function U.hum()
    local c = LP.Character
    if not c then return nil end
    return c:FindFirstChildOfClass("Humanoid")
end

function U.rootOf(model)
    if not model then return nil end
    local r = model:FindFirstChild("HumanoidRootPart")
    if r then return r end
    local ok, alt = pcall(function() return model.HumanoidRootPart end)
    if ok then return alt end
    return nil
end

function U.alive(model)
    if not model or not model.Parent then return false end
    local h = model:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0
end

function U.hasChildAny(model, names)
    if not model then return false end
    for i = 1, #names do
        if model:FindFirstChild(names[i]) then return true end
    end
    return false
end

function U.invoke(name, ...)
    if not CommF then return nil end
    local args = table.pack(...)
    local ok, res = pcall(function()
        return CommF:InvokeServer(name, table.unpack(args, 1, args.n))
    end)
    if ok then return res end
    return nil
end

function U.fire(name, ...)
    if not CommE then return false end
    local args = table.pack(...)
    return (pcall(function()
        return CommE:FireServer(name, table.unpack(args, 1, args.n))
    end))
end

-- thử lần lượt nhiều tên remote, dừng ở cái đầu tiên không lỗi
function U.fireMulti(names, ...)
    local sent = false
    for i = 1, #names do
        local n = names[i]
        if U.fire(n, ...) then sent = true end
        if U.invoke(n, ...) ~= nil then sent = true end
        if sent then return true end
    end
    return sent
end

function U.press(kc, hold)
    if type(kc) == "string" then kc = Enum.KeyCode[kc] end
    if not kc then return false end
    if keypress then
        if pcall(keypress, kc) then return true end
    end
    if VIM then
        local ok = pcall(function()
            VIM:SendKeyEvent(true, kc, false, game)
            task.delay(hold or 0.05, function()
                pcall(function() VIM:SendKeyEvent(false, kc, false, game) end)
            end)
        end)
        if ok then return true end
    end
    return false
end

-- [FIX v2.5] bọc an toàn: 1 chức năng lỗi KHÔNG kéo cả vòng lặp, log 1 lần/3s
U.errAt = {}
function U.safe(name, fn)
    local busy = false
    return function(...)
        if busy then return end
        busy = true
        local ok, err = pcall(fn, ...)
        busy = false
        if not ok then
            local now = os.clock()
            if now - (U.errAt[name] or -999) > 3 then
                U.errAt[name] = now
                U.log("LỖI " .. tostring(name) .. ": " .. tostring(err))
            end
        end
    end
end

-- log nhỏ hiện ở đáy menu (giúp thấy aim/haki có chạy hay không)
U.logs = {}
function U.log(msg)
    local t = os.date("%H:%M:%S")
    table.insert(U.logs, 1, "[" .. t .. "] " .. tostring(msg))
    while #U.logs > 6 do table.remove(U.logs) end
    if U.onLog then pcall(U.onLog) end
end

--==================== TP / COMBAT ====================
local CMB = {}
CMB.tokens   = 3
CMB.vt       = 0      -- thời gian ảo, cộng dồn dt từ Heartbeat
CMB.lastFill = 0
CMB.lastTP   = -999
CMB.lastAttack = -999

function CMB.pump(dt)
    if dt and dt > 0 then CMB.vt = CMB.vt + dt end
end

-- token bucket: không cho TP quá nhanh -> hết lag
function CMB.budget()
    local rate = math.max(1, tonumber(S.TPRate) or 8)
    local gap = 1 / rate

    CMB.tokens = math.min(4, CMB.tokens + (CMB.vt - CMB.lastFill) * rate)
    CMB.lastFill = CMB.vt

    if CMB.vt - CMB.lastTP < gap then return false end
    if CMB.tokens < 1 then return false end

    CMB.tokens = CMB.tokens - 1
    CMB.lastTP = CMB.vt
    return true
end

function CMB.freezeVel(root)
    if not S.StopVelocity then return end
    if root and root.AssemblyLinearVelocity then
        pcall(function() root.AssemblyLinearVelocity = Vector3.zero end)
    end
end

function CMB.setCF(cf, force)
    if not cf then return false end
    local root = U.hrp()
    if not root then return false end
    if not force and not CMB.budget() then return false end
    root.CFrame = cf
    CMB.freezeVel(root)
    return true
end

function CMB.setPos(pos, force)
    if not pos then return false end
    local root = U.hrp()
    if not root then return false end
    if (root.Position - pos).Magnitude < 0.6 then return false end
    return CMB.setCF(CFrame.new(pos.X, pos.Y + 2.2, pos.Z), force)
end

function CMB.faceTo(pos)
    local root = U.hrp()
    if not root or not pos then return end
    local dx, dz = pos.X - root.Position.X, pos.Z - root.Position.Z
    if (dx * dx + dz * dz) < 0.09 then return end
    local look = Vector3.new(root.Position.X + dx, root.Position.Y, root.Position.Z + dz)
    root.CFrame = CFrame.lookAt(root.Position, look)
end

-- TP sát mục tiêu, có ngân sách -> không spam
function CMB.engage(targetRoot, force)
    local root = U.hrp()
    if not root or not targetRoot then return false end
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
    local cf
    if (finalPos - lookAt).Magnitude > 0.3 then
        cf = CFrame.lookAt(finalPos, lookAt)
    else
        cf = CFrame.new(finalPos)
    end
    return CMB.setCF(cf, force)
end

function CMB.attack()
    local now = CMB.vt
    if now - CMB.lastAttack < (tonumber(S.AttackDelay) or 0.1) then return end
    CMB.lastAttack = now

    local c = LP.Character
    if not c then return end

    local tool = c:FindFirstChildOfClass("Tool")
    if tool then
        pcall(function() tool:Activate() end)
        return
    end
    if mouse1click then pcall(mouse1click) end
end

--==================== PHE (FACTION) ====================
local FR = {}
FR.cache = {}
FR.MY = nil
FR.lastMine = 0

local FACTION_KEYS = {"Team", "Faction", "Side", "Alignment", "Camp", "Nation", "Group"}
local FACTION_HOLDERS = {"Data", "PlayerData", "Stats", "PlayerStats", "Info", "Profile"}

function FR.norm(str)
    if str == nil then return nil end
    local s = U.lower(str)
    if U.has(s, "marine") or U.has(s, "navy") or U.has(s, "hai quan") or U.has(s, "hải quân") then
        return "Marine"
    end
    if U.has(s, "pirate") or U.has(s, "hai tac") or U.has(s, "hải tặc") then
        return "Pirate"
    end
    return nil
end

local function scanFactionValue(obj)
    if not obj then return nil end
    for i = 1, #FACTION_KEYS do
        local c = obj:FindFirstChild(FACTION_KEYS[i])
        if c then
            local raw = c.Value
            if raw == nil then raw = c.Name end
            local f = FR.norm(raw)
            if f then return f end
        end
    end
    return nil
end

function FR.detect(plr)
    if not plr then return nil end

    -- 1) Roblox Team
    local ok, team = pcall(function() return plr.Team end)
    if ok and team then
        local f = FR.norm(team.Name)
        if f then return f end
    end

    -- 2) attribute
    for i = 1, #FACTION_KEYS do
        local okA, v = pcall(function() return plr:GetAttribute(FACTION_KEYS[i]) end)
        if okA and v ~= nil then
            local f = FR.norm(v)
            if f then return f end
        end
    end

    -- 3) ValueObject gắn thẳng vào player
    local f = scanFactionValue(plr)
    if f then return f end

    -- 4) ValueObject trong Data / PlayerData / Stats ...
    for i = 1, #FACTION_HOLDERS do
        f = scanFactionValue(plr:FindFirstChild(FACTION_HOLDERS[i]))
        if f then return f end
    end

    -- 5) marker trên nhân vật
    local ch = plr.Character
    if ch then
        for _, tag in ipairs({"Marine", "Pirate", "Navy"}) do
            if ch:FindFirstChild(tag) then
                return FR.norm(tag)
            end
        end
    end
    return nil
end

function FR.of(plr, force)
    if not plr then return nil end
    local rec = FR.cache[plr]
    local now = CMB.vt
    if not force and rec and (now - rec.t) < 5 then
        return rec.f
    end
    local f = FR.detect(plr)
    FR.cache[plr] = {f = f, t = now}
    return f
end

function FR.mine(force)
    local now = CMB.vt
    if S.FactionMode == "Marine" then
        FR.MY = "Marine"
    elseif S.FactionMode == "Pirate" then
        FR.MY = "Pirate"
    elseif not force and FR.MY and (now - FR.lastMine) < 5 then
        return FR.MY
    else
        FR.MY = FR.detect(LP) or FR.MY
        FR.lastMine = now
    end
    return FR.MY
end

-- có được phép đánh / săn người này không
function FR.enemy(plr)
    if not plr or plr == LP then return false end
    local other = FR.of(plr)
    if not S.OnlyOtherFaction then return true end

    local me = FR.mine()
    if not me or not other then
        return S.UnknownIsEnemy
    end
    return other ~= me
end

function FR.label(f)
    if f == "Marine" then return "Hải Quân" end
    if f == "Pirate" then return "Hải Tặc" end
    return "?"
end

--==================== WORKSPACE TRACKER [FIX v2.5] ====================
-- [FIX v2.5] KHÔNG quét Workspace mỗi tick nữa (đó là lý do bị giật):
-- chỉ lắng nghe DescendantAdded / Removing rồi lọc theo danh sách nhỏ.
local WATCH = {}
WATCH.models = {}
WATCH.mset = {}
WATCH.drops = {}
WATCH.dset = {}
WATCH.dirty = false

function WATCH.add(inst)
    if not inst then return false end
    return (pcall(function()
        if inst:IsA("Model") then
            if not WATCH.mset[inst] then
                WATCH.mset[inst] = true
                WATCH.models[#WATCH.models + 1] = inst
            end
            return
        end
        if inst:IsA("BasePart") and U.DROP_NAMES[inst.Name] then
            if not WATCH.dset[inst] then
                WATCH.dset[inst] = true
                WATCH.drops[#WATCH.drops + 1] = inst
            end
        end
    end))
end

function WATCH.remove(inst)
    if not inst then return end
    if WATCH.mset[inst] then
        WATCH.mset[inst] = nil
        WATCH.dirty = true
    end
    if WATCH.dset[inst] then
        WATCH.dset[inst] = nil
        WATCH.dirty = true
    end
end

function WATCH.compact()
    if not WATCH.dirty then return end
    WATCH.dirty = false
    local m, d = {}, {}
    for i = 1, #WATCH.models do
        local x = WATCH.models[i]
        if x and WATCH.mset[x] then m[#m + 1] = x end
    end
    for i = 1, #WATCH.drops do
        local x = WATCH.drops[i]
        if x and WATCH.dset[x] then d[#d + 1] = x end
    end
    WATCH.models = m
    WATCH.drops = d
end

U.addConn(WS.DescendantAdded:Connect(function(inst)
    pcall(WATCH.add, inst)
end))
U.addConn(WS.DescendantRemoving:Connect(function(inst)
    pcall(WATCH.remove, inst)
end))

-- quét 1 lần lúc load (chia nhỏ để không khựng)
task.spawn(function()
    pcall(function()
        local list = WS:GetDescendants()
        for i = 1, #list do
            pcall(WATCH.add, list[i])
            if i % 400 == 0 then task.wait() end
        end
    end)
end)

--==================== NPC CACHE ====================
local EN = {}
EN.list = {}

-- [FIX v2.5] chỉ lọc từ danh sách đã theo dõi -> O(số model), không phải O(cả map)
function EN.refresh()
    WATCH.compact()
    local out = {}
    local n = 0
    local myChar = LP.Character
    local cap = 240
    local models = WATCH.models

    for i = 1, #models do
        local m = models[i]
        if m and m.Parent and m ~= myChar then
            local h = m:FindFirstChildOfClass("Humanoid")
            if h and h.Health > 0 then
                local r = m:FindFirstChild("HumanoidRootPart")
                local owner = Players:GetPlayerFromCharacter(m)
                    or Players:FindFirstChild(m.Name)
                if r and not owner then
                    n = n + 1
                    out[n] = m
                    if n >= cap then break end
                end
            end
        end
    end
    EN.list = out
end

function EN.nearest(maxRange)
    local root = U.hrp()
    if not root then return nil end
    local best, bestD = nil, nil
    local p = root.Position
    for i = 1, #EN.list do
        local m = EN.list[i]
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

--==================== BOUNTY DATA ====================
local BQ = {}
BQ.targets = {}

local BOUNTY_PATHS = {
    {"Bounty"}, {"Data", "Bounty"}, {"leaderstats", "Bounty"},
    {"Stats", "Bounty"}, {"PlayerData", "Bounty"}, {"PlayerStats", "Bounty"},
}

function BQ.of(plr)
    if not plr then return nil end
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
        end
    end
    local okA, attr = pcall(function() return plr:GetAttribute("Bounty") end)
    if okA and type(attr) == "number" then return attr end
    return nil
end

function BQ.valid(plr)
    if not plr or plr == LP then return false end
    local c = plr.Character
    if not c then return false end
    local h = c:FindFirstChildOfClass("Humanoid")
    local r = c:FindFirstChild("HumanoidRootPart")
    return h ~= nil and h.Health > 0 and r ~= nil
end

function BQ.pick()
    local root = U.hrp()
    if not root then return nil end

    if S.LockName then
        local locked = Players:FindFirstChild(S.LockName)
        if BQ.valid(locked) and FR.enemy(locked) then return locked end
        S.LockName = nil
    end

    local best, bestD = nil, nil
    local p = root.Position
    local list = Players:GetPlayers()

    for i = 1, #list do
        local plr = list[i]
        if BQ.valid(plr) and FR.enemy(plr) then
            local b = BQ.of(plr)
            local pass = true
            if S.MinBounty > 0 then
                pass = (b ~= nil and b >= S.MinBounty)
            end
            if pass then
                local r = U.rootOf(plr.Character)
                local d = r and (p - r.Position).Magnitude or 999999
                if not bestD or d < bestD then
                    best, bestD = plr, d
                end
            end
        end
    end
    return best
end

--==================== HAKI ====================
local HK = {}

HK.BUSO_NAMES = {"Buso", "Haki", "BusoActive", "BusoOn", "Hardening"}
HK.KEN_NAMES  = {"Ken", "Observation", "KenActive", "KenOn", "ObservationHaki", "HakiObservation"}
HK.RACE_CALLS = {"RaceV3", "RaceV4", "Race", "AwakenRace", "RaceAbility", "UseRace", "RaceSkill", "ActivateRace"}

local function attrTrue(plr, key)
    local ok, v = pcall(function() return plr:GetAttribute(key) end)
    return ok and v == true
end

function HK.busoOn()
    local c = LP.Character
    if c and U.hasChildAny(c, HK.BUSO_NAMES) then return true end
    if attrTrue(LP, "Buso") then return true end
    return false
end

function HK.kenOn()
    local c = LP.Character
    if c and U.hasChildAny(c, HK.KEN_NAMES) then return true end
    if attrTrue(LP, "Ken") or attrTrue(LP, "Observation") then return true end
    return false
end

-- bắn Buso: CommE "Buso" là tên chuẩn của Blox Fruits
function HK.fireBuso()
    return U.fireMulti({"Buso", "Haki", "BusoActive"})
end

function HK.fireKen()
    return U.fireMulti({"Ken", "Observation", "KenHaki"})
end

function HK.stepBuso()
    if not S.AutoBuso then return end
    if HK.busoOn() then return end
    local now = CMB.vt
    if now - Hitch.buso < (tonumber(S.BusoDelay) or 1.2) then return end
    Hitch.buso = now
    if HK.fireBuso() then
        U.log("Buso -> đã gửi")
    end
end

function HK.stepKen()
    if not S.AutoKen then return end
    if HK.kenOn() then return end
    local now = CMB.vt
    if now - Hitch.ken < (tonumber(S.KenDelay) or 1.2) then return end
    Hitch.ken = now
    if HK.fireKen() then
        U.log("Ken (Haki Quan sát) -> đã gửi")
    end
end

-- Race V3 / V4: thử remote, sau đó thử phím
function HK.stepRace()
    if not S.AutoRace then return end
    local now = CMB.vt
    if now - Hitch.race < (tonumber(S.RaceDelay) or 3) then return end
    Hitch.race = now

    local sent = U.fireMulti(HK.RACE_CALLS)
    local k = tostring(S.RaceKey or ""):upper()
    if k ~= "" and Enum.KeyCode[k] then
        U.press(k)
        sent = true
    end
    if sent then U.log("Race V3/V4 -> đã gửi (" .. k .. ")") end
end

function HK.statusText()
    local b = HK.busoOn() and "ON" or "OFF"
    local k = HK.kenOn() and "ON" or "OFF"
    return "Buso:" .. b .. " · Ken:" .. k
end

--==================== TASK: FARM / BOUNTY / AURA ====================
local T = {}
T.farmTarget = nil
T.bountyTarget = nil
T.wasHunting = false
T.savedCF = nil
-- [FIX v2.4] trạng thái lifecycle của bounty
T.targetSince  = 0      -- lúc chọn target (để giới hạn thời gian)
T.sticky       = nil    -- {plr = Player, until = thời điểm hết sticky}
T.dodgeUntil   = 0      -- đang né tới lúc này
T.dodgeCD      = -999   -- lần né trước
T.returnAt     = nil    -- hẹn quay về sau kill
T.killWait     = 0      -- chờ 0.5s sau kill
T.ambushAt     = -999   -- throttle quét phục kích
T.killed       = 0      -- tổng số kill
-- [FIX v2.5] chống giật + fle e
T.tpPos        = nil    -- vị trí target lúc TP gần nhất
T.tpAt         = -999   -- thời điểm TP gần nhất
T.fleeing      = false  -- đang bỏ chạy
T.fleeUntil    = 0
T.fleeNext     = -999

function T.farmStep()
    local root = U.hrp()
    if not root then return end
    local now = CMB.vt
    -- [FIX v2.5] yếu máu thì chạy, không farm
    if T.fleeCheck(now) then return end

    local t = T.farmTarget
    if not (t and t.Parent and U.alive(t)) then
        T.farmTarget = EN.nearest(S.FarmRange) or EN.nearest(nil)
        t = T.farmTarget
    end
    if not t then return end

    local tr = t:FindFirstChild("HumanoidRootPart")
    if not tr then return end

    local d = U.flat(root.Position, tr.Position)

    if d > 6 then
        if not CMB.engage(tr) then return end
    elseif d > 0.1 then
        CMB.faceTo(tr.Position)
    end

    CMB.attack()
end

-- [FIX v2.4] HP của 1 player (nil nếu không đọc được)
local function healthOf(plr)
    local c = plr and plr.Character
    if not c then return nil, nil end
    local h = c:FindFirstChildOfClass("Humanoid")
    if not h then return nil, nil end
    return h.Health, h.MaxHealth
end

-- [FIX v2.4] xoá target + nhả sticky (dùng cho chết / out game / nút bấm)
function T.clearTarget(reason)
    if T.bountyTarget and reason then
        U.log("bỏ target (" .. tostring(reason) .. "): " .. tostring(T.bountyTarget.Name))
    end
    T.bountyTarget = nil
    T.sticky = nil
    T.targetSince = 0
    T.wasHunting = false
end

-- [FIX v2.4] chọn target: sticky 5s + ưu tiên người yếu máu + lọc phe/bounty
function T.pickTarget()
    local now = CMB.vt
    local root = U.hrp()
    if not root then return nil end
    local myPos = root.Position

    -- 1) Sticky: giữ target cũ nếu còn sống, còn hạn, còn trong 600 studs
    if S.StickyTarget and T.sticky then
        local sp = T.sticky.plr
        local okAlive = BQ.valid(sp) and FR.enemy(sp)
        local r = okAlive and U.rootOf(sp.Character) or nil
        local dist = r and (myPos - r.Position).Magnitude or nil
        if okAlive and dist and dist <= (tonumber(S.StickyRange) or 600) and now <= T.sticky.exp then
            return sp
        end
        T.sticky = nil
    end

    -- 2) chọn mới: người < 30% HP được ưu tiên tuyệt đối
    local best, bestScore = nil, nil
    local list = Players:GetPlayers()
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP and BQ.valid(plr) and FR.enemy(plr) then
            local b = BQ.of(plr)
            local pass = true
            if S.OnlyBountyGt0 then pass = (b ~= nil and b > 0) end
            if pass and (tonumber(S.MinBounty) or 0) > 0 then
                pass = (b ~= nil and b >= S.MinBounty)
            end
            if pass then
                local r = U.rootOf(plr.Character)
                local hp, maxhp = healthOf(plr)
                local d = r and (myPos - r.Position).Magnitude or 999999
                local lowHp = 1
                if hp and maxhp and maxhp > 0 and (hp / maxhp) < 0.3 then lowHp = 0 end
                local score = lowHp * 100000 + d
                if not bestScore or score < bestScore then
                    best, bestScore = plr, score
                end
            end
        end
    end

    if best then
        T.sticky = {plr = best, exp = now + (tonumber(S.StickyTime) or 5)}
    end
    return best
end

-- [FIX v2.4] phục kích: player khác trong 60 studs (khác target hiện tại)
function T.findAmbush(current, now)
    if (tonumber(S.AmbushRange) or 0) <= 0 then return nil end
    if now - T.ambushAt < 0.3 then return nil end
    T.ambushAt = now
    local root = U.hrp()
    if not root then return nil end
    local list = Players:GetPlayers()
    local best, bestD = nil, nil
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP and plr ~= current and BQ.valid(plr) and FR.enemy(plr) then
            local r = U.rootOf(plr.Character)
            if r then
                local d = (root.Position - r.Position).Magnitude
                if d <= S.AmbushRange and (not bestD or d < bestD) then
                    best, bestD = plr, d
                end
            end
        end
    end
    return best
end

-- [FIX v2.4] Auto Dodge: HP thấp -> TP ngược hướng + Buso/Ken ngay
function T.dodgeCheck(now)
    if not S.AutoDodge then return false end
    if now < T.dodgeUntil then return true end        -- đang trong 1.5s né
    local h = U.hum()
    local root = U.hrp()
    if not h or not root then return false end
    local maxhp = h.MaxHealth
    if not maxhp or maxhp <= 0 then return false end
    local pct = (h.Health / maxhp) * 100
    if pct > (tonumber(S.DodgeHp) or 30) then return false end
    if now - T.dodgeCD < 3 then return false end     -- chống spam né

    T.dodgeCD = now
    T.dodgeUntil = now + (tonumber(S.DodgeTime) or 1.5)

    -- vector ngược: từ kẻ địch gần nhất -> mình
    local e = T.nearestThreat(400)
    local away = Vector3.new(1, 0, 0)
    if e then
        local er = (e.Character and U.rootOf(e.Character)) or e:FindFirstChild("HumanoidRootPart")
        if er then
            local v = root.Position - er.Position
            if v.Magnitude > 0.1 then away = v.Unit end
        end
    end
    local pos = root.Position + away * (tonumber(S.DodgeDist) or 60) + Vector3.new(0, 10, 0)
    CMB.setPos(pos, true)   -- force: né khẩn cấp, bỏ qua token bucket

    -- bật Buso + Ken NGAY (không chờ delay)
    Hitch.buso = -999
    Hitch.ken = -999
    pcall(HK.stepBuso)
    pcall(HK.stepKen)
    U.log(("[DODGE] HP %d%% -> né khẩn cấp + Buso/Ken"):format(math.floor(pct)))
    return true
end

-- [FIX v2.5] kẻ địch gần nhất (player + NPC) dùng cho flee/dodge
function T.nearestThreat(maxRange)
    local root = U.hrp()
    if not root then return nil end
    local p = root.Position
    local best, bestD = nil, nil
    local list = Players:GetPlayers()
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP and BQ.valid(plr) and FR.enemy(plr) then
            local r = U.rootOf(plr.Character)
            if r then
                local d = (p - r.Position).Magnitude
                if (not maxRange or d <= maxRange) and (not bestD or d < bestD) then
                    best, bestD = plr, d
                end
            end
        end
    end
    local e = EN.nearest(maxRange)
    if e then
        local r = e:FindFirstChild("HumanoidRootPart")
        if r then
            local d = (p - r.Position).Magnitude
            if not bestD or d < bestD then best, bestD = e, d end
        end
    end
    return best, bestD
end

-- [FIX v2.5] HP thấp -> BỎ CHẠY (giữ bounty), hồi máu mới quay lại đánh
function T.fleeCheck(now)
    if not S.AutoFlee then return false end
    local h = U.hum()
    local root = U.hrp()
    if not h or not root or not h.MaxHealth or h.MaxHealth <= 0 then return false end
    local pct = (h.Health / h.MaxHealth) * 100

    if not T.fleeing then
        if pct > (tonumber(S.FleeHp) or 30) then return false end
        T.fleeing = true
        T.fleeUntil = now + (tonumber(S.FleeTime) or 6)
        T.fleeNext = -999
        Hitch.buso = -999
        Hitch.ken = -999
        pcall(HK.stepBuso)
        pcall(HK.stepKen)
        U.log(("[FLEE] HP %d%% -> chạy trốn (giữ bounty)"):format(math.floor(pct)))
    else
        if pct >= (tonumber(S.FleeExit) or 45) then
            T.fleeing = false
            U.log("[FLEE] hồi máu -> quay lại đánh")
            return false
        end
    end

    if now - (T.fleeNext or -999) >= 0.4 then
        T.fleeNext = now
        local e = T.nearestThreat(400)
        local away = Vector3.new(1, 0, 0)
        if e then
            local er = U.rootOf(e.Character) or (e:FindFirstChild("HumanoidRootPart"))
            if er then
                local v = root.Position - er.Position
                if v.Magnitude > 0.1 then away = v.Unit end
            end
        end
        local pos = root.Position + away * (tonumber(S.FleeDist) or 45) + Vector3.new(0, 6, 0)
        CMB.setCF(CFrame.new(pos), true)
    end
    return true
end

-- [FIX v2.5] TP thông minh: chỉ dịch khi thật sự xa, tránh ghi CFrame liên tục
function T.engageSmart(tr, now)
    if not tr then return false end
    local root = U.hrp()
    if not root then return false end
    local d = (root.Position - tr.Position).Magnitude
    if d <= (tonumber(S.HoldDistance) or 10) then return false end
    if T.tpPos and (T.tpPos - tr.Position).Magnitude < 6
        and (now - (T.tpAt or -999)) < 0.8 then
        return false
    end
    T.tpPos = tr.Position
    T.tpAt = now
    return CMB.engage(tr)
end

function T.bountyStep()
    local root = U.hrp()
    if not root then return end
    local now = CMB.vt

    -- [FIX v2.5] yếu máu -> chạy trước, sau đó mới tới né
    if T.fleeCheck(now) then return end
    if T.dodgeCheck(now) then return end

    local t = T.bountyTarget

    -- [FIX v2.4] lifecycle: chết / out game / mất hợp lệ -> clear + log
    if t then
        local hp = healthOf(t)
        -- [FIX v2.4] out game = không còn Parent, hoặc không còn là Player trong Players
        local outGame = (not t.Parent)
            or (t.Parent ~= Players and Players:FindFirstChild(t.Name) ~= t)
        if outGame then
            U.log("target out game: " .. tostring(t.Name))
            T.returnAt = now + (tonumber(S.ReturnDelay) or 3)
            T.killWait = now + (tonumber(S.KillWait) or 0.5)
            T.clearTarget(nil)
        elseif hp ~= nil and hp <= 0 then
            local b = BQ.of(t) or 0
            T.killed = (T.killed or 0) + 1
            U.log("✔ Kill " .. tostring(t.Name) .. " (+" .. tostring(b) .. ")")
            T.returnAt = now + (tonumber(S.ReturnDelay) or 3)
            T.killWait = now + (tonumber(S.KillWait) or 0.5)
            T.clearTarget(nil)
        elseif not FR.enemy(t) then
            T.clearTarget("khác phe")
        elseif not BQ.valid(t) then
            T.clearTarget("mất dấu")
        end
    end

    -- [FIX v2.4] chờ 0.5s sau kill rồi mới chọn target mới, KHÔNG TP lung tung
    if not T.bountyTarget and now < (T.killWait or -999) then return end

    -- [FIX v2.4] quay về CHỈ sau kill + đứng yên ReturnDelay giây
    if T.returnAt and not T.bountyTarget and now >= T.returnAt then
        T.returnAt = nil
        if S.ReturnAfter and T.savedCF then
            CMB.setCF(T.savedCF, true)
            U.log("quay về vị trí đã lưu (sau kill)")
        end
        return
    end

    -- chọn target nếu chưa có
    if not T.bountyTarget then
        local picked = T.pickTarget()
        T.bountyTarget = picked
        T.targetSince = now
        if not picked then return end
        U.log("target mới: " .. picked.Name .. " [" .. FR.label(FR.of(picked)) .. "]")
    end

    local cur = T.bountyTarget

    -- [FIX v2.4] giới hạn thời gian 1 target (0 = không giới hạn)
    local limit = tonumber(S.MaxTargetTime) or 0
    if limit > 0 and (now - T.targetSince) > limit then
        T.clearTarget("quá " .. tostring(limit) .. "s")
        return
    end

    -- [FIX v2.4] bị phục kích -> đổi sang thằng đang bắn mình
    local amb = T.findAmbush(cur, now)
    if amb then
        U.log("bị phục kích -> đổi target: " .. amb.Name)
        T.bountyTarget = amb
        T.sticky = {plr = amb, exp = now + (tonumber(S.StickyTime) or 5)}
        T.targetSince = now
        cur = amb
    end

    if not (BQ.valid(cur) and FR.enemy(cur)) then return end
    T.wasHunting = true

    local tr = U.rootOf(cur.Character)
    if not tr then return end
    local d = U.flat(root.Position, tr.Position)

    if S.BountyFollow and d > (tonumber(S.HoldDistance) or 10) then
        T.engageSmart(tr, now)
        return
    elseif d > 0.1 then
        CMB.faceTo(tr.Position)
    end

    CMB.attack()
end

function T.auraStep()
    local root = U.hrp()
    if not root then return end
    local best, bestD = nil, nil
    local p = root.Position
    for i = 1, #EN.list do
        local m = EN.list[i]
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
            CMB.faceTo(r.Position)
            CMB.attack()
        end
    end
end

--==================== TASK: COLLECT / CHEST ====================
local CO = {}
CO.DROP_NAMES = U.DROP_NAMES
CO.chestList = {}
CO.scanning = false
CO.nextScan = 0      -- [FIX v2.5] cooldown quét rương

function CO.collectStep()
    -- [FIX v2.5] dùng danh sách drop đã theo dõi, không quét Workspace
    WATCH.compact()
    local root = U.hrp()
    if not root then return end
    local myPos = root.Position
    local drops = WATCH.drops
    for i = 1, #drops do
        local v = drops[i]
        if v and v.Parent and v:IsA("BasePart") then
            if (myPos - v.Position).Magnitude < 4000 then
                CMB.setPos(v.Position)
                return
            end
        end
    end
end

function CO.startChestScan()
    if CO.scanning then return end
    CO.scanning = true

    task.spawn(function()
        local acc = {}
        local root = U.hrp()
        if not root then
            CO.scanning = false
            return
        end
        local myPos = root.Position
        local count = 0

        local ok = pcall(function()
            for _, d in pairs(WS:GetDescendants()) do
                if not Running then break end
                count = count + 1
                if count % 800 == 0 then task.wait() end
                if d:IsA("BasePart") then
                    local n = d.Name
                    if n == "Chest" or n == "Chest1" or n == "Chest2" or n == "Chest3" then
                        if (myPos - d.Position).Magnitude < 6000 then
                            acc[#acc + 1] = d
                        end
                    end
                end
            end
        end)

        if ok then
            table.sort(acc, function(a, b)
                local da = (myPos - a.Position).Magnitude
                local db = (myPos - b.Position).Magnitude
                return da < db
            end)
        end
        CO.chestList = acc
        CO.scanning = false
        -- [FIX v2.5] không có rương -> chờ 5s mới quét lại (chống khựng)
        if #acc == 0 then
            CO.nextScan = CMB.vt + 5
        else
            CO.nextScan = 0
        end
    end)
end

function CO.chestStep()
    if #CO.chestList == 0 then return end
    for i = 1, #CO.chestList do
        local c = CO.chestList[i]
        if c and c.Parent then
            CMB.setPos(c.Position)
            return
        end
    end
    CO.chestList = {}
end

--==================== TASK: ESP / MOVE / STATS ====================
local MISC = {}
MISC.esp = {}
MISC.lastSpeed = -1
MISC.lastJump = -1

-- [FIX v2.5] ESP 2 lớp: Highlight + BillboardGui (tên/khoảng cách/phe + thanh máu)
-- Mỗi nhân vật bọc pcall riêng: 1 người lỗi KHÔNG làm chết cả ESP (lỗi cũ).
MISC.esp = {}
MISC.npcEsp = {}
MISC.espWarn = -999

function MISC.makeEsp(model, label, color)
    local rec = {model = model}

    local ok, err = pcall(function()
        local hl = Instance.new("Highlight")
        hl.Name = "HQ_ESP"
        hl.FillTransparency = 0.62
        hl.OutlineTransparency = 0.1
        hl.FillColor = color
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        pcall(function() hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop end)
        hl.Adornee = model
        hl.Parent = model
        rec.hl = hl

        local gui = Instance.new("BillboardGui")
        gui.Name = "HQ_ESP_GUI"
        gui.Size = UDim2.new(0, 150, 0, 30)
        gui.StudsOffset = Vector3.new(0, 3.4, 0)
        gui.AlwaysOnTop = true
        gui.MaxDistance = tonumber(S.EspRange) or 2500
        gui.Parent = model
        rec.gui = gui

        local txt = Instance.new("TextLabel")
        txt.BackgroundTransparency = 1
        txt.Size = UDim2.new(1, 0, 0, 16)
        txt.Font = Enum.Font.GothamBold
        txt.TextSize = 12
        txt.TextColor3 = color
        txt.TextStrokeTransparency = 0.35
        txt.Text = label
        txt.Parent = gui
        rec.txt = txt

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(1, 0, 0, 5)
        bar.Position = UDim2.new(0, 0, 0, 18)
        bar.BackgroundColor3 = Color3.fromRGB(50, 50, 58)
        bar.BorderSizePixel = 0
        bar.Parent = gui
        rec.bar = bar

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(1, 0, 1, 0)
        fill.BackgroundColor3 = Color3.fromRGB(80, 220, 120)
        fill.BorderSizePixel = 0
        fill.Parent = bar
        rec.fill = fill
    end)

    if not ok then
        local now = os.clock()
        if now - MISC.espWarn > 3 then
            MISC.espWarn = now
            U.log("ESP attach lỗi: " .. tostring(err))
        end
        return nil
    end
    return rec
end

function MISC.dropEsp(p)
    local rec = MISC.esp[p]
    if rec then
        if rec.hl then pcall(function() rec.hl:Destroy() end) end
        if rec.gui then pcall(function() rec.gui:Destroy() end) end
    end
    MISC.esp[p] = nil
    FR.cache[p] = nil
end

function MISC.clearEsp()
    local keys = {}
    for p in pairs(MISC.esp) do keys[#keys + 1] = p end
    for i = 1, #keys do MISC.dropEsp(keys[i]) end
    keys = {}
    for m in pairs(MISC.npcEsp) do keys[#keys + 1] = m end
    for i = 1, #keys do
        local rec = MISC.npcEsp[keys[i]]
        if rec then
            if rec.hl then pcall(function() rec.hl:Destroy() end) end
            if rec.gui then pcall(function() rec.gui:Destroy() end) end
        end
        MISC.npcEsp[keys[i]] = nil
    end
end

-- [FIX v2.5] ESP người chơi
function MISC.espStep()
    local list = Players:GetPlayers()
    local myRoot = U.hrp()
    local myPos = myRoot and myRoot.Position or nil

    for i = 1, #list do
        local p = list[i]
        if p ~= LP then
            local rec = MISC.esp[p]
            local ch = p.Character

            if not ch or not ch.Parent then
                if rec then MISC.dropEsp(p) end
            else
                local okP, errP = pcall(function()
                    -- tag mất / hỏng / nhân vật mới -> tạo lại
                    if not rec or not rec.hl or not rec.hl.Parent or rec.model ~= ch then
                        if rec then MISC.dropEsp(p) end
                        rec = MISC.makeEsp(ch, p.Name, Color3.fromRGB(255, 255, 255))
                        MISC.esp[p] = rec
                    end
                    if not rec then return end

                    local enemy = FR.enemy(p)
                    local col = enemy and Color3.fromRGB(255, 70, 70) or Color3.fromRGB(90, 180, 255)
                    rec.hl.FillColor = col
                    rec.txt.TextColor3 = col

                    local r = U.rootOf(ch)
                    if S.EspNames then
                        local txt = p.Name
                        if r and myPos then
                            txt = txt .. "  [" .. tostring(math.floor((myPos - r.Position).Magnitude)) .. "m]"
                        end
                        txt = txt .. "  " .. FR.label(FR.of(p))
                        rec.txt.Text = txt
                    else
                        rec.txt.Text = ""
                    end

                    if S.EspHpBar then
                        local h = ch:FindFirstChildOfClass("Humanoid")
                        if h and h.MaxHealth and h.MaxHealth > 0 then
                            local pct = math.clamp(h.Health / h.MaxHealth, 0, 1)
                            rec.fill.Size = UDim2.new(pct, 0, 1, 0)
                            rec.fill.BackgroundColor3 = (pct < 0.3)
                                and Color3.fromRGB(255, 80, 80)
                                or Color3.fromRGB(80, 220, 120)
                        end
                        rec.bar.Visible = true
                    else
                        rec.bar.Visible = false
                    end

                    rec.gui.MaxDistance = tonumber(S.EspRange) or 2500
                end)

                if not okP then
                    local now = os.clock()
                    if now - MISC.espWarn > 3 then
                        MISC.espWarn = now
                        U.log("ESP lỗi " .. tostring(p.Name) .. ": " .. tostring(errP))
                    end
                    MISC.dropEsp(p)
                end
            end
        end
    end
end

-- [FIX v2.5] ESP quái (NPC) — tuỳ chọn, cap 40 con gần nhất
function MISC.espNpcStep()
    local seen = {}
    local myRoot = U.hrp()
    local myPos = myRoot and myRoot.Position or nil
    local cap = 40

    for i = 1, #EN.list do
        if i > cap then break end
        local m = EN.list[i]
        if m and m.Parent then
            seen[m] = true
            local rec = MISC.npcEsp[m]
            if not rec or not rec.hl or not rec.hl.Parent then
                rec = MISC.makeEsp(m, "NPC", Color3.fromRGB(255, 190, 80))
                MISC.npcEsp[m] = rec
            end
            if rec then
                pcall(function()
                    local h = m:FindFirstChildOfClass("Humanoid")
                    local r = m:FindFirstChild("HumanoidRootPart")
                    rec.txt.Text = "NPC"
                    if S.EspNames and r and myPos then
                        rec.txt.Text = tostring(m.Name) .. "  ["
                            .. tostring(math.floor((myPos - r.Position).Magnitude)) .. "m]"
                    end
                    if S.EspHpBar and h and h.MaxHealth and h.MaxHealth > 0 then
                        local pct = math.clamp(h.Health / h.MaxHealth, 0, 1)
                        rec.fill.Size = UDim2.new(pct, 0, 1, 0)
                        rec.fill.BackgroundColor3 = (pct < 0.3)
                            and Color3.fromRGB(255, 80, 80)
                            or Color3.fromRGB(255, 190, 80)
                    end
                end)
            end
        end
    end

    local drop = {}
    for m in pairs(MISC.npcEsp) do
        if not seen[m] then drop[#drop + 1] = m end
    end
    for i = 1, #drop do
        local rec = MISC.npcEsp[drop[i]]
        if rec then
            if rec.hl then pcall(function() rec.hl:Destroy() end) end
            if rec.gui then pcall(function() rec.gui:Destroy() end) end
        end
        MISC.npcEsp[drop[i]] = nil
    end
end

function MISC.moveStep()
    local h = U.hum()
    if not h then return end
    if MISC.lastSpeed ~= S.Speed then
        MISC.lastSpeed = S.Speed
        pcall(function() h.WalkSpeed = S.Speed end)
    end
    if MISC.lastJump ~= S.JumpPower then
        MISC.lastJump = S.JumpPower
        pcall(function()
            h.UseJumpPower = true
            h.JumpPower = S.JumpPower
        end)
    end
end

function MISC.statsStep()
    if not S.AutoStats then return end
    U.invoke("AddPoint", S.StatName, 1)
end

function MISC.hop()
    local ok = pcall(function()
        local req = http_request or request or (syn and syn.request)
        if not req then return end
        local url = "https://games.roblox.com/v1/games/2753915549/servers/Public?limit=100"
        local res = req({Url = url, Method = "GET"})
        if not res or not res.Body then return end
        local data = HttpService:JSONDecode(res.Body)
        for _, sv in ipairs(data.data or {}) do
            if sv.playing < sv.maxPlayers and sv.id ~= game.JobId then
                TeleportService:TeleportToPlaceInstance(game.PlaceId, sv.id, LP)
                return
            end
        end
    end)
    if not ok then U.log("Hop server lỗi (http_request?)") end
    return ok
end

U.addConn(LP.Idled:Connect(function()
    if not S.AntiAfk then return end
    pcall(function()
        VU:CaptureController()
        VU:ClickButton2(Vector2.new(0, 0))
    end)
end))

--==================== AIMBOT ====================
local AIM = {}
AIM.target   = nil
AIM.skillIdx = 0
AIM.lastSkill = -999
AIM.rightDown = false
AIM.holdUntil = 0
AIM.camLocked = false
AIM.savedCamType = nil
AIM.lastFace = -999
AIM.magicHooked = false
AIM.hookSeen = 0          -- [FIX v2.4] đếm số lần hook bẻ được tham số
AIM.pending = nil         -- [FIX v2.4] chờ kiểm tra "skill có phát không"
AIM.pressWarn = -999      -- [FIX v2.5] throttle log bấm phím thất bại
AIM.nextSkill = -999      -- [FIX v2.4] nhịp combo

AIM.SKILL_KEYS = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V}
AIM.COMBO = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F}
AIM.SKILL_SET = {
    [Enum.KeyCode.Z] = true, [Enum.KeyCode.X] = true,
    [Enum.KeyCode.C] = true, [Enum.KeyCode.V] = true,
    [Enum.KeyCode.F] = true,
}

function AIM.cam()
    return WS.CurrentCamera
end

function AIM.modelOf(t)
    if not t then return nil end
    local ok, tp = pcall(function() return typeof(t) end)
    if not ok then return nil end
    if tp == "Instance" then
        if t:IsA("Player") then
            local c = t.Character
            if c and c.Parent and U.alive(c) then return c end
            return nil
        end
        if t:IsA("Model") and t.Parent and U.alive(t) then return t end
    end
    return nil
end

function AIM.partOf(model)
    if not model then return nil end
    local want = tostring(S.AimPart or "Head")
    local p = model:FindFirstChild(want)
    if p and p:IsA("BasePart") then return p end
    local fallback = {"Head", "UpperTorso", "Torso", "HumanoidRootPart", "LowerTorso"}
    for i = 1, #fallback do
        local c = model:FindFirstChild(fallback[i])
        if c and c:IsA("BasePart") then return c end
    end
    return nil
end

function AIM.predict(part)
    if not part then return nil end
    local p = part.Position
    if S.AimPred then
        local ok, v = pcall(function() return part.AssemblyLinearVelocity end)
        if ok and v and v.Magnitude > 1 then
            p = p + v * 0.12
        end
    end
    return p
end

-- FOV theo pixel màn hình (chuẩn hơn dot product)
function AIM.inFov(pos)
    if not S.AimFov or S.AimFov <= 0 then return true end
    local c = AIM.cam()
    if not c then return true end
    local sp, onScreen = c:WorldToViewportPoint(pos)
    if not onScreen then return false end
    local vp = c.ViewportSize
    local cx, cy = vp.X * 0.5, vp.Y * 0.5
    local dx, dy = sp.X - cx, sp.Y - cy
    local dist = math.sqrt(dx * dx + dy * dy)
    local radius = (vp.Y * 0.5) * (math.clamp(S.AimFov, 0, 360) / 90)
    return dist <= radius
end

function AIM.pick()
    local root = U.hrp()
    if not root then
        AIM.target = nil
        return
    end
    local myPos = root.Position

    -- 1) người đang khoá ở tab PLAYERS
    if S.LockName then
        local locked = Players:FindFirstChild(S.LockName)
        if AIM.modelOf(locked) then
            AIM.target = locked
            return
        end
        S.LockName = nil
    end

    -- 2) mục tiêu bounty đang bám (đã lọc phe)
    if BQ.valid(T.bountyTarget) and FR.enemy(T.bountyTarget) then
        AIM.target = T.bountyTarget
        return
    end

    local best, bestD = nil, nil

    local function consider(cand, model)
        local part = AIM.partOf(model)
        if not part then return end
        local p = AIM.predict(part)
        if not p then return end
        if (myPos - p).Magnitude > (tonumber(S.AimRange) or 400) then return end
        if not AIM.inFov(p) then return end
        local d = (myPos - p).Magnitude
        local bias = 0
        local ok, isPlayer = pcall(function() return cand:IsA("Player") end)
        if ok and isPlayer and S.AimPreferPlayer then bias = -1000 end
        local score = d + bias
        if not bestD or score < bestD then
            best, bestD = cand, score
        end
    end

    -- 3) người chơi (lọc phe nếu bật)
    local list = Players:GetPlayers()
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP then
            local pass = true
            if S.AimOnlyEnemy then pass = FR.enemy(plr) end
            if pass then
                local m = AIM.modelOf(plr)
                if m then consider(plr, m) end
            end
        end
    end

    -- 4) không có người thì lấy quái
    if not best then
        for i = 1, #EN.list do
            local m = EN.list[i]
            if m and m.Parent then consider(m, m) end
        end
    end

    AIM.target = best
end

-- CameraType.Scriptable: đây là chỗ bản cũ fail (camera mặc định ghi đè mỗi frame)
function AIM.lockCam(on)
    local c = AIM.cam()
    if not c then return end
    if on then
        if not AIM.camLocked then
            pcall(function()
                AIM.savedCamType = c.CameraType
                c.CameraType = Enum.CameraType.Scriptable
            end)
            AIM.camLocked = true
        end
    else
        if AIM.camLocked then
            local back = AIM.savedCamType or Enum.CameraType.Custom
            if back == Enum.CameraType.Scriptable then back = Enum.CameraType.Custom end
            pcall(function() c.CameraType = back end)
            AIM.camLocked = false
            AIM.savedCamType = nil
        end
    end
end

function AIM.look(part, hard)
    local c = AIM.cam()
    if not c or not part then return end
    local p = AIM.predict(part)
    if not p then return end
    local goal = CFrame.new(c.CFrame.Position, p)
    local k = 1
    if not hard then
        k = math.clamp(tonumber(S.AimSmooth) or 0.45, 0.05, 1)
    end
    if k >= 0.99 then
        c.CFrame = goal
    else
        c.CFrame = c.CFrame:Lerp(goal, k)
    end
end

function AIM.face(part)
    local root = U.hrp()
    if not root or not part then return end
    local p = AIM.predict(part)
    if not p then return end
    local dx, dz = p.X - root.Position.X, p.Z - root.Position.Z
    if (dx * dx + dz * dz) < 0.09 then return end
    local look = Vector3.new(root.Position.X + dx, root.Position.Y, root.Position.Z + dz)
    root.CFrame = CFrame.lookAt(root.Position, look)
end

-- aim ngay 1 phát + mở "cửa sổ aim" cho SkillAim
function AIM.aimAt(part, window, hard)
    if not part then return false end
    AIM.lockCam(true)
    AIM.look(part, hard)
    AIM.face(part)
    if window and window > 0 then
        AIM.holdUntil = math.max(AIM.holdUntil, CMB.vt + window)
    end
    return true
end

function AIM.active()
    if not (S.AimBot or S.SkillAim) then return false end
    if S.AimHold and not AIM.rightDown then return false end
    return true
end

-- [FIX v2.5] cache part của target: không FindFirstChild mỗi frame
AIM.cacheTarget = nil
AIM.cachePart = nil
AIM.cacheAt = -999

function AIM.currentPart()
    local now = CMB.vt
    local p = AIM.cachePart
    if AIM.target ~= AIM.cacheTarget or now - AIM.cacheAt > 0.2 or not p or not p.Parent then
        AIM.cacheTarget = AIM.target
        AIM.cacheAt = now
        local m = AIM.modelOf(AIM.target)
        AIM.cachePart = m and AIM.partOf(m) or nil
    end
    return AIM.cachePart
end

function AIM.render()
    if not Running then return end

    local wantCam = false
    if S.AimBot and AIM.active() then wantCam = true end
    if CMB.vt < AIM.holdUntil then wantCam = true end

    local part = AIM.currentPart()

    if wantCam and part then
        AIM.lockCam(true)
        AIM.look(part)
        -- xoay nhân vật theo mục tiêu 10Hz (giúp đánh tay / kiếm trúng hơn)
        if CMB.vt - (AIM.lastFace or -999) >= (1 / (tonumber(S.FaceRate) or 6)) then
            AIM.lastFace = CMB.vt
            AIM.face(part)
        end
    else
        AIM.lockCam(false)
    end
end

--==================== SKILL ====================
function AIM.equipFruit()
    local c = LP.Character
    if not c then return false end
    local holding = c:FindFirstChildOfClass("Tool")
    if holding and holding.Name == "Blox Fruit" then return true end
    local h = U.hum()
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

-- [FIX v2.4] bấm chiêu đúng 4 bước: pick -> snap camera -> giữ aim -> press
function AIM.skillReady(kc)
    -- B1: chọn target (ưu tiên player khác phe, yếu máu)
    AIM.pick()
    local m = AIM.modelOf(AIM.target)
    local part = m and AIM.partOf(m) or nil
    local root = U.hrp()
    if not part or not root then
        U.log("no target")
        return false
    end
    local dist = (root.Position - part.Position).Magnitude
    if dist > (tonumber(S.SkillRange) or 60) then
        U.log("no target (ngoài tầm chiêu " .. tostring(math.floor(dist)) .. " studs)")
        return false
    end

    -- [FIX v2.4] TP vào trước khi bắn nếu quá 12 studs
    if S.SkillTPBefore and dist > 12 then
        CMB.engage(part, true)
    end

    -- B2 + B3: snap cứng camera + mặt, giữ trong AimWindow
    if S.SkillMode ~= "Magic" then
        AIM.lockCam(true)
        AIM.look(part, true)
        AIM.face(part)
        AIM.holdUntil = math.max(AIM.holdUntil, CMB.vt + (tonumber(S.AimWindow) or 0.55))
    end

    -- B4: bấm phím SAU khi camera đã lock (lock là đồng bộ)
    local seen = AIM.hookSeen
    local pressed = false
    pcall(function() pressed = U.press(kc) end)

    -- [FIX v2.5] executor không có keypress/VIM -> báo 1 lần, không spam check
    if not pressed then
        local now = CMB.vt
        if now - (AIM.pressWarn or -999) > 3 then
            AIM.pressWarn = now
            U.log("không bấm được phím (thiếu keypress/VirtualInputManager)")
        end
        return false
    end

    -- [FIX v2.4] Skill Lock Check: kiểm ở nhịp aim, không dùng task.delay
    if S.SkillLockCheck and S.SkillMode ~= "Camera" then
        AIM.pending = {
            seen = seen,
            at = CMB.vt,
            key = tostring(kc and kc.Name or kc),
        }
    end
    return true
end

-- [FIX v2.4] kiểm tra sau 0.18s xem remote có phát không
function AIM.checkSkill()
    local p = AIM.pending
    if not p then return end
    if CMB.vt - p.at < 0.18 then return end
    AIM.pending = nil
    if AIM.hookSeen == p.seen then
        U.log("skill không phát (" .. tostring(p.key) .. ")")
    end
end

function AIM.skillStep()
    if not S.AutoSkill then return end
    -- [FIX v2.5] đang bỏ chạy thì không lao vào đánh
    if T.fleeing then return end
    local now = CMB.vt
    if now < AIM.nextSkill then return end
    AIM.nextSkill = now + (tonumber(S.SkillDelay) or 0.35)
    if S.AutoEquipFruit then pcall(AIM.equipFruit) end
    AIM.skillIdx = (AIM.skillIdx or 0) % #AIM.COMBO + 1
    AIM.skillReady(AIM.COMBO[AIM.skillIdx])
    -- [FIX v2.5] vừa chiêu vừa đánh tay
    if S.SkillWithMelee then pcall(CMB.attack) end
end

--==================== MAGIC BULLET ====================
-- [FIX v2.4] chỉ bẻ khi mode cho phép
function AIM.magicOn()
    return S.SkillAim and S.MagicBullet
        and (S.SkillMode == "Magic" or S.SkillMode == "Both")
end

-- [FIX v2.4] bẻ 1 tham số: Vector3 / CFrame / bảng 1 cấp
function AIM.rewrite(v, aimPos, rootPos)
    local tp = typeof(v)

    if tp == "Vector3" then
        local d = (v - rootPos).Magnitude
        if d >= 2 and d <= 200 then return aimPos, true end
        return v, false
    end

    if tp == "CFrame" then
        local ok, lv = pcall(function() return v.LookVector end)
        if ok and lv then
            local dir = aimPos - rootPos
            if dir.Magnitude > 0.1 and lv:Dot(dir.Unit) > 0.6 then
                local c = AIM.cam()
                local camPos = (c and c.CFrame.Position) or rootPos
                return CFrame.lookAt(camPos, aimPos), true
            end
        end
        return v, false
    end

    if type(v) == "table" then
        local hit = false
        pcall(function()
            for k, sub in pairs(v) do
                if typeof(sub) == "Vector3" then
                    local d = (sub - rootPos).Magnitude
                    if d >= 2 and d <= 200 then
                        v[k] = aimPos
                        hit = true
                    end
                end
            end
        end)
        return v, hit
    end

    return v, false
end

function AIM.installMagic()
    if AIM.magicHooked then return true end
    if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
        U.log("Executor không hỗ trợ hookmetamethod (Magic Bullet tắt)")
        return false
    end

    local BLOCK = {"teleport", "tween", "cframe", "join", "placeid", "move", "reset"}
    local REMOTE_ROOT = RS:FindFirstChild("Remotes")

    -- [FIX v2.4] chỉ nhận remote của Blox Fruits (CommE hoặc nằm trong Remotes)
    local function isBFRemote(inst)
        if not inst then return false end
        if CommE and inst == CommE then return true end
        local ok, parent = pcall(function() return inst.Parent end)
        if ok and REMOTE_ROOT and parent == REMOTE_ROOT then return true end
        return false
    end

    local ok = pcall(function()
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            if method ~= "FireServer" or not Running then
                return oldNamecall(self, ...)
            end

            local okName, rname = pcall(function() return self.Name end)
            local rl = (okName and rname) and string.lower(tostring(rname)) or ""

            -- [FIX v2.4] Anti Reset: chặn remote reset nhân vật
            if S.AntiReset and string.find(rl, "reset", 1, true) then
                U.log("[ANTI RESET] chặn remote " .. tostring(rname))
                return nil
            end

            if not AIM.magicOn() then return oldNamecall(self, ...) end
            if not isBFRemote(self) then return oldNamecall(self, ...) end
            for i = 1, #BLOCK do
                if string.find(rl, BLOCK[i], 1, true) then
                    return oldNamecall(self, ...)
                end
            end

            -- [FIX v2.5] remote skill đã phát (dù không có tham số để bẻ)
            AIM.hookSeen = AIM.hookSeen + 1

            local m = AIM.modelOf(AIM.target)
            local part = m and AIM.partOf(m) or nil
            local root = U.hrp()
            if not part or not root then return oldNamecall(self, ...) end

            local aimPos = AIM.predict(part)
            if not aimPos then return oldNamecall(self, ...) end
            local rootPos = root.Position

            local args = table.pack(...)
            local changed = false
            for i = 1, args.n do
                local nv, hit = AIM.rewrite(args[i], aimPos, rootPos)
                if hit then
                    args[i] = nv
                    changed = true
                end
            end

            if changed then
                return oldNamecall(self, table.unpack(args, 1, args.n))
            end
            return oldNamecall(self, ...)
        end)
    end)

    AIM.magicHooked = ok
    if not ok then U.log("Magic Bullet hook lỗi") end
    return ok
end

if S.MagicBullet then pcall(AIM.installMagic) end

--==================== RENDER STEP ====================
if RunService.BindToRenderStep then
    pcall(function()
        RunService:BindToRenderStep("HQ_AIM", Enum.RenderPriority.Camera.Value + 1, AIM.render)
    end)
end

--==================== INPUT ====================
U.addConn(UIS.InputBegan:Connect(function(input, gpe)
    if gpe then return end

    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        AIM.rightDown = true
        return
    end

    if AIM.SKILL_SET[input.KeyCode] and S.SkillAim then
        AIM.pick()
        local m = AIM.modelOf(AIM.target)
        local part = m and AIM.partOf(m) or nil
        local root = U.hrp()
        if part then
            -- [FIX v2.4] snap camera + mặt NGAY trước khi chiêu bay
            if S.SkillMode ~= "Magic" then
                AIM.aimAt(part, (tonumber(S.AimWindow) or 0.55), true)
            end
            -- [FIX v2.4] tuỳ chọn áp sát trước khi bắn
            if S.SkillTPBefore and root and (root.Position - part.Position).Magnitude > 12 then
                CMB.engage(part, true)
            end
        else
            U.log("no target (phím chiêu)")
        end
    end
end))

U.addConn(UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        AIM.rightDown = false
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
local BLUE   = Color3.fromRGB(80, 175, 255)

local UI = {}
UI.pages = {}
UI.tabs = {}
UI.refreshDirty = false
UI.W, UI.H = 486, 416

-- [FIX v2.4] khai báo sớm để selectTab dùng được (tránh biến thành global)
local PF = {}
PF.enabled = true
PF.lastLog = -999
PF.na = 0
PF.total = 0

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do
        pcall(function() o[k] = v end)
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
    if not ok then pcall(function() gui.Parent = LP:WaitForChild("PlayerGui") end) end
end

local main = mk("Frame", {
    Size = UDim2.new(0, UI.W, 0, UI.H),
    Position = UDim2.new(0, 70, 0, 80),
    BackgroundColor3 = BG,
    BorderSizePixel = 0,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 12)}, main)
mk("UIStroke", {Color = ACCENT, Thickness = 1.3, Transparency = 0.4}, main)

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
    Size = UDim2.new(1, -190, 1, 0),
    Position = UDim2.new(0, 14, 0, 0),
    Text = "HQ HUB v2.3  ·  BLOX FRUITS",
    TextColor3 = TEXT,
    TextSize = 13,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)

mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(0, 104, 1, 0),
    Position = UDim2.new(1, -180, 0, 0),
    Text = SeaName,
    TextColor3 = GREEN,
    TextSize = 11,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Right,
}, header)

-- [FIX v2.4] Sea badge nhỏ, nền ACCENT, góc phải header
local seaBadge = mk("TextLabel", {
    BackgroundColor3 = ACCENT,
    BorderSizePixel = 0,
    Size = UDim2.new(0, 64, 0, 14),
    Position = UDim2.new(1, -252, 0, 3),
    Text = "SEA " .. tostring(SeaName):upper(),
    TextColor3 = Color3.fromRGB(255, 255, 255),
    TextSize = 9,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Center,
}, header)
mk("UICorner", {CornerRadius = UDim.new(0, 4)}, seaBadge)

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
    TextSize = 11,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, statusBar)

-- tabs
local TAB_NAMES = {"FARM", "BOUNTY", "AIMBOT", "HAKI", "TOOLS", "PLAYERS", "PROFILE"}
local tabBar = mk("Frame", {
    Size = UDim2.new(1, -20, 0, 26),
    Position = UDim2.new(0, 10, 0, 72),
    BackgroundTransparency = 1,
}, main)
mk("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, tabBar)

local TAB_W = math.floor(((UI.W - 20) - 4 * (#TAB_NAMES - 1)) / #TAB_NAMES)

for i = 1, #TAB_NAMES do
    local name = TAB_NAMES[i]
    local b = mk("TextButton", {
        Size = UDim2.new(0, TAB_W, 1, 0),
        BackgroundColor3 = CARD,
        Text = name,
        TextColor3 = DIM,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
        LayoutOrder = i,
        BorderSizePixel = 0,
    }, tabBar)
    mk("UICorner", {CornerRadius = UDim.new(0, 7)}, b)
    UI.tabs[name] = b

    local page = mk("ScrollingFrame", {
        Size = UDim2.new(1, -20, 1, -150),
        Position = UDim2.new(0, 10, 0, 102),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = ACCENT,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, main)
    mk("UIListLayout", {
        Padding = UDim.new(0, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, page)
    UI.pages[name] = page
end

local function selectTab(name)
    for n, p in pairs(UI.pages) do
        local active = (n == name)
        p.Visible = active
        if UI.tabs[n] then
            UI.tabs[n].TextColor3 = active and ACCENT or DIM
            UI.tabs[n].BackgroundColor3 = active and CARD2 or CARD
        end
    end
    -- [FIX v2.4] mở tab PROFILE là refresh ngay, không đợi tick
    if name == "PROFILE" and PF.refresh then
        pcall(PF.refresh)
    end
end

for name, b in pairs(UI.tabs) do
    b.MouseButton1Click:Connect(function() selectTab(name) end)
end

-- log label ở đáy
local logLabel = mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1, -20, 0, 42),
    Position = UDim2.new(0, 10, 1, -48),
    Text = "",
    TextColor3 = DIM,
    TextSize = 9,
    Font = Enum.Font.Code,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true,
}, main)

--==================== COMPONENTS ====================
local function addToggle(parent, label, default, onChange)
    local row = mk("TextButton", {
        Size = UDim2.new(1, -6, 0, 31),
        BackgroundColor3 = CARD,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, parent)
    mk("UICorner", {CornerRadius = UDim.new(0, 7)}, row)

    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.new(0, 11, 0, 0),
        Text = label,
        TextColor3 = TEXT,
        TextSize = 11,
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
        Size = UDim2.new(1, -6, 0, 31),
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
        TextSize = 11,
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
        TextSize = 11,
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
        Size = UDim2.new(1, -6, 0, 31),
        BackgroundColor3 = CARD,
        BorderSizePixel = 0,
    }, parent)
    mk("UICorner", {CornerRadius = UDim.new(0, 7)}, row)

    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0.46, 0, 1, 0),
        Position = UDim2.new(0, 11, 0, 0),
        Text = label,
        TextColor3 = TEXT,
        TextSize = 10,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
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
        Size = UDim2.new(1, -6, 0, 28),
        BackgroundColor3 = color or CARD,
        Text = label,
        TextColor3 = TEXT,
        TextSize = 11,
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
addToggle(UI.pages.FARM, "Auto Farm (đánh quái lấy tiền)", false, function(v)
    S.AutoFarm = v
    T.farmTarget = nil
end)
addNumber(UI.pages.FARM, "Bán kính farm (studs)", S.FarmRange, function(n)
    S.FarmRange = math.clamp(n, 10, 3000)
end)
addNumber(UI.pages.FARM, "Tốc độ đánh (giây)", S.AttackDelay, function(n)
    S.AttackDelay = math.clamp(n, 0.05, 2)
end)
addToggle(UI.pages.FARM, "Auto Collect (nhặt tiền rơi)", false, function(v)
    S.AutoCollect = v
end)
addToggle(UI.pages.FARM, "Auto Chest (đi mở rương)", false, function(v)
    S.AutoChest = v
    if not v then CO.chestList = {} end
end)
addToggle(UI.pages.FARM, "Auto Stats (tự cộng điểm)", false, function(v)
    S.AutoStats = v
end)
addText(UI.pages.FARM, "Chỉ số: Melee / Sword / Gun / Defense / Blox Fruit", S.StatName, function(txt)
    S.StatName = txt
end)
addNumber(UI.pages.FARM, "Khoảng cách giữ khi đánh (studs)", S.HoldDistance, function(n)
    S.HoldDistance = math.clamp(n, 4, 60)
end)
addNumber(UI.pages.FARM, "Giới hạn TP/giây (chống lag)", S.TPRate, function(n)
    S.TPRate = math.clamp(math.floor(n), 2, 30)
end)
addToggle(UI.pages.FARM, "Zero velocity khi TP (chống trượt)", true, function(v)
    S.StopVelocity = v
end)

--==================== PAGE: BOUNTY ====================
addToggle(UI.pages.BOUNTY, "Auto Bounty Hunt (săn đúng phe địch)", false, function(v)
    S.BountyHunt = v
    T.bountyTarget = nil
end)

-- [FIX v2.4] nhóm điều khiển lifecycle
addToggle(UI.pages.BOUNTY, "Sticky Target (bám dai 5s)", true, function(v)
    S.StickyTarget = v
    if not v then T.sticky = nil end
    U.log("Sticky Target: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.BOUNTY, "Thời gian bám dai (giây)", S.StickyTime, function(n)
    S.StickyTime = math.clamp(n, 1, 60)
end)
addToggle(UI.pages.BOUNTY, "Tự chạy khi yếu máu (Flee)", true, function(v)
    S.AutoFlee = v
    if not v then T.fleeing = false end
    U.log("Flee: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.BOUNTY, "Ngưỡng HP bỏ chạy (%)", S.FleeHp, function(n)
    S.FleeHp = math.clamp(n, 5, 90)
end)
addNumber(UI.pages.BOUNTY, "Hồi máu để quay lại (%)", S.FleeExit, function(n)
    S.FleeExit = math.clamp(n, 10, 100)
end)
addNumber(UI.pages.BOUNTY, "Thời gian chạy tối đa (giây)", S.FleeTime, function(n)
    S.FleeTime = math.clamp(n, 1, 30)
end)
addNumber(UI.pages.BOUNTY, "Khoảng cách mỗi lần chạy (studs)", S.FleeDist, function(n)
    S.FleeDist = math.clamp(n, 10, 200)
end)
addToggle(UI.pages.BOUNTY, "Auto Dodge (né khi HP thấp)", true, function(v)
    S.AutoDodge = v
    U.log("Auto Dodge: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.BOUNTY, "Ngưỡng HP để né (%)", S.DodgeHp, function(n)
    S.DodgeHp = math.clamp(n, 5, 90)
end)
addNumber(UI.pages.BOUNTY, "Thời gian né (giây)", S.DodgeTime, function(n)
    S.DodgeTime = math.clamp(n, 0.3, 10)
end)
addNumber(UI.pages.BOUNTY, "Giới hạn thời gian 1 target (giây · 0 = ∞)", S.MaxTargetTime, function(n)
    S.MaxTargetTime = math.max(0, math.floor(n))
end)
addToggle(UI.pages.BOUNTY, "Chỉ săn người có bounty > 0", false, function(v)
    S.OnlyBountyGt0 = v
end)
addToggle(UI.pages.BOUNTY, "Phát hiện phục kích (60 studs)", true, function(v)
    S.AmbushRange = v and 60 or 0
    U.log("Chống phục kích: " .. (v and "BẬT" or "TẮT"))
end)
addToggle(UI.pages.BOUNTY, "Anti Reset (chặn reset nhân vật)", true, function(v)
    S.AntiReset = v
    U.log("Anti Reset: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.BOUNTY, "Chờ sau kill (giây)", S.KillWait, function(n)
    S.KillWait = math.clamp(n, 0, 5)
end)
addNumber(UI.pages.BOUNTY, "Đứng yên trước khi quay về (giây)", S.ReturnDelay, function(n)
    S.ReturnDelay = math.clamp(n, 0, 20)
end)
addToggle(UI.pages.BOUNTY, "Chỉ săn người KHÁC phe", true, function(v)
    S.OnlyOtherFaction = v
    T.bountyTarget = nil
    U.log("Lọc phe: " .. (v and "BẬT" or "TẮT"))
end)
addToggle(UI.pages.BOUNTY, "Người chưa rõ phe = địch", true, function(v)
    S.UnknownIsEnemy = v
end)
addButton(UI.pages.BOUNTY, "Phe của tôi: Auto  (bấm để đổi)", function()
    if S.FactionMode == "Auto" then
        S.FactionMode = "Marine"
    elseif S.FactionMode == "Marine" then
        S.FactionMode = "Pirate"
    else
        S.FactionMode = "Auto"
    end
    FR.mine(true)
    U.log("Phe = " .. S.FactionMode .. " (nhận diện: " .. FR.label(FR.MY) .. ")")
end, Color3.fromRGB(30, 48, 34))

addToggle(UI.pages.BOUNTY, "Bám theo mục tiêu (follow)", true, function(v)
    S.BountyFollow = v
end)
addNumber(UI.pages.BOUNTY, "Bounty tối thiểu (0 = mọi người)", S.MinBounty, function(n)
    S.MinBounty = math.max(0, math.floor(n))
end)
addToggle(UI.pages.BOUNTY, "Lưu vị trí & CHỈ quay về sau kill + chờ", false, function(v)
    S.ReturnAfter = v
    if v then
        local root = U.hrp()
        if root then T.savedCF = root.CFrame end
    end
end)
addButton(UI.pages.BOUNTY, "TP tới địch gần nhất", function()
    local p = BQ.pick()
    if p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
        CMB.setPos(p.Character.HumanoidRootPart.Position, true)
    end
end, Color3.fromRGB(46, 28, 33))
addButton(UI.pages.BOUNTY, "Bỏ khoá mục tiêu", function()
    S.LockName = nil
    T.returnAt = nil
    T.clearTarget("người dùng bấm")
    AIM.target = nil
    U.log("đã bỏ khoá mục tiêu")
end)
addButton(UI.pages.BOUNTY, "Quay lại vị trí đã lưu", function()
    if T.savedCF then CMB.setCF(T.savedCF, true) end
end)
addToggle(UI.pages.BOUNTY, "Tự hop server khi hết mục tiêu (10s)", false, function(v)
    S.HopNoTarget = v
    T.noTarget = 0
end)
addButton(UI.pages.BOUNTY, "Hop server ngay", function() MISC.hop() end)

--==================== PAGE: AIMBOT ====================
addToggle(UI.pages.AIMBOT, "AimBot (khoá camera vào địch)", false, function(v)
    S.AimBot = v
    if not v and not S.SkillAim and not S.AutoSkill then AIM.target = nil end
end)
addToggle(UI.pages.AIMBOT, "Skill Aim (sài chiêu là bay vào địch)", true, function(v)
    S.SkillAim = v
end)
addToggle(UI.pages.AIMBOT, "Magic Bullet (bẻ điểm ngắm về địch)", true, function(v)
    S.MagicBullet = v
    if v then pcall(AIM.installMagic) end
end)
addToggle(UI.pages.AIMBOT, "Chỉ aim người KHÁC phe", true, function(v)
    S.AimOnlyEnemy = v
end)
addToggle(UI.pages.AIMBOT, "Ưu tiên player hơn quái", true, function(v)
    S.AimPreferPlayer = v
end)
addNumber(UI.pages.AIMBOT, "Tầm ngắm (studs)", S.AimRange, function(n)
    S.AimRange = math.clamp(n, 10, 2000)
end)
addNumber(UI.pages.AIMBOT, "FOV (độ · 0 = không giới hạn)", S.AimFov, function(n)
    S.AimFov = math.clamp(n, 0, 360)
end)
addNumber(UI.pages.AIMBOT, "Độ mượt (0.1 mượt · 1 = bám cứng)", S.AimSmooth, function(n)
    S.AimSmooth = math.clamp(n, 0.05, 1)
end)
addText(UI.pages.AIMBOT, "Bộ phận: Head / HumanoidRootPart / UpperTorso", S.AimPart, function(txt)
    local t = tostring(txt)
    if t == "Head" or t == "HumanoidRootPart" or t == "UpperTorso" or t == "Torso" then
        S.AimPart = t
    end
end)
addNumber(UI.pages.AIMBOT, "Giữ aim sau khi bấm chiêu (giây)", S.AimWindow, function(n)
    S.AimWindow = math.clamp(n, 0.05, 3)
end)
addToggle(UI.pages.AIMBOT, "Đoán hướng chạy (predict)", true, function(v)
    S.AimPred = v
end)
addToggle(UI.pages.AIMBOT, "Chỉ aim khi giữ chuột phải", false, function(v)
    S.AimHold = v
end)
addToggle(UI.pages.AIMBOT, "Auto Combo (Z X C V F — tự đánh địch)", true, function(v)
    S.AutoSkill = v
    AIM.skillIdx = 0
    AIM.lastSkill = 0
end)
addToggle(UI.pages.AIMBOT, "Combo kèm đánh tay", true, function(v)
    S.SkillWithMelee = v
end)
addNumber(UI.pages.AIMBOT, "Delay chiêu (giây)", S.SkillDelay, function(n)
    S.SkillDelay = math.clamp(n, 0.1, 3)
end)
addNumber(UI.pages.AIMBOT, "Tầm sài chiêu (studs)", S.SkillRange, function(n)
    S.SkillRange = math.clamp(n, 5, 200)
end)
addToggle(UI.pages.AIMBOT, "Tự cầm Blox Fruit khi sài chiêu", true, function(v)
    S.AutoEquipFruit = v
end)
addToggle(UI.pages.AIMBOT, "Áp sát trước khi sài chiêu", false, function(v)
    S.SkillTP = v
end)

-- [FIX v2.4] Skill Aim Mode: Camera only / Magic Bullet / Both
addButton(UI.pages.AIMBOT, "Skill Aim Mode: Both  (bấm để đổi)", function()
    if S.SkillMode == "Both" then
        S.SkillMode = "Camera"
    elseif S.SkillMode == "Camera" then
        S.SkillMode = "Magic"
    else
        S.SkillMode = "Both"
    end
    U.log("Skill Aim Mode = " .. S.SkillMode)
end, Color3.fromRGB(34, 34, 46))
addToggle(UI.pages.AIMBOT, "Skill TP trước khi bắn (> 12 studs)", false, function(v)
    S.SkillTPBefore = v
end)
addToggle(UI.pages.AIMBOT, "Skill Lock Check (báo chiêu không phát)", true, function(v)
    S.SkillLockCheck = v
end)
addButton(UI.pages.AIMBOT, "Test aim: chọn + khoá mục tiêu", function()
    AIM.pick()
    local m = AIM.modelOf(AIM.target)
    local part = m and AIM.partOf(m) or nil
    if part then
        AIM.aimAt(part, 1.5, true)
        local nm = AIM.target and AIM.target.Name or "?"
        local f = "?"
        local ok, isPlr = pcall(function() return AIM.target:IsA("Player") end)
        if ok and isPlr then f = FR.label(FR.of(AIM.target)) end
        U.log("Aim -> " .. nm .. " [" .. f .. "]")
    else
        U.log("Aim: không thấy mục tiêu trong tầm/FOV")
    end
end)
addButton(UI.pages.AIMBOT, "Bỏ khoá ngắm", function()
    S.LockName = nil
    AIM.target = nil
end)

--==================== PAGE: HAKI ====================
addToggle(UI.pages.HAKI, "Auto Buso (Haki màu / Busoshoku)", true, function(v)
    S.AutoBuso = v
    U.log("Auto Buso: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.HAKI, "Bắn lại Buso mỗi (giây)", S.BusoDelay, function(n)
    S.BusoDelay = math.clamp(n, 0.3, 30)
end)
addToggle(UI.pages.HAKI, "Auto Ken (Haki Quan sát)", true, function(v)
    S.AutoKen = v
    U.log("Auto Ken: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.HAKI, "Bắn lại Ken mỗi (giây)", S.KenDelay, function(n)
    S.KenDelay = math.clamp(n, 0.3, 30)
end)
addButton(UI.pages.HAKI, "Bật Buso ngay", function()
    Hitch.buso = 0
    if HK.fireBuso() then U.log("Buso -> đã gửi") else U.log("Buso -> remote không phản hồi") end
end, Color3.fromRGB(44, 30, 30))
addButton(UI.pages.HAKI, "Bật Ken ngay", function()
    Hitch.ken = 0
    if HK.fireKen() then U.log("Ken -> đã gửi") else U.log("Ken -> remote không phản hồi") end
end, Color3.fromRGB(30, 40, 52))
addToggle(UI.pages.HAKI, "Auto Race V3/V4 (thử remote + phím)", false, function(v)
    S.AutoRace = v
    U.log("Auto Race: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.HAKI, "Bắn lại Race mỗi (giây)", S.RaceDelay, function(n)
    S.RaceDelay = math.clamp(n, 1, 60)
end)
addText(UI.pages.HAKI, "Phím race (T / Y / H ...)", S.RaceKey, function(txt)
    S.RaceKey = tostring(txt):upper()
end)
addButton(UI.pages.HAKI, "Xem trạng thái Haki", function()
    U.log("Buso=" .. (HK.busoOn() and "ON" or "OFF") ..
        " · Ken=" .. (HK.kenOn() and "ON" or "OFF") ..
        " · Phe=" .. tostring(FR.MY) ..
        " · CommE=" .. tostring(CommE ~= nil) ..
        " · CommF=" .. tostring(CommF ~= nil))
end)

--==================== PAGE: TOOLS ====================
addToggle(UI.pages.TOOLS, "Kill Aura (đánh gần, không TP)", false, function(v)
    S.KillAura = v
end)
addNumber(UI.pages.TOOLS, "Bán kính Aura", S.AuraRange, function(n)
    S.AuraRange = math.clamp(n, 5, 200)
end)
addToggle(UI.pages.TOOLS, "ESP Player (địch đỏ / cùng phe xanh)", false, function(v)
    S.EspPlayers = v
    if v then
        pcall(MISC.espStep)
    else
        pcall(MISC.clearEsp)
    end
    U.log("ESP: " .. (v and "BẬT" or "TẮT"))
end)
addToggle(UI.pages.TOOLS, "ESP Quái (NPC)", false, function(v)
    S.EspNpc = v
    if not v then
        for m, rec in pairs(MISC.npcEsp) do
            if rec.hl then pcall(function() rec.hl:Destroy() end) end
            if rec.gui then pcall(function() rec.gui:Destroy() end) end
            MISC.npcEsp[m] = nil
        end
    end
    U.log("ESP NPC: " .. (v and "BẬT" or "TẮT"))
end)
addToggle(UI.pages.TOOLS, "ESP tên + khoảng cách + phe", true, function(v)
    S.EspNames = v
end)
addToggle(UI.pages.TOOLS, "ESP thanh máu", true, function(v)
    S.EspHpBar = v
end)
addNumber(UI.pages.TOOLS, "Tầm ESP (studs)", S.EspRange, function(n)
    S.EspRange = math.clamp(n, 100, 10000)
end)
addButton(UI.pages.TOOLS, "Test ESP (bật + đếm tag)", function()
    S.EspPlayers = true
    pcall(MISC.espStep)
    if S.EspNpc then pcall(MISC.espNpcStep) end
    local n1, n2 = 0, 0
    for _ in pairs(MISC.esp) do n1 = n1 + 1 end
    for _ in pairs(MISC.npcEsp) do n2 = n2 + 1 end
    U.log("ESP: " .. tostring(n1) .. " player · " .. tostring(n2) .. " NPC")
end, Color3.fromRGB(30, 44, 40))
addButton(UI.pages.TOOLS, "SELF-TEST tất cả chức năng", function()
    local list = {
        {"Players", function() return #Players:GetPlayers() end},
        {"Nhan vat", function() return U.hum() ~= nil end},
        {"Phe", function() FR.mine(true); return FR.MY end},
        {"Bounty", function() return tostring(BQ.of(LP)) end},
        {"Danh sach quai", function() EN.refresh(); return #EN.list end},
        {"Aim pick", function() AIM.pick(); return tostring(AIM.target and AIM.target.Name) end},
        {"Camera lock", function() AIM.lockCam(true); AIM.lockCam(false); return true end},
        {"Magic hook", function() return AIM.installMagic() end},
        {"Skill press", function() return AIM.skillReady(Enum.KeyCode.Z) end},
        {"Buso", function() return HK.fireBuso() end},
        {"Ken", function() return HK.fireKen() end},
        {"TP", function() return CMB.setCF(CFrame.new(0, 3, 0), true) end},
        {"Farm step", function() T.farmStep(); return true end},
        {"Bounty step", function() T.bountyStep(); return true end},
        {"Aura step", function() T.auraStep(); return true end},
        {"Collect", function() CO.collectStep(); return true end},
        {"Chest scan", function() CO.startChestScan(); return true end},
        {"ESP player", function() MISC.espStep(); local n = 0; for _ in pairs(MISC.esp) do n = n + 1 end; return n end},
        {"ESP NPC", function() MISC.espNpcStep(); local n = 0; for _ in pairs(MISC.npcEsp) do n = n + 1 end; return n end},
        {"Move", function() MISC.moveStep(); return true end},
        {"Stats", function() MISC.statsStep(); return true end},
        {"Profile", function() PF.refresh(); return PF.na .. "/" .. PF.total end},
        {"UI status", function() updateStatus(); return lastStatus end},
    }
    local okN, failN, fails = 0, 0, {}
    for i = 1, #list do
        local name, fn = list[i][1], list[i][2]
        local ok = pcall(fn)
        if ok then okN = okN + 1 else failN = failN + 1; fails[#fails + 1] = name end
    end
    U.log("SELF-TEST: " .. tostring(okN) .. " OK / " .. tostring(failN) .. " FAIL")
    if failN > 0 then U.log("FAIL: " .. table.concat(fails, ", ")) end
end, Color3.fromRGB(40, 34, 52))

addToggle(UI.pages.TOOLS, "Anti AFK", true, function(v)
    S.AntiAfk = v
end)
addNumber(UI.pages.TOOLS, "WalkSpeed", S.Speed, function(n)
    S.Speed = math.clamp(n, 8, 250)
end)
addNumber(UI.pages.TOOLS, "JumpPower", S.JumpPower, function(n)
    S.JumpPower = math.clamp(n, 30, 400)
end)
addNumber(UI.pages.TOOLS, "Nhịp farm (giây · 0.1 = 10Hz)", S.TickFast, function(n)
    S.TickFast = math.clamp(n, 0.05, 1)
end)
addNumber(UI.pages.TOOLS, "Nhịp aim (giây · 0.15 = 6Hz)", S.TickAim, function(n)
    S.TickAim = math.clamp(n, 0.05, 1)
end)
addButton(UI.pages.TOOLS, "Tắt tất cả chức năng", function()
    S.AutoFarm = false
    S.BountyHunt = false
    S.KillAura = false
    S.AutoCollect = false
    S.AutoChest = false
    S.AutoStats = false
    S.AimBot = false
    S.AutoSkill = false
    T.farmTarget = nil
    T.bountyTarget = nil
    AIM.target = nil
    CO.chestList = {}
    U.log("Đã tắt tất cả")
end, Color3.fromRGB(52, 26, 26))

--==================== PAGE: PROFILE (tab thứ 7) ====================
-- [FIX v2.4] mọi field đọc qua pcall -> lỗi thì "N/A", không crash

-- định dạng số kiểu 1.234.567
local function fmtNum(n)
    if type(n) ~= "number" then return "N/A" end
    local neg = false
    local v = math.floor(n)
    if v < 0 then neg = true; v = -v end
    local str = tostring(v)
    local out, c = "", 0
    for i = #str, 1, -1 do
        out = str:sub(i, i) .. out
        c = c + 1
        if c % 3 == 0 and i > 1 then out = "." .. out end
    end
    if neg then out = "-" .. out end
    return out
end

local function pfRow(label, color)
    local row = mk("Frame", {
        Size = UDim2.new(1, -6, 0, 22),
        BackgroundColor3 = CARD,
        BorderSizePixel = 0,
    }, UI.pages.PROFILE)
    mk("UICorner", {CornerRadius = UDim.new(0, 6)}, row)
    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0.4, -10, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        Text = label,
        TextColor3 = DIM,
        TextSize = 11,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    local val = mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0.6, -14, 1, 0),
        Position = UDim2.new(0.4, 4, 0, 0),
        Text = "N/A",
        TextColor3 = color or TEXT,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    return val
end

-- khối avatar + tên + phe
local pfHead = mk("Frame", {
    Size = UDim2.new(1, -6, 0, 60),
    BackgroundColor3 = CARD,
    BorderSizePixel = 0,
}, UI.pages.PROFILE)
mk("UICorner", {CornerRadius = UDim.new(0, 7)}, pfHead)

PF.avatar = mk("ImageLabel", {
    Size = UDim2.new(0, 48, 0, 48),
    Position = UDim2.new(0, 6, 0, 6),
    BackgroundColor3 = CARD2,
    BorderSizePixel = 0,
    Image = "",
}, pfHead)
mk("UICorner", {CornerRadius = UDim.new(0, 6)}, PF.avatar)

PF.name = mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(0.6, 0, 0, 18),
    Position = UDim2.new(0, 60, 0, 8),
    Text = "N/A",
    TextColor3 = TEXT,
    TextSize = 13,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, pfHead)

PF.factionLbl = mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(0.6, 0, 0, 16),
    Position = UDim2.new(0, 60, 0, 28),
    Text = "Phe: ?",
    TextColor3 = DIM,
    TextSize = 11,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
}, pfHead)

-- thanh HP
local hpBox = mk("Frame", {
    Size = UDim2.new(1, -6, 0, 44),
    BackgroundColor3 = CARD,
    BorderSizePixel = 0,
}, UI.pages.PROFILE)
mk("UICorner", {CornerRadius = UDim.new(0, 7)}, hpBox)
mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1, -20, 0, 14),
    Position = UDim2.new(0, 10, 0, 2),
    Text = "HP",
    TextColor3 = DIM,
    TextSize = 10,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
}, hpBox)
local hpBg = mk("Frame", {
    Size = UDim2.new(1, -20, 0, 14),
    Position = UDim2.new(0, 10, 0, 20),
    BackgroundColor3 = Color3.fromRGB(60, 60, 70),
    BorderSizePixel = 0,
}, hpBox)
mk("UICorner", {CornerRadius = UDim.new(0, 7)}, hpBg)
PF.hpFill = mk("Frame", {
    Size = UDim2.new(0, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(60, 200, 100),
    BorderSizePixel = 0,
}, hpBg)
mk("UICorner", {CornerRadius = UDim.new(0, 7)}, PF.hpFill)
PF.hpText = mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1, -20, 0, 14),
    Position = UDim2.new(0, 10, 0, 20),
    Text = "HP: N/A",
    TextColor3 = TEXT,
    TextSize = 9,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Center,
}, hpBox)

-- các hàng dữ liệu
PF.rows = {
    name     = pfRow("Tên", TEXT),
    uid      = pfRow("UserId", TEXT),
    sea      = pfRow("Biển", GREEN),
    server   = pfRow("Server", TEXT),
    level    = pfRow("Level", TEXT),
    beli     = pfRow("Beli", Color3.fromRGB(80, 220, 120)),
    bounty   = pfRow("Bounty", Color3.fromRGB(255, 200, 80)),
    frags    = pfRow("Fragments", Color3.fromRGB(180, 120, 255)),
    faction  = pfRow("Phe", DIM),
    race     = pfRow("Race", TEXT),
    fruit    = pfRow("Fruit", TEXT),
    buso     = pfRow("Buso", TEXT),
    ken      = pfRow("Ken", TEXT),
    sword    = pfRow("Sword", TEXT),
    gun      = pfRow("Gun", TEXT),
    melee    = pfRow("Melee", TEXT),
    defense  = pfRow("Defense", TEXT),
    hp       = pfRow("HP", TEXT),
}

-- [FIX v2.4] đọc nhiều đường dẫn, trả nil nếu không có
function PF.read(paths)
    for i = 1, #paths do
        local path = paths[i]
        local ok, v = pcall(function()
            local obj = LP
            for j = 1, #path do
                if not obj then return nil end
                local kid = obj:FindFirstChild(path[j])
                if not kid then return nil end
                obj = kid
            end
            if typeof(obj) == "Instance" then return obj.Value end
            return obj
        end)
        if ok and v ~= nil then return v end
    end
    return nil
end

function PF.avatarFetch()
    if not PF.avatar or PF.avatar.Image ~= "" then return end
    pcall(function()
        local url = Players:GetUserThumbnailAsync(
            LP.UserId,
            Enum.ThumbnailType.HeadShot,
            Enum.ThumbnailSize.Size100x100
        )
        if url then PF.avatar.Image = url end
    end)
end

function PF.refresh()
    if not PF.enabled then return end
    PF.na, PF.total = 0, 0
    local snap = {}

    local function put(key, row, value, color, numeric)
        PF.total = PF.total + 1
        if value == nil or value == "" then
            PF.na = PF.na + 1
            if row then row.Text = "N/A"; row.TextColor3 = DIM end
            snap[key] = "N/A"
            return
        end
        local txt = numeric and fmtNum(value) or tostring(value)
        if row then row.Text = txt; row.TextColor3 = color or TEXT end
        snap[key] = txt
    end

    local level  = PF.read({{"leaderstats", "Level"}, {"Data", "Level"}, {"PlayerData", "Level"}})
    local beli   = PF.read({{"leaderstats", "Beli"}, {"Data", "Beli"}, {"PlayerData", "Beli"}})
    local bounty = PF.read({{"leaderstats", "Bounty"}, {"Data", "Bounty"}, {"PlayerData", "Bounty"}})
    local frags  = PF.read({{"leaderstats", "Fragments"}, {"Data", "Fragments"}, {"PlayerData", "Fragments"}})
    local race   = PF.read({{"Data", "Race"}, {"PlayerData", "Race"}, {"Data", "RaceName"}})
    local raceLv = PF.read({{"Data", "RaceLevel"}, {"Data", "RaceLv"}, {"Data", "RaceVersion"}})
    local fruit  = PF.read({{"Data", "Fruit"}, {"Data", "FruitName"}, {"Data", "Blox Fruit"}})
    local buso   = PF.read({{"Data", "Buso"}, {"Data", "Haki"}, {"Data", "Busoshoku"}})
    local ken    = PF.read({{"Data", "Ken"}, {"Data", "Observation"}})
    local sword  = PF.read({{"Data", "Sword"}})
    local gun    = PF.read({{"Data", "Gun"}})
    local melee  = PF.read({{"Data", "Melee"}})
    local def    = PF.read({{"Data", "Defense"}})

    -- tên / uid / server
    -- [FIX v2.5] tên hiển thị dạng "DisplayName (@Name)"
    local nameTxt = tostring(LP.Name)
    pcall(function()
        local dn = LP.DisplayName
        if dn and dn ~= "" and dn ~= LP.Name then
            nameTxt = tostring(dn) .. " (@" .. tostring(LP.Name) .. ")"
        end
    end)
    put("name", PF.rows.name, nameTxt, TEXT)
    put("uid", PF.rows.uid, LP.UserId, TEXT)
    put("sea", PF.rows.sea, SeaName, GREEN)

    local cnt, maxp = 0, 0
    pcall(function()
        cnt = #Players:GetPlayers()
        maxp = Players.MaxPlayers
    end)
    put("server", PF.rows.server, tostring(cnt) .. "/" .. tostring(maxp) .. " người", TEXT)

    put("level", PF.rows.level, level, TEXT, true)
    put("beli", PF.rows.beli, beli, Color3.fromRGB(80, 220, 120), true)
    put("bounty", PF.rows.bounty, bounty, Color3.fromRGB(255, 200, 80), true)
    put("frags", PF.rows.frags, frags, Color3.fromRGB(180, 120, 255), true)

    -- phe
    pcall(FR.mine, true)
    local fac = FR.MY
    local facTxt, facColor = "?", DIM
    if fac == "Marine" then
        facTxt, facColor = "Hải Quân", Color3.fromRGB(70, 140, 255)
    elseif fac == "Pirate" then
        facTxt, facColor = "Hải Tặc", Color3.fromRGB(255, 80, 80)
    end
    put("faction", PF.rows.faction, facTxt, facColor)
    PF.factionLbl.Text = "Phe: " .. facTxt
    PF.factionLbl.TextColor3 = facColor

    -- race + version
    local raceTxt = nil
    if race ~= nil then
        raceTxt = tostring(race)
        if raceLv ~= nil then raceTxt = raceTxt .. " V" .. tostring(raceLv) end
    end
    put("race", PF.rows.race, raceTxt, TEXT)

    -- fruit (fallback: tool đang cầm)
    if fruit == nil then
        pcall(function()
            local c = LP.Character
            local t = c and c:FindFirstChildOfClass("Tool")
            if t then fruit = tostring(t.Name) end
        end)
    end
    put("fruit", PF.rows.fruit, fruit, TEXT)

    put("buso", PF.rows.buso, buso, TEXT, true)
    put("ken", PF.rows.ken, ken, TEXT, true)
    put("sword", PF.rows.sword, sword, TEXT, true)
    put("gun", PF.rows.gun, gun, TEXT, true)
    put("melee", PF.rows.melee, melee, TEXT, true)
    put("defense", PF.rows.defense, def, TEXT, true)

    -- HP bar
    local hp, maxhp = nil, nil
    pcall(function()
        local h = U.hum()
        if h then hp, maxhp = h.Health, h.MaxHealth end
    end)
    if hp and maxhp and maxhp > 0 then
        local pct = math.clamp(hp / maxhp, 0, 1)
        PF.hpFill.Size = UDim2.new(pct, 0, 1, 0)
        PF.hpFill.BackgroundColor3 = (pct < 0.3) and Color3.fromRGB(255, 80, 80) or Color3.fromRGB(60, 200, 100)
        PF.hpText.Text = ("HP: %s / %s (%d%%)"):format(fmtNum(math.floor(hp)), fmtNum(math.floor(maxhp)), math.floor(pct * 100))
        snap.hp = PF.hpText.Text
    else
        PF.hpFill.Size = UDim2.new(0, 0, 1, 0)
        PF.hpText.Text = "HP: N/A"
        snap.hp = "N/A"
    end
    PF.total = PF.total + 1
    if snap.hp == "N/A" then PF.na = PF.na + 1 end
    if PF.rows.hp then PF.rows.hp.Text = snap.hp end

    PF.avatarFetch()
    PF.snap = snap

    -- [FIX v2.4] data chưa load -> log (max 1 lần / 5s) + tự thử lại sau 2s
    if PF.total > 0 and PF.na >= (PF.total * 0.5) then
        local now = os.clock()
        if now - PF.lastLog > 5 then
            PF.lastLog = now
            U.log("[PROFILE] data chưa load, thử lại sau 2s")
        end
        if CommF then
            pcall(U.invoke, "Profile")
            pcall(U.invoke, "GetData")
        end
        if not PF.retryQueued then
            PF.retryQueued = true
            task.delay(2, function()
                PF.retryQueued = false
                if PF.enabled then pcall(PF.refresh) end
            end)
        end
    end
end

-- [FIX v2.4] COPY toàn bộ profile ra clipboard
function PF.copy()
    local snap = PF.snap or {}
    local function g(k) return snap[k] or "N/A" end
    local job = "?"
    pcall(function() job = tostring(game.JobId):sub(1, 8) end)

    local lines = {
        "=== PROFILE HQ HUB ===",
        "Tên: " .. g("name"),
        "UserId: " .. g("uid"),
        "Biển: " .. g("sea") .. " (JobId: " .. job .. ")",
        "Server: " .. g("server"),
        "Level: " .. g("level"),
        "Beli: " .. g("beli"),
        "Bounty: " .. g("bounty"),
        "Fragments: " .. g("frags"),
        "Phe: " .. g("faction"),
        "Race: " .. g("race"),
        "Fruit: " .. g("fruit"),
        "Buso: " .. g("buso") .. " / Ken: " .. g("ken"),
        "Sword: " .. g("sword") .. " / Gun: " .. g("gun")
            .. " / Melee: " .. g("melee") .. " / Defense: " .. g("defense"),
        "HP: " .. g("hp"),
        "Thời gian copy: " .. tostring(os.date("%Y-%m-%d %H:%M:%S")),
    }
    local str = table.concat(lines, "\n")

    local ok = false
    if setclipboard then ok = pcall(setclipboard, str) end
    if not ok and toclipboard then ok = pcall(toclipboard, str) end

    if ok then
        U.log("Đã copy profile")
        if PF.copyBtn then
            PF.copyBtn.Text = "✓ ĐÃ COPY"
            task.delay(1.5, function()
                if PF.copyBtn and PF.copyBtn.Parent then PF.copyBtn.Text = "COPY" end
            end)
        end
    else
        U.log("copy thất bại (executor không hỗ trợ clipboard)")
    end
end

addButton(UI.pages.PROFILE, "LÀM MỚI PROFILE", function()
    PF.refresh()
    U.log("[PROFILE] refresh tay")
end, Color3.fromRGB(30, 40, 52))

PF.copyBtn = addButton(UI.pages.PROFILE, "COPY", function()
    PF.copy()
end, Color3.fromRGB(34, 46, 40))

addToggle(UI.pages.PROFILE, "Bật Profile viewer (refresh 1Hz)", true, function(v)
    PF.enabled = v
    if v then PF.refresh() end
end)

--==================== PAGE: PLAYERS ====================
local playerHolder = mk("Frame", {
    Size = UDim2.new(1, -6, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
}, UI.pages.PLAYERS)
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
            local b = BQ.of(p)
            local f = FR.of(p, true)
            local isEnemy = FR.enemy(p)

            local row = mk("Frame", {
                Size = UDim2.new(1, 0, 0, 30),
                BackgroundColor3 = CARD,
                BorderSizePixel = 0,
                LayoutOrder = order,
            }, playerHolder)
            mk("UICorner", {CornerRadius = UDim.new(0, 7)}, row)

            local txt = p.Name
            if b then txt = txt .. "  ·  " .. tostring(b) end
            txt = txt .. "  ·  " .. FR.label(f)

            mk("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(0.5, 0, 1, 0),
                Position = UDim2.new(0, 10, 0, 0),
                Text = txt,
                TextColor3 = isEnemy and Color3.fromRGB(255, 120, 120) or BLUE,
                TextSize = 10,
                Font = Enum.Font.GothamMedium,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)

            local tpB = mk("TextButton", {
                Size = UDim2.new(0, 48, 0, 22),
                Position = UDim2.new(1, -116, 0.5, -11),
                BackgroundColor3 = Color3.fromRGB(38, 60, 86),
                Text = "TP",
                TextColor3 = TEXT,
                TextSize = 10,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
            }, row)
            mk("UICorner", {CornerRadius = UDim.new(0, 5)}, tpB)

            local huntB = mk("TextButton", {
                Size = UDim2.new(0, 58, 0, 22),
                Position = UDim2.new(1, -62, 0.5, -11),
                BackgroundColor3 = isEnemy and ACCENT or CARD2,
                Text = "HUNT",
                TextColor3 = Color3.fromRGB(255, 255, 255),
                TextSize = 10,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
            }, row)
            mk("UICorner", {CornerRadius = UDim.new(0, 5)}, huntB)

            tpB.MouseButton1Click:Connect(function()
                local ch = p.Character
                local r = ch and ch:FindFirstChild("HumanoidRootPart")
                if r then CMB.setPos(r.Position, true) end
            end)

            huntB.MouseButton1Click:Connect(function()
                S.LockName = p.Name
                T.bountyTarget = p
                S.BountyHunt = true
                AIM.target = p
                U.log("Khoá mục tiêu: " .. p.Name .. " [" .. FR.label(f) .. "]")
            end)
        end
    end
end

addButton(UI.pages.PLAYERS, "Làm mới danh sách + nhận diện phe", function()
    FR.cache = {}
    FR.mine(true)
    rebuildPlayers()
    U.log("Phe của tôi: " .. FR.label(FR.MY) .. " (" .. tostring(S.FactionMode) .. ")")
end)

--==================== UI LOGIC ====================
selectTab("FARM")
T.noTarget = 0

local minimized = false

minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    main.Size = minimized and UDim2.new(0, UI.W, 0, 36) or UDim2.new(0, UI.W, 0, UI.H)
    for _, c in ipairs(main:GetChildren()) do
        if c ~= header and c:IsA("GuiObject") then
            c.Visible = not minimized
        end
    end
    minBtn.Text = minimized and "+" or "-"
end)

local lastStatus = ""

local function updateStatus()
    local parts = {}
    if S.AutoFarm then parts[#parts + 1] = "FARM" end
    if S.BountyHunt then
        if T.bountyTarget then
            parts[#parts + 1] = "HUNT:" .. tostring(T.bountyTarget.Name)
        else
            parts[#parts + 1] = "HUNT"
        end
    end
    if S.KillAura then parts[#parts + 1] = "AURA" end
    if S.AimBot or S.SkillAim then
        if AIM.target then
            parts[#parts + 1] = "AIM:" .. tostring(AIM.target.Name)
        else
            parts[#parts + 1] = "AIM"
        end
    end
    if #parts == 0 then parts[1] = "Sẵn sàng" end
    parts[#parts + 1] = "quái:" .. tostring(#EN.list)
    parts[#parts + 1] = "phe:" .. FR.label(FR.MY)
    parts[#parts + 1] = "buso:" .. (HK.busoOn() and "ON" or "OFF")
    parts[#parts + 1] = "ken:" .. (HK.kenOn() and "ON" or "OFF")

    local txt = table.concat(parts, "  |  ")
    if txt ~= lastStatus then
        lastStatus = txt
        statusLabel.Text = txt
        statusDot.BackgroundColor3 = (S.AutoFarm or S.BountyHunt) and ACCENT or GREEN
    end
end

local function flushLog()
    if logLabel then
        logLabel.Text = table.concat(U.logs, "\n", 1, math.min(#U.logs, 4))
    end
end

U.onLog = flushLog
UI.rebuildPlayers = rebuildPlayers
UI.updateStatus = updateStatus

U.addConn(Players.PlayerAdded:Connect(function()
    task.delay(1, function() UI.refreshDirty = true end)
end))
U.addConn(Players.PlayerRemoving:Connect(function(p)
    MISC.dropEsp(p)
    task.delay(0.5, function() UI.refreshDirty = true end)
end))
U.addConn(LP.CharacterAdded:Connect(function()
    MISC.lastSpeed = -1
    MISC.lastJump = -1
    pcall(function() AIM.lockCam(false) end)
    AIM.holdUntil = 0
    FR.MY = nil
    Hitch.buso = -999
    Hitch.ken = -999
    task.delay(1, function()
        FR.mine(true)
        pcall(PF.refresh)
        U.log("Nhân vật mới · phe: " .. FR.label(FR.MY))
    end)
end))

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
    U.addConn(UIS.InputChanged:Connect(function(input)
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
    U.addConn(UIS.InputEnded:Connect(function(input)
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

do
    local dragging = false
    local startPos, dragStart
    floatBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = floatBtn.Position
        end
    end)
    U.addConn(UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            floatBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))
    U.addConn(UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

floatBtn.MouseButton1Click:Connect(function()
    main.Visible = not main.Visible
end)

U.addConn(UIS.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        main.Visible = not main.Visible
    end
end))

--==================== MAIN LOOP ====================
local accFast, accMid, accSlow, accAim, accEsp = 0, 0, 0, 0, 0

-- [FIX v2.5] mỗi chức năng 1 wrapper riêng -> lỗi ở đâu log đúng tên đó
local stepFarm    = U.safe("farm", function() T.farmStep() end)
local stepBounty  = U.safe("bounty", function() T.bountyStep() end)
local stepAura    = U.safe("aura", function() T.auraStep() end)
local stepSkill   = U.safe("skill", function() AIM.skillStep() end)
local stepEsp     = U.safe("esp", function() MISC.espStep() end)
local stepEspNpc  = U.safe("espnpc", function() MISC.espNpcStep() end)
local stepAimPick = U.safe("aimpick", function() AIM.pick() end)
local stepAimChk  = U.safe("aimcheck", function() AIM.checkSkill() end)
local stepEnemy   = U.safe("enemy", function() EN.refresh() end)
local stepCollect = U.safe("collect", function() CO.collectStep() end)
local stepChest   = U.safe("chest", function()
    if #CO.chestList > 0 then
        CO.chestStep()
    elseif CMB.vt >= (CO.nextScan or 0) and not CO.scanning then
        CO.startChestScan()
    end
end)
local stepBuso    = U.safe("buso", function() HK.stepBuso() end)
local stepKen     = U.safe("ken", function() HK.stepKen() end)
local stepRace    = U.safe("race", function() HK.stepRace() end)
local stepMove    = U.safe("move", function() MISC.moveStep() end)
local stepStats   = U.safe("stats", function() MISC.statsStep() end)
local stepProfile = U.safe("profile", function()
    if PF.enabled and UI.pages.PROFILE and UI.pages.PROFILE.Visible then
        PF.refresh()
    end
end)
local stepRebuild = U.safe("players", function() rebuildPlayers() end)
local stepUI      = U.safe("ui", function() updateStatus(); flushLog() end)

U.addConn(RunService.Heartbeat:Connect(function(dt)
    if not Running then return end

    CMB.pump(dt)
    accFast = accFast + dt
    accMid = accMid + dt
    accSlow = accSlow + dt
    accAim = accAim + dt
    accEsp = accEsp + dt

    -- farm / bounty / aura / combo
    if accFast >= (tonumber(S.TickFast) or 0.10) then
        accFast = 0
        if S.AutoFarm then stepFarm() end
        if S.BountyHunt then stepBounty() end
        if S.KillAura then stepAura() end
        if S.AutoSkill then stepSkill() end
    end

    -- [FIX v2.4] ESP chạy nhịp riêng 15Hz (bật là thấy ngay, respawn vẫn còn)
    if accEsp >= (tonumber(S.TickEsp) or (1 / 15)) then
        accEsp = 0
        if S.EspPlayers then stepEsp() end
        if S.EspNpc then stepEspNpc() end
    end

    -- chọn mục tiêu aim
    if accAim >= (tonumber(S.TickAim) or 0.15) then
        accAim = 0
        if S.AimBot or S.SkillAim or S.AutoSkill then
            stepAimPick()
        elseif not S.LockName then
            AIM.target = nil
        end
        -- [FIX v2.4] Skill Lock Check
        stepAimChk()
    end

    -- cache quái + tiền + rương
    if accMid >= (tonumber(S.TickMid) or 0.30) then
        accMid = 0
        stepEnemy()
        if S.AutoCollect then stepCollect() end
        if S.AutoChest then stepChest() end
    end

    -- 1Hz: haki, esp, stats, UI
    if accSlow >= (tonumber(S.TickSlow) or 1) then
        accSlow = 0
        stepBuso()
        stepKen()
        stepRace()
        stepMove()
        stepStats()
        stepProfile()
        if S.BountyHunt and S.HopNoTarget and not BQ.valid(T.bountyTarget) then
            T.noTarget = (T.noTarget or 0) + 1
            if T.noTarget >= 10 then
                T.noTarget = 0
                MISC.hop()
            end
        else
            T.noTarget = 0
        end
        if UI.refreshDirty then
            UI.refreshDirty = false
            stepRebuild()
        end
        stepUI()
    end
end))

--==================== UNLOAD ====================
local function unload()
    Running = false
    pcall(function() AIM.lockCam(false) end)
    pcall(function()
        if RunService.UnbindFromRenderStep then
            RunService:UnbindFromRenderStep("HQ_AIM")
        end
    end)
    for _, c in ipairs(U.Conn) do
        pcall(function() c:Disconnect() end)
    end
    U.Conn = {}

-- [FIX v2.5] bảng tên drop dùng chung cho tracker + collect
U.DROP_NAMES = {Money = true, Beli = true, Coin = true, Cash = true, Drop = true, Fragments = true}
    for _, tag in pairs(MISC.esp) do
        pcall(function() tag:Destroy() end)
    end
    MISC.esp = {}
    pcall(function() gui:Destroy() end)
end

closeBtn.MouseButton1Click:Connect(unload)

if getgenv then
    getgenv().HQ_UNLOAD = unload
end

--==================== INIT ====================
FR.mine(true)
AIM.pick()
U.log("Phe: " .. FR.label(FR.MY) ..
    " · Buso=" .. (HK.busoOn() and "ON" or "OFF") ..
    " · Ken=" .. (HK.kenOn() and "ON" or "OFF"))
updateStatus()
flushLog()

print("[HQ HUB v2.5] loaded | " .. SeaName .. " | phe: " .. FR.label(FR.MY) ..
    " | qua: " .. tostring(#EN.list) ..
    " | CommE: " .. tostring(CommE ~= nil) .. " | CommF: " .. tostring(CommF ~= nil))
