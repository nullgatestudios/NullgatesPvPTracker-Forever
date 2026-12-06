-- Nullgate's PvP Tracker: KOS from the game's own right-click menus, and a skull on players you
-- marked KOS when you see them (over their nameplate and on your target frame).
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
