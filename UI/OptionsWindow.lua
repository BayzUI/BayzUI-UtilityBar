local _, ns = ...
local Kit = ns.Kit
local SettingsDialog = ns.SettingsDialog or {}
ns.SettingsDialog = SettingsDialog
local ipairs, pairs, pcall, rawget, tostring, type =
    ipairs, pairs, pcall, rawget, tostring, type
local floor = math.floor

local ACCENT = { 0.788, 0.643, 0.937 }
local settingsWin, canvasHandle, hiddenWin

local function tr(ko, en)
    return (ns.GetActiveLang and ns:GetActiveLang() == "koKR") and ko or en
end

function SettingsDialog.ShowDonatePopup()
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.OpenDonate) == "function" then
        lib.OpenDonate({
            url = ns.DONATE_URL,
            icon = ns.MEDIA_PATH .. "Icon",
            text = tr,
        })
    end
end
ns.ShowDonate = SettingsDialog.ShowDonatePopup

local configProxy = {
    IsShown = function() return settingsWin ~= nil and settingsWin:IsOpen() end,
    updateLabels = function()
        if settingsWin then settingsWin:Refresh() end
        if canvasHandle and canvasHandle.Refresh then canvasHandle.Refresh() end
        if hiddenWin and hiddenWin:IsShown() and hiddenWin.Refresh then hiddenWin.Refresh() end
    end,
}

local function hiddenItemCount(db)
    local n = 0
    for _ in pairs((db and db.hidden) or {}) do n = n + 1 end
    return n
end

local function describeHiddenKey(key)
    local itemID = tonumber(type(key) == "string" and key:match("^item:(%d+)$") or nil)
    if itemID then
        local info, state = Kit.Items.Get(itemID)
        if state == "loading" and hiddenWin then
            Kit.Items.OnReady(itemID, hiddenWin, function()
                if hiddenWin and hiddenWin:IsShown() and hiddenWin.Refresh then hiddenWin.Refresh() end
            end)
        end
        local name = (info and info.name) or ("Item #" .. tostring(itemID))
        local icon = (info and info.icon) or 134400
        return name, icon, "#" .. tostring(itemID)
    end
    local spellLower = type(key) == "string" and key:match("^spell:(.+)$") or nil
    if spellLower then
        local list = ns.Catalog and ns.Catalog._spells or {}
        for _, s in ipairs(list) do
            if s.lowerName == spellLower then
                return s.name or spellLower, s.icon or 136243, key
            end
        end
        return spellLower, 136243, key
    end
    return tostring(key), 134400, tostring(key)
end

local function buildHiddenManager()
    if hiddenWin then return hiddenWin end
    local f = CreateFrame("Frame", "BayzUIUtilityBarHiddenManager", UIParent, "BackdropTemplate")
    f:SetSize(390, 420)
    f:SetPoint("CENTER", UIParent, "CENTER", 40, 20)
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
        pcall(lookWin.WindowRim, f, ACCENT)
    end
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "BayzUIUtilityBarHiddenManager") end
    local pad = ns.GamePad or rawget(_G, "BayzUI_GamePad")
    if type(pad) == "table" then
        if type(pad.KeepOnScreen) == "function" then pcall(pad.KeepOnScreen, f) end
        if type(pad.RegisterWindow) == "function" then pcall(pad.RegisterWindow, f, { close = function() f:Hide() end }) end
    end

    local top = CreateFrame("Frame", nil, f, "BackdropTemplate")
    top:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    top:SetHeight(42)
    top:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    top:SetBackdropColor(0.114, 0.157, 0.192, 0.98)
    top:EnableMouse(true)
    top:RegisterForDrag("LeftButton")
    top:SetScript("OnDragStart", function() f:StartMoving() end)
    top:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    local accent = top:CreateTexture(nil, "ARTWORK")
    accent:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    accent:SetPoint("BOTTOMLEFT", top, "BOTTOMLEFT", 0, 0)
    accent:SetPoint("BOTTOMRIGHT", top, "BOTTOMRIGHT", 0, 0)
    accent:SetHeight(2)
    if ns.Skin then ns.Skin.Header(top, accent) end

    local icon = top:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("LEFT", 12, 0)
    icon:SetTexture(ns.MEDIA_PATH .. "Icon")

    local title = top:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    f.title = title

    local close = CreateFrame("Button", nil, top, "BackdropTemplate")
    close:SetSize(22, 22)
    close:SetPoint("RIGHT", top, "RIGHT", -10, 0)
    ns.UIKit:ApplyBackdrop(close)
    close.label = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    close.label:SetPoint("CENTER")
    close.label:SetText("X")
    if ns.Skin then ns.Skin.Button(close, "red") end
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.ControlIcon) == "function" then
        pcall(look.ControlIcon, close, "close", 14, close.label, true)
    end
    close:SetScript("OnClick", function() f:Hide() end)

    local searchWrap = CreateFrame("Frame", nil, f, "BackdropTemplate")
    searchWrap:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -52)
    searchWrap:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -52)
    searchWrap:SetHeight(26)
    ns.UIKit:ApplyBackdrop(searchWrap)
    if ns.Skin then ns.Skin.Input(searchWrap) end
    local searchEdit = CreateFrame("EditBox", nil, searchWrap)
    searchEdit:SetAutoFocus(false)
    searchEdit:SetFontObject(GameFontHighlightSmall)
    searchEdit:SetTextColor(0.929, 0.957, 0.969)
    searchEdit:SetPoint("TOPLEFT", 8, -2)
    searchEdit:SetPoint("BOTTOMRIGHT", -8, 2)
    local searchPh = searchEdit:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    searchPh:SetPoint("LEFT", 2, 0)
    f.searchEdit, f.searchPh = searchEdit, searchPh

    local listBox = CreateFrame("Frame", nil, f, "BackdropTemplate")
    listBox:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -84)
    listBox:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 48)
    ns.UIKit:ApplyBackdrop(listBox)
    if ns.Skin then ns.Skin.Input(listBox) end
    local scroll = CreateFrame("ScrollFrame", nil, listBox, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -28, 6)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(320, 10)
    scroll:SetScrollChild(content)
    local empty = listBox:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("CENTER")
    f.scroll, f.content, f.empty, f.rows = scroll, content, empty, {}

    local restoreAll = CreateFrame("Button", nil, f, "BackdropTemplate")
    restoreAll:SetSize(140, 26)
    restoreAll:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 12)
    ns.UIKit:ApplyBackdrop(restoreAll)
    restoreAll.label = restoreAll:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    restoreAll.label:SetPoint("CENTER")
    if ns.Skin then ns.Skin.Button(restoreAll, "steel") end
    restoreAll:SetScript("OnClick", function()
        local db = ns.db or _G.BayzUI_UtilityBarDB
        if db then db.hidden = {} end
        ns.RequestLayout()
        f.Refresh()
        configProxy.updateLabels()
    end)
    f.restoreAll = restoreAll

    local done = CreateFrame("Button", nil, f, "BackdropTemplate")
    done:SetSize(96, 26)
    done:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
    ns.UIKit:ApplyBackdrop(done)
    done.label = done:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    done.label:SetPoint("CENTER")
    if ns.Skin then ns.Skin.Button(done, "steel") end
    done:SetScript("OnClick", function() f:Hide() end)
    f.done = done

    function f.Refresh()
        local db = ns.db or _G.BayzUI_UtilityBarDB
        local hidden = (db and type(db.hidden) == "table") and db.hidden or {}
        f.title:SetText(ns:L("hiddenTitle"))
        f.searchPh:SetText(ns:L("hiddenSearch"))
        f.searchPh:SetShown((f.searchEdit:GetText() or "") == "" and not f.searchEdit:HasFocus())
        f.restoreAll.label:SetText(ns:L("hiddenRestoreAll"))
        f.done.label:SetText(ns:L("memoClose"))

        local q = ns.LowerText((f.searchEdit:GetText() or ""):match("^%s*(.-)%s*$") or "")
        local allKeys = {}
        for k, v in pairs(hidden) do
            if v then allKeys[#allKeys + 1] = k end
        end
        local items = {}
        for _, k in ipairs(allKeys) do
            local name, ic, sub = describeHiddenKey(k)
            if q == "" or ns.LowerText(name):find(q, 1, true) or ns.LowerText(k):find(q, 1, true) then
                items[#items + 1] = { key = k, name = name, icon = ic, sub = sub }
            end
        end
        table.sort(items, function(a, b)
            if a.name ~= b.name then return a.name < b.name end
            return a.key < b.key
        end)

        local hasHidden = #allKeys > 0
        f.restoreAll:SetEnabled(hasHidden)
        f.restoreAll:SetAlpha(hasHidden and 1 or 0.55)
        if hasHidden then
            f.restoreAll.label:SetTextColor(0.929, 0.957, 0.969)
        else
            f.restoreAll.label:SetTextColor(0.55, 0.62, 0.68)
        end
        local rowH = 30
        local width = math.max(240, f.scroll:GetWidth() or 320)
        f.content:SetWidth(width)
        local used = 0
        for i, item in ipairs(items) do
            used = i
            local row = f.rows[i]
            if not row then
                row = CreateFrame("Frame", nil, f.content)
                row:SetHeight(rowH - 2)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(20, 20)
                row.icon:SetPoint("LEFT", 4, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.btn = CreateFrame("Button", nil, row, "BackdropTemplate")
                row.btn:SetSize(64, 22)
                row.btn:SetPoint("RIGHT", -2, 0)
                ns.UIKit:ApplyBackdrop(row.btn)
                row.btn.label = row.btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.btn.label:SetPoint("CENTER")
                if ns.Skin then ns.Skin.Button(row.btn, "blue") end
                row.btn:SetScript("OnClick", function(s)
                    local d = ns.db or _G.BayzUI_UtilityBarDB
                    if d and type(d.hidden) == "table" and s.hideKey then
                        d.hidden[s.hideKey] = nil
                        ns.RequestLayout()
                        f.Refresh()
                        configProxy.updateLabels()
                    end
                end)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
                row.name:SetPoint("RIGHT", row.btn, "LEFT", -6, 0)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                if ns.Skin then ns.Skin.Row(row, false) end
                f.rows[i] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -(i - 1) * rowH)
            row:SetPoint("TOPRIGHT", f.content, "TOPRIGHT", 0, -(i - 1) * rowH)
            row.icon:SetTexture(item.icon)
            row.name:SetText(item.name .. " |cff8A9BA8(" .. item.sub .. ")|r")
            row.btn.hideKey = item.key
            row.btn.label:SetText(ns:L("hiddenUnhide"))
            row:Show()
        end
        for i = used + 1, #f.rows do f.rows[i]:Hide() end
        f.content:SetHeight(math.max(used * rowH, 1))
        if #allKeys == 0 then
            f.empty:SetText(ns:L("hiddenEmpty"))
            f.empty:Show()
        elseif used == 0 then
            f.empty:SetText(ns:L("hiddenNoMatch"))
            f.empty:Show()
        else
            f.empty:Hide()
        end
    end

    searchEdit:SetScript("OnTextChanged", function() f.Refresh() end)
    searchEdit:SetScript("OnEditFocusGained", function() searchPh:Hide() end)
    searchEdit:SetScript("OnEditFocusLost", function(s) searchPh:SetShown((s:GetText() or "") == "") end)
    searchEdit:SetScript("OnEscapePressed", function(s) s:SetText(""); s:ClearFocus() end)
    f:SetScript("OnShow", function() f.Refresh() end)
    hiddenWin = f
    return f
end

function SettingsDialog.OpenHiddenManager()
    local f = buildHiddenManager()
    f:Show()
    f:Raise()
    f.Refresh()
    return f
end

local function ensureWindow()
    if settingsWin then return settingsWin end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) ~= "table" or type(lib.New) ~= "function" then return nil end

    local langOptions = function()
        local out = {}
        for i, v in ipairs(ns.LANGUAGE_OPTIONS or {}) do
            out[i] = { value = v[1], text = v[2] }
        end
        return out
    end

    local categoryOptions = function()
        local out = {}
        for i, key in ipairs(ns.order or {}) do
            out[i] = { value = key, text = ns:GetGroupLabel(key) }
        end
        return out
    end

    local function optionCheck(dbKey, labelKey, after)
        return {
            kind = "toggle",
            key = dbKey,
            text = function() return ns:L(labelKey or dbKey) end,
            get = function()
                local db = ns.db or _G.BayzUI_UtilityBarDB
                return db and db[dbKey] and true or false
            end,
            set = function(on)
                local db = ns.db or _G.BayzUI_UtilityBarDB
                if not db then return end
                db[dbKey] = on and true or false
                if after then after(db[dbKey], db) end
                ns.RequestLayout()
                if ns.Painter then ns.Painter.MarkAll("all") end
            end,
        }
    end

    local function liveStatusText()
        local db = ns.db or _G.BayzUI_UtilityBarDB
        local countMap = (ns.Skeleton and ns.Skeleton.applied and ns.Skeleton.applied.count) or {}
        local totalBtns = 0
        for _, n in pairs(countMap) do
            totalBtns = totalBtns + (tonumber(n) or 0)
        end
        local activeCats, totalCats = 0, 16
        local seenCat = {}
        if type(ns.order) == "table" then
            local orderCount = 0
            for _, k in ipairs(ns.order) do
                if k ~= "favorites" then
                    orderCount = orderCount + 1
                    seenCat[k] = true
                    if db and db.categories and db.categories[k] then activeCats = activeCats + 1 end
                end
            end
            if orderCount > 0 then totalCats = orderCount end
        elseif db and type(db.categories) == "table" then
            for _, on in pairs(db.categories) do
                if on then activeCats = activeCats + 1 end
            end
        end
        local hiddenN = hiddenItemCount(db)
        local locked = db and db.locked and true or false
        local lockBadge = locked and ("|cff56C896" .. ns:L("kpiLocked") .. "|r")
            or ("|cffF8A51C" .. ns:L("kpiUnlocked") .. "|r")
        local wbBadge = (db and db.worldBuffTimer) and ("|cff56C896" .. ns:L("kpiWBOn") .. "|r")
            or ("|cff8A9BA8" .. ns:L("kpiWBOff") .. "|r")
        local lwBadge = (db and db.lowStockWarn) and ("|cffF8A51C" .. ns:L("kpiLowWarnOn") .. "|r")
            or ("|cff8A9BA8" .. ns:L("kpiLowWarnOff") .. "|r")
        local combatBadge = Kit.InCombat() and ("|cffE0635C" .. ns:L("kpiCombatWait") .. "|r")
            or ("|cff56C896" .. ns:L("kpiCombatSafe") .. "|r")
        return "|cffC9A4EF" .. string.format(ns:L("kpiButtons"), totalBtns) .. "|r  ·  "
            .. string.format(ns:L("kpiCats"), activeCats, totalCats) .. "  ·  "
            .. string.format(ns:L("kpiHidden"), hiddenN) .. "  ·  " .. lockBadge .. "\n"
            .. wbBadge .. "  ·  " .. lwBadge .. "  ·  " .. combatBadge
    end

    local CORE_CONSUMABLES = { "potion", "food", "elixir", "weaponbuff", "bandage", "travel" }

    settingsWin = lib.New({
        name = "BayzUIUtilityBarConfig",
        title = "BayzUI - Utility Bar",
        subtitle = function() return ns:L("subtitle") end,
        icon = ns.MEDIA_PATH .. "Icon",
        accent = ACCENT,
        text = tr,
        place = function()
            local db = ns.db or _G.BayzUI_UtilityBarDB
            return db and db.configPoint
        end,
        onMove = function(p, rp, x, y)
            local db = ns.db or _G.BayzUI_UtilityBarDB
            if db then db.configPoint = { p, rp, x, y } end
        end,
        onShow = function()
            ns.ConfigFrame = configProxy
            if ns.Bar and ns.Bar.UpdateFade then ns.Bar.UpdateFade() end
        end,
        onHide = function()
            if ns.Bar and ns.Bar.UpdateFade then ns.Bar.UpdateFade() end
        end,
        tabs = {
            {
                key = "categories",
                text = function() return ns:L("tabCategories") end,
                sections = {
                    {
                        column = 1,
                        text = function() return ns:L("secStatus") end,
                        rows = {
                            { kind = "note", key = "liveStatus", lines = 2, text = liveStatusText },
                        },
                    },
                    {
                        column = 1,
                        text = function() return ns:L("categories") end,
                        rows = {
                            { kind = "multi", key = "categories", columns = 2,
                                options = categoryOptions,
                                get = function(k)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return db and db.categories and db.categories[k] and true or false
                                end,
                                set = function(k, on)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if db and db.categories then
                                        db.categories[k] = on and true or false
                                        ns.RequestLayout()
                                    end
                                end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return ns:L("secQuick") end,
                        rows = {
                            { kind = "action", key = "quickLock", tone = "green",
                                text = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return ns:L((db and db.locked) and "unlock" or "lock")
                                end,
                                run = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if db and ns.Bar and ns.Bar.SetLocked then ns.Bar.SetLocked(not db.locked) end
                                end },
                            { kind = "action", key = "quickVis",
                                text = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return ns:L((db and db.visible ~= false) and "hide" or "show")
                                end,
                                run = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if not db then return end
                                    db.visible = not (db.visible ~= false)
                                    ns.RequestLayout()
                                end },
                            { kind = "action", key = "quickFold",
                                text = function() return ns:L("quickFoldToggle") end,
                                run = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if not (db and ns.Bar and ns.Bar.SetAllCollapsed) then return end
                                    local allCollapsed = true
                                    for _, k in ipairs(ns.order or {}) do
                                        if not (db.collapsed and db.collapsed[k]) then allCollapsed = false break end
                                    end
                                    ns.Bar.SetAllCollapsed(not allCollapsed)
                                end },
                            { kind = "action", key = "quickRescan",
                                text = function() return ns:L("refresh") end,
                                run = function() ns:RefreshToolbar() end },
                            { kind = "action", key = "quickConsumables",
                                text = function() return ns:L("presetConsumables") end,
                                tip = function() return ns:L("presetConsumablesTip") end,
                                run = function(w)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if not db then return end
                                    db.categories = db.categories or {}
                                    for _, k in ipairs(CORE_CONSUMABLES) do db.categories[k] = true end
                                    ns.RequestLayout()
                                    if w and w.Notice then
                                        w:Notice(ns:L("presetConsumablesDone"))
                                    end
                                end },
                            { kind = "action", key = "quickHidden",
                                text = function()
                                    return ns:L("manageHidden") .. " (" .. tostring(hiddenItemCount(ns.db or _G.BayzUI_UtilityBarDB)) .. ")"
                                end,
                                run = function() SettingsDialog.OpenHiddenManager() end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return ns:L("layout") end,
                        rows = {
                            { kind = "choice", key = "language", list = true,
                                text = function() return ns:L("language") end,
                                options = langOptions,
                                get = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return (db and db.language) or "auto"
                                end,
                                set = function(code)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if not db then return end
                                    db.language = code
                                    ns.Painter.Decor()
                                    if ns.MemoEditor and ns.MemoEditor.frame and ns.MemoEditor.frame:IsShown() then
                                        ns.MemoEditor.UpdateTexts()
                                    end
                                    configProxy.updateLabels()
                                end },
                            { kind = "choice", key = "spellRanks",
                                text = function() return ns:L("spellRanks") end,
                                options = function()
                                    return {
                                        { value = "highest", text = ns:L("highestRank") },
                                        { value = "all",     text = ns:L("allRanks") },
                                    }
                                end,
                                get = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return (db and db.spellRanks) or "highest"
                                end,
                                set = function(v)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if not db then return end
                                    db.spellRanks = v
                                    ns.RequestLayout()
                                end },
                            optionCheck("unified", "unified"),
                            optionCheck("bestOnly", "bestOnly"),
                            optionCheck("growUp", "growUp"),
                            optionCheck("lowStockWarn", "lowStockWarn"),
                            optionCheck("worldBuffTimer", "worldBuffTimer", function()
                                if ns.Bar and ns.Bar.UpdateWorldBuffIndicator then ns.Bar.UpdateWorldBuffIndicator() end
                            end),
                            { kind = "toggle", key = "autoSummonPet",
                                hidden = function() return not (ns.PetSummon and ns.PetSummon.IsSupported()) end,
                                text = function() return ns:L("autoSummonPet") end,
                                get = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return db and db.autoSummonPet and true or false
                                end,
                                set = function(on)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if not db then return end
                                    db.autoSummonPet = on and true or false
                                    if ns.PetSummon then ns.PetSummon.Apply(db.autoSummonPet) end
                                    ns.RequestLayout()
                                    if ns.Painter then ns.Painter.MarkAll("all") end
                                end },
                        },
                    },
                },
            },
            {
                key = "controls",
                text = function() return ns:L("tabControls") end,
                sections = {
                    {
                        column = 1,
                        text = function() return ns:L("controls") end,
                        rows = {
                            { kind = "toggle", key = "visible",
                                text = function() return ns:L("optVisible") end,
                                get = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return db and db.visible ~= false
                                end,
                                set = function(on)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if not db then return end
                                    db.visible = on and true or false
                                    ns.RequestLayout()
                                end },
                            { kind = "toggle", key = "locked",
                                text = function() return ns:L("optLocked") end,
                                get = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return db and db.locked and true or false
                                end,
                                set = function(on)
                                    if ns.Bar and ns.Bar.SetLocked then ns.Bar.SetLocked(on and true or false) end
                                end },
                            { kind = "toggle", key = "fade",
                                text = function() return ns:L("fade") end,
                                get = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return db and db.fade and true or false
                                end,
                                set = function(on)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if db then db.fade = on and true or false end
                                    if ns.Bar and ns.Bar.UpdateFade then ns.Bar.UpdateFade() end
                                end },
                            { kind = "number", key = "size",
                                text = function() return ns:L("size") end,
                                min = 24, max = 64, step = 2, bigStep = 4,
                                get = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return (db and db.size) or 36
                                end,
                                set = function(v)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if not db then return end
                                    db.size = v
                                    db.manualWidth = nil
                                    ns.RequestLayout()
                                end },
                            { kind = "number", key = "columns",
                                text = function() return ns:L("columns") end,
                                min = 1, max = 16, step = 1, bigStep = 2,
                                get = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return (db and db.columns) or 8
                                end,
                                set = function(v)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if not db then return end
                                    db.columns = v
                                    db.manualWidth = nil
                                    ns.RequestLayout()
                                end },
                            { kind = "number", key = "opacity",
                                text = function() return ns:L("opacity") end,
                                min = 30, max = 100, step = 10, bigStep = 20,
                                get = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    return floor(((db and db.opacity) or 1) * 100 + 0.5)
                                end,
                                format = function(v) return tostring(v) .. "%" end,
                                set = function(v)
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if db then db.opacity = v / 100 end
                                    if ns.Bar and ns.Bar.UpdateFade then ns.Bar.UpdateFade() end
                                end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return ns:L("sectionTools") end,
                        rows = {
                            { kind = "action", key = "expand", text = function() return ns:L("expand") end,
                                run = function() if ns.Bar then ns.Bar.SetAllCollapsed(false) end end },
                            { kind = "action", key = "collapse", text = function() return ns:L("collapse") end,
                                run = function() if ns.Bar then ns.Bar.SetAllCollapsed(true) end end },
                            { kind = "action", key = "refresh", text = function() return ns:L("refresh") end,
                                run = function() ns:RefreshToolbar() end },
                            { kind = "action", key = "manageHidden",
                                text = function()
                                    return ns:L("manageHidden") .. " (" .. tostring(hiddenItemCount(ns.db or _G.BayzUI_UtilityBarDB)) .. ")"
                                end,
                                run = function() SettingsDialog.OpenHiddenManager() end },
                            { kind = "action", key = "restore",
                                enabled = function() return hiddenItemCount(ns.db or _G.BayzUI_UtilityBarDB) > 0 end,
                                text = function()
                                    return ns:L("restore") .. " (" .. tostring(hiddenItemCount(ns.db or _G.BayzUI_UtilityBarDB)) .. ")"
                                end,
                                run = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if db then db.hidden = {} end
                                    if hiddenWin and hiddenWin:IsShown() and hiddenWin.Refresh then hiddenWin.Refresh() end
                                    ns.RequestLayout()
                                end },
                            { kind = "action", key = "resetPos", tone = "steel",
                                text = function() return ns:L("resetPos") end,
                                run = function(w)
                                    if Kit.InCombat() then
                                        if w and w.Notice then w:Notice(ns:L("combatBlocked")) end
                                        return
                                    end
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if not db then return end
                                    db.position = nil
                                    db.configPoint = nil
                                    db.visible = true
                                    db.manualWidth = nil
                                    db.manualHeight = nil
                                    if ns.MainFrame then
                                        ns.MainFrame:ClearAllPoints()
                                        ns.MainFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
                                    end
                                    ns.RequestLayout()
                                    if w then w:ResetPlace() end
                                end },
                            { kind = "donate", key = "donate", run = function() SettingsDialog.ShowDonatePopup() end },
                        },
                    },
                },
            },
        },
    })
    ns.ConfigFrame = configProxy
    return settingsWin
end

function ns:ToggleOptions()
    local w = ensureWindow()
    if w then w:Toggle() end
end

function ns:RegisterBlizzardOptions()
    if canvasHandle then return end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.RegisterCanvas) == "function" then
        canvasHandle = lib.RegisterCanvas({
            name = "BayzUI - Utility Bar",
            frameName = "BayzUIUtilityBarOptionsPanel",
            icon = ns.MEDIA_PATH .. "Icon",
            accent = ACCENT,
            command = "/bzub",
            text = tr,
            desc = function() return ns:L("panelDesc") end,
            openText = function() return ns:L("panelOpen") end,
            onOpen = function() ns:ToggleOptions() end,
            hint = function() return ns:L("panelHint") end,
        })
    end
end

SLASH_BAYZUIUTILITYBAR1 = "/bzub"
SLASH_BAYZUIUTILITYBAR2 = "/eub"
SLASH_BAYZUIUTILITYBAR3 = "/fub"
SLASH_BAYZUIUTILITYBAR4 = "/bayzuiutilitybar"

SlashCmdList.BAYZUIUTILITYBAR = function(msg)
    local db = ns.db
    if not db or not ns.ready then
        ns.Print(ns:L("waiting"))
        return
    end
    msg = (Kit.Str(msg) or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "refresh" then
        if ns.Catalog then ns.Catalog.Reset() end
        ns:RefreshToolbar()
    elseif msg == "flicker" or msg == "깜박" then
        if ns.Dev then ns.Dev.ShowFlicker(5) end
    elseif msg == "flicker clear" or msg == "깜박 지우기" then
        if ns.Dev then ns.Dev.ClearFlicker() end
        ns.Print(ns:L("flickerCleared"))
    elseif msg == "lock" then
        ns.Bar.SetLocked(not db.locked)
        ns.Print(ns:L(db.locked and "lockedMsg" or "unlockedMsg"))
    elseif msg == "show" then
        db.visible = true
        ns.RequestLayout()
    elseif msg == "hide" then
        db.visible = false
        ns.RequestLayout()
    elseif msg == "donate" or msg == "후원" then
        SettingsDialog.ShowDonatePopup()
    elseif msg == "memo" or msg == "메모" then
        if ns.MemoEditor then ns.MemoEditor.NewMemo() end
    elseif msg:match("^lang") then
        local arg = msg:match("^%S+%s+(%S+)")
        local norm = arg and ns.LANG_ALIASES[arg]
        if not norm then
            ns.Print(ns:L("langUsage"))
            return
        end
        db.language = norm
        configProxy.updateLabels()
        ns.Painter.Decor()
        if ns.MemoEditor and ns.MemoEditor.frame and ns.MemoEditor.frame:IsShown() then ns.MemoEditor.UpdateTexts() end
        ns.Print(ns:L("language") .. ": " .. norm .. " (" .. ns:GetActiveLang() .. ")")
    else
        ns:ToggleOptions()
    end
end
