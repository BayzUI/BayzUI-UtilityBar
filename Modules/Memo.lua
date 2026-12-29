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

-- 직접 적은 아이템 이름 찾기. 이름표는 BayzUI-Data에 있고, 없으면 아무것도 찾지 않는다.
local HARD = "\t/|"
local PARTICLES = { "입니다", "이에요", "예요", "에서", "으로", "까지", "부터", "이랑", "하고",
    "은", "는", "이", "가", "을", "를", "의", "에", "로", "와", "과", "도", "만", "랑" }
local MAX_WORDS, MAX_KNOWN = 8, 6000
local names = {}
local known, knownCount = {}, 0

local function nameLists()
    local D = _G.BayzUI_Data
    if type(D) ~= "table" or type(D.NameText) ~= "function" then return nil end
    local ok, list = pcall(D.NameText, "item")
    if not ok or type(list) ~= "table" or type(list[1]) ~= "string" then return nil end
    if names.first ~= list[1] or #names.raw ~= #list then
        names = { first = list[1], raw = list, low = {} }
        known, knownCount = {}, 0
        for i, text in ipairs(list) do names.low[i] = "\n" .. ns.LowerText(text) end
    end
    return names
end

local function hasSource(id)
    local D = _G.BayzUI_Data
    for _, fn in ipairs({ "GetItemSources", "GetGearDrops", "GetLoot" }) do
        if type(D[fn]) == "function" then
            local ok, v = pcall(D[fn], id)
            if ok and v ~= nil then return true end
        end
    end
    return false
end

-- 이름이 같은 아이템이 여럿이면 얻는 곳이 알려진 것, 그다음 번호가 작은 것
local function better(id, old)
    if not old then return id end
    local a, b = hasSource(id), hasSource(old)
    if a ~= b then return a and id or old end
    return math.min(id, old)
end

local function learn(wanted)
    local lists = nameLists()
    if not lists then return false end
    if knownCount > MAX_KNOWN then known, knownCount = {}, 0 end
    local ask, any = {}, false
    for key in pairs(wanted) do
        if known[key] == nil then
            known[key], ask[key], any = false, true, true
            knownCount = knownCount + 1
        end
    end
    if any then
        for _, text in ipairs(lists.low) do
            for id, name in text:gmatch("(%d+)\t([^\n]+)") do
                if ask[name] then known[name] = better(tonumber(id), known[name] or nil) end
            end
        end
    end
    return true
end

-- 스킬과 전문기술: 번호만 가지고 있고 이름은 게임에 묻는다(어느 언어든 같다).
local spells
-- 글에서 그냥 낱말로도 쓰는 이름. 칸에 혼자 있을 때만 링크로 한다.
local PLAIN_WORDS = {}
for word in ("치유 회복 공포 부활 정화 강타 헌신 어둠 도전 위협 침묵 혼란 억제 파멸 열기 충돌 재앙 계시 원한 자각 직감 " ..
    "강인함 공격성 냉혹함 무정함 무자비함 미묘함 민첩성 발생력 영리함 인내력 인지력 재생력 정밀함 정신력 지구력 치명상 " ..
    "침착함 통솔력 평정심 약삭빠름 마음가짐"):gmatch("%S+") do PLAIN_WORDS[word] = true end

local function spellNames()
    if spells then return spells end
    local fn = C_Spell and C_Spell.GetSpellName
    if type(fn) ~= "function" then return {} end
    local out, any = {}, false
    for _, kind in ipairs({ "profession", "class", "recipe" }) do
        for id in (ns.Data.MEMO_SPELLS and ns.Data.MEMO_SPELLS[kind] or ""):gmatch("%d+") do
            id = tonumber(id)
            local ok, name = pcall(fn, id)
            name = ok and Kit.Str(name) or nil
            if name and name ~= "" then
                local key = ns.LowerText(name)
                if not out[key] then out[key] = { id = id, name = name, kind = kind } end
                any = true
            end
        end
    end
    if any then spells = out end
    return out
end

-- 이 캐릭터가 배운 스킬이면 지금 쓰는 등급의 번호
local function learnedID(name)
    local fn = C_Spell and C_Spell.GetSpellInfo
    if type(fn) ~= "function" then return nil end
    local ok, info = pcall(fn, name)
    local id = ok and type(info) == "table" and Kit.Num(info.spellID) or nil
    if id and type(_G.IsPlayerSpell) == "function" then
        local okK, has = pcall(_G.IsPlayerSpell, id)
        if not okK or Kit.Bool(has) ~= true then return nil end
    end
    return id
end

local letters
-- 이름 하나가 무엇인지: "item" 또는 "spell"과 번호. single: 한 단어, alone: 그 칸에 혼자, cut: 조사를 뗀 것
local function resolve(name, single, alone, cut)
    local key = ns.LowerText(name)
    local spell, item = spellNames()[key], known[key]
    if single and (cut or not alone) then item = nil end
    if spell and single and not alone then
        local wide = name:byte() >= 0xE0
        if spell.kind == "recipe" or (not wide and name ~= spell.name) then
            spell = nil
        elseif spell.kind == "class" then
            if PLAIN_WORDS[name] or not ((wide and letters(name) >= 3) or learnedID(spell.name)) then spell = nil end
        end
    end
    if spell then
        local mine = spell.kind ~= "recipe" and learnedID(spell.name) or nil
        -- 아이템과 이름이 같으면 이 캐릭터가 배운 스킬일 때만 스킬
        if not item or mine or spell.kind == "profession" then return "spell", mine or spell.id, spell.kind end
    end
    if item then return "item", item end
    return nil
end

local function trimmed(text, from, to)
    from = text:find("[^ !-/:-@[-`{-~]", from) or to + 1
    while to >= from and text:sub(to, to):find("[ !-/:-@[-`{-~]") do to = to - 1 end
    return from, to
end

function letters(text)
    local _, n = text:gsub("[^\128-\191]", "")
    return n
end

-- 한 칸(탭, /, | 사이) 안에서 이름일 수 있는 자리를 긴 것부터 넘긴다. see가 true를 주면 그 끝 다음부터 이어 본다.
local function eachRun(cell, see)
    local words, p = {}, 1
    while true do
        local a, b = cell:find("[^ ]+", p)
        if not a then break end
        words[#words + 1] = { a, b }
        p = b + 1
    end
    local i = 1
    while i <= #words do
        local nextWord = i + 1
        for j = math.min(#words, i + MAX_WORDS - 1), i, -1 do
            local from, to = trimmed(cell, words[i][1], words[j][2])
            if to >= from and from <= words[i][2] and to >= words[j][1] then
                local text = cell:sub(from, to)
                local single, alone = i == j, #words == 1
                local found = false
                if not single or letters(text) >= 2 then found = see(from, to, text, single, alone, false) end
                if not found then
                    for _, tail in ipairs(PARTICLES) do
                        if text:sub(-#tail) == tail and to - #tail >= words[j][1] then
                            local stem = text:sub(1, -#tail - 1)
                            if not single or letters(stem) >= 2 then
                                found = see(from, to - #tail, stem, single, alone, true)
                            end
                            if found then break end
                        end
                    end
                end
                if found then nextWord = j + 1 break end
            end
        end
        i = nextWord
    end
end

local LINKS = { "|c[^|]*|H.-|h.-|h|r", "|H.-|h.-|h" }
-- 이미 있는 링크는 건너뛰고 나머지 글의 칸마다 fn(칸)을 불러 돌려받은 글로 바꾼다.
local function mapCells(text, fn)
    local out, p = {}, 1
    local function plain(part)
        out[#out + 1] = part:gsub("[^" .. HARD .. "\r\n]+", fn)
    end
    while p <= #text do
        local a, b
        for _, pattern in ipairs(LINKS) do
            local x, y = text:find(pattern, p)
            if x and (not a or x < a) then a, b = x, y end
        end
        if not a then break end
        plain(text:sub(p, a - 1))
        out[#out + 1] = text:sub(a, b)
        p = b + 1
    end
    plain(text:sub(p))
    return table.concat(out)
end

local HEX = { [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee", [5] = "ffff8000" }
function M.ItemColor(id)
    local catalog = _G.BayzUICatalogV1
    local quality
    if type(catalog) == "table" and type(catalog.quality) == "function" then
        local ok, q = pcall(catalog.quality, id)
        quality = ok and Kit.Num(q) or nil
    end
    if not quality then
        local info = Kit.Items.Get(id)
        quality = info and Kit.Num(info.quality)
    end
    -- 흰색·회색 아이템은 메모 글과 구별되게 하늘색
    return HEX[quality or 1] or "ff71d5ff"
end

-- 보여 줄 때만 쓰는 글: 아이템 이름이 링크가 된다. 글자는 그대로라 줄바꿈 자리도 같다.
function M.Dress(text)
    text = Kit.Str(text) or ""
    if not text:find("%S") then return text end
    local wanted = {}
    mapCells(text, function(cell)
        eachRun(cell, function(_, _, name)
            wanted[ns.LowerText(name)] = true
        end)
    end)
    learn(wanted)
    return mapCells(text, function(cell)
        local out, p = {}, 1
        eachRun(cell, function(from, to, name, single, alone, cut)
            local kind, id, sort = resolve(name, single, alone, cut)
            if not kind then return false end
            local color = kind == "item" and M.ItemColor(id) or (sort == "class" and "ff71d5ff" or "ffffd000")
            out[#out + 1] = cell:sub(p, from - 1)
            out[#out + 1] = "|c" .. color .. "|H" .. kind .. ":" .. id .. "|h" .. name .. "|h|r"
            p = to + 1
            return true
        end)
        out[#out + 1] = cell:sub(p)
        return table.concat(out)
    end)
end

-- 커서 앞에 치고 있는 글로 시작하는 아이템 이름들. 돌려주는 것: 후보 목록, 바꿀 글의 시작 자리, 그 글
function M.Suggest(text, cursor, limit)
    local lists = nameLists()
    if not lists then return nil end
    local head = (Kit.Str(text) or ""):sub(1, cursor)
    local cellAt = head:match("()[^" .. HARD .. "\r\n]*$")
    local starts, p = {}, cellAt
    while true do
        local a, b = head:find("[^ ]+", p)
        if not a then break end
        starts[#starts + 1] = a
        p = b + 1
    end
    for i = math.max(1, #starts - 4), #starts do
        local from = head:find("[^ !-/:-@[-`{-~]", starts[i])
        local frag = from and head:sub(from) or ""
        local low = ns.LowerText(frag)
        if frag ~= "" and not frag:find("^%s*$") and letters(frag) >= (frag:byte() >= 0xE0 and 2 or 3) then
            local byName, found = {}, {}
            local function collect(mark, rank)
                for n, lowText in ipairs(lists.low) do
                    local at, seen = 1, 0
                    while seen < 80 do
                        local hit = lowText:find(mark .. low, at, true)
                        if not hit then break end
                        seen = seen + 1
                        local stop = lowText:find("\n", hit, true) or #lowText + 1
                        local lineAt = hit
                        while lowText:byte(lineAt - 1) ~= 10 do lineAt = lineAt - 1 end
                        -- low 앞에 줄바꿈 하나가 더 있어 원래 글은 한 자리 앞이다
                        local id, name = lists.raw[n]:sub(lineAt - 1, stop - 2):match("^(%d+)\t(.+)$")
                        id = tonumber(id)
                        if id then
                            local old = byName[name]
                            if old then
                                old.id = better(id, old.id)
                            else
                                byName[name] = { id = id, name = name, rank = rank }
                                found[#found + 1] = byName[name]
                            end
                        end
                        at = stop
                    end
                end
            end
            collect("\t", 1)
            if #found < limit then collect(" ", 2) end
            if #found == 1 and ns.LowerText(found[1].name) == low then return nil end
            if #found > 0 then
                table.sort(found, function(a, b)
                    if a.rank ~= b.rank then return a.rank < b.rank end
                    if #a.name ~= #b.name then return #a.name < #b.name end
                    return a.name < b.name
                end)
                for k = #found, limit + 1, -1 do found[k] = nil end
                return found, from, frag
            end
        end
    end
    return nil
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
    return "SAY"
end

function M.ResolveShareChannel(pref)
    if pref == "RAID" and boolCall(_G.IsInRaid) then return "RAID" end
    if pref == "PARTY" then
        if boolCall(_G.IsInRaid) then return "RAID" end
        if boolCall(_G.IsInGroup) then return "PARTY" end
    end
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
