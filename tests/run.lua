-- Nullgate's PvP Tracker: tests for the history (fights, kills, KOS, notes, pruning, filters and
-- sorting) and the combat log reader. Run from the repository root:  lua tests/run.lua   (Lua 5.1 or newer)

local source = debug.getinfo(1, "S").source or ""
local script = source:match("^@(.*)$") or "tests/run.lua"
local scriptDir = script:match("^(.*)[/\\][^/\\]*$") or "."
local root = (scriptDir:match("^(.*)[/\\][^/\\]*$") or ".") .. "/NullgatesPvPTracker-Forever/"

-- The game's bit library (plain Lua 5.1 doesn't have one).
local function band(a, b)
    local result, bitValue = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then result = result + bitValue end
        a, b, bitValue = math.floor(a / 2), math.floor(b / 2), bitValue * 2
    end
    return result
end
bit = { band = band }

-- Stand-in game calls for the combat log reader.
local inside, instanceKind = false, "none"
function IsInInstance() return inside, instanceKind end
function UnitGUID(unit) return unit == "player" and "Player-Me" or nil end
function UnitFactionGroup() return "Alliance" end
function GetRealZoneText() return "Hillsbrad Foothills" end
function Ambiguate(name) return (name:gsub("%-.*$", "")) end
local guids = {
    ["Player-Stabby"] = { "Rogue", "ROGUE", "Undead", "Scourge" },
    ["Player-Moo"] = { "Druid", "DRUID", "Tauren", "Tauren" },
    ["Player-Duelist"] = { "Warrior", "WARRIOR", "Human", "Human" },
}
function GetPlayerInfoByGUID(guid) local g = guids[guid]; if g then return g[1], g[2], g[3], g[4], 2, "x", "" end end

local ns = {}
local function Load(file) assert(loadfile(root .. file), "cannot load " .. file)("NullgatesPvPTracker-Forever", ns) end
Load("Safe.lua")
Load("Data.lua")
Load("History.lua")
Load("Combat.lua")
ns.db = { includeOwnFaction = false, trackBattlegrounds = false }

local checks, failures = 0, 0
local function EQ(got, want, name)
    checks = checks + 1
    if got ~= want then
        failures = failures + 1
        print(string.format("FAIL %s: expected %s, got %s", name, tostring(want), tostring(got)))
    end
end

local History, Combat, Data = ns.History, ns.Combat, ns.Data
local saved = {}
History.Bind(saved)

-- --- Factions --------------------------------------------------------------------------
EQ(Data.Faction("Scourge"), "Horde", "the undead are Horde")
EQ(Data.Faction("NightElf"), "Alliance", "night elves are Alliance")
EQ(Data.Faction("Pandaren"), nil, "a race we don't know has no faction")

-- --- Fights ----------------------------------------------------------------------------
local p = History.Touch("Player-Stabby", "Stabby", { class = "ROGUE", race = "Undead" }, 1000)
EQ(saved["Player-Stabby"], p, "a player is saved under their GUID")
History.Hit(p, "in", 300, 1000)
History.Hit(p, "in", 200, 1010)
EQ(p.attackedMe, 1, "hits close together are one fight")
EQ(p.damageIn, 500, "their damage is added up")
History.Hit(p, "in", 100, 1010 + History.FIGHT_GAP + 1)
EQ(p.attackedMe, 2, "a hit after a long gap is a new fight")
History.Hit(p, "out", 50, 2000)
EQ(p.iAttacked, 1, "your hits count separately")
History.Kill(p, "in", 2001, "Eviscerate")
EQ(p.killedMe == 1 and p.killedBy == "Eviscerate", true, "a kill on you, with the ability")
History.Kill(p, "out", 2002)
EQ(p.iKilled, 1, "your kill")
EQ(p.last, 2002, "last fought is the latest")

-- A player first seen by name only keeps their record when their GUID turns up.
local byName = History.Touch(nil, "Moo", { class = "DRUID" }, 100)
EQ(byName.key, "name:moo", "no GUID: saved by name")
History.Hit(byName, "in", 10, 100)
local merged = History.Touch("Player-Moo", "Moo", nil, 200)
EQ(merged, byName, "the GUID joins the record seen by name")
EQ(saved["name:moo"] == nil and saved["Player-Moo"] == merged and merged.attackedMe == 1, true, "and keeps its fights")
EQ(History.ByName("MOO"), merged, "names are found in any case")

-- --- KOS, notes, pruning ------------------------------------------------------------------
History.SetKOS(merged, true)
History.SetNote(p, "camps the flight path")
History.SetNote(merged, "   ")
EQ(merged.note, nil, "an empty note is no note")
local old = History.Touch("Player-Old", "Oldie", nil, 0)
History.Prune(100 * 86400, 90)
EQ(History.Get("Player-Old"), nil, "players not fought for 90 days are forgotten")
EQ(History.Get("Player-Moo") ~= nil and History.Get("Player-Stabby") ~= nil, true, "KOS players and players with a note are kept")
EQ(old.name, "Oldie", "(the removed record itself is untouched)")

-- --- Filters and sorting -----------------------------------------------------------------
local quiet = History.Touch("Player-Quiet", "Quiet", { class = "MAGE", level = 30 }, 3000)
History.Hit(quiet, "out", 10, 3000)
p.level = 60
local function Names(list) local out = {}; for _, x in ipairs(list) do out[#out + 1] = x.name end; return table.concat(out, ",") end
local all = History.All()
local function View(f) return Names(History.Sort(History.Filter(all, f), { { key = "name" } })) end
EQ(View({ view = "all" }), "Moo,Quiet,Stabby", "everyone")
EQ(View({ view = "in" }), "Moo,Stabby", "who attacked you")
EQ(View({ view = "out" }), "Quiet,Stabby", "who you attacked")
EQ(View({ view = "kills" }), "Stabby", "kills either way")
EQ(View({ view = "all", kos = true }), "Moo", "KOS only")
EQ(View({ view = "all", classes = { MAGE = true } }), "Quiet", "a class filter")
EQ(View({ view = "all", levels = "55+" }), "Moo,Stabby", "a level filter keeps unknown levels")
EQ(View({ view = "all", text = "flight" }), "Stabby", "search finds notes")
EQ(Names(History.Sort(History.All(), { { key = "last", desc = true } })), "Quiet,Stabby,Moo", "sort by last fought, newest first")

-- --- The combat log ------------------------------------------------------------------------
History.Clear()
local HOSTILE_PLAYER = 0x400 + 0x40
local FRIENDLY_PLAYER = 0x400 + 0x10
local ME = 0x400 + 0x1
local MY_PET = 0x1000 + 0x1
local function Log(now, ...) Combat.Handle(now, now, 0, ...) end
Log(5000, "SPELL_DAMAGE", false, "Player-Stabby", "Stabby-Realm", HOSTILE_PLAYER, 0, "Player-Me", "Me", ME, 0,
    1752, "Sinister Strike", 1, 120, 0)
local stabby = History.Get("Player-Stabby")
EQ(stabby and stabby.attackedMe == 1 and stabby.damageIn == 120, true, "an enemy player's hit on you is recorded")
EQ(stabby.name == "Stabby" and stabby.class == "ROGUE" and stabby.zone == "Hillsbrad Foothills", true, "with name, class and zone")
Log(5001, "SWING_DAMAGE", false, "Player-Me", "Me", ME, 0, "Player-Stabby", "Stabby", HOSTILE_PLAYER, 0, 80, 0)
EQ(stabby.iAttacked == 1 and stabby.damageOut == 80, true, "your hit on them too")
Log(5002, "SPELL_DAMAGE", false, "Pet-1", "Wolf", MY_PET, 0, "Player-Stabby", "Stabby", HOSTILE_PLAYER, 0, 17253, "Bite", 1, 40, 0)
EQ(stabby.damageOut, 120, "and your pet's")
Log(5003, "SPELL_AURA_APPLIED", false, "Player-Stabby", "Stabby", HOSTILE_PLAYER, 0, "Player-Me", "Me", ME, 0, 1, "Deadly Poison", 8, "DEBUFF")
Log(5004, "SPELL_AURA_APPLIED", false, "Player-Stabby", "Stabby", HOSTILE_PLAYER, 0, "Player-Me", "Me", ME, 0, 1, "Odd buff", 8, "BUFF")
EQ(stabby.attackedMe, 1, "a debuff is part of the same fight; a buff isn't counted")
Log(5005, "SWING_DAMAGE", false, "Creature-1", "Boar", 0xa48, 0, "Player-Me", "Me", ME, 0, 30, 0)
Log(5006, "SWING_DAMAGE", false, "Player-Friend", "Pal", FRIENDLY_PLAYER, 0, "Player-Stabby", "Stabby", HOSTILE_PLAYER, 0, 30, 0)
EQ(History.Count(), 1, "mobs and other people's fights are ignored")
Log(5007, "SWING_DAMAGE", false, "Player-Duelist", "Duelist", HOSTILE_PLAYER, 0, "Player-Me", "Me", ME, 0, 30, 0)
EQ(History.Get("Player-Duelist"), nil, "players of your own faction (duels) are ignored")
ns.db.includeOwnFaction = true
Log(5008, "SWING_DAMAGE", false, "Player-Duelist", "Duelist", HOSTILE_PLAYER, 0, "Player-Me", "Me", ME, 0, 30, 0)
EQ(History.Get("Player-Duelist") ~= nil, true, "unless the setting is on")
ns.db.includeOwnFaction = false
inside, instanceKind = true, "pvp"
Log(5009, "SWING_DAMAGE", false, "Player-Moo", "Moo", HOSTILE_PLAYER, 0, "Player-Me", "Me", ME, 0, 30, 0)
EQ(History.Get("Player-Moo"), nil, "battlegrounds aren't recorded by default")
ns.db.trackBattlegrounds = true
Log(5010, "SWING_DAMAGE", false, "Player-Moo", "Moo", HOSTILE_PLAYER, 0, "Player-Me", "Me", ME, 0, 30, 0)
EQ(History.Get("Player-Moo") ~= nil, true, "unless the setting is on")
inside, instanceKind = false, "none"

-- Kills.
Log(5020, "SPELL_DAMAGE", false, "Player-Stabby", "Stabby", HOSTILE_PLAYER, 0, "Player-Me", "Me", ME, 0, 2098, "Eviscerate", 1, 900, 150)
EQ(stabby.killedMe == 1 and stabby.killedBy == "Eviscerate", true, "an overkill hit on you is their kill")
Combat.PlayerDied(5020.5, 5020)
EQ(stabby.killedMe, 1, "and your death right after isn't counted twice")
Log(5100, "SPELL_DAMAGE", false, "Player-Stabby", "Stabby", HOSTILE_PLAYER, 0, "Player-Me", "Me", ME, 0, 1752, "Sinister Strike", 1, 50, 0)
Combat.PlayerDied(5105, 5105)
EQ(stabby.killedMe == 2 and stabby.killedBy == "Sinister Strike", true, "dying a few seconds after their hit: their kill")
Combat.PlayerDied(5300, 5300)
EQ(stabby.killedMe, 2, "dying long after: not theirs")
Log(5400, "PARTY_KILL", false, "Player-Me", "Me", ME, 0, "Player-Stabby", "Stabby", HOSTILE_PLAYER, 0)
EQ(stabby.iKilled, 1, "your killing blow")

-- Hidden values are skipped, not recorded.
local real = issecretvalue
issecretvalue = function(v) return v == "Player-Stabby" end
local before = stabby.damageIn
Log(5500, "SWING_DAMAGE", false, "Player-Stabby", "Stabby", HOSTILE_PLAYER, 0, "Player-Me", "Me", ME, 0, 30, 0)
EQ(stabby.damageIn == before and Combat.stats.hidden == 1, true, "an event the game hides is skipped and counted")
issecretvalue = real

print(string.format("%d checks, %d failure(s)", checks, failures))
if failures > 0 then os.exit(1) end
