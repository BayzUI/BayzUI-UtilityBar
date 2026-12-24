local _, ns = ...
local Kit = ns.Kit
local type, pairs, ipairs, next, pcall, tostring = type, pairs, ipairs, next, pcall, tostring

local F = {}
ns.Facts = F

F.DATA_HOLD = 10
F.SETTLE = 0.6
F.CAST_TAIL = 0.5

local states = {}
function F.State(key)
    if key == nil then return {} end
    local st = states[key]
    if not st then
        st = {}
        states[key] = st
    end
    return st
end
function F.ForgetState(key)
    if key ~= nil then states[key] = nil end
end
function F.PruneStates(activeKeys)
    if type(activeKeys) ~= "table" then return end
    for key in pairs(states) do
        if not activeKeys[key] then states[key] = nil end
    end
end

local function call(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

local function api(space, name, legacy)
    local t = _G[space]
    local f = type(t) == "table" and t[name] or nil
    if type(f) ~= "function" and legacy then f = _G[legacy] end
    if type(f) == "function" then return f end
    return nil
end
F.API = api

function F.ItemDataReady(entry)
    if not entry or entry.type ~= "item" then return true end
    local fn = api("C_Item", "IsItemDataCachedByID")
    if not fn then return true end
    local ok, cached = pcall(fn, entry.id)
    if not ok then return true end
    cached = Kit.Bool(cached)
    if cached == nil then return true end
    return cached
end

local reloadAt, reloading = {}, {}
local RELOAD_OWNER = {}
function F.Reload(itemID)
    itemID = Kit.Num(itemID)
    local fn = api("C_Item", "RequestLoadItemDataByID")
    if not itemID or not fn then return false end
    local okT, t = pcall(GetTime)
    t = okT and Kit.Num(t) or 0
    for id, at in pairs(reloading) do
        if t - at > 60 or t < at then reloading[id] = nil end
    end
    if reloadAt[itemID] and t >= reloadAt[itemID] and t - reloadAt[itemID] < 5 then
        return reloading[itemID] and nil or false
    end
    reloadAt[itemID], reloading[itemID] = t, t
    Kit.On(RELOAD_OWNER, "ITEM_DATA_LOAD_RESULT", function(_, _, id) F.ReloadAnswered(id) end)
    pcall(fn, itemID)
    return true
end

function F.ReloadAnswered(itemID)
    itemID = Kit.Num(itemID)
    if not itemID or not reloading[itemID] then return end
    reloading[itemID] = nil
    if next(reloading) == nil then Kit.Off(RELOAD_OWNER, "ITEM_DATA_LOAD_RESULT") end
    for _, b in ipairs(ns.buttons or {}) do
        if b.entry and b.entry.id == itemID and ns.Painter then ns.Painter.Mark(b) end
    end
    if ns.Bar and ns.Bar.TooltipDataArrived then ns.Bar.TooltipDataArrived(itemID) end
    if ns.Catalog and ns.Catalog.ItemReloaded then ns.Catalog.ItemReloaded(itemID) end
end

function F.ItemCount(itemID, includeUses)
    local fn = api("C_Item", "GetItemCount", "GetItemCount")
    if not fn then return nil end
    local ok, n = pcall(fn, itemID, false, includeUses and true or false)
    if not ok then return nil end
    return Kit.Num(n)
end

function F.SpellReagentCasts(spellID)
    spellID = Kit.Num(spellID)
    if not spellID then return nil, nil, false end

    local ok, v = call(api("C_Spell", "IsConsumableSpell", "IsConsumableSpell"), spellID)
    local consumes
    if ok then consumes = Kit.Bool(v) end
    local casts, secret = nil, false
    local okC, c = call(api("C_Spell", "GetSpellCastCount", "GetSpellCount"), spellID)
    if okC then
        if Kit.IsSecret(c) then secret = true else casts = Kit.Num(c) end
    end
    if consumes or (casts and casts > 0) then return casts, true, secret end
    if consumes == false then return nil, false, secret end
    if secret then return nil, nil, true end
    return nil, nil, false
end

local useSpellCache = {}
function F.ItemUseSpell(itemID)
    local id = useSpellCache[itemID]
    if id ~= nil then return id end
    local ok, name, sid = call(api("C_Item", "GetItemSpell", "GetItemSpell"), itemID)
    if not ok or Kit.IsSecret(name) or Kit.IsSecret(sid) then return nil end
    sid = Kit.Num(sid)
    if not sid and not Kit.Str(name) then return nil end
    useSpellCache[itemID] = sid or false
    return sid or false
end

function F.ItemReagentCasts(itemID)
    local sid = F.ItemUseSpell(itemID)
    if sid == nil then return nil, nil, false end
    if not sid then return nil, false, false end
    return F.SpellReagentCasts(sid)
end

local countedCache = {}
function F.IsCountedItem(itemID)
    if not itemID then return false end
    local known = countedCache[itemID]
    if known ~= nil then return known end
    local consumable, maxStack
    local ok, v = call(api("C_Item", "IsConsumableItem", "IsConsumableItem"), itemID)
    if ok then consumable = Kit.Bool(v) end
    local okS, s = call(api("C_Item", "GetItemMaxStackSizeByID"), itemID)
    if okS then maxStack = Kit.Num(s) end
    local counted = consumable == true or (maxStack ~= nil and maxStack > 1)

    if counted or (consumable ~= nil and maxStack ~= nil) then countedCache[itemID] = counted end
    return counted
end

function F.KeptUses(entry, st, n)
    local plain = F.ItemCount(entry.id)
    local seen = st.uses
    if F.ItemDataReady(entry) then
        if not seen then
            seen = {}
            st.uses = seen
        end
        seen.plain, seen.n = plain, n
        st.usesKept = nil
        return n
    end
    F.Reload(entry.id)
    if seen and plain and plain > 0 and seen.plain == plain and seen.n and n < seen.n then
        st.usesKept = true
        return seen.n
    end
    st.usesKept = nil
    return n
end

function F.ItemUses(entry, st)
    local n = F.ItemCount(entry.id, true)
    if not n then return nil, false, false end
    n = F.KeptUses(entry, st or F.State(entry.key or ("item:" .. tostring(entry.id))), n)
    if n > 0 then
        local casts, takesReagents, secret = F.ItemReagentCasts(entry.id)
        if casts then return casts, true, false end

        if takesReagents then return nil, true, secret end
    end
    return n, false, false
end

function F.SpellUses(entry)
    return F.SpellReagentCasts(entry.id)
end

function F.CountText(entry, n, byReagents)
    if n == 0 and byReagents then return "0" end
    if type(n) ~= "number" or n <= 0 then return "" end
    if n > 1 or byReagents or entry.category == "reagent" or F.IsCountedItem(entry.id) then
        return tostring(n)
    end
    return ""
end

function F.SpellDisplayCount(spellID)
    local ok, v = call(api("C_Spell", "GetSpellDisplayCount"), spellID)

    if ok and (Kit.IsSecret(v) or v ~= nil) then return v end
    return nil
end

local function unpackCooldown(ok, a, b, c)
    if not ok then return nil end
    if type(a) == "table" and not Kit.IsSecret(a) then
        local info = a
        return info.startTime, info.duration, info.isEnabled, info.isActive, info.isOnGCD
    end
    return a, b, c, nil, nil
end

function F.GetCooldownInfo(entry)
    local start, duration, enabled, active, gcd
    if entry.type == "item" then
        if entry.inventorySlot then
            local fn = _G.GetInventoryItemCooldown
            if type(fn) == "function" then
                start, duration, enabled = unpackCooldown(pcall(fn, "player", entry.inventorySlot))
            end
        end
        if not Kit.IsSecret(start) and start == nil then
            local fn = api("C_Container", "GetItemCooldown")
            if fn then start, duration, enabled = unpackCooldown(pcall(fn, entry.id)) end
        end
        if not Kit.IsSecret(start) and start == nil then
            local fn = api("C_Item", "GetItemCooldown", "GetItemCooldown")
            if fn then start, duration, enabled = unpackCooldown(pcall(fn, entry.id)) end
        end
    else
        local fn = api("C_Spell", "GetSpellCooldown", "GetSpellCooldown")
        if fn then start, duration, enabled, active, gcd = unpackCooldown(pcall(fn, entry.id)) end
    end
    if Kit.IsSecret(start) or Kit.IsSecret(duration) then
        return start, duration, enabled, true, Kit.Bool(active), Kit.Bool(gcd)
    end
    local en = Kit.Bool(enabled)
    if en == false then return 0, 0, enabled, false, false, false end
    start, duration = Kit.Num(start) or 0, Kit.Num(duration) or 0
    gcd = Kit.Bool(gcd)

    if gcd == nil and duration > 0 then gcd = duration <= 1.5 end
    return start, duration, enabled, false, Kit.Bool(active), gcd
end

function F.KeptCooldown(st, start, duration, dataReady, now, gcd)
    now = Kit.Num(now) or 0
    if dataReady ~= false then
        st.cdAwaySince = nil
        st.cdKept = nil
        return start, duration, gcd
    end
    if start > 0 and duration > 0 then
        st.cdKept = nil
        return start, duration, gcd
    end
    st.cdAwaySince = st.cdAwaySince or now
    local s, d = st.lastStart, st.lastDuration
    if type(s) == "number" and type(d) == "number" and s + d > now and now - st.cdAwaySince < F.DATA_HOLD then
        st.cdKept = true
        return s, d, st.lastGCD
    end
    st.cdKept = nil
    return start, duration, gcd
end

function F.IsEntryUsable(entry)
    local fn
    if entry.type == "spell" then
        fn = api("C_Spell", "IsSpellUsable", "IsUsableSpell")
    else
        fn = api("C_Item", "IsUsableItem", "IsUsableItem")
    end
    if not fn then return nil, false end
    local ok, a, b = pcall(fn, entry.id)
    if not ok then return nil, false end
    return Kit.Bool(a), Kit.Bool(b) == true
end

local castSeenAt = -10
local function castingNow(fn)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, "player")
    return (ok and (Kit.IsSecret(v) or v ~= nil)) and true or false
end

function F.PlayerCasting(now)
    if castingNow(_G.UnitCastingInfo) or castingNow(_G.UnitChannelInfo) then castSeenAt = now end
    return now - castSeenAt < F.CAST_TAIL
end
function F.CastEndsAt() return castSeenAt + F.CAST_TAIL end

function F.ShownUsable(entry, st, usable, noResource, casting, now, dataReady)
    now = Kit.Num(now) or 0

    if entry.type == "spell" and usable ~= nil then
        local resourceChange = noResource or (usable and st.resourceShort)
        if resourceChange and st.usableSeen ~= nil and usable ~= st.usableSeen then
            st.resourceSince = st.resourceSince or now
            if now - st.resourceSince < F.SETTLE then return st.usableSeen, "resource" end
        end
        st.resourceSince, st.resourceShort = nil, noResource or nil
    end
    if dataReady == false then
        st.awaySince = st.awaySince or now
        if st.usableSeen ~= nil and now - st.awaySince < F.DATA_HOLD then
            st.unusableSince = nil
            return st.usableSeen, (usable ~= st.usableSeen) and "data" or nil
        end
    else
        st.awaySince = nil
    end
    if usable == nil then
        return st.usableSeen, nil
    end
    if usable or noResource then
        st.unusableSince = nil
        if dataReady ~= false then st.usableSeen = usable end
        return usable, nil
    end
    local before = st.usableSeen
    if casting then
        st.unusableSince = nil
        if before == nil then return true, "cast" end
        return before, before and "cast" or nil
    end
    if before ~= true then
        if dataReady ~= false then st.usableSeen = false end
        return false, nil
    end
    local since = st.unusableSince
    if not since then
        st.unusableSince = now
        return true, "settle"
    end
    if now - since < F.SETTLE then return true, "settle" end
    st.unusableSince = nil
    st.usableSeen = false
    return false, nil
end

function F.HoldEndsAt(st, held, now)
    if held == "resource" and st.resourceSince then return st.resourceSince + F.SETTLE end
    if held == "settle" and st.unusableSince then return st.unusableSince + F.SETTLE end
    if held == "cast" then return F.CastEndsAt() end
    if held == "data" and st.awaySince then return st.awaySince + F.DATA_HOLD end
    return nil
end

F.auraForms = {}
local lower = ns.LowerText

local function spellName(id)
    local ok, n = call(api("C_Spell", "GetSpellName", "GetSpellInfo"), id)
    return ok and Kit.Str(n) or nil
end
F.SpellName = spellName

function F.ActiveForms()
    local ids, names = {}, {}
    local count = 0
    local okN, n = call(_G.GetNumShapeshiftForms)
    if okN then count = Kit.Num(n) or 0 end
    if count > 10 then count = 10 end
    local cur
    local okF, idx = call(_G.GetShapeshiftForm)
    if okF then cur = Kit.Num(idx) end
    for i = 1, count do
        local ok, _, active, _, sid = call(_G.GetShapeshiftFormInfo, i)
        if ok then
            sid = Kit.Num(sid)
            if sid and (Kit.Bool(active) == true or cur == i) then
                ids[sid] = true
                local nm = spellName(sid)
                if nm then names[lower(nm)] = true end
            end
        end
    end
    for name in pairs(F.auraForms) do names[name] = true end
    return ids, names
end

function F.IsActiveForm(entry, ids, names)
    if entry.type ~= "spell" or (entry.category ~= "forms" and entry.origCategory ~= "forms") then return false end
    if ids[entry.id] then return true end
    return entry.lowerName ~= nil and names[entry.lowerName] == true
end

function F.ReadAuraForms(formEntries)
    if Kit.InCombat() then return false end
    if type(formEntries) ~= "table" or (next(formEntries) == nil and next(F.auraForms) == nil) then return false end
    local byName = api("C_UnitAuras", "GetAuraDataBySpellName")
    local byID = api("C_UnitAuras", "GetPlayerAuraBySpellID")
    if not byName and not byID then return false end
    local found = {}
    for _, e in pairs(formEntries) do
        local up
        if byName and e.name then
            local ok, aura = pcall(byName, "player", e.name, "HELPFUL")
            if ok and not Kit.IsSecret(aura) then up = aura ~= nil end
        end
        if up == nil and byID then
            local ok, aura = pcall(byID, e.id)
            if ok and not Kit.IsSecret(aura) then up = aura ~= nil end
        end
        if up then found[e.lowerName] = true end
    end
    local prev = F.auraForms or {}
    local changed = false
    for k in pairs(found) do
        if not prev[k] then changed = true break end
    end
    if not changed then
        for k in pairs(prev) do
            if not found[k] then changed = true break end
        end
    end
    if not changed then return false end
    F.auraForms = found
    return true
end

function F.NoteFormCast(spellID, formEntries)
    spellID = Kit.Num(spellID)
    if not spellID then return false end
    local hit
    for _, e in pairs(formEntries) do
        if e.id == spellID then hit = e end
    end
    if not hit then
        local nm = spellName(spellID)
        nm = nm and lower(nm)
        for _, e in pairs(formEntries) do
            if nm and e.lowerName == nm then hit = e end
        end
    end
    if not hit then return false end
    F.auraForms = { [hit.lowerName] = true }
    return true
end

F.campStates = {}

local function auraPointsAllZero(points)
    if type(points) ~= "table" or #points == 0 then return false end
    local anyNum = false
    for i = 1, #points do
        local v = Kit.Num(points[i])
        if v ~= nil then
            anyNum = true
            if v ~= 0 then return false end
        end
    end
    return anyNum
end

local function readPlayerHelpfulAuras()
    local out = {}
    local byIdx = api("C_UnitAuras", "GetAuraDataByIndex")
    if byIdx then
        for i = 1, 64 do
            local ok, aura = pcall(byIdx, "player", i, "HELPFUL")
            if not ok or Kit.IsSecret(aura) or type(aura) ~= "table" then
                if not ok or aura == nil then break end
            else
                out[#out + 1] = {
                    spellId = Kit.Num(aura.spellId),
                    name = Kit.Str(aura.name),
                    expires = Kit.Num(aura.expirationTime),
                    zero = auraPointsAllZero(aura.points),
                }
            end
        end
        return out
    end
    local ub = rawget(_G, "UnitBuff")
    if type(ub) == "function" then
        for i = 1, 64 do
            local ok, nm, _, _, _, _, exp, _, _, _, sid = pcall(ub, "player", i)
            if not ok or nm == nil then break end
            if not Kit.IsSecret(nm) then
                out[#out + 1] = {
                    spellId = Kit.Num(sid),
                    name = Kit.Str(nm),
                    expires = Kit.Num(exp),
                    zero = false,
                }
            end
        end
    end
    return out
end

function F.ReadCampBuffs()
    if Kit.InCombat() then return false end
    local families = ns.Data and ns.Data.CAMP_BUFF_FAMILIES
    if type(families) ~= "table" then return false end
    local auras = readPlayerHelpfulAuras()
    local nextStates = {}
    for famKey, meta in pairs(families) do
        local hasCamp, campZero, campExp, campName = false, false, nil, nil
        local hasClass, className = false, nil
        for i = 1, #auras do
            local a = auras[i]
            local sid, nm = a.spellId, a.name
            local low = nm and lower(nm) or nil
            if (sid and meta.campSpells and meta.campSpells[sid]) then
                hasCamp, campZero, campExp, campName = true, a.zero, a.expires, nm
            elseif not hasCamp and low and meta.campNames then
                for j = 1, #meta.campNames do
                    if low == lower(meta.campNames[j]) or low:find(lower(meta.campNames[j]), 1, true) then
                        hasCamp, campZero, campExp, campName = true, a.zero, a.expires, nm
                        break
                    end
                end
            end
            if sid and meta.classSpells and meta.classSpells[sid] then
                hasClass, className = true, nm
            end
        end
        local status
        if hasCamp then
            status = (hasClass or campZero) and "suppressed" or "active"
        elseif hasClass then
            status = "covered"
        end
        if status then
            nextStates[famKey] = {
                status = status,
                family = famKey,
                campName = campName,
                className = className,
                expires = campExp,
            }
        end
    end
    local prev = F.campStates or {}
    local changed = false
    for k, v in pairs(nextStates) do
        local p = prev[k]
        if not p or p.status ~= v.status or p.className ~= v.className then changed = true break end
    end
    if not changed then
        for k in pairs(prev) do
            if not nextStates[k] then changed = true break end
        end
    end
    if not changed then return false end
    F.campStates = nextStates
    return true
end

function F.CampBuffState(entry)
    if type(entry) ~= "table" or entry.type ~= "item" then return nil end
    local D = ns.Data
    local famKey = D and D.CAMP_ITEM_FAMILY and D.CAMP_ITEM_FAMILY[entry.id]
    if not famKey then return nil end
    return F.campStates and F.campStates[famKey] or nil, D.CAMP_BUFF_FAMILIES[famKey]
end
