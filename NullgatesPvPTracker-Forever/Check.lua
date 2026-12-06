-- Nullgate's PvP Tracker: /npvp check, the in-game self test. It records what the addon depends on
-- in this client to chat and to NullgatesPvPTrackerDB.check, then opens the bug report window every
-- Nullgate addon shares. It answers the questions only the real client can:
--   - does the combat log reach addons, with names, or is it restricted or hidden?
--   - can the addon read whether an enemy player is targeting you, or does the game hide it?
-- Its buttons test your target, every enemy nameplate, and the warning itself.
local _, ns = ...

local Check = {}
ns.Check = Check

local LOG_LIMIT = 400
local SLUG = "pvp-tracker"
local panel

local function Log(text)
    local db = NullgatesPvPTrackerDB
    if db then
        db.check = db.check or {}
        local log = db.check
        if #log >= LOG_LIMIT then table.remove(log, 1) end
        log[#log + 1] = text
    end
    print("|cff00c0ffNullgate's PvP Tracker check:|r " .. text)
    if NullgateReport then NullgateReport.Update(SLUG) end
end
Check.Log = Log

function Check.IsOpen() return panel ~= nil and panel:IsShown() end

-- Opens the report window every Nullgate addon shares (NullgateReport.lua) with this check's log.
function Check.ShowReport()
    local L = ns.L
    return NullgateReport.Show({
        slug = SLUG, name = "Nullgate's PvP Tracker", addon = "NullgatesPvPTracker-Forever",
        command = "/npvp check",
        lines = function() return NullgatesPvPTrackerDB and NullgatesPvPTrackerDB.check end,
        title = L["Bug report"], selectAll = L["Select all"], selectLink = L["Select link"],
        help = L["Press Ctrl+C to copy this report, then paste it into a new report at the link below, with a few words on what happened."],
    })
end

local function Exists(path)
    local value = _G
    for part in path:gmatch("[^.]+") do
        if type(value) ~= "table" then return false end
        value = value[part]
    end
    return type(value) == "function"
end

local function Plates()
    local n = 0
    for _, unit in ipairs(ns.Alert.Units()) do if unit:find("^nameplate") then n = n + 1 end end
    return n
end

local function StaticChecks()
    Log(string.format("client %s, build %s, interface %s; locale %s; addon language %s",
        tostring(GetBuildInfo and select(1, GetBuildInfo())), tostring(GetBuildInfo and select(2, GetBuildInfo())),
        tostring(GetBuildInfo and select(4, GetBuildInfo())), tostring(GetLocale and GetLocale()), tostring(ns.ActiveLanguage())))
    local calls = {}
    for _, name in ipairs({ "UnitFactionGroup", "UnitIsDeadOrGhost",
        "C_Secrets.ShouldUnitComparisonBeSecret", "C_Secrets.ShouldUnitIdentityBeSecret", "UnitIsUnit", "UnitCanAttack",
        "GetPlayerInfoByGUID", "GetGuildInfo", "NameUtil.FormatUnitNameForDisplay", "TooltipDataProcessor.AddTooltipPostCall",
        "PlaySound", "SetCVar", "Menu.ModifyMenu", "SecureHandlerWrapScript", "CreateMacro", "C_NamePlate.GetNamePlateForUnit", "issecretvalue", "bit.band" }) do
        calls[#calls + 1] = name .. "=" .. (Exists(name) and "yes" or "no")
    end
    Log("calls: " .. table.concat(calls, " "))
    local s, a = ns.Combat.stats, ns.Alert.stats
    Log(string.format("fights (no combat log in Forever): since login you were hurt %d times, your target %d times; %d fights and %d deaths recorded",
        s.hurt, s.targetHurt, s.recorded, s.kills))
    local cvar = type(GetCVar) == "function" and GetCVar("nameplateShowEnemies") or "?"
    Log(string.format("warning: on %s; enemy nameplates setting %s, %d nameplates on screen; since login %d checks, %d hidden by the game, %d warnings",
        tostring(ns.db.alert), tostring(cvar), Plates(), a.checks, a.hidden, a.warnings))
    Log(string.format("KOS: right-click menus %s, skull marks %s, alert %s; %s", tostring(ns.Marks.menus), tostring(ns.db.kosMarks),
        tostring(ns.db.kosAlert), ns.Marks.Status()))
    Log(string.format("history: %d players; tooltip hook %s; recording battlegrounds %s, own faction %s, recording here %s",
        ns.History.Count(), tostring(ns.Tooltip.hooked), tostring(ns.db.trackBattlegrounds), tostring(ns.db.includeOwnFaction),
        tostring(ns.Combat.Tracking())))
end

-- What the addon can read about one unit and its target.
local function ReadUnit(unit)
    local function Ask(label, fn, ...) return label .. "=" .. tostring(ns.Safe.Bool(fn, ...)) end
    local parts = { Ask("exists", UnitExists, unit), Ask("player", UnitIsPlayer, unit), Ask("canAttack", UnitCanAttack, "player", unit),
        "identityHidden=" .. tostring(ns.Safe.Hidden("ShouldUnitIdentityBeSecret", unit)),
        "comparisonHidden=" .. tostring(ns.Safe.Hidden("ShouldUnitComparisonBeSecret", unit .. "target", "player")),
        Ask("targetingYou", UnitIsUnit, unit .. "target", "player") }
    local info = ns.Seen.Info(unit)
    parts[#parts + 1] = info and string.format("name %s, level %s, class %s, guild '%s'", info.name, tostring(info.level),
        tostring(info.class), tostring(info.guild)) or "name not readable"
    return unit .. ": " .. table.concat(parts, ", ")
end

local function Button(label, y, onClick)
    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(270, 22)
    button:SetPoint("TOP", panel, "TOP", 0, y)
    button:SetText(label)
    button:SetScript("OnClick", onClick)
    return button
end

local function BuildPanel()
    panel = CreateFrame("Frame", "NullgatesPvPTrackerCheck", UIParent, "BasicFrameTemplateWithInset")
    panel:SetSize(300, 190)
    panel:SetPoint("TOPLEFT", NullgateReport.Frame(), "TOPRIGHT", 4, 0)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    local title = "PvP Tracker check"
    if type(panel.SetTitle) == "function" then panel:SetTitle(title)
    elseif type(panel.TitleText) == "table" then panel.TitleText:SetText(title) end

    Button("1. Read your target", -34, function()
        Log("test 1: " .. ReadUnit("target"))
    end)
    Button("2. Read every enemy nameplate", -62, function()
        local n = 0
        for _, unit in ipairs(ns.Alert.Units()) do
            if unit:find("^nameplate") and ns.Safe.Bool(UnitIsPlayer, unit) and ns.Safe.Bool(UnitCanAttack, "player", unit) then
                n = n + 1
                Log("test 2: " .. ReadUnit(unit))
            end
        end
        if n == 0 then Log("test 2: no enemy player nameplates on screen (are enemy nameplates on?)") end
    end)
    Button("3. Show a test warning", -90, function()
        ns.Alert.Show({ name = ns.Safe.UnitFullName("player") or "?", level = UnitLevel("player"), class = select(2, UnitClass("player")) }, nil)
        Log("test 3: a test warning was shown (screen " .. tostring(ns.db.alertScreen) .. ", sound " .. tostring(ns.db.alertSound) .. ")")
    end)
    Button("4. Repeat the counters", -118, StaticChecks)
    local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    note:SetPoint("BOTTOM", panel, "BOTTOM", 0, 12)
    note:SetWidth(270)
    note:SetText("Best run after a fight with an enemy player, and with enemies around you.")
end

function Check.Run()
    if NullgatesPvPTrackerDB then NullgatesPvPTrackerDB.check = {} end
    StaticChecks()
    if not panel then BuildPanel() end
    panel:Show()
    Log("now click the buttons in the check window")
    Check.ShowReport()
end
