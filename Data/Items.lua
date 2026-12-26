local _, ns = ...
ns.Data = ns.Data or {}
local D = ns.Data

local function set(list, value)
    local t = {}
    for _, id in ipairs(list) do t[id] = value == nil and true or value end
    return t
end

D.ITEM_CATEGORY = {}
local function put(list, cat)
    for _, id in ipairs(list) do D.ITEM_CATEGORY[id] = cat end
end

put({ 6948 }, "travel")

D.CAMPING_ITEMS = set({
    279938, 279940, 279941, 279943, 279944, 279945, 279947, 279948, 279949, 279950,
    279951, 279952, 279955, 279956, 279957, 279959, 279960, 279961, 279962, 279964,
    279965, 279966, 279967, 279968, 279969, 279970, 279972, 279973, 279974, 279976,
    279978, 279979, 279981, 279982, 279985, 279987, 279988, 279989, 279990,
})
for id in pairs(D.CAMPING_ITEMS) do D.ITEM_CATEGORY[id] = "camping" end

-- Forever 1.60.1 camping buff families & their overlapping class buffs (12/18 hotfix: camp buff pauses at 0 value while class buff is up, then resumes automatically)
D.CAMP_BUFF_FAMILIES = {
    chair = {
        items = { 279979, 279969, 279938 },
        campSpells = set({ 1255250, 1307229, 1307243, 1307397 }),
        campNames = { "캠핑 의자", "camp chair", "현장 안내서", "덫사냥꾼의 작업대" },
        classSpells = set({ 24907, 17007, 24932 }),
        classKo = "달빛야수 오라", classEn = "Moonkin / Pack Aura",
    },
    lute = {
        items = { 279976, 279985, 279987 },
        campSpells = set({ 1255260, 1307234, 1307223, 1307176 }),
        campNames = { "마력 깃든 류트", "enchanted lute", "비전 수거기", "비전 가열로" },
        classSpells = set({ 1126, 5232, 6756, 5234, 8907, 9884, 9885, 21849, 21850 }),
        classKo = "야생의 징표", classEn = "Mark of the Wild",
    },
    banner = {
        items = { 279972, 279973, 279943, 279959 },
        campSpells = set({ 1255249, 1307239, 1307240, 1307255, 1307393 }),
        campNames = { "진영 깃발", "faction banner", "물레", "베틀" },
        classSpells = set({ 14752, 14818, 14819, 27841, 27681 }),
        classKo = "천상의 정신", classEn = "Divine Spirit",
    },
    firstaid = {
        items = { 279968, 279940, 279951 },
        campSpells = set({ 1255255, 1307244, 1307396, 1307265 }),
        campNames = { "응급치료 도구", "first aid kit", "독소 연구대", "역병 의사의 실험실" },
        classSpells = set({ 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 }),
        classKo = "신의 권능: 인내", classEn = "Power Word: Fortitude",
    },
    fishbowl = {
        items = { 279967, 279965, 279966 },
        campSpells = set({ 1255254, 1307245, 1307246, 1307247 }),
        campNames = { "생선 그릇", "fish bowl", "낚시 선반", "낚시 오두막" },
        classSpells = set({ 20217, 25898 }),
        classKo = "왕의 축복", classEn = "Blessing of Kings",
    },
    candle = {
        items = { 279962, 279964, 279947 },
        campSpells = set({ 1255251, 1307251, 1307248, 1307387 }),
        campNames = { "향기 나는 양초", "scented candle", "온실", "씨앗 교배기" },
        classSpells = set({ 1459, 1460, 1461, 10156, 10157, 23028 }),
        classKo = "신비한 지능", classEn = "Arcane Intellect",
    },
    lodestone = {
        items = { 279960, 279948, 279952 },
        campSpells = set({ 1255256, 1307254, 1307264, 1307386 }),
        campNames = { "자철석", "lodestone", "바위 정원", "타오르는 주조소" },
        classSpells = set({ 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 }),
        classKo = "힘의 축복", classEn = "Blessing of Might",
    },
    manawell = {
        items = { 279956, 279970, 279990 },
        campSpells = set({ 1255259, 1307259, 1307242, 1307172 }),
        campNames = { "마나 우물", "mana well", "발효조", "연금술 실험실" },
        classSpells = set({ 19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918 }),
        classKo = "지혜의 축복", classEn = "Blessing of Wisdom",
    },
    grindstone = {
        items = { 279944, 279955, 279988 },
        campSpells = set({ 1255257, 1307392, 1307261, 1307175 }),
        campNames = { "연마 바퀴", "grindstone", "대가의 가열로", "모루" },
        classSpells = set({ 8076, 8162, 8163, 10441, 25362 }),
        classKo = "대지력 토템", classEn = "Strength of Earth Totem",
    },
}
D.CAMP_ITEM_FAMILY = {}
for famKey, meta in pairs(D.CAMP_BUFF_FAMILIES) do
    for _, itemID in ipairs(meta.items) do
        D.CAMP_ITEM_FAMILY[itemID] = famKey
    end
end

D.WEAPON_BUFF_ITEMS = set({

    6947, 6949, 6950, 8926, 8927, 8928,
    2892, 2893, 8984, 8985, 20844,
    3775, 3776,
    5237, 6951, 9186,
    10918, 10920, 10921, 10922,

    2862, 2863, 2871, 7964, 12404, 18262, 23122,
    3239, 3240, 3241, 7965, 12643,

    3824, 3829, 20744, 20745, 20746, 20747, 20748, 20749, 20750, 23123,

    6529, 6530, 6532, 6533, 6811, 7307, 268880, 291005,

    287978, 287979, 287980,

    274947, 275067, 277485, 277486, 277487, 277488, 277489, 277494, 277495, 277496,
    277497, 277498, 277500, 277501, 277502, 277503,

    1254, 13699, 13700, 13701,
    5522, 13602, 13603,
})
for id in pairs(D.WEAPON_BUFF_ITEMS) do D.ITEM_CATEGORY[id] = "weaponbuff" end

put({

    5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013,

    5232, 16892, 16893, 16895, 16896,

    5514, 5513, 8007, 8008,

    7676, 12662, 20520, 11951, 11952,
}, "potion")

D.CLASS_REAGENTS = {
    DRUID   = { [17034] = 2, [17035] = 2, [17036] = 2, [17037] = 2, [17038] = 2, [22147] = 2,
                [17021] = 5, [17026] = 5, [22148] = 5 },
    HUNTER  = {},
    MAGE    = { [17020] = 5, [17031] = 5, [17032] = 5, [17056] = 5 },
    PALADIN = { [21177] = 20, [17033] = 2 },
    PRIEST  = { [17028] = 5, [17029] = 5, [17056] = 5 },
    ROGUE   = { [5140] = 5, [5530] = 5 },

    SHAMAN  = { [17030] = 2, [17057] = 5, [17058] = 5, [5175] = false, [5176] = false, [5177] = false, [5178] = false },
    WARLOCK = { [6265] = 3, [5565] = 1, [16583] = 1 },
    WARRIOR = {},
}

D.AMMO_CLASSES = { HUNTER = true, WARRIOR = true, ROGUE = true }
D.AMMO_LOW = 200

D.REAGENT_ECONOMY_SPELL = 1225503
D.VENDOR_REAGENTS = set({ 17020, 17021, 17026, 17028, 17029, 21177 })

D.USE_SPELL_CATEGORY = { [1248377] = "food" }

D.CLASS_CONSUMABLE, D.CLASS_PROJECTILE, D.CLASS_TRADEGOODS = 0, 6, 7
D.CLASS_RECIPE, D.CLASS_QUEST, D.CLASS_MISC = 9, 12, 15
D.CONSUMABLE_SUBCLASS = { [1] = "potion", [2] = "elixir", [3] = "elixir", [4] = "elixir", [5] = "food",
    [6] = "weaponbuff", [7] = "bandage" }
D.TRADEGOODS_EXPLOSIVES, D.TRADEGOODS_DEVICES = 2, 3
D.MISC_MOUNT = 5
D.BIND_QUEST = 4

D.LOW_STOCK_CATEGORIES = { potion = 5, elixir = 5, weaponbuff = 5, food = 5, bandage = 5 }
