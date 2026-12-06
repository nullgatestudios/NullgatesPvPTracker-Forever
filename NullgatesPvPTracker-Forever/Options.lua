-- Nullgate's PvP Tracker: settings. Options.Build(container) lays out every setting and is used both
-- by the addon's own window and by Nullgate's Addon Config when installed.
local addonName, ns = ...

local L = ns.L
local Options = {}
ns.Options = Options

local FULL_TITLE = "Nullgate's PvP Tracker - Forever"
local window

local function Header(parent, text, y)
    local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, y)
    label:SetText(text)
    return y - 28
end

local function Check(parent, text, get, set, y)
    local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    box:SetSize(24, 24)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, y)
    box:SetChecked(get())
    box:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    local label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("LEFT", box, "RIGHT", 4, 0)
    label:SetText(text)
    return y - 28
end

-- A number with - and + buttons (works on every client, unlike slider templates).
local function Stepper(parent, text, get, set, min, max, step, y)
    local label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", 20, y - 4)
    label:SetText(text)
    local value = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    value:SetPoint("TOPLEFT", parent, "TOPLEFT", 344, y - 4)
    local function Show() value:SetText(tostring(get())) end
    local function Change(delta) set(math.max(min, math.min(max, get() + delta))); Show() end
    local minus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    minus:SetSize(24, 20)
    minus:SetPoint("TOPLEFT", parent, "TOPLEFT", 314, y)
    minus:SetText("-")
    minus:SetScript("OnClick", function() Change(-step) end)
    local plus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    plus:SetSize(24, 20)
    plus:SetPoint("TOPLEFT", parent, "TOPLEFT", 376, y)
    plus:SetText("+")
    plus:SetScript("OnClick", function() Change(step) end)
    Show()
    return y - 28
end

local function Button(parent, text, width, x, y, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

-- Turns on enemy nameplates, so the warning can see more enemies (out of combat only).
function Options.ShowEnemyPlates()
    if InCombatLockdown and InCombatLockdown() then
        ns.Print(L["You can't change nameplates during combat."])
        return
    end
    if type(SetCVar) == "function" then pcall(SetCVar, "nameplateShowEnemies", "1") end
    ns.Print(L["Enemy nameplates are on."])
end

-- Lays out every setting inside container; returns the height used.
function Options.Build(container)
    local db = ns.db
    local y = -12
    y = Header(container, L["Warning when an enemy player targets you"], y)
    y = Check(container, L["Warn me"], function() return db.alert end, function(v) db.alert = v end, y)
    y = Check(container, L["Show the warning on screen"], function() return db.alertScreen end, function(v) db.alertScreen = v end, y)
    y = Check(container, L["Play a sound"], function() return db.alertSound end, function(v) db.alertSound = v end, y)
    y = Check(container, L["Write it in chat"], function() return db.alertChat end, function(v) db.alertChat = v end, y)
    y = Check(container, L["Also warn in battlegrounds and arenas"], function() return db.alertBattlegrounds end,
        function(v) db.alertBattlegrounds = v end, y)
    y = Stepper(container, L["Warn again about the same player after (seconds)"], function() return db.alertCooldown end,
        function(v) db.alertCooldown = v end, 10, 300, 10, y)
    Button(container, L["Test the warning"], 160, 16, y, function()
        ns.Alert.Show({ name = ns.Safe.UnitFullName("player") or "?", level = UnitLevel("player"), class = select(2, UnitClass("player")) }, nil)
    end)
    Button(container, L["Turn on enemy nameplates"], 200, 184, y, Options.ShowEnemyPlates)
    y = y - 30
    local plateNote = container:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    plateNote:SetPoint("TOPLEFT", container, "TOPLEFT", 20, y)
    plateNote:SetWidth(400)
    plateNote:SetJustifyH("LEFT")
    plateNote:SetText(L["The game only lets addons see what enemies on your screen are targeting, so the warning needs enemy nameplates on."])
    y = y - 34

    y = Header(container, L["History"], y)
    y = Check(container, L["Record fights in battlegrounds and arenas"], function() return db.trackBattlegrounds end,
        function(v) db.trackBattlegrounds = v end, y)
    y = Check(container, L["Record players of your own faction (duels and arenas)"], function() return db.includeOwnFaction end,
        function(v) db.includeOwnFaction = v end, y)
    y = Check(container, L["Show the history in player tooltips"], function() return db.tooltip end, function(v) db.tooltip = v end, y)
    y = Check(container, L["Show a skull over players on your KOS list"], function() return db.kosMarks end,
        function(v) db.kosMarks = v; ns.Marks.RefreshAll() end, y)
    y = Check(container, L["Warn me when a player on my KOS list shows up"], function() return db.kosAlert end,
        function(v) db.kosAlert = v end, y)
    Button(container, L["Make a KOS target macro"], 200, 16, y, function() ns.Marks.MakeMacro() end)
    y = y - 30
    local macroNote = container:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    macroNote:SetPoint("TOPLEFT", container, "TOPLEFT", 20, y)
    macroNote:SetWidth(400)
    macroNote:SetJustifyH("LEFT")
    macroNote:SetText(L["Each press targets the next KOS player seen in the last minute. The list can't change during combat: players who show up then are added after it."])
    y = y - 34
    y = Stepper(container, L["Forget players not fought for (days)"], function() return db.keepDays end,
        function(v) db.keepDays = v end, 7, 365, 7, y)
    local clearButton
    clearButton = Button(container, L["Clear the history"], 160, 16, y, function()
        if clearButton.armed then
            ns.History.Clear()
            ns.Marks.RefreshAll()
            ns.UI.Refresh()
            clearButton.armed = nil
            clearButton:SetText(L["Clear the history"])
            ns.Print(L["The history is cleared."])
        else
            clearButton.armed = true
            clearButton:SetText(L["Click again to clear"])
        end
    end)
    y = y - 34

    y = Header(container, L["Language"], y)
    local function LanguageName()
        if db.language == "auto" then return L["Automatic (game language)"] end
        for _, entry in ipairs(ns.LANGUAGES) do
            if entry.code == db.language then return entry.name end
        end
        return db.language
    end
    local picker = Button(container, LanguageName(), 230, 16, y, nil)
    picker:SetScript("OnClick", function(self)
        -- auto, then every language in order, then back to auto
        local nextCode = ns.LANGUAGES[1].code
        if db.language ~= "auto" then
            nextCode = "auto"
            for i, entry in ipairs(ns.LANGUAGES) do
                if entry.code == db.language and ns.LANGUAGES[i + 1] then nextCode = ns.LANGUAGES[i + 1].code end
            end
        end
        db.language = nextCode
        self:SetText(LanguageName())
        ns.Print(L["The language changes after you type /reload."])
    end)
    y = y - 32

    local note = container:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", container, "TOPLEFT", 16, y - 8)
    note:SetWidth(400)
    note:SetJustifyH("LEFT")
    note:SetText(L["Commands: /npvp (window), /npvp options, /npvp macro, /npvp check. Key bindings for the window and the KOS target are under Key Bindings > AddOns."])
    return -y + 50
end

local function OwnWindow()
    if not window then
        window = CreateFrame("Frame", "NullgatesPvPTrackerOptions", UIParent, "BasicFrameTemplateWithInset")
        window:SetSize(440, 300)
        window:SetPoint("CENTER")
        window:SetFrameStrata("DIALOG")
        window:SetMovable(true)
        window:EnableMouse(true)
        window:SetClampedToScreen(true)
        window:RegisterForDrag("LeftButton")
        window:SetScript("OnDragStart", window.StartMoving)
        window:SetScript("OnDragStop", window.StopMovingOrSizing)
        if type(window.SetTitle) == "function" then window:SetTitle(FULL_TITLE)
        elseif type(window.TitleText) == "table" then window.TitleText:SetText(FULL_TITLE) end
        local content = CreateFrame("Frame", nil, window)
        content:SetPoint("TOPLEFT", window, "TOPLEFT", 4, -26)
        content:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 4)
        window:SetHeight(Options.Build(content) + 30)
        if UISpecialFrames then table.insert(UISpecialFrames, "NullgatesPvPTrackerOptions") end
    end
    window:Show()
end

-- Opens the settings inside Nullgate's Addon Config when it's installed, otherwise in our own window.
function Options.Open(standalone)
    local hub = NullgatesAddonConfigForever
    if not standalone and hub and hub.ShowUI and hub.SelectModule and Options.registered then
        hub:ShowUI()
        hub:SelectModule(addonName)
    else
        OwnWindow()
    end
end

function Options.RegisterHub()
    local hub = NullgatesAddonConfigForever
    if Options.registered or not (hub and hub.RegisterModule and ns.db) then return end
    hub:RegisterModule(addonName, {
        name = FULL_TITLE,
        sidebarName = "PvP Tracker",
        author = "Nullgate Studios",
        isNullgate = true,
        description = L["Remembers the enemy players who attacked you and the ones you attacked, and warns you when an enemy player targets you."],
        db = ns.db,
        buildUI = function(container) Options.Build(container) end,
    })
    Options.registered = true
end
