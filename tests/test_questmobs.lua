-- 0.12.0: a yellow ! and your progress above enemies a quest needs.
-- The game's side copies Forever's own: the unit tooltip's quest objective
-- lines (type 8, with `completed`), nameplates by unit token.
IsShiftKeyDown = function() return false end
C_Timer.After = function(_, fn) fn() end

local PLATES, TIPS, DEAD, RELATED = {}, {}, {}, {}
UNITS = UNITS or {}
C_NamePlate = { GetNamePlateForUnit = function(unit) return PLATES[unit] end }
C_TooltipInfo = { GetUnit = function(unit) return TIPS[unit] and { lines = TIPS[unit] } or nil end }
C_QuestLog = C_QuestLog or {}
C_QuestLog.UnitIsRelatedToActiveQuest = function(unit) return RELATED[unit] == true end
UnitIsDead = function(unit) return DEAD[unit] == true end
UnitIsPlayer = function() return false end
local CVARS = { nameplateShowEnemies = "1" }
local getCVar = C_CVar.GetCVar
C_CVar.GetCVar = function(name) if CVARS[name] then return CVARS[name] end return getCVar(name) end

local ns = LoadAddon(ADDON_DIR, "SwiftQuest")
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end
Fire("ADDON_LOADED", "SwiftQuest")
Fire("PLAYER_LOGIN")
check(ns.db.questMobs == true, "quest marks start on")

local function Enemy(unit, lines)
    UNITS[unit] = { friendly = false }
    PLATES[unit] = CreateFrame("Frame")
    TIPS[unit] = lines
end
local function Objective(text, done) return { type = 8, leftText = text, completed = done } end

Enemy("nameplate1", { { type = 0, leftText = "Skyhopper" }, { type = 17, leftText = "Bugged" }, Objective("2/8 Enchanted Skyhopper Exterminated", false) })
Enemy("nameplate2", { { type = 0, leftText = "Wolf" } })
Enemy("nameplate3", { Objective("8/8 Enchanted Skyhopper Exterminated", true) })
Enemy("nameplate4", nil)
RELATED.nameplate4 = true
UNITS.nameplate5 = { friendly = true }
PLATES.nameplate5 = CreateFrame("Frame")
TIPS.nameplate5 = { Objective("0/1 Talk to the Guard", false) }
for i = 1, 5 do Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end

check(ns.QuestMarkText("nameplate1") == "2/8", "a Skyhopper a quest needs shows its progress")
check(ns.QuestMarkText("nameplate2") == nil, "an enemy no quest needs isn't marked")
check(ns.QuestMarkText("nameplate3") == nil, "nor one whose objective is done")
check(ns.QuestMarkText("nameplate4") == "", "without tooltip lines, the game's quest answer still marks it (no number)")
check(ns.QuestMarkText("nameplate5") == nil, "friendly units aren't marked")
check(ns.questMarks == 2, "two marks: " .. ns.questMarks)

-- Progress moves on.
TIPS.nameplate1[3] = Objective("3/8 Enchanted Skyhopper Exterminated", false)
Fire("QUEST_LOG_UPDATE")
check(ns.QuestMarkText("nameplate1") == "3/8", "the number follows your progress")
-- It dies: the mark goes.
DEAD.nameplate1 = true
Fire("UNIT_HEALTH", "nameplate1")
check(ns.QuestMarkText("nameplate1") == nil, "a dead enemy loses its mark")
DEAD.nameplate1 = nil
-- The plate goes away.
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate4")
check(ns.questMarks <= 1 and ns.QuestMarkText("nameplate4") == nil, "a plate that goes takes its mark with it")
-- Secret values are left alone.
issecretvalue = function(v) return v == "secret" end
TIPS.nameplate6 = { { type = 8, leftText = "secret", completed = "secret" } }
UNITS.nameplate6 = { friendly = false }
PLATES.nameplate6 = CreateFrame("Frame")
Fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
check(ns.QuestMarkText("nameplate6") == "", "a withheld objective still marks it, without a number")
issecretvalue = nil

-- Off: every mark goes; on: back.
Fire("QUEST_LOG_UPDATE")
SlashCmdList.SWIFTQUEST("marks")
check(ns.db.questMobs == false and ns.questMarks == 0 and PRINTED[#PRINTED]:find("no longer marked", 1, true), "/swiftquest marks turns them off")
SlashCmdList.SWIFTQUEST("marks")
check(ns.db.questMobs == true and ns.QuestMarkText("nameplate1") == "3/8", "and on again")

-- Enemy nameplates off: said once.
CVARS.nameplateShowEnemies = "0"
local said = #PRINTED
Fire("QUEST_ACCEPTED", 1)
Fire("QUEST_ACCEPTED", 2)
check(#PRINTED == said + 1 and PRINTED[#PRINTED]:find("enemy nameplates are off", 1, true), "with enemy nameplates off it says how to turn them on, once")

check(PRINTED[#PRINTED]:find("Press V", 1, true), "with a keyboard: the key")
-- The same with a controller, in a new session.
do
    local input = InputUtil
    InputUtil = { IsGamepadUIEnabled = function() return true end }
    LoadAddon(ADDON_DIR, "SwiftQuest")
    Fire("ADDON_LOADED", "SwiftQuest"); Fire("PLAYER_LOGIN")
    Fire("QUEST_ACCEPTED", 3)
    local text = PRINTED[#PRINTED]
    check(text:find("Options, then Nameplates", 1, true) and not text:find("Press V", 1, true), "with a controller: where to find it, no key")
    InputUtil = input
end

-- A client without these functions: no marks, no errors.
C_TooltipInfo, C_NamePlate = nil, nil
Fire("QUEST_LOG_UPDATE")
Fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
check(true, "a client without nameplate or tooltip functions raises no error")
