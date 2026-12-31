local addonName, ns = ...

-- "Class quests": the class quests this character can start now and at the
-- next levels, who gives them and the way there. Of quests that follow one
-- another always the next step only; of two ways to the same, the nearest.
--
-- Which are finished is the game's own answer. Which exist, from what level
-- and where they start is in ClassQuests.lua: the game can't be asked that.

local C = {}
ns.Coming = C

local AHEAD = 10            -- levels shown one by one; the rest is one line
local BEHIND = 10           -- this far below you, a quest that teaches nothing goes last
local WIDTH, HEIGHT = 700, 500

local function Usable(value) return value ~= nil and not (issecretvalue and issecretvalue(value)) end
local function Text(value) return Usable(value) and type(value) == "string" and value ~= "" and value or nil end
local function Number(value) return Usable(value) and tonumber(value) or nil end
local function Level()
    local ok, level = pcall(UnitLevel, "player")
    return ok and Number(level) or 1
end

local function Ask(name, id)
    local ok, answer = pcall(function() return C_QuestLog[name](id) end)
    return ok and Usable(answer) and answer and true or false
end

---------------------------------------------------------------------------
-- This character's quests
---------------------------------------------------------------------------

local quests, after          -- [id] = facts; [id] = { the quests it leads to }

local function Has(list, value)
    for _, one in ipairs(list or {}) do if one == value then return true end end
    return false
end

local HORDE = { 2, 5, 6, 8, 96 }     -- Orc, Undead, Tauren, Troll, Skyborne of the Horde

-- Those for this class and race.
function C.Read()
    quests, after = {}, {}
    local _, class = UnitClass("player")
    local _, _, race = UnitRace("player")
    race = Number(race)
    local all = ns.CLASS_QUESTS or {}
    local horde = race and Has(HORDE, race)
    local function Take(id, facts)
        if horde and facts.horde then
            local own = {}
            for key, value in pairs(facts) do own[key] = value end
            own.at, own.from, own.before = facts.horde.at, facts.horde.from, facts.horde.before
            facts = own
        end
        if not facts.races or race and Has(facts.races, race) then quests[id] = facts end
    end
    for id, facts in pairs(all[class] or {}) do Take(id, facts) end
    for id, facts in pairs(all.SHARED or {}) do if facts.classes[class] then Take(id, facts) end end
    for id in pairs(quests) do after[id] = {} end
    for id, facts in pairs(quests) do
        for _, before in ipairs(facts.before or {}) do if after[before] then table.insert(after[before], id) end end
    end
end

-- Calls `with` for a quest and all that it leads to, each once.
local function Onward(id, with, seen)
    seen = seen or {}
    if seen[id] then return end
    seen[id] = true
    with(id)
    for _, one in ipairs(after[id]) do Onward(one, with, seen) end
end

---------------------------------------------------------------------------
-- The way there
---------------------------------------------------------------------------

local function World(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok, land, spot = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if not (ok and land and spot) then return end
    return land, spot:GetXY()
end

local function Here()
    local ok, land, x, y = pcall(function()
        local map = Number(C_Map.GetBestMapForUnit("player"))
        local spot = map and C_Map.GetPlayerMapPosition(map, "player")
        if not spot then return end
        return World(map, spot:GetXY())
    end)
    if ok then return land, x, y end
end

-- The nearest of the places a quest starts, and how far it is.
local function Nearest(facts, land, px, py)
    local best, bestFar
    for _, place in ipairs(facts.at or {}) do
        local far = 1e9
        local there, x, y = World(place[1], place[2] / 100, place[3] / 100)
        if land and there == land then far = math.sqrt((x - px) ^ 2 + (y - py) ^ 2) end
        if not best or far < bestFar then best, bestFar = place, far end
    end
    return best, bestFar or 1e10
end

local function Zone(map)
    local ok, info = pcall(C_Map.GetMapInfo, map)
    return ok and type(info) == "table" and Text(info.name) or nil
end

-- "Gakin the Darkbinder in Stormwind City"
function C.PlaceWords(item)
    local place = item.place
    if not place then return item.facts.from or nil end
    local zone = Zone(place[1])
    if place[4] then return place[4] .. (zone and (" in " .. zone) or "") end
    return zone
end

-- The game's own map pin. Returns what to say.
function C.ShowWay(item)
    local name = C.Title(item.id, item.facts)
    if item.status == "log" then
        local followed = pcall(function() C_SuperTrack.SetSuperTrackedQuestID(item.id) end) and pcall(function()
            assert(C_SuperTrack.GetSuperTrackedQuestID() == item.id)
        end)
        return followed and ("Following " .. name .. " now: the game's map shows where to go.")
            or (name .. " is in your quest log: the game's map shows where to go.")
    end
    local where = C.PlaceWords(item)
    if not item.place then
        return where and (name .. " starts with " .. where .. ". Where they stand isn't known yet.")
            or ("Where " .. name .. " starts isn't known yet.")
    end
    local map, x, y = item.place[1], item.place[2] / 100, item.place[3] / 100
    local ok = false
    if UiMapPoint and C_Map and C_Map.SetUserWaypoint then
        local ran, set = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, x, y))
        ok = ran and set ~= false
        if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
    end
    local words = ok and ("On your map now: " .. name .. ", " .. (where or "where it starts") .. ".")
        or ("%s: %s, at %.0f, %.0f."):format(name, where or "it starts", x * 100, y * 100)
    if item.level > Level() then words = words .. (" You can start it at level %d."):format(item.level) end
    return words
end

---------------------------------------------------------------------------
-- What comes next
---------------------------------------------------------------------------

-- The game's own name for it (in the player's language), else ours.
function C.Title(id, facts)
    local ok, title = pcall(function() return C_QuestLog.GetTitleForQuestID(id) end)
    return ok and Text(title) or facts[1]
end

local function SpellName(id)
    local ok, name = pcall(function() return C_Spell.GetSpellName(id) end)
    return ok and Text(name) or nil
end

-- The spells this quest and those after it teach.
local function Teaches(from, over)
    local ids, names, icon, said = {}, {}, nil, {}
    Onward(from, function(id) if not over[id] then ids[#ids + 1] = id end end)
    for _, id in ipairs(ids) do
        for _, spell in ipairs(quests[id].spells or {}) do
            local name = SpellName(spell)
            if name and not said[name] then
                said[name] = true
                names[#names + 1] = name
                if not icon then
                    local ok, texture = pcall(function() return C_Spell.GetSpellTexture(spell) end)
                    icon = ok and Usable(texture) and texture or nil
                end
            end
        end
    end
    return names, icon
end

-- Every next step: { id, facts, status = "log" or "start", ... }. Left out:
-- what can't be started yet because of a quest that isn't a class quest.
local function Steps()
    local done, taken, over = {}, {}, {}
    for id in pairs(quests) do
        done[id] = Ask("IsQuestFlaggedCompleted", id)
        taken[id] = not done[id] and Ask("IsOnQuest", id)
    end
    -- Over: finished; or the one you get instead of it is; or a later one of
    -- the same line is, so you came past it another way.
    local function Begun(id) return done[id] or taken[id] end
    local function Past(id)
        if over[id] then return end
        over[id] = true
        for _, before in ipairs(quests[id].before or {}) do if quests[before] then Past(before) end end
    end
    for id, facts in pairs(quests) do
        if done[id] then Past(id) end
        if Begun(id) then
            for _, before in ipairs(facts.before or {}) do if quests[before] and not taken[before] then Past(before) end end
        end
    end
    for id, facts in pairs(quests) do
        for _, other in ipairs(facts.other or {}) do
            if not Begun(id) and (quests[other] and Begun(other) or not quests[other] and Ask("IsQuestFlaggedCompleted", other)) then over[id] = true end
        end
    end

    -- Which can be started: all that comes first is met. `first`: nothing of
    -- its line is open before it (a quest that only sends you there can be
    -- left out, but is the better start).
    -- What an optional quest itself waits for comes before the next one too:
    -- leaving it out doesn't skip that.
    local function Reached(id, seen)
        seen = seen or {}
        if over[id] or taken[id] or seen[id] then return true end
        seen[id] = true
        local facts = C.Known(id)
        for _, before in ipairs(facts and facts.before or {}) do
            local known = quests[before]
            if known and not known.extra then
                if not over[before] then return false end
            elseif C.Known(before) and not Reached(before, seen) then return false end
        end
        return true
    end
    local ready, first = {}, {}
    for id, facts in pairs(quests) do
        if not over[id] and not taken[id] then
            local met, wanted = 0, 0
            local ways, reached = 0, false
            first[id] = true
            for _, before in ipairs(facts.before or {}) do
                local known = quests[before]
                local fine = known and over[before] or not known and Ask("IsQuestFlaggedCompleted", before)
                if known and not fine then first[id] = false end
                if known and known.extra or not known and C.Known(before) then
                    ways = ways + 1
                    reached = reached or Reached(before)
                end
                -- Another race's step is none of ours; a quest that isn't a
                -- class quest is.
                if known or not C.Known(before) then
                    wanted = wanted + 1
                    if fine or known and known.extra then met = met + 1 end
                end
            end
            ready[id] = met >= math.min(facts.need or wanted, wanted) and (ways == 0 or reached)
        end
    end
    local land, px, py = Here()
    local list, steps = {}, {}
    for id, facts in pairs(quests) do
        local open = ready[id]
        if open and not first[id] then
            for _, before in ipairs(facts.before) do if ready[before] or taken[before] then open = false end end
        end
        if open or taken[id] then
            local place, far = Nearest(facts, land, px, py)
            list[#list + 1] = { id = id, facts = facts, level = facts[2], place = place, far = far, status = taken[id] and "log" or "start", same = {} }
        end
    end
    -- What you have, then the lowest level, then the nearest: of two ways to
    -- the same quest only the first of these is shown.
    table.sort(list, function(a, b)
        if a.status ~= b.status then return a.status == "log" end
        if a.level ~= b.level then return a.level < b.level end
        if a.far ~= b.far then return a.far < b.far end
        return a.id < b.id
    end)
    local function Same(a, b)
        if Has(a.facts.other, b.id) or Has(b.facts.other, a.id) then return true end
        for _, to in ipairs(after[a.id]) do
            if Has(after[b.id], to) and (quests[to].need == 1 or a.facts.extra and b.facts.extra) then return true end
        end
        return false
    end
    for _, item in ipairs(list) do
        local shown
        for _, one in ipairs(steps) do if item.status ~= "log" and not shown and Same(one, item) then shown = one end end
        if shown then shown.same[#shown.same + 1] = item.id
        else
            item.teaches, item.icon = Teaches(item.id, over)
            steps[#steps + 1] = item
        end
    end
    return steps
end

-- A class quest of anyone's: what is known of it.
function C.Known(id)
    if quests and quests[id] then return quests[id] end
    for _, list in pairs(ns.CLASS_QUESTS or {}) do if list[id] then return list[id] end end
end

-- Hidden with "Not for me": the quest, and so all that follows it.
local function Hidden(id, seen)
    local hidden = ns.char and ns.char.hidden
    seen = seen or {}
    if not hidden or seen[id] then return false end
    seen[id] = true
    if hidden[id] then return true end
    for _, before in ipairs(quests[id].before or {}) do if quests[before] and Hidden(before, seen) then return true end end
    return false
end

function C.Hide(item, hide)
    ns.char.hidden = ns.char.hidden or {}
    local hidden = ns.char.hidden
    if hide then
        hidden[item.id] = true
        for _, id in ipairs(item.same) do hidden[id] = true end      -- the other ways to it too
        for _, id in ipairs(item.facts.other or {}) do if quests[id] then hidden[id] = true end end
        return
    end
    local seen = {}
    local function Clear(id)
        if seen[id] or not quests[id] then return end
        seen[id], hidden[id] = true, nil
        for _, other in ipairs(quests[id].other or {}) do Clear(other) end
        for _, before in ipairs(quests[id].before or {}) do Clear(before) end
    end
    Clear(item.id)
    for _, id in ipairs(item.same) do Clear(id) end
end

-- { log, now, levels = { { level, items } }, later = { count, level }, old, hidden }
function C.Plan(level)
    if not quests then C.Read() end
    level = level or Level()
    local plan = { log = {}, now = {}, levels = {}, old = {}, hidden = {}, count = 0 }
    local ahead = {}
    for _, item in ipairs(Steps()) do
        if Hidden(item.id) then plan.hidden[#plan.hidden + 1] = item
        else
            plan.count = plan.count + 1
            if item.status == "log" then plan.log[#plan.log + 1] = item
            elseif item.level > level then ahead[#ahead + 1] = item
            elseif item.level <= level - BEHIND and #item.teaches == 0 then plan.old[#plan.old + 1] = item
            else plan.now[#plan.now + 1] = item end
        end
    end
    -- What teaches a spell first, then the highest level.
    local function Order(a, b)
        if (#a.teaches > 0) ~= (#b.teaches > 0) then return #a.teaches > 0 end
        if a.level ~= b.level then return a.level > b.level end
        return a.id < b.id
    end
    for _, list in ipairs({ plan.log, plan.now, plan.old, plan.hidden }) do table.sort(list, Order) end
    table.sort(ahead, function(a, b) if a.level ~= b.level then return a.level < b.level end return Order(a, b) end)
    for _, item in ipairs(ahead) do
        local group = plan.levels[#plan.levels]
        if group and group.level == item.level then group.items[#group.items + 1] = item
        -- The next level with something is always shown, however far off.
        elseif item.level <= level + AHEAD or not group then plan.levels[#plan.levels + 1] = { level = item.level, items = { item } }
        else
            plan.later = plan.later or { count = 0, level = item.level }
            plan.later.count = plan.later.count + 1
        end
    end
    return plan
end

-- For AltGlance's Class quests page, which keeps it for each character:
-- { level, quests = { { name, level, where, log, teaches = { names } } }: what
-- can be done now; next = the level the next ones open, nil when none do }.
function SwiftQuest_ClassQuestList()
    if not ns.char then return nil end
    local ok, answer = pcall(function()
        local plan = C.Plan()
        local list = { level = Level(), quests = {}, next = plan.levels[1] and plan.levels[1].level or nil }
        for _, group in ipairs({ plan.log, plan.now }) do
            for _, item in ipairs(group) do
                list.quests[#list.quests + 1] = { name = C.Title(item.id, item.facts), level = item.level,
                    where = C.PlaceWords(item), log = item.status == "log" or nil, teaches = item.teaches }
            end
        end
        return list
    end)
    return ok and answer or nil
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local window, showHidden, backTo

local function Fighting() return InCombatLockdown and InCombatLockdown() and true or false end

local QUEST_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"

local function Fill(row, item)
    local L = ns.Look
    row.quest = item
    row.icon:SetTexture(item.icon or QUEST_ICON)
    row.icon:SetDesaturated(item.kind == "level")
    row.name:SetText(C.Title(item.id, item.facts))
    if item.status == "log" then row.desc:SetText("In your quest log")
    else row.desc:SetText(C.PlaceWords(item) or "Where it starts isn't known yet") end
    row.tag:SetText("")
    row.status:SetText(#item.teaches > 0 and L.Paint(L.GREEN, "Teaches " .. item.teaches[1] .. (#item.teaches > 1 and (" +" .. #item.teaches - 1) or "")) or "")
    row.add:SetLabel(item.kind == "hidden" and "Bring back" or "Not for me")
    row.add.padDoes = item.kind == "hidden" and "Bring back" or "Hide this one"
    row.add:SetShown(item.status ~= "log" or item.kind == "hidden")
    -- "": the place isn't known, so A has nothing to do and isn't offered.
    row.padDoes = item.status == "log" and "Follow this quest" or item.place and "Show me the way" or ""
end

local function Say(words, chat)
    window.says:SetText(words)
    if chat then ns.Print(words) end
end

-- All that a spell line teaches, for the row under the cursor.
local function Describe(row)
    local item = row and row.quest
    if not item then return end
    local words = C.Title(item.id, item.facts) .. ", level " .. item.level .. "."
    if #item.teaches > 0 then words = words .. " Teaches you " .. table.concat(item.teaches, " and ") .. "." end
    if #after[item.id] > 0 then words = words .. " More follows it, and shows here when it's next." end
    Say(words)
end

local function Entries(plan)
    local entries = {}
    local function Rows(list, kind)
        for _, item in ipairs(list) do item.kind = kind; entries[#entries + 1] = { item = item } end
    end
    local function Group(head, list, kind)
        if #list == 0 then return end
        entries[#entries + 1] = { head = head }
        Rows(list, kind)
    end
    if showHidden then
        Group("Hidden: not for me", plan.hidden, "hidden")
        return entries
    end
    Group("You have these now", plan.log, "log")
    Group("You can start these now", plan.now, "now")
    for _, group in ipairs(plan.levels) do Group("At level " .. group.level, group.items, "level") end
    if plan.later then
        entries[#entries + 1] = { head = ("Later: %d more, from level %d"):format(plan.later.count, plan.later.level) }
    end
    Group("Still open from lower levels", plan.old, "old")
    return entries
end

function C.Refresh()
    if not window or not ns.char then return end
    local plan = C.Plan()
    if #plan.hidden == 0 then showHidden = false end
    window.list:Set(Entries(plan), Fill)
    window.list.empty:SetText(#plan.hidden > 0 and "Nothing else is coming up. What you hid is under Show hidden."
        or "SwiftQuest knows of no more class quests for this character.")
    window.list.empty:SetShown(not showHidden and plan.count == 0)
    window.hiddenButton:SetLabel(showHidden and "Back to the list" or ("Show hidden (%d)"):format(#plan.hidden))
    window.hiddenButton:SetShown(#plan.hidden > 0)
end

local function Create()
    local L = ns.Look
    window = CreateFrame("Frame", addonName .. "ClassQuests", UIParent)
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:SetClampedToScreen(true)
    window:Hide()
    L.Fill(window, 0.05, 0.05, 0.06, 1)
    L.Outline(window, 0.55)
    tinsert(UISpecialFrames, addonName .. "ClassQuests")
    window.title = L.Text(window, "GameFontNormalLarge")
    window.title:SetPoint("TOPLEFT", 16, -14)
    window.title:SetText("Class quests")
    window.listWidth = WIDTH - 28 - L.BAR
    window.list = L.List(window, {
        rowHeight = function() return math.max(44, math.ceil(L.FontSize("GameFontHighlight") + L.FontSize("GameFontDisableSmall") + 18)) end,
        statusWidth = 260,
        onHover = Describe,
        onSelect = function(row) if row.quest then Say(C.ShowWay(row.quest), true) end end,
        onAction = function(row)
            local item = row.quest
            if not item then return end
            local hide = item.kind ~= "hidden"
            local name = C.Title(item.id, item.facts)
            C.Hide(item, hide)
            C.Refresh()
            if type(AltGlance_ReadClassQuests) == "function" then pcall(AltGlance_ReadClassQuests) end
            Say(hide and (name .. " is hidden. Show hidden, below, brings it back.") or (name .. " is back in the list."))
        end,
    })
    window.list.frame:SetPoint("TOPLEFT", 14, -42)
    window.list.frame:SetPoint("BOTTOMRIGHT", -14, 92)
    window.says = L.Text(window, "GameFontHighlight", "LEFT", true)
    window.says:SetPoint("BOTTOMLEFT", 16, 50)
    window.says:SetPoint("BOTTOMRIGHT", -16, 50)
    window.says:SetHeight(36)
    window.done = L.Button(window, "Close", function() window:Hide() end, nil, 110, 30)
    window.done:SetPoint("BOTTOMRIGHT", -14, 12)
    window.done.padDoes = "Close"
    window.hiddenButton = L.Button(window, "Show hidden (0)", function()
        showHidden = not showHidden
        C.Refresh()
        Say("")
    end, nil, 150, 30)
    window.hiddenButton:SetPoint("BOTTOMLEFT", 14, 12)
    -- The controller's cursor starts on the first quest.
    window.padFirst = function()
        local row = window.list.rows[1]
        return row and row:IsShown() and row or window.done
    end
    ns.CloseWithPadB(window, addonName .. "ClassQuests")
    window:HookScript("OnHide", function()
        if window:IsShown() then return end        -- the whole screen hidden (Alt+Z): it stays
        local options = backTo
        backTo = nil
        if options and not ns.OptionsShown() then ns.ToggleOptions() end
    end)
    C.window = window
end

-- `options`: the options window it was opened from, which steps aside until
-- this one closes.
function C.Show(options)
    if window and window:IsShown() then window:Hide() return end
    if Fighting() then ns.Print("Not in a fight: open Class quests when it's over.") return end
    if not window then Create() end
    if options then
        options:Hide()
        backTo = options
    end
    showHidden = false
    C.Read()
    -- Every row it could need, made before it opens: nothing may be made in
    -- an open window with a controller.
    local all = { { head = "" }, { head = "" } }
    for _, item in ipairs(Steps()) do
        all[#all + 1] = { head = "" }
        all[#all + 1] = { item = item }
    end
    window.list:Set(all, Fill)
    C.Refresh()
    window.list:ScrollTo(0)
    Say("")
    pcall(function()
        window:SetScale(math.min(1.25, UIParent:GetWidth() * 0.94 / WIDTH, UIParent:GetHeight() * 0.8 / HEIGHT))
    end)
    window:Show()
end
function SwiftQuest_ClassQuests() ns.Try("class quests", C.Show) end

---------------------------------------------------------------------------
-- At a level up: said once, when the new level opens one
---------------------------------------------------------------------------

function C.LevelWords(level)
    local names = {}
    for _, item in ipairs(C.Plan(level).now) do
        if item.level == level and item.status == "start" then
            names[#names + 1] = C.Title(item.id, item.facts) .. (#item.teaches > 0 and (" (teaches " .. table.concat(item.teaches, ", ") .. ")") or "")
        end
    end
    if #names == 0 then return nil end
    return ("Level %d opens %s for your class: %s. Class quests, at the top of SwiftQuest's options, shows the way."):format(level,
        #names == 1 and "a quest" or #names .. " quests", table.concat(names, "; "))
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:SetScript("OnEvent", function(_, _, level)
    level = Number(level)
    if not level or not ns.db then return end
    ns.Try("class quests at a level up", function()
        local words = C.LevelWords(level)
        if words then ns.Print(words) end
    end)
end)
