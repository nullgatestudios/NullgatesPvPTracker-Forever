-- Nullgate's PvP Tracker: working out who you fight. WoW: Forever doesn't let addons read the combat
-- log, so fights are pieced together from what addons may see:
--   - Attacked you: you take damage (UNIT_COMBAT on you) while an enemy player is targeting you.
--   - You attacked: your target is an enemy player, you're attacking (auto-attack on, or you just cast
--     a spell) and your target takes damage (UNIT_COMBAT on your target).
--   - Killed you: you die within a few seconds of an enemy player's attack.
--   - You killed: your target, an enemy player, dies within a few seconds of your attack.
-- Mobs, your own side and (by default) players of your own faction are ignored; players of your own
-- faction only fight you in duels and arenas. Battlegrounds are only recorded when the setting is on.
local _, ns = ...

local Safe, History, Seen = ns.Safe, ns.History, ns.Seen

local Combat = {}
ns.Combat = Combat

Combat.KILL_WINDOW = 10   -- seconds: an attack this recent counts towards a death
Combat.CAST_WINDOW = 3    -- seconds after your spell in which damage to your target is yours

-- What /npvp check reports: damage seen on you and on your target, and fights and kills recorded.
Combat.stats = { hurt = 0, targetHurt = 0, recorded = 0, kills = 0 }

local autoAttack = false  -- your melee or ranged auto-attack is on
local lastCast = 0        -- GetTime() of your last cast
local attackersOnMe = {}  -- [player key] = GetTime() of their last attack on you
local myAttacks = {}      -- [player key] = GetTime() of your last attack on them

-- Whether fights here are recorded: battlegrounds and arenas only with the setting on.
function Combat.Tracking()
    local db = ns.db
    if not db then return false end
    if type(IsInInstance) == "function" then
        local ok, inside, kind = pcall(IsInInstance)
        if ok and inside and (kind == "pvp" or kind == "arena") then return db.trackBattlegrounds == true end
    end
    return true
end

local function Zone()
    return type(GetRealZoneText) == "function" and Safe.Str(GetRealZoneText()) or nil
end

-- Whether a player of this faction is skipped (your own faction: duels), per the setting.
local function OwnFaction(faction)
    if ns.db.includeOwnFaction or not faction then return false end
    local ok, mine = pcall(UnitFactionGroup, "player")
    return ok and Safe.Str(mine) == faction
end

-- The history entry for a seen enemy player (made when new), or nil when they're skipped.
function Combat.Record(info, wall)
    if not (info and info.name) or not Combat.Tracking() or OwnFaction(info.faction) then return nil end
    return History.Touch(info.guid, info.name, { class = info.class, race = info.race, level = info.level, guild = info.guild,
        zone = Zone() }, wall)
end

-- An enemy player that's a unit right now: their info (with faction), or nil.
function Combat.EnemyAt(unit)
    if not Safe.Bool(UnitIsPlayer, unit) or not Safe.Bool(UnitCanAttack, "player", unit) then return nil end
    local info = Seen.Info(unit)
    if not info then return nil end
    if type(UnitFactionGroup) == "function" then
        local ok, faction = pcall(UnitFactionGroup, unit)
        info.faction = ok and Safe.Str(faction) or nil
    end
    return info
end

-- --- Your attacks -----------------------------------------------------------------------

function Combat.AutoAttack(on) autoAttack = on and true or false end
function Combat.Cast(now) lastCast = now end

local function Attacking(now)
    return autoAttack or now - lastCast <= Combat.CAST_WINDOW
end

-- UNIT_COMBAT: unit took damage (event "WOUND") or was attacked and missed (e.g. "DODGE").
-- Returns true when something was recorded.
function Combat.UnitCombat(unit, event, now, wall)
    event = Safe.Str(event)
    if not event or event == "HEAL" or event == "ENERGIZE" then return false end
    if unit == "player" then
        Combat.stats.hurt = Combat.stats.hurt + 1
        local recorded = false
        for _, t in ipairs(ns.Alert.Targeters(now)) do
            local p = Combat.Record(t.info, wall)
            if p then
                History.Hit(p, "in", nil, wall)
                attackersOnMe[p.key] = now
                recorded = true
            end
        end
        if recorded then Combat.stats.recorded = Combat.stats.recorded + 1 end
        return recorded
    elseif unit == "target" then
        Combat.stats.targetHurt = Combat.stats.targetHurt + 1
        if not Attacking(now) then return false end
        local p = Combat.Record(Combat.EnemyAt("target"), wall)
        if not p then return false end
        History.Hit(p, "out", nil, wall)
        myAttacks[p.key] = now
        Combat.stats.recorded = Combat.stats.recorded + 1
        return true
    end
    return false
end

-- --- Deaths -----------------------------------------------------------------------------

-- PLAYER_DEAD: every enemy player who attacked you in the last few seconds killed you.
function Combat.PlayerDied(now, wall)
    local any = false
    for key, at in pairs(attackersOnMe) do
        local p = History.Get(key)
        if p and now - at <= Combat.KILL_WINDOW then
            History.Kill(p, "in", wall)
            any = true
        end
    end
    attackersOnMe = {}
    if any then Combat.stats.kills = Combat.stats.kills + 1 end
    return any
end

-- Your target died (UNIT_HEALTH or UNIT_FLAGS on your target): yours when you attacked them recently.
local counted = {} -- [player key] = GetTime() their death was counted (one kill per death)
function Combat.TargetChanged(now, wall)
    if not Safe.Bool(UnitIsDeadOrGhost, "target") then return false end
    local info = Combat.EnemyAt("target") or Seen.Info("target")
    local p = info and ((info.guid and History.Get(info.guid)) or History.ByName(info.name))
    if not p or not myAttacks[p.key] or now - myAttacks[p.key] > Combat.KILL_WINDOW then return false end
    if counted[p.key] and now - counted[p.key] <= Combat.KILL_WINDOW then return false end
    counted[p.key] = now
    myAttacks[p.key] = nil
    History.Kill(p, "out", wall)
    Combat.stats.kills = Combat.stats.kills + 1
    return true
end

-- After a loading screen nobody is fighting you.
function Combat.Reset()
    attackersOnMe, myAttacks, autoAttack = {}, {}, false
end
