-- Nullgate's PvP Tracker: the window. Tabs (everyone, who attacked you, who you attacked, kills),
-- filters, the sortable table of enemy players, and a right-click menu (copy name, KOS, note, remove).
local _, ns = ...

local L = ns.L
local Data, History = ns.Data, ns.History

local UI = {}
ns.UI = UI

local FULL_TITLE = "Nullgate's PvP Tracker - Forever"
local ROWS, ROW_HEIGHT, LIST_TOP = 16, 18, -142
local frame, rows, headers, countText
local controls = {} -- every control that shows a setting, refreshed together
local offset, shown = 0, {}
local menu, editBox

local function Columns()
    return {
        { key = "name", label = L["Name"], width = 140 },
        { key = "level", label = L["Level"], width = 40, justify = "CENTER" },
        { key = "class", label = L["Class"], width = 76 },
        { key = "race", label = L["Race"], width = 72 },
        { key = "guild", label = L["Guild"], width = 120 },
        { key = "attackedMe", label = L["Hit you"], width = 56, justify = "CENTER" },
        { key = "iAttacked", label = L["You hit"], width = 56, justify = "CENTER" },
        { key = "killedMe", label = L["Killed you"], width = 64, justify = "CENTER" },
        { key = "iKilled", label = L["You killed"], width = 64, justify = "CENTER" },
        { key = "last", label = L["Last fought"], width = 80, justify = "CENTER" },
        { key = "zone", label = L["Zone"], width = 110 },
        { key = "note", label = L["Note"], width = 104 },
    }
end

local VIEWS = { "all", "in", "out", "kills" }
local function ViewName(view)
    return ({ all = L["Everyone"], ["in"] = L["Attacked you"], out = L["You attacked"], kills = L["Kills"] })[view]
end

local function Filters() return ns.db.filters end

local function SetTitle(f, title)
    if type(f.SetTitle) == "function" then f:SetTitle(title)
    elseif type(f.TitleText) == "table" then f.TitleText:SetText(title)
    elseif f.TitleContainer and f.TitleContainer.TitleText then f.TitleContainer.TitleText:SetText(title) end
end

local function Label(parent, text, x, y, template)
    local label = parent:CreateFontString(nil, "ARTWORK", template or "GameFontNormal")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    label:SetText(text)
    return label
end

-- --- The menu and the text box ----------------------------------------------------------

-- A small box for copying a name or writing a note. onEnter(text) runs on Enter (nil = copy only).
local function ShowEditBox(title, text, onEnter)
    if not editBox then
        local f = CreateFrame("Frame", "NullgatesPvPTrackerEdit", UIParent, "BasicFrameTemplateWithInset")
        f:SetSize(300, 80)
        f:SetFrameStrata("DIALOG")
        f:SetPoint("CENTER")
        local box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        box:SetSize(250, 20)
        box:SetPoint("CENTER", f, "CENTER", 0, -8)
        box:SetAutoFocus(true)
        box:SetScript("OnEscapePressed", function() f:Hide() end)
        box:SetScript("OnEnterPressed", function(self)
            if f.onEnter then f.onEnter(self:GetText() or "") end
            f:Hide()
        end)
        f.box = box
        editBox = f
        if UISpecialFrames then table.insert(UISpecialFrames, "NullgatesPvPTrackerEdit") end
    end
    SetTitle(editBox, title)
    editBox.onEnter = onEnter
    editBox:Show()
    editBox.box:SetText(text or "")
    editBox.box:SetFocus()
    editBox.box:HighlightText()
end

local function MenuItems()
    return {
        { function(p) return p.kos and L["Remove KOS"] or L["Mark KOS"] end, function(p) History.SetKOS(p, not p.kos); ns.Marks.RefreshAll(); UI.Refresh() end },
        { function() return L["Edit note"] end, function(p)
            ShowEditBox(L["Note"], p.note, function(text) History.SetNote(p, text); UI.Refresh() end)
        end },
        { function() return L["Copy name"] end, function(p) ShowEditBox(L["Copy name"], p.name) end },
        { function() return L["Remove"] end, function(p) History.Remove(p); ns.Marks.RefreshAll(); UI.Refresh() end },
    }
end

local function ShowMenu(p)
    if not menu then
        local items = MenuItems()
        menu = CreateFrame("Frame", "NullgatesPvPTrackerMenu", UIParent, "BasicFrameTemplateWithInset")
        menu:SetSize(160, 40 + #items * 28)
        menu:SetFrameStrata("DIALOG")
        menu:SetClampedToScreen(true)
        menu.buttons = {}
        for i, item in ipairs(items) do
            local button = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
            button:SetSize(136, 22)
            button:SetPoint("TOP", menu, "TOP", 0, -28 - (i - 1) * 28)
            button.label = item[1]
            button:SetScript("OnClick", function()
                local entry = menu.entry
                menu:Hide()
                if entry then item[2](entry) end
            end)
            menu.buttons[i] = button
        end
        if UISpecialFrames then table.insert(UISpecialFrames, "NullgatesPvPTrackerMenu") end
    end
    menu.entry = p
    SetTitle(menu, p.name)
    for _, button in ipairs(menu.buttons) do button:SetText(button.label(p)) end
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    menu:Show()
end

-- --- Building ---------------------------------------------------------------------------

local function TabButton(view, x)
    local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    button:SetSize(110, 22)
    button:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -30)
    button:SetText(ViewName(view))
    button:SetScript("OnClick", function() Filters().view = view; offset = 0; UI.Refresh() end)
    function button.Update()
        local on = (Filters().view or "all") == view
        if on then button:LockHighlight() else button:UnlockHighlight() end
        local label = button:GetFontString()
        if label then label:SetTextColor(on and 1 or 0.6, on and 0.82 or 0.6, on and 0 or 0.6) end
    end
    controls[#controls + 1] = button
end

local function ClassButton(token, x, y)
    local button = CreateFrame("Button", nil, frame)
    button:SetSize(24, 24)
    button:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[token]
    if coords then
        icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    else
        icon:SetColorTexture(0.3, 0.3, 0.3)
    end
    button:SetScript("OnClick", function()
        local classes = Filters().classes
        classes[token] = (not classes[token]) or nil
        UI.Refresh()
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(Data.ClassName(token))
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function button.Update()
        local classes = Filters().classes
        button:SetAlpha((classes[token] or not next(classes)) and 1 or 0.3)
    end
    controls[#controls + 1] = button
end

local function Input(width, x, y, field, tip)
    local box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput then Filters()[field] = self:GetText() or ""; offset = 0; UI.Refresh() end
    end)
    if tip then
        box:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(tip)
            GameTooltip:Show()
        end)
        box:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    function box.Update()
        if not box:HasFocus() then box:SetText(Filters()[field] or "") end
    end
    controls[#controls + 1] = box
end

local function BuildFilters()
    for i, view in ipairs(VIEWS) do TabButton(view, 14 + (i - 1) * 114) end
    Label(frame, L["Class"], 14, -66)
    for i, token in ipairs(Data.CLASSES) do ClassButton(token, 70 + (i - 1) * 26, -60) end
    Label(frame, L["Levels"], 318, -66)
    Input(90, 378, -62, "levels", L["Levels, e.g. 20-29, 58-60 or 55+"])
    Label(frame, L["Search"], 484, -66)
    Input(140, 546, -62, "text", L["Names, guilds, zones and notes"])
    local kos = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    kos:SetSize(22, 22)
    kos:SetPoint("TOPLEFT", frame, "TOPLEFT", 700, -61)
    kos:SetScript("OnClick", function(self) Filters().kos = self:GetChecked() and true or false; UI.Refresh() end)
    Label(frame, L["KOS only"], 724, -66, "GameFontHighlightSmall")
    function kos.Update() kos:SetChecked(Filters().kos and true or false) end
    controls[#controls + 1] = kos
    local clear = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    clear:SetSize(116, 20)
    clear:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, -62)
    clear:SetText(L["Clear filters"])
    clear:SetScript("OnClick", function()
        local view = Filters().view
        ns.db.filters = { view = view, classes = {}, levels = "", text = "", kos = false }
        offset = 0
        UI.Refresh()
    end)
end

local function SortBy(key)
    local sort = ns.db.sort
    if IsShiftKeyDown and IsShiftKeyDown() and sort[1] and sort[1].key ~= key then
        if sort[2] and sort[2].key == key then sort[2].desc = not sort[2].desc
        else sort[2] = { key = key, desc = false } end
    elseif sort[1] and sort[1].key == key then
        sort[1].desc = not sort[1].desc
    else
        local numeric = key == "level" or key == "last" or key == "attackedMe" or key == "iAttacked" or key == "killedMe" or key == "iKilled"
        ns.db.sort = { { key = key, desc = numeric } }
    end
    UI.Refresh()
end

local function BuildTable()
    headers, rows = {}, {}
    local columns = Columns()
    local x = 12
    for _, col in ipairs(columns) do
        local header = CreateFrame("Button", nil, frame)
        header:SetSize(col.width, 18)
        header:SetPoint("TOPLEFT", frame, "TOPLEFT", x, LIST_TOP + 20)
        local label = header:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        label:SetAllPoints()
        label:SetJustifyH(col.justify or "LEFT")
        header.text, header.col = label, col
        header:SetScript("OnClick", function() SortBy(col.key) end)
        header:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        headers[#headers + 1] = header
        x = x + col.width + 2
    end
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, frame)
        row:SetSize(x - 12, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, LIST_TOP - (i - 1) * ROW_HEIGHT)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.cells = {}
        local cx = 0
        for _, col in ipairs(columns) do
            local cell = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            cell:SetPoint("LEFT", row, "LEFT", cx, 0)
            cell:SetSize(col.width, ROW_HEIGHT)
            cell:SetJustifyH(col.justify or "LEFT")
            if cell.SetWordWrap then cell:SetWordWrap(false) end
            row.cells[col.key] = cell
            cx = cx + col.width + 2
        end
        row:SetScript("OnClick", function(self) if self.entry then ShowMenu(self.entry) end end)
        row:SetScript("OnEnter", function(self) UI.RowTooltip(self) end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rows[i] = row
    end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, math.min(math.max(0, #shown - ROWS), offset - delta * 3))
        UI.Refresh()
    end)
end

local function BuildBottom()
    countText = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    countText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 16)
    local options = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    options:SetSize(110, 24)
    options:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 10)
    options:SetText(L["Settings"])
    options:SetScript("OnClick", function() ns.Options.Open() end)
end

function UI.Create()
    if frame then return end
    frame = CreateFrame("Frame", "NullgatesPvPTrackerFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(1010, 490)
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        ns.db.window = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    local pos = ns.db.window
    if pos and pos.point then frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else frame:SetPoint("CENTER") end
    SetTitle(frame, FULL_TITLE)
    frame:SetScript("OnShow", function() UI.Refresh() end)
    frame:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "NullgatesPvPTrackerFrame") end
    BuildFilters()
    BuildTable()
    BuildBottom()
end

function UI.Show() UI.Create(); frame:Show(); UI.Refresh() end
function UI.Hide() if frame then frame:Hide() end end
function UI.IsShown() return frame ~= nil and frame:IsShown() end
function UI.Toggle() if UI.IsShown() then UI.Hide() else UI.Show() end end

-- --- Showing ----------------------------------------------------------------------------

local function Count(n) return n > 0 and tostring(n) or "|cff606060-|r" end

local function Fill(row, p, now)
    local c = row.cells
    c.name:SetText((p.kos and "|cffff2020[" .. L["KOS"] .. "]|r " or "") .. Data.ClassColor(p.class) .. p.name .. "|r")
    c.level:SetText(p.level and tostring(p.level) or "?")
    c.class:SetText(p.class and Data.ClassName(p.class) or "?")
    c.race:SetText(p.race or "")
    c.guild:SetText(p.guild or "")
    c.attackedMe:SetText(Count(p.attackedMe))
    c.iAttacked:SetText(Count(p.iAttacked))
    c.killedMe:SetText(Count(p.killedMe))
    c.iKilled:SetText(Count(p.iKilled))
    c.last:SetText(ns.Ago(now - (p.last or now)))
    c.zone:SetText(p.zone or "")
    c.note:SetText(p.note or "")
end

function UI.RowTooltip(row)
    local p = row.entry
    if not p then return end
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
    GameTooltip:SetText(p.name)
    for _, line in ipairs(ns.Tooltip.Lines(p, time())) do GameTooltip:AddLine(line[1], line[2], line[3], line[4], true) end
    if p.killedBy and p.killedMe > 0 then
        GameTooltip:AddLine(string.format(L["Last killed you with: %s"], p.killedBy), 0.8, 0.8, 0.8, true)
    end
    GameTooltip:AddLine(L["Right-click: KOS, note, copy name, remove."], 0.5, 0.8, 1)
    GameTooltip:Show()
end

function UI.Refresh()
    if not (frame and frame:IsShown()) then return end
    for _, control in ipairs(controls) do control.Update() end
    local sort = ns.db.sort
    for _, header in ipairs(headers) do
        local mark = ""
        if sort[1] and sort[1].key == header.col.key then mark = sort[1].desc and " v" or " ^"
        elseif sort[2] and sort[2].key == header.col.key then mark = sort[2].desc and " v2" or " ^2" end
        header.text:SetText(header.col.label .. mark)
    end
    local all = History.All()
    shown = History.Sort(History.Filter(all, Filters()), sort, Data.ClassName)
    offset = math.max(0, math.min(offset, #shown - ROWS))
    local now = time()
    for i, row in ipairs(rows) do
        local p = shown[i + offset]
        row.entry = p
        if p then Fill(row, p, now); row:Show() else row:Hide() end
    end
    countText:SetText(string.format(L["Showing %d of %d"], #shown, #all))
end

-- Called by Core about once a second while the window is open ("last fought" times change).
function UI.Tick()
    if frame and frame:IsShown() then UI.Refresh() end
end

-- Key binding: open or close the window.
function NullgatesPvPTracker_Toggle() UI.Toggle() end
