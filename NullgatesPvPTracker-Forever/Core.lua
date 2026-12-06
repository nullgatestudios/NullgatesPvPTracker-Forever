-- Nullgate's PvP Tracker: saved data, events and slash commands.
local addonName, ns = ...

local L = ns.L
local Combat, History, Seen, Alert = ns.Combat, ns.History, ns.Seen, ns.Alert

-- One saved table for every character, so the history follows you to your alts.
ns.DEFAULTS = {
    alert = true,
    alertScreen = true,
    alertSound = true,
    alertChat = false,
    alertBattlegrounds = false,
    alertCooldown = 30,
    trackBattlegrounds = false,
    includeOwnFaction = false,
    tooltip = true,
    kosMarks = true,
    kosAlert = true,
    keepDays = 90,
    language = "auto",
    filters = { view = "all", classes = {}, levels = "", text = "", kos = false },
    sort = { { key = "last", desc = true } },
    players = {},
    window = {},
}

local function Merge(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            if key ~= "sort" or not target[key][1] then Merge(target[key], value) end
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

function ns.Print(text)
    print("|cff00c0ffPvP Tracker:|r " .. tostring(text))
end

-- Key binding names (Bindings.xml), set once the language is known.
BINDING_HEADER_NULLGATESPVPTRACKER = "Nullgate's PvP Tracker"
local function NameBindings()
    _G["BINDING_NAME_NULLGATESPVPTRACKER_TOGGLE"] = L["Open or close the window"]
    _G["BINDING_NAME_CLICK NullgatesPvPTrackerKOSButton:LeftButton"] = L["Target the next KOS player nearby"]
end

-- --- Events -----------------------------------------------------------------------------

local events = CreateFrame("Frame")
local uiDirty = false

local WATCHED = { target = true, focus = true, mouseover = true }

local function OnEvent(_, event, ...)
    local arg1 = ...
    if event == "UNIT_COMBAT" then
        if arg1 == "player" or arg1 == "target" then
            if arg1 == "player" then ns.Alert.Scan(GetTime()) end -- who's targeting you right now
            if Combat.UnitCombat(arg1, select(2, ...), GetTime(), time()) then uiDirty = true end
        end
    elseif event == "UNIT_HEALTH" or event == "UNIT_FLAGS" then
        if arg1 == "target" and Combat.TargetChanged(GetTime(), time()) then uiDirty = true end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if arg1 == "player" then Combat.Cast(GetTime()) end
    elseif event == "PLAYER_ENTER_COMBAT" or event == "START_AUTOREPEAT_SPELL" then
        Combat.AutoAttack(true)
    elseif event == "PLAYER_LEAVE_COMBAT" or event == "STOP_AUTOREPEAT_SPELL" then
        Combat.AutoAttack(false)
    elseif event == "UNIT_TARGET" then
        if WATCHED[arg1] or (type(arg1) == "string" and arg1:find("^nameplate")) then Alert.Check(arg1, GetTime()) end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        Alert.PlateAdded(arg1)
        ns.Marks.UpdatePlate(arg1)
        ns.Marks.Spot(arg1, GetTime())
        if Seen.FromUnit(arg1) then uiDirty = true end
        Alert.Check(arg1, GetTime())
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        Alert.PlateRemoved(arg1)
        ns.Marks.PlateRemoved(arg1)
    elseif event == "PLAYER_TARGET_CHANGED" then
        if Seen.FromUnit("target") then uiDirty = true end
        ns.Marks.UpdateTarget()
        ns.Marks.Spot("target", GetTime())
        Alert.Check("target", GetTime())
    elseif event == "PLAYER_FOCUS_CHANGED" then
        Alert.Check("focus", GetTime())
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        if Seen.FromUnit("mouseover") then uiDirty = true end
        ns.Marks.Spot("mouseover", GetTime())
        Alert.Check("mouseover", GetTime())
    elseif event == "PLAYER_DEAD" then
        Combat.PlayerDied(GetTime(), time())
        uiDirty = true
    elseif event == "PLAYER_ENTERING_WORLD" then
        Alert.Reset()
        Combat.Reset()
    elseif event == "ADDON_LOADED" then
        if arg1 == addonName then
            if type(NullgatesPvPTrackerDB) ~= "table" then NullgatesPvPTrackerDB = {} end
            Merge(NullgatesPvPTrackerDB, ns.DEFAULTS)
            ns.db = NullgatesPvPTrackerDB
            ns.SetLanguage(ns.db.language)
            NameBindings()
            History.Bind(ns.db.players)
            History.Prune(time(), ns.db.keepDays)
        end
        if arg1 == addonName or arg1 == "NullgatesAddonConfig-Forever" then ns.Options.RegisterHub() end
    elseif event == "PLAYER_LOGIN" then
        ns.Tooltip.Hook()
        ns.Marks.RegisterMenus()
        ns.Marks.Setup()
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.Marks.Setup() -- the KOS target list waits for the end of combat
    end
end

events:SetScript("OnEvent", OnEvent)
-- No combat log: WoW: Forever keeps it from addons (see Combat.lua for what's used instead).
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_DEAD", "UNIT_COMBAT", "UNIT_HEALTH",
    "UNIT_FLAGS", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_ENTER_COMBAT", "PLAYER_LEAVE_COMBAT", "START_AUTOREPEAT_SPELL",
    "STOP_AUTOREPEAT_SPELL",
    "UNIT_TARGET", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
    "UPDATE_MOUSEOVER_UNIT", "PLAYER_REGEN_ENABLED" }) do
    pcall(events.RegisterEvent, events, event) -- an event this client doesn't have is skipped
end

-- Twice a second: check who's targeting you (not every change has an event); the open window
-- updates when something was recorded, and once a second anyway (its "last fought" times change).
local elapsed, sinceDraw = 0, 0
events:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.5 then return end
    sinceDraw = sinceDraw + elapsed
    elapsed = 0
    if not ns.db then return end
    Alert.Scan(GetTime())
    ns.Marks.Scan(GetTime())
    if uiDirty or sinceDraw >= 1 then
        uiDirty, sinceDraw = false, 0
        ns.UI.Tick()
    end
end)

-- --- Slash commands ---------------------------------------------------------------------

local function Help()
    ns.Print(L["commands:"])
    print("  /npvp - " .. L["open or close the window"])
    print("  /npvp options - " .. L["open the settings"])
    print("  /npvp macro - " .. L["make the KOS target macro"])
    print("  /npvp check - " .. L["test the addon in this client and open a bug report to copy"])
end

SLASH_NULLGATESPVPTRACKER1 = "/npvp"
SLASH_NULLGATESPVPTRACKER2 = "/pvptracker"
SlashCmdList["NULLGATESPVPTRACKER"] = function(msg)
    local command = string.lower(msg or ""):match("^%s*(%S*)")
    if command == "" then
        ns.UI.Toggle()
    elseif command == "options" or command == "config" or command == "settings" then
        ns.Options.Open()
    elseif command == "macro" then
        ns.Marks.MakeMacro()
    elseif command == "check" then
        ns.Check.Run()
    else
        Help()
    end
end
