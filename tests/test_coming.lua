-- Class quests: now and coming up (Coming.lua, ClassQuests.lua).
local DONE, LOG, LEVEL, CLASS, RACE = {}, {}, 20, "WARLOCK", 1
local HERE = { map = 1453, x = 0.5, y = 0.5 }
local function Point(x, y) return { GetXY = function() return x, y end } end
UnitLevel = function() return LEVEL end
UnitClass = function() return CLASS, CLASS end
UnitRace = function() return "Race", "Race", RACE end
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] or false end
C_QuestLog.IsOnQuest = function(id) return LOG[id] or false end
C_QuestLog.GetTitleForQuestID = function(id) return id == 1739 and "The Binding, by the game" or nil end
C_Map = { GetBestMapForUnit = function() return HERE.map end, GetPlayerMapPosition = function() return Point(HERE.x, HERE.y) end,
    GetMapInfo = function(map) return { name = ({ [1453] = "Stormwind City", [1455] = "Ironforge", [1450] = "Moonglade" })[map] or "Zone " .. map } end,
    GetWorldPosFromMapPos = function(map, spot) local x, y = spot:GetXY(); return map < 1415 and 1 or 0, Point(map * 1000 + x * 1000, y * 1000) end,
    SetUserWaypoint = function(point) PIN = point end }
CreateVector2D = Point
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function(on) TRACKED = on end }
C_Spell = { GetSpellName = function(id) return ({ [712] = "Summon Succubus", [713] = "Summon Incubus", [1066] = "Aquatic Form", [5502] = "A Spell With Quite A Long Name" })[id] or "Spell " .. id end,
    GetSpellTexture = function(id) return 136000 + id end }

local ns = LoadAddon(ADDON_DIR, "SwiftQuest")
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end
Fire("ADDON_LOADED", "SwiftQuest")
ns.db.howToDue = nil
local C = ns.Coming
local function As(class, race, level) CLASS, RACE, LEVEL, DONE, LOG = class, race, level, {}, {}; ns.char.hidden = nil; C.Read() end
local function Find(plan, id)
    for _, name in ipairs({ "log", "now", "old", "hidden" }) do for _, item in ipairs(plan[name]) do if item.id == id then return name, item end end end
    for _, group in ipairs(plan.levels) do for _, item in ipairs(group.items) do if item.id == id then return "level " .. group.level, item end end end
end

-- One line, step by step.
As("WARLOCK", 1, 20)
local where, item = Find(C.Plan(), 1717)
check(where == "now" and C.PlaceWords(item):find(" in Ironforge", 1, true), "class quests: the start of the succubus line, with who and where")
check(item.teaches[1] == "Summon Incubus" or item.teaches[1] == "Summon Succubus", "class quests: and what the line teaches")
check(C.Plan().now[1].id == 1717 or #C.Plan().now[1].teaches > 0, "class quests: what teaches a spell comes first")
LOG[1717] = true
check(Find(C.Plan(), 1717) == "log", "class quests: taken, it is under those you have")
LOG[1717], DONE[1717] = nil, true
check(Find(C.Plan(), 1716) == "now" and not Find(C.Plan(), 1717), "class quests: handed in, the next step takes its place")
DONE[1717] = nil; DONE[1716] = true
check(not Find(C.Plan(), 1717) and Find(C.Plan(), 1738) == "now", "class quests: a step you came past another way isn't asked for")
local _, imp = Find(C.Plan(), 65602)
_, item = Find(C.Plan(), 1738)
check(imp and imp.teaches[1] == "Summon Incubus" and #imp.teaches == 1 and item.teaches[1] == "Summon Succubus" and #item.teaches == 1, "class quests: a line that splits in two shows both, each with what it teaches")
C.Hide(imp, true)
check(Find(C.Plan(), 65602) == "hidden" and Find(C.Plan(), 1738) == "now", "class quests: hiding one of the two leaves the other")
DONE[1738] = true
local _, last = Find(C.Plan(), 1739)
check(last and C.Title(last.id, last.facts) == "The Binding, by the game", "class quests: the game's own name for it, when it has one")

-- Two ways to the same quest, in two places: the nearest, one row.
As("WARLOCK", 1, 10); HERE.map = 1455      -- Ironforge
check(Find(C.Plan(), 1715) == "now" and not Find(C.Plan(), 1685), "class quests: of two ways to the same quest, the nearest")
HERE.map = 1429      -- Elwynn Forest
check(Find(C.Plan(), 1685) == "now" and not Find(C.Plan(), 1715), "class quests: elsewhere, the other")
C.Hide(select(2, Find(C.Plan(), 1685)), true)
check(not Find(C.Plan(), 1715) and #C.Plan().hidden == 1, "class quests: hidden, the other way to it doesn't pop up")
HERE.map = 1453
C.Hide(C.Plan().hidden[1], false)
check(#C.Plan().hidden == 0, "class quests: and comes back from elsewhere as well")

-- Other levels.
As("WARLOCK", 1, 8)
local plan = C.Plan()
check(plan.levels[1].level == 10 and Find(plan, 1739) == nil and plan.later and plan.later.level > 18, "class quests: the next levels one by one, the rest in a line")
As("WARLOCK", 1, 40)
check(not Find(C.Plan(), 3105), "class quests: one that waits for an ordinary quest isn't shown before that is done")
DONE[7] = true; plan = C.Plan()
check(Find(plan, 3105) == "old" and Find(plan, 1717) == "now", "class quests: an old one that teaches nothing goes last, one that teaches doesn't")
As("DRUID", 4, 10); DONE = { [5923] = true, [5921] = true }
check(Find(C.Plan(), 5929) == "now", "class quests: one of two ways to a quest is enough")
As("DRUID", 4, 16); DONE = { [26] = true, [29] = true, [272] = true }
where, item = Find(C.Plan(), 5061)
check(where == "now" and item.teaches[1] == "Aquatic Form", "class quests: a quest with an Alliance and a Horde number")
As("DRUID", 6, 16); DONE = { [27] = true, [28] = true, [30] = true }
check(Find(C.Plan(), 31) == "now" and not Find(C.Plan(), 5061), "class quests: and the other side gets its own")
As("WARRIOR", 95, 10)
check(Find(C.Plan(), 94003) == "now" and Find(C.Plan(), 1505) == nil, "class quests: the Skyborne of the Alliance: their own, not the Horde's")
As("WARRIOR", 96, 10)
check(Find(C.Plan(), 1505) == "now", "class quests: and those of the Horde")
-- From the user's photos (test 84): a warrior of 20 with The Shieldsmith.
As("WARRIOR", 4, 20); DONE = { [1698] = true, [1699] = true }; LOG[1702] = true
plan = C.Plan()
check(Find(plan, 1702) == "log" and not Find(plan, 1705) and not Find(plan, 1708) and not Find(plan, 1710), "class quests: what comes after an optional quest waits for what that one waits for")
LOG[1702] = nil; DONE[1702], DONE[1701] = true, true; plan = C.Plan()
check(Find(plan, 1705) == "now" and Find(plan, 1708) == "now" and not Find(plan, 1701), "class quests: and shows once that is done")
where, item = Find(plan, 1718)
check(where == "level 30" and (C.PlaceWords(item) == "A warrior trainer in Stormwind City" or C.PlaceWords(item) == "A warrior trainer in Ironforge"), "class quests: one number, two sides: the Alliance's place: " .. C.PlaceWords(item))
As("WARRIOR", 2, 30)
_, item = Find(C.Plan(), 1718)
check(item and item.place[1] ~= 1453 and item.place[1] ~= 1455, "class quests: and the Horde's")
As("PRIEST", nil, 10)
check(pcall(C.Plan), "class quests: a race the game won't name")

-- Every class and race, played from start to end: it always ends, never
-- shows a finished quest, or both of an either-or.
local pairs_, steps, noPlace, rows = 0, 0, {}, 0
for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    for _, race in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8, 95, 96 }) do
        As(class, race, 60)
        pairs_ = pairs_ + 1
        for turn = 1, 200 do
            plan = C.Plan()
            local any, seen = false, {}
            if turn == 1 then rows = math.max(rows, plan.count) end
            for _, list in ipairs({ plan.log, plan.now, plan.old }) do
                for _, one in ipairs(list) do
                    assert(not DONE[one.id], "shows a finished quest " .. one.id)
                    assert(not seen[one.id], "shown twice " .. one.id)
                    seen[one.id], any = true, true
                    for _, other in ipairs(one.facts.other or {}) do assert(not seen[other], "both of an either-or " .. one.id) end
                    if not one.place then noPlace[one.id] = true end
                end
            end
            if not any then break end
            for _, list in ipairs({ plan.log, plan.now, plan.old }) do for _, one in ipairs(list) do DONE[one.id] = true; steps = steps + 1 end end
            assert(turn < 200, "never ends for " .. class .. " " .. race)
        end
    end
end
local count, ids = 0, {}
for id in pairs(noPlace) do count = count + 1; ids[#ids + 1] = id end
check(pairs_ == 90 and steps > 2000, "class quests: 90 classes and races played to the end, " .. steps .. " steps; most rows " .. rows .. "; without a place: " .. count .. " (" .. table.concat(ids, " ") .. ")")

-- The page.
As("WARLOCK", 1, 20)
SlashCmdList.SWIFTQUEST("")
check(SwiftQuestOptions:IsShown(), "class quests: the options are open")
SwiftQuestOptions.class.__scripts.OnClick(SwiftQuestOptions.class)
local win = C.window
check(win:IsShown() and not SwiftQuestOptions:IsShown(), "class quests: opened from the options, which step aside")
local list = win.list
local heads = {}
for _, head in ipairs(list.heads) do if head:IsShown() then heads[#heads + 1] = head.text:GetText() end end
check(heads[1] == "You can start these now" and table.concat(heads, "/"):find("At level 30", 1, true), "class quests: the headings: " .. table.concat(heads, " / "))
local row = list.rows[1]
check(win.padFirst() == row and row.padDoes == "Show me the way" and row.add.padDoes == "Hide this one", "class quests: the cursor starts on the first; what A does is said")
local made = #list.rows
row.__scripts.OnClick(row)
check(PIN and TRACKED and win.says:GetText():find("On your map now: ", 1, true) and PRINTED[#PRINTED]:find("On your map now", 1, true), "class quests: A puts a pin on the map: " .. win.says:GetText())
PIN = nil
local hid = row.quest.id
row.add.__scripts.OnClick(row.add)
check(row.quest.id ~= hid and win.says:GetText():find("is hidden", 1, true) and win.hiddenButton:IsShown() and PIN == nil, "class quests: Not for me hides it, and says how to get it back")
DONE[hid] = true
check(#C.Plan().hidden == 1, "class quests: the later steps of a hidden quest stay hidden")
DONE[hid] = nil
win.hiddenButton.__scripts.OnClick(win.hiddenButton)
check(row.quest.id == hid and row.add.label:GetText() == "Bring back", "class quests: what is hidden, on its own list")
row.add.__scripts.OnClick(row.add)
check(#C.Plan().hidden == 0 and not win.hiddenButton:IsShown() and #list.rows == made, "class quests: brought back; no rows were made while it was open")
local far
for _, one in ipairs(list.rows) do if one:IsShown() and one.quest.level > 20 then far = one break end end
far.__scripts.OnClick(far)
check(win.says:GetText():find("You can start it at level", 1, true), "class quests: the way to a later one says from what level")
C_Map.SetUserWaypoint = function() error("not here") end
row.__scripts.OnClick(row)
check(win.says:GetText():find(", at %d+, %d+%."), "class quests: no pin possible: the place in numbers: " .. win.says:GetText())
LOG[1717] = true; C.Refresh()
check(list.rows[1].quest.id == 1717 and not list.rows[1].add:IsShown() and list.rows[1].desc:GetText() == "In your quest log", "class quests: one you have")
win.done.__scripts.OnClick(win.done); win.__scripts.OnHide(win)
check(not win:IsShown() and SwiftQuestOptions:IsShown(), "class quests: closed, the options are back")
SwiftQuestOptions:Hide()
SlashCmdList.SWIFTQUEST("class")
check(win:IsShown(), "class quests: /swiftquest class")
win:Hide(); win.__scripts.OnHide(win)
check(not SwiftQuestOptions:IsShown(), "class quests: opened by itself, it closes by itself")
InCombatLockdown = function() return true end
SwiftQuest_ClassQuests()
check(not win:IsShown() and PRINTED[#PRINTED]:find("Not in a fight", 1, true), "class quests: not in a fight")
InCombatLockdown = function() return false end

-- Following one you have; one whose place isn't known; long words.
As("PALADIN", 1, 20); LOG[1651] = true
SwiftQuest_ClassQuests()
row = list.rows[1]
local wide
row.status.SetWidth = function(_, to) wide = to end
C.Refresh()
row.status.SetWidth = nil
check(row.quest.id == 1651 and row.padDoes == "Follow this quest", "class quests: one you have can be followed")
row.__scripts.OnClick(row)
check(win.says:GetText():find("is in your quest log", 1, true), "class quests: the game didn't take it: says no more than is true")
local follows
C_SuperTrack.SetSuperTrackedQuestID = function(id) follows = id end
C_SuperTrack.GetSuperTrackedQuestID = function() return follows end
row.__scripts.OnClick(row)
check(follows == 1651 and win.says:GetText():find("Following The Tome of Valor now", 1, true), "class quests: A follows it: " .. win.says:GetText())
check(row.status:GetText():find("Teaches", 1, true) and wide and wide > 150 and wide <= 260, "class quests: what it teaches has the room it needs: " .. tostring(wide))
C_Map.SetUserWaypoint = function() return false end
local open
for _, one in ipairs(list.rows) do if one:IsShown() and one.quest.status == "start" and one.quest.place then open = one break end end
open.__scripts.OnClick(open)
check(not win.says:GetText():find("On your map now", 1, true), "class quests: the game refused the pin: not said to be there")
win:Hide(); win.__scripts.OnHide(win)
As("ROGUE", 1, 24)
SwiftQuest_ClassQuests()
local blank
for _, one in ipairs(list.rows) do if one:IsShown() and not one.quest.place and one.quest.status == "start" then blank = one end end
check(blank and blank.padDoes == "", "class quests: no place known: A isn't offered")
win:Hide(); win.__scripts.OnHide(win)
check(SwiftQuestOptions.padFirst() == SwiftQuestOptions.class, "class quests: the options start on Class quests")

-- What AltGlance keeps for each character.
As("WARLOCK", 1, 20)
local told = SwiftQuest_ClassQuestList()
check(told.level == 20 and told.quests[1].name and #told.quests[1].teaches > 0 and told.quests[1].where:find(" in ", 1, true) and not told.quests[1].log, "class quests: told to AltGlance: " .. told.quests[1].name)
check(#told.quests == #C.Plan().now and (told.next or 99) > 20, "class quests: what can be started now, and when there are more")
LOG[1717] = true
check(SwiftQuest_ClassQuestList().quests[1].log == true, "class quests: and what is in the quest log")
local wasChar = ns.char
ns.char = nil
check(SwiftQuest_ClassQuestList() == nil, "class quests: nothing said before the saved data is there")
ns.char = wasChar

-- Nothing left; a level up.
As("WARLOCK", 1, 20)
local before = #PRINTED
Fire("PLAYER_LEVEL_UP", 21); check(#PRINTED == before, "class quests: a level with nothing new says nothing")
LEVEL = 19; Fire("PLAYER_LEVEL_UP", 20)
check(#PRINTED == before + 1 and PRINTED[#PRINTED]:find("Level 20 opens", 1, true) and PRINTED[#PRINTED]:find("teaches Summon", 1, true), "class quests: a level that opens some says so once: " .. PRINTED[#PRINTED])
setmetatable(DONE, { __index = function() return true end })
C.Refresh()
check(win.list.empty:IsShown() and C.Plan().count == 0, "class quests: all done")
print("ALL PASSED")
