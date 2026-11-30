local addonName, ns = ...

-- The reward helper. When a quest offers a choice of rewards, SwiftQuest
-- still never picks one, but it marks them on the reward window, with a
-- small badge on the item's icon (a green + for an upgrade, a gold coin for
-- the one worth most) and the words in the item's tooltip:
--  * "Upgrade?" on gear you can wear with a higher item level than what
--    you have on in that slot (or for an empty slot);
--  * "Worth most" on the one that sells for the most: at a vendor, or at
--    the auction house after its cut when JunkMate knows an auction price.
-- One line in chat says the same, with the numbers. Item level is only a
-- rough guide to an upgrade (stats matter too), hence the question mark.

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

-- The lowest item level you have on in the slots a piece of gear could go,
-- and whether one of them is empty.
local function WornLevel(equipLoc)
    local slots = SLOTS[equipLoc]
    if not slots then return nil end
    local lowest
    for _, slot in ipairs(slots) do
        local ok, link = pcall(GetInventoryItemLink, "player", slot)
        if not ok or not Usable(link) or not link then return 0, true end
        local worn = ItemInfo(link)
        local level = worn and tonumber(worn.level)
        if level and (not lowest or level < lowest) then lowest = level end
    end
    return lowest
end

-- Every choice weighed: { index, name, count, value, upgrade, level, worn }.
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
            local worn, empty = WornLevel(info.equipLoc)
            local level = tonumber(info.level)
            if level and worn and (empty or level > worn) then
                choice.upgrade, choice.level, choice.worn, choice.empty = true, level, worn, empty
            end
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
        tooltip:AddLine(("|cff50d050+ Upgrade?|r item level %d, %s"):format(choice.level,
            choice.empty and "nothing worn there" or ("you wear " .. choice.worn)), 1, 1, 1)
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
            said[#said + 1] = ("Upgrade? %s (item level %d, %s)"):format(choice.name, choice.level,
                choice.empty and "nothing worn there" or ("you wear " .. choice.worn))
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
