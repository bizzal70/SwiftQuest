local addonName, ns = ...

-- Quest levels: "[23] The Defias Brotherhood" in a quest giver's list, the
-- level in the colour the game gives quests (grey, green, yellow, orange,
-- red), with "+" for an elite quest, so you can tell at a glance what's
-- worth taking.
--
-- Where (read from the game's own interface code, forever branch):
-- - Quest givers' lists: the gossip window (GossipFrame) and the quest
--   greeting (QuestFrameGreetingPanel) show plain titles. Those get levels.
-- - The quest log (QuestMapFrame) and the objective tracker already show
--   "[23+] Title" in the difficulty colour on Forever (the game's Camelot
--   QuestUtilsOverrides.GetQuestTitlePrefix). Nothing is added there; the
--   quest log is only watched in case a client build stops doing it.
--
-- Safety with the gamepad UI: the game's controller navigation breaks when
-- an addon taints its frames. So this only ever:
-- - hooks with hooksecurefunc / HookScript (the game's code runs first,
--   untouched, and ours after it),
-- - changes the text of the font string the game already uses,
-- - keeps what it knows about each button in a local table (weak keys),
--   never as a field on the game's buttons,
-- - never calls the game's own refresh functions, and never resizes in a
--   fight. If a longer title would need more room and it can't safely make
--   room, the game's text is put back.

-- A value the client may withhold cannot be used.
local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- Each button we have written on: { fs, questID, level, kind, base, ours }.
-- `base` is the game's own text, `ours` what we put over it.
local decorated = setmetatable({}, { __mode = "k" })

-- The game's quest colours, used when the game's own colour functions
-- aren't there (its QuestDifficultyColors).
local OWN_COLORS = {
    impossible = { 1.00, 0.10, 0.10 },
    verydifficult = { 1.00, 0.50, 0.25 },
    difficult = { 1.00, 0.82, 0.00 },
    standard = { 0.25, 0.75, 0.25 },
    trivial = { 0.50, 0.50, 0.50 },
}

local function Number(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok and Usable(value) and type(value) == "number" then return value end
end

local function RGB(color)
    if type(color) ~= "table" then return nil end
    local r, g, b = color.r, color.g, color.b
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then return r, g, b end
end

-- The colour the game would give this quest: its own answer for the quest
-- first (what the quest log uses), then its colour for the level, then the
-- same rule worked out here.
local function QuestColor(questID, level)
    local info = C_PlayerInfo
    if questID and info and info.GetContentDifficultyQuestForPlayer and GetDifficultyColor then
        local ok, difficulty = pcall(info.GetContentDifficultyQuestForPlayer, questID)
        if ok and Usable(difficulty) and difficulty ~= nil then
            local okColor, color = pcall(GetDifficultyColor, difficulty)
            local r, g, b = RGB(okColor and color)
            if r then return r, g, b end
        end
    end
    if GetQuestDifficultyColor then
        local ok, color = pcall(GetQuestDifficultyColor, level)
        local r, g, b = RGB(ok and color)
        if r then return r, g, b end
    end
    local mine = Number(UnitEffectiveLevel, "player") or Number(UnitLevel, "player")
    if not mine then return nil end
    local green = Number(UnitQuestTrivialLevelRange, "player") or Number(GetQuestGreenRange, "player") or 8
    local gap = level - mine
    local name
    if gap >= 5 then name = "impossible"
    elseif gap >= 3 then name = "verydifficult"
    elseif gap >= -2 then name = "difficult"
    elseif -gap <= green then name = "standard"
    else name = "trivial" end
    return unpack(OWN_COLORS[name])
end

-- Elite, as the game's own quest log decides it (C_QuestLog.IsEliteQuest),
-- or the quest's tag where that isn't there.
local function IsElite(questID)
    local log = C_QuestLog
    if not (questID and log) then return false end
    if log.IsEliteQuest then
        local ok, elite = pcall(log.IsEliteQuest, questID)
        if ok and Usable(elite) then return elite == true end
    end
    if log.GetQuestTagInfo then
        local ok, tag = pcall(log.GetQuestTagInfo, questID)
        if ok and type(tag) == "table" and Usable(tag.isElite) then return tag.isElite == true end
    end
    return false
end

-- "[23]" or "[30+]" in the quest's colour, or nil without a level.
function ns.QuestLevelTag(questID, level)
    if not (Usable(level) and type(level) == "number" and level > 0) then return nil end
    local text = "[" .. level .. (IsElite(questID) and "+" or "") .. "]"
    local r, g, b = QuestColor(questID, level)
    if not r then return text end
    local function Hex(v) return string.format("%02x", math.floor(math.max(0, math.min(1, v)) * 255 + 0.5)) end
    return "|cff" .. Hex(r) .. Hex(g) .. Hex(b) .. text .. "|r"
end

-- The game (or another addon) already shows this level in the title.
local function HasLevel(text, level)
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return plain:find("[" .. level .. "]", 1, true) or plain:find("[" .. level .. "+]", 1, true)
end

local function Height(fs)
    local ok, value = pcall(fs.GetStringHeight, fs)
    return ok and tonumber(value) or 0
end

-- Room for a title that now takes another line: quest givers' buttons are
-- sized from their text (the game's own rule: text height + 2, at least the
-- icon's height). Never in a fight; the quest log's layout is the game's.
local function MakeRoom(button, fs, kind)
    if kind == "log" then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    local icon = button.Icon
    local iconHeight = 0
    if icon and icon.GetHeight then
        local ok, value = pcall(icon.GetHeight, icon)
        iconHeight = ok and tonumber(value) or 0
    end
    button:SetHeight(math.max(Height(fs) + 2, iconHeight))
    return true
end

-- Puts the level in front of the game's text on one button, or takes it
-- away when the setting is off.
local function Apply(button, fs, questID, level, kind)
    if not (button and fs and fs.GetText and ns.db) then return end
    local text = fs:GetText()
    if not (Usable(text) and type(text) == "string" and text ~= "") then return end
    local state = decorated[button]
    local base = (state and state.ours and text == state.ours) and state.base or text
    state = { fs = fs, questID = questID, level = level, kind = kind, base = base }
    decorated[button] = state
    local tag = ns.db.questLevels and Usable(level) and type(level) == "number" and not HasLevel(base, level)
        and ns.QuestLevelTag(questID, level)
    if not tag then
        if text ~= base then fs:SetText(base) end
        return
    end
    local ours = tag .. " " .. base
    if text == ours then state.ours = ours; return end
    local before = Height(fs)
    fs:SetText(ours)
    if Height(fs) > before and not MakeRoom(button, fs, kind) then
        -- No safe way to make room: the game's title, as it was.
        fs:SetText(base)
        return
    end
    state.ours = ours
end

local function Get(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

local function DifficultyLevel(questID)
    if not (questID and C_QuestLog) then return nil end
    return Number(C_QuestLog.GetQuestDifficultyLevel, questID)
end

-- The gossip window: one button per quest, set up by the game's Setup.
local function GossipButton(button, info)
    if type(info) ~= "table" then return end
    local fs = button.GetFontString and button:GetFontString()
    local questID = Usable(info.questID) and info.questID or nil
    local level = Usable(info.questLevel) and info.questLevel or nil
    if not (type(level) == "number" and level > 0) then level = DifficultyLevel(questID) end
    Apply(button, fs, questID, level, "gossip")
end

-- The quest greeting: the game's pool of title buttons, current quests
-- (isActive 1) then the ones on offer, each with its index as its ID.
local function GreetingButtons()
    local panel = QuestFrameGreetingPanel
    local pool = panel and panel.titleButtonPool
    if not (pool and pool.EnumerateActive) then return end
    for button in pool:EnumerateActive() do
        local index = button.GetID and button:GetID()
        if index and index > 0 then
            local questID, level
            if button.isActive == 1 then
                questID = Get(GetActiveQuestID, index)
                level = Number(GetActiveLevel, index)
            else
                questID = select(5, Get(GetAvailableQuestInfo, index))
                level = Number(GetAvailableLevel, index)
            end
            if not Usable(questID) then questID = nil end
            if not (level and level > 0) then level = DifficultyLevel(questID) end
            Apply(button, button.GetFontString and button:GetFontString(), questID, level, "greeting")
        end
    end
end

-- The quest log's title buttons: on Forever the game already shows the
-- level, so this normally finds it there and leaves the title alone.
local function QuestLogButtons()
    local scroll = QuestScrollFrame
    local pool = scroll and scroll.titleFramePool
    if not (pool and pool.EnumerateActive) then return end
    for button in pool:EnumerateActive() do
        local questID = button.questID
        if Usable(questID) and questID then
            local info = button.info
            local level = type(info) == "table" and Usable(info.difficultyLevel) and info.difficultyLevel or nil
            if not (type(level) == "number" and level > 0) then level = DifficultyLevel(questID) end
            Apply(button, button.Text, questID, level, "log")
        end
    end
end

-- When the gossip buttons can't be hooked: walk the list once it's drawn.
local function GossipListNow()
    local panel = GossipFrame and GossipFrame.GreetingPanel
    local box = panel and panel.ScrollBox
    if not (box and box.ForEachFrame) then return end
    box:ForEachFrame(function(button, elementData)
        if type(elementData) == "table" and (elementData.activeQuestButton or elementData.availableQuestButton) then
            GossipButton(button, elementData.info)
        end
    end)
end

-- Hooks, each put in once, as soon as the game's part for it exists.
local hooked = {}
local function Hook(key, install)
    if hooked[key] then return end
    local ok, done = pcall(install)
    if ok and done then hooked[key] = true end
end

local function Try(where, fn, ...)
    if ns.Try then return ns.Try(where, fn, ...) end
    return pcall(fn, ...)
end

local function InstallHooks()
    -- The gossip quest buttons: Forever's buttons call the shared Setup by
    -- name (GossipSharedAvailableQuestButtonMixin.Setup(self, info)), so a
    -- hook there sees every button the list draws, including the one the
    -- list measures rows with, which keeps the rows' heights right.
    for key, mixinName in pairs({ gossipAvailable = "GossipSharedAvailableQuestButtonMixin",
            gossipActive = "GossipSharedActiveQuestButtonMixin" }) do
        Hook(key, function()
            local mixin = _G[mixinName]
            if not (type(mixin) == "table" and type(mixin.Setup) == "function") then return false end
            hooksecurefunc(mixin, "Setup", function(button, info)
                Try("QuestLevelsGossip", GossipButton, button, info)
            end)
            return true
        end)
    end
    Hook("greetingShow", function()
        if not (QuestFrameGreetingPanel and QuestFrameGreetingPanel.HookScript) then return false end
        QuestFrameGreetingPanel:HookScript("OnShow", function() Try("QuestLevelsGreeting", GreetingButtons) end)
        return true
    end)
    -- The game also redraws an open greeting by calling this by name.
    Hook("greetingRedraw", function()
        if type(QuestFrameGreetingPanel_OnShow) ~= "function" then return false end
        hooksecurefunc("QuestFrameGreetingPanel_OnShow", function() Try("QuestLevelsGreeting", GreetingButtons) end)
        return true
    end)
    Hook("questLog", function()
        if type(QuestLogQuests_Update) ~= "function" then return false end
        hooksecurefunc("QuestLogQuests_Update", function() Try("QuestLevelsLog", QuestLogButtons) end)
        return true
    end)
end

-- Shows or hides the levels on the lists open now: only the text changes.
function ns.RefreshQuestLevels()
    for button, state in pairs(decorated) do
        local ok, shown = pcall(button.IsShown, button)
        if ok and shown then
            Try("QuestLevelsRefresh", Apply, button, state.fs, state.questID, state.level, state.kind)
        end
    end
end

-- The Options row and /swiftquest levels.
function ns.ToggleQuestLevels(quiet)
    ns.db.questLevels = not ns.db.questLevels
    ns.RefreshQuestLevels()
    if not quiet then
        ns.Print(ns.db.questLevels
            and "Quest levels on: quest givers' lists show each quest's level, like [23], coloured by how hard it is (grey, green, yellow, orange, red; + means elite). The quest log shows them already."
            or "Quest levels off: quest givers' lists show just the quest names.")
    end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

-- For the tests.
function ns.QuestLevelsHooked(key) return hooked[key] == true end
function ns.QuestLevelsInstall() InstallHooks() end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("ADDON_LOADED")
pcall(frame.RegisterEvent, frame, "GOSSIP_SHOW")
frame:SetScript("OnEvent", function(_, event)
    if event == "GOSSIP_SHOW" then
        -- Only when the buttons themselves couldn't be hooked.
        if not (hooked.gossipAvailable and hooked.gossipActive) and C_Timer and C_Timer.After then
            C_Timer.After(0, function() Try("QuestLevelsGossip", GossipListNow) end)
        end
        return
    end
    -- At login, and again whenever one of the game's own parts loads late.
    Try("QuestLevelsHooks", InstallHooks)
end)
