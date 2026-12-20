--[[ Metro Awakening - Hermes Cheats v2.6 (release build, github.com/gier76/metro-awakening-cheats)

    Deep dump (v2.2) solved where the rounds live:
      magazine actor BP_Magazine_*_C
        prop 0x340 IntProperty StartRounds (e.g. 1 for the Helsing mag)
        component FirearmMagazine -> /Script/Impact.VGFirearmMagazineComponent
          prop 0xF0 IntProperty MaxRounds
          func GetCurrentRounds()   <- live round count, NOT a UPROPERTY
          func ModifyRounds(delta)  <- the only way to change it
      firearm actor BP_Firearm_*_C
        func CheckForDryFire / HandleOnDryFire  (dry-fire decision)
      ammo slot BSC_InventorySlot_Ammo_C
        prop 0x6E0 BoolProperty InfiniteAmmo (already true, no effect)
        prop 0x6E8 MapProperty AmmoCounts
        func UpdateInfiniteAmmo(Sender: Object, ...)  <- first param is Sender
        func ModifyAmmoCount / GetAmmoCountForFirearm

    v2.2 guess-writes into arbitrary props are REMOVED (they wrote junk numbers).
    v2.3 drives the real API: per magazine read GetCurrentRounds(), refill to
    MaxRounds with ModifyRounds(); slot gets ModifyAmmoCount / UpdateInfiniteAmmo
    with the Sender param, each result logged once.

    Driver: LoopAsync (this UE4SS build has no hook()). No r() raw strings.
]]

local UEHelpers = require("UEHelpers")

local MOD_DIR = "@@MOD_DIR@@"
if MOD_DIR:find("@@") then MOD_DIR = "Mods\\MamaCheats" end  -- fallback if installer placeholders were not replaced
local LOG_FILE = MOD_DIR .. "\\mama_log.txt"
local CONFIG_FILE = "@@CONFIG_FILE@@"
if CONFIG_FILE:find("@@") then CONFIG_FILE = (os.getenv("USERPROFILE") or ".") .. "\\mama_config.txt" end
local FUNC_FILE = MOD_DIR .. "\\mama_functions.txt"

local TICK_MS = 2000
local HEALTH_P = 0x244

local FIREARM_CLASSES = { "BP_Firearm_Tokarev_C", "BP_Firearm_Kalashnikov_C",
                          "BP_Firearm_Shambler_C", "BP_Firearm_Helsing_C",
                          "BP_Firearm_BlowGun_C", "BP_BlowGun_C" }
local MAGAZINE_CLASSES = { "BP_Magazine_Helsing_C", "BP_Magazine_Kalashnikov_C",
                           "BP_Magazine_Tokarev_C", "BP_Magazine_BlowGun_C",
                           "BP_Magazine_Arrow_Base_C", "BP_MagazineClip_Kalashnikov_C",
                           "BP_MagazineClip_Tokarev_C" }

local function flog(msg)
    pcall(function()
        local f = io.open(LOG_FILE, "a")
        if f then f:write(os.date("%H:%M:%S ") .. tostring(msg) .. "\n"); f:close() end
    end)
end

flog("main.lua loaded v2.6")

local function appendFile(path, text, label)
    local ok = pcall(function()
        local f = io.open(path, "a")
        if not f then error("io.open nil") end
        f:write(text)
        f:close()
    end)
    if ok then flog("write ok " .. label .. " bytes=" .. tostring(#text)) end
end

local function fnName(fn)
    local ok, n = pcall(function() return fn:GetName() end)
    if ok and n then return n end
    local ok2, n2 = pcall(function() return fn:GetFName():ToString() end)
    if ok2 and n2 then return n2 end
    return "?"
end

local function functionsOf(obj)
    local names = {}
    local class = obj:GetClass()
    while class and class:IsValid() do
        local cname = class:GetFullName()
        pcall(function()
            class:ForEachFunction(function(fn)
                names[#names + 1] = cname .. " :: " .. fnName(fn)
            end)
        end)
        class = class:GetSuperStruct()
    end
    return names
end

local function propsOf(obj)
    local lines = {}
    local class = obj:GetClass()
    while class and class:IsValid() do
        pcall(function()
            class:ForEachProperty(function(prop)
                local name = prop:GetFName():ToString()
                local type = prop:GetClass():GetFName():ToString()
                local offset = 0
                pcall(function() offset = prop:GetOffset_Internal() end)
                local value = nil
                pcall(function() value = tostring(obj[name]) end)
                lines[#lines + 1] = string.format("0x%X | %s | %s | %s", offset, type, name, tostring(value))
            end)
        end)
        class = class:GetSuperStruct()
    end
    return lines
end

local function keywordHit(s)
    local lower = string.lower(tostring(s))
    for _, k in ipairs({ "ammo", "round", "magazine", "clip", "reload", "firearm", "weapon",
                         "health", "damage", "immunity", "filter", "durab", "battery", "charge",
                         "count", "chamber", "dry", "fire", "shot" }) do
        if string.find(lower, k) then return true end
    end
    return false
end

local function safeName(o)
    local ok, n = pcall(function() return o:GetName() end)
    if ok and n then return tostring(n) end
    local ok2, c = pcall(function() return o:GetClass():GetFullName() end)
    if ok2 and c then return tostring(c) end
    return "?"
end

local function safeClass(o)
    local ok, c = pcall(function() return o:GetClass():GetFullName() end)
    if ok and c then return tostring(c) end
    return "?"
end

local function findAll(classNames)
    local out = {}
    for _, cn in ipairs(classNames) do
        local ok, list = pcall(function() return FindAllOf(cn) end)
        if ok and list then
            for _, o in ipairs(list) do
                if o and o:IsValid() then out[#out + 1] = o end
            end
        end
    end
    return out
end

local function pawn()
    local ok, pc = pcall(function() return UEHelpers.GetPlayerController() end)
    if not ok or not pc or not pc:IsValid() then return nil end
    local ok2, p = pcall(function() return pc.Pawn end)
    if ok2 and p and p:IsValid() then return p end
    return nil
end

local cache = { addr = nil, class = nil, health = nil, healthName = nil, ammoSlots = {},
                flashSlots = {}, night = {}, firearms = {}, magazines = {},
                mags = {}, filters = {} }

local function discover(p)
    cache.addr = nil
    cache.health = nil
    cache.healthName = nil
    cache.ammoSlots = {}
    cache.flashSlots = {}
    cache.night = {}
    cache.firearms = {}
    cache.magazines = {}
    cache.mags = {}
    cache.filters = {}

    local addr = p:GetAddress()
    local comps = nil
    pcall(function() comps = FindAllOf("ActorComponent") end)
    if comps then
        for _, c in ipairs(comps) do
            if c and c:IsValid() then
                local ok, owner = pcall(function() return c:GetOwner() end)
                if ok and owner and owner:IsValid() and owner:GetAddress() == addr then
                    local ok2, cn = pcall(function() return c:GetClass():GetFullName() end)
                    if ok2 and cn then
                        local lower = string.lower(cn)
                        if string.find(lower, "healthcomponent") then
                            if not cache.health then cache.health = c end
                        elseif string.find(lower, "inventoryslot_ammo") then
                            cache.ammoSlots[#cache.ammoSlots + 1] = c
                        elseif string.find(lower, "inventoryslot_flashlight") then
                            cache.flashSlots[#cache.flashSlots + 1] = c
                        elseif string.find(lower, "nightlight") then
                            cache.night[#cache.night + 1] = c
                        end
                    end
                end
            end
        end
    end

    cache.firearms = findAll(FIREARM_CLASSES)
    cache.magazines = findAll(MAGAZINE_CLASSES)
    cache.filters = findAll({ "BP_GasMaskFilter_New_C" })

    for _, m in ipairs(cache.magazines) do
        if m:IsValid() then
            local inner = nil
            pcall(function() inner = m.FirearmMagazine end)
            if inner and inner:IsValid() then
                local max = nil
                pcall(function() max = tonumber(inner.MaxRounds) end)
                cache.mags[#cache.mags + 1] = { actor = m, inner = inner, max = max or 0 }
            end
        end
    end

    cache.addr = addr
    cache.class = p:GetClass():GetFullName()
    if cache.health then cache.healthName = cache.health:GetFullName() end
    flog("discover pawn=" .. cache.class .. " health=" .. tostring(cache.healthName) ..
         " ammoSlots=" .. tostring(#cache.ammoSlots) .. " flashSlots=" .. tostring(#cache.flashSlots) ..
         " night=" .. tostring(#cache.night) .. " firearms=" .. tostring(#cache.firearms) ..
         " magazines=" .. tostring(#cache.magazines) .. " magsWithMagazineComp=" .. tostring(#cache.mags) ..
         " filters=" .. tostring(#cache.filters))
end

local function rawHealth(hc)
    if not hc then return nil end
    local addr = tonumber(hc:GetAddress())
    if not addr then return nil end
    local raw = nil
    pcall(function() raw = ReadMemory(addr + HEALTH_P, 4, true) end)
    return raw
end

local godLogged = false

local function applyGod()
    local hc = cache.health
    if hc and hc:IsValid() then
        local ok, err = pcall(function() hc:SetHealth(hc.MaximumHealth) end)
        if ok then
            if not godLogged then
                godLogged = true
                flog("god: SetHealth(MaximumHealth) OK, raw = " .. tostring(rawHealth(hc)))
            end
        else
            if not godLogged then flog("god: SetHealth ERR " .. tostring(err)) end
        end
    end
    local ok, pc = pcall(function() return UEHelpers.GetPlayerController() end)
    if ok and pc and pc:IsValid() then
        local ok2, p = pcall(function() return pc.Pawn end)
        if ok2 and p and p:IsValid() then
            pcall(function() p.bCanBeDamaged = false end)
        end
    end
end

local noted = {}
local function noteOnce(key, msg)
    if noted[key] then return false end
    noted[key] = true
    flog(msg)
    return true
end

local refillLogged = 0
local getterLogged = 0
local blindLogged = 0

-- Refill magazines. Primary path: read GetCurrentRounds(), top up to MaxRounds
-- with ModifyRounds(). If the getter yields nothing (native, no return through
-- UE4SS), fall back to a blind ModifyRounds(MaxRounds) every tick so the mag
-- never runs dry. Everything is logged once with ok/err so we can see what the
-- engine actually accepts.
local function applyAmmo()
    for _, slot in ipairs(cache.ammoSlots) do
        if slot:IsValid() then
            pcall(function() slot.InfiniteAmmo = true end)
            noteOnce("slot.infinite", "ammo: InfiniteAmmo=true on " .. slot:GetFullName())

            -- Sender is an ObjectProperty: pass the slot object, not a bool.
            for _, extra in ipairs({ { 0 }, { 1 }, { true } }) do
                local ok, err = pcall(function() slot.UpdateInfiniteAmmo(slot, slot, extra[1]) end)
                noteOnce("slot.update." .. tostring(extra[1]),
                    ok and ("ammo: UpdateInfiniteAmmo(slot,slot," .. tostring(extra[1]) .. ") OK")
                         or ("ammo: UpdateInfiniteAmmo(slot,slot," .. tostring(extra[1]) .. ") ERR " .. tostring(err)))
            end

            local heldCls = nil
            pcall(function() heldCls = slot.GetHeldFirearmClass() end)
            if heldCls and heldCls:IsValid() then
                local ok, cnt = pcall(function() return slot.GetAmmoCountForFirearm(heldCls) end)
                noteOnce("slot.count", "ammo: GetAmmoCountForFirearm OK = " .. tostring(ok and cnt or cnt))
                local ok2, err2 = pcall(function() slot.ModifyAmmoCount(heldCls, 100) end)
                noteOnce("slot.modify", ok2 and "ammo: ModifyAmmoCount(held,100) OK"
                         or "ammo: ModifyAmmoCount(held,100) ERR " .. tostring(err2))
            else
                noteOnce("slot.heldnil", "ammo: GetHeldFirearmClass returned nothing")
            end
        end
    end

    local magTally = {}
    local magOk, magErr = 0, 0
    for _, rec in ipairs(cache.mags) do
        local handled = false
        pcall(function()
            local inner = rec.inner
            if not (inner and inner:IsValid()) then magErr = magErr + 1; return end
            local cls = safeClass(rec.actor)
            local max = tonumber(rec.max) or 0
            if max <= 0 then
                local okS, sv = pcall(function() return inner.StartRounds end)
                if okS then max = tonumber(sv) or 0 end
            end
            local okGet, cur = pcall(function() return inner.GetCurrentRounds() end)
            local curNum = nil
            if okGet then curNum = tonumber(cur) end
            if curNum ~= nil and max > 0 and curNum < max then
                local ok2 = pcall(function() inner.ModifyRounds(max - curNum) end)
                if ok2 then magOk = magOk + 1 else magErr = magErr + 1 end
            else
                local delta = (max > 0) and max or 1
                local ok3 = pcall(function() inner.ModifyRounds(delta) end)
                if ok3 then magOk = magOk + 1 else magErr = magErr + 1 end
            end
            magTally[cls] = (magTally[cls] or 0) + 1
            handled = true
            if refillLogged < 6 then
                refillLogged = refillLogged + 1
                flog("ammo: mag " .. safeName(rec.actor) .. " cls=" .. cls .. " max=" ..
                     tostring(max) .. " cur=" .. tostring(curNum) .. " (okGet=" ..
                     tostring(okGet) .. ")")
            end
        end)
        if not handled then magErr = magErr + 1 end
    end
    if tick % 15 == 0 then
        local parts = {}
        for cls, n in pairs(magTally) do parts[#parts + 1] = cls:gsub(".*%.([^%.]+)$", "%1") .. "=" .. n end
        flog("ammo: summary mags ok=" .. tostring(magOk) .. " err=" .. tostring(magErr) ..
             " classes: " .. table.concat(parts, ", "))
    end
end

local flashLogged = false

local function applyFlashlight()
    for _, s in ipairs(cache.flashSlots) do
        if s:IsValid() then pcall(function() s.BatteryCharge = 100.0 end) end
    end
    for _, n in ipairs(cache.night) do
        if n:IsValid() then pcall(function() n.BatteryCharge = 100.0 end) end
    end
    if not flashLogged and (#cache.flashSlots > 0 or #cache.night > 0) then
        flashLogged = true
        flog("flashlight: BatteryCharge=100 on " .. tostring(#cache.flashSlots) ..
             " slots + " .. tostring(#cache.night) .. " nightlights")
    end
end

local FILTER_SETTERS = { "Durability", "FilterDurability", "CurrentDurability", "TotalLoad", "Health" }

local function applyFilter()
    for _, a in ipairs(cache.filters) do
        if a and a:IsValid() then
            for _, name in ipairs(FILTER_SETTERS) do
                pcall(function() a[name] = 180.0 end)
            end
        end
    end
end

local function refreshFilters()
    local ok, list = pcall(function() return FindAllOf("BP_GasMaskFilter_New_C") end)
    if ok and list then
        cache.filters = {}
        for _, o in ipairs(list) do
            if o and o:IsValid() then cache.filters[#cache.filters + 1] = o end
        end
    end
end

local function dumpTarget(label, obj)
    if not obj or not obj:IsValid() then return end
    local lines = { "### " .. label .. " " .. obj:GetFullName() .. " :: " .. obj:GetClass():GetFullName() }
    for _, l in ipairs(propsOf(obj)) do
        lines[#lines + 1] = "  prop " .. l
    end
    for _, f in ipairs(functionsOf(obj)) do
        if keywordHit(f) then lines[#lines + 1] = "  func " .. f end
    end
    appendFile(FUNC_FILE, table.concat(lines, "\n") .. "\n", label)
end

local function runAnalysis()
    appendFile(FUNC_FILE, "===== ammo deep analysis " .. os.date("%H:%M:%S") .. " (v2.6) =====\n", "analysis header")
    dumpTarget("ammo slot", cache.ammoSlots[1])
    dumpTarget("firearm actor", cache.firearms[1])
    dumpTarget("magazine actor", cache.mags[1] and cache.mags[1].actor)
    dumpTarget("FirearmMagazine obj", cache.mags[1] and cache.mags[1].inner)
    local blowOk, blowList = pcall(function() return FindAllOf("BP_BlowGun_C") end)
    if blowOk and blowList and blowList[1] then dumpTarget("blowgun actor", blowList[1]) end
    local arrowOk, arrowList = pcall(function() return FindAllOf("BP_Arrow_C") end)
    if arrowOk and arrowList and arrowList[1] then dumpTarget("arrow actor", arrowList[1]) end
    local arrowBaseOk, arrowBaseList = pcall(function() return FindAllOf("BP_Arrow_Base_C") end)
    if arrowBaseOk and arrowBaseList and arrowBaseList[1] then dumpTarget("arrow base actor", arrowBaseList[1]) end
    if cache.health then dumpTarget("health component", cache.health) end
    flog("analysis done for " .. tostring(cache.class))
end

local function readConfig()
    local cfg = { god = 0, ammo = 0, filter = 0, flashlight = 0, analysis = 0 }
    pcall(function()
        local f = io.open(CONFIG_FILE, "r")
        if not f then return end
        for line in f:lines() do
            local k, v = string.match(line, "%s*([%w_]+)%s*=%s*([%w_]+)")
            if k and v then cfg[k] = tonumber(v) or 0 end
        end
        f:close()
    end)
    return cfg
end

local tick = 0
local analysedFor = nil
local lastHeavy = 0

LoopAsync(TICK_MS, function()
    tick = tick + 1
    local ok, err = pcall(function()
        ExecuteInGameThread(function()
            local cfg = readConfig()
            local p = pawn()
            if tick % 30 == 0 then
                flog("tick " .. tostring(tick) .. " pawn=" .. tostring(p and p:GetClass():GetFullName()) ..
                     " health=" .. tostring(rawHealth(cache.health)) ..
                     " firearms=" .. tostring(#cache.firearms) .. " mags=" .. tostring(#cache.mags))
            end
            if not p then return end
            if cache.addr ~= p:GetAddress() then
                pcall(discover, p)
                analysedFor = nil
            end
            if cfg.god == 1 then
                local gok, gerr = pcall(applyGod)
                if not gok then noteOnce("err.god", "god: applyGod ERR " .. tostring(gerr)) end
            end
            if cfg.ammo == 1 then
                local aok, aerr = pcall(applyAmmo)
                if not aok then noteOnce("err.ammo", "ammo: applyAmmo ERR " .. tostring(aerr)) end
            end
            if cfg.flashlight == 1 then pcall(applyFlashlight) end
            if cfg.filter == 1 then
                pcall(applyFilter)
                if os.time() - lastHeavy > 30 then
                    lastHeavy = os.time()
                    pcall(refreshFilters)
                end
            end
            if cfg.analysis == 1 and analysedFor ~= cache.class then
                analysedFor = cache.class
                pcall(runAnalysis)
            end
        end)
    end)
    if not ok then flog("ERR tick: " .. tostring(err)) end
    return false
end)

flog("LoopAsync started v2.6 every " .. tostring(TICK_MS) .. "ms (return false)")
