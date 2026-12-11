-- 0.11.0: quest levels, coloured by difficulty, in quest givers' lists.
-- The game's side below copies the shape of Forever's own interface code
-- (wow-ui-source, forever branch): the gossip buttons' shared Setup, the
-- greeting panel's pool of title buttons, the quest log's title pool.
IsShiftKeyDown = function() return false end
C_GossipInfo = { GetActiveQuests = function() return {} end, GetAvailableQuests = function() return {} end }
GetNumActiveQuests = function() return 0 end
GetNumAvailableQuests = function() return 0 end

-- Difficulty: the game's answer per quest, and its colours for each answer.
Enum.RelativeContentDifficulty = { Trivial = 0, Easy = 1, Fair = 2, Difficult = 3, Impossible = 4 }
local COLORS = {
    [0] = { r = 0.5, g = 0.5, b = 0.5 },     -- grey
    [1] = { r = 0.25, g = 0.75, b = 0.25 },  -- green
    [2] = { r = 1, g = 0.82, b = 0 },        -- yellow
    [3] = { r = 1, g = 0.5, b = 0.25 },      -- orange
    [4] = { r = 1, g = 0.1, b = 0.1 },       -- red
}
DIFFICULTY = { [10] = 1, [11] = 2, [12] = 4, [13] = 0, [14] = 3 }
ELITE = { [12] = true }
LEVELS = { [10] = 18, [11] = 22, [12] = 30, [13] = 9, [14] = 25 }
C_PlayerInfo = { GetContentDifficultyQuestForPlayer = function(id) return DIFFICULTY[id] end }
GetDifficultyColor = function(d) return COLORS[d] end
C_QuestLog = {
    IsEliteQuest = function(id) return ELITE[id] == true end,
    GetQuestDifficultyLevel = function(id) return LEVELS[id] end,
    GetNumQuestLogEntries = function() return 5, 5 end,
}

-- A game button with its own font string, the way the game's templates
-- give one. Test-only helpers go on before the snapshot below.
local function FontString()
    local fs = CreateFrame("Frame")
    fs.GetStringHeight = function(self) return (self.__text and #self.__text > 60) and 28 or 14 end
    return fs
end
local function GameButton()
    local button = CreateFrame("Button")
    local fs = FontString()
    button.GetFontString = function() return fs end
    button.SetText = function(_, v) fs:SetText(v) end
    button.SetFormattedText = function(_, f, v) fs:SetText(f:format(v)) end
    button.Icon = CreateFrame("Frame")
    button.Icon.GetHeight = function() return 16 end
    button.SetHeight = function(self, h) rawset(self, "__height", h) end
    button.SetID = function(self, id) rawset(self, "__id", id) end
    button.GetID = function(self) return self.__id end
    return button, fs
end
-- The keys on a game button, so a test can say nothing was added.
local function Keys(t)
    local keys = {}
    for k in pairs(t) do if not tostring(k):match("^__") then keys[#keys + 1] = tostring(k) end end
    table.sort(keys)
    return table.concat(keys, ",")
end

-- Forever's gossip mixins: the buttons' own Setup calls the shared one by name.
NORMAL_QUEST_DISPLAY = "|cff000000%s|r"
GossipSharedAvailableQuestButtonMixin = {
    Setup = function(self, info) self:SetID(info.questID); self:SetFormattedText(NORMAL_QUEST_DISPLAY, info.title) end,
}
GossipSharedActiveQuestButtonMixin = {
    Setup = function(self, info) self:SetID(info.questID); self:SetFormattedText(NORMAL_QUEST_DISPLAY, info.title) end,
}
local function GossipSetup(button, info, active)
    -- Like GossipAvailableQuestButtonMixin:Setup in the game.
    local shared = active and GossipSharedActiveQuestButtonMixin or GossipSharedAvailableQuestButtonMixin
    shared.Setup(button, info)
end

-- The quest greeting's panel and pool.
local greetingButtons = {}
QuestFrameGreetingPanel = CreateFrame("Frame", "QuestFrameGreetingPanel")
QuestFrameGreetingPanel.titleButtonPool = { EnumerateActive = function() return pairs(greetingButtons) end }
GREETING = { active = { { title = "Report to Goldshire", questID = 10, level = 18 } },
    available = { { title = "The Defias Brotherhood", questID = 11, level = 22 } } }
GetActiveQuestID = function(i) return GREETING.active[i].questID end
GetActiveLevel = function(i) return GREETING.active[i].level end
GetAvailableQuestInfo = function(i) return false, 0, false, false, GREETING.available[i].questID end
GetAvailableLevel = function(i) return GREETING.available[i].level end
function QuestFrameGreetingPanel_OnShow()
    -- Like the game's: titles set, then each button's isActive and ID.
    for k in pairs(greetingButtons) do greetingButtons[k] = nil end
    for i, q in ipairs(GREETING.active) do
        local b = GameButton(); b:SetText(q.title); b:SetID(i); b.isActive = 1
        greetingButtons[b] = true
    end
    for i, q in ipairs(GREETING.available) do
        local b = GameButton(); b:SetText(q.title); b:SetID(i); b.isActive = 0
        greetingButtons[b] = true
    end
end
QuestFrameGreetingPanel:SetScript("OnShow", QuestFrameGreetingPanel_OnShow)

-- The quest log, with the level already in the title as Forever does it.
local logButtons = {}
QuestScrollFrame = { titleFramePool = { EnumerateActive = function() return pairs(logButtons) end } }
LOG_ADDS_LEVEL = true
function QuestLogQuests_Update()
    for k in pairs(logButtons) do logButtons[k] = nil end
    local b = CreateFrame("Button")
    b.Text = FontString()
    b.questID, b.info = 12, { difficultyLevel = 30, questID = 12 }
    b.Text:SetText((LOG_ADDS_LEVEL and "[30+] " or "") .. (LOG_TITLE or "Elite Stuff"))
    logButtons[b] = true
end

local ns = LoadAddon(ADDON_DIR, "SwiftQuest")
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end
Fire("ADDON_LOADED", "SwiftQuest")
Fire("PLAYER_LOGIN")
check(ns.db.questLevels == true, "quest levels start on")
check(ns.QuestLevelsHooked("gossipAvailable") and ns.QuestLevelsHooked("gossipActive") and ns.QuestLevelsHooked("greetingShow")
    and ns.QuestLevelsHooked("greetingRedraw") and ns.QuestLevelsHooked("questLog"), "every place is hooked")

-- Gossip: the level in front, in the game's colour for the quest.
local button, fs = GameButton()
local before = Keys(button)
GossipSetup(button, { questID = 11, questLevel = 22, title = "The Defias Brotherhood" })
check(fs:GetText() == "|cffffd100[22]|r |cff000000The Defias Brotherhood|r", "gossip: yellow [22] in front: " .. fs:GetText())
check(Keys(button) == before, "gossip: nothing is written onto the game's button: " .. Keys(button))
GossipSetup(button, { questID = 12, questLevel = 30, title = "Elite Stuff" })
check(fs:GetText():find("^|cffff1a1a%[30%+%]|r "), "gossip: an elite quest gets a + and red: " .. fs:GetText())
GossipSetup(button, { questID = 13, questLevel = 9, title = "Old News" }, true)
check(fs:GetText():find("^|cff808080%[9%]|r "), "gossip: a current quest too, grey when low: " .. fs:GetText())
GossipSetup(button, { questID = 10, questLevel = 18, title = "Easy" })
check(fs:GetText():find("^|cff40bf40%[18%]|r "), "gossip: green: " .. fs:GetText())
GossipSetup(button, { questID = 14, questLevel = 25, title = "Hard" })
check(fs:GetText():find("^|cffff8040%[25%]|r "), "gossip: orange: " .. fs:GetText())
-- The same button set up again: one tag, never two.
GossipSetup(button, { questID = 14, questLevel = 25, title = "Hard" })
GossipSetup(button, { questID = 14, questLevel = 25, title = "Hard" })
local _, tags = fs:GetText():gsub("%[25%]", "")
check(tags == 1, "gossip: set up again, still one level: " .. fs:GetText())

-- Without the game's answer per quest: its colour for the level, then our own rule.
C_PlayerInfo = nil
GetQuestDifficultyColor = function(level) return level >= 22 and COLORS[2] or COLORS[1] end
GossipSetup(button, { questID = 99, questLevel = 22, title = "X" })
check(fs:GetText():find("^|cffffd100%[22%]|r "), "fallback: the game's colour for the level: " .. fs:GetText())
GetQuestDifficultyColor = nil
GossipSetup(button, { questID = 99, questLevel = 28, title = "X" })   -- player is 22: 6 above
check(fs:GetText():find("^|cffff1a1a%[28%]|r "), "fallback: worked out here, red 5+ levels up: " .. fs:GetText())
GossipSetup(button, { questID = 99, questLevel = 5, title = "X" })
check(fs:GetText():find("^|cff808080%[5%]|r "), "fallback: grey far below: " .. fs:GetText())
C_PlayerInfo = { GetContentDifficultyQuestForPlayer = function(id) return DIFFICULTY[id] end }
GossipSetup(button, { questID = 99, questLevel = 0, title = "No level" })
check(fs:GetText() == "|cff000000No level|r", "no level known: the title as the game wrote it")

-- A longer title that would take another line: room is made out of a fight
-- (the game's rule), and in a fight the game's title is left as it was.
local long = string.rep("Long ", 9)   -- fits on one line, until the level goes in front
button.__height = nil
GossipSetup(button, { questID = 11, questLevel = 22, title = long })
check(fs:GetText():find("[22]", 1, true) and button.__height == 30, "a title that wraps: the row grows out of a fight: " .. tostring(button.__height))
IN_COMBAT = true
button.__height = nil
GossipSetup(button, { questID = 11, questLevel = 22, title = long })
check(fs:GetText() == "|cff000000" .. long .. "|r" and button.__height == nil, "in a fight: no resizing, the game's title stays")
IN_COMBAT = false

-- The quest greeting: current and offered quests.
QuestFrameGreetingPanel.__scripts.OnShow(QuestFrameGreetingPanel)
local texts, keysOK = {}, true
for b in pairs(greetingButtons) do
    texts[#texts + 1] = b:GetFontString():GetText()
    if Keys(b) ~= "GetFontString,GetID,Icon,SetFormattedText,SetHeight,SetID,SetText,isActive" then keysOK = false end
end
table.sort(texts)
check(#texts == 2 and texts[1] == "|cff40bf40[18]|r Report to Goldshire" and texts[2] == "|cffffd100[22]|r The Defias Brotherhood",
    "greeting: both lists get levels: " .. table.concat(texts, " / "))
check(keysOK, "greeting: nothing is written onto the game's buttons")
-- The game redraws an open greeting by calling the function by name.
QuestFrameGreetingPanel_OnShow()
local count = 0
for b in pairs(greetingButtons) do if b:GetFontString():GetText():find("^|cff") then count = count + 1 end end
check(count == 2, "greeting: a redraw gets them too")

-- The quest log: Forever shows the level itself, so it's left alone.
QuestLogQuests_Update()
local logButton = next(logButtons)
check(logButton.Text:GetText() == "[30+] Elite Stuff", "quest log: the game's own level is not doubled: " .. logButton.Text:GetText())
LOG_ADDS_LEVEL = false
QuestLogQuests_Update()
logButton = next(logButtons)
check(logButton.Text:GetText() == "|cffff1a1a[30+]|r Elite Stuff", "quest log: added only when the game leaves it out: " .. logButton.Text:GetText())
check(Keys(logButton) == "Text,info,questID", "quest log: nothing is written onto the game's button: " .. Keys(logButton))
-- The quest log's layout is the game's: a title that would need another
-- line is left as the game wrote it.
LOG_TITLE = string.rep("Quest ", 8) .. "Ok"   -- 50 letters: fits, until 19 more go in front
QuestLogQuests_Update()
logButton = next(logButtons)
check(logButton.Text:GetText() == LOG_TITLE, "quest log: never made to wrap: " .. logButton.Text:GetText())
LOG_TITLE = nil

-- The toggle: off takes the levels away from what's open now, on puts them back.
local gb, gfs = GameButton()
gb.__shown = true
GossipSetup(gb, { questID = 11, questLevel = 22, title = "Shown Now" })
check(gfs:GetText():find("[22]", 1, true), "an open list has its level")
SlashCmdList.SWIFTQUEST("levels")
check(ns.db.questLevels == false and gfs:GetText() == "|cff000000Shown Now|r", "/swiftquest levels: off, and the open list loses them now: " .. gfs:GetText())
check(PRINTED[#PRINTED]:find("Quest levels off", 1, true), "it says so")
GossipSetup(gb, { questID = 11, questLevel = 22, title = "Shown Now" })
check(gfs:GetText() == "|cff000000Shown Now|r", "off: newly drawn lists have none")
SlashCmdList.SWIFTQUEST("levels")
check(ns.db.questLevels == true and gfs:GetText() == "|cffffd100[22]|r |cff000000Shown Now|r", "on again: back on the open list now: " .. gfs:GetText())
check(PRINTED[#PRINTED]:find("Quest levels on", 1, true), "and says so")

-- The Options row does the same, quietly.
SlashCmdList.SWIFTQUEST("")
local row
for _, f in ipairs(Frames()) do
    if rawget(f, "Refresh") and f.label then
        f.Refresh()
        if f.label:GetText() and f.label:GetText():find("quest levels", 1, true) then row = f end
    end
end
check(row ~= nil, "the options have a quest levels row")
local said = #PRINTED
row.__scripts.OnClick(row)
check(ns.db.questLevels == false and gfs:GetText() == "|cff000000Shown Now|r" and #PRINTED == said, "the row turns it off, now, without a chat line")
row.__scripts.OnClick(row)
check(ns.db.questLevels == true and gfs:GetText():find("[22]", 1, true), "and on again")

-- A game without these windows: no hooks, no errors.
check(not ns.QuestLevelsHooked("nothing"), "an unknown place is not hooked")
