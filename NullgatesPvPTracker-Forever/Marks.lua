-- Nullgate's PvP Tracker: KOS from the game's own right-click menus, a skull on players you marked
-- KOS when you see them (over their nameplate and on your target frame), a sound when one shows up,
-- and a target macro that cycles through the KOS players nearby.
local _, ns = ...

local L = ns.L
local Safe, History, Seen = ns.Safe, ns.History, ns.Seen

local Marks = {}
ns.Marks = Marks

Marks.ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" -- the skull raid marker
local plateIcons = {}  -- [nameplate frame] = icon frame
local plateOf = {}     -- [unit] = nameplate frame it's on
local targetIcon

-- --- Who a menu or unit is --------------------------------------------------------------

-- The history entry for a player, or nil. info: { guid, name }.
local function Entry(info)
    if not info then return nil end
    return (info.guid and History.Get(info.guid)) or (info.name and History.ByName(info.name)) or nil
end

-- Whether a unit is a player you marked KOS.
function Marks.IsKOS(unit)
    if not Safe.Bool(UnitIsPlayer, unit) then return false end
    local p = Seen.Entry(Seen.Info(unit))
    return p ~= nil and p.kos == true
end

-- The player a right-click menu is about: { guid, name, ... } from its unit, or just the name (chat,
-- lists). nil for yourself, non-players and hidden names.
function Marks.FromContext(context)
    if type(context) ~= "table" then return nil end
    local info
    if type(context.unit) == "string" then
        if not Safe.Bool(UnitIsPlayer, context.unit) then return nil end
        info = Seen.Info(context.unit)
    else
        local name = Safe.Name(context.name)
        info = name and { name = name } or nil
    end
    if not info or info.name == Safe.UnitFullName("player") then return nil end
    return info
end

-- Turns KOS on or off for a player, adding them to the history when they aren't in it yet.
function Marks.SetKOS(info, on)
    local p = Entry(info)
    if not p and on then
        p = History.Touch(info.guid, info.name, { class = info.class, race = info.race, level = info.level, guild = info.guild }, time())
    end
    if not p then return end
    History.SetKOS(p, on)
    if on then Marks.SpotAll(GetTime(), true) end -- you just marked them: no warning about them now
    ns.Print(string.format(on and L["%s is on your KOS list."] or L["%s is off your KOS list."], p.name))
    Marks.RefreshAll()
    ns.UI.Refresh()
end

-- Adds the PvP Tracker entry to a menu description.
function Marks.BuildMenu(root, context)
    local info = Marks.FromContext(context)
    if not info then return false end
    local p = Entry(info)
    root:CreateDivider()
    root:CreateTitle("Nullgate's PvP Tracker")
    if p and p.kos then
        root:CreateButton(L["Remove from KOS"], function() Marks.SetKOS(info, false) end)
    else
        root:CreateButton(L["Add to KOS"], function() Marks.SetKOS(info, true) end)
    end
    return true
end

-- Player menus: unit frames, party and raid, enemy players, friends, chat names, guild lists.
local MENU_TAGS = {
    "MENU_UNIT_PLAYER", "MENU_UNIT_ENEMY_PLAYER", "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS", "MENU_UNIT_PARTY",
    "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_FRIEND", "MENU_UNIT_COMMUNITIES_GUILD_MEMBER", "MENU_UNIT_COMMUNITIES_MEMBER",
    "MENU_UNIT_CHAT_ROSTER",
}
Marks.MENU_TAGS = MENU_TAGS

-- Hooks the entry into the game's right-click menus. Returns false when the client can't.
function Marks.RegisterMenus()
    if Marks.menus then return true end
    if not (Menu and type(Menu.ModifyMenu) == "function") then return false end
    for _, tag in ipairs(MENU_TAGS) do
        pcall(Menu.ModifyMenu, tag, function(_, root, context) Marks.BuildMenu(root, context) end)
    end
    Marks.menus = true
    return true
end

-- --- The skull ----------------------------------------------------------------------------

local function NewIcon(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    local tex = f:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    tex:SetTexture(Marks.ICON)
    f.texture = tex
    f:Hide()
    return f
end

local function Wanted() return ns.db and ns.db.kosMarks end

-- The nameplate frame of a unit, or nil when the game keeps it from addons.
local function Plate(unit)
    local get = C_NamePlate and C_NamePlate.GetNamePlateForUnit
    if type(get) ~= "function" then return nil end
    local ok, plate = pcall(get, unit)
    if not ok or type(plate) ~= "table" then return nil end
    if plate.IsForbidden and plate:IsForbidden() then return nil end
    return plate
end

-- Shows or hides the skull over a nameplate unit.
function Marks.UpdatePlate(unit)
    local plate = Plate(unit)
    local old = plateOf[unit]
    if old and old ~= plate and plateIcons[old] then plateIcons[old]:Hide() end
    plateOf[unit] = plate
    if not plate then return false end
    local show = Wanted() and Marks.IsKOS(unit)
    local icon = plateIcons[plate]
    if show and not icon then
        icon = NewIcon(plate, 28)
        icon:SetPoint("BOTTOM", plate, "TOP", 0, 4)
        plateIcons[plate] = icon
    end
    if icon then icon:SetShown(show and true or false) end
    return show
end

function Marks.PlateRemoved(unit)
    local plate = plateOf[unit]
    if plate and plateIcons[plate] then plateIcons[plate]:Hide() end
    plateOf[unit] = nil
end

-- Shows or hides the skull on your target frame.
function Marks.UpdateTarget()
    local frame = TargetFrame
    if type(frame) ~= "table" then return false end
    if not targetIcon then
        targetIcon = NewIcon(frame, 26)
        -- The portrait: "portrait" on older target frames, TargetFrameContainer.Portrait on newer ones.
        local container = rawget(frame, "TargetFrameContainer")
        local portrait = rawget(frame, "portrait")
            or (type(container) == "table" and type(rawget(container, "Portrait")) == "table" and container.Portrait) or frame
        if type(portrait) ~= "table" then portrait = frame end
        targetIcon:SetPoint("BOTTOM", portrait, "TOP", 0, -6)
        targetIcon:SetFrameLevel((frame:GetFrameLevel() or 0) + 10)
    end
    local show = Wanted() and Marks.IsKOS("target")
    targetIcon:SetShown(show and true or false)
    return show
end
function Marks.TargetIcon() return targetIcon end

-- After a KOS change or setting change: every nameplate on screen and your target.
function Marks.RefreshAll()
    for unit in pairs(plateOf) do Marks.UpdatePlate(unit) end
    for _, unit in ipairs(ns.Alert.Units()) do
        if unit:find("^nameplate") then Marks.UpdatePlate(unit) end
    end
    Marks.UpdateTarget()
end

-- --- KOS players nearby: the warning and the target list ---------------------------------

Marks.GONE = 60         -- seconds unseen before a KOS player counts as gone (warned again when back)
Marks.TARGET_MAX = 8    -- names the target macro cycles through
Marks.BUTTON = "NullgatesPvPTrackerKOSButton"
Marks.MACRO = "NPvP KOS"
Marks.MACRO_ICON = "Ability_Hunter_SniperShot" -- Hunter's Mark
-- The first line clicks "down", the second "up": the game acts on one of them, whichever the
-- "cast on key down" setting picks, and the button only moves on once per press.
Marks.MACRO_BODY = "/click " .. Marks.BUTTON .. " LeftButton 1\n/click " .. Marks.BUTTON
local nearby = {}       -- [player key] = { name (to target), display, since, at }
local button, pending = nil, false
Marks.stats = { hidden = 0 }

-- Runs on the button (the game's secure code) before each click: picks the next name and targets
-- the first one in sight from there (each /targetexact line that finds its player wins over the
-- ones before it, so the lines go from the last choice to the first).
Marks.SNIPPET = [[
    if down then
        self:SetAttribute("pressed", true)
    elseif self:GetAttribute("pressed") then
        self:SetAttribute("pressed", nil)
        return
    end
    local n = self:GetAttribute("count") or 0
    if n == 0 then
        self:SetAttribute("macrotext", "")
        return
    end
    local i = (self:GetAttribute("index") or 0) % n + 1
    self:SetAttribute("index", i)
    local text = ""
    for k = n - 1, 0, -1 do
        text = text .. "/targetexact " .. self:GetAttribute("name" .. ((i - 1 + k) % n + 1)) .. "\n"
    end
    self:SetAttribute("macrotext", text)
]]

local function InCombat() return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false end

-- The KOS players seen in the last minute, first seen first (a steady order to cycle through).
function Marks.Nearby()
    local list = {}
    for _, e in pairs(nearby) do list[#list + 1] = e end
    table.sort(list, function(a, b) if a.since ~= b.since then return a.since < b.since end return a.name < b.name end)
    return list
end

-- Gives the button the current list, or waits for the end of combat when the game won't let it change.
function Marks.UpdateButton()
    if not button then return false end
    if InCombat() then pending = true; return false end
    pending = false
    local list = Marks.Nearby()
    local n = math.min(#list, Marks.TARGET_MAX)
    for i = 1, Marks.TARGET_MAX do button:SetAttribute("name" .. i, list[i] and list[i].name or nil) end
    button:SetAttribute("count", n)
    return true
end

-- Makes the target button (out of combat: the game forbids it during combat) and catches up on a
-- list change that waited for combat to end. Called at login and when combat ends.
function Marks.Setup()
    if InCombat() then return false end
    if not button then
        local wrap = SecureHandlerWrapScript
        if type(wrap) ~= "function" then return false end
        button = CreateFrame("Button", Marks.BUTTON, UIParent, "SecureActionButtonTemplate")
        button:SetAttribute("type", "macro")
        button:SetAttribute("macrotext", "")
        button:RegisterForClicks("AnyUp", "AnyDown")
        local header = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
        wrap(button, "OnClick", header, Marks.SNIPPET)
        button:HookScript("OnClick", Marks.AfterPress)
        pending = true
    end
    if pending then Marks.UpdateButton() end
    return true
end
function Marks.Button() return button end

-- The KOS warning: a sound and a line in chat.
function Marks.Warn(p)
    if not (ns.db.kosAlert and ns.Alert.WantedHere()) then return false end
    if type(PlaySound) == "function" then
        local kit = SOUNDKIT or {}
        pcall(PlaySound, kit.UI_RAID_BOSS_WHISPER_WARNING or 37666, "Master")
    end
    local who = ns.Data.ClassColor(p.class) .. p.name .. "|r"
    ns.Print("|cffff2020" .. string.format(L["%s from your KOS list is nearby!"], who) .. "|r")
    return true
end

-- Notes a unit that is a KOS player as nearby, and warns when they've just shown up (unless quiet).
-- Returns true when they've just shown up.
function Marks.Spot(unit, now, quiet)
    if not Safe.Bool(UnitIsPlayer, unit) then return false end
    if Safe.Hidden("ShouldUnitIdentityBeSecret", unit) then
        Marks.stats.hidden = Marks.stats.hidden + 1 -- the game hides who they are: they can't be matched to KOS
        return false
    end
    local info = Seen.Info(unit)
    local p = Seen.Entry(info)
    if not (p and p.kos) then return false end
    local key = info.guid or info.name
    -- /targetexact wants the character's name itself (in Forever UnitName gives the surname apart).
    local ok, short = pcall(UnitName, unit)
    local name = ok and Safe.Name(short) or info.name
    local e = nearby[key]
    if e and now - e.at <= Marks.GONE then
        e.at = now
        return false
    end
    nearby[key] = { name = name, display = p.name, since = now, at = now }
    Marks.UpdateButton()
    if not quiet then Marks.Warn(p) end
    return true
end

function Marks.SpotAll(now, quiet)
    for _, unit in ipairs(ns.Alert.Units()) do Marks.Spot(unit, now, quiet) end
end

-- Twice a second: who's still in sight, and who's been gone a minute.
function Marks.Scan(now)
    Marks.SpotAll(now)
    local gone = false
    for key, e in pairs(nearby) do
        if now - e.at > Marks.GONE then nearby[key] = nil; gone = true end
    end
    if gone then Marks.UpdateButton() end
end

-- Makes (or fixes) the general macro that presses the target button, and puts it on your cursor.
function Marks.MakeMacro()
    if InCombat() then ns.Print(L["You can't make macros during combat."]); return false end
    if type(CreateMacro) ~= "function" or not Marks.Setup() then return false end
    local index = type(GetMacroIndexByName) == "function" and GetMacroIndexByName(Marks.MACRO) or 0
    if index and index > 0 then
        pcall(EditMacro, index, Marks.MACRO, Marks.MACRO_ICON, Marks.MACRO_BODY)
    else
        local ok, made = pcall(CreateMacro, Marks.MACRO, Marks.MACRO_ICON, Marks.MACRO_BODY, nil)
        if not ok or type(made) ~= "number" or made == 0 then
            ns.Print(L["There's no room for another general macro."])
            return false
        end
        index = made
    end
    if type(PickupMacro) == "function" then pcall(PickupMacro, index) end
    ns.Print(string.format(L["The KOS target macro (%s) is on your cursor. Put it on an action bar."], Marks.MACRO))
    return true
end

-- After each press (an ordinary hook that runs once the game's secure code is done): notes what the
-- press tried, and says in chat when it found nobody. A press comes as a "down" and an "up" click,
-- so only one report per press.
local reportedAt
function Marks.AfterPress(self, _, down)
    local now = GetTime()
    Marks.lastPress = { down = tostring(down), text = self:GetAttribute("macrotext") or "", count = self:GetAttribute("count") or 0,
        clicks = (Marks.lastPress and now - Marks.lastPress.at < 0.3) and Marks.lastPress.clicks + 1 or 1, at = now }
    if reportedAt and now - reportedAt < 0.3 then return end
    reportedAt = now
    if C_Timer and type(C_Timer.After) == "function" then C_Timer.After(0.1, Marks.Report) else Marks.Report() end
end

-- Whether the last press got someone on the list; says so in chat when it didn't.
function Marks.Report()
    local press = Marks.lastPress
    if not press then return end
    local target = Safe.Bool(UnitExists, "target") and select(2, pcall(UnitName, "target"))
    target = Safe.Name(target)
    press.targeted = tostring(target)
    if press.count == 0 then
        ns.Print(L["No KOS player has been seen in the last minute."])
        return
    end
    local names = {}
    for _, e in ipairs(Marks.Nearby()) do
        if e.name == target then press.hit = true; return end
        names[#names + 1] = e.name
    end
    ns.Print(string.format(L["None of the KOS players seen in the last minute could be targeted: %s"], table.concat(names, ", ")))
end

-- Macro text on one line: "a | b".
local function OneLine(text)
    local trimmed = tostring(text):gsub("%s+$", "")
    return (trimmed:gsub("\n", " | "))
end

-- For /npvp check.
function Marks.Status()
    local list = Marks.Nearby()
    local macro = type(GetMacroIndexByName) == "function" and (GetMacroIndexByName(Marks.MACRO) or 0) > 0
    local names = {}
    for _, e in ipairs(list) do names[#names + 1] = e.name end
    local text = string.format("target button %s, macro %s, %d KOS nearby (%s), %d on the button%s; %d KOS checks hidden by the game",
        tostring(button ~= nil), tostring(macro), #list, table.concat(names, ", "), button and (button:GetAttribute("count") or 0) or 0,
        pending and " (waiting for combat to end)" or "", Marks.stats.hidden)
    local press = Marks.lastPress
    if press then
        text = text .. string.format("; last press: %d click(s), last down=%s, %d on the button, tried [%s], target after: %s",
            press.clicks, press.down, press.count, OneLine(press.text), tostring(press.targeted))
    else
        text = text .. "; the target button was never pressed"
    end
    if macro and type(GetMacroBody) == "function" then
        local ok, body = pcall(GetMacroBody, GetMacroIndexByName(Marks.MACRO))
        if ok then text = text .. string.format("; macro body [%s]", OneLine(body)) end
    end
    return text
end
