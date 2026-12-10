-- 0.6.0: stops accepting with two places left in the quest log.
PRESSED = {}
local function press(what) PRESSED[#PRESSED + 1] = what end
IsShiftKeyDown = function() return false end
QUESTS, MOST = 15, 20
C_QuestLog = {
    GetNumQuestLogEntries = function() return QUESTS + 4, QUESTS end,   -- shown lines include zone headings
    GetMaxNumQuestsCanAccept = function() return MOST end,
}
GOSSIP_ACTIVE, GOSSIP_AVAILABLE = {}, { { questID = 7, isTrivial = false, repeatable = false } }
C_GossipInfo = {
    GetActiveQuests = function() return GOSSIP_ACTIVE end,
    GetAvailableQuests = function() return GOSSIP_AVAILABLE end,
    SelectActiveQuest = function(id) press("gossip hand in " .. id) end,
    SelectAvailableQuest = function(id) press("gossip open " .. id) end,
}
GetNumAvailableQuests = function() return 1 end
GetAvailableQuestInfo = function() return false, 1, false end
SelectAvailableQuest = function(i) press("greeting open " .. i) end
GetNumActiveQuests = function() return 0 end
QuestGetAutoAccept = function() return false end
AcceptQuest = function() press("accept") end

local ns = LoadAddon(ADDON_DIR, "SwiftQuest")
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end
local function on(event) PRESSED = {}; Fire(event); return table.concat(PRESSED, ", ") end
Fire("ADDON_LOADED", "SwiftQuest")
check(ns.db.keepLogRoom, "keeping room in the quest log starts on")

check(ns.QuestLogFree() == 5, "places left are counted from quests, not the zone headings: " .. tostring(ns.QuestLogFree()))
check(on("QUEST_DETAIL") == "accept" and on("GOSSIP_SHOW") == "gossip open 7", "with room, quests are accepted")
QUESTS = 18
local before = #PRINTED
check(on("QUEST_DETAIL") == "" and on("GOSSIP_SHOW") == "" and on("QUEST_GREETING") == "", "with two places left, new quests are left to you")
check(#PRINTED == before + 1 and PRINTED[#PRINTED]:find("quest log has 2 places left", 1, true), "said once: " .. PRINTED[#PRINTED])
GOSSIP_ACTIVE = { { questID = 3, isComplete = true } }
check(on("GOSSIP_SHOW") == "gossip hand in 3", "finished quests are still handed in, making room")
GOSSIP_ACTIVE = {}
QUESTS = 17
check(on("QUEST_DETAIL") == "accept", "with room again, it carries on")
QUESTS = 20
before = #PRINTED
on("QUEST_DETAIL")
check(PRINTED[#PRINTED]:find("no places left", 1, true), "a full log says so again")
-- Nearly full, at someone with no quest to take: not a word about the log.
QUESTS = 10
ns.LogTooFull()   -- room again, so the next "nearly full" would be said
QUESTS = 19
local offered, count = GOSSIP_AVAILABLE, GetNumAvailableQuests
GOSSIP_AVAILABLE = {}
GetNumAvailableQuests = function() return 0 end
before = #PRINTED
check(on("GOSSIP_SHOW") == "" and on("QUEST_GREETING") == "" and #PRINTED == before, "no quests offered: the quest log isn't mentioned")
GOSSIP_AVAILABLE = { { questID = 8, isTrivial = true } }
check(on("GOSSIP_SHOW") == "" and #PRINTED == before, "nor when only quests it leaves to you are offered")
GOSSIP_AVAILABLE, GetNumAvailableQuests = offered, count
check(on("GOSSIP_SHOW") == "" and #PRINTED == before + 1 and PRINTED[#PRINTED]:find("quest log has one place left", 1, true), "a quest it would take: then it says so")
SlashCmdList.SWIFTQUEST("room")
check(not ns.db.keepLogRoom and on("QUEST_DETAIL") == "accept", "/swiftquest room turns it off")
-- A game that won't say how full the log is: no holding back.
SlashCmdList.SWIFTQUEST("room")
C_QuestLog = nil
check(ns.QuestLogFree() == nil and on("QUEST_DETAIL") == "accept", "without a quest count, it accepts as before")
