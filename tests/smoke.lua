-- Nullgate's PvP Tracker: smoke test of the whole addon with stand-in game API.
-- Loads the files in .toc order, logs in, fights through the combat log, drives the targeting
-- warning (nameplates, hidden answers, cooldowns), the tooltip, the window and its menu, the
-- settings and /npvp check.
-- Run from the repository root:  lua tests/smoke.lua

local source = debug.getinfo(1, "S").source or ""
local script = source:match("^@(.*)$") or "tests/smoke.lua"
local scriptDir = script:match("^(.*)[/\\][^/\\]*$") or "."
local repo = scriptDir:match("^(.*)[/\\][^/\\]*$") or "."
local folder = "NullgatesPvPTracker-Forever"
local root = repo .. "/" .. folder .. "/"
local write = io.write

local checks, failures = 0, 0
local function OK(cond, name)
    checks = checks + 1
    if not cond then failures = failures + 1; write("FAIL " .. name .. "\n") end
end

-- --- Stand-in game API ----------------------------------------------------------
local frames, printed = {}, {}
local function NewFrame(kind, name, parent, template)
    local f = { kind = kind, name = name, template = template, scripts = {}, events = {}, shown = false }
    -- Unknown methods (capitalized) are no-ops; unset fields are nil, like real frames
    setmetatable(f, { __index = function(_, key) if type(key) == "string" and key:match("^%u") then return function() return nil end end end })
    function f:SetScript(k, fn) self.scripts[k] = fn end
    function f:GetScript(k) return self.scripts[k] end
    function f:HookScript(k, fn) local old = self.scripts[k]; self.scripts[k] = function(...) if old then old(...) end fn(...) end end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:SetShown(v) self.shown = v and true or false end
    function f:IsShown() return self.shown end
    function f:SetText(t) self.text = t end
    function f:GetText() return self.text end
    function f:SetChecked(v) self.checked = v and true or false end
    function f:GetChecked() return self.checked end
    function f:SetAlpha(a) self.alpha = a end
    f.attributes = {}
    function f:SetAttribute(k, v) self.attributes[k] = v end
    function f:GetAttribute(k) return self.attributes[k] end
    function f:CreateFontString() return NewFrame("FontString") end
    function f:CreateTexture() return NewFrame("Texture") end
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end
CreateFrame = NewFrame
SlashCmdList = {}
UISpecialFrames = {}
UIParent = NewFrame("Frame", "UIParent")
function UIParent:GetEffectiveScale() return 1 end
GameTooltip = NewFrame("GameTooltip", "GameTooltip")
RAID_CLASS_COLORS = { ROGUE = { r = 1, g = 0.96, b = 0.41 }, MAGE = { r = 0.41, g = 0.8, b = 0.94 } }
LOCALIZED_CLASS_NAMES_MALE = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
    SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
print = function(text) printed[#printed + 1] = tostring(text) end
date = os.date
function GetCursorPosition() return 100, 100 end
function GetBuildInfo() return "1.60.1", "71139", "Nov 2026", 16001 end
function GetLocale() return "enUS" end
local inCombat = false
function InCombatLockdown() return inCombat end
local cvars = { nameplateShowEnemies = "0" }
function GetCVar(k) return cvars[k] end
function SetCVar(k, v) cvars[k] = v end
local sounds = {}
function PlaySound(id) sounds[#sounds + 1] = id end
SOUNDKIT = { RAID_WARNING = 8959, READY_CHECK = 8960 }
local function band(a, b)
    local result, bitValue = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then result = result + bitValue end
        a, b, bitValue = math.floor(a / 2), math.floor(b / 2), bitValue * 2
    end
    return result
end
bit = { band = band }

local clock, wall = 1000, 1700000000
function GetTime() return clock end
time = function() return wall end
C_Timer = { After = function() end }

-- Units: you, and enemies on nameplates. targets[unit] = the unit token it targets.
local units = { player = { name = "Me", level = 60, class = "MAGE", race = "Human", guid = "Player-Me" } }
local targets = {}
local function U(unit)
    local base = unit:match("^(.-)target$")
    if base and base ~= "" then return units[targets[base] or ""] end
    return units[unit]
end
function UnitExists(unit) return U(unit) ~= nil end
function UnitIsPlayer(unit) return U(unit) ~= nil end
function UnitName(unit) return U(unit) and U(unit).name or nil end
function UnitLevel(unit) return U(unit) and U(unit).level or 0 end
function UnitClass(unit) local u = U(unit); return u and u.class, u and u.class end
function UnitRace(unit) return U(unit) and U(unit).race or nil end
function UnitGUID(unit) return U(unit) and U(unit).guid or nil end
function UnitCanAttack(_, unit) return U(unit) ~= nil and U(unit).enemy == true end
function UnitIsUnit(a, b) return U(a) ~= nil and U(a) == U(b) end
function UnitFactionGroup(unit) local u = U(unit); return u and (u.faction or (u.enemy and "Horde" or "Alliance")) end
function UnitIsDeadOrGhost(unit) return U(unit) ~= nil and U(unit).dead == true end
function GetGuildInfo(unit) return U(unit) and U(unit).guild or nil end
function IsInInstance() return false, "none" end
function GetRealZoneText() return "Hillsbrad Foothills" end
function Ambiguate(name) return (name:gsub("%-.*$", "")) end
local guids = { ["Player-Stabby"] = { "Rogue", "ROGUE", "Undead", "Scourge" }, ["Player-Moo"] = { "Druid", "DRUID", "Tauren", "Tauren" } }
function GetPlayerInfoByGUID(guid) local g = guids[guid]; if g then return g[1], g[2], g[3], g[4], 2, "x", "" end end

-- Right-click menus: the menus modified, by tag.
local menus = {}
Menu = { ModifyMenu = function(tag, fn) menus[tag] = fn end }
local function OpenMenu(tag, context)
    local items = {}
    local root = { CreateDivider = function() end, CreateTitle = function(_, t) items[#items + 1] = { title = t } end,
        CreateButton = function(_, t, fn) items[#items + 1] = { text = t, run = fn } end }
    menus[tag](nil, root, context)
    return items
end
local function Item(items, text) for _, it in ipairs(items) do if it.text == text then return it end end end
-- Nameplate frames and the target frame.
local plateFrames = {}
C_NamePlate = { GetNamePlateForUnit = function(unit)
    if not units[unit] then return nil end
    plateFrames[unit] = plateFrames[unit] or CreateFrame("Frame")
    return plateFrames[unit]
end }
TargetFrame = CreateFrame("Frame", "TargetFrame")
-- Secure snippets (run here as plain Lua with self, button, down) and macros.
local wrapped = {}
function SecureHandlerWrapScript(frame, script, header, body) wrapped[frame] = assert((loadstring or load)("local self, button, down = ...\n" .. body)) end
local macros, cursor = {}, nil
function GetMacroIndexByName(name) for i, m in ipairs(macros) do if m.name == name then return i end end return 0 end
function CreateMacro(name, icon, body) macros[#macros + 1] = { name = name, icon = icon, body = body }; return #macros end
function EditMacro(i, name, icon, body) macros[i] = { name = name, icon = icon, body = body } end
function PickupMacro(i) cursor = i end

-- The tooltip processor.
local postCalls = {}
Enum = { TooltipDataType = { Unit = 2 } }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) postCalls[kind] = fn end }

-- --- Load the files in .toc order -----------------------------------------------
local ns = {}
local toc = assert(io.open(root .. folder .. ".toc", "r")):read("*a")
for line in toc:gmatch("[^\r\n]+") do
    if not line:match("^##") and line:match("%.lua$") then
        assert(loadfile(root .. line:gsub("\\", "/")))(folder, ns)
    end
end
local core
for _, f in ipairs(frames) do if f.events.PLAYER_LOGIN then core = f end end
local function Fire(event, ...) core.scripts.OnEvent(core, event, ...) end
local function Tick(seconds) clock = clock + seconds; wall = wall + seconds; core.scripts.OnUpdate(core, 0.6) end
Fire("ADDON_LOADED", folder)
local db = NullgatesPvPTrackerDB
OK(type(db) == "table" and db.alert == true and db.keepDays == 90 and db.filters.view == "all", "saved data gets its defaults")
OK(SLASH_NULLGATESPVPTRACKER1 == "/npvp" and SLASH_NULLGATESPVPTRACKER2 == "/pvptracker", "slash commands /npvp and /pvptracker")
OK(_G["BINDING_NAME_NULLGATESPVPTRACKER_TOGGLE"] ~= nil, "the window key binding has a name")
OK(core.events.UNIT_COMBAT and core.events.UNIT_TARGET and core.events.NAME_PLATE_UNIT_ADDED and not core.events.COMBAT_LOG_EVENT_UNFILTERED,
    "damage and targets are listened to (Forever keeps the combat log from addons)")
Fire("PLAYER_LOGIN")
OK(postCalls[2] ~= nil, "the unit tooltip is hooked")

-- --- Fights (no combat log: damage, targets and your attacks) ------------------------------
local History = ns.History
units.nameplate1 = { name = "Stabby", level = 58, class = "ROGUE", race = "Undead", guid = "Player-Stabby", enemy = true, guild = "Shadows" }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
Fire("UNIT_COMBAT", "player", "WOUND", "", 120, 1)
OK(History.Count() == 0, "hurt while no enemy player targets you (a mob): nothing recorded")
targets.nameplate1 = "player"
Fire("UNIT_COMBAT", "player", "WOUND", "", 120, 1)
local stabby = History.Get("Player-Stabby")
OK(stabby and stabby.attackedMe == 1 and stabby.level == 58 and stabby.guild == "Shadows" and stabby.zone == "Hillsbrad Foothills",
    "hurt while an enemy player targets you: they attacked you, with level, guild and zone")
OK(db.players["Player-Stabby"] == stabby, "and saved for every character")
-- You attack your target.
units.target = { name = "Moo", level = 50, class = "DRUID", race = "Tauren", guid = "Player-Moo", enemy = true }
Fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
OK(History.Get("Player-Moo") == nil, "your target hurt while you aren't attacking (someone else): not yours")
Fire("PLAYER_ENTER_COMBAT")
Fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
local moo = History.Get("Player-Moo")
OK(moo and moo.iAttacked == 1, "auto-attacking and your target is hurt: you attacked them")
Fire("PLAYER_LEAVE_COMBAT")
units.target.dead = true
Fire("UNIT_HEALTH", "target")
OK(moo.iKilled == 1, "your target dies right after your attack: your kill")
Fire("UNIT_FLAGS", "target")
OK(moo.iKilled == 1, "one kill per death")
units.target = { name = "Twin", level = 60, class = "MAGE", guid = "Player-Twin", enemy = false, faction = "Alliance" }
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 133)
Fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
OK(History.Get("Player-Twin") == nil, "a friendly target: not recorded")
units.target = { name = "Duelist", level = 60, class = "WARRIOR", guid = "Player-Duelist", enemy = true, faction = "Alliance" }
Fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
OK(History.Get("Player-Duelist") == nil, "your own faction (a duel): not recorded")
units.target = nil
-- They kill you.
clock, wall = clock + 200, wall + 200
Fire("UNIT_COMBAT", "player", "WOUND", "", 50, 1)
Fire("PLAYER_DEAD")
OK(stabby.killedMe == 1 and stabby.attackedMe == 2, "you die right after their attack: their kill (a new fight)")
targets.nameplate1 = nil

-- --- The targeting warning --------------------------------------------------------------
Tick(31)
local alert = NullgatesPvPTrackerAlert
if alert then alert:Hide() end
targets.nameplate1 = "player"
Fire("UNIT_TARGET", "nameplate1")
alert = NullgatesPvPTrackerAlert
OK(alert and alert.shown and alert.text.text:find("Stabby", 1, true) and alert.text.text:find("is targeting you!", 1, true),
    "an enemy targeting you: the warning shows their name")
OK(alert.text.text:find("killed you 1 times", 1, true) ~= nil, "with what they did to you before")
OK(sounds[#sounds] == 8959, "and the strong sound for someone who killed you")
local warnings = ns.Alert.stats.warnings
Tick(0.5)
OK(ns.Alert.stats.warnings == warnings, "still targeting you: no second warning")
targets.nameplate1 = nil
Tick(0.5)
targets.nameplate1 = "player"
Tick(0.5)
OK(ns.Alert.stats.warnings == warnings, "targeting you again within the cooldown: no warning")
targets.nameplate1 = nil
Tick(31)
targets.nameplate1 = "player"
Tick(0.5)
OK(ns.Alert.stats.warnings == warnings + 1, "after the cooldown: warned again")

-- Hidden answers: nothing is guessed.
units.nameplate2 = { name = "Sneaky", level = 60, class = "ROGUE", guid = "Player-Sneaky", enemy = true }
targets.nameplate2 = "player"
C_Secrets = { ShouldUnitComparisonBeSecret = function(a) return a == "nameplate2target" end }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
OK(ns.Alert.stats.warnings == warnings + 1 and ns.Alert.stats.hidden > 0, "when the game hides who they target, no warning")
C_Secrets = { ShouldUnitIdentityBeSecret = function(u) return u == "nameplate2" end }
Fire("UNIT_TARGET", "nameplate2")
OK(ns.Alert.stats.warnings == warnings + 2 and alert.text.text:find("An enemy player", 1, true), "their name hidden: a warning without a name")
C_Secrets = nil
units.nameplate3 = { name = "Friend", level = 60, class = "PRIEST", guid = "Player-Friend", enemy = false }
targets.nameplate3 = "player"
Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
OK(ns.Alert.stats.warnings == warnings + 2, "a friendly player targeting you: no warning")
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")
db.alert = false
units.nameplate4 = { name = "Moo", level = 50, class = "DRUID", guid = "Player-Moo", enemy = true }
targets.nameplate4 = "player"
Fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
OK(ns.Alert.stats.warnings == warnings + 2, "warnings turned off: none")
db.alert = true

-- --- The tooltip ------------------------------------------------------------------------
local lines = {}
GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
GameTooltip.GetUnit = function() return "Stabby", "nameplate1" end
postCalls[2](GameTooltip)
local tip = table.concat(lines, "\n")
OK(tip:find("Attacked you: 2", 1, true) and tip:find("Killed you: 1", 1, true), "an enemy's tooltip shows your history with them")
lines = {}
GameTooltip.GetUnit = function() return "Friend", "nameplate3" end
postCalls[2](GameTooltip)
OK(#lines == 0, "someone you never fought: nothing added")

-- --- The window -------------------------------------------------------------------------
SlashCmdList.NULLGATESPVPTRACKER("")
local window = NullgatesPvPTrackerFrame
OK(window and window.shown, "/npvp opens the window")
local rows = {}
for _, f in ipairs(frames) do if f.cells then rows[#rows + 1] = f end end
local function RowNames()
    local out = {}
    for _, row in ipairs(rows) do if row.shown and row.entry then out[#out + 1] = row.entry.name end end
    return table.concat(out, ",")
end
OK(#rows == 16 and RowNames() == "Stabby,Moo", "the window lists everyone, most recent fight first")
db.filters.view = "in"
ns.UI.Refresh()
OK(RowNames() == "Stabby", "the Attacked you tab")
db.filters.view = "all"
local stabbyRow
for _, row in ipairs(rows) do if row.entry == stabby then stabbyRow = row end end
OK(stabbyRow.cells.killedMe.text == "1" and stabbyRow.cells.guild.text == "Shadows", "a row shows kills and guild")
stabbyRow.scripts.OnClick(stabbyRow, "RightButton")
local menu = NullgatesPvPTrackerMenu
OK(menu and menu.shown and menu.entry == stabby, "a click opens the menu")
local function MenuButton(text) for _, b in ipairs(menu.buttons) do if b.text == text then return b end end end
MenuButton("Mark KOS").scripts.OnClick()
OK(stabby.kos == true and stabbyRow.cells.name.text:find("KOS", 1, true), "Mark KOS")
stabbyRow.scripts.OnClick(stabbyRow, "RightButton")
OK(MenuButton("Remove KOS") ~= nil, "the menu then offers Remove KOS")
MenuButton("Edit note").scripts.OnClick()
local edit = NullgatesPvPTrackerEdit
edit.box:SetText("camps the flight path")
edit.box.scripts.OnEnterPressed(edit.box)
OK(stabby.note == "camps the flight path" and not edit.shown, "a note is saved")
targets.nameplate1 = nil
Tick(31)
targets.nameplate1 = "player"
Tick(0.5)
OK(alert.text.text:find("KOS", 1, true) == 1 or alert.text.text:find("KOS:", 1, true), "a KOS player's warning says KOS")
local moo
for _, row in ipairs(rows) do if row.entry and row.entry.name == "Moo" then moo = row end end
moo.scripts.OnClick(moo, "RightButton")
MenuButton("Remove").scripts.OnClick()
OK(History.Get("Player-Moo") == nil and RowNames() == "Stabby", "Remove forgets a player")

-- --- KOS from right-click menus, and the skull ------------------------------------------------
OK(menus.MENU_UNIT_ENEMY_PLAYER and menus.MENU_UNIT_TARGET and menus.MENU_UNIT_CHAT_ROSTER, "the player right-click menus get an entry")
units.nameplate5 = { name = "Ganker", level = 60, class = "WARRIOR", race = "Orc", guid = "Player-Ganker", enemy = true }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
local function Skull(unit) local icons = {}; for _, f in ipairs(frames) do if f.texture and f.shown then icons[#icons + 1] = f end end; return #icons end
local skullsBefore = Skull()
local items = OpenMenu("MENU_UNIT_ENEMY_PLAYER", { unit = "nameplate5" })
OK(Item(items, "Add to KOS") ~= nil, "an enemy you never fought: the menu offers Add to KOS")
Item(items, "Add to KOS").run()
local ganker = History.Get("Player-Ganker")
OK(ganker and ganker.kos and ganker.level == 60 and ganker.class == "WARRIOR", "Add to KOS adds them to the list, marked KOS")
OK(Skull() == skullsBefore + 1, "and a skull shows over their nameplate")
units.target = units.nameplate5
Fire("PLAYER_TARGET_CHANGED")
OK(ns.Marks.TargetIcon() and ns.Marks.TargetIcon().shown, "targeting them: a skull on the target frame")
items = OpenMenu("MENU_UNIT_TARGET", { unit = "target" })
OK(Item(items, "Remove from KOS") ~= nil, "the menu now offers Remove from KOS")
Item(items, "Remove from KOS").run()
OK(not ganker.kos and not ns.Marks.TargetIcon().shown and Skull() == skullsBefore, "removing them hides both skulls")
items = OpenMenu("MENU_UNIT_CHAT_ROSTER", { name = "Chatty-Realm" })
Item(items, "Add to KOS").run()
OK(History.ByName("Chatty") and History.ByName("Chatty").kos, "a name from chat can be added to KOS too")
OK(#OpenMenu("MENU_UNIT_PLAYER", { unit = "player" }) == 0, "your own menu gets nothing")
db.kosMarks = false
ganker.kos = true
ns.Marks.RefreshAll()
OK(not ns.Marks.TargetIcon().shown, "with the skull setting off, no skull")
db.kosMarks = true
units.target = nil
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate5")

-- --- The KOS warning and the target macro ---------------------------------------------------
local kosButton = NullgatesPvPTrackerKOSButton
OK(kosButton and kosButton.attributes.type == "macro" and wrapped[kosButton], "the KOS target button is made at login")
OK(_G["BINDING_NAME_CLICK NullgatesPvPTrackerKOSButton:LeftButton"] ~= nil, "the KOS target key binding has a name")
local function Press(down) wrapped[kosButton](kosButton, "LeftButton", down); return kosButton.attributes.macrotext end
local function Click() Press(true); return Press(false) end
for unit in pairs(units) do if unit ~= "player" then units[unit] = nil; Fire("NAME_PLATE_UNIT_REMOVED", unit) end end
Tick(120) -- everyone seen before is gone
OK(Click() == "", "nobody on KOS nearby: the macro does nothing")
sounds, printed = {}, {}
units.nameplate5 = { name = "Ganker", level = 60, class = "WARRIOR", race = "Orc", guid = "Player-Ganker", enemy = true }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
OK(#sounds == 1 and sounds[1] == 37666, "a KOS player shows up: a sound")
OK(table.concat(printed, "\n"):find("Ganker", 1, true) and table.concat(printed, "\n"):find("KOS list is nearby", 1, true), "and a line in chat")
Tick(1); Tick(1)
OK(#sounds == 1, "no more sounds while they stay in sight")
OK(Click() == "/targetexact Ganker\n", "the macro targets them")
printed = {}
kosButton.scripts.OnClick(kosButton, "LeftButton", true)
ns.Marks.Report()
OK(table.concat(printed, "\n"):find("could be targeted: Ganker", 1, true), "a press that targets nobody on the list says so in chat")
units.target = units.nameplate5
printed = {}
ns.Marks.Report()
OK(#printed == 0 and ns.Marks.lastPress.hit, "a press that got them says nothing")
OK(ns.Marks.Status():find("tried [/targetexact Ganker], target after: Ganker", 1, true), "check reports what the last press tried")
units.target = nil
units.nameplate6 = { name = "Bob", level = 55, class = "ROGUE", race = "Orc", guid = "Player-Bob", enemy = true }
History.SetKOS(History.Touch("Player-Bob", "Bob", {}, wall), true)
Fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
OK(#sounds == 2 and kosButton.attributes.count == 2, "a second KOS player: a second sound, two on the list")
local first, second = Click(), Click()
OK(first == "/targetexact Ganker\n/targetexact Bob\n" and second == "/targetexact Bob\n/targetexact Ganker\n",
    "each press tries the next one first (the last line wins), then the others in turn")
OK(Click() == first, "and back round")
Press(false)
OK(kosButton.attributes.macrotext == second, "a click that only comes up moves on too")
inCombat = true
units.nameplate7 = { name = "Late", level = 55, class = "MAGE", race = "Orc", guid = "Player-Late", enemy = true }
History.SetKOS(History.Touch("Player-Late", "Late", {}, wall), true)
Fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
OK(#sounds == 3 and kosButton.attributes.count == 2, "in combat: still a sound, but the list waits")
OK(ns.Marks.MakeMacro() == false and #macros == 0, "no macro made during combat")
inCombat = false
Fire("PLAYER_REGEN_ENABLED")
OK(kosButton.attributes.count == 3, "after combat the list catches up")
units.nameplate6, units.nameplate7 = nil, nil
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate6"); Fire("NAME_PLATE_UNIT_REMOVED", "nameplate7")
for _ = 1, 13 do Tick(5) end
OK(kosButton.attributes.count == 1 and #sounds == 3, "players unseen for a minute leave the list")
db.kosAlert = false
units.nameplate6 = { name = "Bob", level = 55, class = "ROGUE", race = "Orc", guid = "Player-Bob", enemy = true }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
OK(#sounds == 3 and kosButton.attributes.count == 2, "with the KOS warning off: no sound, but still on the list")
db.kosAlert = true
SlashCmdList.NULLGATESPVPTRACKER("macro")
OK(#macros == 1 and macros[1].name == "NPvP KOS" and macros[1].body:find("/click NullgatesPvPTrackerKOSButton", 1, true) and cursor == 1,
    "/npvp macro makes the macro and puts it on the cursor")
SlashCmdList.NULLGATESPVPTRACKER("macro")
OK(#macros == 1, "making it again fixes the same macro")
units.nameplate5, units.nameplate6 = nil, nil
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate5"); Fire("NAME_PLATE_UNIT_REMOVED", "nameplate6")

-- --- Settings and /npvp check --------------------------------------------------------------
SlashCmdList.NULLGATESPVPTRACKER("options")
OK(NullgatesPvPTrackerOptions and NullgatesPvPTrackerOptions.shown, "/npvp options opens the settings")
ns.Options.ShowEnemyPlates()
OK(cvars.nameplateShowEnemies == "1", "the settings can turn on enemy nameplates")
SlashCmdList.NULLGATESPVPTRACKER("check")
do -- the report window every Nullgate addon shares
    local w = NullgateReportWindow
    OK(w and w.shown and w.url == "https://nullgatestudios.com/report?addon=pvp-tracker", "check opens the shared report window with this addon's link")
    OK(w and w.text and w.text:find("Addon: pvp-tracker\nNullgate's PvP Tracker - Forever ", 1, true) == 1, "the report starts with the addon's slug and name")
end
local text = table.concat(db.check or {}, "\n")
OK(text:find("UnitIsUnit=yes", 1, true) ~= nil, "check reports which calls exist")
OK(text:find("no combat log in Forever", 1, true) and text:find("fights and", 1, true), "check reports what fights were seen")
OK(text:find("enemy nameplates setting 1", 1, true) ~= nil, "check reports the nameplate setting")
OK(text:find("target button true, macro true", 1, true) ~= nil, "check reports the KOS target button and macro")
OK(NullgatesPvPTrackerCheck and NullgatesPvPTrackerCheck.shown, "the check window opens")

io.write(string.format("smoke: %d checks, %d failure(s)\n", checks, failures))
if failures > 0 then os.exit(1) end
