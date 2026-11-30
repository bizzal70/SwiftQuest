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
-- The badges shown on a reward's icon: "+" and/or "coin".
local function Badges(index)
    local button = QuestInfoRewardsFrame.RewardButtons[index]
    local shown = {}
    for _, f in ipairs(Frames()) do
        if f.__shown and f.__point and f.__point[2] == button then
            shown[#shown + 1] = rawget(f, "__text") and "+" or "coin"
        end
    end
    table.sort(shown)
    return table.concat(shown, " ")
end

Fire("QUEST_COMPLETE")
check(#CHOSEN == 0, "it never picks a reward")
check(Tag(1):find("Upgrade?", 1, true) and not Tag(1):find("Worth most", 1, true), "the boots are marked as a likely upgrade: " .. Tag(1))
check(Tag(2) == "", "the ring, worse than both worn, isn't marked")
check(Tag(3):find("Worth most", 1, true), "the potions, worth 5 x 1s, are marked as worth most: " .. Tag(3))
check(Badges(1) == "+" and Badges(2) == "" and Badges(3) == "coin",
    "on the icons: a + on the upgrade, a coin on the one worth most, nothing on the ring: " .. Badges(1) .. "/" .. Badges(3))
local said = PRINTED[#PRINTED]
check(said:find("Upgrade? Fine Leather Boots (item level 14, you wear 9)", 1, true) and said:find("Worth most: Healing Potion (sells for 5s)", 1, true)
    and said:find("You choose (on the icons", 1, true), "and chat says why: " .. said)

-- An empty slot: anything wearable there is an upgrade.
WORN[8] = nil
local list = ns.WeighRewards()
check(list[1].upgrade and list[1].empty, "for an empty slot, the gear is an upgrade")
WORN[8] = 201

-- With JunkMate's auction prices, the auction house can make the ring worth most.
JunkMateDB = { auction = { ["Forever-Alliance"] = { prices = { [102] = 20000 } } } }
Fire("QUEST_COMPLETE")
check(Tag(2):find("Worth most", 1, true) and PRINTED[#PRINTED]:find("about", 1, true) and PRINTED[#PRINTED]:find("at the auction house", 1, true),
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
