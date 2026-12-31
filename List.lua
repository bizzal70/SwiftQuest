local addonName, ns = ...

-- Text, buttons and a scrolling list with headings, drawn from plain colors:
-- taken over from MacroKit's Look.lua (keep the two alike). Works with the
-- mouse and a controller: the D-pad scrolls the row it arrives on into sight.

local L = { accent = { 0.85, 0.63, 0.40 }, BAR = 16 }
ns.Look = L

L.PAD = 12
L.QUESTION_MARK = 134400

-- Colors, by meaning.
L.GOLD = { 1, 0.82, 0 }          -- ready to add
L.GREEN = { 0.35, 0.95, 0.35 }   -- in your macros
L.BLUE = { 0.45, 0.78, 1 }       -- on your bars
L.GREY = { 0.6, 0.6, 0.6 }       -- not yet
L.CODE = { 0.62, 0.82, 1 }       -- a macro's own text

local function Num(value, default)
    value = tonumber(value)
    if value == nil or value ~= value then return default end
    return value
end
L.Num = Num

function L.Fill(frame, r, g, b, a, layer)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end

-- A 1-pixel frame around `frame`, in the accent color unless given one.
function L.Outline(frame, alpha, r, g, b)
    local accent = L.accent or { 0.85, 0.63, 0.40 }
    r, g, b = r or accent[1], g or accent[2], b or accent[3]
    local edges = {}
    local function Edge(point1, point2, isVertical)
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(r, g, b, alpha)
        edge:SetPoint(point1)
        edge:SetPoint(point2)
        if isVertical then edge:SetWidth(1) else edge:SetHeight(1) end
        edges[#edges + 1] = edge
    end
    Edge("TOPLEFT", "TOPRIGHT", false)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", false)
    Edge("TOPLEFT", "BOTTOMLEFT", true)
    Edge("TOPRIGHT", "BOTTOMRIGHT", true)
    return edges
end

function L.Text(parent, font, justify, wrap)
    local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    text:SetJustifyH(justify or "LEFT")
    text:SetWordWrap(wrap and true or false)
    text.fontName = font
    return text
end

-- The size of one of the game's fonts as this player has it.
function L.FontSize(fontName)
    local font = fontName and _G[fontName]
    if font and font.GetFont then
        local ok, _, size = pcall(font.GetFont, font)
        if ok and type(size) == "number" and size > 0 then return size end
    end
    return 12
end

-- How wide a text is as drawn, or an estimate from its length.
function L.TextWidth(text)
    local ok, width = pcall(text.GetStringWidth, text)
    if ok and type(width) == "number" and width > 0 then return width end
    local words = tostring(text.GetText and text:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return #words * L.FontSize(text.fontName) * 0.55
end

-- "|cffRRGGBBwords|r" for a color { r, g, b }.
function L.Paint(color, words)
    return ("|cff%02x%02x%02x%s|r"):format(color[1] * 255, color[2] * 255, color[3] * 255, words)
end

----------------------------------------------------------------------------
-- Buttons
----------------------------------------------------------------------------

-- style: "go" (green: the main thing to do), "quiet" (no frame until
-- hovered), or nil (framed). SetActive grays it out and lets the
-- controller's Y pass over it. SetLabel resizes it to its words.
function L.Button(parent, text, onClick, style, minWidth, height)
    local button = CreateFrame("Button", nil, parent)
    button.minWidth = minWidth or 64
    button:SetSize(button.minWidth, height or 28)
    if style == "go" then
        button.fill = L.Fill(button, 0.10, 0.30, 0.13, 1)
        L.Outline(button, 0.9, 0.35, 0.85, 0.40)
    elseif style == "quiet" then
        button.fill = L.Fill(button, 1, 1, 1, 0)
    else
        button.fill = L.Fill(button, 1, 1, 1, 0.07)
        L.Outline(button, 0.45)
    end
    -- Strong enough to follow with a controller (the game lights the
    -- button it is on).
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 0.85, 0.45, 0.22)
    button.label = L.Text(button, style == "go" and "GameFontNormal" or "GameFontHighlight", "CENTER")
    button.label:SetPoint("CENTER")
    button:SetScript("OnClick", function(self)
        if self.active ~= false then
            if ns.Try then ns.Try("press " .. tostring(text), onClick, self) else onClick(self) end
        end
    end)
    function button.SetActive(self, active)
        self.active = active and true or false
        if self.SetEnabled then self:SetEnabled(self.active) end
        self.label:SetAlpha(active and 1 or 0.4)
        if self.fill then self.fill:SetAlpha(active and 1 or 0.45) end
    end
    function button.SetLabel(self, words)
        self.label:SetText(words)
        local glyph = self.yGlyphSize and (self.yGlyphSize + 8) or 0
        local width = math.ceil(L.TextWidth(self.label) + 26 + glyph)
        if not self.fixed then self:SetWidth(math.max(self.minWidth, width)) end
    end
    button:SetLabel(text)
    button.active = true
    return button
end

function L.List(parent, options)
    local list = { rows = {}, heads = {}, at = 0, total = 0 }
    local box = CreateFrame("Frame", nil, parent)
    L.Fill(box, 0.075, 0.07, 0.07, 0.92)
    L.Outline(box, 0.25)
    list.frame = box
    local scroll = CreateFrame("ScrollFrame", nil, box)
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -L.BAR, 1)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(10, 10)
    scroll:SetScrollChild(content)
    list.scroll, list.content = scroll, content

    local bar = CreateFrame("Frame", nil, box)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetWidth(L.BAR - 3)
    bar:EnableMouse(true)
    bar:EnableMouseWheel(true)
    L.Fill(bar, 0, 0, 0, 0.35)
    -- Nothing for the controller's cursor to stop on.
    bar.padSkip = true
    if SmartNavigation_MarkFrameIgnored then pcall(SmartNavigation_MarkFrameIgnored, bar) end
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetWidth(L.BAR - 7)
    thumb:SetPoint("TOP")
    local accent = L.accent
    thumb:SetColorTexture(accent[1], accent[2], accent[3], 0.7)
    list.bar = bar

    local function View() return Num(scroll:GetHeight(), 0) end
    local function Range() return math.max(0, list.total - View()) end
    local function PlaceThumb()
        local range, view = Range(), View()
        bar:SetShown(range > 0)
        if range > 0 and view > 0 then
            local size = math.max(36, view * view / (view + range))
            list.thumbSize = size
            thumb:SetHeight(size)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOP", bar, "TOP", 0, -(list.at / range * (view - size)))
        end
    end
    function list:ScrollTo(offset)
        self.at = math.max(0, math.min(Range(), Num(offset, 0)))
        scroll:SetVerticalScroll(self.at)
        PlaceThumb()
    end
    -- The controller's cursor came to `row`: bring it into sight, with room
    -- for the heading above it.
    function list:Reveal(row)
        local view = View()
        if not row.top or view <= 0 then return end
        local height = row.height or 40
        if row.top - 30 < self.at then self:ScrollTo(row.top - 30)
        elseif row.top + height + 10 > self.at + view then self:ScrollTo(row.top + height + 10 - view) end
    end
    local function Wheel(_, delta) list:ScrollTo(list.at - Num(delta, 0) * 80) end
    scroll:SetScript("OnMouseWheel", Wheel)
    bar:SetScript("OnMouseWheel", Wheel)
    scroll:SetScript("OnVerticalScroll", function(_, offset)
        if type(offset) == "number" then list.at = offset; PlaceThumb() end
    end)
    -- The bar: press or hold anywhere on it to slide the list there.
    local function SlideToPointer()
        local _, y = GetCursorPosition()
        local topEdge = Num(bar:GetTop(), nil)
        local scale = Num(bar:GetEffectiveScale(), 1)
        local view = View()
        if not topEdge or view <= 0 then return end
        local share = (topEdge - y / scale) / view
        list:ScrollTo(share * list.total - view / 2)
    end
    bar:SetScript("OnMouseDown", function()
        SlideToPointer()
        bar:SetScript("OnUpdate", function()
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then bar:SetScript("OnUpdate", nil); return end
            SlideToPointer()
        end)
    end)
    bar:SetScript("OnMouseUp", function() bar:SetScript("OnUpdate", nil) end)
    bar:SetScript("OnHide", function() bar:SetScript("OnUpdate", nil) end)

    list.empty = L.Text(box, "GameFontHighlight", "CENTER", true)
    list.empty:SetPoint("TOPLEFT", 24, -40)
    list.empty:SetPoint("TOPRIGHT", -24, -40)
    list.empty:SetTextColor(0.75, 0.75, 0.75)

    local function MakeHead(index)
        local head = CreateFrame("Frame", nil, content)
        head:SetHeight(28)
        head.text = L.Text(head, "GameFontNormalSmall")
        head.text:SetPoint("BOTTOMLEFT", 8, 6)
        head.text:SetTextColor(accent[1], accent[2], accent[3])
        local rule = head:CreateTexture(nil, "ARTWORK")
        rule:SetPoint("BOTTOMLEFT", 8, 2)
        rule:SetPoint("BOTTOMRIGHT", -8, 2)
        rule:SetHeight(1)
        rule:SetColorTexture(accent[1], accent[2], accent[3], 0.3)
        list.heads[index] = head
        return head
    end

    local function MakeRow(index)
        local row = CreateFrame("Button", nil, content)
        row.stripe = L.Fill(row, 1, 1, 1, 0)
        row.chosen = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        row.chosen:SetAllPoints()
        row.chosen:SetColorTexture(accent[1], accent[2], accent[3], 0.16)
        row.chosen:Hide()
        row.mark = row:CreateTexture(nil, "ARTWORK")
        row.mark:SetPoint("TOPLEFT")
        row.mark:SetPoint("BOTTOMLEFT")
        row.mark:SetWidth(3)
        row.mark:SetColorTexture(accent[1], accent[2], accent[3], 1)
        row.mark:Hide()
        local hover = row:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints()
        hover:SetColorTexture(1, 0.85, 0.45, 0.12)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetPoint("LEFT", 8, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = L.Text(row, "GameFontHighlight")
        row.desc = L.Text(row, "GameFontDisableSmall")
        row.tag = L.Text(row, "GameFontNormalSmall")
        row.status = L.Text(row, "GameFontHighlightSmall", "RIGHT")
        -- The row's own button: Add, To bar, or whatever it needs.
        row.add = L.Button(row, "Add", function() if options.onAction then options.onAction(row) end end, nil, 70, 26)
        row.add:SetPoint("RIGHT", -6, 0)
        row.add.lookRow = row
        row.lookRow = row
        row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart", function(self) if options.onDrag then ns.Try("drag", options.onDrag, self) end end)
        row:SetScript("OnClick", function(self) if options.onSelect then ns.Try("select", options.onSelect, self) end end)
        row:SetScript("OnEnter", function(self) if options.onHover then ns.Try("hover", options.onHover, self) end end)
        row:SetScript("OnLeave", function() if options.onHover then ns.Try("hover", options.onHover, nil) end end)
        row.padList, row.padIndex = list, index
        list.rows[index] = row
        return row
    end

    -- entries: { { head = "words" } or { item = anything } }. fill(row, item)
    -- sets the row's words, icon and button. Returns the rows shown.
    function list:Set(entries, fill)
        local width = math.max(10, Num(scroll:GetWidth(), parent.listWidth or 400))
        local rowHeight = options.rowHeight and options.rowHeight() or 44
        local y, rowCount, headCount = 0, 0, 0
        local shown = {}
        for _, entry in ipairs(entries) do
            if entry.head then
                headCount = headCount + 1
                local head = self.heads[headCount] or MakeHead(headCount)
                head:ClearAllPoints()
                head:SetPoint("TOPLEFT", 0, -y)
                head:SetWidth(width)
                head.text:SetText(entry.head)
                head:Show()
                y = y + 28
            else
                rowCount = rowCount + 1
                local row = self.rows[rowCount] or MakeRow(rowCount)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetSize(width, rowHeight)
                row.top, row.height = y, rowHeight
                row.stripe:SetColorTexture(1, 1, 1, rowCount % 2 == 0 and 0.03 or 0)
                local iconSize = rowHeight - 10
                row.icon:SetSize(iconSize, iconSize)
                row.name:ClearAllPoints()
                row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)
                row.desc:ClearAllPoints()
                row.desc:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 1)
                row.item = entry.item
                fill(row, entry.item)
                -- The words stop short of the status or the button at the right.
                local right = 10
                if row.add:IsShown() then right = right + Num(row.add:GetWidth(), 70) + 6 end
                local statusWidth = 0
                row.status:SetWidth(0)      -- measured in full, not as last cut off
                if row.status:GetText() and row.status:GetText() ~= "" then
                    statusWidth = math.min(options.statusWidth or 150, math.ceil(L.TextWidth(row.status)) + 4)
                end
                row.status:ClearAllPoints()
                row.status:SetPoint("RIGHT", row, "RIGHT", -right, 0)
                row.status:SetWidth(statusWidth)
                local textRight = right + statusWidth + 8
                -- A tag ("New") sits above the status: the words stop short of it too.
                local tagText = row.tag:GetText()
                if tagText and tagText ~= "" then
                    textRight = math.max(textRight, right + math.ceil(L.TextWidth(row.tag)) + 8)
                end
                row.name:SetPoint("RIGHT", row, "RIGHT", -textRight, 0)
                row.desc:SetPoint("RIGHT", row, "RIGHT", -textRight, 0)
                row.tag:ClearAllPoints()
                row.tag:SetPoint("BOTTOMRIGHT", row.status, "TOPRIGHT", 0, 1)
                row:Show()
                shown[#shown + 1] = row
                y = y + rowHeight
            end
        end
        for index = rowCount + 1, #self.rows do self.rows[index]:Hide(); self.rows[index].item = nil end
        for index = headCount + 1, #self.heads do self.heads[index]:Hide() end
        self.total = y
        content:SetSize(width, math.max(1, y))
        self:ScrollTo(self.at)
        return shown
    end

    -- The chosen row is lit, with a mark down its left edge.
    function list:Mark(item)
        for _, row in ipairs(self.rows) do
            local on = row:IsShown() and item ~= nil and row.item == item
            row.chosen:SetShown(on)
            row.mark:SetShown(on)
        end
    end
    return list
end

