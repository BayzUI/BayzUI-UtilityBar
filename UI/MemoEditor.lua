local _, ns = ...
local Kit = ns.Kit
local M = ns.Memo
local type, pcall, math, ipairs = type, pcall, math, ipairs

local E = {}
ns.MemoEditor = E

local W, H = 420, 366

local TITLE_MAX_W = W - (12 + 24 + 6) - (10 + 22 + 8)

local SHARE_MODES = { "AUTO", "PARTY", "GUILD", "SAY" }
E.shareMode = "AUTO"

local function chanLabel(chan)
    if chan == "RAID" then return ns:L("chanRaid") end
    if chan == "PARTY" then return ns:L("chanParty") end
    if chan == "GUILD" then return ns:L("chanGuild") end
    if chan == "SAY" then return ns:L("chanSay") end
    return ns:L("chanAuto")
end

local function activeShareChannel()
    local pref = E.shareMode ~= "AUTO" and E.shareMode or nil
    return M.ResolveShareChannel(pref)
end

local function makeFrame(kind, name, parent, template)
    local pad = ns.GamePad
    if pad and type(pad.MakeFrame) == "function" then return pad.MakeFrame(kind, name, parent, template) end
    return CreateFrame(kind, name, parent, template)
end

local function flatButton(parent, w, h, text, tone)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    ns.UIKit:ApplyBackdrop(b)
    b:SetBackdropColor(0.114, 0.157, 0.192, 0.96)
    b:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.label:SetPoint("CENTER")
    b.label:SetText(text or "")
    b.label:SetTextColor(0.929, 0.957, 0.969)
    if ns.Skin then ns.Skin.Button(b, tone) end
    b:HookScript("OnEnter", function(s)
        s:SetBackdropColor(0.16, 0.21, 0.26, 1)
        s:SetBackdropBorderColor(0.788, 0.643, 0.937, 1)
    end)
    b:HookScript("OnLeave", function(s)
        s:SetBackdropColor(0.114, 0.157, 0.192, 0.96)
        s:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)
    end)
    return b
end

local function setStatus(key, isGood, customText)
    if not E.status then return end
    if isGood then
        E.status:SetTextColor(0.34, 0.85, 0.59)
    else
        E.status:SetTextColor(0.906, 0.486, 0.439)
    end
    if customText ~= nil then
        E.status:SetText(customText)
    else
        E.status:SetText(key and ns:L(key) or "")
    end
end

local function copyText()
    return M.Plain(E.edit:GetText())
end

local function buildCopyPanel(parent)
    local panel = CreateFrame("Frame", "BayzUIUtilityBarMemoCopy", parent, "BackdropTemplate")
    panel:SetAllPoints(parent)
    panel:SetFrameLevel(parent:GetFrameLevel() + 10)
    panel:EnableMouse(true)
    panel:SetClampedToScreen(true)
    ns.UIKit:ApplyBackdrop(panel)
    panel:SetBackdropColor(0.071, 0.094, 0.122, 1)
    panel:SetBackdropBorderColor(0.788, 0.643, 0.937, 1)
    local lookPanel = rawget(_G, "BayzUILook")
    if type(lookPanel) == "table" and type(lookPanel.Panel) == "function" then
        pcall(lookPanel.Panel, panel, "window")
    elseif ns.Skin then
        ns.Skin.Window(panel)
    end
    if type(lookPanel) == "table" and type(lookPanel.WindowRim) == "function" then
        pcall(lookPanel.WindowRim, panel, { 0.788, 0.643, 0.937 })
    end
    panel:Hide()

    local copyTop = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    copyTop:SetPoint("TOPLEFT", panel, "TOPLEFT", 1, -1)
    copyTop:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -1, -1)
    copyTop:SetHeight(40)
    copyTop:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    copyTop:SetBackdropColor(0.114, 0.157, 0.192, 0.98)
    local copyAccent = copyTop:CreateTexture(nil, "ARTWORK")
    copyAccent:SetColorTexture(0.788, 0.643, 0.937, 1)
    copyAccent:SetPoint("BOTTOMLEFT", copyTop, "BOTTOMLEFT", 0, 0)
    copyAccent:SetPoint("BOTTOMRIGHT", copyTop, "BOTTOMRIGHT", 0, 0)
    copyAccent:SetHeight(2)
    if ns.Skin then ns.Skin.Header(copyTop, copyAccent) end
    panel.header = copyTop

    local hint = copyTop:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hint:SetPoint("LEFT", copyTop, "LEFT", 14, 0)
    hint:SetPoint("RIGHT", copyTop, "RIGHT", -40, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetTextColor(0.929, 0.957, 0.969)
    panel.hint = hint

    local topClose = CreateFrame("Button", nil, copyTop, "BackdropTemplate")
    topClose:SetSize(22, 22)
    topClose:SetPoint("RIGHT", copyTop, "RIGHT", -10, 0)
    ns.UIKit:ApplyBackdrop(topClose)
    topClose:SetBackdropColor(0.114, 0.157, 0.192, 0.96)
    topClose:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)
    topClose.label = topClose:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    topClose.label:SetPoint("CENTER")
    topClose.label:SetText("X")
    if ns.Skin then ns.Skin.Button(topClose, "red") end
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.ControlIcon) == "function" then
        pcall(look.ControlIcon, topClose, "close", 14, topClose.label, true)
    end
    topClose:HookScript("OnEnter", function(s) s:SetBackdropBorderColor(0.788, 0.643, 0.937, 1) end)
    topClose:HookScript("OnLeave", function(s) s:SetBackdropBorderColor(0.204, 0.298, 0.357, 1) end)
    topClose:SetScript("OnClick", function() panel:Hide() end)
    panel.topClose = topClose

    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -50)
    scroll:SetPoint("BOTTOMRIGHT", -32, 48)
    panel.scroll = scroll

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(W - 46)
    if edit.SetMaxBytes then edit:SetMaxBytes(M.MAX_BYTES) end
    scroll:SetScrollChild(edit)
    panel.edit = edit

    local measure = panel:CreateFontString(nil, "BACKGROUND", "ChatFontNormal")
    measure:SetPoint("TOPLEFT")
    measure:SetWidth(W - 46)
    measure:SetWordWrap(true)
    measure:SetAlpha(0)
    panel.measure = measure

    local close = flatButton(panel, 104, 26, "")
    close:SetPoint("BOTTOMRIGHT", -12, 12)
    close:SetScript("OnClick", function() panel:Hide() end)
    panel.close = close

    edit:SetScript("OnEscapePressed", function() panel:Hide() end)
    edit:SetScript("OnTextChanged", function(self)

        local text = panel.snapshot
        if text and self:GetText() ~= text then
            self:SetText(text)
            self:HighlightText()
        end
    end)
    panel:SetScript("OnKeyDown", function(self, key)
        local inCombat = Kit.InCombat()
        if key == "ESCAPE" then
            if self.SetPropagateKeyboardInput and not inCombat then
                pcall(self.SetPropagateKeyboardInput, self, false)
            end
            self:Hide()
        elseif self.SetPropagateKeyboardInput and not inCombat then
            pcall(self.SetPropagateKeyboardInput, self, true)
        end
    end)
    local copyCombat = CreateFrame("Frame")
    copyCombat:SetScript("OnEvent", function()
        if panel:IsShown() then panel:EnableKeyboard(false) end
    end)
    panel:SetScript("OnShow", function(self)
        if not Kit.InCombat() then
            self:EnableKeyboard(true)
            if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput, self, true) end
        end
        pcall(copyCombat.RegisterEvent, copyCombat, "PLAYER_REGEN_DISABLED")
    end)
    panel:SetScript("OnHide", function(self)
        self:EnableKeyboard(false)
        pcall(copyCombat.UnregisterEvent, copyCombat, "PLAYER_REGEN_DISABLED")
        panel.snapshot = nil
        edit:ClearFocus()
        edit:SetText("")
        measure:SetText("")
    end)
    return panel
end

function E.ShowCopy()
    if not (E.frame and E.frame:IsShown() and E.memoId) then return end
    local text = copyText()
    if not text:find("%S") then return end
    local panel = E.copyPanel
    if not panel then
        panel = buildCopyPanel(E.frame)
        E.copyPanel = panel
    end
    panel.hint:SetText(ns:L("memoCopyHint"))
    panel.close.label:SetText(ns:L("memoClose"))
    panel.snapshot = text
    panel.measure:SetText(text)
    panel.edit:SetText(text)
    panel:Show()
    panel.edit:SetHeight(math.max(panel.scroll:GetHeight() or 0, panel.measure:GetStringHeight() + 8, 40))
    panel.scroll:SetVerticalScroll(0)
    panel.edit:SetFocus()
    panel.edit:HighlightText()
end

local function build()
    if E.frame then return E.frame end
    local f = makeFrame("Frame", "BayzUIUtilityBarMemoEditor", UIParent, "BackdropTemplate")
    f:SetSize(W, H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    ns.UIKit:ApplyBackdrop(f, 1, 1)
    f:SetBackdropColor(0.071, 0.094, 0.122, 0.97)
    f:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)
    local lookWin = rawget(_G, "BayzUILook")
    if type(lookWin) == "table" and type(lookWin.Panel) == "function" then
        pcall(lookWin.Panel, f, "window")
    elseif ns.Skin then
        ns.Skin.Window(f)
    end
    if type(lookWin) == "table" and type(lookWin.WindowRim) == "function" then
        pcall(lookWin.WindowRim, f, { 0.788, 0.643, 0.937 })
    end
    f:Hide()
    E.frame = f
    if UISpecialFrames then table.insert(UISpecialFrames, "BayzUIUtilityBarMemoEditor") end

    local top = CreateFrame("Frame", nil, f, "BackdropTemplate")
    top:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    top:SetHeight(44)
    top:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    top:SetBackdropColor(0.114, 0.157, 0.192, 0.98)
    top:EnableMouse(true)
    top:RegisterForDrag("LeftButton")
    top:SetScript("OnDragStart", function() f:StartMoving() end)
    top:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    local accent = top:CreateTexture(nil, "ARTWORK")
    accent:SetColorTexture(0.788, 0.643, 0.937, 1)
    accent:SetPoint("BOTTOMLEFT", top, "BOTTOMLEFT", 0, 0)
    accent:SetPoint("BOTTOMRIGHT", top, "BOTTOMRIGHT", 0, 0)
    accent:SetHeight(2)
    if ns.Skin then ns.Skin.Header(top, accent) end
    local icon = top:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("LEFT", 12, 0)
    icon:SetTexture(ns.MEDIA_PATH .. "Icon")
    E.titleIcon = icon

    local title = CreateFrame("EditBox", nil, top)
    title:SetAutoFocus(false)
    title:SetFontObject(GameFontNormalLarge)
    title:SetTextColor(0.788, 0.643, 0.937)
    title:SetHeight(26)
    title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    title:SetTextInsets(2, 2, 0, 0)
    title:SetWidth(TITLE_MAX_W)
    if title.SetMaxBytes then title:SetMaxBytes(M.TITLE_BYTES + 1) end
    local titleLine = title:CreateTexture(nil, "ARTWORK")
    titleLine:SetColorTexture(0.788, 0.643, 0.937, 0.6)
    titleLine:SetHeight(1)
    titleLine:SetPoint("BOTTOMLEFT", title, "BOTTOMLEFT", 0, 2)
    titleLine:SetPoint("BOTTOMRIGHT", title, "BOTTOMRIGHT", 0, 2)
    titleLine:Hide()
    local measure = top:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    measure:Hide()
    E.titleEdit, E.titleLine, E.titleMeasure = title, titleLine, measure
    local close = CreateFrame("Button", nil, top, "BackdropTemplate")
    close:SetSize(22, 22)
    close:SetPoint("RIGHT", top, "RIGHT", -10, 0)
    ns.UIKit:ApplyBackdrop(close)
    close:SetBackdropColor(0.114, 0.157, 0.192, 0.96)
    close:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)
    close.label = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    close.label:SetPoint("CENTER")
    close.label:SetText("X")
    if ns.Skin then ns.Skin.Button(close, "red") end
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.ControlIcon) == "function" then
        pcall(look.ControlIcon, close, "close", 14, close.label, true)
    end
    close:HookScript("OnEnter", function(s) s:SetBackdropBorderColor(0.788, 0.643, 0.937, 1) end)
    close:HookScript("OnLeave", function(s) s:SetBackdropBorderColor(0.204, 0.298, 0.357, 1) end)
    close:SetScript("OnClick", function() f:Hide() end)

    local searchWrap = CreateFrame("Frame", nil, f, "BackdropTemplate")
    searchWrap:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -50)
    searchWrap:SetPoint("TOPRIGHT", f, "TOPRIGHT", -122, -50)
    searchWrap:SetHeight(24)
    ns.UIKit:ApplyBackdrop(searchWrap)
    searchWrap:SetBackdropColor(0.047, 0.067, 0.086, 0.96)
    searchWrap:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)
    if ns.Skin then ns.Skin.Input(searchWrap) end
    local searchEdit = CreateFrame("EditBox", nil, searchWrap)
    searchEdit:SetAutoFocus(false)
    searchEdit:SetFontObject(GameFontHighlightSmall)
    searchEdit:SetTextColor(0.929, 0.957, 0.969)
    searchEdit:SetPoint("TOPLEFT", 6, -2)
    searchEdit:SetPoint("BOTTOMRIGHT", -6, 2)
    local searchPh = searchEdit:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    searchPh:SetPoint("LEFT", 2, 0)
    E.searchWrap, E.searchEdit, E.searchPh = searchWrap, searchEdit, searchPh

    local listBtn = flatButton(f, 76, 24, "", "steel")
    listBtn:SetPoint("LEFT", searchWrap, "RIGHT", 6, 0)
    E.listBtn = listBtn

    local addMemoBtn = flatButton(f, 24, 24, "+", "blue")
    addMemoBtn:SetPoint("LEFT", listBtn, "RIGHT", 4, 0)
    addMemoBtn:SetScript("OnClick", function() E.NewMemo() end)
    E.addMemoBtn = addMemoBtn

    local listPanel = CreateFrame("Frame", nil, f, "BackdropTemplate")
    listPanel:SetPoint("TOPLEFT", searchWrap, "BOTTOMLEFT", 0, -2)
    listPanel:SetPoint("TOPRIGHT", addMemoBtn, "BOTTOMRIGHT", 0, -2)
    listPanel:SetHeight(168)
    listPanel:SetFrameLevel(f:GetFrameLevel() + 14)
    listPanel:EnableMouse(true)
    ns.UIKit:ApplyBackdrop(listPanel)
    listPanel:SetBackdropColor(0.071, 0.094, 0.122, 0.98)
    listPanel:SetBackdropBorderColor(0.788, 0.643, 0.937, 0.95)
    if ns.Skin then ns.Skin.Card(listPanel) end
    listPanel:Hide()
    local listWatch = CreateFrame("Frame")
    listWatch:SetScript("OnEvent", function()
        if not listPanel:IsShown() then return end
        if listPanel:IsMouseOver() or listBtn:IsMouseOver() or searchWrap:IsMouseOver() or searchEdit:IsMouseOver() then
            return
        end
        listPanel:Hide()
    end)
    listPanel:SetScript("OnShow", function()
        pcall(listWatch.RegisterEvent, listWatch, "GLOBAL_MOUSE_DOWN")
    end)
    listPanel:SetScript("OnHide", function()
        pcall(listWatch.UnregisterEvent, listWatch, "GLOBAL_MOUSE_DOWN")
    end)
    local listScroll = CreateFrame("ScrollFrame", nil, listPanel, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", 6, -6)
    listScroll:SetPoint("BOTTOMRIGHT", -26, 6)
    local listContent = CreateFrame("Frame", nil, listScroll)
    listContent:SetSize(W - 56, 10)
    listScroll:SetScrollChild(listContent)
    local listEmpty = listPanel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    listEmpty:SetPoint("CENTER")
    listEmpty:Hide()
    E.listPanel, E.listScroll, E.listContent, E.listEmpty, E.listRows = listPanel, listScroll, listContent, listEmpty, {}

    function E.RefreshMemoList()
        if not E.listPanel then return end
        local q = E.searchEdit and E.searchEdit:GetText() or ""
        local matches = M.Search(q)
        local rowH = 26
        local width = math.max(180, (E.listScroll:GetWidth() or (W - 56)))
        E.listContent:SetWidth(width)
        local used = 0
        for i, m in ipairs(matches) do
            used = i
            local row = E.listRows[i]
            if not row then
                row = CreateFrame("Button", nil, E.listContent, "BackdropTemplate")
                row:SetHeight(rowH - 2)
                ns.UIKit:ApplyBackdrop(row)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(16, 16)
                row.icon:SetPoint("LEFT", 4, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.title:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
                row.title:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                row.title:SetJustifyH("LEFT")
                row.title:SetWordWrap(false)
                row:SetScript("OnEnter", function(s)
                    s:SetBackdropColor(0.18, 0.22, 0.28, 1)
                    s:SetBackdropBorderColor(0.788, 0.643, 0.937, 0.9)
                end)
                row:SetScript("OnLeave", function(s)
                    local sel = s.memoId == E.memoId
                    s:SetBackdropColor(sel and 0.16 or 0.09, sel and 0.14 or 0.12, sel and 0.23 or 0.15, 0.95)
                    s:SetBackdropBorderColor(sel and 0.788 or 0.204, sel and 0.643 or 0.298, sel and 0.937 or 0.357, 0.7)
                end)
                row:SetScript("OnClick", function(s)
                    E.listPanel:Hide()
                    if s.memoId then E.Open(s.memoId, false) end
                end)
                E.listRows[i] = row
            end
            row.memoId = m.id
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", E.listContent, "TOPLEFT", 0, -(i - 1) * rowH)
            row:SetPoint("TOPRIGHT", E.listContent, "TOPRIGHT", 0, -(i - 1) * rowH)
            row.icon:SetTexture(M.Icon(m))
            local preview = M.ShareLine(m)
            local label = M.Name(m.id)
            if preview ~= "" and preview ~= label then
                label = label .. "  |cff8A9BA8- " .. (Kit.Cut(preview, 40, "...") or preview) .. "|r"
            end
            row.title:SetText(label)
            local sel = m.id == E.memoId
            row:SetBackdropColor(sel and 0.16 or 0.09, sel and 0.14 or 0.12, sel and 0.23 or 0.15, 0.95)
            row:SetBackdropBorderColor(sel and 0.788 or 0.204, sel and 0.643 or 0.298, sel and 0.937 or 0.357, 0.7)
            row:Show()
        end
        for i = used + 1, #E.listRows do E.listRows[i]:Hide() end
        E.listContent:SetHeight(math.max(used * rowH, 1))
        E.listEmpty:SetText(ns:L("memoNoMatch"))
        E.listEmpty:SetShown(used == 0)
    end

    searchEdit:SetScript("OnTextChanged", function(self, userInput)
        local txt = self:GetText() or ""
        searchPh:SetShown(txt == "" and not self:HasFocus())
        if userInput then
            E.RefreshMemoList()
            if txt:find("%S") then
                listPanel:Show()
            elseif listPanel:IsShown() then
                E.RefreshMemoList()
            end
        end
    end)
    searchEdit:SetScript("OnEditFocusGained", function(self)
        searchPh:Hide()
    end)
    searchEdit:SetScript("OnEditFocusLost", function(self)
        searchPh:SetShown((self:GetText() or "") == "")
    end)
    searchEdit:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
        listPanel:Hide()
    end)
    listBtn:SetScript("OnClick", function()
        if listPanel:IsShown() then
            listPanel:Hide()
        else
            E.RefreshMemoList()
            listPanel:Show()
        end
    end)

    local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
    box:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -80)
    box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 74)
    ns.UIKit:ApplyBackdrop(box)
    box:SetBackdropColor(0.047, 0.067, 0.086, 0.96)
    box:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)
    if ns.Skin then ns.Skin.Input(box) end
    E.box = box
    local scroll = CreateFrame("ScrollFrame", nil, box)
    scroll:SetPoint("TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", -14, 6)
    scroll:EnableMouseWheel(true)
    E.scroll = scroll
    if ns.GamePad and ns.GamePad.AttachScrollFrameBar then
        E.scrollBar = ns.GamePad.AttachScrollFrameBar(scroll, {
            parent = box, anchor = box, rightOffset = -3, topOffset = -6, bottomOffset = 6,
            color = { 0.788, 0.643, 0.937 },
        })
    end
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal)
    edit:SetTextColor(0.929, 0.957, 0.969)
    edit:SetWidth(W - 46)
    edit:SetHeight(200)
    if edit.SetMaxBytes then edit:SetMaxBytes(M.MAX_BYTES) end
    scroll:SetScrollChild(edit)
    E.edit = edit
    edit:EnableMouse(true)
    if edit.SetAltArrowKeyMode then edit:SetAltArrowKeyMode(false) end
    if edit.SetHyperlinksEnabled then edit:SetHyperlinksEnabled(true) end

    local caret = edit:CreateTexture(nil, "OVERLAY")
    caret:SetColorTexture(0.929, 0.957, 0.969, 1)
    caret:SetWidth(2)
    caret:SetPoint("TOPLEFT", edit, "TOPLEFT", 0, 0)
    caret:SetHeight(14)
    caret:Hide()
    E.caret = caret

    local rowMeasure = edit:CreateFontString(nil, "BACKGROUND")
    rowMeasure:SetFontObject(ChatFontNormal)
    rowMeasure:SetPoint("TOPLEFT", edit, "TOPLEFT", 0, 0)
    rowMeasure:SetWidth(W - 46)
    rowMeasure:SetJustifyH("LEFT")
    rowMeasure:SetJustifyV("TOP")
    if rowMeasure.SetWordWrap then rowMeasure:SetWordWrap(true) end
    rowMeasure:SetAlpha(0)
    local widthMeasure = edit:CreateFontString(nil, "BACKGROUND")
    widthMeasure:SetFontObject(ChatFontNormal)
    widthMeasure:SetPoint("TOPLEFT", edit, "TOPLEFT", 0, 0)
    widthMeasure:SetAlpha(0)
    E.rowMeasure, E.widthMeasure = rowMeasure, widthMeasure

    local placeholder = edit:CreateFontString(nil, "OVERLAY", "ChatFontNormal")
    placeholder:SetPoint("TOPLEFT")
    placeholder:SetTextColor(0.655, 0.725, 0.773)
    E.placeholder = placeholder

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 2, -6)
    hint:SetWidth(W - 28)
    hint:SetJustifyH("LEFT")
    hint:SetJustifyV("TOP")
    if hint.SetWordWrap then hint:SetWordWrap(true) end
    E.hint = hint
    local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOM", f, "BOTTOM", 0, 44)
    status:SetTextColor(0.906, 0.486, 0.439)
    E.status = status
    local del = flatButton(f, 84, 26, "", "red")
    del:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 12)
    del:SetScript("OnClick", function() E.AskDelete() end)
    if ns.Skin then ns.Skin.Button(del, "red") end
    E.deleteBtn = del
    local share = flatButton(f, 108, 26, "", "blue")
    share:SetPoint("LEFT", del, "RIGHT", 8, 0)
    share:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    share:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            local idx = 1
            for i, m in ipairs(SHARE_MODES) do
                if m == E.shareMode then idx = i break end
            end
            E.shareMode = SHARE_MODES[(idx % #SHARE_MODES) + 1]
            E.UpdateTexts()
            if GameTooltip and GameTooltip:IsOwned(share) then
                GameTooltip:SetText(string.format(ns:L("memoShareTip"), chanLabel(activeShareChannel())), 0.929, 0.957, 0.969, 1, true)
                GameTooltip:Show()
            end
            return
        end
        E.ShareCurrent()
    end)
    share:HookScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(string.format(ns:L("memoShareTip"), chanLabel(activeShareChannel())), 0.929, 0.957, 0.969, 1, true)
            GameTooltip:Show()
        end
    end)
    share:HookScript("OnLeave", function(self)
        if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(self)) then GameTooltip:Hide() end
    end)
    E.shareBtn = share
    local copy = flatButton(f, 96, 26, "")
    copy:SetPoint("LEFT", share, "RIGHT", 8, 0)
    copy:SetScript("OnClick", E.ShowCopy)
    E.copyBtn = copy
    local done = flatButton(f, 84, 26, "")
    done:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
    done:SetScript("OnClick", function() f:Hide() end)
    E.closeBtn = done

    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, (edit:GetHeight() or 0) - (self:GetHeight() or 0))
        local v = math.max(0, math.min(maxScroll, (self:GetVerticalScroll() or 0) - delta * 20))
        self:SetVerticalScroll(v)
    end)
    edit:SetScript("OnTextChanged", function(self, userInput)
        E.FitHeight()
        local hasText = copyText():find("%S") ~= nil
        copy:SetEnabled(hasText)
        share:SetEnabled(hasText)
        if E.loading or not E.memoId then return end
        if userInput then E.typedAt = M.Stamp() end
        M.Set(E.memoId, self:GetText() or "")
        setStatus(nil)
    end)
    edit:SetScript("OnCursorChanged", function(self, x, y, _, h)

        x = Kit.Num(x) or 0
        local top, height = math.abs(Kit.Num(y) or 0), Kit.Num(h) or 0
        local at = Kit.Num(self:GetCursorPosition())
        if top == 0 and at and at > 0 then
            local row, step = E.RowOf(self:GetText() or "", at)
            if row and row > 0 then top = row * step end
        end
        if at ~= E.lastCursor then
            E.previousCursor, E.lastCursor = E.lastCursor, at
            E.cursorMovedAt = GetTime()
        end
        if at == nil or at ~= E.rowMovedTo then E.goalX = x end
        E.rowMovedTo = nil
        E.DrawCursor(x, top, height)
    end)

    local function blinkStep(gen)
        if gen ~= E.blinkGen then return end
        if not (E.caretPlaced and edit:HasFocus()) then
            caret:Hide()
            return
        end
        caret:SetShown(not caret:IsShown())
        C_Timer.After(0.5, function() blinkStep(gen) end)
    end
    function E.StartBlink()
        E.blinkGen = (E.blinkGen or 0) + 1
        if not (E.caretPlaced and edit:HasFocus()) then
            caret:Hide()
            return
        end
        caret:Show()
        if C_Timer and type(C_Timer.After) == "function" then
            local gen = E.blinkGen
            C_Timer.After(0.5, function() blinkStep(gen) end)
        end
    end
    edit:SetScript("OnEditFocusGained", function(self)
        E.typedAt = M.Stamp()
        self:EnableKeyboard(true)
        if self.SetHyperlinksEnabled then self:SetHyperlinksEnabled(false) end
        if GameTooltip.IsOwned and GameTooltip:IsOwned(f) then GameTooltip:Hide() end
        placeholder:Hide()
        E.StartBlink()
    end)
    edit:SetScript("OnEditFocusLost", function(self)
        E.cursor = self:GetCursorPosition()
        self:EnableKeyboard(false)
        E.arrowPress = nil
        E.blinkGen = (E.blinkGen or 0) + 1
        caret:Hide()
        if self.SetHyperlinksEnabled then self:SetHyperlinksEnabled(true) end
        E.FitHeight()
    end)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local function queueArrow(self, key, beforeNative)
        local dir = (key == "UP" or key == "UPARROW") and -1
            or ((key == "DOWN" or key == "DOWNARROW") and 1)
        if not dir or not self:HasFocus() or E.arrowPress then return end
        if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then return end
        local at, text = Kit.Num(self:GetCursorPosition()), self:GetText() or ""
        if not at then return end
        local row = E.RowOf(text, at)
        if not beforeNative and E.cursorMovedAt == GetTime() and E.previousCursor
            and row - E.RowOf(text, E.previousCursor) == dir then return end
        local press = {at = at, x = E.goalX, memo = E.memoId}
        E.arrowPress = press
        C_Timer.After(0, function()
            if E.arrowPress ~= press then return end
            E.arrowPress = nil
            if not self:HasFocus() or E.memoId ~= press.memo or (self:GetText() or "") ~= text then return end
            local current = Kit.Num(self:GetCursorPosition()) or at
            if E.RowOf(text, current) - row == dir then return end
            local to = E.RowMove(text, at, dir, press.x)
            if to and to ~= current then E.MoveCaret(to, press.x) end
        end)
    end
    edit:SetScript("OnKeyDown", function(self, key) queueArrow(self, key, true) end)
    edit:SetScript("OnArrowPressed", function(self, key) queueArrow(self, key, false) end)

    local function mouseDown(_, button)
        if button ~= "LeftButton" or (type(IsShiftKeyDown) == "function" and IsShiftKeyDown()) then return end
        local point = E.MousePoint()
        if point then
            point.memo = E.memoId
            point.text = edit:GetText() or ""
        end
        E.mousePress = point
    end
    local function mouseUp(_, button)
        if button ~= "LeftButton" then return end
        local first = E.mousePress
        E.mousePress = nil
        if not first then return end
        local last = E.MousePoint()
        if not last then return end
        local dragging = math.abs(last.x - first.x) + math.abs(last.y - first.y) > 3
        E.pendingMouse = first
        C_Timer.After(0, function()
            if E.pendingMouse ~= first then return end
            E.pendingMouse = nil
            if first.memo ~= E.memoId or not f:IsShown() or (E.copyPanel and E.copyPanel:IsShown())
                or first.text ~= (edit:GetText() or "") then return end
            local at = dragging and last.at or first.at
            E.MoveCaret(at)
            if dragging and at ~= first.at then
                edit:HighlightText(math.min(first.at, at), math.max(first.at, at))
            else
                edit:HighlightText(0, 0)
            end
        end)
    end
    edit:SetScript("OnMouseDown", mouseDown)
    edit:SetScript("OnMouseUp", mouseUp)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", mouseDown)
    scroll:SetScript("OnMouseUp", mouseUp)
    edit:SetScript("OnHyperlinkEnter", function(_, link)
        if not Kit.Str(link) then return end
        GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        GameTooltip:Show()
    end)
    edit:SetScript("OnHyperlinkLeave", function()
        if not GameTooltip.IsOwned or GameTooltip:IsOwned(f) then GameTooltip:Hide() end
    end)
    edit:SetScript("OnHyperlinkClick", function(self, link, text, button)
        if button ~= "LeftButton" then return end
        if type(IsModifiedClick) == "function" and IsModifiedClick("CHATLINK") then
            E.mousePress, E.pendingMouse = nil, nil
            local raw = Kit.Str(text)
            if raw and raw:find("|H", 1, true) then
                E.SendToChat(raw)
                return
            end

            local payload = Kit.Str(link)
            local content = self:GetText() or ""
            if not payload then return end
            local first, header = content:find("|H" .. payload .. "|h", 1, true)
            if not first then return end
            local _, last = content:find("|h", header + 1, true)
            if last then
                local colour = content:sub(first - 10, first - 1)
                if colour:match("^|c%x%x%x%x%x%x%x%x$") and content:sub(last + 1, last + 2) == "|r" then
                    first, last = first - 10, last + 2
                end
                E.SendToChat(content:sub(first, last))
            end
        else
            E.FocusEdit()
        end
    end)

    title:SetScript("OnEnter", function(self)
        titleLine:Show()
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(ns:L("memoRenameTip"), 0.929, 0.957, 0.969)
        GameTooltip:Show()
    end)
    title:SetScript("OnLeave", function(self)
        if not self:HasFocus() then titleLine:Hide() end
        if not GameTooltip.IsOwned or GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    title:SetScript("OnEditFocusGained", function(self)
        E.titleBefore = self:GetText() or ""
        titleLine:Show()
        self:SetWidth(TITLE_MAX_W)
        if GameTooltip.IsOwned and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        local memo = E.memoId and M.Get(E.memoId)
        if not M.Title(memo) then

            self:SetText("")
        else

            self:HighlightText()
            C_Timer.After(0, function() if self:HasFocus() then self:HighlightText() end end)
        end
    end)
    title:SetScript("OnEditFocusLost", function(self)
        self:HighlightText(0, 0)
        titleLine:Hide()
        E.SaveTitle(self:GetText())
    end)
    title:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    title:SetScript("OnEscapePressed", function(self)
        self:SetText(E.titleBefore or "")
        self:ClearFocus()
    end)
    title:SetScript("OnTabPressed", function(self)
        self:ClearFocus()
        E.FocusEdit()
    end)

    f:SetScript("OnShow", function()
        E.UpdateTexts()
        if ns.Painter then ns.Painter.MarkAll("all") end
    end)
    f:SetScript("OnHide", function()
        E.pendingMouse, E.mousePress = nil, nil
        if E.copyPanel then E.copyPanel:Hide() end
        if E.listPanel then E.listPanel:Hide() end
        if E.searchEdit then
            E.searchEdit:SetText("")
            E.searchEdit:ClearFocus()
        end
        edit:ClearFocus()
        title:ClearFocus()
        setStatus(nil)
        local id = E.memoId
        local memo = id and M.Get(id)
        if memo and not (memo.text or ""):find("%S") and not M.Title(memo) then M.Remove(id) end
        E.memoId = nil
    end)
    local pad = ns.GamePad
    if pad then
        if type(pad.KeepOnScreen) == "function" then pad.KeepOnScreen(f) end
        if type(pad.RegisterWindow) == "function" then pad.RegisterWindow(f) end
    end
    return f
end
E.Build = build

function E.ShareCurrent()
    if not E.memoId then return false end
    local pref = E.shareMode ~= "AUTO" and E.shareMode or nil
    local ok, chanOrErr = M.ShareToChat(E.memoId, pref)
    if ok then
        setStatus(nil, true, string.format(ns:L("memoShared"), chanLabel(chanOrErr)))
        return true
    end
    if chanOrErr == "combat" then
        setStatus("combatBlocked", false)
    elseif chanOrErr == "empty" then
        setStatus("memoShareEmpty", false)
    end
    return false
end

function E.UpdateTexts()
    if not E.frame then return end
    E.UpdateTitle()
    E.placeholder:SetText(ns:L("memoPlaceholder"))
    if E.searchPh then
        E.searchPh:SetText(ns:L("memoSearch"))
        E.searchPh:SetShown((E.searchEdit:GetText() or "") == "" and not E.searchEdit:HasFocus())
    end
    if E.listBtn then
        E.listBtn.label:SetText(string.format(ns:L("memoList"), #M.List()))
        ns.UIKit:FitFontString(E.listBtn.label, 68, 1)
    end
    E.hint:SetText(ns:L("memoHint"))
    ns.UIKit:FitFontString(E.hint, W - 28, 2)
    E.deleteBtn.label:SetText(ns:L("memoDelete"))
    local hasText = copyText():find("%S") ~= nil
    if E.shareBtn then
        local cLabel = E.shareMode == "AUTO" and chanLabel(activeShareChannel()) or chanLabel(E.shareMode)
        E.shareBtn.label:SetText(string.format(ns:L("memoShare"), cLabel))
        ns.UIKit:FitFontString(E.shareBtn.label, 98, 1)
        E.shareBtn:SetEnabled(hasText)
    end
    E.copyBtn.label:SetText(ns:L("memoCopy"))
    E.copyBtn:SetEnabled(hasText)
    E.closeBtn.label:SetText(ns:L("memoClose"))
    if E.listPanel and E.listPanel:IsShown() then E.RefreshMemoList() end
    E.FitHeight()
end

function E.UpdateTitle()
    local title = E.titleEdit
    if not title or title:HasFocus() then return end
    title:SetText(E.memoId and M.Name(E.memoId) or "")
    title:SetCursorPosition(0)
    E.titleMeasure:SetText(title:GetText() or "")
    local w = (Kit.Num(E.titleMeasure:GetStringWidth()) or 0) + 12
    title:SetWidth(math.max(60, math.min(TITLE_MAX_W, w)))
end

function E.SaveTitle(text)
    local id = E.memoId
    if not id then return end
    text = Kit.Str(text) or ""
    local plain = text:match("^%s*(.-)%s*$") or ""
    if plain == string.format(ns:L("memoTitle"), M.IndexOf(id) or 0) then plain = "" end
    M.SetTitle(id, plain)
    E.UpdateTitle()
end

function E.PlaceCaret(x, y, h)
    local caret = E.caret
    if not caret then return end
    caret:ClearAllPoints()
    caret:SetPoint("TOPLEFT", E.edit, "TOPLEFT", math.max(0, x), math.min(0, y))
    caret:SetHeight(math.max(8, h > 0 and h or 14))
    E.caretPlaced = true
    if E.StartBlink then E.StartBlink() end
end

local function lineHeight()
    local measure = E.rowMeasure
    local _, size = E.edit:GetFont()
    size = Kit.Num(size) or 14
    measure:SetText("i")
    local one = Kit.Num(measure:GetStringHeight()) or 0
    measure:SetText("i\ni")
    local two = Kit.Num(measure:GetStringHeight()) or 0
    local step = two - one
    if one > 0 and step >= 4 then return step, size end
    return math.max(10, size + 2), size
end

local function charEnd(text, p)
    local byte = text:byte(p)
    if byte == 124 then
        local _, last = text:find("^|c%x%x%x%x%x%x%x%x|H.-|h.-|h|r", p)
        if not last then _, last = text:find("^|H.-|h.-|h", p) end
        if last then return last end
        if text:byte(p + 1) == 124 then return p + 1 end
    end
    local length = (byte >= 0xF0 and 4) or (byte >= 0xE0 and 3) or (byte >= 0xC0 and 2) or 1
    return math.min(#text, p + length - 1)
end

local function layout(text)
    local edit = E.edit
    local width = Kit.Num(edit:GetWidth()) or (W - 40)
    local font, size, flags = edit:GetFont()
    local cached = E.layout
    if cached and cached.text == text and cached.width == width and cached.font == font
        and cached.size == size and cached.flags == flags then return cached end
    local step, fontSize = lineHeight()
    local rows, widths, row = {}, {}, nil
    local function startRow(at)
        row = {first = at, {at = at, x = 0}}
        rows[#rows + 1] = row
    end
    local function glyphWidth(glyph)
        local known = widths[glyph]
        if known ~= nil then return known end
        local measure = E.widthMeasure
        measure:SetText(glyph)
        local width = measure.GetUnboundedStringWidth and measure:GetUnboundedStringWidth() or measure:GetStringWidth()
        width = Kit.Num(width) or 0
        if width <= 0 then
            local plain = M.Plain(glyph)
            for index = 1, #plain do
                local byte = plain:byte(index)
                if byte < 0x80 then
                    width = width + (byte == 9 and fontSize * 2 or fontSize * .55)
                elseif byte >= 0xC0 then
                    width = width + fontSize
                end
            end
        end
        widths[glyph] = width
        return width
    end
    local function addStop(at, distance)
        row[#row + 1] = {at = at, x = math.min(width, row[#row].x + distance)}
    end

    startRow(0)
    local p = 1
    while p <= #text do
        local byte = text:byte(p)
        if byte == 10 or byte == 13 then
            if byte == 13 and text:byte(p + 1) == 10 then p = p + 1 end
            startRow(p)
            p = p + 1
        elseif byte == 32 or byte == 9 then
            addStop(p, glyphWidth(text:sub(p, p)))
            p = p + 1
        else
            local from, word, distance = p, {}, 0
            repeat
                local stop = charEnd(text, p)
                local glyph = glyphWidth(text:sub(p, stop))
                word[#word + 1] = {at = stop, w = glyph}
                distance = distance + glyph
                p = stop + 1
                byte = text:byte(p)
            until not byte or byte == 32 or byte == 9 or byte == 10 or byte == 13
            if row[#row].x > 0 and distance <= width and row[#row].x + distance > width then
                startRow(from - 1)
            end
            for _, glyph in ipairs(word) do
                local previous = row[#row]
                if previous.x > 0 and previous.x + glyph.w > width then startRow(previous.at) end
                addStop(glyph.at, glyph.w)
            end
        end
    end
    cached = {text = text, width = width, font = font, size = size, flags = flags, rows = rows, step = step}
    E.layout = cached
    return cached
end

local function caretAt(data, position)
    for index = #data.rows, 1, -1 do
        local row = data.rows[index]
        if position >= row.first then
            for stop = #row, 1, -1 do
                if row[stop].at <= position then return index, row[stop].x end
            end
        end
    end
    return 1, 0
end

local function positionAt(data, line, x)
    local row, below = data.rows[line], data.rows[line + 1]
    if not row then return nil end
    local last = #row

    if below and last > 1 and row[last].at == below.first then last = last - 1 end
    for index = 1, last - 1 do
        if x <= (row[index].x + row[index + 1].x) * .5 then return row[index].at end
    end
    return row[last].at
end

function E.RowOf(text, pos)
    local data = layout(text)
    return caretAt(data, pos) - 1, data.step
end

function E.RowMove(text, pos, dir, x)
    local data = layout(text)
    local index, currentX = caretAt(data, pos)
    return positionAt(data, index + dir, Kit.Num(x) or currentX)
end

function E.MousePoint()
    local scroll = E.scroll
    local left, top = Kit.Num(scroll:GetLeft()), Kit.Num(scroll:GetTop())
    local scale = Kit.Num(scroll:GetEffectiveScale())
    local rawX, rawY = GetCursorPosition()
    local x, y = Kit.Num(rawX), Kit.Num(rawY)
    if not (x and y and left and top and scale and scale > 0) then return nil end
    local text = E.edit:GetText() or ""
    local data = layout(text)
    local localX = x / scale - left
    local down = top - y / scale + (Kit.Num(scroll:GetVerticalScroll()) or 0)
    local index = math.floor(math.max(0, down) / data.step) + 1
    return {x = x, y = y, at = positionAt(data, index, localX) or #text}
end

function E.DrawCursor(x, top, height)
    E.PlaceCaret(x, -top, height)
    local scroll = E.scroll
    local current, visible = scroll:GetVerticalScroll() or 0, scroll:GetHeight() or 0
    if top < current then
        scroll:SetVerticalScroll(top)
    elseif top + height > current + visible then
        scroll:SetVerticalScroll(top + height - visible)
    end
end

function E.MoveCaret(position, preferredX)
    local edit = E.edit
    if not edit:HasFocus() then edit:SetFocus() end
    E.rowMovedTo = position
    edit:SetCursorPosition(position)
    local data = layout(edit:GetText() or "")
    local index, x = caretAt(data, position)
    E.goalX = preferredX or x
    E.DrawCursor(x, (index - 1) * data.step, data.step)
end

function E.FitHeight()
    local edit, measure = E.edit, E.rowMeasure
    local text = edit:GetText() or ""
    local data = layout(text)
    measure:SetText(text)
    local h = math.max(E.scroll:GetHeight() or 0, (Kit.Num(measure:GetStringHeight()) or 0) + 20,
        #data.rows * data.step + 20, 40)
    edit:SetHeight(h)
    if E.scrollBar then E.scrollBar:Sync() end
    E.placeholder:SetShown(text == "" and not edit:HasFocus())
end

function E.FocusEdit()
    local edit = E.edit
    if not edit then return end
    edit:SetFocus()
    local len = #(edit:GetText() or "")
    if not E.caretPlaced then
        if len == 0 then

            local _, size = edit:GetFont()
            E.PlaceCaret(0, 0, Kit.Num(size) or 14)
        else

            pcall(edit.SetCursorPosition, edit, 0)
        end
    end
    pcall(edit.SetCursorPosition, edit, math.min(Kit.Num(E.cursor) or len, len))
end

function E.Open(id, focus)
    local memo = M.Get(id)
    if not memo then return false end
    build()
    if E.copyPanel then E.copyPanel:Hide() end

    if E.titleEdit:HasFocus() then E.titleEdit:ClearFocus() end
    E.memoId = id
    E.cursor = nil
    E.caretPlaced = false
    E.lastCursor, E.previousCursor, E.cursorMovedAt, E.goalX = nil, nil, nil, nil
    E.arrowPress, E.mousePress, E.pendingMouse, E.rowMovedTo = nil, nil, nil, nil
    E.loading = true
    E.edit:SetText(memo.text or "")
    E.loading = false
    E.frame:Show()
    E.UpdateTexts()
    if focus then E.FocusEdit() end
    return true
end

function E.Toggle(id)
    if E.frame and E.frame:IsShown() and E.memoId == id then
        E.frame:Hide()
        return
    end
    if E.frame and E.frame:IsShown() then E.frame:Hide() end
    E.Open(id, false)
end

function E.NewMemo()
    if E.frame and E.frame:IsShown() then E.frame:Hide() end
    local memo = M.Add("")
    if memo then E.Open(memo.id, true) end
    return memo
end

function E.AskDelete()
    local id = E.memoId
    if not id then return end
    local function remove()
        if E.memoId == id and E.frame then E.frame:Hide() end
        M.Remove(id)
    end
    local memo = M.Get(id)
    if memo and not (memo.text or ""):find("%S") and not M.Title(memo) then
        remove()
        return
    end
    local pad = ns.GamePad
    if pad and type(pad.Confirm) == "function" then
        pad.Confirm(ns:L("memoDeleteAsk"), remove)
    else
        remove()
    end
end

function E.SendToChat(link)
    if type(link) ~= "string" or Kit.IsSecret(link) or link == "" then return false end
    if not M.ChatBoxOpen() then
        setStatus("memoChatClosed")
        return false
    end
    local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or _G.ChatEdit_InsertLink
    if type(insert) ~= "function" then return false end
    E.sending = true
    local ok = pcall(insert, link)
    E.sending = false
    return ok
end

function E.InsertLink(link)
    if type(link) ~= "string" or link == "" or not (E.frame and E.frame:IsShown() and E.memoId) then return false end
    local edit = E.edit
    local text = edit:GetText() or ""
    if #text + #link > M.MAX_BYTES then
        setStatus("memoFull")
        return true
    end
    if not edit:HasFocus() then
        local pos = Kit.Num(E.cursor) or #text
        edit:SetFocus()
        pcall(edit.SetCursorPosition, edit, math.max(0, math.min(pos, #text)))
    end
    edit:Insert(link)
    E.typedAt = M.Stamp()
    M.Set(E.memoId, edit:GetText() or "")
    return true
end

M.LinkBoxes().boxes[M.LINK_NAME] = {
    Open = function() return E.frame ~= nil and E.frame:IsShown() and E.memoId ~= nil end,
    Focused = function() return E.edit ~= nil and E.edit:HasFocus() and true or false end,
    TypedAt = function() return E.typedAt or 0 end,
}

local function shiftClick()
    return type(IsModifiedClick) == "function" and IsModifiedClick("CHATLINK") and true or false
end

local function otherBoxTyping()
    local fn = _G.GetCurrentKeyBoardFocus
    if type(fn) ~= "function" then return false end
    local ok, f = pcall(fn)
    if not ok or f == nil or Kit.IsSecret(f) then return false end
    return f ~= E.edit
end

function E.WantsLink()
    if E.sending or not E.edit then return false end
    if not M.LinkGoesTo(M.LINK_NAME) then return false end
    if E.edit:HasFocus() then return true end
    return not otherBoxTyping()
end

local lastLink, lastAt = nil, 0
local function take(link)

    local t = GetTime()
    if lastLink == link and t - lastAt < 0.3 then return true end
    lastLink, lastAt = link, t
    return E.InsertLink(link)
end
E.Take = take

local function onInsertLink(link)
    if type(link) ~= "string" or Kit.IsSecret(link) or not link:find("|H", 1, true) then return end
    if not E.WantsLink() then return end

    if not E.edit:HasFocus() and not shiftClick() then return end
    take(link)
end

local function watched(questID)
    if type(_G.QuestUtils_IsQuestWatched) == "function" then
        local ok, v = pcall(_G.QuestUtils_IsQuestWatched, questID)
        if ok and not Kit.IsSecret(v) then return v and true or false end
    end
    if C_QuestLog and type(C_QuestLog.GetQuestWatchType) == "function" then
        local ok, v = pcall(C_QuestLog.GetQuestWatchType, questID)
        if ok and not Kit.IsSecret(v) then return v ~= nil end
    end
    return nil
end
local function keepTracking(questID)
    local before = watched(questID)
    if before == nil or not (C_Timer and C_Timer.After and C_QuestLog) then return end
    C_Timer.After(0, function()
        local cur = watched(questID)
        if cur == nil or cur == before then return end
        local fn = before and C_QuestLog.AddQuestWatch or C_QuestLog.RemoveQuestWatch
        if type(fn) == "function" then pcall(fn, questID) end
    end)
end

local function onQuestClick(questID)
    questID = Kit.Num(questID)
    if not questID or not shiftClick() or not E.WantsLink() then return end
    local open = M.ChatBoxOpen()
    local link = M.QuestLink(questID)
    if link and take(link) and not open then keepTracking(questID) end
end

for _, h in ipairs({
    { _G, "ChatEdit_InsertLink", onInsertLink },
    { ChatFrameUtil, "InsertLink", onInsertLink },
    { _G, "ChatEdit_TryInsertQuestLinkForQuestID", onQuestClick },
    { ChatFrameUtil, "TryInsertQuestLinkForQuestID", onQuestClick },
}) do
    local owner, name, fn = h[1], h[2], h[3]
    if type(owner) == "table" and type(owner[name]) == "function" then
        hooksecurefunc(owner, name, function(arg) pcall(fn, arg) end)
    end
end

function E.Login()
    local cur = _G.BayzUI_GroupFinderTakeLink
    if cur ~= nil and cur == E.handOff then return end
    E.prevTakeLink = type(cur) == "function" and cur or nil
    E.handOff = function(link)
        if type(link) ~= "string" or Kit.IsSecret(link) or link == "" then return false end
        if E.WantsLink() then return take(link) and true or false end
        if E.prevTakeLink then return E.prevTakeLink(link) end
        return false
    end
    _G.BayzUI_GroupFinderTakeLink = E.handOff
end
