local _, ns = ...
local Kit = ns.Kit
local F = ns.Facts
local type, pairs, ipairs, pcall, tostring, next, math = type, pairs, ipairs, pcall, tostring, next, math

local P = {}
ns.Painter = P

P.MIN_GAP = 0.05
P.passes = 0

local flags = {}
local marked = {}
local queued, lastAt = false, -10
local cooldownEvent = false

local function now()
    local ok, t = pcall(GetTime)
    return ok and Kit.Num(t) or 0
end

local function run()
    queued = false
    lastAt = now()
    P.Run()
end

function P.Request()
    if queued then return end
    queued = true
    local wait = P.MIN_GAP - (now() - lastAt)
    if wait > 0.001 and C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(wait, run)
    else
        Kit.Defer("BayzUI-UtilityBar.paint", run)
    end
end

function P.MarkAll(kind)
    flags[kind or "all"] = true
    P.Request()
end

function P.Mark(b)
    if b then
        marked[b] = true
        P.Request()
    end
end

function P.CooldownEvent()
    cooldownEvent = true
    flags.cooldown = true
    P.Request()
end

local wakeAt
function P.WakeAt(t)
    if type(t) ~= "number" then return end
    local cur = now()
    if wakeAt and wakeAt <= t and wakeAt > cur then return end
    wakeAt = t
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(math.max(0.01, t - cur + 0.01), function()
            if wakeAt == t then wakeAt = nil end
            P.MarkAll("usable")
        end)
    end
end

local QUALITY_FALLBACK = { [2] = { 0.12, 0.85, 0.00 }, [3] = { 0.00, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 },
    [5] = { 1.00, 0.50, 0.00 } }

function P.BorderColor(quality)
    local q = Kit.Num(quality)
    if q and q >= 2 then
        local c = _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[q]
        if type(c) == "table" and Kit.Num(c.r) then return c.r * 0.85, c.g * 0.85, c.b * 0.85, 0.95 end
        local f = QUALITY_FALLBACK[q]
        if f then return f[1], f[2], f[3], 0.95 end
    end
    return 0.17, 0.22, 0.26, 0.90
end

function P.DrawSecretCooldown(b, start, duration)
    local entry, cd = b.entry, b.cooldown
    if not cd then return nil end
    if cd.SetDrawBling then pcall(cd.SetDrawBling, cd, false) end
    local api = C_Spell and C_Spell.GetSpellCooldownDuration
    if entry and entry.type == "spell" and type(api) == "function"
        and type(cd.SetCooldownFromDurationObject) == "function" then
        local ok, durationObject = pcall(api, entry.id)
        if ok and durationObject and pcall(cd.SetCooldownFromDurationObject, cd, durationObject) then
            return "duration"
        end
    end
    if cd.SetCooldown and pcall(cd.SetCooldown, cd, start, duration) then return "secret" end
    return nil
end

local function faded()
    local f = ns.MainFrame
    local ok, a = pcall(f.GetAlpha, f)
    a = ok and Kit.Num(a) or 1
    return a < 0.5
end

local function paintCooldown(b, e, st, dataReady, t)
    local start, duration, _, secret, active, gcd = F.GetCooldownInfo(e)
    local cd = b.cooldown
    if secret then
        if cooldownEvent or not st.secretDrawn then
            P.DrawSecretCooldown(b, start, duration)
            st.secretDrawn = true
        end
        cd:Show()
        st.lastStart, st.lastDuration, st.lastGCD = nil, nil, nil

        return active == true, true, gcd ~= false
    end
    st.secretDrawn = nil
    start, duration, gcd = F.KeptCooldown(st, start, duration, dataReady, t, gcd)
    local onCD = start > 0 and duration > 0 and (start + duration) > (t + 0.05)
    if onCD then
        if st.lastStart ~= start or st.lastDuration ~= duration or not st.cdShown then

            if cd.SetDrawBling then cd:SetDrawBling(not faded()) end
            if type(_G.CooldownFrame_Set) == "function" then
                _G.CooldownFrame_Set(cd, start, duration, 1)
            elseif cd.SetCooldown then
                cd:SetCooldown(start, duration)
            end
            st.lastStart, st.lastDuration = start, duration
        end
        cd:Show()
        st.cdShown, st.lastGCD = true, gcd
    else
        if st.cdShown or st.lastStart then
            if cd.Clear then pcall(cd.Clear, cd) end
            cd:Hide()
        end
        st.lastStart, st.lastDuration, st.lastGCD, st.cdShown = nil, nil, nil, nil
    end
    return onCD, false, onCD and gcd == true
end

local function showCount(b, st, text, low)
    if st.countText ~= text or st.countLow ~= low then
        st.countText, st.countLow = text, low
        if low then b.count:SetTextColor(1, 0.32, 0.32) else b.count:SetTextColor(1, 1, 1) end
        b.count:SetText(text)
    end
end

local function waived(e)
    local D = ns.Data
    if not D.VENDOR_REAGENTS[e.id] then return false end
    local ok, v = pcall(_G.IsPlayerSpell, D.REAGENT_ECONOMY_SPELL)
    return ok and Kit.Bool(v) == true
end

local function paintCount(b, e, st, db, usable)
    if e.type == "item" and not e.inventorySlot then
        local n, byReagents, secret = F.ItemUses(e, st)
        if n == nil and secret then

            local sid = F.ItemUseSpell(e.id)
            local disp = sid and F.SpellDisplayCount(sid)
            if Kit.IsSecret(disp) or disp ~= nil then
                b.count:SetText(disp)
                st.countText = nil
            end
            return st.plainN == 0, st.plainN, true
        end
        if n == nil then return false, nil, byReagents end
        st.plainN = n
        local low = db.lowStockWarn and e.lowThreshold and n > 0 and n <= e.lowThreshold and not waived(e) or false
        if low then
            b.border:SetVertexColor(0.90, 0.26, 0.22, 0.98)
            st.borderLow = true
            showCount(b, st, tostring(n), true)
        else
            if st.borderLow then st.borderLow, st.borderQ = nil, nil end
            showCount(b, st, F.CountText(e, n, byReagents), false)
        end
        return n == 0, n, byReagents
    elseif e.type == "spell" then
        local n, byReagents, secret = F.SpellUses(e)

        if n and byReagents and (n ~= 0 or usable ~= true) then
            st.plainN = n
            showCount(b, st, F.CountText(e, n, true), false)
            return n == 0, n, true
        end
        if secret and (byReagents or st.plainN ~= nil) then
            local disp = F.SpellDisplayCount(e.id)
            local text = Kit.Str(disp)
            if text ~= "" and (text ~= "0" or usable ~= true) then
                if Kit.IsSecret(disp) or disp ~= nil then
                    b.count:SetText(disp)
                    st.countText = nil
                end
                return usable ~= true and st.plainN == 0, st.plainN, true
            end
        end
        st.plainN = nil
        showCount(b, st, "", false)
        return false, nil, false
    end
    showCount(b, st, "", false)
    return false, nil, false
end

local ctx = {}

function P.PaintButton(b, t)
    local e = b.entry
    if not e then return end
    local db = ns.db or {}
    local st = F.State(e.key)
    st.button = b
    local dataReady = F.ItemDataReady(e)

    local icon, quality
    if e.type == "item" then
        local info, state = Kit.Items.Get(e.id)
        if e.inventorySlot then
            local ok, tex = pcall(_G.GetInventoryItemTexture, "player", e.inventorySlot)
            icon = ok and (Kit.Num(tex) or Kit.Str(tex)) or nil
            local okQ, q = pcall(_G.GetInventoryItemQuality, "player", e.inventorySlot)
            quality = okQ and Kit.Num(q) or nil
        end
        icon = icon or (info and info.icon) or e.icon
        if not icon and e.id then
            local byId = C_Item and C_Item.GetItemIconByID
            if type(byId) == "function" then
                local okI, ic = pcall(byId, e.id)
                if okI then icon = Kit.Num(ic) or Kit.Str(ic) end
            end
            if not icon then
                local inst = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
                if type(inst) == "function" then
                    local okI, _, _, _, _, ic = pcall(inst, e.id)
                    if okI then icon = Kit.Num(ic) or Kit.Str(ic) end
                end
            end
        end
        icon = icon or 134400
        quality = quality or (info and info.quality)
        st.loading = state == "loading" or nil
        if state == "loading" then Kit.Items.OnReady(e.id, b, P.ItemArrived) end
    else
        icon = e.icon
    end
    if icon and st.icon ~= icon then
        b.icon:SetTexture(icon)
        st.icon = icon
    end

    local usable, noResource = F.IsEntryUsable(e)
    local empty, shownN, byReagents = paintCount(b, e, st, db, usable)
    if not st.borderLow and st.borderQ ~= (quality or 0) then
        b.border:SetVertexColor(P.BorderColor(quality))
        st.borderQ = quality or 0
    end

    local onCD, _, gcdOnly = paintCooldown(b, e, st, dataReady, t)

    local shown, held = F.ShownUsable(e, st, usable, noResource, ctx.casting, t, dataReady)
    local active = F.IsActiveForm(e, ctx.formIDs, ctx.formNames)

    local shortage = noResource
    if e.type == "spell" then shortage = st.resourceShort == true end
    local spellCooldown = e.type == "spell" and onCD and not gcdOnly and not shortage
    local dim = (shown == false and not spellCooldown and not active) or empty
    if st.dim ~= dim or st.dimResource ~= shortage then
        b.shade:SetAlpha(shortage and 0.75 or 0.52)
        b.shade:SetShown(dim)
        b.icon:SetDesaturated(dim)

        if dim and not st.dim and e.type == "spell" and C_Timer and C_Timer.After then
            C_Timer.After(1, function()
                if b.entry == e and st.dim and b:IsShown() and F.IsEntryUsable(e) == true then
                    P.Mark(b)
                end
            end)
        end
        st.dim, st.dimResource = dim, shortage
    end
    st.noResource = noResource
    if st.active ~= active then
        for _, edge in ipairs(b.activeEdges) do edge:SetShown(active) end
        st.active = active
    end
    if not held and (st.cdKept or st.usesKept) then held = "data" end
    st.held = held
    st.usable, st.gameUsable, st.onCD, st.empty, st.shownN, st.byReagents = shown, usable, onCD, empty, shownN, byReagents
    if held then

        local at = F.HoldEndsAt(st, held, t)
        if not at or at <= t then at = t + 1 end
        P.WakeAt(at)
    end
    if P.onLook then P.onLook(b, e, st, t) end
end

function P.PaintMemo(b)
    if b.isAdd then return end
    local e = b.entry
    local memo = e and ns.Memo and ns.Memo.Get(e.memoId)
    local icon = memo and ns.Memo.Icon(memo) or ns.Memo.NOTE_ICON
    if b.memoIcon ~= icon then
        b.icon:SetTexture(icon)
        b.memoIcon = icon
    end
    b.count:SetText("")
end

function P.ItemArrived(b)
    P.Mark(b)
end

function P.Run()
    P.passes = P.passes + 1
    local t = now()
    ctx.casting = F.PlayerCasting(t)
    ctx.formIDs, ctx.formNames = F.ActiveForms()
    local all = flags.all or flags.cooldown or flags.usable or flags.counts or flags.forms
    flags = {}
    local only = marked
    marked = {}
    for _, b in ipairs(ns.buttons) do
        if b.entry and b:IsShown() and (all or only[b]) then P.PaintButton(b, t) end
    end
    for _, b in ipairs(ns.memoButtons) do
        if b.entry and b:IsShown() and (all or only[b]) then P.PaintMemo(b) end
    end
    cooldownEvent = false
    if next(only) ~= nil or all then P.HeaderCounts() end
end

function P.SetupButton(b)
    b:HookScript("OnShow", function(self) P.Mark(self) end)
    if b.cooldown and b.cooldown.HookScript then

        b.cooldown:HookScript("OnCooldownDone", function() P.Mark(b) end)
    end
end

function P.HeaderLabel(h, slot)
    local S = ns.Skeleton
    local cat = h.cat
    local folded = S.IsFolded(slot)
    local n = S.applied.count[cat] or 0
    local text = (folded and ">  " or "v  ") .. ns:GetGroupLabel(cat) .. "  |  " .. n
    if h.labelText ~= text or h.labelWidth ~= S.applied.width then
        h.labelText, h.labelWidth = text, S.applied.width
        h.label:SetText(text)

        ns.UIKit:FitFontString(h.label, (S.applied.width or 200) - 50, 1)
    end
end

function P.HeaderCounts()
    local S = ns.Skeleton
    for slot, cat in pairs(S.slotCats or {}) do
        local h = S.headers[cat]
        if h then P.HeaderLabel(h, slot) end
    end
end

function P.Decor()
    local db = ns.db
    if not db then return end
    local S = ns.Skeleton
    local frame = ns.MainFrame
    local hover = ns.hoverUIActive
    local locked = db.locked
    local op = math.max(0.2, math.min(1, tonumber(db.opacity) or 1))
    if hover then
        frame:SetBackdropColor(0.071, 0.094, 0.122, 0.84 * op)
        frame:SetBackdropBorderColor(0.788, 0.643, 0.937, 0.9)
    else
        frame:SetBackdropColor(0.071, 0.094, 0.122, locked and 0 or (0.78 * op))
        frame:SetBackdropBorderColor(0.204, 0.298, 0.357, locked and 0 or (0.85 * op))
    end
    if ns.Bar and ns.Bar.titleStrip then
        local ts = ns.Bar.titleStrip
        ts:SetBackdropColor(0.114, 0.157, 0.192, 0.88 * op)
        ts:SetBackdropBorderColor(
            hover and 0.788 or 0.204,
            hover and 0.643 or 0.298,
            hover and 0.937 or 0.357,
            hover and 0.95 or (0.85 * op)
        )
        if ts.accent then ts.accent:SetAlpha(0.95 * op) end
    end
    for cat, h in pairs(S.headers) do
        local dragging = ns.draggingCategory == cat
        if dragging then
            h.bg:SetColorTexture(0.24, 0.19, 0.32, 0.98)
        elseif not h.hovered then
            h.bg:SetColorTexture(0.114, 0.157, 0.192, 0.88)
        end
        h.bg:SetAlpha(dragging and 1 or op)
        h.accent:SetAlpha(dragging and 1 or (0.95 * op))
        h.grip:SetShown(not locked)
        h.labelText = nil
    end
    if S.addButton then
        if S.addButton.icon then S.addButton.icon:SetColorTexture(0.114, 0.157, 0.192, 0.96 * op) end
        if S.addButton.border then S.addButton.border:SetAlpha(op) end
    end
    P.HeaderCounts()
    if ns.Bar and ns.Bar.DecorControls then ns.Bar.DecorControls() end
end
