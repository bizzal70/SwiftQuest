local addonName, ns = ...

-- A button on the game's Settings page that closes the Settings window and
-- then does `after`. It presses the Settings window's own Close button as a
-- secure click, so the close is the player's own, as if they had pressed it.
-- Closing it from addon code (HideUIPanel) can leave the controller stuck.
local function CloseSettingsThen(button, after)
    button:RegisterForClicks("AnyUp", "AnyDown")
    local function Arm()
        if InCombatLockdown and InCombatLockdown() then return end
        local close = SettingsPanel and SettingsPanel.CloseButton
        button:SetAttribute("type", close and "click" or nil)
        button:SetAttribute("clickbutton", close)
    end
    Arm()
    button:HookScript("OnShow", Arm)
    local last = -1
    button:SetScript("PostClick", function(...)
        local now = GetTime and GetTime() or 0
        if now - last < 0.3 then return end
        last = now
        after(...)
    end)
end

-- A small options window, drawn from plain colours so it needs no texture
-- files. Everything here can also be set with /swiftquest.

local ACCENT_R, ACCENT_G, ACCENT_B = 0.85, 0.63, 0.40

local window, title
local controls = {}

local function Fill(frame, r, g, b, a)
    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end

local function Outline(frame, alpha)
    local function Edge(point1, point2, isVertical)
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, alpha)
        edge:SetPoint(point1)
        edge:SetPoint(point2)
        if isVertical then edge:SetWidth(1) else edge:SetHeight(1) end
    end
    Edge("TOPLEFT", "TOPRIGHT", false)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", false)
    Edge("TOPLEFT", "BOTTOMLEFT", true)
    Edge("TOPRIGHT", "BOTTOMRIGHT", true)
end

-- A row that reads its text and tick from the saved settings each time it
-- is refreshed, and changes them when clicked.
local function CreateRow(parent, y, isCheckbox, getText, isTicked, onClick)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(300, 24)
    row.isCheckbox = isCheckbox
    row:SetPoint("TOPLEFT", 14, y)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.07)

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.label = label
    local tick
    if isCheckbox then
        local box = CreateFrame("Frame", nil, row)
        box:SetSize(14, 14)
        box:SetPoint("LEFT", 2, 0)
        Fill(box, 0, 0, 0, 0.5)
        Outline(box, 0.7)
        tick = box:CreateTexture(nil, "ARTWORK")
        tick:SetPoint("TOPLEFT", 3, -3)
        tick:SetPoint("BOTTOMRIGHT", -3, 3)
        tick:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 1)
        label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    else
        Fill(row, 1, 1, 1, 0.06)
        Outline(row, 0.35)
        label:SetPoint("CENTER")
    end

    function row.Refresh()
        label:SetText(getText())
        if tick then
            tick:SetShown(isTicked() and true or false)
        end
    end
    row:SetScript("OnClick", function()
        onClick()
        ns.RefreshOptions()
    end)
    controls[#controls + 1] = row
    return row
end

local function CreateWindow()
    window = CreateFrame("Frame", addonName .. "Options", UIParent)
    window:SetSize(328, 400)
    -- Where you last put it, or the middle.
    local saved = ns.db.optionsPoint
    if type(saved) == "table" and saved[1] then
        window:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        window:SetPoint("CENTER")
    end
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        ns.db.optionsPoint = { point, relativePoint, x, y }
    end)
    window:Hide()
    Fill(window, 0.05, 0.05, 0.06, 0.97)
    Outline(window, 0.55)
    -- Lets Escape close the window.
    tinsert(UISpecialFrames, addonName .. "Options")

    ns.CloseWithPadB(_G[addonName .. "Options"], addonName .. "Options")
    title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("SwiftQuest")

    local close = CreateFrame("Button", nil, window)
    close:SetSize(30, 30)
    close:SetPoint("TOPRIGHT", -2, -2)
    local closeHover = close:CreateTexture(nil, "HIGHLIGHT")
    closeHover:SetAllPoints()
    closeHover:SetColorTexture(0.9, 0.2, 0.2, 0.45)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    closeLabel:SetPoint("CENTER")
    closeLabel:SetText("x")
    close:SetScript("OnClick", function() window:Hide() end)
    window.how = ns.HowToButton(window, "How to use", 92, 24)
    window.how:SetPoint("RIGHT", close, "LEFT", -4, 0)
    window.how:SetScript("OnClick", function() ns.ShowHowTo(window) end)

    -- The class quests page (Coming.lua): this window steps aside for it.
    window.class = CreateRow(window, -46, false,
        function() return "Class quests: now and coming up" end, nil,
        function() ns.Coming.Show(window) end)
    window.class.padDoes = "Open Class quests"
    window.padFirst = function() return window.class end      -- where the controller's cursor starts

    -- Paused: the same as the Pause key and /swiftquest pause. For this
    -- session only, so it's never left on by mistake.
    CreateRow(window, -82, true,
        function() return "Paused for this session" end,
        function() return ns.paused end,
        function() ns.TogglePause() end)
    CreateRow(window, -118, true,
        function() return "Accept quests when they are offered" end,
        function() return ns.db.accept end,
        function() ns.db.accept = not ns.db.accept end)
    CreateRow(window, -146, true,
        function() return "Hand in finished quests" end,
        function() return ns.db.turnIn end,
        function() ns.db.turnIn = not ns.db.turnIn end)
    CreateRow(window, -182, true,
        function() return "Leave low-level (gray) quests to me" end,
        function() return ns.db.skipTrivial end,
        function() ns.db.skipTrivial = not ns.db.skipTrivial end)
    CreateRow(window, -210, true,
        function() return "Leave repeatable quests to me" end,
        function() return ns.db.skipRepeatable end,
        function() ns.db.skipRepeatable = not ns.db.skipRepeatable end)
    CreateRow(window, -238, true,
        function() return "Leave group, dungeon and elite quests to me" end,
        function() return ns.db.skipGroup end,
        function() ns.db.skipGroup = not ns.db.skipGroup end)
    CreateRow(window, -266, true,
        function() return "Keep two places free in the quest log" end,
        function() return ns.db.keepLogRoom end,
        function() ns.db.keepLogRoom = not ns.db.keepLogRoom end)
    CreateRow(window, -302, true,
        function() return "Mark the best rewards (never picks one)" end,
        function() return ns.db.rewardHelper end,
        function() ns.db.rewardHelper = not ns.db.rewardHelper end)
    CreateRow(window, -330, true,
        function() return "Show quest levels (colored by difficulty)" end,
        function() return ns.db.questLevels end,
        function() ns.ToggleQuestLevels(true) end)
    CreateRow(window, -358, true,
        function() return "Mark quest enemies (a ! over their nameplate)" end,
        function() return ns.db.questMobs end,
        function() ns.ToggleQuestMobs(true) end)

    -- Wrapped to the window's width: on one line it ran off the edge.
    local hint = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 16, 12)
    hint:SetWidth(296)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    window.hint = hint
end

-- As wide as the longest line needs, and tall enough for the hint under
-- the last row (a bigger text size, or a handheld's scaling, makes the text
-- wider than the window was made for, and the hint wraps onto more lines).
local ROW_WIDTH, WINDOW_WIDTH, WINDOW_HEIGHT = 300, 328, 428
local LAST_ROW_BOTTOM = 358 + 24   -- the lowest row's top plus its height
function ns.FitOptions()
    if not window then return end
    local widest = ROW_WIDTH
    for _, control in ipairs(controls) do
        local width = tonumber((control.label:GetStringWidth())) or 0
        -- A tick box and its gap come before a checkbox's text; a button's text is centred.
        local needed = control.isCheckbox and (2 + 14 + 8 + width + 10) or (width + 24)
        if needed > widest then widest = math.ceil(needed) end
    end
    for _, control in ipairs(controls) do control:SetWidth(widest) end
    -- Wide enough for the title (Paused too) beside How to use as well.
    local titleWidth = tonumber((title:GetStringWidth())) or 0
    local windowWidth = math.ceil(math.max(WINDOW_WIDTH, widest + 28, titleWidth + (tonumber((window.how:GetWidth())) or 92) + 66))
    window:SetWidth(windowWidth)
    local hint = window.hint
    local hintHeight = 0
    if hint then
        hint:SetWidth(windowWidth - 32)
        hintHeight = tonumber((hint:GetStringHeight())) or 0
    end
    -- 10 between the last row and the hint, 12 under the hint (its anchor).
    window:SetHeight(math.max(WINDOW_HEIGHT, math.ceil(LAST_ROW_BOTTOM + 10 + hintHeight + 12)))
    return widest
end

function ns.RefreshOptions()
    if not window then return end
    for _, control in ipairs(controls) do
        control.Refresh()
    end
    -- Said in the title too, so a paused SwiftQuest is never a mystery.
    title:SetText(ns.paused and "SwiftQuest  |cffff9933Paused|r" or "SwiftQuest")
    window.hint:SetText(ns.PadHints.PadUI()
        and "To do a quest by hand, tick Paused at the top first. (With a keyboard you'd hold Shift, which a controller can't do.) Untick it when you're done."
        or "Hold Shift while talking to someone to do it by hand that once. Paused (top row, or its key) leaves every quest to you.")
    ns.FitOptions()
end

function ns.OptionsShown()
    return window ~= nil and window:IsShown() and true or false
end

-- The steps "How to use" shows (HowTo.lua): only what is switched on.
ns.HOWTO = {
    title = "How to use SwiftQuest",
    back = "To open SwiftQuest's options: the game's Options > AddOns > SwiftQuest, or type /swiftquest. How to use is at the top.",
    steps = function()
        local steps = {}
        local function Step(icon, head, text)
            steps[#steps + 1] = { icon = "Interface\\Icons\\" .. icon, head = head, text = text }
        end
        local db = ns.db
        Step("INV_Misc_Book_08", "Just talk to quest givers",
            (db.accept and db.turnIn and "SwiftQuest accepts their quests and hands in your finished ones by itself.")
            or (db.accept and "SwiftQuest accepts their quests by itself. Handing in is switched off in its options.")
            or (db.turnIn and "SwiftQuest hands in your finished quests by itself. Accepting is switched off in its options.")
            or "Accepting and handing in are both switched off now. Tick them in SwiftQuest's options.")
        Step("INV_Misc_Note_01", "Want to read a quest first?", ns.PadHints.PadUI()
            and "Tick Paused at the top of SwiftQuest's options. Untick it when you're done."
            or "Hold Shift while you talk to the quest giver.")
        Step("INV_Misc_Coin_02", "You always choose the reward", db.rewardHelper
            and "A green arrow marks what may be an upgrade. A coin marks what sells for the most."
            or "When a quest offers a choice, SwiftQuest stops and waits for you.")
        local left = {}
        if db.skipTrivial then left[#left + 1] = "low-level (gray)" end
        if db.skipRepeatable then left[#left + 1] = "repeatable" end
        if db.skipGroup then left[#left + 1] = "group" end
        if #left > 0 then
            local last = table.remove(left)
            Step("INV_Misc_QuestionMark", "A quest wasn't accepted?",
                "SwiftQuest leaves " .. (#left > 0 and table.concat(left, ", ") .. " and " or "") .. last
                .. " quests to you. You can change that in its options.")
        end
        if db.questMobs then
            Step("Ability_Hunter_SniperShot", "A yellow ! above an enemy",
                "You need it for a quest. The numbers are how far you are, like 2/8.")
        end
        if #steps < 5 then
            Step("INV_Misc_Map_01", "Class quests",
                "At the top of the options: which quests your class can start now and at the next levels, and the way there.")
        end
        return steps
    end,
}

function ns.ToggleOptions()
    if not window then CreateWindow() end
    if window:IsShown() then
        window:Hide()
    elseif not ns.HowToFirst(window) then
        ns.RefreshOptions()
        window:Show()
        -- Again once the text has been drawn and measured.
        if C_Timer and C_Timer.After then C_Timer.After(0, function() ns.Try("FitOptions", ns.FitOptions) end) end
    end
end

-- Listed in the game's own Options > AddOns, with a button that opens this
-- window: that's where many players look first.
local function RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("SwiftQuest")
    local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    text:SetWidth(520)
    text:SetJustifyH("LEFT")
    text:SetText("Accepts quests and hands them in as soon as you talk to the quest giver. It never picks a reward or pays gold.")
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate,SecureActionButtonTemplate")
    open:SetSize(220, 26)
    -- A secure button can't be anchored to a line of text (the game refuses
    -- and the page is never listed): to the page, just below the text.
    open:SetPoint("TOPLEFT", text:GetParent(), "TOPLEFT", 16, -58 - math.max(15, text.GetStringHeight and tonumber((text:GetStringHeight())) or 30))
    open:SetText("Open SwiftQuest's options")
    CloseSettingsThen(open, function()
        ns.ToggleOptions()
    end)
    local category = Settings.RegisterCanvasLayoutCategory(panel, "SwiftQuest")
    Settings.RegisterAddOnCategory(category)
end
ns.Try("RegisterSettings", RegisterSettings)
