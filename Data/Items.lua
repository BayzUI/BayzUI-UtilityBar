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

D.WEAPON_BUFF_ITEMS = set({

    6947, 6949, 6950, 8926, 8927, 8928,
    2892, 2893, 8984, 8985, 20844,
    3775, 3776,
    5237, 6951, 9186,
    10918, 10920, 10921, 10922,

    2862, 2863, 2871, 7964, 12404, 18262, 23122,
    3239, 3240, 3241, 7965, 12643,

    3824, 3829, 20744, 20745, 20746, 20747, 20748, 20749, 20750, 23123,

    6529, 6530, 6532, 6533, 6811, 7307,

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
