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
        local isGcd = gcd ~= false
        st.lastStart, st.lastDuration, st.lastGCD = nil, nil, isGcd
        st.secretCD = true

        return active == true, true, isGcd
    end
    st.secretDrawn = nil
    st.secretCD = false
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
        st.cdShown, st.lastGCD = true, gcd == true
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
    if b.count and not b.count.__bzOutlined and ns.Skeleton and ns.Skeleton.ApplyOutline then
        ns.Skeleton.ApplyOutline(b.count)
    end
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

function P.PaintButton(b, t, mask)
    local e = b.entry
    if not e then return end
    local db = ns.db or {}
    local st = F.State(e.key)
    st.button = b
    local full = (mask == nil) or mask.all
    local doCount = full or mask.counts
    local doCooldown = full or mask.cooldown
    local doUsable = full or mask.usable
    local doForms = full or mask.forms

    if b.favMark then
        local fav = e.isFavorite == true
        if st.favMark ~= fav then
            b.favMark:SetShown(fav)
            if b.favBg then b.favBg:SetShown(fav) end
            st.favMark = fav
        end
    end

    local dataReady
    if full or doCount or doCooldown or doUsable then
        dataReady = F.ItemDataReady(e)
    end

    local quality
    if full then
        local icon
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
            st.quality = quality or 0
            st.loading = state == "loading" or nil
            if state == "loading" then Kit.Items.OnReady(e.id, b, P.ItemArrived) end
        else
            icon = e.icon
            st.quality = 0
        end
        if icon and st.icon ~= icon then
            b.icon:SetTexture(icon)
            st.icon = icon
        end
    else
        quality = st.quality or 0
    end

    local usable, noResource
    if doUsable then
        usable, noResource = F.IsEntryUsable(e)
    else
        usable, noResource = st.gameUsable, st.noResource == true
    end

    local empty, shownN, byReagents
    if doCount or (doUsable and e.type == "spell" and st.byReagents) then
        empty, shownN, byReagents = paintCount(b, e, st, db, usable)
    else
        empty, shownN, byReagents = st.empty == true, st.shownN, st.byReagents == true
    end

    if (full or doCount) and not st.borderLow and st.borderQ ~= (quality or 0) then
        b.border:SetVertexColor(P.BorderColor(quality))
        st.borderQ = quality or 0
    end

    local onCD, secretCD, gcdOnly
    if doCooldown then
        onCD, secretCD, gcdOnly = paintCooldown(b, e, st, dataReady, t)
    else
        onCD, secretCD, gcdOnly = st.onCD == true, st.secretCD == true, st.lastGCD == true
    end

    local shown, held
    if doUsable then
        shown, held = F.ShownUsable(e, st, usable, noResource, ctx.casting, t, dataReady)
    else
        shown, held = st.usable, st.held
    end

    local active, edgeKind
    if doForms then
        active = F.IsActiveForm(e, ctx.formIDs, ctx.formNames)
        if active then
            edgeKind = "form"
        elseif e.category == "camping" or e.origCategory == "camping" then
            local cst = F.CampBuffState(e)
            if cst and (cst.status == "active" or cst.status == "suppressed") then
                active = true
                edgeKind = cst.status == "suppressed" and "campPaused" or "campActive"
            end
        end
    else
        active = st.active == true
        edgeKind = st.edgeKind
    end

    local shortage = noResource
    if e.type == "spell" then shortage = st.resourceShort == true end
    local spellCooldown = e.type == "spell" and onCD and not secretCD and not gcdOnly and not shortage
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
    if doForms and (st.active ~= active or st.edgeKind ~= edgeKind) then
        local er, eg, eb = 0.95, 0.76, 0.33
        if edgeKind == "campActive" then
            er, eg, eb = 0.32, 0.90, 0.52
        elseif edgeKind == "campPaused" then
            er, eg, eb = 0.98, 0.68, 0.22
        end
        for _, edge in ipairs(b.activeEdges) do
            if active and edge.SetVertexColor then edge:SetVertexColor(er, eg, eb, 1) end
            edge:SetShown(active)
        end
        st.active = active
        st.edgeKind = edgeKind
    end
    if not held and (st.cdKept or st.usesKept) then held = "data" end
    st.held = held
    st.usable, st.gameUsable, st.noResource, st.onCD, st.secretCD, st.lastGCD, st.empty, st.shownN, st.byReagents = shown, usable, noResource == true, onCD, secretCD, gcdOnly, empty, shownN, byReagents
    if held and (doUsable or doCooldown or doCount) then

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
    local f = flags
    flags = {}
    local only = marked
    marked = {}
    local hasOnly = next(only) ~= nil
    local doAll = f.all and true or false
    local anyFlag = doAll or f.cooldown or f.usable or f.counts or f.forms
    local formsOnly = (not doAll) and f.forms and not (f.cooldown or f.usable or f.counts)
    if doAll or f.usable or hasOnly then
        ctx.casting = F.PlayerCasting(t)
    end
    if doAll or f.forms or hasOnly then
        ctx.formIDs, ctx.formNames = F.ActiveForms()
    end
    if anyFlag or hasOnly then
        for _, b in ipairs(ns.buttons) do
            local e = b.entry
            if e and b:IsShown() then
                if only[b] or doAll then
                    P.PaintButton(b, t, nil)
                elseif anyFlag then
                    if not formsOnly or e.category == "forms" or e.origCategory == "forms"
                        or e.category == "camping" or e.origCategory == "camping" then
                        P.PaintButton(b, t, f)
                    end
                end
            end
        end
    end
    if doAll or hasOnly then
        for _, b in ipairs(ns.memoButtons) do
            if b.entry and b:IsShown() and (doAll or only[b]) then P.PaintMemo(b) end
        end
        P.HeaderCounts()
    end
    cooldownEvent = false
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
        if ts.leftAccent then ts.leftAccent:SetAlpha(0.95 * op) end
    end
    if ns.Bar and ns.Bar.title and not ns.Bar.title.__bzOutlined and S.ApplyOutline then
        S.ApplyOutline(ns.Bar.title)
    end
    for cat, h in pairs(S.headers) do
        if h.label and not h.label.__bzOutlined and S.ApplyOutline then S.ApplyOutline(h.label) end
        if h.grip and not h.grip.__bzOutlined and S.ApplyOutline then S.ApplyOutline(h.grip) end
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
