-- The game's side: what a quest giver offers, and what gets pressed.
SHIFT = false
PRESSED = {}
local function press(what) PRESSED[#PRESSED + 1] = what end
IsShiftKeyDown = function() return SHIFT end
GOSSIP_ACTIVE, GOSSIP_AVAILABLE = {}, {}
C_GossipInfo = {
    GetActiveQuests = function() return GOSSIP_ACTIVE end,
    GetAvailableQuests = function() return GOSSIP_AVAILABLE end,
    SelectActiveQuest = function(id) press("gossip hand in " .. id) end,
    SelectAvailableQuest = function(id) press("gossip open " .. id) end,
}
GREETING_ACTIVE, GREETING_AVAILABLE = {}, {}   -- lists of { complete = } and { trivial =, repeatable = }
GetNumActiveQuests = function() return #GREETING_ACTIVE end
GetActiveTitle = function(i) return "Quest " .. i, GREETING_ACTIVE[i].complete end
SelectActiveQuest = function(i) press("greeting hand in " .. i) end
GetNumAvailableQuests = function() return #GREETING_AVAILABLE end
GetAvailableQuestInfo = function(i) local q = GREETING_AVAILABLE[i]; return q.trivial or false, 1, q.repeatable or false end
SelectAvailableQuest = function(i) press("greeting open " .. i) end
AUTO_ACCEPTED, COMPLETABLE, COST, CHOICES = false, true, 0, 0
QuestGetAutoAccept = function() return AUTO_ACCEPTED end
AcknowledgeAutoAcceptQuest = function() press("acknowledge") end
AcceptQuest = function() press("accept") end
IsQuestCompletable = function() return COMPLETABLE end
GetQuestMoneyToGet = function() return COST end
CompleteQuest = function() press("continue") end
GetNumQuestChoices = function() return CHOICES end
GetQuestReward = function(choice) press("take reward " .. tostring(choice)) end

local ns = LoadAddon(ADDON_DIR, "SwiftQuest")
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end
-- Fires an event and returns what the addon pressed in response.
local function on(event)
    PRESSED = {}
    Fire(event)
    return table.concat(PRESSED, ", ")
end

Fire("QUEST_DETAIL")
check(#PRESSED == 0, "before its settings load, it presses nothing")
Fire("ADDON_LOADED", "SwiftQuest")
check(ns.db.accept and ns.db.turnIn and ns.db.skipTrivial and ns.db.skipRepeatable, "settings start with everything on")

check(on("QUEST_DETAIL") == "accept", "a quest that is offered is accepted")
AUTO_ACCEPTED = true
check(on("QUEST_DETAIL") == "acknowledge", "a quest the game already gave is acknowledged, not accepted twice")
AUTO_ACCEPTED = false

check(on("QUEST_PROGRESS") == "continue", "a finished quest is continued to its rewards")
COMPLETABLE = false
check(on("QUEST_PROGRESS") == "", "an unfinished quest is left alone")
COMPLETABLE, COST = true, 5000
check(on("QUEST_PROGRESS") == "", "a quest that asks for money is never paid for automatically")
COST = 0

check(on("QUEST_COMPLETE") == "take reward 1", "a quest with no choice of reward is completed")
CHOICES = 1
check(on("QUEST_COMPLETE") == "take reward 1", "so is one with a single reward")
CHOICES = 3
check(on("QUEST_COMPLETE") == "", "a quest with a choice of rewards waits for the player to choose")
CHOICES = 0

-- a conversation that lists quests
GOSSIP_ACTIVE = { { questID = 11, isComplete = false }, { questID = 12, isComplete = true } }
GOSSIP_AVAILABLE = { { questID = 21 } }
check(on("GOSSIP_SHOW") == "gossip hand in 12", "in a conversation, a finished quest is handed in first")
GOSSIP_ACTIVE = { { questID = 11, isComplete = false } }
check(on("GOSSIP_SHOW") == "gossip open 21", "then a new quest is opened")
GOSSIP_AVAILABLE = { { questID = 31, isTrivial = true }, { questID = 32, repeatable = true }, { questID = 33 } }
check(on("GOSSIP_SHOW") == "gossip open 33", "low-level and repeatable quests are passed over")
GOSSIP_AVAILABLE = { { questID = 31, isTrivial = true } }
check(on("GOSSIP_SHOW") == "", "and if those are all there is, nothing is pressed")
SlashCmdList.SWIFTQUEST("lowlevel")
check(on("GOSSIP_SHOW") == "gossip open 31", "/swiftquest lowlevel lets low-level quests through")
SlashCmdList.SWIFTQUEST("lowlevel")
GOSSIP_ACTIVE, GOSSIP_AVAILABLE = {}, {}
check(on("GOSSIP_SHOW") == "", "a conversation with no quests is left alone")

-- a quest giver with only a list of quests
GREETING_ACTIVE = { { complete = false }, { complete = true } }
GREETING_AVAILABLE = { { trivial = true }, { repeatable = true }, {} }
check(on("QUEST_GREETING") == "greeting hand in 2", "at a quest giver's list, a finished quest is handed in first")
GREETING_ACTIVE = {}
check(on("QUEST_GREETING") == "greeting open 3", "then the first suitable new quest is opened")
SlashCmdList.SWIFTQUEST("repeatable")
check(on("QUEST_GREETING") == "greeting open 2", "/swiftquest repeatable lets repeatable quests through")
SlashCmdList.SWIFTQUEST("repeatable")

-- A quest it opens but then has to leave (a group quest, one that costs
-- money) is skipped in the list for a while: no loop on a controller.
GetSuggestedGroupNum = function() return 3 end
GOSSIP_ACTIVE, GOSSIP_AVAILABLE = {}, { { questID = 41 }, { questID = 42 } }
check(on("GOSSIP_SHOW") == "gossip open 41", "a new quest is opened from the list")
local said = #PRINTED
check(on("QUEST_DETAIL") == "" and #PRINTED == said + 1 and PRINTED[#PRINTED]:find("left to you", 1, true), "a group quest isn't accepted, and it says it's left to you")
GetSuggestedGroupNum = function() return 0 end
check(on("GOSSIP_SHOW") == "gossip open 42", "talking again opens the next quest, not the same one")
GOSSIP_AVAILABLE = { { questID = 41 } }
check(on("GOSSIP_SHOW") == "", "with only that one left, the list is left to the player")
NOW = NOW + 601
check(on("GOSSIP_SHOW") == "gossip open 41", "after a while it tries it again")
GOSSIP_AVAILABLE = {}
GOSSIP_ACTIVE = { { questID = 51, isComplete = true } }
COST = 5000
check(on("GOSSIP_SHOW") == "gossip hand in 51" and on("QUEST_PROGRESS") == "", "a hand-in that costs money is opened but not paid")
check(on("GOSSIP_SHOW") == "", "and isn't opened again each time you talk")
COST = 0
GOSSIP_ACTIVE = { { questID = 52, isComplete = true } }
check(on("GOSSIP_SHOW") == "gossip hand in 52" and on("QUEST_PROGRESS") == "continue", "an ordinary hand-in carries on")
GOSSIP_ACTIVE = {}
GetSuggestedGroupNum = nil

SHIFT = true
check(on("QUEST_DETAIL") == "" and on("QUEST_PROGRESS") == "" and on("QUEST_COMPLETE") == "" and on("QUEST_GREETING") == "", "holding Shift leaves everything to the player")
SHIFT = false

SlashCmdList.SWIFTQUEST("accept")
check(on("QUEST_DETAIL") == "" and on("QUEST_GREETING") == "" and on("QUEST_PROGRESS") == "continue", "/swiftquest accept turns accepting off, and handing in carries on")
SlashCmdList.SWIFTQUEST("accept")
SlashCmdList.SWIFTQUEST("turnin")
check(on("QUEST_PROGRESS") == "" and on("QUEST_COMPLETE") == "" and on("QUEST_DETAIL") == "accept", "/swiftquest turnin turns handing in off, and accepting carries on")
SlashCmdList.SWIFTQUEST("turnin")

-- options window
-- "How to use": first, once, for a new player (HowTo.lua).
do
    local page
    local function Heads() local all = {} for _, s in ipairs(page.steps) do local t = s.head:GetText() if t and t ~= "" then all[#all + 1] = t end end return table.concat(all, " / ") end
    local function Close() page:Hide(); page.__scripts.OnHide(page) end      -- the game says so when a window closes
    check(ns.db.howToDue == true, "how to use: due for a new install")
    SlashCmdList.SWIFTQUEST("")
    page = ns.howToPage
    check(page and page:IsShown() and not SwiftQuestOptions:IsShown() and not ns.db.howToDue, "how to use: first, before the options")
    check(Heads() == "Just talk to quest givers / Want to read a quest first? / You always choose the reward / A quest wasn't accepted? / A yellow ! above an enemy", "how to use: its steps: " .. Heads())
    check(page.steps[4].text:GetText():find("low-level (gray), repeatable and group quests", 1, true), "how to use: which quests are left to you")
    Close()
    check(SwiftQuestOptions:IsShown(), "how to use: Got it goes on to the options")
    local old = {}
    for _, key in ipairs({ "accept", "skipTrivial", "skipRepeatable", "skipGroup", "questMobs", "rewardHelper" }) do old[key] = ns.db[key]; ns.db[key] = false end
    ns.db.skipGroup = true
    local padUI = ns.PadHints.PadUI
    ns.PadHints.PadUI = function() return true end
    SwiftQuestOptions.how.__scripts.OnClick(SwiftQuestOptions.how)
    check(page:IsShown() and page.steps[1].text:GetText():find("Accepting is switched off", 1, true) and page.steps[2].text:GetText():find("Tick Paused", 1, true)
        and page.steps[4].text:GetText():find("leaves group quests", 1, true), "how to use: follows the settings and the controller")
    ns.PadHints.PadUI = padUI
    for key, value in pairs(old) do ns.db[key] = value end
    Close()
    SlashCmdList.SWIFTQUEST("")
    check(not ns.OptionsShown() and not page:IsShown(), "how to use: closed, both")
end
SlashCmdList.SWIFTQUEST("")
check(SwiftQuestOptions:IsShown(), "/swiftquest opens the options")
local rows = {}
for _, f in ipairs(Frames()) do
    if rawget(f, "Refresh") and f.__scripts.OnClick then rows[#rows + 1] = f end
end
check(table.remove(rows, 1) == SwiftQuestOptions.class and #rows == 10, "the options have Class quests and ten switches")
for index, key in ipairs({ "accept", "turnIn", "skipTrivial", "skipRepeatable" }) do
    rows[index + 1].__scripts.OnClick(rows[index + 1])
    local off = not ns.db[key]
    rows[index + 1].__scripts.OnClick(rows[index + 1])
    assert(off and ns.db[key], key)
end
check(true, "each one switches its setting off and on")

-- 0.10.x: the window fits its text (a bigger text size or a handheld's
-- scaling): wider for a long row, taller for a hint that wraps more.
do
    local window = SwiftQuestOptions
    window.SetWidth = function(self, w) self.__width = w end
    window.SetHeight = function(self, h) self.__height = h end
    check(ns.FitOptions() == 300 and window.__width == 328 and window.__height == 428,
        "short lines: the window keeps its usual size")
    rows[7].label.GetStringWidth = function() return 400 end
    window.hint.GetStringHeight = function() return 60 end
    local hintWidth
    window.hint.SetWidth = function(_, w) hintWidth = w end
    check(ns.FitOptions() == 434 and window.__width == 462 and hintWidth == 430,
        "a long row widens the rows, the window and the hint: " .. tostring(window.__width))
    check(window.__height == 464, "a hint on more lines makes the window taller: " .. tostring(window.__height))
    rows[7].label.GetStringWidth = nil
    window.hint.GetStringHeight = nil
    window.hint.SetWidth = nil
    ns.FitOptions()
end

-- 0.10.0: "Paused for this session" at the top, the same as the key.
do
    local pause = rows[1]
    local title
    for _, f in ipairs(Frames()) do
        if f.__text and f.__text == "SwiftQuest" then title = f end
    end
    check(not ns.paused and title and title:GetText() == "SwiftQuest", "not paused: the title just says SwiftQuest")
    pause.__scripts.OnClick(pause)
    check(ns.paused and title:GetText():find("Paused", 1, true) and PRINTED[#PRINTED]:find("Paused:", 1, true),
        "the top row pauses SwiftQuest, says so in chat and in the title: " .. title:GetText())
    SwiftQuest_TogglePause()
    check(not ns.paused and title:GetText() == "SwiftQuest", "the Pause key resumes it, and the title follows")
    SlashCmdList.SWIFTQUEST("pause")
    check(ns.paused and title:GetText():find("Paused", 1, true), "so does /swiftquest pause")
    pause.__scripts.OnClick(pause)
    check(not ns.paused, "and the row resumes it")
end
SwiftQuest_OnAddonCompartmentClick()
check(not SwiftQuestOptions:IsShown(), "the minimap addon list entry toggles the options")
SlashCmdList.SWIFTQUEST("help")

-- the game behaving differently must stop it cleanly, once
IsQuestCompletable = function() error("something this client does differently") end
local printedBefore = #PRINTED
local ok = pcall(Fire, "QUEST_PROGRESS")
check(ok and #PRINTED == printedBefore + 1 and PRINTED[#PRINTED]:find("Stopped after a problem (noted in /swiftquest errors). /reload to start it again.", 1, true) ~= nil,
    "a surprise from the game: one plain line in chat, with how to start again: " .. tostring(PRINTED[#PRINTED]))
check(type(SwiftQuestDB.errorLog) == "table" and #SwiftQuestDB.errorLog == 1 and SwiftQuestDB.errorLog[1].where == "QUEST_PROGRESS"
    and SwiftQuestDB.errorLog[1].message:find("something this client does differently", 1, true), "and the error is noted for /swiftquest errors")
check(on("QUEST_DETAIL") == "" and #PRINTED == printedBefore + 1, "and it then stops pressing anything, without repeating itself")

-- The controller's B button closes the addon's windows while they are shown.
do
    local bound = {}
    SetOverrideBinding = function(owner, _, key, command) bound[owner] = { key = key, command = command } end
    ClearOverrideBindings = function(owner) bound[owner] = nil end
    local w = CreateFrame("Frame", "PadCloseTestWindow", UIParent)
    w.HookScript = function(self, event, fn)
        local previous = self.__scripts[event]
        self.__scripts[event] = previous and function(...) previous(...); fn(...) end or fn
    end
    w:Hide()
    ns.CloseWithPadB(w, "PadCloseTestWindow")
    w:Show(); w.__scripts.OnShow(w)
    check(bound[w] and bound[w].key == "PAD2" and bound[w].command == "CLICK PadCloseTestWindowPadClose:LeftButton",
        "while a window is shown, the controller's B button is set to close it")
    w.padClose.__scripts.OnClick(w.padClose)
    check(not w:IsShown(), "pressing B closes it")
    w.__scripts.OnHide(w)
    check(bound[w] == nil, "and B gets its usual job back once it is closed")
end

-- When a fight starts, B is handed back at once, even with the window open.
do
    local bound = {}
    SetOverrideBinding = function(owner, _, key) bound[owner] = key end
    ClearOverrideBindings = function(owner) bound[owner] = nil end
    local w = CreateFrame("Frame", "PadFightTestWindow", UIParent)
    w.HookScript = function(self, event, fn)
        local previous = self.__scripts[event]
        self.__scripts[event] = previous and function(...) previous(...); fn(...) end or fn
    end
    w.GetName = function() return "PadFightTestWindow" end
    w:Hide()
    ns.CloseWithPadB(w, "PadFightTestWindow")
    w:Show(); w.__scripts.OnShow(w)
    check(bound[w] == "PAD2", "with the window open, B closes it")
    Fire("PLAYER_REGEN_DISABLED")
    check(bound[w] == nil, "when a fight starts, B is handed back at once")
    Fire("PLAYER_REGEN_ENABLED")
    check(bound[w] == "PAD2", "and borrowed again once the fight is over")
    w:Hide(); w.__scripts.OnHide(w)
end

-- 0.4.0: one-quest givers, group quests, full bags, pause.
do
    -- A fresh copy, as after a new login (an earlier test deliberately
    -- made the first one stop itself for the session).
    local ns = LoadAddon(ADDON_DIR, "SwiftQuest")
    Fire("ADDON_LOADED", "SwiftQuest")
    QUEST_ID = 77
    QUEST_KIND = {}   -- questID -> { trivial, repeatable, tagName }
    C_QuestLog = {
        IsQuestTrivial = function(id) return QUEST_KIND[id] and QUEST_KIND[id].trivial or false end,
        IsRepeatableQuest = function(id) return QUEST_KIND[id] and QUEST_KIND[id].repeatable or false end,
        GetQuestTagInfo = function(id)
            local k = QUEST_KIND[id]
            if k and (k.tag or k.tagID or k.elite ~= nil) then return { tagName = k.tag, tagID = k.tagID, isElite = k.elite } end
        end,
    }
    GetQuestID = function() return QUEST_ID end
    GROUP_SIZE = 0
    GetSuggestedGroupNum = function() return GROUP_SIZE end
    QuestGetAutoAccept = function() return false end
    check(on("QUEST_DETAIL") == "accept", "(an ordinary quest is accepted)")
    QUEST_KIND[77] = { trivial = true }
    check(on("QUEST_DETAIL") == "", "a low-level quest opened straight away is now left to you")
    QUEST_KIND[77] = { repeatable = true }
    check(on("QUEST_DETAIL") == "", "so is a repeatable one")
    QUEST_KIND[77] = { tag = "Elite" }
    check(on("QUEST_DETAIL") == "", "and an elite one")
    -- A German client: the tag's name is translated, so the tag's number
    -- and the elite flag say it instead.
    QUEST_KIND[77] = { tag = "Gruppe", tagID = 1 }
    check(on("QUEST_DETAIL") == "", "a group quest is known by its tag number on a German client")
    QUEST_KIND[77] = { tag = "Verlies", tagID = 81 }
    check(on("QUEST_DETAIL") == "", "so is a dungeon quest")
    for _, id in ipairs({ 41, 62, 85, 88, 89 }) do
        QUEST_KIND[77] = { tag = "Schlachtzug", tagID = id }
        check(on("QUEST_DETAIL") == "", "and tag number " .. id)
    end
    QUEST_KIND[77] = { tag = "Elitegegner", elite = false, tagID = 0 }
    check(on("QUEST_DETAIL") == "", "(the English word still counts: 'elite' in Elitegegner)")
    QUEST_KIND[77] = { tag = "Gruppenaufgabe", elite = true }
    check(on("QUEST_DETAIL") == "", "a quest the game marks elite is a group quest whatever its name")
    QUEST_KIND[77] = { tag = "Berufe", tagID = 267, elite = false }
    check(on("QUEST_DETAIL") == "accept", "another tag number, not elite, with no group word, is accepted")
    QUEST_KIND[77] = nil
    GROUP_SIZE = 5
    check(on("QUEST_DETAIL") == "", "and one suggesting a group")
    -- A one-quest giver's group quest: said once per quest, not silently skipped.
    QUEST_ID = 90
    GetTitleText = function() return "The Defias Brotherhood" end
    local said = #PRINTED
    check(on("QUEST_DETAIL") == "" and #PRINTED == said + 1
        and PRINTED[#PRINTED]:find("The Defias Brotherhood is left to you (it's meant for a group).", 1, true), "a group quest opened straight away says it's left to you")
    check(on("QUEST_DETAIL") == "" and #PRINTED == said + 1, "once: talking again stays quiet")
    QUEST_ID, GetTitleText = 77, nil
    SlashCmdList.SWIFTQUEST("group")
    check(on("QUEST_DETAIL") == "accept", "/swiftquest group takes group quests again")
    SlashCmdList.SWIFTQUEST("group")
    GROUP_SIZE = 0
    -- Full bags at a turn-in.
    FREE = { [0] = 0, 0, 0, 0, 0 }
    C_Container = C_Container or {}
    C_Container.GetContainerNumFreeSlots = function(bag) return FREE[bag] or 0, 0 end
    C_Container.GetContainerNumSlots = function() return 0 end
    C_Container.GetContainerItemInfo = function() return nil end
    GetNumQuestRewards = function() return 1 end
    GetQuestItemInfo = function() return "Westfall Stew", "icon", 1 end
    GetQuestItemLink = function() return "item:733" end
    GetTitleText = function() return "Westfall Stew" end
    GetNumQuestChoices = function() return 0 end
    C_AddOns = C_AddOns or {}
    C_AddOns.IsAddOnLoaded = function() return false end
    local said = #PRINTED
    check(on("QUEST_COMPLETE") == "", "with no room for the reward, it doesn't try to hand in")
    check(PRINTED[#PRINTED]:find("No room in your bags for the reward from Westfall Stew (needs 1 free slot, you have 0)", 1, true),
        "and says how much room is needed: " .. PRINTED[#PRINTED])
    C_AddOns.IsAddOnLoaded = function(name) return name == "JunkMate" end
    said = #PRINTED
    check(on("QUEST_COMPLETE") == "" and #PRINTED == said, "with JunkMate installed it stays quiet (JunkMate offers to make room)")
    FREE[0] = 1
    check(on("QUEST_COMPLETE") == "take reward 1", "with room, it hands in")
    -- Pause.
    SlashCmdList.SWIFTQUEST("pause")
    check(on("QUEST_DETAIL") == "" and on("QUEST_COMPLETE") == "", "paused, it leaves everything to you")
    SwiftQuest_TogglePause()
    check(on("QUEST_DETAIL") == "accept", "and the key binding resumes it")
    -- Welcome once.
    said = #PRINTED
    Fire("PLAYER_LOGIN")
    local again = #PRINTED
    Fire("PLAYER_LOGIN")
    check(#PRINTED == again, "the welcome line is said only once")
    SlashCmdList.SWIFTQUEST("debug")
    check(PRINTED[#PRINTED]:find("accept true", 1, true), "/swiftquest debug prints the settings")
end


-- When the client has Enum.QuestTag, its numbers are used (a fresh copy,
-- asked directly, so it changes nothing for the tests above).
do
    local savedEnum = Enum.QuestTag
    Enum.QuestTag = { Group = 1, PvP = 41, Raid = 62, Dungeon = 501, Heroic = 85, Raid10 = 88, Raid25 = 89 }
    local fresh = LoadAddon(ADDON_DIR, "SwiftQuest")
    QUEST_KIND[78] = { tag = "Verlies", tagID = 501 }
    QUEST_KIND[79] = { tag = "Verlies", tagID = 81 }
    local _, _, g501 = fresh.QuestKind(78)
    local _, _, g81 = fresh.QuestKind(79)
    check(g501 == true and g81 == nil, "the client's own Enum.QuestTag numbers are used when it has them")
    QUEST_KIND[78], QUEST_KIND[79] = nil, nil
    Enum.QuestTag = savedEnum
end

-- What a controller can't do is said, with what to do instead.
do
    local was = ns.PadHints.PadUI
    local function Pad(on) ns.PadHints.PadUI = function() return on end end
    Pad(true); ns.RefreshOptions()
    check(SwiftQuestOptions.hint:GetText():find("tick Paused", 1, true), "controller: a quest by hand is Paused, not Shift")
    Pad(false); ns.RefreshOptions()
    check(SwiftQuestOptions.hint:GetText():find("^Hold Shift"), "mouse: it's Shift")
    Pad(true); ns.ShowErrorCopy()
    local copy, focus = _G.SwiftQuestErrorCopy, 0
    copy.box.SetFocus = function() focus = focus + 1 end
    ns.ShowErrorCopy()
    check(copy.how:GetText():find("takes a keyboard", 1, true) and copy.how:GetText():find("screenshot", 1, true) and focus == 0,
        "controller: the bug report page says copying takes a keyboard, and doesn't open one over itself")
    Pad(false); ns.ShowErrorCopy()
    check(copy.how:GetText():find("Press Ctrl+C", 1, true) and focus == 1, "mouse: the bug report page as before")
    copy:Hide()
    ns.PadHints.PadUI = was
end
