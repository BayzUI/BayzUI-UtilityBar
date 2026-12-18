local ADDON_NAME, ns = ...
local Kit = ns.Kit
local F = ns.Facts
local S = ns.Skeleton
local P = ns.Painter
local type, pairs, ipairs, pcall, math = type, pairs, ipairs, pcall, math

local B = {}
ns.Bar = B
local frame = ns.MainFrame

local function now() return GetTime() end

local TITLE_HOVER_DELAY = 0
function B.titleHoverDue(since, t, overTitle)
    if not overTitle or type(since) ~= "number" or type(t) ~= "number" then return false end

    return t - since + 0.001 >= TITLE_HOVER_DELAY
end

B.TOOLTIP_DELAY = 0.25
B.MIN_TOOLTIP_DELAY = 0.15
function B.tooltipDue(button, due, t)

    return button ~= nil and type(due) == "number" and type(t) == "number" and t + 0.001 >= due
end
function B.tooltipDelay()
    local tipAddon = _G.BayzUI_Tooltip
    if type(tipAddon) == "table" and type(tipAddon.ShowDelay) == "function" then
        local ok, d = pcall(tipAddon.ShowDelay)
        d = ok and Kit.Num(d) or nil
        if d then return math.max(B.MIN_TOOLTIP_DELAY, d) end
    end
    return B.TOOLTIP_DELAY
end

local driver = CreateFrame("Frame")
driver:Hide()
local hoverExit = 0
local mouseWatch = false

function B.Wake() driver:Show() end
function B.DriverBusy() return driver:IsShown() and true or false end

local function overBar()
    local ok, v = pcall(frame.IsMouseOver, frame)
    if ok and v then return true end
    local r = B.resizeHandle
    ok, v = pcall(r.IsMouseOver, r)
    return ok and v and true or false
end

local function targetAlpha()
    local db = ns.db
    if not db then return 1 end
    local a = 1
    if db.fade and not (ns.hoverUIActive or ns.draggingTitle or mouseWatch
        or (ns.ConfigFrame and ns.ConfigFrame:IsShown())) then
        if not (Kit.InCombat() and frame:IsShown()) then a = 0 end
    end
    return a
end
B.TargetAlpha = targetAlpha

local hiddenRect
local function rectNow()
    local ok, l, b, w, h = pcall(frame.GetRect, frame)
    l, b, w, h = Kit.Num(l), Kit.Num(b), Kit.Num(w), Kit.Num(h)
    if ok and l and b and w and h then return { l, b, w, h } end
    return nil
end

function B.CursorInBar()
    local r = hiddenRect or rectNow()
    if not r then return false end
    local ok, x, y = pcall(GetCursorPosition)
    x, y = ok and Kit.Num(x), ok and Kit.Num(y)
    if not x or not y then return false end
    local okS, s = pcall(frame.GetEffectiveScale, frame)
    s = okS and Kit.Num(s) or 1
    if s <= 0 then s = 1 end
    x, y = x / s, y / s
    return x >= r[1] and x <= r[1] + r[3] and y >= r[2] and y <= r[2] + r[4]
end

local sensorOn = false
local function sensorTick()
    local db = ns.db
    if not (ns.fadeHidden and db and db.fade and db.visible) then
        sensorOn = false
        return
    end
    if not Kit.InCombat() and B.CursorInBar() then
        sensorOn = false
        mouseWatch = true
        B.FadeShow()
        return
    end
    C_Timer.After(0.1, sensorTick)
end
function B.StartSensor()
    if sensorOn or not (C_Timer and type(C_Timer.After) == "function") then return end
    sensorOn = true
    C_Timer.After(0.1, sensorTick)
end
function B.SensorOn() return sensorOn end

function B.FadeHide()
    if Kit.InCombat() or ns.fadeHidden then return false end
    hiddenRect = rectNow()
    ns.fadeHidden = true
    if ns.hoverUIActive then ns:ShowHoverUI(false) end
    frame:SetAlpha(0)
    frame:Hide()
    B.StartSensor()
    return true
end

function B.FadeShow()
    if not ns.fadeHidden then return true end
    if Kit.InCombat() then return false end
    ns.fadeHidden = false
    hiddenRect = nil
    if ns.db and ns.db.visible then frame:Show() end
    B.Wake()
    return true
end

driver:SetScript("OnUpdate", function(self, elapsed)
    local busy = false

    if ns.draggingCategory then
        busy = true
        B.DragStep()
    end

    if ns.hoverUIActive then
        busy = true
        if ns.draggingTitle or ns.draggingCategory or B.sizing or overBar() then
            hoverExit = 0
        else
            hoverExit = hoverExit + elapsed
            if hoverExit >= 0.15 then ns:ShowHoverUI(false) end
        end
    end

    if mouseWatch then
        busy = true
        if not overBar() then mouseWatch = false end
    end

    local target, cur = targetAlpha(), frame:GetAlpha()
    if math.abs(cur - target) > 0.005 then
        busy = true
        local stepA = elapsed * 5
        if cur < target then cur = math.min(target, cur + stepA) else cur = math.max(target, cur - stepA) end
        frame:SetAlpha(cur)
    end
    if target <= 0 and cur <= 0.005 and frame:IsShown() then B.FadeHide() end
    if not busy then self:Hide() end
end)

function B.MouseCame()
    if ns.db and ns.db.fade and not mouseWatch then
        mouseWatch = true
        B.Wake()
    end
end

function B.UpdateFade()
    local db = ns.db
    local wantShown = db and (not db.fade or (ns.ConfigFrame and ns.ConfigFrame:IsShown()))
    if ns.fadeHidden and wantShown then
        Kit.AfterCombat("BayzUI-UtilityBar.fadeShow", B.FadeShow)
    end
    if P and P.Decor then P.Decor() end
    B.Wake()
end

local pendingTip, pendingTipDue, tipToken = nil, 0, 0

local function ownsTooltip(owner)
    local tip = GameTooltip
    if type(tip.IsOwned) ~= "function" then return true end
    local ok, v = pcall(tip.IsOwned, tip, owner)
    return ok and v and true or false
end

function B.ShowPendingTip(token)
    if token ~= tipToken or not pendingTip then return end
    if not B.tooltipDue(pendingTip, pendingTipDue, now()) then return end
    local b = pendingTip
    pendingTip = nil
    if b:IsVisible() and b.entry then
        if b.isMemo then B.ShowMemoTooltip(b) else B.ShowEntryTooltip(b) end
    end
end

function B.StartTipWait(b)
    tipToken = tipToken + 1
    local token = tipToken
    local reader = _G.BayzUI_Tooltip
    if type(reader)=="table" and reader.immediateHover and not b.isMemo then
        pendingTip, pendingTipDue = nil, nil
        if b.entry and b:IsVisible() then

            if b.entry.type=="item" and not F.ItemDataReady(b.entry) then
                b.tipWaitFor = b.entry.id
                F.Reload(b.entry.id)
            end
            B.ShowEntryTooltip(b, true)
        end
        return
    end
    local delay = B.tooltipDelay()
    pendingTip, pendingTipDue = b, now() + delay
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(delay, function() B.ShowPendingTip(token) end)
    end
end

function B.CancelTipWait(b)
    if pendingTip == b then pendingTip = nil end
    tipToken = tipToken + 1
end

function B.TooltipDataArrived(itemID)
    for _, b in ipairs(ns.buttons) do
        if b.tipWaitFor == itemID and b.entry and b:IsVisible() then
            local ok, over = pcall(b.IsMouseOver, b)
            b.tipWaitFor = nil
            if ok and over then B.ShowEntryTooltip(b, true) end
        end
    end
end

function B.ShowEntryTooltip(b, waited)
    local entry = b.entry
    if not entry then return end
    if entry.type == "item" and not waited and not F.ItemDataReady(entry) and F.Reload(entry.id) ~= false then
        b.tipWaitFor = entry.id
        local token = tipToken
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(1, function()
                if b.tipWaitFor == entry.id and token == tipToken then
                    b.tipWaitFor = nil
                    local ok, over = pcall(b.IsMouseOver, b)
                    if ok and over then B.ShowEntryTooltip(b, true) end
                end
            end)
        end
        return
    end
    local equippedItem = entry.type == "item" and entry.inventorySlot
    local tipAddon = _G.BayzUI_Tooltip
    if type(tipAddon) == "table" and type(tipAddon.ShowNextWithoutDelay) == "function" then
        pcall(tipAddon.ShowNextWithoutDelay, b, entry.type == "item")
    end
    if type(tipAddon) == "table" and type(tipAddon.BeginUtilityBarItemHover) == "function" then
        pcall(tipAddon.BeginUtilityBarItemHover, equippedItem and b or nil)
    end
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    if entry.type == "item" then
        if entry.inventorySlot and GameTooltip.SetInventoryItem then
            GameTooltip:SetInventoryItem("player", entry.inventorySlot)
        elseif GameTooltip.SetItemByID then
            GameTooltip:SetItemByID(entry.id)
        end
    elseif GameTooltip.SetSpellByID then
        GameTooltip:SetSpellByID(entry.id)
    end
    GameTooltip:Show()
    if equippedItem and type(tipAddon) == "table" and type(tipAddon.RefreshCursorPlacement) == "function" then
        pcall(tipAddon.RefreshCursorPlacement, GameTooltip, b)
    end
end

local function tagLine()
    GameTooltip:AddDoubleLine(" ", ns.TITLE, 0, 0, 0, 0.5, 0.5, 0.5)
end
local function refit()
    local sizer = _G.BayzUITooltipTagSizer
    if type(sizer) == "table" and type(sizer.Refit) == "function" then pcall(sizer.Refit, GameTooltip) end
end

function B.ShowMemoTooltip(b)
    local M = ns.Memo
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    if b.isAdd then
        GameTooltip:SetText(ns:L("memoNew"), 0.788, 0.643, 0.937)
        GameTooltip:AddLine(ns:L("memoAddTip"), 0.929, 0.957, 0.969, true)
        GameTooltip:AddLine(ns:L("memoHint"), 0.655, 0.725, 0.773, true)
    else
        local memo = b.entry and M.Get(b.entry.memoId)
        local lines = memo and M.TooltipLines(memo) or {}
        local name = M.Title and M.Title(memo)
        if name then

            GameTooltip:SetText(name, 0.788, 0.643, 0.937, 1, true)
            if #lines == 0 then GameTooltip:AddLine(ns:L("memoEmpty"), 0.655, 0.725, 0.773) end
            for i = 1, #lines do GameTooltip:AddLine(lines[i], 0.929, 0.957, 0.969, true) end
        elseif #lines == 0 then
            GameTooltip:SetText(ns:L("memoEmpty"), 0.655, 0.725, 0.773)
        else
            GameTooltip:SetText(lines[1], 0.788, 0.643, 0.937, 1, true)
            for i = 2, #lines do GameTooltip:AddLine(lines[i], 0.929, 0.957, 0.969, true) end
        end
        GameTooltip:AddLine(ns:L("memoClickEdit"), 0.655, 0.725, 0.773)
    end
    tagLine()
    GameTooltip:Show()
    refit()
end

local function hideLeave(self)
    B.CancelTipWait(self)
    if ownsTooltip(self) then GameTooltip:Hide() end
end

local function makeHideButton(b)
    local hideBtn = CreateFrame("Button", nil, b)
    hideBtn:SetSize(14, 14)
    hideBtn:SetPoint("TOPRIGHT", b, "TOPRIGHT", 2, 2)
    hideBtn:SetFrameLevel(b:GetFrameLevel() + 6)
    local hbg = hideBtn:CreateTexture(nil, "BACKGROUND")
    hbg:SetAllPoints()
    hbg:SetColorTexture(0.10, 0.06, 0.05, 0.92)
    local hedge = hideBtn:CreateTexture(nil, "BORDER")
    hedge:SetPoint("TOPLEFT", -1, 1)
    hedge:SetPoint("BOTTOMRIGHT", 1, -1)
    hedge:SetColorTexture(0.72, 0.30, 0.24, 0.95)
    hedge:SetDrawLayer("BACKGROUND", -1)
    local hx = hideBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hx:SetPoint("CENTER", 0, 1)
    hx:SetText("x")
    hx:SetTextColor(1, 0.78, 0.70)
    hideBtn:SetScript("OnClick", function(self)
        local owner = self:GetParent()
        local e = owner.entry
        if not ns.db or not e or not e.hideKey then return end
        ns.db.hidden[e.hideKey] = true
        self:Hide()
        GameTooltip:Hide()
        ns.RequestLayout()
        if ns.ConfigFrame and ns.ConfigFrame:IsShown() and ns.ConfigFrame.updateLabels then
            ns.ConfigFrame.updateLabels()
        end
    end)
    hideBtn:SetScript("OnEnter", function(self)
        hbg:SetColorTexture(0.42, 0.12, 0.09, 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns:L("hideIcon"), 1, 0.82, 0.60)
        tagLine()
        GameTooltip:Show()
        refit()
    end)
    hideBtn:SetScript("OnLeave", function(self)
        hbg:SetColorTexture(0.10, 0.06, 0.05, 0.92)
        GameTooltip:Hide()
        if not self:GetParent():IsMouseOver() then self:Hide() end
    end)
    hideBtn:Hide()
    b.hideBtn = hideBtn
end

function B.SetupActionButton(b)
    makeHideButton(b)
    b:SetScript("OnEnter", function(self)
        if not self.entry then return end
        B.MouseCame()
        if ns.hoverUIActive and ns.db and not ns.db.locked then self.hideBtn:Show() end
        B.StartTipWait(self)
    end)
    b:SetScript("OnLeave", function(self)
        hideLeave(self)
        if not self.hideBtn:IsMouseOver() then self.hideBtn:Hide() end
    end)
end

function B.SetupMemoButton(b)
    b:SetScript("OnEnter", function(self)
        if not self.entry then return end
        B.MouseCame()
        B.StartTipWait(self)
    end)
    b:SetScript("OnLeave", hideLeave)

    b:HookScript("OnClick", function(self)
        GameTooltip:Hide()
        B.CancelTipWait(self)
        if not ns.MemoEditor then return end
        if self.isAdd then
            ns.MemoEditor.NewMemo()
        elseif self.entry then
            ns.MemoEditor.Toggle(self.entry.memoId)
        end
    end)
end

local dragBadge = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
dragBadge:SetSize(140, 22)
dragBadge:SetFrameStrata("TOOLTIP")
dragBadge:Hide()
ns.UIKit:ApplyBackdrop(dragBadge)
dragBadge:SetBackdropColor(0.14, 0.11, 0.20, 0.96)
dragBadge:SetBackdropBorderColor(0.788, 0.643, 0.937, 1)
dragBadge.text = dragBadge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
dragBadge.text:SetPoint("CENTER", 0, 0)
dragBadge.text:SetTextColor(0.929, 0.957, 0.969)
B.dragBadge = dragBadge

local DRAG_CLICK_GUARD = 0.3
local function setDragging(h, on)
    Kit.AfterCombat(nil, function() h:SetAttribute("dragging", on or nil) end)
end

function B.EndCategoryDrag()
    local cat = ns.draggingCategory
    if not cat then return end
    ns.draggingCategory = nil
    dragBadge:Hide()
    local h = S.headers[cat]
    if h then
        h.dragEndedAt = now()
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(DRAG_CLICK_GUARD, function() setDragging(h, false) end)
        else
            setDragging(h, false)
        end
    end
    ns.RequestLayout()
    P.Decor()
    if ns.ConfigFrame and ns.ConfigFrame:IsShown() and ns.ConfigFrame.updateLabels then ns.ConfigFrame.updateLabels() end
end

function B.DragStep()
    if Kit.InCombat() or not IsMouseButtonDown("LeftButton") then
        B.EndCategoryDrag()
        return
    end
    local cx, cy = GetCursorPosition()
    local uScale = dragBadge:GetEffectiveScale() or 1
    dragBadge:ClearAllPoints()
    dragBadge:SetPoint("LEFT", UIParent, "BOTTOMLEFT", cx / uScale + 14, cy / uScale)
    local curY = cy / (frame:GetEffectiveScale() or 1)
    local order = ns.order
    local fromIdx
    for i, k in ipairs(order) do
        if k == ns.draggingCategory then fromIdx = i end
    end
    if not fromIdx then return end
    for i, k in ipairs(order) do
        local h = S.headers[k]
        if k ~= ns.draggingCategory and h and h:IsShown() then
            local _, hy = h:GetCenter()
            if hy and ((i < fromIdx and curY > hy) or (i > fromIdx and curY < hy)) then
                table.remove(order, fromIdx)
                table.insert(order, i, ns.draggingCategory)
                ns.db.order = order
                S.Apply()
                if ns.ConfigFrame and ns.ConfigFrame:IsShown() and ns.ConfigFrame.updateLabels then
                    ns.ConfigFrame.updateLabels()
                end
                return
            end
        end
    end
end

function B.SetupHeader(h)
    h:SetScript("OnDragStart", function(self)
        if not ns.db or ns.db.locked or Kit.InCombat() then return end
        ns.draggingCategory = self.cat
        self:SetAttribute("dragging", true)
        self.bg:SetColorTexture(0.24, 0.19, 0.32, 0.98)
        dragBadge.text:SetText("↕  " .. ns:GetGroupLabel(self.cat))
        dragBadge:SetWidth(math.max(110, (dragBadge.text:GetStringWidth() or 0) + 24))
        dragBadge:Show()
        B.Wake()
    end)
    h:SetScript("OnDragStop", function(self)
        if ns.draggingCategory == self.cat then B.EndCategoryDrag() end
    end)
    h:SetScript("OnEnter", function(self)
        self.hovered = true
        B.MouseCame()
        local active = ns.draggingCategory == self.cat
        self.bg:SetColorTexture(active and 0.24 or 0.16, active and 0.19 or 0.22, active and 0.32 or 0.27, 0.98)
    end)
    h:SetScript("OnLeave", function(self)
        self.hovered = nil
        local active = ns.draggingCategory == self.cat
        self.bg:SetColorTexture(active and 0.24 or 0.114, active and 0.19 or 0.157, active and 0.32 or 0.192,
            active and 0.98 or 0.92)
    end)

    h:HookScript("OnClick", function(self)
        if self:GetAttribute("dragging") then return end
        local slot = self:GetAttribute("slot")
        if not slot or not ns.db then return end
        ns.db.collapsed[self.cat] = S.IsFolded(slot)
        self.labelText = nil
        P.HeaderLabel(self, slot)
        P.MarkAll("all")
    end)
end

local titleStrip = CreateFrame("Frame", nil, frame, "BackdropTemplate")
titleStrip:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
titleStrip:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
titleStrip:SetHeight(28)
titleStrip:EnableMouse(false)
ns.UIKit:ApplyBackdrop(titleStrip, 1, 0)
titleStrip:SetBackdropColor(0.114, 0.157, 0.192, 0.92)
titleStrip:SetBackdropBorderColor(0.204, 0.298, 0.357, 0.85)
local titleAccent = titleStrip:CreateTexture(nil, "OVERLAY")
titleAccent:SetHeight(1)
titleAccent:SetPoint("BOTTOMLEFT", titleStrip, "BOTTOMLEFT", 1, 0)
titleAccent:SetPoint("BOTTOMRIGHT", titleStrip, "BOTTOMRIGHT", -1, 0)
titleAccent:SetColorTexture(0.788, 0.643, 0.937, 0.95)
titleStrip.accent = titleAccent
B.titleStrip = titleStrip

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
title:SetPoint("LEFT", titleStrip, "LEFT", 10, 0)
title:SetTextColor(0.788, 0.643, 0.937)
title:SetText(ns.TITLE)
title:SetDrawLayer("OVERLAY", 2)

local function control(name, iconName, xOffset, tipKey, onClick)
    local b = CreateFrame("Button", name, frame, "BackdropTemplate")
    b:SetSize(22, 22)
    b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", xOffset, -3)
    b:SetFrameLevel(frame:GetFrameLevel() + 12)
    ns.UIKit:ApplyBackdrop(b)
    b:SetBackdropColor(0.114, 0.157, 0.192, 0.94)
    b:SetBackdropBorderColor(0.204, 0.298, 0.357, 0.95)
    local icon = b:CreateTexture(nil, "ARTWORK")
    b.icon = icon
    icon:SetPoint("TOPLEFT", 3, -3)
    icon:SetPoint("BOTTOMRIGHT", -3, 3)
    icon:SetTexture(ns.MEDIA_PATH .. iconName .. ".tga")
    b:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.20, 0.16, 0.27, 0.98)
        self:SetBackdropBorderColor(0.788, 0.643, 0.937, 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.TITLE, 0.788, 0.643, 0.937)
        GameTooltip:AddLine(ns:L(tipKey), 0.929, 0.957, 0.969, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self:SetBackdropColor(0.114, 0.157, 0.192, 0.94)
        self:SetBackdropBorderColor(0.204, 0.298, 0.357, 0.95)
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", onClick)
    b:Hide()
    return b
end

function B.SetAllCollapsed(collapsed)
    local db = ns.db
    if not db then return end
    for _, k in ipairs(ns.order) do db.collapsed[k] = collapsed end
    ns.RequestLayout()
end

local function toggleFoldAll()
    local db = ns.db
    if not db then return end
    local allCollapsed = true
    for _, k in ipairs(ns.order) do
        if not db.collapsed[k] then allCollapsed = false end
    end
    B.SetAllCollapsed(not allCollapsed)
end

B.foldBtn = control("BayzUIUtilityBarFoldButton", "fold", -56, "foldTip", toggleFoldAll)

B.gearBtn = control("BayzUIUtilityBarSettingsButton", "gear", -6, "gearTip", function() ns:ToggleOptions() end)

function B.SetLocked(locked)
    local db = ns.db
    if not db then return end
    db.locked = locked and true or false
    S.ApplyHeaderMouse()
    P.Decor()
    if ns.ConfigFrame and ns.ConfigFrame:IsShown() and ns.ConfigFrame.updateLabels then ns.ConfigFrame.updateLabels() end
end

B.lockBtn = control("BayzUIUtilityBarLockButton", "unlock", -31, "lockTip", function()
    if ns.db then B.SetLocked(not ns.db.locked) end
end)

local resizeHandle = CreateFrame("Button", "BayzUIUtilityBarResizeHandle", frame)
resizeHandle:SetSize(16, 16)
resizeHandle:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
resizeHandle:SetFrameLevel(frame:GetFrameLevel() + 15)
frame.__bzHasResizeGrip = true
if ns.GamePad and ns.GamePad.StyleResizeGrip then ns.GamePad.StyleResizeGrip(resizeHandle, frame, -2, 2) end
resizeHandle:RegisterForClicks("RightButtonUp")
resizeHandle:RegisterForDrag("LeftButton")
resizeHandle:SetScript("OnClick", function(_, button)
    if button == "RightButton" and ns.db and not ns.db.locked and not Kit.InCombat() then
        ns.db.manualWidth, ns.db.manualHeight = nil, nil
        ns.RequestLayout()
    end
end)
resizeHandle:Hide()
B.resizeHandle = resizeHandle

local function saveSize()
    local db = ns.db
    if not db then return end
    db.manualWidth = math.floor(frame:GetWidth() + 0.5)
    db.manualHeight = math.floor(frame:GetHeight() + 0.5)
    db.columns = math.max(1, math.floor((db.manualWidth - 16) / ((db.size or 36) + 4)))
end

resizeHandle:SetScript("OnDragStart", function()
    if ns.db and not ns.db.locked and not Kit.InCombat() then
        B.sizing = true
        if ns.GamePad and ns.GamePad.AnchorTopLeft then ns.GamePad.AnchorTopLeft(frame) end
        frame:StartSizing("BOTTOMRIGHT")
    end
end)
resizeHandle:SetScript("OnDragStop", function()
    if not B.sizing then return end
    B.sizing = false
    if Kit.InCombat() then return end
    frame:StopMovingOrSizing()
    saveSize()
    S.SavePosition()
    ns.RequestLayout()
end)

local titleHover = CreateFrame("Button", nil, frame, "BackdropTemplate")
titleHover:SetAllPoints(titleStrip)
titleHover:SetFrameLevel(titleStrip:GetFrameLevel() + 2)
titleHover:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
titleHover:SetBackdropBorderColor(0.788, 0.643, 0.937, 0)
titleHover:EnableMouse(true)
titleHover:RegisterForClicks("LeftButtonUp", "RightButtonUp")
titleHover:RegisterForDrag("LeftButton")
B.titleHover = titleHover

titleHover:SetScript("OnDragStart", function(self)
    if not ns.db or Kit.InCombat() then return end
    if ns.db.locked and not IsControlKeyDown() then return end
    self.justDragged = true
    ns.draggingTitle = true
    frame:StartMoving()
    if not ns.hoverUIActive then ns:ShowHoverUI(true) end
end)
titleHover:SetScript("OnDragStop", function()
    if not ns.draggingTitle then return end
    ns.draggingTitle = false
    if Kit.InCombat() then return end
    frame:StopMovingOrSizing()
    S.SavePosition()
    ns.RequestLayout()
end)
titleHover:SetScript("OnClick", function(self, button)
    if self.justDragged then
        self.justDragged = nil
        return
    end
    if button == "LeftButton" then
        toggleFoldAll()
    elseif button == "RightButton" then
        ns:ToggleOptions()
    end
end)

local titleHoverSince
titleHover:SetScript("OnEnter", function(self)
    titleHoverSince = nil
    B.MouseCame()
    if not ns.hoverUIActive then ns:ShowHoverUI(true) end
    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
    GameTooltip:SetText(ns.TITLE, 0.788, 0.643, 0.937)
    GameTooltip:AddLine("좌클릭: 전체 접기 / 펼치기  |  우클릭: 설정 열기", 0.929, 0.957, 0.969, true)
    GameTooltip:AddLine(ns:L("helpMove"), 0.655, 0.725, 0.773, true)
    GameTooltip:AddLine(ns:L("helpReorder"), 0.655, 0.725, 0.773, true)
    GameTooltip:AddLine(ns:L("hideHint"), 0.655, 0.725, 0.773, true)
    GameTooltip:Show()
end)
titleHover:SetScript("OnLeave", function()
    titleHoverSince = nil
    GameTooltip:Hide()
end)

function B.DecorControls()
    local db = ns.db
    if not db then return end
    local show = ns.hoverUIActive and true or false
    B.foldBtn:SetShown(show)
    B.gearBtn:SetShown(show)
    B.lockBtn:SetShown(show)
    resizeHandle:SetShown(not db.locked)
    titleHover:SetBackdropBorderColor(0.788, 0.643, 0.937, 0)
    B.lockBtn.icon:SetTexture(ns.MEDIA_PATH .. (db.locked and "lock" or "unlock") .. ".tga")
end

function ns:ShowHoverUI(show)
    self.hoverUIActive = show and true or false
    hoverExit = 0
    if not show then
        for _, b in ipairs(ns.buttons) do
            if b.hideBtn then b.hideBtn:Hide() end
        end
    end
    S.ApplyHeaderMouse()
    P.Decor()
    B.Wake()
end

function B.CombatStarts()
    if ns.draggingCategory then B.EndCategoryDrag() end

    local db = ns.db
    if db and db.fade and db.visible then B.FadeShow() end
    if frame:IsShown() then frame:SetAlpha(1) end
    if not (ns.draggingTitle or B.sizing) then return end
    local wasSizing = B.sizing
    ns.draggingTitle, B.sizing = false, false
    frame:StopMovingOrSizing()
    if wasSizing then saveSize() end
    S.SavePosition()
end

function ns.RequestLayout()
    Kit.Defer("BayzUI-UtilityBar.request", function() S.Apply() end)
end

function ns:RefreshToolbar()
    if ns.Catalog then ns.Catalog.MarkAll() end
    ns.RequestLayout()
end

local ev = CreateFrame("Frame")
B.events = ev

local function on(event, fn) return Kit.On(ev, event, fn) end
local function onPlayer(event, fn) return Kit.OnUnit(ev, event, "player", fn) end

local function usable() P.MarkAll("usable") end

on("ADDON_LOADED", function(_, _, name)
    if name == ADDON_NAME and not ns.db then ns:InitDB() end
end)

on("PLAYER_LOGIN", function() B.Login() end)
on("PLAYER_REGEN_DISABLED", function() B.CombatStarts() end)
on("PLAYER_REGEN_ENABLED", function()
    B.Wake()
    usable()
end)
on("BAG_UPDATE", function(_, _, bag) if ns.ready then ns.Catalog.MarkBag(bag) end end)
on("BAG_UPDATE_DELAYED", function() if ns.ready then P.MarkAll("counts") end end)
on("PLAYER_EQUIPMENT_CHANGED", function(_, _, slot) if ns.ready then ns.Catalog.MarkSlot(slot) end end)
on("SPELLS_CHANGED", function()
    if not ns.ready then return end
    ns.Catalog.MarkSpells()
    usable()
end)
on("LEARNED_SPELL_IN_SKILL_LINE", function() if ns.ready then ns.Catalog.MarkSpells() end end)
on("PLAYER_LEVEL_UP", function() if ns.ready and ns.db.bestOnly then ns.RequestLayout() end end)

on("SPELL_UPDATE_COOLDOWN", function() P.CooldownEvent() end)
on("ACTIONBAR_UPDATE_COOLDOWN", function() P.CooldownEvent() end)
on("BAG_UPDATE_COOLDOWN", function() P.CooldownEvent() end)
on("SPELL_UPDATE_USABLE", usable)
on("ACTIONBAR_UPDATE_USABLE", usable)
on("PLAYER_STOPPED_MOVING", usable)
on("PLAYER_CONTROL_GAINED", usable)
on("TRAIT_CONFIG_UPDATED", usable)

on("ACTION_USABLE_CHANGED", usable)
on("PLAYER_TARGET_CHANGED", usable)
onPlayer("UNIT_POWER_UPDATE", usable)
for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD",
    "PLAYER_MOUNT_DISPLAY_CHANGED", "UPDATE_STEALTH", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
    on(event, usable)
end
on("UPDATE_SHAPESHIFT_FORM", function() P.MarkAll("forms") end)
on("UPDATE_SHAPESHIFT_FORMS", function() P.MarkAll("forms") end)
for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP" }) do
    onPlayer(event, usable)
end

onPlayer("UNIT_SPELLCAST_INTERRUPTED", function() P.CooldownEvent() end)
onPlayer("UNIT_SPELLCAST_FAILED", function() P.CooldownEvent() end)
onPlayer("UNIT_SPELLCAST_SUCCEEDED", function(_, _, _, _, spellID)
    if ns.ready and F.NoteFormCast(spellID, ns.Catalog.AuraFormEntries()) then P.MarkAll("forms") end
    usable()
end)
onPlayer("UNIT_AURA", function()
    if ns.ready and not Kit.InCombat() and F.ReadAuraForms(ns.Catalog.AuraFormEntries()) then P.MarkAll("forms") end
end)
on("CVAR_UPDATE", function(_, _, name)
    if name == "ActionButtonUseKeyDown" or name == "ACTION_BUTTON_USE_KEY_DOWN" then S.ApplyKeyDown() end
end)

function B.Login()
    if not ns.db then ns:InitDB() end
    ns.order = ns.db.order
    ns.Catalog.ReadAll()
    ns.ready = true
    S.Login()
    F.ReadAuraForms(ns.Catalog.AuraFormEntries())
    P.Decor()
    B.UpdateFade()
    if ns.RegisterBlizzardOptions then ns:RegisterBlizzardOptions() end
    if ns.MemoEditor and ns.MemoEditor.Login then ns.MemoEditor.Login() end
    if ns.Dev and ns.Dev.Login then ns.Dev.Login() end
end
