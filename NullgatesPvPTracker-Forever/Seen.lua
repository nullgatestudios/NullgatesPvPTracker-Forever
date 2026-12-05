-- Nullgate's PvP Tracker: what the game shows about players you can see (target, focus, mouseover,
-- nameplates). The combat log gives a player's name, class and race; their level and guild only
-- come from seeing them, so players in the history are updated whenever they're seen.
local _, ns = ...

local Safe, History = ns.Safe, ns.History

local Seen = {}
ns.Seen = Seen

-- What a unit shows about a player: { guid, name, level, class, race, guild }, or nil.
function Seen.Info(unit)
    if not Safe.Bool(UnitExists, unit) or not Safe.Bool(UnitIsPlayer, unit) then return nil end
    if Safe.Hidden("ShouldUnitIdentityBeSecret", unit) then return nil end
    local name = Safe.UnitFullName(unit)
    if not name then return nil end
    local info = { guid = Safe.UnitGUID(unit), name = name }
    local ok, level = pcall(UnitLevel, unit)
    info.level = ok and Safe.Level(level) or nil
    local okClass, _, class = pcall(UnitClass, unit)
    info.class = okClass and Safe.Str(class) or nil
    if type(UnitRace) == "function" then
        local okRace, race = pcall(UnitRace, unit)
        info.race = okRace and Safe.Str(race) or nil
    end
    if type(GetGuildInfo) == "function" then
        local okGuild, guild = pcall(GetGuildInfo, unit)
        if okGuild and not Safe.IsSecret(guild) then info.guild = Safe.Str(guild) or "" end
    end
    return info
end

-- The history entry for a unit's player, or nil when they aren't in it.
function Seen.Entry(info)
    if not info then return nil end
    return (info.guid and History.Get(info.guid)) or History.ByName(info.name)
end

-- Updates a player in the history from a unit. Returns true when something was updated.
function Seen.FromUnit(unit)
    local info = Seen.Info(unit)
    local p = Seen.Entry(info)
    if not p then return false end
    History.SetInfo(p, { level = info.level, class = info.class, race = info.race, guild = info.guild })
    return true
end
