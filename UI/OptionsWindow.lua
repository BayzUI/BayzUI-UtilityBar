local _, ns = ...
local Kit = ns.Kit
local SettingsDialog = ns.SettingsDialog or {}
ns.SettingsDialog = SettingsDialog
local ipairs, pairs, pcall, rawget, tostring, type =
    ipairs, pairs, pcall, rawget, tostring, type
local floor = math.floor

local ACCENT = { 0.788, 0.643, 0.937 }
local settingsWin, canvasHandle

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
    end,
}

local function hiddenItemCount(db)
    local n = 0
    for _ in pairs((db and db.hidden) or {}) do n = n + 1 end
    return n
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
                text = { "분류·구성", "Categories & Layout" },
                sections = {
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
                text = { "배치·도구·지원", "Controls & Support" },
                sections = {
                    {
                        column = 1,
                        text = function() return ns:L("controls") end,
                        rows = {
                            { kind = "toggle", key = "visible",
                                text = { "유틸바 표시", "Show Utility Bar" },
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
                                text = { "유틸바 위치 잠금", "Lock Utility Bar" },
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
                                min = 4, max = 16, step = 1, bigStep = 2,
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
                        text = { "도구·초기화·후원", "Tools, Reset & Support" },
                        rows = {
                            { kind = "action", key = "expand", text = function() return ns:L("expand") end,
                                run = function() if ns.Bar then ns.Bar.SetAllCollapsed(false) end end },
                            { kind = "action", key = "collapse", text = function() return ns:L("collapse") end,
                                run = function() if ns.Bar then ns.Bar.SetAllCollapsed(true) end end },
                            { kind = "action", key = "refresh", text = function() return ns:L("refresh") end,
                                run = function() ns:RefreshToolbar() end },
                            { kind = "action", key = "restore",
                                enabled = function() return hiddenItemCount(ns.db or _G.BayzUI_UtilityBarDB) > 0 end,
                                text = function()
                                    return ns:L("restore") .. " (" .. tostring(hiddenItemCount(ns.db or _G.BayzUI_UtilityBarDB)) .. ")"
                                end,
                                run = function()
                                    local db = ns.db or _G.BayzUI_UtilityBarDB
                                    if db then db.hidden = {} end
                                    ns.RequestLayout()
                                end },
                            { kind = "action", key = "resetPos", tone = "steel",
                                text = function() return ns:L("resetPos") end,
                                run = function(w)
                                    if Kit.InCombat() then return end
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
        ns.Print("깜박임 기록을 지웠습니다.")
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
            ns.Print("/bzub lang auto | ko | en | de | fr | es | ru | cn | tw")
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
