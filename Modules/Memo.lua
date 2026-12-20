local _, ns = ...
local Kit = ns.Kit
local type, pairs, ipairs, pcall = type, pairs, ipairs, pcall

local M = {}
ns.Memo = M

M.MAX_BYTES = 4000
M.TITLE_BYTES = 60
M.NOTE_ICON = "Interface\\Icons\\INV_Misc_Note_01"
M.LINK_NAME = "BayzUI-UtilityBar"

local function store()
    local db = ns.db
    if not db then return nil end
    if type(db.memos) ~= "table" then db.memos = { list = {}, nextId = 1 } end
    if type(db.memos.list) ~= "table" then db.memos.list = {} end
    return db.memos
end

function M.List()
    local s = store()
    return s and s.list or {}
end

function M.Get(id)
    for _, m in ipairs(M.List()) do
        if m.id == id then return m end
    end
    return nil
end

function M.IndexOf(id)
    for i, m in ipairs(M.List()) do
        if m.id == id then return i end
    end
    return nil
end

local function changed(structural)
    if structural and ns.RequestLayout then ns.RequestLayout() end

    if ns.Painter then
        for _, b in ipairs(ns.memoButtons or {}) do ns.Painter.Mark(b) end
    end
end

function M.Add(text)
    local s = store()
    if not s then return nil end
    local id = Kit.Num(s.nextId) or 1
    s.nextId = id + 1
    local memo = { id = id, text = Kit.Cut(Kit.Str(text) or "", M.MAX_BYTES) or "" }
    s.list[#s.list + 1] = memo
    changed(true)
    return memo
end

function M.Set(id, text)
    local memo = M.Get(id)
    if not memo then return false end
    text = Kit.Cut(Kit.Str(text) or "", M.MAX_BYTES) or ""
    if memo.text ~= text then
        memo.text = text
        changed(false)
    end
    return true
end

function M.Title(memo)
    local t = memo and Kit.Str(memo.title)
    if t and t:find("%S") then return t end
    return nil
end

function M.SetTitle(id, title)
    local memo = M.Get(id)
    if not memo then return false end
    title = Kit.Str(title) or ""
    title = title:gsub("[\1-\31\127]", ""):match("^%s*(.-)%s*$") or ""
    title = Kit.Cut(title, M.TITLE_BYTES) or ""
    local new = title ~= "" and title or nil
    if memo.title ~= new then
        memo.title = new
        changed(false)
    end
    return true
end

function M.Name(id)
    return M.Title(M.Get(id)) or string.format(ns:L("memoTitle"), M.IndexOf(id) or 0)
end

function M.Remove(id)
    local i = M.IndexOf(id)
    if not i then return false end
    table.remove(M.List(), i)
    changed(true)
    return true
end

function M.FirstItemID(text)
    text = Kit.Str(text)
    if not text then return nil end
    return Kit.Num(text:match("|Hitem:(%d+)"))
end

function M.Icon(memo)
    local id = memo and M.FirstItemID(memo.text)
    if id then
        local info = Kit.Items.Get(id)
        if info and info.icon then return info.icon end
    end
    return M.NOTE_ICON
end

function M.Plain(text)
    text = Kit.Str(text) or ""
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    return text
end

function M.TooltipLines(memo)
    local out = {}
    local text = Kit.Str(memo and memo.text) or ""
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        if #out >= 14 then
            out[#out + 1] = "..."
            break
        end
        if line:find("%S") then
            if #line > 200 then line = (Kit.Cut(M.Plain(line), 200, "...") or "") end
            out[#out + 1] = line
        end
    end
    return out
end

function M.LinkBoxes()
    local reg = _G.BayzUI_LinkBoxes
    if type(reg) ~= "table" or Kit.IsSecret(reg) then
        reg = { api = 1, boxes = {} }
        _G.BayzUI_LinkBoxes = reg
    end
    if type(reg.boxes) ~= "table" then reg.boxes = {} end
    return reg
end

function M.Stamp()
    local reg = M.LinkBoxes()
    reg.seq = (Kit.Num(reg.seq) or 0) + 1
    return reg.seq
end

local function ask(box, fn)
    if type(box) ~= "table" or type(box[fn]) ~= "function" then return nil end
    local ok, v = pcall(box[fn])
    if not ok then return nil end
    return v
end

function M.ChatBoxOpen()
    local fn = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or _G.ChatEdit_GetActiveWindow
    if type(fn) ~= "function" then return false end
    local ok, box = pcall(fn)
    return ok and box ~= nil and not Kit.IsSecret(box)
end

function M.LinkGoesTo(name)
    local boxes = M.LinkBoxes().boxes
    local mine = boxes[name]
    if ask(mine, "Open") ~= true then return false end
    if ask(mine, "Focused") == true then return true end
    for other, box in pairs(boxes) do
        if other ~= name and ask(box, "Focused") == true then return false end
    end
    if M.ChatBoxOpen() then return false end
    local myAt = Kit.Num(ask(mine, "TypedAt")) or 0
    for other, box in pairs(boxes) do
        if other ~= name and ask(box, "Open") == true then
            local at = Kit.Num(ask(box, "TypedAt")) or 0
            if at > myAt or (at == myAt and other < name) then return false end
        end
    end
    return true
end

function M.QuestLink(questID)
    local fns = {}
    if C_QuestLog and type(C_QuestLog.GetQuestLink) == "function" then fns[#fns + 1] = C_QuestLog.GetQuestLink end
    if type(_G.GetQuestLink) == "function" then fns[#fns + 1] = _G.GetQuestLink end
    for _, fn in ipairs(fns) do
        local ok, link = pcall(fn, questID)
        link = ok and Kit.Str(link) or nil
        if link and link:find("|H", 1, true) then return link end
    end
    return nil
end

function M.Search(query)
    local list = M.List()
    query = Kit.Str(query) or ""
    local q = ns.LowerText(query:match("^%s*(.-)%s*$") or "")
    if q == "" then
        local out = {}
        for i = 1, #list do out[i] = list[i] end
        return out
    end
    local out = {}
    for _, m in ipairs(list) do
        local name = ns.LowerText(M.Name(m.id))
        local title = ns.LowerText(M.Title(m) or "")
        local body = ns.LowerText(M.Plain(m.text))
        if name:find(q, 1, true) or title:find(q, 1, true) or body:find(q, 1, true) then
            out[#out + 1] = m
        end
    end
    return out
end

function M.ShareLine(memo)
    if type(memo) ~= "table" then return "" end
    local text = Kit.Str(memo.text) or ""
    local first = ""
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        local clean = M.Plain(line):gsub("|", ""):gsub("[\1-\31\127]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
        if clean ~= "" then
            first = clean
            break
        end
    end
    local title = M.Title(memo)
    if title then
        title = M.Plain(title):gsub("|", ""):gsub("[\1-\31\127]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
    end
    local out
    if title and title ~= "" and first ~= "" then
        out = "[" .. title .. "] " .. first
    elseif first ~= "" then
        out = first
    elseif title and title ~= "" then
        out = title
    else
        return ""
    end
    return Kit.Cut(out, 220, "...") or ""
end

local function boolCall(fn)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn)
    return ok and Kit.Bool(v) == true
end

function M.DefaultShareChannel()
    if boolCall(_G.IsInRaid) then return "RAID" end
    if boolCall(_G.IsInGroup) then return "PARTY" end
    if boolCall(_G.IsInGuild) then return "GUILD" end
    return "SAY"
end

function M.ResolveShareChannel(pref)
    if pref == "RAID" and boolCall(_G.IsInRaid) then return "RAID" end
    if pref == "PARTY" then
        if boolCall(_G.IsInRaid) then return "RAID" end
        if boolCall(_G.IsInGroup) then return "PARTY" end
    end
    if pref == "GUILD" and boolCall(_G.IsInGuild) then return "GUILD" end
    if pref == "SAY" then return "SAY" end
    return M.DefaultShareChannel()
end

function M.ShareToChat(id, preferredChannel)
    if Kit.InCombat() then return false, "combat" end
    local memo = M.Get(id)
    local line = M.ShareLine(memo)
    if line == "" then return false, "empty" end
    local chan = M.ResolveShareChannel(preferredChannel)
    local send = _G.SendChatMessage
    if type(send) ~= "function" then return false, "unavailable" end
    local ok = pcall(send, line, chan)
    if not ok then return false, "error" end
    return true, chan, line
end
