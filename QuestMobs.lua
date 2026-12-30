local _, ns = ...

-- Marks enemies your quests need: a yellow "!" with your progress ("2/8")
-- above their nameplate, so "kill 8 Skyhoppers" mobs stand out from the
-- rest of the field.
--
-- How: the game's own unit tooltip lists the quest objectives a unit
-- counts toward (TooltipDataRules.QuestObjective on the Forever branch:
-- line type 8, with `completed`); C_TooltipInfo.GetUnit gives those lines
-- to addons. When the client gives no lines, C_QuestLog's
-- UnitIsRelatedToActiveQuest is asked instead (a mark with no number).
--
-- The mark is SwiftQuest's own frame, parented to the plate (the way
-- GatherLog puts its glow on node plates); nothing is set on the game's
-- frames. It needs enemy nameplates on (the game's V key, or Options >
-- Nameplates); with them off there is nothing to put a mark on, and
-- SwiftQuest says so once.

local QUEST_OBJECTIVE = 8   -- Enum.TooltipDataLineType.QuestObjective
local ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local GOLD = { 1, 0.82, 0 }

local marks = {}    -- plate -> mark frame
local spare = {}
local units = {}    -- unit token -> true, for plates shown now
local tipped = false

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

local function Try(where, fn, ...)
    local ok, problem = pcall(fn, ...)
    if not ok and ns.LogError then pcall(ns.LogError, where, problem, "") end
    return ok, problem
end

local function On() return ns.db and ns.db.questMobs and true or false end

-- "2/8 Enchanted Skyhopper Exterminated" -> 2, 8.
local function Counts(text)
    local have, need = tostring(text or ""):match("(%d+)%s*/%s*(%d+)")
    return tonumber(have), tonumber(need)
end

-- What a unit is for: nil (nothing), or { text = "2/8" or "" }. Only
-- objectives still to do count.
function ns.QuestMobInfo(unit)
    if not Usable(unit) then return end
    local okAttack, enemy = pcall(UnitCanAttack, "player", unit)
    if not okAttack or not Usable(enemy) or not enemy then return end
    local okDead, dead = pcall(UnitIsDead, unit)
    if okDead and Usable(dead) and dead then return end
    local okPlayer, isPlayer = pcall(UnitIsPlayer, unit)
    if okPlayer and Usable(isPlayer) and isPlayer then return end
    if C_TooltipInfo and C_TooltipInfo.GetUnit then
        local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            local best, seen
            for _, line in ipairs(data.lines) do
                if type(line) == "table" and Usable(line.type) and line.type == QUEST_OBJECTIVE then
                    seen = true
                    local done = Usable(line.completed) and line.completed == true
                    local have, need = Counts(Usable(line.leftText) and line.leftText)
                    if have and need and have >= need then done = true end
                    if not done then
                        local text = have and need and (have .. "/" .. need) or ""
                        if not best or (best == "" and text ~= "") then best = text end
                    end
                end
            end
            if best then return { text = best } end
            -- The tooltip lists objectives and all of them are done.
            if seen then return end
        end
    end
    if C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest then
        local ok, related = pcall(C_QuestLog.UnitIsRelatedToActiveQuest, unit)
        if ok and Usable(related) and related == true then return { text = "" } end
    end
end

local function NewMark()
    local frame = CreateFrame("Frame")
    frame:SetSize(40, 24)
    local icon = frame:CreateTexture(nil, "OVERLAY")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", frame, "LEFT", 0, 0)
    icon:SetTexture(ICON)
    frame.icon = icon
    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalOutline")
    text:SetPoint("LEFT", icon, "RIGHT", 1, 0)
    text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    frame.text = text
    return frame
end

local function PlateFor(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if ok and Usable(plate) and type(plate) == "table" then return plate end
end

local function HideMark(plate)
    local frame = plate and marks[plate]
    if not frame then return end
    frame:Hide()
    frame:ClearAllPoints()
    frame:SetParent(nil)
    marks[plate] = nil
    spare[#spare + 1] = frame
end

ns.questMarks = 0   -- marks shown now (for the tests)

local function CountMarks()
    local n = 0
    for _ in pairs(marks) do n = n + 1 end
    ns.questMarks = n
end

function ns.UpdateQuestMark(unit)
    local plate = PlateFor(unit)
    if not plate then return end
    local info = On() and ns.QuestMobInfo(unit)
    if not info then
        HideMark(plate)
        CountMarks()
        return
    end
    local frame = marks[plate]
    if not frame then
        frame = table.remove(spare) or NewMark()
        frame:SetParent(plate)
        marks[plate] = frame
    end
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOM", plate, "TOP", 6, -4)
    frame.text:SetText(info.text)
    frame.unit = unit
    frame:Show()
    CountMarks()
end

function ns.QuestMarkText(unit)
    local plate = PlateFor(unit)
    local frame = plate and marks[plate]
    return frame and frame:IsShown() and (frame.text:GetText() or "") or nil
end

function ns.RefreshQuestMarks()
    for unit in pairs(units) do Try("QuestMarks", ns.UpdateQuestMark, unit) end
    if not On() then
        for plate in pairs(marks) do HideMark(plate) end
        CountMarks()
    end
end

-- With enemy nameplates off there's nothing to mark: said once a session,
-- the first time it matters (a quest objective to do).
local function TipIfNoPlates()
    if tipped or not On() then return end
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    if not get then return end
    local ok, value = pcall(get, "nameplateShowEnemies")
    if ok and Usable(value) and tostring(value) == "0" then
        tipped = true
        -- With a controller there is no V to press.
        local pad = ns.DPad and ns.DPad.PadUI and ns.DPad.PadUI()
        ns.Print("Quest enemies get a yellow ! above their nameplate, but enemy nameplates are off. "
            .. (pad and "To turn them on: the game's Options, then Nameplates." or "Press V (or Options > Nameplates) to turn them on."))
    end
end

-- Quest progress changes often in a fight: redrawn at most 5 times a second.
local pending = false
local function Soon()
    if pending then return end
    pending = true
    local after = C_Timer and C_Timer.After
    local function Run()
        pending = false
        ns.RefreshQuestMarks()
    end
    if after then after(0.2, Run) else Run() end
end

function ns.ToggleQuestMobs(quiet)
    ns.db.questMobs = not ns.db.questMobs
    ns.RefreshQuestMarks()
    if not quiet then
        ns.Print(ns.db.questMobs
            and "Quest enemies marked: a yellow ! and your progress (like 2/8) show above enemies a quest of yours needs. They need enemy nameplates on (V)."
            or "Quest enemies no longer marked.")
    end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "QUEST_LOG_UPDATE",
    "UNIT_QUEST_LOG_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED", "UNIT_FLAGS", "UNIT_HEALTH" }) do
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_LOGIN" then
        if C_Timer and C_Timer.After then C_Timer.After(10, function() Try("QuestMarksTip", TipIfNoPlates) end) end
        return
    end
    if event == "NAME_PLATE_UNIT_ADDED" then
        if not Usable(unit) then return end
        units[unit] = true
        Try("QuestMarks", ns.UpdateQuestMark, unit)
        return
    end
    if event == "NAME_PLATE_UNIT_REMOVED" then
        if not Usable(unit) then return end
        units[unit] = nil
        Try("QuestMarks", HideMark, PlateFor(unit))
        CountMarks()
        return
    end
    if event == "UNIT_FLAGS" or event == "UNIT_HEALTH" then
        -- A marked enemy that died loses its mark.
        if Usable(unit) and units[unit] then
            local plate = PlateFor(unit)
            if plate and marks[plate] then
                local ok, dead = pcall(UnitIsDead, unit)
                if ok and Usable(dead) and dead then Try("QuestMarks", ns.UpdateQuestMark, unit) end
            end
        end
        return
    end
    if event == "QUEST_ACCEPTED" then Try("QuestMarksTip", TipIfNoPlates) end
    Soon()
end)
