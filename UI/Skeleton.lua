local _, ns = ...
local Kit = ns.Kit
local type, pairs, ipairs, tostring, pcall, math = type, pairs, ipairs, tostring, pcall, math

local S = {}
ns.Skeleton = S

S.BUTTON_PREFIX = "BayzUIUtilityBarAction"
S.MEMO_PREFIX = "BayzUIUtilityBarMemo"
S.HEADER_H, S.HEADER_STEP, S.TOP, S.PAD = 20, 25, 32, 8

local buttons = {}
local memoButtons = {}
local freeButtons = {}
local freeMemoButtons = {}
local byKey = {}
local headers = {}
local refs = {}
ns.buttons, ns.memoButtons, ns.headers = buttons, memoButtons, headers
S.buttons, S.memoButtons, S.byKey, S.headers, S.refs = buttons, memoButtons, byKey, headers, refs

S.LAYOUT = [[
    local ncat = self:GetAttribute("ncat") or 0
    local step = self:GetAttribute("step") or 40
    local cols = self:GetAttribute("cols") or 8
    local minH = self:GetAttribute("minh") or 48
    local unified = self:GetAttribute("unified")
    if self:GetAttribute("barFold") then
        for i = 1, ncat do
            local hdr = self:GetFrameRef("h" .. i)
            if hdr then hdr:Hide() end
            local n = self:GetAttribute("n" .. i) or 0
            for j = 1, n do
                local b = self:GetFrameRef("b" .. i .. "_" .. j)
                if b then b:Hide() end
            end
        end
        self:SetHeight(28)
        return
    end
    local y = 32
    for i = 1, ncat do
        local n = self:GetAttribute("n" .. i) or 0
        local folded = false
        if not unified then
            local hdr = self:GetFrameRef("h" .. i)
            if hdr then
                hdr:ClearAllPoints()
                hdr:SetPoint("TOPLEFT", self, "TOPLEFT", 8, -y)
                hdr:Show()
            end
            y = y + 25
            if self:GetAttribute("fold" .. i) then folded = true end
        end
        local col, row = 0, 0
        for j = 1, n do
            local b = self:GetFrameRef("b" .. i .. "_" .. j)
            if b then
                if folded then
                    b:Hide()
                else
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", self, "TOPLEFT", 8 + col * step, -(y + row * step))
                    b:Show()
                    col = col + 1
                    if col >= cols then
                        col = 0
                        row = row + 1
                    end
                end
            end
        end
        if not folded and n > 0 then
            if col > 0 then row = row + 1 end
            y = y + row * step + 5
        end
    end
    local h = y + 10
    if h < minH then h = minH end
    if h < 48 then h = 48 end
    self:SetHeight(h)
]]

S.HEADER_CLICK = [[
    if self:GetAttribute("dragging") then return end
    local i = self:GetAttribute("slot")
    if not i then return end
    local bar = self:GetFrameRef("bar")
    if not bar then return end
    if bar:GetAttribute("fold" .. i) then
        bar:SetAttribute("fold" .. i, false)
    else
        bar:SetAttribute("fold" .. i, true)
    end
    bar:RunAttribute("_layout")
]]

local frame = CreateFrame("Frame", "BayzUIUtilityBarFrame", UIParent, "SecureHandlerBaseTemplate,BackdropTemplate")
frame:SetSize(280, 62)
frame:SetClampedToScreen(true)
frame:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
frame:SetMovable(true)
frame:SetResizable(true)
if frame.SetResizeBounds then
    frame:SetResizeBounds(190, 28, 900, 900)
elseif frame.SetMinResize then
    frame:SetMinResize(190, 28)
    frame:SetMaxResize(900, 900)
end
frame:EnableMouse(false)
ns.UIKit:ApplyBackdrop(frame, 1, 1)
frame:SetBackdropBorderColor(0.204, 0.298, 0.357, 0.90)
frame:SetBackdropColor(0.071, 0.094, 0.122, 0.93)
frame:SetAttribute("_layout", S.LAYOUT)
ns.MainFrame = frame
S.frame = frame

local function setRef(owner, label, target)
    if type(owner.SetFrameRef) == "function" then
        owner:SetFrameRef(label, target)
    elseif type(_G.SecureHandlerSetFrameRef) == "function" then
        _G.SecureHandlerSetFrameRef(owner, label, target)
    end
end

local function barRef(label, target)
    if refs[label] ~= target then
        refs[label] = target
        setRef(frame, label, target)
    end
end

function S.UseKeyDown()
    local fn = (C_CVar and C_CVar.GetCVarBool) or _G.GetCVarBool
    if type(fn) ~= "function" then return false end
    local ok, value = pcall(fn, "ActionButtonUseKeyDown")
    return ok and Kit.Bool(value) == true
end

function S.ApplyKeyDown()
    Kit.AfterCombat("BayzUI-UtilityBar.keydown", function()
        local keyDown = S.UseKeyDown()
        for _, b in ipairs(buttons) do b:SetAttribute("useOnKeyDown", keyDown) end
    end)
end

local function makeEdges(b)
    b.activeEdges = {}
    for edge = 1, 4 do
        local t = b:CreateTexture(nil, "OVERLAY")
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        t:SetVertexColor(0.95, 0.76, 0.33, 1)
        if edge == 1 then
            t:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
            t:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
            t:SetHeight(2)
        elseif edge == 2 then
            t:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
            t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
            t:SetHeight(2)
        elseif edge == 3 then
            t:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
            t:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
            t:SetWidth(2)
        else
            t:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
            t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
            t:SetWidth(2)
        end
        t:Hide()
        b.activeEdges[edge] = t
    end
end

local function applyOutline(fs)
    if not fs then return end
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.Text) == "function" then
        pcall(look.Text, fs, "outline")
        fs.__bzOutlined = true
        return
    end
    if fs.GetFont and fs.SetFont then
        local path, height = fs:GetFont()
        if path and height then pcall(fs.SetFont, fs, path, height, "OUTLINE") end
    end
    if fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
end
S.ApplyOutline = applyOutline

local function dressButton(b)
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetAllPoints()
    b.border:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.border:SetVertexColor(0.17, 0.22, 0.26, 0.90)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.shade = b:CreateTexture(nil, "OVERLAY")
    b.shade:SetAllPoints(b.icon)
    b.shade:SetColorTexture(0, 0, 0, 0.52)
    b.shade:Hide()
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.count:SetDrawLayer("OVERLAY", 6)
    applyOutline(b.count)
    local glow = b:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints(b.icon)
    glow:SetColorTexture(1, 0.86, 0.52, 0.16)
    local pushed = b:CreateTexture(nil, "OVERLAY")
    pushed:SetAllPoints(b.icon)
    pushed:SetColorTexture(0, 0, 0, 0.30)
    if b.SetPushedTexture then b:SetPushedTexture(pushed) else pushed:Hide() end
end

local function makeActionButton(index)
    local b = CreateFrame("Button", S.BUTTON_PREFIX .. index, frame, "SecureActionButtonTemplate")
    b.index = index
    dressButton(b)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints(b.icon)
    b.cooldown:SetFrameLevel(b:GetFrameLevel() + 2)
    if b.cooldown.SetDrawEdge then b.cooldown:SetDrawEdge(false) end
    if b.cooldown.SetHideCountdownNumbers then b.cooldown:SetHideCountdownNumbers(false) end
    makeEdges(b)

    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", S.UseKeyDown())
    b:SetAttribute("ctrl-type2", "none")
    local favBg = b:CreateTexture(nil, "OVERLAY", nil, 5)
    favBg:SetSize(7, 7)
    favBg:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
    favBg:SetColorTexture(0.06, 0.08, 0.11, 0.92)
    favBg:Hide()
    local favDot = b:CreateTexture(nil, "OVERLAY", nil, 6)
    favDot:SetSize(5, 5)
    favDot:SetPoint("CENTER", favBg, "CENTER", 0, 0)
    favDot:SetColorTexture(0.95, 0.76, 0.33, 1)
    favDot:Hide()
    b.favBg, b.favMark = favBg, favDot
    if ns.Bar then ns.Bar.SetupActionButton(b) end
    if ns.Painter then ns.Painter.SetupButton(b) end
    b:Hide()
    buttons[index] = b
    return b
end

local function makeMemoButton(index, add)
    local name = add and (S.MEMO_PREFIX .. "Add") or (S.MEMO_PREFIX .. index)
    local b = CreateFrame("Button", name, frame, "SecureActionButtonTemplate")
    b.index, b.isMemo, b.isAdd = index, true, add or nil
    dressButton(b)
    if add then
        b.plus = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        b.plus:SetPoint("CENTER", 0, 1)
        b.plus:SetText("+")
        b.plus:SetTextColor(0.788, 0.643, 0.937)
        b.icon:SetColorTexture(0.114, 0.157, 0.192, 0.96)
    end
    b:RegisterForClicks("AnyUp")
    if ns.Bar then ns.Bar.SetupMemoButton(b) end
    b:Hide()
    if not add then memoButtons[index] = b end
    return b
end

local nextIndex, nextMemo = 0, 0

local function takeFromPool(pool)
    local n = #pool
    if n == 0 then return nil end
    local bestPos, best = 1, pool[1]
    for i = 2, n do
        local cand = pool[i]
        if (cand.index or 0) < (best.index or 0) then
            bestPos, best = i, cand
        end
    end
    pool[bestPos] = pool[n]
    pool[n] = nil
    best._inPool = nil
    return best
end

function S.ButtonFor(entry)
    local b = byKey[entry.key]
    if b then return b end
    if entry.type == "memoadd" then
        b = S.addButton or makeMemoButton(0, true)
        S.addButton = b
    elseif entry.type == "memo" then
        b = takeFromPool(freeMemoButtons)
        if not b then
            nextMemo = nextMemo + 1
            b = memoButtons[nextMemo] or makeMemoButton(nextMemo)
        end
    else
        b = takeFromPool(freeButtons)
        if not b then
            nextIndex = nextIndex + 1
            b = buttons[nextIndex] or makeActionButton(nextIndex)
        end
    end
    b.key = entry.key
    byKey[entry.key] = b
    return b
end

local function bind(b, entry)
    local t, item, spell
    if entry.type == "item" then
        t = "item"
        item = entry.inventorySlot and tostring(entry.inventorySlot) or ("item:" .. tostring(entry.id))
    elseif entry.type == "spell" then
        t = "spell"
        spell = entry.id
    end
    if b.boundType ~= t or b.boundItem ~= item or b.boundSpell ~= spell then
        b:SetAttribute("type", t)
        b:SetAttribute("item", item)
        b:SetAttribute("spell", spell)
        b.boundType, b.boundItem, b.boundSpell = t, item, spell
        S.attributeWrites = (S.attributeWrites or 0) + 1
    end
end

local function release(b)
    if b.boundType ~= nil then
        b:SetAttribute("type", nil)
        b:SetAttribute("item", nil)
        b:SetAttribute("spell", nil)
        b.boundType, b.boundItem, b.boundSpell = nil, nil, nil
    end
    local oldKey = b.key
    if oldKey ~= nil then
        if byKey[oldKey] == b then byKey[oldKey] = nil end
        if ns.Facts and ns.Facts.ForgetState then ns.Facts.ForgetState(oldKey) end
        b.key = nil
    end
    b.entry = nil
    b.tipWaitFor = nil
    b.flickerTrack = nil
    b:Hide()
    if b.hideBtn then b.hideBtn:Hide() end
    if b.favMark then b.favMark:Hide() end
    if b.favBg then b.favBg:Hide() end
    if b.shade then b.shade:Hide() end
    if b.cooldown then
        if b.cooldown.Clear then pcall(b.cooldown.Clear, b.cooldown) end
        b.cooldown:Hide()
    end
    if b.activeEdges then
        for _, edge in ipairs(b.activeEdges) do edge:Hide() end
    end
    if not b.isAdd then
        if b.count then b.count:SetText("") end
        if b.icon and b.icon.SetDesaturated then b.icon:SetDesaturated(false) end
        if b.border then b.border:SetVertexColor(0.17, 0.22, 0.26, 0.90) end
        b.memoIcon = nil
        if not b._inPool then
            b._inPool = true
            if b.isMemo then
                freeMemoButtons[#freeMemoButtons + 1] = b
            else
                freeButtons[#freeButtons + 1] = b
            end
        end
    end
end

function S.HeaderFor(cat)
    local h = headers[cat]
    if h then return h end

    h = CreateFrame("Button", "BayzUIUtilityBarHeader_" .. cat, frame, "SecureHandlerClickTemplate")
    h.cat = cat
    h:SetHeight(S.HEADER_H)
    h:RegisterForClicks("LeftButtonUp")
    h:RegisterForDrag("LeftButton")
    h:SetAttribute("_onclick", S.HEADER_CLICK)
    setRef(h, "bar", frame)
    h.bg = h:CreateTexture(nil, "BACKGROUND")
    h.bg:SetAllPoints()
    h.bg:SetColorTexture(0.114, 0.157, 0.192, 0.92)
    h.label = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h.label:SetPoint("LEFT", 12, 0)
    h.label:SetJustifyH("LEFT")
    h.label:SetTextColor(0.929, 0.957, 0.969)
    applyOutline(h.label)
    h.grip = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h.grip:SetPoint("RIGHT", -8, 0)
    h.grip:SetText("↕")
    h.grip:SetTextColor(0.788, 0.643, 0.937, 0.85)
    applyOutline(h.grip)
    h.accent = h:CreateTexture(nil, "ARTWORK")
    h.accent:SetColorTexture(0.788, 0.643, 0.937, 0.95)
    h.accent:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
    h.accent:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
    h.accent:SetWidth(2)
    if ns.Bar then ns.Bar.SetupHeader(h) end
    h:Hide()
    headers[cat] = h
    return h
end

function S.HeaderCat(slot) return S.slotCats and S.slotCats[slot] or nil end

function S.IsFolded(slot)
    local v = frame:GetAttribute("fold" .. tostring(slot))
    return v and true or false
end

function S.ApplyHeaderMouse()
    Kit.AfterCombat("BayzUI-UtilityBar.headermouse", function()
        local db = ns.db
        local on = (ns.hoverUIActive or (db and not db.locked)) and true or false
        for _, h in pairs(headers) do
            if h.mouseOn ~= on then
                h:EnableMouse(on)
                h.mouseOn = on
            end
        end
    end)
end

local handleCache = setmetatable({}, { __mode = "k" })
local frameOf = setmetatable({}, { __mode = "k" })
local function handle(f)
    if not f then return nil end
    local h = handleCache[f]
    if h then return h end
    h = {
        GetAttribute = function(_, k) return f:GetAttribute(k) end,
        SetAttribute = function(_, k, v) f:SetAttribute(k, v) end,
        GetFrameRef = function(_, label) return handle(refs[label]) end,
        ClearAllPoints = function() f:ClearAllPoints() end,
        SetPoint = function(_, p, rel, rp, x, y) f:SetPoint(p, frameOf[rel] or rel, rp, x, y) end,
        Show = function() f:Show() end,
        Hide = function() f:Hide() end,
        SetHeight = function(_, v) f:SetHeight(v) end,
        RunAttribute = function(_, name) S.RunDirect(f, f:GetAttribute(name)) end,
    }
    handleCache[f] = h
    frameOf[h] = f
    return h
end

function S.RunDirect(f, body)
    if type(body) ~= "string" or Kit.InCombat() then return false end
    local chunk = loadstring(body, "=layout")
    if not chunk then return false end
    setfenv(chunk, { self = handle(f) })
    return (pcall(chunk))
end

function S.RunLayout()
    if type(frame.Execute) == "function" then
        local ok = pcall(frame.Execute, frame, 'self:RunAttribute("_layout")')
        if ok then return true end
    end
    return S.RunDirect(frame, S.LAYOUT)
end

S.applied = { cats = {}, byCat = {}, count = {} }

local function anchor(db)
    local left, top, bottom = frame:GetLeft(), frame:GetTop(), frame:GetBottom()
    if ns.draggingTitle or not (left and top and bottom) then return end
    frame:ClearAllPoints()
    if db.growUp then
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
        db.position = { "BOTTOMLEFT", "BOTTOMLEFT", left, bottom }
    else
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        db.position = { "TOPLEFT", "BOTTOMLEFT", left, top }
    end
end

function S.Apply()
    if Kit.InCombat() then
        Kit.AfterCombat("BayzUI-UtilityBar.layout", S.Apply)
        return false
    end
    local db = ns.db
    if not db or not ns.Catalog then return false end
    local plan = ns.Catalog.Plan()
    local size = db.size or 36
    local step = size + 4
    local cols = math.max(1, db.columns or 8)
    local width = math.max(190, db.manualWidth or (16 + cols * step))
    cols = math.max(1, math.floor((width - 16) / step))

    local slots = {}
    if db.unified then
        local all = {}
        for _, e in ipairs(plan.entries) do all[#all + 1] = e end
        slots[1] = { cat = nil, list = all }
    else
        for _, cat in ipairs(plan.cats) do slots[#slots + 1] = { cat = cat, list = plan.byCat[cat] } end
    end

    local wantedKeys = {}
    for _, slot in ipairs(slots) do
        for _, e in ipairs(slot.list) do
            if e and e.key ~= nil then wantedKeys[e.key] = true end
        end
    end
    local toRelease = {}
    for k, b in pairs(byKey) do
        if not wantedKeys[k] then toRelease[#toRelease + 1] = b end
    end
    for _, b in ipairs(toRelease) do release(b) end

    local used = {}
    for i, slot in ipairs(slots) do
        for j, e in ipairs(slot.list) do
            local b = S.ButtonFor(e)
            used[b] = true
            b.entry = e
            if b.SetSize then b:SetSize(size, size) end
            if not b.isMemo then bind(b, e) end
            barRef("b" .. i .. "_" .. j, b)
        end
        frame:SetAttribute("n" .. i, #slot.list)
        if slot.cat then
            local h = S.HeaderFor(slot.cat)
            h:SetAttribute("slot", i)
            h:SetWidth(width - 16)
            barRef("h" .. i, h)
            frame:SetAttribute("fold" .. i, db.collapsed[slot.cat] and true or false)
        else
            frame:SetAttribute("fold" .. i, false)
        end
    end

    local stray = {}
    for _, b in pairs(byKey) do
        if not used[b] then stray[#stray + 1] = b end
    end
    for _, b in ipairs(stray) do release(b) end
    if ns.Facts and ns.Facts.PruneStates then ns.Facts.PruneStates(wantedKeys) end
    local shownCats = {}
    for _, slot in ipairs(slots) do if slot.cat then shownCats[slot.cat] = true end end
    for cat, h in pairs(headers) do
        if not shownCats[cat] then
            h:SetAttribute("slot", nil)
            h:Hide()
        end
    end
    frame:SetAttribute("ncat", #slots)
    frame:SetAttribute("step", step)
    frame:SetAttribute("cols", cols)
    frame:SetAttribute("minh", db.manualHeight or 0)
    frame:SetAttribute("unified", db.unified and true or false)
    frame:SetAttribute("barFold", db.barCollapsed and true or false)
    frame:SetWidth(width)
    anchor(db)
    S.RunLayout()

    if db.visible then frame:Show() else frame:Hide() end

    local applied = { cats = {}, byCat = {}, count = {}, width = width, slots = #slots }
    S.slotCats = {}
    for i, slot in ipairs(slots) do
        if slot.cat then
            applied.cats[#applied.cats + 1] = slot.cat
            applied.byCat[slot.cat] = slot.list
            S.slotCats[i] = slot.cat
            local n = #slot.list
            if slot.cat == "memo" then n = n - 1 end
            applied.count[slot.cat] = n
        end
    end
    S.applied = applied
    S.ApplyHeaderMouse()
    if ns.Painter then
        ns.Painter.MarkAll("all")
        ns.Painter.Decor()
    end
    return true
end

function S.SavePosition()
    local db = ns.db
    if not db then return end
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    db.position = { point or "CENTER", relativePoint or "CENTER", Kit.Num(x) or 0, Kit.Num(y) or 0 }
end

function S.Login()
    Kit.AfterCombat("BayzUI-UtilityBar.login", function()
        local db = ns.db
        local p = db and db.position
        frame:ClearAllPoints()
        if p then
            frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        else
            frame:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
        end
        S.Apply()
    end)
end
