-- Nullgate's PvP Tracker: class and race facts.
local _, ns = ...

local Data = {}
ns.Data = Data

Data.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- The faction of each race, by the English race name the game gives addons (GetPlayerInfoByGUID).
local FACTION = {
    Human = "Alliance", Dwarf = "Alliance", NightElf = "Alliance", Gnome = "Alliance",
    Orc = "Horde", Scourge = "Horde", Undead = "Horde", Tauren = "Horde", Troll = "Horde",
}

-- "Alliance", "Horde", or nil for a race we don't know.
function Data.Faction(englishRace)
    return englishRace and FACTION[englishRace] or nil
end

-- The class name in the game's language.
function Data.ClassName(token)
    local list = LOCALIZED_CLASS_NAMES_MALE
    return (token and type(list) == "table" and list[token]) or token
end

-- The class colour as a chat colour code.
function Data.ClassColor(token)
    local c = token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    if not c then return "|cffffffff" end
    return string.format("|cff%02x%02x%02x", math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255))
end
