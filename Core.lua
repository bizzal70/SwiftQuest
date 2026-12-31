local addonName, ns = ...

-- Accepts quests and hands them in as soon as the player talks to the
-- quest giver, so levelling is not a string of the same three clicks.
-- Holding Shift while talking to someone leaves everything to the player.
--
-- It never chooses a reward: a quest that offers a choice stops at the
-- reward window. It never pays for a quest that asks for money.

local defaults = {
    accept = true,
    turnIn = true,
    -- Low-level ("grey") quests are left for the player to pick up.
    skipTrivial = true,
    -- Repeatable quests usually take items each time, so are left alone.
    skipRepeatable = true,
    -- Group, dungeon, raid and elite quests are left for the player to choose.
    skipGroup = true,
    -- Marking the rewards of a quest with a choice (Rewards.lua); it never picks.
    rewardHelper = true,
    -- Stop accepting with only a couple of places left in the quest log,
    -- so there's room for quests you pick yourself.
    keepLogRoom = true,
    -- Each quest's level, coloured by difficulty, in quest givers' lists
    -- (QuestLevels.lua).
    questLevels = true,
    -- A yellow ! and your progress above enemies a quest needs (QuestMobs.lua).
    questMobs = true,
}

-- Settings from the reading-aloud feature, which has been removed.
local OLD_SETTINGS = { "narrate", "listenFirst", "readGreetings", "matchVoice", "maleVoice", "femaleVoice",
    "rate", "volume", "showBar", "barPosition" }

-- Set if the game's quest functions turn out to behave differently here;
-- the addon then stops acting for the rest of the session.
local broken = false

function ns.Print(msg)
    print("|cffd9a066SwiftQuest|r: " .. tostring(msg))
end

-- A value the client may withhold cannot be tested.
local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- Paused for this session (the key binding or /swiftquest pause).
ns.paused = false

local function Wanted(isTrivial, isRepeatable, isGroup)
    if ns.db.skipTrivial and Usable(isTrivial) and isTrivial then return false end
    if ns.db.skipRepeatable and Usable(isRepeatable) and isRepeatable then return false end
    if ns.db.skipGroup and Usable(isGroup) and isGroup then return false end
    return true
end

-- A quest's kind, from the quest log's own answers where the game gives
-- them: low-level, repeatable, and group (group, dungeon, raid, elite,
-- PvP). Unknown answers are nil and don't stop anything.
local GROUP_WORDS = { "group", "dungeon", "raid", "elite", "pvp", "heroic" }
-- The same kinds by tag number, which doesn't depend on the client's
-- language (the tag's name is translated). Enum.QuestTag's numbers when
-- the client has them, else the original game's; either way the words
-- above still count too.
local GROUP_TAGS = { Group = 1, PvP = 41, Raid = 62, Dungeon = 81, Heroic = 85, Raid10 = 88, Raid25 = 89 }
local groupTagIDs
local function GroupTagIDs()
    if groupTagIDs then return groupTagIDs end
    groupTagIDs = {}
    local known = type(Enum) == "table" and type(Enum.QuestTag) == "table" and Enum.QuestTag or {}
    for key, default in pairs(GROUP_TAGS) do
        local ok, value = pcall(function() return known[key] end)
        if not (ok and type(value) == "number") then value = default end
        groupTagIDs[value] = true
    end
    return groupTagIDs
end
local function QuestKind(questID)
    local log = C_QuestLog
    if not (log and Usable(questID) and questID) then return end
    local function Ask(fn)
        if not fn then return nil end
        local ok, value = pcall(fn, questID)
        if ok and Usable(value) then return value end
    end
    local trivial = Ask(log.IsQuestTrivial)
    local repeatable = Ask(log.IsRepeatableQuest)
    local group
    local tag = Ask(log.GetQuestTagInfo)
    if type(tag) == "table" and type(tag.tagName) == "string" and Usable(tag.tagName) then
        local name = tag.tagName:lower()
        for _, word in ipairs(GROUP_WORDS) do
            if name:find(word, 1, true) then group = true end
        end
    end
    if type(tag) == "table" then
        local id, elite = tag.tagID, tag.isElite
        if Usable(id) and type(id) == "number" and GroupTagIDs()[id] then group = true end
        if Usable(elite) and elite == true then group = true end
    end
    return trivial, repeatable, group
end
ns.QuestKind = QuestKind

-- Free slots in the ordinary bags, or nil if the game won't say.
local function FreeSlots()
    local container = C_Container
    if not (container and container.GetContainerNumFreeSlots) then return nil end
    local free = 0
    for bag = 0, 4 do
        local ok, open, family = pcall(container.GetContainerNumFreeSlots, bag)
        if not ok then return nil end
        if Usable(open) and type(open) == "number" and (not Usable(family) or family == 0 or family == nil) then
            free = free + open
        end
    end
    return free
end

-- Room left in the partial stacks you carry, by item.
local function StackRoom()
    local room = {}
    local container = C_Container
    if not (container and container.GetContainerNumSlots and container.GetContainerItemInfo) then return room end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    for bag = 0, 4 do
        local ok, slots = pcall(container.GetContainerNumSlots, bag)
        for slot = 1, (ok and Usable(slots) and slots) or 0 do
            local info = container.GetContainerItemInfo(bag, slot)
            if type(info) == "table" and Usable(info.itemID) and info.itemID and getInfo then
                local okInfo, _, _, _, _, _, _, _, maxStack = pcall(getInfo, info.itemID)
                if okInfo and Usable(maxStack) and type(maxStack) == "number" and maxStack > (info.stackCount or 1) then
                    room[info.itemID] = (room[info.itemID] or 0) + maxStack - (info.stackCount or 1)
                end
            end
        end
    end
    return room
end

-- Whether the bags have room for the rewards in the reward window: yes,
-- or no with how many slots are needed and free. Unknown counts as yes.
local function RoomForRewards(choices)
    local free = FreeSlots()
    if not free then return true end
    local rewards = GetNumQuestRewards and GetNumQuestRewards() or 0
    if not Usable(rewards) then return true end
    local room = StackRoom()
    local need = (choices == 1) and 1 or 0
    for index = 1, rewards do
        local count = 1
        if GetQuestItemInfo then
            local ok, _, _, amount = pcall(GetQuestItemInfo, "reward", index)
            if ok and Usable(amount) and type(amount) == "number" then count = amount end
        end
        local itemID
        if GetQuestItemLink then
            local ok, link = pcall(GetQuestItemLink, "reward", index)
            if ok and Usable(link) and type(link) == "string" then itemID = tonumber(link:match("item:(%d+)")) end
        end
        if itemID and (room[itemID] or 0) >= count then
            room[itemID] = room[itemID] - count
        else
            need = need + 1
        end
    end
    return free >= need, need, free
end
ns.RoomForRewards = RoomForRewards

-- The quest log: places left, or nil if the game won't say. The game
-- counts quests, not the zone headings between them.
local KEEP_FREE = 2
function ns.QuestLogFree()
    local count
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        local ok, _, quests = pcall(C_QuestLog.GetNumQuestLogEntries)
        if ok and Usable(quests) and type(quests) == "number" then count = quests end
    end
    if not count and GetNumQuestLogEntries then
        local ok, _, quests = pcall(GetNumQuestLogEntries)
        if ok and Usable(quests) and type(quests) == "number" then count = quests end
    end
    if not count then return nil end
    local most
    if C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept then
        local ok, value = pcall(C_QuestLog.GetMaxNumQuestsCanAccept)
        if ok and Usable(value) and type(value) == "number" and value > 0 then most = value end
    end
    most = most or (type(MAX_QUESTS) == "number" and MAX_QUESTS) or 20
    return math.max(0, most - count)
end

-- Whether to leave new quests alone because the log is nearly full; says
-- so once, until there's room again.
local fullSaid = false
function ns.LogTooFull()
    if not ns.db.keepLogRoom then return false end
    local free = ns.QuestLogFree()
    if not free or free > KEEP_FREE then
        fullSaid = false
        return false
    end
    if not fullSaid then
        fullSaid = true
        ns.Print(("Your quest log has %s left, so new quests are left to you: there's room for ones you pick. /swiftquest room to change this.")
            :format(free == 0 and "no places" or (free == 1 and "one place" or (free .. " places"))))
    end
    return true
end

local function JunkMateLoaded()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("JunkMate")
    return loaded and true or false
end

local handlers = {}

-- Quests SwiftQuest opened from a list and then had to leave to you (a
-- group quest, a hand-in that costs money...). They're skipped in the list
-- for a while, so talking to the quest giver again shows you the list and
-- the rest of what they have to say, instead of the same quest each time.
-- Without this a controller player, who can't hold Shift, was stuck.
local LEAVE_SECONDS = 600
local leftToYou = {}       -- key -> GetTime() when it was left
local opened = nil         -- { key, at } for the quest just opened from a list

local function Now() return GetTime and GetTime() or 0 end

local function LeftToYou(key)
    local at = key and leftToYou[key]
    if not at then return false end
    if Now() - at > LEAVE_SECONDS then leftToYou[key] = nil; return false end
    return true
end

local function Opening(key)
    opened = key and { key = key, at = Now() } or nil
end

-- The quest window couldn't finish what the list started: leave it.
-- True when the quest came from a list (and so has been dealt with here).
local function LeaveIt(why)
    if not opened or Now() - opened.at > 10 then return false end
    local key = opened.key
    opened = nil
    if LeftToYou(key) then return true end
    leftToYou[key] = Now()
    local title = GetTitleText and GetTitleText()
    ns.Print(("%s is left to you (%s). It won't open by itself again for a while, so you can pick what you want from the quest giver.")
        :format(Usable(title) and title ~= "" and title or "This quest", why))
    return true
end

-- A quest giver with one quest opens it straight away; a group quest there
-- is left to you. Said once per quest this session, so talking to them
-- again stays quiet.
local groupSaid = {}
local function SayGroupLeft(questID)
    local title = GetTitleText and GetTitleText()
    if not (Usable(title) and type(title) == "string" and title ~= "") then title = nil end
    local key = Usable(questID) and questID ~= 0 and questID or title
    if not key or groupSaid[key] then return end
    groupSaid[key] = true
    ns.Print(("%s is left to you (it's meant for a group)."):format(title or "This quest"))
end

local function GreetingKey(kind, index, title)
    if Usable(title) and type(title) == "string" and title ~= "" then return kind .. ":" .. title end
end

-- A conversation that lists quests among other things to say.
function handlers.GOSSIP_SHOW()
    if ns.db.turnIn then
        for _, quest in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
            if Usable(quest.isComplete) and quest.isComplete and Usable(quest.questID)
                    and not LeftToYou("quest:" .. quest.questID) then
                Opening("quest:" .. quest.questID)
                C_GossipInfo.SelectActiveQuest(quest.questID)
                return
            end
        end
    end
    -- The quest log is only looked at when there's a quest to take, so
    -- "nearly full" isn't said at someone with nothing to offer.
    if ns.db.accept then
        for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
            local _, _, group = QuestKind(quest.questID)
            if Usable(quest.questID) and Wanted(quest.isTrivial, quest.repeatable, group)
                    and not LeftToYou("quest:" .. quest.questID) then
                if ns.LogTooFull() then return end
                Opening("quest:" .. quest.questID)
                C_GossipInfo.SelectAvailableQuest(quest.questID)
                return
            end
        end
    end
end

-- A quest giver who offers nothing but a list of quests.
function handlers.QUEST_GREETING()
    if ns.db.turnIn then
        local count = GetNumActiveQuests()
        for index = 1, (Usable(count) and count or 0) do
            local title, isComplete = GetActiveTitle(index)
            local key = GreetingKey("done", index, title)
            if Usable(isComplete) and isComplete and not LeftToYou(key) then
                Opening(key)
                SelectActiveQuest(index)
                return
            end
        end
    end
    if ns.db.accept then
        local count = GetNumAvailableQuests()
        for index = 1, (Usable(count) and count or 0) do
            local isTrivial, _, isRepeatable = GetAvailableQuestInfo(index)
            local key = GreetingKey("new", index, GetAvailableTitle and GetAvailableTitle(index))
            if Wanted(isTrivial, isRepeatable) and not LeftToYou(key) then
                if ns.LogTooFull() then return end
                Opening(key)
                SelectAvailableQuest(index)
                return
            end
        end
    end
end

-- The quest's description, with Accept and Decline.
function handlers.QUEST_DETAIL()
    if not ns.db.accept then return end
    local alreadyAccepted = QuestGetAutoAccept()
    if Usable(alreadyAccepted) and alreadyAccepted then
        -- The game has taken the quest already and only wants it acknowledged.
        opened = nil
        AcknowledgeAutoAcceptQuest()
        return
    end
    -- A quest giver with just one quest opens it straight away, without a
    -- list: the same checks apply here as to a list.
    local questID = GetQuestID and GetQuestID()
    local trivial, repeatable, group = QuestKind(questID)
    if not group and GetSuggestedGroupNum then
        local size = GetSuggestedGroupNum()
        if Usable(size) and type(size) == "number" and size > 1 then group = true end
    end
    if not Wanted(trivial, repeatable, group) then
        local fromList = LeaveIt(group and "it's meant for a group" or "it's one you asked SwiftQuest to leave")
        if not fromList and group then SayGroupLeft(questID) end
        return
    end
    if ns.LogTooFull() then return end
    opened = nil
    AcceptQuest()
end

-- "Have you done it?", with Continue.
function handlers.QUEST_PROGRESS()
    if not ns.db.turnIn then return end
    local completable = IsQuestCompletable()
    if not Usable(completable) or not completable then
        LeaveIt("it isn't finished yet")
        return
    end
    local cost = GetQuestMoneyToGet()
    if Usable(cost) and cost > 0 then
        LeaveIt("handing it in costs money")
        return
    end
    opened = nil
    CompleteQuest()
end

-- The rewards, with Complete Quest.
function handlers.QUEST_COMPLETE()
    if not ns.db.turnIn then return end
    local choices = GetNumQuestChoices()
    if not Usable(choices) or choices > 1 then return end
    -- Bags too full for the reward: handing in would only fail. JunkMate,
    -- if you have it, offers to make room; otherwise say so once.
    local enough, need, free = RoomForRewards(choices)
    if not enough then
        if not JunkMateLoaded() then
            local title = GetTitleText and GetTitleText()
            ns.Print(("No room in your bags for the reward from %s (needs %d free slot%s, you have %d). Make room, then complete it.")
                :format(Usable(title) and title or "this quest", need, need == 1 and "" or "s", free))
        end
        return
    end
    GetQuestReward(1)
end

local function Describe()
    local db = ns.db
    local doing = {}
    if db.accept then doing[#doing + 1] = "accepts quests" end
    if db.turnIn then doing[#doing + 1] = "hands them in" end
    if #doing == 0 then
        return "It is leaving quests to you."
    end
    local leaving = {}
    if db.skipTrivial then leaving[#leaving + 1] = "low-level" end
    if db.skipRepeatable then leaving[#leaving + 1] = "repeatable" end
    if db.skipGroup then leaving[#leaving + 1] = "group" end
    return ("It %s%s.%s"):format(table.concat(doing, " and "),
        #leaving > 0 and (", leaving " .. table.concat(leaving, " and ") .. " quests to you") or "",
        db.rewardHelper and " Reward choices are marked, never picked." or "")
end

local TOGGLES = { accept = "accept", turnin = "turnIn", lowlevel = "skipTrivial", repeatable = "skipRepeatable",
    group = "skipGroup", rewards = "rewardHelper", room = "keepLogRoom" }

-- Pauses or resumes SwiftQuest for this session (the key binding too).
function ns.TogglePause()
    ns.paused = not ns.paused
    ns.Print(ns.paused and "Paused: quests are left to you until you resume (same key, or /swiftquest pause)."
        or "Resumed: accepting and handing in quests again.")
    if ns.RefreshOptions then ns.RefreshOptions() end
end
function SwiftQuest_TogglePause() ns.TogglePause() end
function SwiftQuest_ToggleOptions() ns.ToggleOptions() end
BINDING_HEADER_SWIFTQUEST = "SwiftQuest"
BINDING_NAME_SWIFTQUEST_PAUSE = "Pause or resume SwiftQuest"
BINDING_NAME_SWIFTQUEST_OPTIONS = "Open SwiftQuest's options"
BINDING_NAME_SWIFTQUEST_CLASS = "Open Class quests"

SLASH_SWIFTQUEST1 = "/swiftquest"
SLASH_SWIFTQUEST2 = "/squest"
SlashCmdList.SWIFTQUEST = function(msg)
    local command = (msg or ""):lower():match("^%s*(%S*)")
    if command == "" or command == "options" then
        ns.ToggleOptions()
        return
    elseif command == "how" or command == "howto" then
        ns.ShowHowTo(ns.OptionsShown() and SwiftQuestOptions or nil)
        return
    elseif command == "class" or command == "next" then
        ns.Coming.Show()
        return
    elseif command == "pause" or command == "resume" then
        ns.TogglePause()
        return
    elseif command == "levels" then
        ns.ToggleQuestLevels()
        return
    elseif command == "marks" then
        ns.ToggleQuestMobs()
        return
    elseif command == "debug" then
        local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version") or "?"
        ns.Print(("version %s; accept %s, hand in %s, leave low-level %s, repeatable %s, group %s; quest levels %s; quest marks %s; paused %s; stopped after a problem %s; JunkMate %s.")
            :format(tostring(version), tostring(ns.db.accept), tostring(ns.db.turnIn), tostring(ns.db.skipTrivial),
                tostring(ns.db.skipRepeatable), tostring(ns.db.skipGroup), tostring(ns.db.questLevels), tostring(ns.db.questMobs), tostring(ns.paused), tostring(broken),
                JunkMateLoaded() and "loaded" or "not loaded"))
        return
    elseif TOGGLES[command] then
        ns.db[TOGGLES[command]] = not ns.db[TOGGLES[command]]
    else
        ns.Print("/swiftquest - open the options")
        ns.Print("/swiftquest class - the class quests you can start now and at the next levels")
        ns.Print("/swiftquest accept - accept quests when offered, on or off")
        ns.Print("/swiftquest turnin - hand in finished quests, on or off")
        ns.Print("/swiftquest lowlevel - leave low-level (gray) quests to you, on or off")
        ns.Print("/swiftquest repeatable - leave repeatable quests to you, on or off")
        ns.Print("/swiftquest group - leave group, dungeon, raid and elite quests to you, on or off")
        ns.Print("/swiftquest room - stop accepting with two places left in the quest log, on or off")
        ns.Print("/swiftquest rewards - mark the likely upgrade and the reward that sells for the most when you get a choice, on or off")
        ns.Print("/swiftquest levels - show each quest's level, colored by how hard it is, in quest givers' lists, on or off")
        ns.Print("/swiftquest marks - a yellow ! and your progress above enemies a quest needs, on or off")
        ns.Print("/swiftquest pause - pause or resume for this session (also a key binding)")
        ns.Print("/swiftquest debug - version and settings, for a bug report")
        ns.Print("Hold Shift while talking to someone to do it all by hand that time.")
        return
    end
    ns.Print(Describe())
    ns.RefreshOptions()
end

-- Entry in the minimap's addon list.
function SwiftQuest_OnAddonCompartmentClick()
    ns.ToggleOptions()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, loaded)
    if event == "PLAYER_LOGIN" then
        -- Once, the first time: what it does and where to change it.
        if ns.db and not ns.db.welcomed then
            ns.db.welcomed = true
            ns.Print("On: accepts quests and hands them in when you talk to a quest giver. It never picks a reward, pays gold, or takes group, low-level or repeatable quests. Hold Shift to do it yourself; /swiftquest for options.")
        end
        return
    end
    if event == "ADDON_LOADED" then
        if loaded ~= addonName then return end
        if SwiftQuestDB == nil then SwiftQuestDB = { howToDue = true } end    -- "How to use", once (HowTo.lua)
        -- Versions 0.2.0 to 0.2.4 could read quests aloud; that was taken
        -- out in 0.3.0, so its saved settings are cleared away.
        for _, key in ipairs(OLD_SETTINGS) do
            SwiftQuestDB[key] = nil
        end
        for key, value in pairs(defaults) do
            if SwiftQuestDB[key] == nil then
                SwiftQuestDB[key] = value
            end
        end
        ns.db = SwiftQuestDB
        SwiftQuestCharDB = type(SwiftQuestCharDB) == "table" and SwiftQuestCharDB or {}
        ns.char = SwiftQuestCharDB
        self:UnregisterEvent("ADDON_LOADED")
        -- Registering an event this client does not have throws.
        for name in pairs(handlers) do
            pcall(self.RegisterEvent, self, name)
        end
        return
    end
    if not ns.db or broken or ns.paused or IsShiftKeyDown() then return end
    -- This presses buttons for the player, so a surprise from the game must
    -- stop it cleanly instead of leaving an error on screen.
    local stack
    local ok, problem = xpcall(handlers[event], function(message)
        stack = debugstack and debugstack(2) or ""
        return message
    end)
    if not ok then
        broken = true
        -- Noted for /swiftquest errors. The log's own "an error happened"
        -- line is held back: the one line below says it all, and how to
        -- recover.
        local say = ns.Print
        ns.Print = function() end
        if ns.LogError then pcall(ns.LogError, event, problem, stack) end
        ns.Print = say
        -- Chat shows it as "SwiftQuest: Stopped after a problem ...".
        ns.Print("Stopped after a problem (noted in /swiftquest errors). /reload to start it again.")
    end
end)
