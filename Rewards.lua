local addonName, ns = ...

-- The reward helper. When a quest offers a choice of rewards, SwiftQuest
-- still never picks one, but it marks them on the reward window, with a
-- small badge on the item's icon (a green arrow for an upgrade, a gold coin for
-- the one that sells for the most) and the words in the item's tooltip:
--  * "Upgrade?" on gear you can wear with a higher item level than what
--    you have on in that slot (or for an empty slot);
--  * "Sells for most" on the one that sells for the most: at a vendor, or at
--    the auction house after its cut when JunkMate knows an auction price.
-- One line in chat says the same, with the numbers.
--
-- An upgrade is judged on what the item does for the character being
-- played, the same way for every class: its armor, stats and weapon damage,
-- weighted by the stats that character's own gear shows it uses (the class
-- is only a first guess for one in starting gear), against what's worn
-- there. Only when the game gives no stats does item level decide. Still a
-- question mark: talents and specs can change what's best.

-- Where each kind of gear is worn: the inventory slots it could replace.
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 },
    INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
    INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
local AH_CUT = 0.05

local badges = {}        -- reward button -> { up = Texture, coin = Texture }
-- The game's own green arrow, the same one JunkMate puts on upgrades in the bags.
local ARROW = "|A:bags-greenarrow:16:15|a"
local marks = {}         -- reward index -> its words ("Upgrade? Sells for most"), for the tooltip

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

local function ItemInfo(link)
    if not (C_Item and C_Item.GetItemInfo and link) then return nil end
    local info = { pcall(C_Item.GetItemInfo, link) }
    if not info[1] or not Usable(info[2]) then return nil end
    -- name, link, quality, item level, required level, type, subtype, stack, equip slot, icon, sell price
    return { name = info[2], level = info[5], equipLoc = info[10], sell = info[12] }
end

local function Money(copper)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        local ok, text = pcall(C_CurrencyInfo.GetCoinTextureString, math.floor(copper + 0.5))
        if ok and Usable(text) and type(text) == "string" then return text end
    end
    copper = math.floor(copper + 0.5)
    local gold, silver, rest = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. "g" end
    if silver > 0 then parts[#parts + 1] = silver .. "s" end
    if rest > 0 or #parts == 0 then parts[#parts + 1] = rest .. "c" end
    return table.concat(parts, " ")
end

-- This realm's name, worked out the same way in all the author's addons
-- (AltGlance's way, which holds up on Forever): the game's GetRealmName,
-- or, when Forever gives an empty one, the name last seen for this server
-- (the number in the character's GUID), from `memory`, JunkMate's or
-- AltGlance's records; "Realm <number>" if none has seen it yet.
local function RealmName(memory)
    local guid = UnitGUID and UnitGUID("player")
    local server = type(guid) == "string" and guid:match("^Player%-(%d+)%-") or nil
    local ok, name = pcall(GetRealmName or function() end)
    if ok and type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name)) then
        if server and type(memory) == "table" then memory[server] = name end
        return name
    end
    if not server then return "?" end
    if type(memory) == "table" and memory[server] then return memory[server] end
    local junk = type(JunkMateDB) == "table" and type(JunkMateDB.realmNames) == "table" and JunkMateDB.realmNames[server]
    if type(junk) == "string" then return junk end
    local alts = type(AltGlanceDB) == "table" and type(AltGlanceDB.chars) == "table" and AltGlanceDB.chars or {}
    for key, record in pairs(alts) do
        if type(key) == "string" and key:match("^Player%-(%d+)%-") == server and type(record) == "table"
                and type(record.realm) == "string" and record.realm ~= "" then
            return record.realm
        end
    end
    return "Realm " .. server
end

-- JunkMate's auction price for an item on this realm and faction, if it has one.
local function AuctionPrice(itemID)
    if type(JunkMateDB) ~= "table" or type(JunkMateDB.auction) ~= "table" or not itemID then return nil end
    local realm = RealmName(nil)
    local faction = UnitFactionGroup and UnitFactionGroup("player") or "?"
    local store = JunkMateDB.auction[tostring(realm) .. "-" .. tostring(faction)]
    local price = type(store) == "table" and type(store.prices) == "table" and store.prices[itemID]
    return type(price) == "number" and price > 0 and price or nil
end

-- What each stat is worth to the character being played. Worked out the
-- same way for every class: from the gear it has on (a character wearing
-- Strength wants Strength, one wearing Intellect wants Intellect, whatever
-- its class or spec), with the class only as a starting guess for a
-- character still in starting gear. Stamina is worth the same to everyone.
local MAIN = { "STRENGTH", "AGILITY", "INTELLECT" }
local STAT_ORDER = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT" }
local STAT_WORDS = { STRENGTH = "Strength", AGILITY = "Agility", STAMINA = "Stamina", INTELLECT = "Intellect", SPIRIT = "Spirit" }
local CLASS_GUESS = {      -- main stat(s) a class usually wants, before its gear says
    WARRIOR = { STRENGTH = 1, AGILITY = 0.5 }, DEATHKNIGHT = { STRENGTH = 1 },
    PALADIN = { STRENGTH = 1, INTELLECT = 0.5 }, ROGUE = { AGILITY = 1, STRENGTH = 0.3 },
    HUNTER = { AGILITY = 1, INTELLECT = 0.3 }, MONK = { AGILITY = 1, INTELLECT = 0.5 },
    DEMONHUNTER = { AGILITY = 1 }, EVOKER = { INTELLECT = 1 },
    SHAMAN = { INTELLECT = 0.8, AGILITY = 0.8, STRENGTH = 0.5 },
    DRUID = { INTELLECT = 0.8, AGILITY = 0.8, STRENGTH = 0.5 },
    MAGE = { INTELLECT = 1 }, PRIEST = { INTELLECT = 1 }, WARLOCK = { INTELLECT = 1 },
}
-- Each class's talent trees, in the game's order: the main stat each wants,
-- and whether it tanks or heals (a tank values Stamina and armor more, a
-- healer Spirit). Names are matched first, the position if they don't.
local TREES = {
    WARRIOR = { { "Arms", { STRENGTH = 1 } }, { "Fury", { STRENGTH = 1 } }, { "Protection", { STRENGTH = 1 }, "TANK" } },
    PALADIN = { { "Holy", { INTELLECT = 1 }, "HEALER" }, { "Protection", { STRENGTH = 1 }, "TANK" }, { "Retribution", { STRENGTH = 1 } } },
    HUNTER = { { "Beast Mastery", { AGILITY = 1 } }, { "Marksmanship", { AGILITY = 1 } }, { "Survival", { AGILITY = 1 } } },
    ROGUE = { { "Assassination", { AGILITY = 1 } }, { "Combat", { AGILITY = 1 } }, { "Subtlety", { AGILITY = 1 } } },
    PRIEST = { { "Discipline", { INTELLECT = 1 }, "HEALER" }, { "Holy", { INTELLECT = 1 }, "HEALER" }, { "Shadow", { INTELLECT = 1 } } },
    SHAMAN = { { "Elemental", { INTELLECT = 1 } }, { "Enhancement", { AGILITY = 1, STRENGTH = 0.6 } }, { "Restoration", { INTELLECT = 1 }, "HEALER" } },
    MAGE = { { "Arcane", { INTELLECT = 1 } }, { "Fire", { INTELLECT = 1 } }, { "Frost", { INTELLECT = 1 } } },
    WARLOCK = { { "Affliction", { INTELLECT = 1 } }, { "Demonology", { INTELLECT = 1 } }, { "Destruction", { INTELLECT = 1 } } },
    DRUID = { { "Balance", { INTELLECT = 1 } }, { "Feral Combat", { AGILITY = 1, STRENGTH = 0.6 } }, { "Restoration", { INTELLECT = 1 }, "HEALER" } },
}
local PRIMARY = { [1] = "STRENGTH", [2] = "AGILITY", [4] = "INTELLECT" }   -- the game's primary-stat numbers

-- Talent points in each tree, from the trait system, the way Forever's own
-- talent frame reads them (the same way MacroKit does); then the classic
-- talent functions for clients that still have them.
local function TalentPoints()
    if C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo
            and C_Traits.GetGroupDisplayInfoByTreeID and C_Traits.GetGroupCurrencyInfo then
        local ok, points, names = pcall(function()
            local configID = C_ClassTalents.GetActiveConfigID()
            if not configID and C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup
                and C_SpecializationInfo.GetActiveSpecGroup then
                configID = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup())
            end
            if not configID then return nil end
            local config = C_Traits.GetConfigInfo(configID)
            local treeID = config and config.treeIDs and config.treeIDs[1]
            if not treeID then return nil end
            local displays = C_Traits.GetGroupDisplayInfoByTreeID(treeID)
            if type(displays) ~= "table" or #displays == 0 then return nil end
            local ids = {}
            for _, display in ipairs(displays) do ids[#ids + 1] = display.groupID end
            local infos = C_Traits.GetGroupCurrencyInfo(configID, ids) or {}
            local spent, labels = {}, {}
            for index, display in ipairs(displays) do
                spent[index], labels[index] = 0, display.displayName
                for _, info in ipairs(infos) do
                    if info.traitNodeGroupID == display.groupID and info.currencyInfos and info.currencyInfos[1] then
                        spent[index] = tonumber(info.currencyInfos[1].spent) or 0
                    end
                end
            end
            return spent, labels
        end)
        if ok and points then return points, names end
    end
    if type(GetNumTalentTabs) ~= "function" or type(GetTalentTabInfo) ~= "function" then return nil end
    local ok, count = pcall(GetNumTalentTabs)
    if not ok or type(count) ~= "number" or count < 1 then return nil end
    local points, names = {}, {}
    for tab = 1, count do
        local ok2, a, b, c, d, e = pcall(GetTalentTabInfo, tab)
        if not ok2 then return nil end
        local spent, name
        if type(a) == "number" then spent, name = e, b else spent, name = c, a end
        points[tab] = type(spent) == "number" and spent or 0
        names[tab] = type(name) == "string" and name or nil
    end
    return points, names
end

-- The spec being played: { name, main = { STAT = n }, role, how }, or nil
-- before there is one (no talents yet). A specialization the game reports
-- comes first (with its own primary stat and role); then the talent tree
-- with the most points.
function ns.PlayedSpec()
    if type(GetSpecialization) == "function" and type(GetSpecializationInfo) == "function" then
        local ok, index = pcall(GetSpecialization)
        if ok and type(index) == "number" and index > 0 then
            local ok2, _, name, _, _, role, primary = pcall(GetSpecializationInfo, index)
            if ok2 and PRIMARY[primary] then
                return { name = name, main = { [PRIMARY[primary]] = 1 }, role = role, how = "spec" }
            end
        end
    end
    local _, class = (UnitClass or function() end)("player")
    local trees = TREES[class]
    local points, names = TalentPoints()
    if not (trees and points) then return nil end
    local best, most, tied = nil, 0, false
    for tab, spent in ipairs(points) do
        if spent > most then best, most, tied = tab, spent, false
        elseif spent == most and spent > 0 then tied = true end
    end
    if not best or tied then return nil end
    local name = names and names[best]
    local tree
    if type(name) == "string" then
        for _, candidate in ipairs(trees) do
            if candidate[1]:lower() == name:lower() then tree = candidate end
        end
    end
    tree = tree or trees[best]
    if not tree then return nil end
    return { name = tree[1], main = tree[2], role = tree[3], how = "talents", points = most }
end

local ARMOR_WEIGHT = 0.1     -- ten armor is worth about one main stat
local STAMINA_WEIGHT = 0.6
local OTHER_WEIGHT = 0.3     -- hit, crit, resistances...: a little for everyone
local LEARN_FROM = 4         -- main-stat points worn before the gear outweighs the class guess
local WORN_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }

-- An item's tooltip as the game builds it (C_TooltipInfo), or nil. Building
-- one is the costly part of judging an item, so while one item is being
-- judged (`held`, set by ns.IsUpgrade) its tooltip is built once and shared
-- by the wearable check and the armor read.
local held      -- { link = link, data = tooltip or false } for the item being judged now
function ns.TooltipData(link)
    if held and held.link == link and held.data ~= nil then return held.data or nil end
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    data = ok and type(data) == "table" and data or nil
    if held and held.link == link then held.data = data or false end
    return data
end

-- An item's armor, stats and weapon damage, as
-- { armor = n, dps = n, STRENGTH = n, ..., other = n }; nil when the game
-- gives nothing to read.
function ns.ItemStats(link)
    local get = (C_Item and C_Item.GetItemStats) or GetItemStats
    if not (get and link) then return nil end
    local ok, raw = pcall(get, link)
    if not ok or type(raw) ~= "table" then return nil end
    local stats, any = { armor = 0, dps = 0, other = 0 }, false
    for key, amount in pairs(raw) do
        amount = Usable(amount) and tonumber(amount)
        if type(key) == "string" and amount then
            any = true
            local stat = key:match("^ITEM_MOD_(%u+)_SHORT$")
            if key:find("^RESISTANCE0_NAME") or key == "ITEM_MOD_ARMOR_SHORT" then
                stats.armor = stats.armor + amount
            elseif key:find("DAMAGE_PER_SECOND") then
                stats.dps = stats.dps + amount
            elseif stat and STAT_WORDS[stat] then
                stats[stat] = (stats[stat] or 0) + amount
            else
                stats.other = stats.other + amount
            end
        end
    end
    -- Some clients leave armor out of the stats: read it from the tooltip.
    if stats.armor == 0 then
        local data = ns.TooltipData(link)
        for _, line in ipairs(data and data.lines or {}) do
            local text = type(line) == "table" and Usable(line.leftText) and line.leftText
            local armor = type(text) == "string" and tonumber(text:match("^(%d+) Armor$"))
            if armor then stats.armor, any = armor, true; break end
        end
    end
    return any and stats or { armor = 0, dps = 0, other = 0 }
end

-- The worn gear, read once and kept per slot: { link, name, level, equipLoc,
-- stats }. Every reward or bag item is weighed against what's worn (and the
-- stat weights read all 17 slots), and reading an item's stats can mean
-- building its tooltip; without this, each item judged cost 4-6 tooltips.
-- A slot's entry is used only while the same item is in it, and the whole
-- lot goes when the game says the gear changed (PLAYER_EQUIPMENT_CHANGED).
-- Items the game hasn't loaded yet aren't kept, so they're read again.
local wornCache = {}     -- slot -> { link = link, item = { ... } }
function ns.ForgetWorn() wornCache = {} end

local function WornItem(slot)
    local ok, link = pcall(GetInventoryItemLink, "player", slot)
    if not ok or not Usable(link) or not link then return nil end
    local kept = wornCache[slot]
    if kept and kept.link == link then return kept.item end
    local info = ItemInfo(link)
    local item = { link = link, name = info and info.name, level = info and tonumber(info.level),
        equipLoc = info and info.equipLoc, stats = ns.ItemStats(link), loading = not info or nil }
    if info and item.stats then wornCache[slot] = { link = link, item = item } end
    return item
end

-- The weights for the character being played: { STRENGTH = n, ..., physical = bool, from = "gear"|"class"|"both"|"none" }.
function ns.StatWeights()
    local worn, total = { STRENGTH = 0, AGILITY = 0, INTELLECT = 0 }, 0
    for _, slot in ipairs(WORN_SLOTS) do
        local item = WornItem(slot)
        local stats = item and item.stats
        if stats then
            for _, stat in ipairs(MAIN) do
                worn[stat] = worn[stat] + (stats[stat] or 0)
                total = total + (stats[stat] or 0)
            end
        end
    end
    local _, class = (UnitClass or function() end)("player")
    local spec = ns.PlayedSpec()
    local guess = spec and spec.main or CLASS_GUESS[class]
    local learned
    if total > 0 then
        local top = math.max(worn.STRENGTH, worn.AGILITY, worn.INTELLECT)
        learned = {}
        for _, stat in ipairs(MAIN) do learned[stat] = worn[stat] / top end
    end
    -- How far to trust the gear over the class guess: fully once it shows a
    -- few main-stat points, fully too when there's no guess (an unknown class).
    -- With a spec chosen, the talents lead and the gear only leans (up to
    -- 40%): what's worn may be from before the spec.
    local trust = learned and (guess and math.min(1, total / LEARN_FROM) or 1) or 0
    if spec then trust = math.min(trust, 0.4) end
    local weights = { STAMINA = STAMINA_WEIGHT }
    for _, stat in ipairs(MAIN) do
        local fromGuess = guess and (guess[stat] or 0) or 0.5
        weights[stat] = (1 - trust) * fromGuess + trust * (learned and learned[stat] or 0)
    end
    weights.SPIRIT = (spec and spec.role == "HEALER" and 0.8 or 0.6) * weights.INTELLECT   -- spirit goes with mana
    weights.armor = ARMOR_WEIGHT
    if spec and spec.role == "TANK" then
        weights.STAMINA, weights.armor = 1, ARMOR_WEIGHT * 2
    end
    weights.physical = math.max(weights.STRENGTH, weights.AGILITY) >= weights.INTELLECT
    weights.spec = spec
    weights.from = spec and "spec" or trust >= 1 and "gear" or trust > 0 and "both" or guess and "class" or "none"
    return weights
end

-- How much an item is worth to this character. `slot` picks how much weapon
-- damage counts: a lot for a fighter's weapons, a fair amount for anyone's
-- ranged slot (a wand for a caster), a little for a caster's melee weapon.
function ns.StatScore(stats, weights, equipLoc)
    if not stats then return nil end
    weights = weights or ns.StatWeights()
    local score = (stats.armor or 0) * (weights.armor or ARMOR_WEIGHT) + (stats.other or 0) * OTHER_WEIGHT
    for _, stat in ipairs(STAT_ORDER) do score = score + (stats[stat] or 0) * (weights[stat] or 0) end
    local ranged = equipLoc == "INVTYPE_RANGED" or equipLoc == "INVTYPE_RANGEDRIGHT" or equipLoc == "INVTYPE_THROWN"
    local dpsWeight = ranged and (weights.physical and 1.5 or 1) or (weights.physical and 2 or 0.2)
    return score + (stats.dps or 0) * dpsWeight
end

local function Sum(a, b)
    local total = {}
    for _, item in ipairs({ a, b }) do
        for key, amount in pairs(item or {}) do total[key] = (total[key] or 0) + amount end
    end
    return total
end

-- The difference in plain words: "+12 armor, +2 Strength, -1 Spirit".
local function Difference(new, old)
    old = old or {}
    local parts = {}
    local dps = (new.dps or 0) - (old.dps or 0)
    if math.abs(dps) >= 0.05 then parts[#parts + 1] = ("%+.1f damage per second"):format(dps) end
    local armor = (new.armor or 0) - (old.armor or 0)
    if armor ~= 0 then parts[#parts + 1] = ("%+d armor"):format(armor) end
    for _, stat in ipairs(STAT_ORDER) do
        local change = (new[stat] or 0) - (old[stat] or 0)
        if change ~= 0 then parts[#parts + 1] = ("%+d %s"):format(change, STAT_WORDS[stat]) end
    end
    return table.concat(parts, ", ")
end

-- Protection keeps its shield: a two-hander, or anything else that takes the
-- shield's place, is no upgrade however its stats add up.
local TAKES_SHIELD = { INVTYPE_2HWEAPON = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_HOLDABLE = true }
local function KeepsShield()
    local spec = ns.PlayedSpec()
    return spec ~= nil and spec.name == "Protection"
end

-- What a piece of gear would replace, as { name, level, stats }, or
-- "empty" when that place is free, or "loading" while the game is still
-- loading what's worn there (just after login). Rings and trinkets: the weaker of the
-- two. A two-hander replaces both hands. A one-hander goes against the off
-- hand too only for a character that can wear two, and against a two-hander
-- when one is worn.
local function Worn(equipLoc, weights)
    local slots = SLOTS[equipLoc]
    if not slots then return nil end
    local main = WornItem(16)
    if equipLoc == "INVTYPE_2HWEAPON" then
        local off = WornItem(17)
        if not main and not off then return "empty" end
        if (main and main.loading) or (off and off.loading) then return "loading" end
        local name = main and main.name or off.name
        if main and off then name = main.name .. " and " .. off.name end
        return { name = name, level = main and main.level or off.level,
            stats = (main or off).stats and Sum(main and main.stats, off and off.stats) or nil }
    end
    if main and main.loading and (slots[1] == 16 or slots[1] == 17) then return "loading" end
    if main and main.equipLoc == "INVTYPE_2HWEAPON" and (slots[1] == 16 or slots[1] == 17) then return main end
    if equipLoc == "INVTYPE_WEAPON" then
        local canTwo = CanDualWield and select(2, pcall(CanDualWield)) == true
        if not canTwo or KeepsShield() then slots = { 16 } end
    end
    local weakest, weakestScore
    for _, slot in ipairs(slots) do
        local worn = WornItem(slot)
        if not worn then return "empty" end
        if worn.loading then return "loading" end
        local score = ns.StatScore(worn.stats, weights, equipLoc) or worn.level or 0
        if not weakest or score < weakestScore then weakest, weakestScore = worn, score end
    end
    return weakest
end

-- Is `link` (item level `level`) an upgrade over what's worn? Returns the
-- verdict, the reason in words, and whether the place was empty; nil while
-- the game is still loading what's worn there.
function ns.JudgeUpgrade(link, level, equipLoc, weights)
    if TAKES_SHIELD[equipLoc] and KeepsShield() then return false, "no shield with it, and Protection uses one" end
    weights = weights or ns.StatWeights()
    local worn = Worn(equipLoc, weights)
    if not worn then return false end
    if worn == "loading" then return nil end
    local stats = ns.ItemStats(link)
    if worn == "empty" then
        local what = stats and Difference(stats) or ""
        return true, "nothing worn there" .. (what ~= "" and (": " .. what) or ""), true
    end
    local score = ns.StatScore(stats, weights, equipLoc)
    local wornScore = ns.StatScore(worn.stats, weights, equipLoc)
    if score and wornScore and (score > 0 or wornScore > 0) then
        local what = Difference(stats, worn.stats)
        if score > wornScore + 0.05 then
            return true, ("over your %s: %s"):format(worn.name or "item", what ~= "" and what or "better stats")
        end
        return false, ("not better than your %s%s"):format(worn.name or "item", what ~= "" and (" (" .. what .. ")") or "")
    end
    -- No stats from the game for either: item level is all there is.
    if level and worn.level and level > worn.level then
        return true, ("item level %d, you wear %d"):format(level, worn.level)
    end
    return false
end

-- "Rewards for your Protection Warrior: " (or just the class before a spec).
function ns.JudgedFor()
    local className = UnitClass and UnitClass("player")
    local spec = ns.PlayedSpec()
    if type(className) ~= "string" or not Usable(className) then return "Rewards: " end
    return "Rewards for your " .. (spec and spec.name and (spec.name .. " ") or "") .. className .. ": "
end

----------------------------------------------------------------------------
-- Any item, not just quest rewards: the same judgement for the bags and
-- bank (JunkMate draws a + on those slots) and for item tooltips.
----------------------------------------------------------------------------

-- Whether this character can wear the item now: the game colours a line of
-- its tooltip red for the wrong armor or weapon type, class or level.
local function Wearable(link)
    if C_Item and C_Item.IsEquippableItem then
        local ok, yes = pcall(C_Item.IsEquippableItem, link)
        if ok and yes == false then return false end
    end
    local data = ns.TooltipData(link)
    if not data then return true end
    local function Red(color)
        return type(color) == "table" and type(color.r) == "number" and color.r > 0.9 and (color.g or 1) < 0.25 and (color.b or 1) < 0.25
    end
    for _, line in ipairs(data.lines or {}) do
        if type(line) == "table" and (Red(line.leftColor) or Red(line.rightColor)) then return false end
    end
    return true
end

local verdicts, weightsNow = {}, nil     -- link -> { upgrade, why }; cleared when gear or talents change
function ns.ForgetVerdicts() verdicts, weightsNow = {}, nil; ns.ForgetWorn() end

-- What's worn and the level, as one string: the verdicts hold while it
-- stays the same.
local function WornNow()
    local parts = { UnitLevel and tostring(UnitLevel("player")) or "" }
    if GetInventoryItemLink then
        for slot = 1, 19 do
            local link = GetInventoryItemLink("player", slot)
            parts[#parts + 1] = Usable(link) and tostring(link) or ""
        end
    end
    return table.concat(parts, "|")
end

-- Gear may have changed (an event said so): looked at on the next question,
-- so a burst of events (a whole set swapped, a loading screen) costs one
-- look, and the verdicts go only if what's worn really changed. Every
-- verdict being worked out again at once is a stall JunkMate's bag marks
-- would feel.
local maybeChanged, wornWhenJudged = false, nil
local function KeepOnlyNonGear()
    local kept = {}
    for link, verdict in pairs(verdicts) do
        if verdict[1] == nil then kept[link] = verdict end
    end
    verdicts, weightsNow = kept, nil
end
local function CheckWorn()
    if not maybeChanged then return end
    maybeChanged = false
    local worn = WornNow()
    if worn ~= wornWhenJudged then
        wornWhenJudged = worn
        KeepOnlyNonGear()
    end
end

-- Is this item an upgrade for the character being played? Returns
-- upgrade (true/false; nil for something that isn't gear) and why.
function ns.IsUpgrade(link)
    if type(link) ~= "string" or not Usable(link) then return nil end
    CheckWorn()
    local known = verdicts[link]
    if known then return known[1], known[2] end
    local info = ItemInfo(link)
    if not info then return nil end                       -- not loaded yet: asked again later
    if not SLOTS[info.equipLoc] then verdicts[link] = { nil }; return nil end
    local upgrade, why, loading = false, nil, false
    -- One tooltip for this item, shared by Wearable and its armor read.
    held = { link = link }
    local ok, err = pcall(function()
        if Wearable(link) then
            weightsNow = weightsNow or ns.StatWeights()
            upgrade, why = ns.JudgeUpgrade(link, tonumber(info.level), info.equipLoc, weightsNow)
            loading = upgrade == nil
            upgrade = upgrade and true or false
        end
    end)
    held = nil
    if not ok then error(err, 0) end
    -- What's worn isn't loaded yet: nothing is kept, so it's asked again.
    if loading then weightsNow = nil; return nil end
    verdicts[link] = { upgrade, why }
    return upgrade, why
end

-- For other addons (JunkMate's bag and bank marks): upgrade, why.
function SwiftQuest_IsUpgrade(link)
    local ok, upgrade, why = pcall(ns.IsUpgrade, link)
    if ok then return upgrade, why end
end

do
    local watch = CreateFrame("Frame")
    for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "TRAIT_CONFIG_UPDATED",
            "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_ENTERING_WORLD" }) do
        pcall(watch.RegisterEvent, watch, event)
    end
    watch:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LEVEL_UP" then
            if event == "PLAYER_EQUIPMENT_CHANGED" then ns.ForgetWorn() end
            maybeChanged = true
        else
            -- Talents change which stats count: judge gear again (rare).
            KeepOnlyNonGear()
        end
    end)
end

-- Whether the tooltip already has a line containing this text: a quest
-- reward's tooltip gets both the item hook and the reward hook, so each
-- line is added once only.
local function HasLine(tooltip, text)
    local name = tooltip and tooltip.GetName and tooltip:GetName()
    local count = tooltip and tooltip.NumLines and tooltip:NumLines()
    if not (name and type(count) == "number") then return false end
    for i = 1, count do
        local line = _G[name .. "TextLeft" .. i]
        local ok, shown = pcall(function() return line and line:GetText() end)
        if ok and type(shown) == "string" and shown:find(text, 1, true) then return true end
    end
    return false
end
ns.TooltipHasLine = HasLine

-- The verdict on item tooltips: a green arrow and "Upgrade? over your Flimsy Chain Bracers: +14 armor".
local function AddUpgradeLine(tooltip)
    if not (ns.db and ns.db.rewardHelper and ns.db.upgradeTooltip ~= false) then return end
    if not (tooltip and tooltip.GetItem) then return end
    local _, link = tooltip:GetItem()
    -- AuctionMate's window says it itself ("For you: Better").
    if type(AuctionMate_SaysForYou) == "function" then
        local ok, said = pcall(AuctionMate_SaysForYou, tooltip, link)
        if ok and said then return end
    end
    local upgrade, why = ns.IsUpgrade(link)
    if upgrade and not HasLine(tooltip, "Upgrade?") then
        tooltip:AddLine(ARROW .. " |cff50d050Upgrade?|r " .. (why or ""), 1, 1, 1, true)
    end
end
ns.AddUpgradeLine = AddUpgradeLine
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
        and Enum.TooltipDataType.Item then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
        if tooltip == GameTooltip then ns.Try("UpgradeTooltip", AddUpgradeLine, tooltip) end
    end)
end

-- Every choice weighed: { index, name, count, value, upgrade, why }.
-- Returns nil while the game hasn't loaded an item's details yet.
function ns.WeighRewards()
    local count = GetNumQuestChoices and GetNumQuestChoices() or 0
    if not Usable(count) or count < 2 then return {} end
    local list, weights = {}, nil
    for index = 1, count do
        local okLink, link = pcall(GetQuestItemLink, "choice", index)
        link = okLink and Usable(link) and link or nil
        local okInfo, name, _, amount, _, usable = pcall(GetQuestItemInfo, "choice", index)
        local info = link and ItemInfo(link)
        if not info then return nil end
        local itemID = tonumber(link:match("item:(%d+)"))
        amount = (okInfo and Usable(amount) and tonumber(amount)) or 1
        local each = tonumber(info.sell) or 0
        local auction = AuctionPrice(itemID)
        if auction and auction * (1 - AH_CUT) > each then each = auction * (1 - AH_CUT) end
        local choice = { index = index, name = (okInfo and Usable(name) and name) or info.name, count = amount,
            value = each * amount, fromAuction = auction ~= nil and auction * (1 - AH_CUT) >= (tonumber(info.sell) or 0) }
        if usable ~= false and SLOTS[info.equipLoc] then
            weights = weights or ns.StatWeights()
            local upgrade, why, empty = ns.JudgeUpgrade(link, tonumber(info.level), info.equipLoc, weights)
            if upgrade == nil then return nil end
            choice.upgrade, choice.why, choice.empty = upgrade, why, empty
        end
        list[#list + 1] = choice
    end
    return list
end

local function RewardButton(index)
    local frame = QuestInfoRewardsFrame
    if frame and frame.RewardButtons and frame.RewardButtons[index] then return frame.RewardButtons[index] end
    return _G["QuestInfoRewardsFrameQuestInfoItem" .. index] or _G["QuestInfoItem" .. index]
end

-- The item's icon on a reward button (the badges sit on it, clear of the
-- item's name, which can take two lines on a narrow button).
local function IconOf(button)
    local name = button.GetName and button:GetName()
    for _, icon in ipairs({ rawget(button, "Icon"), rawget(button, "icon"), name and _G[name .. "IconTexture"] }) do
        if type(icon) == "table" then return icon end
    end
    return button
end

local function Badges(button)
    local badge = badges[button]
    if badge then return badge end
    local icon = IconOf(button)
    badge = {}
    badge.up = button:CreateTexture(nil, "OVERLAY")
    badge.up:SetAtlas("bags-greenarrow")
    badge.up:SetSize(18, 20)
    badge.up:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 0)
    badge.up:Hide()
    badge.coin = button:CreateTexture(nil, "OVERLAY")
    badge.coin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
    badge.coin:SetSize(14, 14)
    badge.coin:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
    badge.coin:Hide()
    badges[button] = badge
    return badge
end

-- For the tests: a reward button's arrow.
function ns.RewardArrow(button) return badges[button] and badges[button].up end

local function ClearTags()
    for _, badge in pairs(badges) do badge.up:Hide(); badge.coin:Hide() end
    for index in pairs(marks) do marks[index] = nil end
end

-- What SwiftQuest marked a reward with, in words ("" for nothing).
function ns.RewardMark(index) return marks[index] or "" end

-- The words go in the reward's tooltip, so a badge is never a puzzle.
local function AddMarkToTooltip(tooltip, kind, index)
    if kind ~= "choice" or not marks[index] then return end
    local choice = ns.lastRewards and ns.lastRewards[index]
    if choice and choice.upgrade and not HasLine(tooltip, "Upgrade?") then
        tooltip:AddLine(ARROW .. " |cff50d050Upgrade?|r " .. (choice.why or ""), 1, 1, 1, true)
    end
    if choice and choice.best and not HasLine(tooltip, "Sells for the most") then
        tooltip:AddLine("|cffffd100Sells for the most|r of these rewards, if you'd rather sell one: " .. (choice.sellText or ""), 1, 1, 1, true)
    end
    tooltip:Show()
end
if GameTooltip and type(GameTooltip.SetQuestItem) == "function" then
    hooksecurefunc(GameTooltip, "SetQuestItem", function(...) ns.Try("RewardTooltip", AddMarkToTooltip, ...) end)
end

-- Marks the choices on the reward window and says it in chat. Returns the
-- weighed list (for the tests), or nil when it has to wait for item details.
function ns.ShowRewardHelp()
    ClearTags()
    if not (ns.db and ns.db.rewardHelper) then return {} end
    local list = ns.WeighRewards()
    if not list or #list == 0 then return list end
    -- The one that sells for the most; none when they all fetch the same.
    local best, tie
    for _, choice in ipairs(list) do
        if choice.value > 0 then
            if not best or choice.value > best.value then best, tie = choice, false
            elseif choice.value == best.value then tie = true end
        end
    end
    if tie then best = nil end
    local function Price(choice)
        return choice.fromAuction and ("about " .. Money(choice.value) .. " at the auction house") or Money(choice.value)
    end
    local said = {}
    ns.lastRewards = {}
    for _, choice in ipairs(list) do
        choice.best = choice == best
        ns.lastRewards[choice.index] = choice
        local words = {}
        if choice.upgrade then
            words[#words + 1] = "|cff50d050Upgrade?|r"
            said[#said + 1] = ("%s looks like an upgrade (%s)"):format(choice.name, choice.why or "")
        end
        if choice == best then words[#words + 1] = "|cffffd100Sells for most|r" end
        if #words > 0 then marks[choice.index] = table.concat(words, " ") end
        local button = RewardButton(choice.index)
        if button and #words > 0 then
            local badge = Badges(button)
            if choice.upgrade then badge.up:Show() end
            if choice == best then badge.coin:Show() end
        end
    end
    local anyGear = false
    for _, choice in ipairs(list) do if choice.upgrade ~= nil then anyGear = true end end
    if #said == 0 and anyGear then said[1] = "none of them is an upgrade for you" end
    if best then
        local others = {}
        for _, choice in ipairs(list) do
            if choice ~= best then others[#others + 1] = choice.name .. " " .. Price(choice) end
        end
        best.sellText = Price(best) .. (#others > 0 and ("; " .. table.concat(others, ", ")) or "")
        if best.upgrade then
            said[#said + 1] = ("it also sells for the most (%s)"):format(best.sellText)
        else
            said[#said + 1] = ("if you'd rather sell one, %s sells for the most (%s)"):format(best.name, best.sellText)
        end
    end
    if #said > 0 then
        for index, sentence in ipairs(said) do said[index] = sentence:sub(1, 1):upper() .. sentence:sub(2) end
        ns.Print(ns.JudgedFor() .. table.concat(said, ". ") .. ". You choose. On the icons: " .. ARROW .. " upgrade, coin sells for most.")
    end
    return list
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "QUEST_COMPLETE", "QUEST_FINISHED", "GET_ITEM_INFO_RECEIVED" }) do
    pcall(events.RegisterEvent, events, event)
end
local waiting = false
events:SetScript("OnEvent", function(_, event)
    if event == "QUEST_FINISHED" then
        waiting = false
        ClearTags()
    elseif event == "QUEST_COMPLETE" or (event == "GET_ITEM_INFO_RECEIVED" and waiting) then
        local ok, result = ns.Try("ShowRewardHelp", ns.ShowRewardHelp)
        -- An item's details still loading: try again when the game has them.
        waiting = ok and result == nil
    end
end)
