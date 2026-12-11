-- Balenci | Fight In A School | client only | no key
-- Every remote call and property write is inside pcall.
local NAME, VER = "Balenci", "1.0.0"
local BID = tostring(os.time())
local SKEY = "Balenci"
local PLACE = 17698425045
local CFGF = "Balenci/config.json"

-- 1. clean the old copy
if type(getgenv) == "function" then
    local ok, prev = pcall(function() return getgenv()[SKEY] end)
    if ok and type(prev) == "table" and type(prev.unload) == "function" then
        pcall(prev.unload)
    end
end

-- 2. services
local cref = cloneref or function(o) return o end
local function svc(n)
    local ok, s = pcall(function() return cref(game:GetService(n)) end)
    if ok then return s end
end
local Players = svc("Players")
local RS = svc("ReplicatedStorage")
local UIS = svc("UserInputService")
local Http = svc("HttpService")
local TPS = svc("TeleportService")
local CoreGui = svc("CoreGui")
local WS = game:GetService("Workspace")
local LP = Players and Players.LocalPlayer

local function log(m) print("[Balenci] " .. tostring(m)) end
local function bad(m) warn("[Balenci] " .. tostring(m)) end

if not (Players and RS and UIS and LP) then bad("services missing, script stops") return end

log(string.format("%s %s | job %s | place %d", NAME, VER, tostring(game.JobId), PLACE))

local run = { active = true }
local conns = {}
local refreshers = {}
local warned = {}

local function bind(sig, fn)
    if not sig then return end
    local ok, c = pcall(function() return sig:Connect(fn) end)
    if ok and c then conns[#conns + 1] = c; return c end
end

local function themeRefresh()
    for _, fn in ipairs(refreshers) do pcall(fn) end
end

-- 3. config
local DEFAULTS = {
    autoLightTap = false, autoWeave = false, killAura = false, auraRadius = 24,
    ignoreKnocked = true, ignoreFriends = true, autoStomp = false,
    noAttackDelay = false, noWeaveDelay = false, noWeaveStun = false,
    hitboxExpander = false, hitboxSize = 8, showHitbox = true, smartBox = false,
    critBoost = false, hitMult = 1, stompMult = 1, punchMult = 1,
    punchSpeed = 1.7, downHitSpeed = 1, silentPunch = false, hitThroughStun = false,
    headless = false, alwaysFist = false, autoWinStruggle = false, playerThrow = false,
    fastWeave = false, weaveGlide = false, glidePower = 4,
    loopSpeed = false, loopSpeedValue = 16, autoConnect = false,
    autoFarm = false, farmNearest = true, farmTpUnder = true, farmIgnoreFriends = true,
    includeNpcs = false, respectFarm = false, proServerTp = false, fovRecovery = false,
    styleChanger = false, styleName = "Amateur",
    theme = "Midnight", menuKey = "RightShift", toggleVisible = true,
}

local cfg = {}
for k, v in pairs(DEFAULTS) do cfg[k] = v end

local function saveConfig()
    local ok, err = pcall(function()
        if not (writefile and Http) then error("writefile missing") end
        if isfolder and makefolder and not isfolder("Balenci") then makefolder("Balenci") end
        writefile(CFGF, Http:JSONEncode(cfg))
    end)
    if not ok then bad("config save failed: " .. tostring(err)) end
    return ok
end

local function loadConfig()
    local ok, data = pcall(function()
        if not (isfile and readfile and isfile(CFGF)) then return nil end
        return Http:JSONDecode(readfile(CFGF))
    end)
    if ok and type(data) == "table" then
        for k, v in pairs(DEFAULTS) do
            if data[k] ~= nil and type(data[k]) == type(v) then cfg[k] = data[k] end
        end
        return true
    end
    return false
end

loadConfig()

-- 4. themes
local function th(a, b, c, d, e, f, g, h, i, j)
    return { bg = a, panel = b, line = c, input = d, text = e, sub = f, accent = g, off = h, danger = i, ok = j }
end

local THEMES = {
    Midnight = th(Color3.fromRGB(15,16,22), Color3.fromRGB(21,22,30), Color3.fromRGB(40,41,55), Color3.fromRGB(28,29,39), Color3.fromRGB(236,238,246), Color3.fromRGB(140,144,160), Color3.fromRGB(92,158,255), Color3.fromRGB(52,53,68), Color3.fromRGB(242,84,84), Color3.fromRGB(84,208,132)),
    Blood = th(Color3.fromRGB(20,12,14), Color3.fromRGB(28,16,18), Color3.fromRGB(58,30,34), Color3.fromRGB(38,22,24), Color3.fromRGB(248,236,238), Color3.fromRGB(166,138,142), Color3.fromRGB(232,62,62), Color3.fromRGB(66,42,45), Color3.fromRGB(255,120,90), Color3.fromRGB(196,210,120)),
    Ocean = th(Color3.fromRGB(10,18,22), Color3.fromRGB(14,25,30), Color3.fromRGB(28,50,58), Color3.fromRGB(19,34,40), Color3.fromRGB(230,244,248), Color3.fromRGB(130,156,164), Color3.fromRGB(48,200,186), Color3.fromRGB(38,58,64), Color3.fromRGB(240,110,110), Color3.fromRGB(120,220,160)),
    Mono = th(Color3.fromRGB(18,18,18), Color3.fromRGB(26,26,26), Color3.fromRGB(48,48,48), Color3.fromRGB(34,34,34), Color3.fromRGB(240,240,240), Color3.fromRGB(150,150,150), Color3.fromRGB(210,210,210), Color3.fromRGB(60,60,60), Color3.fromRGB(230,90,90), Color3.fromRGB(140,210,140)),
    Neon = th(Color3.fromRGB(12,10,24), Color3.fromRGB(18,15,34), Color3.fromRGB(46,34,78), Color3.fromRGB(26,21,46), Color3.fromRGB(238,234,255), Color3.fromRGB(152,142,186), Color3.fromRGB(146,96,255), Color3.fromRGB(56,48,82), Color3.fromRGB(250,96,150), Color3.fromRGB(96,240,186)),
}
local THEME_ORDER = { "Midnight", "Blood", "Ocean", "Mono", "Neon" }
local function pal() return THEMES[cfg.theme] or THEMES.Midnight end

-- 5. remotess
local GROUPS = {
    hit = { "hit", "registerhit", "damage", "dmg" },
    punch = { "punch", "attack", "swing", "jab", "fist" },
    stomp = { "stomp", "slam", "groundslam" },
    weave = { "weave", "dodge", "sway" },
    style = { "style", "moveset", "stance" },
    dash = { "dash", "glide", "sprint" },
    connect = { "connect", "hitconnect", "lockon" },
    farm = { "respect", "bounty", "farm", "reward" },
    struggle = { "struggle", "grab", "pin" },
    throw = { "throw", "fling" },
}

local Remote = { all = {}, groups = {}, modules = {}, calls = {}, ready = false, lastScan = 0, scanned = false }
for g in pairs(GROUPS) do Remote.groups[g] = {} end
local remoteIndex = setmetatable({}, { __mode = "k" })

local function scoreOf(e)
    local s = 0
    if e.class == "RemoteEvent" then s = s + 40 elseif e.class == "UnreliableRemoteEvent" then s = s + 20 end
    return s + math.max(0, 30 - #e.name)
end

local function classify()
    for g in pairs(Remote.groups) do Remote.groups[g] = {} end
    remoteIndex = setmetatable({}, { __mode = "k" })
    for _, e in ipairs(Remote.all) do
        remoteIndex[e.inst] = e
        local low = string.lower(e.name)
        local best, bestWord = nil, nil
        for g, words in pairs(GROUPS) do
            for _, w in ipairs(words) do
                if string.find(low, w, 1, true) then
                    if not bestWord or #w > #bestWord then best, bestWord = g, w end
                    break
                end
            end
        end
        if best then
            e.group = best
            local list = Remote.groups[best]
            list[#list + 1] = e
        end
    end
    for _, list in pairs(Remote.groups) do
        table.sort(list, function(a, b) return scoreOf(a) > scoreOf(b) end)
    end
end

local function scanRemotes(force)
    local now = os.clock()
    if not force and Remote.scanned and now - Remote.lastScan < 2 then return end
    if now - Remote.lastScan < 0.1 then return end
    Remote.lastScan = now
    Remote.scanned = true
    local remotes, modules = {}, {}
    pcall(function()
        local list = RS:GetDescendants()
        if #list > 4000 then list = RS:GetChildren() end
        for _, o in ipairs(list) do
            local cls = o.ClassName
            if cls == "RemoteEvent" or cls == "RemoteFunction" or cls == "UnreliableRemoteEvent" then
                remotes[#remotes + 1] = { name = o.Name, full = o:GetFullName(), class = cls, inst = o }
            elseif cls == "ModuleScript" and #modules < 400 then
                modules[#modules + 1] = { name = o.Name, full = o:GetFullName() }
            end
        end
    end)
    table.sort(remotes, function(a, b) return a.full < b.full end)
    table.sort(modules, function(a, b) return a.full < b.full end)
    Remote.all, Remote.modules = remotes, modules
    Remote.ready = #remotes > 0
    classify()
end

local function groupRemote(group)
    local list = Remote.groups[group]
    if list and #list > 0 then return list[1] end
end

local function fireGroup(group, ...)
    local e = groupRemote(group)
    if not e then
        scanRemotes(false)
        e = groupRemote(group)
    end
    if not e then return false end
    local args, n = { ... }, select("#", ...)
    local ok = pcall(function()
        if e.class == "RemoteFunction" then e.inst:InvokeServer(table.unpack(args, 1, n))
        else e.inst:FireServer(table.unpack(args, 1, n)) end
    end)
    if ok and #Remote.calls < 120 then
        Remote.calls[#Remote.calls + 1] = { full = e.full, group = group, args = n }
    end
    return ok
end

local function blocked(key, missing)
    if cfg[key] then cfg[key] = false; themeRefresh() end
    if not warned[key] then
        warned[key] = true
        bad(key .. " stays off: " .. missing .. " not found. Use Copy dump and send the names back.")
    end
end

local function needsGroup(key, group, label)
    if groupRemote(group) then return true end
    scanRemotes(false)
    if groupRemote(group) then return true end
    blocked(key, label)
    return false
end

-- 6. screen, character, targets
local screen = { at = 0, size = Vector2.new(1280, 720) }
local function screenSize()
    local now = os.clock()
    if now - screen.at >= 0.1 then
        screen.at = now
        pcall(function()
            local cam = WS.CurrentCamera
            if cam then screen.size = cam.ViewportSize end
        end)
    end
    return screen.size
end

local function getChar()
    local ok, ch = pcall(function() return LP.Character end)
    if not ok or not ch or not ch.Parent then return nil end
    local hum = ch:FindFirstChildOfClass("Humanoid")
    local root = ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart
    if hum and root then return ch, hum, root end
end

local friendCache = { at = 0, data = {} }
local function isFriend(id)
    if not id then return false end
    if os.clock() - friendCache.at > 60 then friendCache.at = os.clock(); friendCache.data = {} end
    local c = friendCache.data[id]
    if c ~= nil then return c end
    local ok, res = pcall(function() return Players:IsFriendsWith(id) end)
    local v = ok and res == true
    friendCache.data[id] = v
    return v
end

local function isKnocked(ch, hum)
    if not ch then return false end
    local a
    pcall(function() a = ch:GetAttribute("Knocked") or ch:GetAttribute("knocked") end)
    if a == true then return true end
    for _, n in ipairs({ "Knocked", "knocked", "IsKnocked", "Stunned", "stunned" }) do
        local f = ch:FindFirstChild(n)
        if f and f:IsA("BoolValue") and f.Value then return true end
    end
    local st
    pcall(function() st = hum:GetState() end)
    return st == Enum.HumanoidStateType.Physics or st == Enum.HumanoidStateType.FallingDown
end

local targets = { list = {}, at = 0 }
local function collect()
    local now = os.clock()
    if now - targets.at < 0.1 then return targets.list end
    targets.at = now
    local list = {}
    local mine = LP.Character
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP then
            local ch = pl.Character
            if ch and ch ~= mine then
                local hum = ch:FindFirstChildOfClass("Humanoid")
                local root = ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart
                if hum and root and hum.Health > 0 then
                    list[#list + 1] = { char = ch, hum = hum, root = root, player = pl, name = pl.Name, friend = isFriend(pl.UserId), knocked = isKnocked(ch, hum) }
                end
            end
        end
    end
    if cfg.includeNpcs then
        local n = 0
        pcall(function()
            for _, o in ipairs(WS:GetChildren()) do
                if n > 60 then break end
                if o ~= mine then
                    local hum = o:FindFirstChildOfClass("Humanoid")
                    local root = o:FindFirstChild("HumanoidRootPart") or o.PrimaryPart
                    if hum and root and hum.Health > 0 then
                        n = n + 1
                        list[#list + 1] = { char = o, hum = hum, root = root, npc = true, name = o.Name, friend = false, knocked = isKnocked(o, hum) }
                    end
                end
            end
        end)
    end
    targets.list = list
    return list
end

local function nearest(maxDist, skipKnocked, skipFriends)
    local _, _, mine = getChar()
    if not mine then return nil end
    local best, bestD = nil, maxDist or math.huge
    for _, t in ipairs(collect()) do
        local ok, d = pcall(function() return (t.root.Position - mine.Position).Magnitude end)
        if ok and d and d <= bestD then
            if not (skipKnocked and t.knocked) and not (skipFriends and t.friend) then
                best, bestD = t, d
                t.dist = d
            end
        end
    end
    return best
end

-- 7. hitbox, headless, fov, glide
local hitbox = { saved = {}, boxes = {}, smart = 0 }

local function dropBoxes()
    for _, b in ipairs(hitbox.boxes) do pcall(function() b:Destroy() end) end
    hitbox.boxes = {}
end

local function restoreHitbox()
    for part, d in pairs(hitbox.saved) do
        if part and part.Parent then
            pcall(function() part.Size = d.size end)
            pcall(function() part.Transparency = d.trans end)
            pcall(function() part.CanCollide = d.collide end)
        end
    end
    hitbox.saved = {}
    dropBoxes()
end

local function applyHitbox(size)
    local ch = getChar()
    if not ch then return false end
    local root = ch:FindFirstChild("HumanoidRootPart")
    if not root then return false end
    if not hitbox.saved[root] then
        hitbox.saved[root] = { size = root.Size, trans = root.Transparency, collide = root.CanCollide }
    end
    local box = math.clamp(size or 8, 2, 20)
    pcall(function() root.Size = Vector3.new(box, box, box) end)
    pcall(function() root.Transparency = 1 end)
    pcall(function() root.CanCollide = false end)
    if cfg.showHitbox then
        local found = false
        for _, b in ipairs(hitbox.boxes) do
            if b.Parent and b.Adornee == root then found = true; pcall(function() b.Size = Vector3.new(box, box, box) end) end
        end
        if not found then
            local ok, b = pcall(function()
                local item = Instance.new("BoxHandleAdornment")
                item.Name = "BalenciBox"
                item.Adornee = root
                item.AlwaysOnTop = true
                item.ZIndex = 5
                item.Transparency = 0.55
                item.Color3 = pal().accent
                item.Size = Vector3.new(box, box, box)
                item.Parent = ch
                return item
            end)
            if ok and b then hitbox.boxes[#hitbox.boxes + 1] = b end
        end
    else
        dropBoxes()
    end
    return true
end

local function drawOnly() local ch = getChar(); if not ch then return end; local root = ch:FindFirstChild("HumanoidRootPart"); if not root then return end; for _, b in ipairs(hitbox.boxes) do if b.Parent and b.Adornee == root then return end end; local ok, box = pcall(function() local item = Instance.new("BoxHandleAdornment"); item.Name = "BalenciBox"; item.Adornee = root; item.AlwaysOnTop = true; item.ZIndex = 5; item.Transparency = 0.6; item.Color3 = pal().accent; item.Size = root.Size; item.Parent = ch; return item end); if ok and box then hitbox.boxes[#hitbox.boxes + 1] = box end end
local headSaved = {}
local function applyHeadless(on)
    local ch = getChar()
    if not ch then return false end
    local head = ch:FindFirstChild("Head")
    if not head then return false end
    if on then
        if headSaved[head] == nil then headSaved[head] = head.Transparency end
        pcall(function() head.Transparency = 1 end)
        for _, c in ipairs(head:GetChildren()) do
            if c:IsA("Decal") or c:IsA("Texture") then pcall(function() c.Transparency = 1 end) end
        end
    else
        if headSaved[head] ~= nil then pcall(function() head.Transparency = headSaved[head] end) end
        for _, c in ipairs(head:GetChildren()) do
            if c:IsA("Decal") or c:IsA("Texture") then pcall(function() c.Transparency = 0 end) end
        end
        headSaved = {}
    end
    return true
end

local camFov = nil
local function fovRecover()
    local cam = WS.CurrentCamera
    if not cam then return end
    if camFov == nil then camFov = cam.FieldOfView end
    if math.abs(cam.FieldOfView - 70) > 2 then pcall(function() cam.FieldOfView = 70 end) end
end

local glide = { last = 0 }
local function dodge(power)
    local ch, hum, root = getChar()
    if not ch or not hum or not root then return false end
    local dir = hum.MoveDirection
    if dir.Magnitude < 0.1 then
        local t = nearest(20, false, cfg.ignoreFriends)
        if t then
            local d = root.Position - t.root.Position
            dir = Vector3.new(d.X, 0, d.Z)
        end
    end
    if dir.Magnitude < 0.1 then dir = Vector3.new(1, 0, 0) end
    dir = dir.Unit
    local ok, body = pcall(function()
        local bv = Instance.new("BodyVelocity")
        bv.Name = "BalenciGlide"
        bv.MaxForce = Vector3.new(40000, 0, 40000)
        bv.Velocity = dir * power
        bv.Parent = root
        return bv
    end)
    if not ok or not body then return false end
    task.delay(0.12, function() pcall(function() body:Destroy() end) end)
    return true
end

-- 8. fist, attacks, style
local FIST_WORDS = { "fist", "punch", "hand", "glove", "knuckle" }
local function findFist()
    local ch = getChar()
    if not ch then return nil end
    for _, t in ipairs(ch:GetChildren()) do
        if t:IsA("Tool") then return t end
    end
    local bag = LP:FindFirstChildOfClass("Backpack")
    if bag then
        for _, t in ipairs(bag:GetChildren()) do
            if t:IsA("Tool") then
                local low = string.lower(t.Name)
                for _, w in ipairs(FIST_WORDS) do
                    if string.find(low, w, 1, true) then return t end
                end
            end
        end
    end
end

local atk = { last = 0, refire = 0, inRefire = false }
local function gap()
    local s = tonumber(cfg.punchSpeed) or 1.7
    if s < 0.5 then s = 0.5 end
    return math.max(0.03, 0.35 / s)
end

local function face(root, other)
    pcall(function()
        local goal = Vector3.new(other.Position.X, root.Position.Y, other.Position.Z)
        if (goal - root.Position).Magnitude > 0.1 then root.CFrame = CFrame.lookAt(root.Position, goal) end
    end)
end

local function attack(target)
    local now = os.clock()
    if now - atk.last < gap() then return false end
    local ch, hum, root = getChar()
    if not ch or not hum then return false end
    if isKnocked(ch, hum) and not cfg.hitThroughStun then return false end
    atk.last = now
    local tr = target and target.root or nil
    if tr and root then face(root, tr) end

    local fired = false
    if cfg.silentPunch then fired = fireGroup("hit", tr) or fireGroup("punch", tr) end
    local tool = findFist()
    if tool then
        if tool.Parent ~= ch then pcall(function() hum:EquipTool(tool) end) end
        pcall(function() tool:Activate() end)
        fired = true
    end
    if not fired then fired = fireGroup("punch", tr) or fireGroup("hit", tr) end
    if not fired and not warned.attack then
        warned.attack = true
        bad("attack path missing: no fist tool and no punch/hit remote. Use Copy dump.")
    end
    return fired
end

local function stompAttack(target)
    local now = os.clock()
    if now - atk.last < 0.35 / math.max(0.5, tonumber(cfg.punchSpeed) or 1) then return false end
    atk.last = now
    local ok = fireGroup("stomp", target and target.root or nil)
    local tool = findFist()
    if tool then pcall(function() tool:Activate() end); ok = true end
    return ok
end

local function applyStyle(style)
    if not style or style == "" then return false end
    local list = Remote.groups.style
    if not list or #list == 0 then scanRemotes(false); list = Remote.groups.style end
    if not list or #list == 0 then
        if not warned.style then
            warned.style = true
            bad("style remote not found. Style Changer waits for the dump names.")
        end
        return false
    end
    for _, e in ipairs(list) do
        local ok = pcall(function()
            if e.class == "RemoteFunction" then e.inst:InvokeServer(style) else e.inst:FireServer(style) end
        end)
        if ok then return true end
    end
    return false
end

-- 9. styles
local STYLE_FALLBACK = { "Amateur", "Baddie", "Slap Boxer", "Boxer", "YN", "Striker", "Peek A Boo", "Bones", "Squabble", "Stud", "Philly", "Jaw Breaker", "CRASH OUT", "Muay Thai", "Hawk", "Hitman", "Dukes", "Heavy Hiter", "Kicker", "Ninja", "Karate", "SAVAGE", "Aggressive", "Jeet Kune Do", "Bo Staff" }
local styles = { list = {}, source = "fallback", at = 0 }

local function discoverStyles()
    local now = os.clock()
    if now - styles.at < 5 then return styles.list end
    styles.at = now
    local found = {}
    local ok, res = pcall(function()
        for _, e in ipairs(Remote.groups.style or {}) do
            if e.class == "RemoteFunction" then return e.inst:InvokeServer() end
        end
    end)
    if ok and type(res) == "table" then
        for _, v in pairs(res) do
            if type(v) == "string" then found[#found + 1] = v
            elseif type(v) == "table" and type(v.Name) == "string" then found[#found + 1] = v.Name end
        end
    end
    if #found == 0 then
        pcall(function()
            local holder = LP:FindFirstChild("Styles") or LP:FindFirstChild("style")
            if holder then
                for _, v in ipairs(holder:GetChildren()) do
                    if v:IsA("StringValue") then found[#found + 1] = v.Name end
                end
            end
        end)
    end
    if #found > 0 then
        table.sort(found)
        styles.list, styles.source = found, "runtime"
    else
        styles.list, styles.source = STYLE_FALLBACK, "fallback"
    end
    return styles.list
end

discoverStyles()

-- 10. respect, farm, servers
local respect = { parts = {}, at = 0 }
local function respectParts()
    if os.clock() - respect.at < 5 then return respect.parts end
    respect.at = os.clock()
    local parts = {}
    pcall(function()
        for _, o in ipairs(WS:GetDescendants()) do
            if #parts >= 20 then break end
            local low = string.lower(o.Name)
            if (o:IsA("BasePart") or o:IsA("MeshPart")) and (string.find(low, "respect", 1, true) or string.find(low, "pad", 1, true)) then
                parts[#parts + 1] = o
            end
        end
    end)
    respect.parts = parts
    return parts
end

local function touchPart(part)
    local _, _, root = getChar()
    local fire = firetouchinterest or (syn and syn.firetouchinterest)
    if not root or not part or not fire then return false end
    return pcall(function()
        fire(root, part, 0)
        task.wait(0.05)
        fire(root, part, 1)
    end)
end

local function respectFarm()
    if not cfg.respectFarm then return end
    local parts = respectParts()
    if #parts == 0 then
        blocked("respectFarm", "a part or pad with 'respect' or 'pad' in its name (or firetouchinterest)")
        return
    end
    for _, p in ipairs(parts) do
        if touchPart(p) then return end
    end
end

local function tpUnder(target)
    local _, _, root = getChar()
    if not root or not target or not target.root then return false end
    return pcall(function() root.CFrame = target.root.CFrame * CFrame.new(0, -2.6, 0) end)
end

local hop = { at = 0 }
local function proServerHop()
    if os.clock() - hop.at < 20 then return end
    hop.at = os.clock()
    cfg.proServerTp = false
    local ok, err = pcall(function()
        local body = game:HttpGet("https://games.roblox.com/v1/games/" .. PLACE .. "/servers/Public?sortOrder=Desc&limit=100")
        local data = Http:JSONDecode(body)
        local best, bestN = nil, -1
        for _, s in ipairs(data.data or {}) do
            local playing = s.playing or 0
            if s.id ~= game.JobId and playing > bestN and playing < (s.maxPlayers or 999) then best, bestN = s, playing end
        end
        if not best then error("no other public server with a free slot", 0) end
        TPS:TeleportToPlaceInstance(PLACE, best.id)
    end)
    if ok then log("pro server teleport started") else bad("pro server teleport failed: " .. tostring(err)) end
    themeRefresh()
end

-- 11. namecall hook
local hook = { on = false, orig = nil }
local function multFor(group)
    local m
    if group == "stomp" then m = tonumber(cfg.stompMult) or 1 else m = (tonumber(cfg.hitMult) or 1) * (tonumber(cfg.punchMult) or 1) end
    if cfg.critBoost then m = m * 1.25 end
    return m
end

local function hookBody(self, args, n)
    local method
    pcall(function() method = getnamecallmethod() end)
    if method ~= "FireServer" and method ~= "InvokeServer" then return end
    local e = remoteIndex[self]
    if not e then return end
    if #Remote.calls < 120 then
        local types = {}
        for i = 1, math.min(n, 6) do types[i] = type(args[i]) end
        Remote.calls[#Remote.calls + 1] = { full = e.full, group = e.group or "?", args = n, types = table.concat(types, ",") }
    end
    local m = multFor(e.group)
    if m ~= 1 then
        for i = 1, n do if type(args[i]) == "number" then args[i] = args[i] * m end end
    end
    if cfg.noAttackDelay and (e.group == "hit" or e.group == "punch") and not atk.inRefire then
        if os.clock() - atk.refire > 0.03 then
            atk.refire = os.clock()
            local snap = {}
            for i = 1, n do snap[i] = args[i] end
            task.delay(0.03, function()
                if not run.active or not cfg.noAttackDelay then return end
                atk.inRefire = true
                pcall(function() e.inst:FireServer(table.unpack(snap, 1, n)) end)
                atk.inRefire = false
            end)
        end
    end
end

local function onNamecall(self, ...)
    if not hook.orig then return end
    local n = select("#", ...)
    local args = { ... }
    pcall(hookBody, self, args, n)
    local numeric = false
    for i = 1, n do if type(args[i]) == "number" then numeric = true; break end end
    if numeric then return hook.orig(self, table.unpack(args, 1, n)) end
    return hook.orig(self, ...)
end

local function installHook()
    if not (hookmetamethod and getnamecallmethod) then return false end
    local ok = pcall(function() hook.orig = hookmetamethod(game, "__namecall", onNamecall) end)
    hook.on = ok and hook.orig ~= nil
    return hook.on
end

local function removeHook()
    if not hook.on then return end
    pcall(function() hookmetamethod(game, "__namecall", hook.orig) end)
    pcall(function() if restorefunction then restorefunction(onNamecall) end end)
    hook.on = false
end

-- 12. dump
local function dumpText()
    local L = {}
    local function add(s) L[#L + 1] = s end
    local executor = "unknown"
    pcall(function() if identifyexecutor then executor = tostring(select(1, identifyexecutor())) end end)
    add("===== BALENCI DUMP =====")
    add("build: " .. NAME .. " " .. VER .. " (" .. BID .. ")")
    add("place: " .. PLACE .. " | job: " .. tostring(game.JobId))
    add("executor: " .. executor)
    add("styles: " .. #styles.list .. " (" .. styles.source .. ")")
    add("")
    add("--- REMOTES (" .. #Remote.all .. ") ---")
    for _, e in ipairs(Remote.all) do add(e.class .. " | " .. e.full) end
    add("")
    add("--- MATCHED ---")
    for _, g in ipairs({ "hit", "punch", "stomp", "weave", "style", "dash", "connect", "farm", "struggle", "throw" }) do
        local e = groupRemote(g)
        add(g .. " -> " .. (e and e.full or "NONE"))
    end
    add("")
    add("--- MODULES IN REPLICATEDSTORAGE (" .. #Remote.modules .. ") ---")
    for _, e in ipairs(Remote.modules) do add(e.full) end
    add("")
    add("--- CHARACTER ---")
    local ch, hum, root = getChar()
    if ch then
        add("character: " .. ch:GetFullName())
        add("humanoid: " .. (hum and hum:GetFullName() or "none"))
        add("root: " .. (root and root:GetFullName() or "none"))
        local tool = findFist()
        add("fist tool: " .. (tool and tool:GetFullName() or "none"))
    else
        add("character: none")
    end
    add("")
    add("--- CALLS SEEN (" .. #Remote.calls .. ") ---")
    for _, c in ipairs(Remote.calls) do
        add(string.format("%s | group=%s | args=%s | types=%s", c.full, tostring(c.group), tostring(c.args), tostring(c.types or "?")))
    end
    add("")
    add("--- WATCHED VALUES ---")
    local keys = {}
    for k in pairs(cfg) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do add(k .. " = " .. tostring(cfg[k])) end
    add("===== END =====")
    return table.concat(L, "\n")
end

local function copyDump()
    local text = dumpText()
    local ok = pcall(function()
        if not setclipboard then error("setclipboard missing", 0) end
        setclipboard(text)
    end)
    if ok then log("dump copied (" .. #text .. " bytes)") else bad("setclipboard missing, dump printed"); print(text) end
    return ok
end

-- 13. UI
local ui = { built = false }
local menuVisible = true
local binding = false

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props or {}) do
        if k ~= "Parent" then pcall(function() o[k] = v end) end
    end
    if parent then o.Parent = parent end
    return o
end

local function round(o, r) mk("UICorner", { CornerRadius = UDim.new(0, r or 6) }, o) end
local function edge(o, color) mk("UIStroke", { Color = color or pal().line, Thickness = 1 }, o) end

local function toast(text, isError)
    if not ui.toast then return end
    pcall(function()
        ui.toast.Text = tostring(text)
        ui.toast.TextColor3 = isError and pal().danger or pal().ok
        ui.toast.Visible = true
    end)
    if ui.token then pcall(function() task.cancel(ui.token) end) end
    ui.token = task.delay(2.5, function() if ui.toast then pcall(function() ui.toast.Visible = false end) end end)
end

local pickers = {}

local function makeToggle(parent, order, label, key, onChange)
    local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = pal().input, BorderSizePixel = 0, LayoutOrder = order }, parent)
    round(row, 6)
    local text = mk("TextLabel", { Size = UDim2.new(1, -58, 1, 0), Position = UDim2.new(0, 8, 0, 0), BackgroundTransparency = 1, Text = label, TextColor3 = pal().text, Font = Enum.Font.GothamMedium, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)
    local track = mk("Frame", { Size = UDim2.new(0, 34, 0, 18), Position = UDim2.new(1, -42, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = pal().off, BorderSizePixel = 0 }, row)
    round(track, 9)
    local knob = mk("Frame", { Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(0, 2, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Color3.fromRGB(245, 245, 250), BorderSizePixel = 0 }, track)
    round(knob, 7)
    local btn = mk("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "" }, row)
    local function refresh()
        local on = cfg[key] and true or false
        pcall(function()
            row.BackgroundColor3 = pal().input
            text.TextColor3 = pal().text
            track.BackgroundColor3 = on and pal().accent or pal().off
            knob.Position = on and UDim2.new(0, 18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
        end)
    end
    refreshers[#refreshers + 1] = refresh
    refresh()
    bind(btn.MouseButton1Click, function()
        cfg[key] = not cfg[key]
        refresh()
        if onChange then pcall(onChange, cfg[key]) end
    end)
    return { refresh = refresh }
end

local function makeSlider(parent, order, label, key, min, max, step)
    local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = pal().input, BorderSizePixel = 0, LayoutOrder = order }, parent)
    round(row, 6)
    local text = mk("TextLabel", { Size = UDim2.new(0.7, 0, 0, 16), Position = UDim2.new(0, 8, 0, 3), BackgroundTransparency = 1, Text = label, TextColor3 = pal().text, Font = Enum.Font.GothamMedium, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, row)
    local value = mk("TextLabel", { Size = UDim2.new(0.3, -8, 0, 16), Position = UDim2.new(0.7, 0, 0, 3), BackgroundTransparency = 1, Text = tostring(cfg[key]), TextColor3 = pal().accent, Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right }, row)
    local bar = mk("Frame", { Size = UDim2.new(1, -16, 0, 14), Position = UDim2.new(0, 8, 0, 20), BackgroundColor3 = pal().panel, BorderSizePixel = 0 }, row)
    round(bar, 4)
    local fill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = pal().accent, BorderSizePixel = 0 }, bar)
    round(fill, 4)
    local function show()
        local v = tonumber(cfg[key]) or min
        local a = math.clamp((v - min) / math.max(max - min, 0.0001), 0, 1)
        pcall(function() fill.Size = UDim2.new(a, 0, 1, 0); value.Text = tostring(v) end)
    end
    local function refresh()
        pcall(function()
            row.BackgroundColor3 = pal().input
            text.TextColor3 = pal().text
            value.TextColor3 = pal().accent
            bar.BackgroundColor3 = pal().panel
            fill.BackgroundColor3 = pal().accent
        end)
        show()
    end
    refreshers[#refreshers + 1] = refresh
    refresh()
    local dragging = false
    local function setFromX(x)
        local w = bar.AbsoluteSize.X
        if w <= 0 then return end
        local a = math.clamp((x - bar.AbsolutePosition.X) / w, 0, 1)
        local v = min + (max - min) * a
        v = math.floor(v / step + 0.5) * step
        cfg[key] = math.max(min, math.min(max, v))
        show()
    end
    bind(bar.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromX(input.Position.X)
        end
    end)
    bind(UIS.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            setFromX(input.Position.X)
        end
    end)
    bind(UIS.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
    return { refresh = refresh }
end

local function makePicker(parent, order, label, key, options, onPick)
    local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = pal().input, BorderSizePixel = 0, LayoutOrder = order }, parent)
    round(row, 6)
    local text = mk("TextLabel", { Size = UDim2.new(0.5, -8, 1, 0), Position = UDim2.new(0, 8, 0, 0), BackgroundTransparency = 1, Text = label, TextColor3 = pal().text, Font = Enum.Font.GothamMedium, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, row)
    local btn = mk("TextButton", { Size = UDim2.new(0.5, -8, 1, -8), Position = UDim2.new(0.5, 0, 0, 4), BackgroundColor3 = pal().panel, BorderSizePixel = 0, Text = "", AutoButtonColor = false }, row)
    round(btn, 4)
    local value = mk("TextLabel", { Size = UDim2.new(1, -8, 1, 0), BackgroundTransparency = 1, Text = tostring(cfg[key]), TextColor3 = pal().accent, Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd }, btn)
    local state = { options = options or {} }
    local function refresh()
        pcall(function()
            row.BackgroundColor3 = pal().input
            text.TextColor3 = pal().text
            btn.BackgroundColor3 = pal().panel
            value.TextColor3 = pal().accent
            value.Text = tostring(cfg[key])
        end)
    end
    local function cycle(delta)
        local list = state.options
        if #list == 0 then return end
        local index = 1
        for i, o in ipairs(list) do if tostring(o) == tostring(cfg[key]) then index = i; break end end
        index = index + delta
        if index > #list then index = 1 elseif index < 1 then index = #list end
        cfg[key] = list[index]
        refresh()
        if onPick then pcall(onPick, cfg[key]) end
    end
    bind(btn.MouseButton1Click, function() cycle(1) end)
    refreshers[#refreshers + 1] = refresh
    refresh()
    local entry = { refresh = refresh, cycle = cycle, setOptions = function(list) state.options = list or {}; refresh() end }
    pickers[key] = entry
    return entry
end

local function makeButton(parent, order, label, onClick)
    local row = mk("TextButton", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = pal().accent, BorderSizePixel = 0, Text = "", AutoButtonColor = false, LayoutOrder = order }, parent)
    round(row, 6)
    local text = mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = label, TextColor3 = pal().bg, Font = Enum.Font.GothamBold, TextSize = 11 }, row)
    local function refresh()
        pcall(function() row.BackgroundColor3 = pal().accent; text.TextColor3 = pal().bg end)
    end
    refreshers[#refreshers + 1] = refresh
    refresh()
    bind(row.MouseButton1Click, function() if onClick then pcall(onClick) end end)
    return { refresh = refresh }
end

local function makeHeader(parent, order, label)
    local text = mk("TextLabel", { Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = string.upper(label), TextColor3 = pal().sub, Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order }, parent)
    refreshers[#refreshers + 1] = function() pcall(function() text.TextColor3 = pal().sub end) end
end

local PAGES = {
    { name = "Combat", rows = {
        { "header", "Combat" },
        { "toggle", "Auto Light Tap", "autoLightTap" },
        { "toggle", "Auto Weave", "autoWeave" },
        { "toggle", "Kill Aura", "killAura" },
        { "slider", "Kill Aura Radius", "auraRadius", 6, 60, 1 },
        { "toggle", "Ignore Knocked", "ignoreKnocked" },
        { "toggle", "Ignore Friends", "ignoreFriends" },
        { "toggle", "Auto Stomp", "autoStomp" },
        { "toggle", "No Attack Delay", "noAttackDelay" },
        { "toggle", "No Weave Delay", "noWeaveDelay" },
        { "toggle", "No Weave Stun", "noWeaveStun" },
        { "toggle", "Hitbox Expander", "hitboxExpander" },
        { "slider", "Hitbox Size", "hitboxSize", 2, 20, 1 },
        { "toggle", "Show Hitbox", "showHitbox" },
        { "toggle", "SmartBox", "smartBox" },
        { "toggle", "Crit Boost", "critBoost" },
        { "slider", "Hit Multiplier", "hitMult", 1, 10, 0.5 },
        { "slider", "Stomp Multiplier", "stompMult", 1, 10, 0.5 },
        { "slider", "Punch Multiplier", "punchMult", 1, 10, 0.5 },
        { "slider", "Punch Speed", "punchSpeed", 0.5, 5, 0.1 },
        { "slider", "Down Hit Speed", "downHitSpeed", 0.5, 5, 0.1 },
        { "toggle", "Silent Punch", "silentPunch" },
        { "toggle", "Hit Through Stun", "hitThroughStun" },
        { "toggle", "Headless", "headless" },
        { "toggle", "Always Equip Fist", "alwaysFist" },
        { "toggle", "Auto Win Struggle", "autoWinStruggle" },
        { "toggle", "Player Throw", "playerThrow" },
    } },
    { name = "Move", rows = {
        { "header", "Movement" },
        { "toggle", "Fast Weave", "fastWeave" },
        { "toggle", "Weave Glide", "weaveGlide" },
        { "slider", "Glide Power", "glidePower", 2, 14, 0.5 },
        { "toggle", "LoopSpeed", "loopSpeed" },
        { "slider", "Loop Speed Value", "loopSpeedValue", 16, 120, 1 },
        { "header", "Utility" },
        { "toggle", "Auto Connect", "autoConnect" },
        { "toggle", "Auto Farm", "autoFarm" },
        { "toggle", "Farm Nearest Target", "farmNearest" },
        { "toggle", "TP Under Target", "farmTpUnder" },
        { "toggle", "Farm Ignore Friends", "farmIgnoreFriends" },
        { "toggle", "Include NPCs", "includeNpcs" },
        { "toggle", "Respect Farm", "respectFarm" },
        { "button", "Pro Server Teleport", "proServerTp" },
        { "toggle", "FOV Recovery", "fovRecovery" },
        { "header", "Style" },
        { "stylepicker", "Style", "styleName" },
        { "toggle", "Auto Apply Style", "styleChanger" },
    } },
    { name = "Hub", rows = {
        { "header", "Look" },
        { "themepicker", "Theme", "theme" },
        { "keybind", "Menu Key", "menuKey" },
        { "toggle", "Show Toggle Button", "toggleVisible" },
        { "header", "Config" },
        { "button", "Save Config", "save" },
        { "button", "Load Config", "load" },
        { "header", "Data" },
        { "button", "Copy dump", "dump" },
        { "button", "Unload Script", "unload" },
        { "info", "version", NAME .. " " .. VER },
    } },
}

local function setMenu(v)
    menuVisible = v
    if ui.panel then pcall(function() ui.panel.Visible = menuVisible end) end
end

local function startBind()
    binding = true
    toast("Press any key to set the menu key", false)
end

local function buildPage(parent, page, shown)
    local frame = mk("ScrollingFrame", {
        Size = UDim2.new(1, -12, 1, -8), Position = UDim2.new(0, 6, 0, 4),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
        ScrollBarImageColor3 = pal().accent, CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = shown,
    }, parent)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5) }, frame)
    for i, row in ipairs(page.rows) do
        local kind, a, b, c, d, e = row[1], row[2], row[3], row[4], row[5], row[6]
        if kind == "header" then
            makeHeader(frame, i, a)
        elseif kind == "toggle" then
            makeToggle(frame, i, a, b)
        elseif kind == "slider" then
            makeSlider(frame, i, a, b, c, d, e)
        elseif kind == "button" then
            if b == "save" then
                makeButton(frame, i, a, function() toast(saveConfig() and "Config saved" or "Config save failed", not saveConfig and false) end)
            elseif b == "load" then
                makeButton(frame, i, a, function()
                    local ok = loadConfig()
                    if pickers.styleName then pickers.styleName.setOptions(styles.list) end
                    if pickers.theme then pickers.theme.setOptions(THEME_ORDER) end
                    themeRefresh()
                    toast(ok and "Config loaded" or "No config file", not ok)
                end)
            elseif b == "dump" then
                makeButton(frame, i, a, function()
                    local ok = copyDump()
                    toast(ok and "Dump copied to clipboard" or "Clipboard missing, dump in console", not ok)
                end)
            elseif b == "unload" then
                makeButton(frame, i, a, function() toast("Unloading", false); task.delay(0.1, function() pcall(UnloadScript) end) end)
            elseif b == "proServerTp" then
                makeButton(frame, i, a, function() cfg.proServerTp = true; proServerHop() end)
            else
                makeButton(frame, i, a, function() end)
            end
        elseif kind == "themepicker" then
            makePicker(frame, i, a, b, THEME_ORDER, function(theme)
                cfg.theme = theme
                themeRefresh()
                if ui.panel then pcall(function() ui.panel.BackgroundColor3 = pal().panel end) end
            end)
        elseif kind == "stylepicker" then
            local p = makePicker(frame, i, a, b, styles.list, function(style)
                if applyStyle(style) then toast("Style sent: " .. tostring(style), false) else toast("Style remote not found yet", true) end
            end)
            p.setOptions(styles.list)
            pickers.styleName = p
        elseif kind == "keybind" then
            local rowFrame = mk("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = pal().input, BorderSizePixel = 0, LayoutOrder = i }, frame)
            round(rowFrame, 6)
            mk("TextLabel", { Size = UDim2.new(0.5, -8, 1, 0), Position = UDim2.new(0, 8, 0, 0), BackgroundTransparency = 1, Text = a, TextColor3 = pal().text, Font = Enum.Font.GothamMedium, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, rowFrame)
            local keyLabel = mk("TextButton", { Size = UDim2.new(0.5, -8, 1, -8), Position = UDim2.new(0.5, 0, 0, 4), BackgroundColor3 = pal().panel, BorderSizePixel = 0, Text = tostring(cfg.menuKey), TextColor3 = pal().accent, Font = Enum.Font.GothamSemibold, TextSize = 11, AutoButtonColor = false }, rowFrame)
            round(keyLabel, 4)
            refreshers[#refreshers + 1] = function()
                pcall(function()
                    rowFrame.BackgroundColor3 = pal().input
                    keyLabel.BackgroundColor3 = pal().panel
                    keyLabel.TextColor3 = pal().accent
                    if not binding then keyLabel.Text = tostring(cfg.menuKey) end
                end)
            end
            bind(keyLabel.MouseButton1Click, startBind)
            ui.keyLabel = keyLabel
        elseif kind == "info" then
            mk("TextLabel", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = b, TextColor3 = pal().sub, Font = Enum.Font.Gotham, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i }, frame)
        end
    end
    return frame
end

local function draggable(frame)
    local dragging, startPos, startInput, moved = false, nil, nil, false
    bind(frame.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, moved, startInput, startPos = true, false, input.Position, frame.Position
        end
    end)
    bind(frame.InputChanged, function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            startInput = input.Position
        end
    end)
    bind(frame.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
    bind(UIS.InputChanged, function(input)
        if not dragging or not startPos then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local ok, delta = pcall(function() return input.Position - startInput end)
        if not ok then return end
        if math.abs(delta.X) > 2 or math.abs(delta.Y) > 2 then moved = true end
        pcall(function()
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end)
    end)
    return function() return moved end
end

local function buildUI()
    local parent = nil
    if gethui then pcall(function() parent = gethui() end) end
    if not parent then pcall(function() parent = CoreGui end) end
    if not parent then parent = LP:FindFirstChildOfClass("PlayerGui") end
    if not parent then return false end

    local gui = mk("ScreenGui", { Name = "BalenciGui", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50 }, parent)
    ui.gui = gui
    local holder = mk("Frame", { Name = "Holder", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1 }, gui); local scale = mk("UIScale", { Scale = 1 }, holder); ui.holder = holder
    ui.scale = scale
    local function fit()
        local v = screenSize()
        pcall(function() scale.Scale = math.clamp(math.min(v.Y / 640, v.X / 400), 0.7, 1.15) end)
    end
    fit()
    bind(UIS.InputChanged, fit)

    local panel = mk("Frame", { Name = "Panel", Size = UDim2.new(0, 320, 0, 420), Position = UDim2.new(0, 16, 0, 90), BackgroundColor3 = pal().panel, BorderSizePixel = 0, ClipsDescendants = true, Active = true }, holder)
    round(panel, 10)
    local panelStroke = mk("UIStroke", { Color = pal().line, Thickness = 1 }, panel)
    ui.panel = panel
    ui.panelStroke = panelStroke
    draggable(panel)

    local title = mk("TextLabel", { Size = UDim2.new(1, -90, 0, 22), Position = UDim2.new(0, 12, 0, 6), BackgroundTransparency = 1, Text = NAME .. "  " .. VER, TextColor3 = pal().text, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, panel)
    local status = mk("TextLabel", { Size = UDim2.new(1, -90, 0, 12), Position = UDim2.new(0, 12, 0, 24), BackgroundTransparency = 1, Text = "starting", TextColor3 = pal().sub, Font = Enum.Font.Gotham, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, panel)
    ui.status = status

    local closeBtn = mk("TextButton", { Size = UDim2.new(0, 24, 0, 24), Position = UDim2.new(1, -66, 0, 6), BackgroundTransparency = 1, Text = "X", TextColor3 = pal().sub, Font = Enum.Font.GothamBold, TextSize = 12 }, panel)
    bind(closeBtn.MouseButton1Click, function() setMenu(false) end)

    local hideBtn = mk("TextButton", { Size = UDim2.new(0, 34, 0, 24), Position = UDim2.new(1, -38, 0, 6), BackgroundTransparency = 1, Text = "v", TextColor3 = pal().sub, Font = Enum.Font.GothamBold, TextSize = 12 }, panel)
    local collapsed = false
    bind(hideBtn.MouseButton1Click, function()
        collapsed = not collapsed
        pcall(function()
            panel.Size = collapsed and UDim2.new(0, 320, 0, 40) or UDim2.new(0, 320, 0, 420)
            for _, ch in ipairs(panel:GetChildren()) do
                if ch ~= title and ch ~= status and ch ~= closeBtn and ch ~= hideBtn and ch ~= panelStroke then
                    ch.Visible = not collapsed
                end
            end
        end)
    end)

    local tabs = mk("Frame", { Size = UDim2.new(1, -16, 0, 26), Position = UDim2.new(0, 8, 0, 40), BackgroundTransparency = 1 }, panel)
    mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, tabs)
    local content = mk("Frame", { Size = UDim2.new(1, 0, 1, -74), Position = UDim2.new(0, 0, 0, 70), BackgroundTransparency = 1 }, panel)

    local pages = {}
    for index, page in ipairs(PAGES) do
        pages[page.name] = buildPage(content, page, index == 1)
    end

    for index, page in ipairs(PAGES) do
        local btn = mk("TextButton", { Size = UDim2.new(1 / #PAGES, -3, 1, 0), BackgroundColor3 = index == 1 and pal().accent or pal().input, BorderSizePixel = 0, Text = page.name, TextColor3 = index == 1 and pal().bg or pal().sub, Font = Enum.Font.GothamSemibold, TextSize = 10, LayoutOrder = index, AutoButtonColor = false }, tabs)
        round(btn, 5)
        bind(btn.MouseButton1Click, function()
            for name, frame in pairs(pages) do pcall(function() frame.Visible = name == page.name end) end
            for _, ch in ipairs(tabs:GetChildren()) do
                if ch:IsA("TextButton") then
                    pcall(function()
                        ch.BackgroundColor3 = ch == btn and pal().accent or pal().input
                        ch.TextColor3 = ch == btn and pal().bg or pal().sub
                    end)
                end
            end
        end)
    end

    local toastLabel = mk("TextLabel", { Size = UDim2.new(1, -16, 0, 14), Position = UDim2.new(0, 8, 1, -20), BackgroundTransparency = 1, Text = "", TextColor3 = pal().ok, Font = Enum.Font.GothamMedium, TextSize = 9, Visible = false, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, panel)
    ui.toast = toastLabel

    local toggleBtn = mk("TextButton", { Name = "BalenciToggle", Size = UDim2.new(0, 46, 0, 46), Position = UDim2.new(0, 16, 0, 30), BackgroundColor3 = pal().accent, BorderSizePixel = 0, Text = "B", TextColor3 = pal().bg, Font = Enum.Font.GothamBold, TextSize = 18, AutoButtonColor = false, Visible = cfg.toggleVisible }, holder)
    round(toggleBtn, 23)
    edge(toggleBtn, pal().line)
    ui.toggleButton = toggleBtn
    local moved = draggable(toggleBtn)
    bind(toggleBtn.MouseButton1Click, function()
        if moved() then return end
        setMenu(not menuVisible)
    end)

    refreshers[#refreshers + 1] = function()
        pcall(function()
            panel.BackgroundColor3 = pal().panel
            panelStroke.Color = pal().line
            title.TextColor3 = pal().text
            status.TextColor3 = pal().sub
            closeBtn.TextColor3 = pal().sub
            hideBtn.TextColor3 = pal().sub
            toggleBtn.BackgroundColor3 = pal().accent
            toggleBtn.TextColor3 = pal().bg
            toggleBtn.Visible = cfg.toggleVisible
            for _, b in ipairs(hitbox.boxes) do pcall(function() b.Color3 = pal().accent end) end
        end)
    end

    ui.built = true
    return true
end

local function setStatus(text)
    if ui.status then pcall(function() ui.status.Text = text end) end
end

-- 14. loops
local timers = { style = 0, fov = 0, farm = 0, fist = 0 }
local last = { struggle = 0, throw = 0, connect = 0 }

local function combatTick()
    local ch, hum = getChar()
    if not ch or not hum then return end
    local target = nil
    if cfg.killAura or cfg.autoLightTap or cfg.autoStomp or cfg.autoFarm then
        target = nearest(cfg.killAura and tonumber(cfg.auraRadius) or 12, cfg.ignoreKnocked, cfg.ignoreFriends)
    end
    if cfg.killAura then
        if groupRemote("hit") or groupRemote("punch") or findFist() then
            if target then attack(target) end
        else
            blocked("killAura", "hit/punch remote or a fist tool")
        end
    end
    if cfg.autoLightTap and not cfg.killAura then
        local t = target or nearest(9, cfg.ignoreKnocked, cfg.ignoreFriends)
        if t then attack(t) end
    end
    if cfg.autoStomp then
        local t = target or nearest(8, false, cfg.ignoreFriends)
        if t and (t.knocked or cfg.silentPunch) then
            if groupRemote("stomp") or findFist() then stompAttack(t) else blocked("autoStomp", "stomp remote") end
        end
    end
    if cfg.autoWeave then
        local threat = nearest(11, false, cfg.ignoreFriends)
        if threat and os.clock() - glide.last > (cfg.fastWeave and 0.08 or 0.35) then
            glide.last = os.clock()
            dodge(18 + (tonumber(cfg.glidePower) or 4) * 4)
            if groupRemote("weave") then fireGroup("weave") end
        end
    end
    if cfg.noAttackDelay and not (groupRemote("hit") or groupRemote("punch")) then
        blocked("noAttackDelay", "hit/punch remote")
    end
    if cfg.noWeaveDelay then
        if not groupRemote("weave") then
            blocked("noWeaveDelay", "weave remote")
        elseif os.clock() - last.connect > 0.4 then
            last.connect = os.clock()
            fireGroup("weave")
        end
    end
    if cfg.noWeaveStun then
        if hum.WalkSpeed == 0 and not isKnocked(ch, hum) then
            pcall(function() hum.WalkSpeed = math.max(tonumber(cfg.loopSpeedValue) or 16, 16) end)
        end
        pcall(function() hum.PlatformStand = false end)
    end
    if cfg.autoWinStruggle and os.clock() - last.struggle > 0.15 then
        last.struggle = os.clock()
        if not fireGroup("struggle") then blocked("autoWinStruggle", "struggle/grab remote") end
    end
    if cfg.playerThrow and os.clock() - last.throw > 0.5 then
        last.throw = os.clock()
        local t = nearest(8, false, cfg.ignoreFriends)
        if t and not fireGroup("throw", t.root) then blocked("playerThrow", "throw/fling remote") end
    end
    if cfg.autoConnect and os.clock() - last.connect > 0.5 then
        last.connect = os.clock()
        if not fireGroup("connect") then blocked("autoConnect", "connect remote") end
    end
end

local function farmTick()
    if not cfg.autoFarm then return end
    local t = nearest(200, true, cfg.farmIgnoreFriends or cfg.ignoreFriends)
    if not t then return end
    if cfg.farmTpUnder then tpUnder(t) end
    if t.dist and t.dist < 9 then
        attack(t)
    else
        local _, hum = getChar()
        if hum then pcall(function() hum:MoveTo(t.root.Position) end) end
    end
end

local function mainTick()
    local ch, hum, root = getChar()
    if cfg.hitboxExpander or cfg.smartBox then
        if cfg.smartBox then
            if os.clock() - hitbox.smart > 0.2 then
                hitbox.smart = os.clock()
                local t = nearest(60, false, cfg.ignoreFriends)
                local size = 8
                if t and t.dist then size = math.clamp(t.dist + 2, 3, 18) end
                applyHitbox(size)
            end
        else
            applyHitbox(tonumber(cfg.hitboxSize) or 8)
        end
    else
        if next(hitbox.saved) ~= nil then restoreHitbox() end; if cfg.showHitbox then drawOnly() else dropBoxes() end
    end
    if cfg.headless and not applyHeadless(true) then blocked("headless", "character head") end
    if cfg.loopSpeed and hum then pcall(function() hum.WalkSpeed = tonumber(cfg.loopSpeedValue) or 16 end) end
    if cfg.weaveGlide and hum and root then
        local mv = hum.MoveDirection
        local state
        pcall(function() state = hum:GetState() end)
        local airborne = state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping
        local weaving = airborne and mv.Magnitude > 0.1
        pcall(function() weaving = weaving or (UIS:IsKeyDown(Enum.KeyCode.Space) and mv.Magnitude > 0.1) end)
        if weaving then
            local power = (tonumber(cfg.glidePower) or 4) * 4
            pcall(function() root.AssemblyLinearVelocity = Vector3.new(mv.X * power, root.AssemblyLinearVelocity.Y, mv.Z * power) end)
        end
    end
    if cfg.fovRecovery and os.clock() - timers.fov > 0.5 then
        timers.fov = os.clock()
        fovRecover()
    end
    if cfg.proServerTp then proServerHop() end
    if os.clock() - timers.style > 2 then
        timers.style = os.clock()
        if cfg.styleChanger and not applyStyle(cfg.styleName) then blocked("styleChanger", "style remote") end
    end
    if os.clock() - timers.fist > 1 then
        timers.fist = os.clock()
        if cfg.alwaysFist then
            local tool = findFist()
            if tool and hum and tool.Parent ~= ch then pcall(function() hum:EquipTool(tool) end) end
        end
    end
    if os.clock() - timers.farm > 0.2 then
        timers.farm = os.clock()
        farmTick()
        respectFarm()
    end
end

local function statusTick()
    local _, hum = getChar()
    local t = nearest(cfg.killAura and tonumber(cfg.auraRadius) or 40, false, false)
    setStatus(string.format("remotes %d | hp %d | %s | style %s", #Remote.all, hum and math.floor(hum.Health) or 0, t and ("target " .. t.name) or "no target", tostring(cfg.styleName)))
end

local function startLoops()
    task.spawn(function() while run.active do pcall(combatTick); task.wait(0.05) end end)
    task.spawn(function() while run.active do pcall(mainTick); task.wait(0.1) end end)
    task.spawn(function() while run.active do pcall(statusTick); task.wait(0.25) end end)
end

-- 15. input, unload
local function onInput(input, processed)
    if processed then return end
    local key = input.KeyCode and input.KeyCode.Name or nil
    if binding then
        if key and key ~= "Unknown" then
            cfg.menuKey = key
            binding = false
            if ui.keyLabel then pcall(function() ui.keyLabel.Text = key end) end
            toast("Menu key set to " .. key, false)
        end
        return
    end
    if key and key == cfg.menuKey then setMenu(not menuVisible) end
end

function UnloadScript()
    if not run.active then return end
    run.active = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    conns = {}
    removeHook()
    restoreHitbox()
    applyHeadless(false)
    if camFov ~= nil then
        pcall(function() local cam = WS.CurrentCamera; if cam then cam.FieldOfView = camFov end end)
    end
    local _, hum = getChar()
    if hum then pcall(function() hum.WalkSpeed = 16 end) end
    if ui.gui then pcall(function() ui.gui:Destroy() end) end
    ui.gui = nil
    ui.built = false
    if type(getgenv) == "function" then
        pcall(function()
            local g = getgenv()
            if g[SKEY] and g[SKEY].unload == UnloadScript then g[SKEY] = nil end
        end)
    end
    log("unloaded")
end

-- 16. start
scanRemotes(true)
styles.at = 0
discoverStyles()
if #Remote.all == 0 then bad("no remotes found; local features work, remote features stay off") end
installHook()

if not buildUI() then bad("no GUI parent found, script stops") return end

bind(UIS.InputBegan, onInput)
if pickers.theme then pickers.theme.setOptions(THEME_ORDER) end
if pickers.styleName then pickers.styleName.setOptions(styles.list) end
startLoops()

if type(getgenv) == "function" then
    pcall(function()
        getgenv()[SKEY] = { version = VER, unload = UnloadScript, dump = dumpText, config = cfg }
    end)
end

log(string.format("build ready | remotes %d | styles %s | key %s", #Remote.all, styles.source, tostring(cfg.menuKey)))
