-- Nullgate's PvP Tracker: the warning when an enemy player targets you. The game only lets an addon
-- see what a unit it shows is targeting: enemy nameplates, your target, focus and mouseover. So an
-- enemy is only noticed while one of those shows them. When the game says the answer would be
-- hidden (C_Secrets.ShouldUnitComparisonBeSecret), that enemy is skipped: nothing is guessed.
local _, ns = ...

local L = ns.L
local Safe, Data, Seen, Combat = ns.Safe, ns.Data, ns.Seen, ns.Combat

local Alert = {}
ns.Alert = Alert

Alert.SHOW_SECONDS = 4
local FIXED = { "target", "focus", "mouseover" }
local plates = {}     -- [unit] = true for nameplates on screen
local targeting = {}  -- [player key] = { info, at }: enemy players targeting you, and when that was last seen
Alert.FRESH = 2       -- seconds a "targeting you" reading stays true without being seen again
local warnedAt = {}   -- [player key] = GetTime() of the last warning
local frame, text, shownAt

-- What /npvp check reports: checks made, checks the game hid, warnings shown.
Alert.stats = { checks = 0, hidden = 0, warnings = 0 }

function Alert.PlateAdded(unit) plates[unit] = true end
function Alert.PlateRemoved(unit) plates[unit] = nil end

-- Every unit worth checking right now.
function Alert.Units()
    local list = {}
    for _, unit in ipairs(FIXED) do list[#list + 1] = unit end
    for unit in pairs(plates) do list[#list + 1] = unit end
    return list
end

-- Whether warnings are wanted where you are: everywhere but battlegrounds and arenas, and there
-- only with that setting (the KOS warning follows the same rule).
function Alert.WantedHere()
    if type(IsInInstance) == "function" then
        local ok, inside, kind = pcall(IsInInstance)
        if ok and inside and (kind == "pvp" or kind == "arena") then return ns.db.alertBattlegrounds == true end
    end
    return true
end

-- Whether the targeting warning is wanted here.
local function Wanted()
    return ns.db ~= nil and ns.db.alert == true and Alert.WantedHere()
end

-- Whether the unit is an enemy player whose target is you. Returns targetingYou (true, false or
-- nil when it can't be known) and the unit's player info (with faction).
function Alert.Read(unit)
    if not Safe.Bool(UnitExists, unit) or not Safe.Bool(UnitIsPlayer, unit) then return false end
    if not Safe.Bool(UnitCanAttack, "player", unit) then return false end
    local theirTarget = unit .. "target"
    if Safe.Hidden("ShouldUnitComparisonBeSecret", theirTarget, "player") then return nil end
    local same = Safe.Bool(UnitIsUnit, theirTarget, "player")
    if same == nil then return nil end
    return same, Combat.EnemyAt(unit)
end

-- The enemy players targeting you right now: { { info, at }, ... } (only those whose name is known).
function Alert.Targeters(now)
    local list = {}
    for _, t in pairs(targeting) do
        if t.info and now - t.at <= Alert.FRESH then list[#list + 1] = t end
    end
    return list
end

-- Checks one unit: notes whether it's an enemy player targeting you (the fights need that even with
-- the warning off), and shows the warning when they've just started. Returns true when warned.
function Alert.Check(unit, now)
    Alert.stats.checks = Alert.stats.checks + 1
    local yes, info = Alert.Read(unit)
    if yes == nil then
        Alert.stats.hidden = Alert.stats.hidden + 1
        return false
    end
    local key = info and (info.guid or info.name)
    if not key then
        if yes then key = unit else return false end -- identity hidden: warn once per unit token
    end
    if not yes then
        targeting[key] = nil
        return false
    end
    local already = targeting[key] and now - targeting[key].at <= Alert.FRESH
    targeting[key] = { info = info, at = now }
    if already or not Wanted() then return false end
    local cooldown = ns.db.alertCooldown or 30
    if warnedAt[key] and now - warnedAt[key] < cooldown then return false end
    warnedAt[key] = now
    if info then Seen.FromUnit(unit) end
    Alert.Show(info, Seen.Entry(info))
    return true
end

-- Checks every unit worth checking (called twice a second and on target changes).
function Alert.Scan(now)
    for _, unit in ipairs(Alert.Units()) do Alert.Check(unit, now) end
end

-- Forgets who was targeting you (e.g. after a loading screen, when nameplates are gone).
function Alert.Reset()
    targeting = {}
    plates = {}
end

-- --- The warning ------------------------------------------------------------------------

local function Frame()
    if frame then return frame end
    frame = CreateFrame("Frame", "NullgatesPvPTrackerAlert", UIParent)
    frame:SetSize(600, 60)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -160)
    frame:SetFrameStrata("HIGH")
    text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    text:SetAllPoints()
    text:SetJustifyH("CENTER")
    frame.text = text
    frame:Hide()
    frame:SetScript("OnUpdate", function(self)
        local left = Alert.SHOW_SECONDS - (GetTime() - (shownAt or 0))
        if left <= 0 then self:Hide() else self:SetAlpha(math.min(1, left)) end
    end)
    return frame
end
Alert.Frame = Frame

-- The warning's text: "Bob (level 60 Rogue) is targeting you!" (KOS and grudges marked).
function Alert.Text(info, p)
    local name = info and info.name or L["An enemy player"]
    local class = info and info.class or (p and p.class)
    local level = info and info.level or (p and p.level)
    local who = Data.ClassColor(class) .. name .. "|r"
    local details = {}
    if level then details[#details + 1] = string.format(L["level %d"], level) end
    if class then details[#details + 1] = Data.ClassName(class) end
    if #details > 0 then who = who .. " (" .. table.concat(details, " ") .. ")" end
    local line = string.format(L["%s is targeting you!"], who)
    if p and p.kos then
        line = "|cffff2020" .. L["KOS"] .. ":|r " .. line
    elseif p and p.killedMe > 0 then
        line = line .. " |cffff8040" .. string.format(L["(killed you %d times)"], p.killedMe) .. "|r"
    elseif p and p.attackedMe > 0 then
        line = line .. " |cffffc040" .. L["(attacked you before)"] .. "|r"
    end
    return line
end

local function Sound(strong)
    if not ns.db.alertSound or type(PlaySound) ~= "function" then return end
    local kit = SOUNDKIT or {}
    local id = strong and (kit.RAID_WARNING or 8959) or (kit.READY_CHECK or 8960)
    pcall(PlaySound, id, "Master")
end

-- Shows the warning (screen, sound and chat, each as set). info: the player as seen; p: their history.
function Alert.Show(info, p)
    Alert.stats.warnings = Alert.stats.warnings + 1
    local line = Alert.Text(info, p)
    local strong = p ~= nil and (p.kos or p.killedMe > 0 or p.attackedMe > 0)
    if ns.db.alertScreen then
        local f = Frame()
        f.text:SetText(line)
        shownAt = GetTime()
        f:SetAlpha(1)
        f:Show()
    end
    Sound(strong)
    if ns.db.alertChat then ns.Print(line) end
end
