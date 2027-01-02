-- 0.5.0: the reward helper marks choices, and never picks one.

-- Three rewards to choose from: boots (an upgrade on the 9 worn), a ring
-- (worse than both worn), and a stack of potions that sells for the most.
local ITEMS = {
    [101] = { name = "Fine Leather Boots", level = 14, equipLoc = "INVTYPE_FEET", sell = 120 },
    [102] = { name = "Copper Ring", level = 5, equipLoc = "INVTYPE_FINGER", sell = 30 },
    [103] = { name = "Healing Potion", level = 10, equipLoc = "", sell = 100 },
    [201] = { name = "Worn Boots", level = 9, equipLoc = "INVTYPE_FEET", sell = 5 },
    [202] = { name = "Band", level = 8, equipLoc = "INVTYPE_FINGER", sell = 5 },
}
C_Item = { GetItemInfo = function(link)
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local item = ITEMS[id]
    if not item then return nil end
    return item.name, link, 2, item.level, 1, "Armor", "Leather", 1, item.equipLoc, "icon", item.sell
end }
local CHOICES = { { 101, 1 }, { 102, 1 }, { 103, 5 } }
GetNumQuestChoices = function() return #CHOICES end
GetQuestItemLink = function(kind, index) return kind == "choice" and CHOICES[index] and ("item:" .. CHOICES[index][1]) or nil end
GetQuestItemInfo = function(kind, index)
    local c = CHOICES[index]
    return ITEMS[c[1]].name, "icon", c[2], 2, true, c[1]
end
local WORN = { [8] = 201, [11] = 202, [12] = 202 }
GetInventoryItemLink = function(_, slot) return WORN[slot] and ("item:" .. WORN[slot]) or nil end
-- The reward window's buttons.
QuestInfoRewardsFrame = CreateFrame("Frame")
QuestInfoRewardsFrame.RewardButtons = { CreateFrame("Button"), CreateFrame("Button"), CreateFrame("Button") }
GetRealmName = function() return "Forever" end
UnitFactionGroup = function() return "Alliance" end
local CHOSEN = {}
IsShiftKeyDown = function() return false end
QuestFrame = CreateFrame("Frame")
GetQuestReward = function(index) CHOSEN[#CHOSEN + 1] = index end

local ns = LoadAddon(ADDON_DIR, "SwiftQuest")
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end
Fire("ADDON_LOADED", "SwiftQuest")
check(ns.db.rewardHelper, "the reward helper starts on")

local function Tag(index) return ns.RewardMark(index) end
-- The badges shown on a reward's icon: "arrow" and/or "coin".
local function Badges(index)
    local button = QuestInfoRewardsFrame.RewardButtons[index]
    local shown = {}
    for _, f in ipairs(Frames()) do
        if f.__shown and f.__point and f.__point[2] == button then
            shown[#shown + 1] = f == ns.RewardArrow(button) and "arrow" or "coin"
        end
    end
    table.sort(shown)
    return table.concat(shown, " ")
end

Fire("QUEST_COMPLETE")
check(#CHOSEN == 0, "it never picks a reward")
check(Tag(1):find("Upgrade?", 1, true) and not Tag(1):find("Sells for most", 1, true), "the boots are marked as a likely upgrade: " .. Tag(1))
check(Tag(2) == "", "the ring, worse than both worn, isn't marked")
check(Tag(3):find("Sells for most", 1, true), "the potions, 5 x 1s, are marked as selling for the most: " .. Tag(3))
check(Badges(1) == "arrow" and Badges(2) == "" and Badges(3) == "coin",
    "on the icons: an arrow on the upgrade, a coin on the one worth most, nothing on the ring: " .. Badges(1) .. "/" .. Badges(3))
local said = PRINTED[#PRINTED]
check(said:find("Fine Leather Boots looks like an upgrade (item level 14, you wear 9)", 1, true)
    and said:find("If you'd rather sell one, Healing Potion sells for the most (5s; Fine Leather Boots 1s 20c, Copper Ring 30c)", 1, true)
    and said:find("You choose. On the icons", 1, true), "and chat says why: " .. said)

-- An empty slot: anything wearable there is an upgrade.
WORN[8] = nil
local list = ns.WeighRewards()
check(list[1].upgrade and list[1].empty, "for an empty slot, the gear is an upgrade")
WORN[8] = 201

-- With JunkMate's auction prices, the auction house can make the ring worth most.
JunkMateDB = { auction = { ["Forever-Alliance"] = { prices = { [102] = 20000 } } } }
Fire("QUEST_COMPLETE")
check(Tag(2):find("Sells for most", 1, true) and PRINTED[#PRINTED]:find("about", 1, true) and PRINTED[#PRINTED]:find("at the auction house", 1, true),
    "JunkMate's auction price counts, after the auction house's cut: " .. PRINTED[#PRINTED])
JunkMateDB = nil

-- An item not loaded yet: it waits for the game, then marks.
local slow = ITEMS[103]
ITEMS[103] = nil
local before = #PRINTED
Fire("QUEST_COMPLETE")
check(#PRINTED == before, "with an item still loading, it waits")
ITEMS[103] = slow
Fire("GET_ITEM_INFO_RECEIVED")
check(#PRINTED == before + 1, "and marks the rewards once the game has it")

-- Closing the window clears the marks; one reward only isn't helped.
Fire("QUEST_FINISHED")
check(Tag(1) == "" and Tag(3) == "" and Badges(1) == "" and Badges(3) == "", "closing the window clears the marks")
CHOICES = { { 101, 1 } }
before = #PRINTED
Fire("QUEST_COMPLETE")
check(Tag(1) == "" and #CHOSEN <= 1, "a single reward isn't marked")

-- Off.
CHOICES = { { 101, 1 }, { 102, 1 }, { 103, 5 } }
SlashCmdList.SWIFTQUEST("rewards")
check(not ns.db.rewardHelper, "/swiftquest rewards turns it off")
before = #PRINTED
Fire("QUEST_COMPLETE")
check(Tag(1) == "", "and then nothing is marked")

-- 0.7.3: an upgrade is judged on armor and the class's stats, not item level alone.
do
    SwiftQuestDB.rewardHelper = true
    ns.db.rewardHelper = true
    UnitClass = function() return "Warrior", "WARRIOR" end
    -- The quest from the screenshot: leather gloves with Spirit and cloth
    -- bracers with Intellect, both a higher item level than the mail worn.
    local STATS = {
        [5606] = { RESISTANCE0_NAME = 9, ITEM_MOD_SPIRIT_SHORT = 1 },
        [6061] = { RESISTANCE0_NAME = 5, ITEM_MOD_INTELLECT_SHORT = 1 },
        [301] = { RESISTANCE0_NAME = 14 },                           -- worn mail gloves
        [302] = { RESISTANCE0_NAME = 4 },                            -- worn cloth wrist wraps
    }
    C_Item.GetItemStats = function(link) return STATS[tonumber(tostring(link):match("item:(%d+)"))] end
    ITEMS[5606] = { name = "Gardening Gloves", level = 9, equipLoc = "INVTYPE_HAND", sell = 40 }
    ITEMS[6061] = { name = "Graystone Bracers", level = 8, equipLoc = "INVTYPE_WRIST", sell = 30 }
    ITEMS[301] = { name = "Chainmail Gloves", level = 4, equipLoc = "INVTYPE_HAND", sell = 5 }
    ITEMS[302] = { name = "Wrist Wraps", level = 4, equipLoc = "INVTYPE_WRIST", sell = 5 }
    WORN[10], WORN[9] = 301, 302
    CHOICES = { { 5606, 1 }, { 6061, 1 } }
    local list = ns.WeighRewards()
    check(not list[1].upgrade and list[1].why:find("not better than your Chainmail Gloves", 1, true)
        and list[1].why:find("-5 armor", 1, true),
        "higher item level but less armor and only Spirit: not an upgrade for a warrior: " .. tostring(list[1].why))
    check(list[2].upgrade and list[2].why == "over your Wrist Wraps: +1 armor, +1 Intellect",
        "a little more armor is still an upgrade, and the tooltip says why: " .. tostring(list[2].why))
    -- A mage values the Intellect.
    UnitClass = function() return "Mage", "MAGE" end
    STATS[301] = { RESISTANCE0_NAME = 9 }
    list = ns.WeighRewards()
    check(list[1].upgrade and list[1].why:find("+1 Spirit", 1, true), "for a mage, the same armor plus Spirit is an upgrade")
    -- Nothing worn: an upgrade, with what it gives.
    WORN[10] = nil
    list = ns.WeighRewards()
    check(list[1].upgrade and list[1].empty and list[1].why == "nothing worn there: +9 armor, +1 Spirit", "an empty slot: " .. list[1].why)
    -- No stats from the game: item level decides, as before.
    C_Item.GetItemStats = nil
    WORN[10] = 301
    list = ns.WeighRewards()
    check(list[1].upgrade and list[1].why == "item level 9, you wear 4", "without stats, item level decides: " .. tostring(list[1].why))
    WORN[10], WORN[9] = nil, nil
end

-- Armor left out of the stats is read from the tooltip.
do
    C_Item.GetItemStats = function() return { ITEM_MOD_STRENGTH_SHORT = 1 } end
    C_TooltipInfo = { GetHyperlink = function() return { lines = { { leftText = "Gloves" }, { leftText = "23 Armor" } } } end }
    local stats = ns.ItemStats("item:5606")
    check(stats.armor == 23 and stats.STRENGTH == 1, "armor missing from the stats is read from the tooltip")
    C_Item.GetItemStats, C_TooltipInfo = nil, nil
end

-- 0.7.4: the same judging for every class, learned from the gear worn.
do
    ns.db.rewardHelper = true
    local STATS = {}
    C_Item.GetItemStats = function(link) return STATS[tonumber(tostring(link):match("item:(%d+)"))] end
    local function Item(id, name, equipLoc, stats, level)
        ITEMS[id] = { name = name, level = level or 10, equipLoc = equipLoc, sell = 10 }
        STATS[id] = stats
    end
    for slot in pairs(WORN) do WORN[slot] = nil end
    -- A class SwiftQuest has no guess for, wearing Intellect gear: Intellect is what it wants.
    UnitClass = function() return "Mystic", "MYSTIC" end
    Item(401, "Silk Hood", "INVTYPE_HEAD", { RESISTANCE0_NAME = 5, ITEM_MOD_INTELLECT_SHORT = 4 })
    Item(402, "Stitched Gloves", "INVTYPE_HAND", { RESISTANCE0_NAME = 4, ITEM_MOD_INTELLECT_SHORT = 1 })
    Item(403, "Brawler's Gloves", "INVTYPE_HAND", { RESISTANCE0_NAME = 6, ITEM_MOD_STRENGTH_SHORT = 3 })
    Item(404, "Sage's Gloves", "INVTYPE_HAND", { RESISTANCE0_NAME = 4, ITEM_MOD_INTELLECT_SHORT = 3 })
    WORN[1], WORN[10] = 401, 402
    local w = ns.StatWeights()
    check(w.from == "gear" and w.INTELLECT == 1 and w.STRENGTH == 0, "an unknown class's weights come from its gear: Intellect")
    CHOICES = { { 403, 1 }, { 404, 1 } }
    local list = ns.WeighRewards()
    check(not list[1].upgrade and list[2].upgrade, "so Strength gloves aren't an upgrade for it and Intellect ones are")
    -- A warrior that wears Intellect (a healer build) is judged by what it wears, not its class.
    UnitClass = function() return "Warrior", "WARRIOR" end
    list = ns.WeighRewards()
    check(not list[1].upgrade and list[2].upgrade, "a warrior dressed in Intellect is judged by its gear, not its class")
    -- In starting gear (no main stats worn), the class is the guess.
    Item(405, "Worn Hood", "INVTYPE_HEAD", { RESISTANCE0_NAME = 3 })
    Item(406, "Worn Gloves", "INVTYPE_HAND", { RESISTANCE0_NAME = 2 })
    WORN[1], WORN[10] = 405, 406
    check(ns.StatWeights().from == "class", "in starting gear, the class is the first guess")
    list = ns.WeighRewards()
    check(list[1].upgrade and list[1].why:find("+3 Strength", 1, true), "so a fresh warrior wants Strength: " .. list[1].why)
    -- Weapons: damage per second counts for a fighter.
    Item(410, "Rusty Sword", "INVTYPE_WEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 3.0 })
    Item(411, "Keen Axe", "INVTYPE_WEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 5.5 })
    Item(412, "Dull Mace", "INVTYPE_WEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 2.0, ITEM_MOD_STAMINA_SHORT = 1 })
    WORN[16] = 410
    CanDualWield = function() return false end
    CHOICES = { { 411, 1 }, { 412, 1 } }
    list = ns.WeighRewards()
    check(list[1].upgrade and list[1].why:find("+2.5 damage per second", 1, true) and not list[2].upgrade,
        "a faster-hitting weapon is an upgrade, a slower one with a point of Stamina isn't: " .. list[1].why)
    check(not list[1].empty, "an empty off hand doesn't count for a character that can't wear two")
    CanDualWield = function() return true end
    list = ns.WeighRewards()
    check(list[2].upgrade and list[2].empty, "but one that can wear two has a free hand for it")
    -- A two-hander goes against both hands.
    CanDualWield = nil
    Item(413, "Buckler", "INVTYPE_SHIELD", { RESISTANCE0_NAME = 30, ITEM_MOD_STAMINA_SHORT = 2 })
    Item(414, "Greatsword", "INVTYPE_2HWEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 6.0 })
    Item(415, "Big Stick", "INVTYPE_2HWEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 3.5 })
    WORN[17] = 413
    CHOICES = { { 414, 1 }, { 415, 1 } }
    list = ns.WeighRewards()
    check(list[1].why:find("Rusty Sword and Buckler", 1, true) and list[1].upgrade and not list[2].upgrade,
        "a two-hander is weighed against the weapon and shield together: " .. list[1].why .. " / " .. list[2].why)
    -- 0.11.1: just after login the worn gear isn't loaded: no error, no verdict kept.
    do
        local sword, buckler = ITEMS[410], ITEMS[413]
        ITEMS[410], ITEMS[413] = nil, nil
        ns.ForgetVerdicts()
        local ok, up = pcall(ns.IsUpgrade, "item:414")
        check(ok and up == nil and ns.WeighRewards() == nil, "worn gear still loading: no error and no verdict yet")
        ITEMS[413] = buckler
        ok, up = pcall(ns.IsUpgrade, "item:414")
        check(ok and up == nil, "nor with only one of the two hands loaded")
        ITEMS[410] = sword
        check(ns.IsUpgrade("item:414") == true, "once it's loaded, it's judged")
        -- Protection keeps its shield.
        local spec = ns.PlayedSpec
        ns.PlayedSpec = function() return { name = "Protection", main = { STRENGTH = 1 }, role = "TANK", how = "talents" } end
        ns.ForgetVerdicts()
        local two, why = ns.IsUpgrade("item:414")
        check(two == false and why:find("shield", 1, true), "for Protection a two-hander is never an upgrade: " .. tostring(why))
        check(ns.IsUpgrade("item:411") == true, "a better one-hander still is")
        ns.PlayedSpec = spec
        ns.ForgetVerdicts()
    end
    for slot in pairs(WORN) do WORN[slot] = nil end
    C_Item.GetItemStats = nil
end

-- 0.7.4: the spec chosen in the talents leads.
do
    ns.db.rewardHelper = true
    local STATS = {}
    C_Item.GetItemStats = function(link) return STATS[tonumber(tostring(link):match("item:(%d+)"))] end
    local function Item(id, name, equipLoc, stats)
        ITEMS[id] = { name = name, level = 10, equipLoc = equipLoc, sell = 10 }
        STATS[id] = stats
    end
    for slot in pairs(WORN) do WORN[slot] = nil end
    UnitClass = function() return "Paladin", "PALADIN" end
    local POINTS = { 0, 0, 0 }
    GetNumTalentTabs = function() return 3 end
    GetTalentTabInfo = function(tab) return ({ "Holy", "Protection", "Retribution" })[tab], "icon", POINTS[tab] end
    Item(501, "Plain Gloves", "INVTYPE_HAND", { RESISTANCE0_NAME = 10 })
    Item(502, "Gauntlets of Might", "INVTYPE_HAND", { RESISTANCE0_NAME = 10, ITEM_MOD_STRENGTH_SHORT = 3 })
    Item(503, "Gloves of the Faithful", "INVTYPE_HAND", { RESISTANCE0_NAME = 10, ITEM_MOD_INTELLECT_SHORT = 3 })
    WORN[10] = 501
    CHOICES = { { 502, 1 }, { 503, 1 } }
    check(ns.PlayedSpec() == nil, "no talents yet: no spec")
    POINTS = { 11, 2, 0 }
    local spec = ns.PlayedSpec()
    check(spec and spec.name == "Holy" and spec.role == "HEALER", "most points in Holy: a Holy paladin")
    local list = ns.WeighRewards()
    check(list[2].upgrade and list[2].why:find("+3 Intellect", 1, true) and not list[1].upgrade,
        "a Holy paladin's upgrade is the Intellect, not the Strength")
    ns.ShowRewardHelp()
    check(PRINTED[#PRINTED]:find("Rewards for your Holy Paladin:", 1, true), "and chat says who it judged for: " .. PRINTED[#PRINTED])
    POINTS = { 0, 2, 11 }
    list = ns.WeighRewards()
    check(list[1].upgrade and not list[2].upgrade, "respecced to Retribution: now the Strength")
    -- A tank values Stamina and armor over a little damage stat.
    POINTS = { 0, 11, 2 }
    Item(504, "Sturdy Gauntlets", "INVTYPE_HAND", { RESISTANCE0_NAME = 30, ITEM_MOD_STAMINA_SHORT = 2 })
    Item(505, "Sharp Gauntlets", "INVTYPE_HAND", { RESISTANCE0_NAME = 10, ITEM_MOD_STRENGTH_SHORT = 4 })
    Item(506, "Tank Gloves Worn", "INVTYPE_HAND", { RESISTANCE0_NAME = 12, ITEM_MOD_STRENGTH_SHORT = 1, ITEM_MOD_STAMINA_SHORT = 1 })
    WORN[10] = 506
    local tank = ns.StatWeights()
    check(tank.STAMINA == 1 and tank.armor > 0.1, "Protection: Stamina and armor count for more")
    check(ns.StatScore(ns.ItemStats("item:504"), tank) > ns.StatScore(ns.ItemStats("item:505"), tank), "so the sturdier gloves beat the sharper ones for a tank: " .. ns.StatScore(ns.ItemStats("item:504"), tank) .. " vs " .. ns.StatScore(ns.ItemStats("item:505"), tank) .. " str " .. tank.STRENGTH .. " sta " .. tank.STAMINA .. " armor " .. tank.armor)
    POINTS = { 0, 2, 11 }
    local dps = ns.StatWeights()
    check(ns.StatScore(ns.ItemStats("item:505"), dps) > ns.StatScore(ns.ItemStats("item:504"), dps), "and the other way round for Retribution")
    -- Tied trees: no spec claimed.
    POINTS = { 5, 5, 0 }
    check(ns.PlayedSpec() == nil, "points tied between two trees: no spec is claimed")
    -- A client that reports a specialization (with its primary stat) is believed.
    GetSpecialization = function() return 1 end
    GetSpecializationInfo = function() return 250, "Blood", "", "icon", "TANK", 1 end
    spec = ns.PlayedSpec()
    check(spec.name == "Blood" and spec.role == "TANK" and spec.main.STRENGTH == 1 and spec.how == "spec",
        "a specialization the game reports, with its main stat and role, is used as is")
    GetSpecialization, GetSpecializationInfo, GetNumTalentTabs, GetTalentTabInfo = nil, nil, nil, nil
    for slot in pairs(WORN) do WORN[slot] = nil end
    C_Item.GetItemStats = nil
end

-- 0.7.5: the selling advice reads as a choice of its own, with the prices side by side.
do
    ns.db.rewardHelper = true
    for slot in pairs(WORN) do WORN[slot] = nil end
    UnitClass = function() return "Warrior", "WARRIOR" end
    local STATS = { [601] = { RESISTANCE0_NAME = 20 }, [602] = { RESISTANCE0_NAME = 6 }, [603] = { RESISTANCE0_NAME = 30 } }
    C_Item.GetItemStats = function(link) return STATS[tonumber(tostring(link):match("item:(%d+)"))] end
    ITEMS[601] = { name = "Graystone Bracers", level = 8, equipLoc = "INVTYPE_WRIST", sell = 15 }
    ITEMS[602] = { name = "Gardening Gloves", level = 9, equipLoc = "INVTYPE_HAND", sell = 23 }
    ITEMS[603] = { name = "Heavy Gloves", level = 9, equipLoc = "INVTYPE_HAND", sell = 15 }
    ITEMS[611] = { name = "Flimsy Chain Bracers", level = 3, equipLoc = "INVTYPE_WRIST", sell = 1 }
    ITEMS[612] = { name = "Old Gloves", level = 3, equipLoc = "INVTYPE_HAND", sell = 1 }
    STATS[611], STATS[612] = { RESISTANCE0_NAME = 6 }, { RESISTANCE0_NAME = 10 }
    WORN[9], WORN[10] = 611, 612
    CHOICES = { { 601, 1 }, { 602, 1 } }
    ns.ShowRewardHelp()
    local line = PRINTED[#PRINTED]
    check(line:find("Graystone Bracers looks like an upgrade (over your Flimsy Chain Bracers: +14 armor). If you'd rather sell one, Gardening Gloves sells for the most (23c; Graystone Bracers 15c). You choose.", 1, true),
        "the upgrade first, then selling as a choice of its own, with both prices: " .. line)
    -- The upgrade also sells for the most.
    CHOICES = { { 601, 1 }, { 603, 1 } }
    ITEMS[601].sell = 40
    ns.ShowRewardHelp()
    line = PRINTED[#PRINTED]
    check(line:find("It also sells for the most (40c; Heavy Gloves 15c)", 1, true) or line:find("it also sells for the most (40c; Heavy Gloves 15c)", 1, true),
        "when the upgrade also sells for the most, it says so: " .. line)
    -- No upgrade, same price: it says none is an upgrade and marks no coin.
    WORN[9], WORN[10] = 601, 603
    ITEMS[601].sell, ITEMS[603].sell = 15, 15
    ns.ShowRewardHelp()
    line = PRINTED[#PRINTED]
    check(line:find("None of them is an upgrade for you. You choose.", 1, true) and Tag(1) == "" and Tag(2) == "",
        "nothing better and the same price: none is an upgrade, and nothing is marked: " .. line)
    for slot in pairs(WORN) do WORN[slot] = nil end
    C_Item.GetItemStats = nil
end

-- 0.8.0: any item, for the bags, bank and tooltips.
do
    ns.db.rewardHelper = true
    for slot in pairs(WORN) do WORN[slot] = nil end
    UnitClass = function() return "Warrior", "WARRIOR" end
    local STATS = { [701] = { RESISTANCE0_NAME = 20 }, [702] = { RESISTANCE0_NAME = 6 }, [703] = { RESISTANCE0_NAME = 40 } }
    C_Item.GetItemStats = function(link) return STATS[tonumber(tostring(link):match("item:(%d+)"))] end
    ITEMS[701] = { name = "Graystone Bracers", level = 8, equipLoc = "INVTYPE_WRIST", sell = 15 }
    ITEMS[702] = { name = "Flimsy Chain Bracers", level = 3, equipLoc = "INVTYPE_WRIST", sell = 1 }
    ITEMS[703] = { name = "Heavy Plate Bracers", level = 20, equipLoc = "INVTYPE_WRIST", sell = 50 }
    ITEMS[704] = { name = "Linen Cloth", level = 5, equipLoc = "", sell = 1 }
    WORN[9] = 702
    local RED = {}
    C_TooltipInfo = { GetHyperlink = function(link)
        local id = tonumber(tostring(link):match("item:(%d+)"))
        return { lines = { { leftText = "x" }, RED[id] and { leftText = "Plate", rightColor = { r = 1, g = 0.13, b = 0.13 } } or { leftText = "y" } } }
    end }
    ns.ForgetVerdicts()
    local up, why = SwiftQuest_IsUpgrade("item:701")
    check(up == true and why == "over your Flimsy Chain Bracers: +14 armor", "an item in the bags is judged the same way: " .. tostring(why))
    check(SwiftQuest_IsUpgrade("item:702") == false, "what's worn isn't an upgrade over itself")
    check(SwiftQuest_IsUpgrade("item:704") == nil, "something that isn't gear has no verdict")
    RED[703] = true
    check(SwiftQuest_IsUpgrade("item:703") == false, "gear the character can't wear (a red line on its tooltip) is never an upgrade")
    -- Tooltip line.
    local lines = {}
    local tip = { GetItem = function() return "Graystone Bracers", "item:701" end, AddLine = function(_, text) lines[#lines + 1] = text end }
    AuctionMate_SaysForYou = function() return true end
    ns.AddUpgradeLine(tip)
    check(lines[1] == nil, "not said twice where AuctionMate's window says it")
    AuctionMate_SaysForYou = function() return false end
    ns.AddUpgradeLine(tip)
    AuctionMate_SaysForYou = nil
    check(lines[1] and lines[1]:find("Upgrade?", 1, true) and lines[1]:find("+14 armor", 1, true), "the item's tooltip says so: " .. tostring(lines[1]))
    lines = {}
    tip.GetItem = function() return "x", "item:702" end
    ns.AddUpgradeLine(tip)
    check(#lines == 0, "and says nothing for an item that isn't an upgrade")
    -- New gear on: the verdicts are worked out again.
    WORN[9] = 701
    Fire("PLAYER_EQUIPMENT_CHANGED")
    check(SwiftQuest_IsUpgrade("item:701") == false, "once it's worn, the bracers are no longer an upgrade")
    SwiftQuest_IsUpgrade("item:703")
    local looks = 0
    local GetHyperlink = C_TooltipInfo.GetHyperlink
    C_TooltipInfo.GetHyperlink = function(...) looks = looks + 1; return GetHyperlink(...) end
    Fire("PLAYER_EQUIPMENT_CHANGED"); Fire("PLAYER_ENTERING_WORLD")
    SwiftQuest_IsUpgrade("item:701"); SwiftQuest_IsUpgrade("item:703")
    check(looks == 0, "a loading screen or gear event with the same gear on keeps the verdicts (no stall judging everything again)")
    C_TooltipInfo.GetHyperlink = GetHyperlink
    for slot in pairs(WORN) do WORN[slot] = nil end
    C_Item.GetItemStats, C_TooltipInfo = nil, nil
    ns.ForgetVerdicts()
end

-- 0.10.1: the worn gear is read once (until it changes), so each item judged
-- costs one tooltip, not 4-6.
do
    ns.db.rewardHelper = true
    for slot in pairs(WORN) do WORN[slot] = nil end
    UnitClass = function() return "Warrior", "WARRIOR" end
    -- Rings and a sword have no armor, so reading their stats means building their tooltip.
    local STATS = {
        [801] = { ITEM_MOD_STRENGTH_SHORT = 2 }, [802] = { ITEM_MOD_STAMINA_SHORT = 2 },
        [803] = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 4 },
        [811] = { ITEM_MOD_STRENGTH_SHORT = 5 }, [812] = { ITEM_MOD_STRENGTH_SHORT = 1 }, [813] = { ITEM_MOD_STRENGTH_SHORT = 6 },
    }
    C_Item.GetItemStats = function(link) return STATS[tonumber(tostring(link):match("item:(%d+)"))] end
    ITEMS[801] = { name = "Worn Ring A", level = 10, equipLoc = "INVTYPE_FINGER", sell = 1 }
    ITEMS[802] = { name = "Worn Ring B", level = 10, equipLoc = "INVTYPE_FINGER", sell = 1 }
    ITEMS[803] = { name = "Worn Sword", level = 10, equipLoc = "INVTYPE_WEAPON", sell = 1 }
    ITEMS[811] = { name = "Strong Ring", level = 12, equipLoc = "INVTYPE_FINGER", sell = 1 }
    ITEMS[812] = { name = "Weak Ring", level = 12, equipLoc = "INVTYPE_FINGER", sell = 1 }
    ITEMS[813] = { name = "Strongest Ring", level = 12, equipLoc = "INVTYPE_FINGER", sell = 1 }
    WORN[11], WORN[12], WORN[16] = 801, 802, 803
    local scans = {}
    C_TooltipInfo = { GetHyperlink = function(link)
        scans[#scans + 1] = link
        return { lines = { { leftText = "x" } } }
    end }
    ns.ForgetVerdicts()
    -- The first item judged also reads what's worn.
    local up = SwiftQuest_IsUpgrade("item:811")
    check(up == true, "a ring with more Strength than the weaker worn ring is an upgrade")
    -- From then on, one tooltip per item: the worn gear is kept.
    scans = {}
    SwiftQuest_IsUpgrade("item:812")
    check(#scans == 1 and scans[1] == "item:812", "the next item costs one tooltip, its own (not the worn gear's): " .. table.concat(scans, ", "))
    scans = {}
    local list
    CHOICES = { { 811, 1 }, { 813, 1 } }
    list = ns.WeighRewards()
    check(#scans == 2 and list[1].upgrade and list[2].upgrade, "a reward window with two rings costs two tooltips: " .. table.concat(scans, ", "))
    check(list[2].why:find("Worn Ring B", 1, true), "(weighed against the weaker worn ring, B: " .. tostring(list[2].why) .. ")")
    -- New gear on: the worn gear is read again.
    WORN[12] = 811
    Fire("PLAYER_EQUIPMENT_CHANGED")
    scans = {}
    list = ns.WeighRewards()
    local readWorn = false
    for _, link in ipairs(scans) do if link == "item:801" then readWorn = true end end
    check(readWorn, "after PLAYER_EQUIPMENT_CHANGED the worn gear is read again")
    check(list[2].upgrade and list[2].why:find("Worn Ring A", 1, true),
        "and judged against the new gear: Ring B is off, so the weaker ring now is Ring A: " .. tostring(list[2].why))
    scans = {}
    ns.WeighRewards()
    check(#scans == 2, "and then kept again: " .. #scans)
    for slot in pairs(WORN) do WORN[slot] = nil end
    C_Item.GetItemStats, C_TooltipInfo = nil, nil
    ns.ForgetVerdicts()
end

-- A reward's tooltip gets the item hook and the reward hook: one upgrade line, not two.
do
    local lines = {}
    local tip = { GetName = function() return "DedupTip" end, NumLines = function() return #lines end,
        AddLine = function(_, text) lines[#lines + 1] = text; _G["DedupTipTextLeft" .. #lines] = { GetText = function() return text end } end }
    tip:AddLine("|A:bags-greenarrow:16:15|a |cff50d050Upgrade?|r over your boots")
    check(ns.TooltipHasLine(tip, "Upgrade?") and not ns.TooltipHasLine(tip, "Sells for the most"), "a line already on the tooltip is seen")
end

