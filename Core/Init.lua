local ADDON_NAME, ns = ...
local Kit = ns.Kit
local type, pairs, ipairs, tonumber, tostring, pcall = type, pairs, ipairs, tonumber, tostring, pcall

_G.BayzUI_UtilityBar = ns

ns.ADDON_NAME = ADDON_NAME or "BayzUI-UtilityBar"
ns.TITLE = "BayzUI - Utility Bar"
ns.MEDIA_PATH = "Interface\\AddOns\\BayzUI-UtilityBar\\Media\\"
ns.DONATE_URL = "https://buymeacoffee.com/qqhrqqhr2"

ns.Style = {
    bgPrimary   = { 0.071, 0.094, 0.122, 0.93 },
    bgSecondary = { 0.114, 0.157, 0.192, 0.96 },
    bgInput     = { 0.047, 0.067, 0.086, 0.96 },
    border      = { 0.204, 0.298, 0.357, 1.00 },
    textBody    = { 0.929, 0.957, 0.969, 1.00 },
    textMuted   = { 0.655, 0.725, 0.773, 1.00 },
    accent      = { 0.788, 0.643, 0.937, 1.00 },
    accentHex   = "C9A4EF",
    gold        = { 0.950, 0.760, 0.330, 1.00 },
    warning     = { 0.906, 0.486, 0.439, 1.00 },
    disabled    = { 0.388, 0.447, 0.482, 1.00 },
}

ns.DEFAULT_ORDER = {
    "favorites", "potion", "trinket", "elixir", "weaponbuff", "food", "bandage", "camping", "quest", "travel",
    "engineering", "other", "profession", "forms", "classskill", "reagent", "memo",
}

ns.DEFAULTS = {
    size           = 36,
    columns        = 8,
    locked         = false,
    visible        = true,
    opacity        = 1,
    fade           = false,
    categories     = {},
    collapsed      = {},
    hidden         = {},
    favorites      = {},
    language       = "auto",
    unified        = false,
    spellRanks     = "highest",
    bestOnly       = false,
    growUp         = false,
    lowStockWarn   = true,
    autoSummonPet  = false,
    worldBuffTimer = false,
}

ns.LANG_CODES = { auto = true, koKR = true, enUS = true, deDE = true, frFR = true, esES = true, ruRU = true,
    zhCN = true, zhTW = true }

ns.order = {}
for i, k in ipairs(ns.DEFAULT_ORDER) do ns.order[i] = k end

function ns.IsSecret(value) return Kit.IsSecret(value) end

function ns.LowerText(str)
    str = Kit.Str(str) or ""
    local s = str:lower()
    s = s:gsub("\208([\144-\159])", function(c) return "\208" .. string.char(c:byte() + 32) end)
    s = s:gsub("\208([\160-\175])", function(c) return "\209" .. string.char(c:byte() - 32) end)
    s = s:gsub("\208\129", "\209\145")
    return s
end

function ns.GetVersion()
    local getter = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    if type(getter) == "function" then
        local ok, ver = pcall(getter, ns.ADDON_NAME, "Version")
        ver = ok and Kit.Str(ver) or nil
        if ver and ver ~= "" and not ver:find("^@") then return ver end
    end
    return ""
end

function ns.Print(msg)
    print("|cffC9A4EF" .. ns.TITLE .. ":|r " .. tostring(msg or ""))
end

function ns.FitText(fs, text, maxWidth, baseSize, minSize)
    if not fs then return end
    text = Kit.Str(text) or ""
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    if fs.SetTextScale then fs:SetTextScale(1) end
    local font, rawSize, flags = fs:GetFont()
    if not font then
        fs:SetText(text)
        return
    end
    local function applySize(size)
        if fs.SetTextScale and rawSize and rawSize > 0 then
            fs:SetTextScale(size / rawSize)
        else
            fs:SetFont(font, size, flags)
        end
    end
    applySize(baseSize)
    fs:SetText(text)
    local size = baseSize
    while (fs:GetStringWidth() or 0) > maxWidth and size > minSize do
        size = size - 0.5
        applySize(size)
    end
    local guard = #text
    while #text > 0 and (fs:GetStringWidth() or 0) > maxWidth and guard > 0 do
        guard = guard - 1
        local cut = Kit.Cut(text, #text - 1) or ""
        if cut == text then break end
        text = cut
        fs:SetText(text .. "...")
    end
end

ns.MIGRATIONS = {

    [1] = function(db)
        db.devFlicker = nil
    end,

    [2] = function(db)
        if type(db.order) == "table" then
            local have = false
            for _, k in ipairs(db.order) do if k == "memo" then have = true end end
            if not have then db.order[#db.order + 1] = "memo" end
        end
        if type(db.categories) == "table" and db.categories.memo == nil then db.categories.memo = true end
        if type(db.collapsed) == "table" and db.collapsed.memo == nil then db.collapsed.memo = false end
    end,

    [3] = function(db)
        if type(db.memos) ~= "table" then db.memos = { list = {}, nextId = 1 } end
    end,

    [4] = function(db)
        if type(db.favorites) ~= "table" then db.favorites = {} end
        if type(db.order) == "table" then
            local have = false
            for _, k in ipairs(db.order) do
                if k == "favorites" then have = true break end
            end
            if not have then table.insert(db.order, 1, "favorites") end
        end
        if type(db.categories) == "table" and db.categories.favorites == nil then db.categories.favorites = true end
        if type(db.collapsed) == "table" and db.collapsed.favorites == nil then db.collapsed.favorites = false end
    end,
}

local function clampNumber(v, lo, hi, default)
    v = Kit.Num(v)
    if not v then return default end
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function boolOr(v, default)
    if type(v) == "boolean" then return v end
    return default
end

function ns.NormalizeDB(db)
    for k, v in pairs(ns.DEFAULTS) do
        if db[k] == nil then
            if type(v) == "table" then db[k] = {} else db[k] = v end
        end
    end
    db.size = math.floor(clampNumber(db.size, 24, 64, 36) + 0.5)
    db.columns = math.floor(clampNumber(db.columns, 1, 16, 8) + 0.5)
    db.opacity = clampNumber(db.opacity, 0.3, 1, 1)
    if db.manualWidth ~= nil then db.manualWidth = clampNumber(db.manualWidth, 190, 900, nil) end
    if db.manualHeight ~= nil then db.manualHeight = clampNumber(db.manualHeight, 48, 900, nil) end
    for _, key in ipairs({ "locked", "visible", "fade", "unified", "bestOnly", "growUp", "lowStockWarn",
        "autoSummonPet", "worldBuffTimer" }) do
        db[key] = boolOr(db[key], ns.DEFAULTS[key])
    end
    if db.spellRanks ~= "all" then db.spellRanks = "highest" end
    if not ns.LANG_CODES[db.language] then db.language = "auto" end
    local p = db.position
    if p ~= nil then
        if type(p) ~= "table" or type(p[1]) ~= "string" or type(p[2]) ~= "string"
            or not Kit.Num(p[3]) or not Kit.Num(p[4]) then
            db.position = nil
        end
    end

    if type(db.categories) ~= "table" then db.categories = {} end
    db.categories.bomb = nil
    if type(db.collapsed) ~= "table" then db.collapsed = {} end
    if type(db.hidden) ~= "table" then db.hidden = {} end
    if type(db.favorites) ~= "table" then db.favorites = {} end

    local valid = {}
    for _, key in ipairs(ns.DEFAULT_ORDER) do valid[key] = true end
    local order, seen = {}, {}
    if type(db.order) == "table" then
        for _, key in ipairs(db.order) do
            if valid[key] and not seen[key] then
                order[#order + 1] = key
                seen[key] = true
            end
        end
    end
    for _, key in ipairs(ns.DEFAULT_ORDER) do
        if not seen[key] then
            order[#order + 1] = key
            seen[key] = true
        end
    end
    db.order = order
    for _, key in ipairs(order) do
        if db.categories[key] == nil then db.categories[key] = true end
        if db.collapsed[key] == nil then db.collapsed[key] = false end
    end

    local memos = db.memos
    if type(memos) ~= "table" then
        memos = {}
        db.memos = memos
    end
    if type(memos.list) ~= "table" then memos.list = {} end
    local kept, maxId = {}, 0
    for _, m in ipairs(memos.list) do
        local id = Kit.Num(type(m) == "table" and m.id or nil)
        if id and type(m.text) == "string" then
            kept[#kept + 1] = m
            if id > maxId then maxId = id end
        end
    end
    memos.list = kept
    memos.nextId = math.max(Kit.Num(memos.nextId) or 1, maxId + 1)
    return db
end

-- First install only: accounts that already have saved settings keep theirs (db.firstLayout marks the new ones).
function ns.FirstLayout(db)
    local uiH = UIParent and UIParent.GetHeight and Kit.Num(UIParent:GetHeight()) or 0
    local uiW = UIParent and UIParent.GetWidth and Kit.Num(UIParent:GetWidth()) or 0
    if uiW > 0 and uiW < 1440 then return end       -- too narrow for a bar beside the quest list: the old place stays
    db.position = { "TOPRIGHT", "TOPRIGHT", -474, 0 }
    db.manualWidth = 190
    -- narrow screens: the bar ends above the party frames
    local share = uiW > 0 and uiW < 2300 and 0.48 or 0.81
    db.manualHeight = uiH > 300 and math.min(815, math.floor(uiH * share)) or 815
end

function ns:InitDB()
    local first = type(_G.BayzUI_UtilityBarDB) ~= "table"
    if first then _G.BayzUI_UtilityBarDB = {} end
    local db = _G.BayzUI_UtilityBarDB
    if first then
        db.firstLayout = 1
        db.columns, db.opacity = 4, 0.3
        db.collapsed = { forms = true, classskill = true }
        ns.FirstLayout(db)
    end

    for k, v in pairs(ns.DEFAULTS) do
        if db[k] == nil then
            if type(v) == "table" then db[k] = {} else db[k] = v end
        end
    end
    Kit.Migrate(db, ns.MIGRATIONS)
    ns.NormalizeDB(db)
    self.db = db
    self.order = db.order
    return db
end
