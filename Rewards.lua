local addonName, ns = ...

-- The reward helper. When a quest offers a choice of rewards, SwiftQuest
-- still never picks one, but it marks them on the reward window, with a
-- small badge on the item's icon (a green + for an upgrade, a gold coin for
-- the one worth most) and the words in the item's tooltip:
--  * "Upgrade?" on gear you can wear with a higher item level than what
--    you have on in that slot (or for an empty slot);
--  * "Worth most" on the one that sells for the most: at a vendor, or at
--    the auction house after its cut when JunkMate knows an auction price.
-- One line in chat says the same, with the numbers.
--
-- An upgrade is judged on what the item does for this character, not its
-- item level alone: its armor plus the stats that matter to the class
-- (Strength for a warrior, Intellect for a mage, and so on), against what's
-- worn in that slot. A higher item level of the wrong kind (cloth with
-- Intellect for a warrior) is not an upgrade. Only when the game gives no
-- stats for either item does item level decide. Still a question mark:
-- talents and specs can change what's best.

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

local badges = {}        -- reward button -> { up = FontString, coin = Texture }
local marks = {}         -- reward index -> its words ("Upgrade? Worth most"), for the tooltip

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

-- What each stat is worth to a class, roughly (armor counts too, below).
-- Stats not listed (hit, crit, resistances...) count a little for everyone.
local PHYSICAL = { STRENGTH = 1, AGILITY = 0.5, STAMINA = 0.6 }
local WEIGHTS = {
    WARRIOR = PHYSICAL, DEATHKNIGHT = PHYSICAL,
    PALADIN = { STRENGTH = 1, STAMINA = 0.6, INTELLECT = 0.4, AGILITY = 0.3 },
    ROGUE = { AGILITY = 1, STRENGTH = 0.4, STAMINA = 0.6 },
    HUNTER = { AGILITY = 1, STAMINA = 0.6, INTELLECT = 0.3 },
    SHAMAN = { STRENGTH = 0.6, AGILITY = 0.6, INTELLECT = 0.6, STAMINA = 0.6, SPIRIT = 0.3 },
    DRUID = { AGILITY = 0.6, STRENGTH = 0.6, INTELLECT = 0.6, STAMINA = 0.6, SPIRIT = 0.4 },
    MAGE = { INTELLECT = 1, SPIRIT = 0.6, STAMINA = 0.6 },
    PRIEST = { INTELLECT = 1, SPIRIT = 0.7, STAMINA = 0.6 },
    WARLOCK = { INTELLECT = 1, STAMINA = 0.8, SPIRIT = 0.5 },
}
local ARMOR_WEIGHT = 0.1     -- ten armor is worth about one main stat
local OTHER_WEIGHT = 0.3
local STAT_WORDS = { STRENGTH = "Strength", AGILITY = "Agility", STAMINA = "Stamina", INTELLECT = "Intellect", SPIRIT = "Spirit" }

-- An item's armor and stats, as { armor = n, STRENGTH = n, ..., other = n },
-- or nil when the game gives none.
function ns.ItemStats(link)
    local get = (C_Item and C_Item.GetItemStats) or GetItemStats
    if not (get and link) then return nil end
    local ok, raw = pcall(get, link)
    if not ok or type(raw) ~= "table" then return nil end
    local stats, any = { armor = 0, other = 0 }, false
    for key, amount in pairs(raw) do
        amount = Usable(amount) and tonumber(amount)
        if type(key) == "string" and amount then
            any = true
            local stat = key:match("^ITEM_MOD_(%u+)_SHORT$")
            if key:find("^RESISTANCE0_NAME") or key == "ITEM_MOD_ARMOR_SHORT" then
                stats.armor = stats.armor + amount
            elseif stat and STAT_WORDS[stat] then
                stats[stat] = (stats[stat] or 0) + amount
            else
                stats.other = stats.other + amount
            end
        end
    end
    -- Some clients leave armor out of the stats: read it from the tooltip.
    if stats.armor == 0 and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local okTip, data = pcall(C_TooltipInfo.GetHyperlink, link)
        for _, line in ipairs(okTip and type(data) == "table" and data.lines or {}) do
            local text = type(line) == "table" and Usable(line.leftText) and line.leftText
            local armor = type(text) == "string" and tonumber(text:match("^(%d+) Armor$"))
            if armor then stats.armor, any = armor, true; break end
        end
    end
    return any and stats or { armor = 0, other = 0 }
end

-- How much an item's stats are worth to this character.
function ns.StatScore(stats)
    if not stats then return nil end
    local _, class = UnitClass and UnitClass("player")
    local weights = WEIGHTS[class] or { STRENGTH = 0.5, AGILITY = 0.5, INTELLECT = 0.5, STAMINA = 0.6, SPIRIT = 0.3 }
    local score = (stats.armor or 0) * ARMOR_WEIGHT + (stats.other or 0) * OTHER_WEIGHT
    for stat in pairs(STAT_WORDS) do score = score + (stats[stat] or 0) * (weights[stat] or 0) end
    return score
end

-- The difference in plain words: "+12 armor, +2 Strength, -1 Spirit".
local function Difference(new, old)
    old = old or { armor = 0 }
    local parts = {}
    local armor = (new.armor or 0) - (old.armor or 0)
    if armor ~= 0 then parts[#parts + 1] = ("%+d armor"):format(armor) end
    for _, stat in ipairs({ "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT" }) do
        local change = (new[stat] or 0) - (old[stat] or 0)
        if change ~= 0 then parts[#parts + 1] = ("%+d %s"):format(change, STAT_WORDS[stat]) end
    end
    return table.concat(parts, ", ")
end

-- What you have on in the slots a piece of gear could go: the weaker one
-- (for rings, trinkets, one-hand weapons), as { link, level, stats, score },
-- or "empty" when a slot is free.
local function Worn(equipLoc)
    local slots = SLOTS[equipLoc]
    if not slots then return nil end
    local weakest
    for _, slot in ipairs(slots) do
        local ok, link = pcall(GetInventoryItemLink, "player", slot)
        if not ok or not Usable(link) or not link then return "empty" end
        local info = ItemInfo(link)
        local stats = ns.ItemStats(link)
        local worn = { link = link, name = info and info.name, level = info and tonumber(info.level),
            stats = stats, score = ns.StatScore(stats) }
        local key = worn.score or worn.level or 0
        if not weakest or key < (weakest.score or weakest.level or 0) then weakest = worn end
    end
    return weakest
end

-- Is `link` (item level `level`) an upgrade over what's worn? Returns the
-- verdict and the reason in words.
function ns.JudgeUpgrade(link, level, equipLoc)
    local worn = Worn(equipLoc)
    if not worn then return false end
    local stats = ns.ItemStats(link)
    local score = ns.StatScore(stats)
    if worn == "empty" then
        local what = stats and Difference(stats) or ""
        return true, "nothing worn there" .. (what ~= "" and (": " .. what) or ""), true
    end
    if score and worn.score and (score > 0 or worn.score > 0) then
        local what = Difference(stats, worn.stats)
        if score > worn.score + 0.05 then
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

-- Every choice weighed: { index, name, count, value, upgrade, why }.
-- Returns nil while the game hasn't loaded an item's details yet.
function ns.WeighRewards()
    local count = GetNumQuestChoices and GetNumQuestChoices() or 0
    if not Usable(count) or count < 2 then return {} end
    local list = {}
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
            local upgrade, why, empty = ns.JudgeUpgrade(link, tonumber(info.level), info.equipLoc)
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
    badge.up = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
    badge.up:SetPoint("TOPLEFT", icon, "TOPLEFT", 1, -1)
    badge.up:SetText("|cff50d050+|r")
    badge.up:Hide()
    badge.coin = button:CreateTexture(nil, "OVERLAY")
    badge.coin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
    badge.coin:SetSize(14, 14)
    badge.coin:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
    badge.coin:Hide()
    badges[button] = badge
    return badge
end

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
    if choice and choice.upgrade then
        tooltip:AddLine("|cff50d050+ Upgrade?|r " .. (choice.why or ""), 1, 1, 1, true)
    end
    if choice and choice.best then
        tooltip:AddLine("|cffffd100Worth most|r of the rewards to choose from", 1, 1, 1)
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
    local best
    for _, choice in ipairs(list) do
        if choice.value > 0 and (not best or choice.value > best.value) then best = choice end
    end
    local said = {}
    ns.lastRewards = {}
    for _, choice in ipairs(list) do
        choice.best = choice == best
        ns.lastRewards[choice.index] = choice
        local words = {}
        if choice.upgrade then
            words[#words + 1] = "|cff50d050Upgrade?|r"
            said[#said + 1] = ("Upgrade? %s (%s)"):format(choice.name, choice.why or "")
        end
        if choice == best then words[#words + 1] = "|cffffd100Worth most|r" end
        if #words > 0 then marks[choice.index] = table.concat(words, " ") end
        local button = RewardButton(choice.index)
        if button and #words > 0 then
            local badge = Badges(button)
            if choice.upgrade then badge.up:Show() end
            if choice == best then badge.coin:Show() end
        end
    end
    if best then
        said[#said + 1] = ("Worth most: %s (%s %s)"):format(best.name, best.fromAuction and "about" or "sells for",
            Money(best.value) .. (best.fromAuction and " at the auction house" or ""))
    end
    if #said > 0 then ns.Print("Rewards: " .. table.concat(said, ". ") .. ". You choose (on the icons: |cff50d050+|r upgrade, coin worth most).") end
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
