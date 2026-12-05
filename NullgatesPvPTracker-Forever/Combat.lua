-- Nullgate's PvP Tracker: the combat log. Every hit, miss or harmful spell between you (or your
-- pet) and an enemy player is recorded, and so are kills either way. Mobs, your own side and
-- (by default) players of your own faction are ignored; players of your own faction only fight
-- you in duels and arenas. Battlegrounds are only recorded when the setting is on.
local _, ns = ...

local Safe, Data, History = ns.Safe, ns.Data, ns.History

local Combat = {}
ns.Combat = Combat

Combat.KILL_WINDOW = 10 -- seconds: an enemy's hit this recent counts as the one that killed you

local band = bit and bit.band
local TYPE_PLAYER = COMBATLOG_OBJECT_TYPE_PLAYER or 0x400
local REACTION_HOSTILE = COMBATLOG_OBJECT_REACTION_HOSTILE or 0x40
local AFFILIATION_MINE = COMBATLOG_OBJECT_AFFILIATION_MINE or 0x1

-- What /npvp check reports: events read, events with an enemy player, events the game hid, fights recorded.
Combat.stats = { events = 0, enemy = 0, hidden = 0, recorded = 0 }

-- Damage and harmful events, and where their spell and amount are (after the 11 standard fields).
local SWING = { amount = 12, overkill = 13 }
local SPELL = { spell = 13, amount = 15, overkill = 16 }
local MISS = { spell = 13 }
local EVENTS = {
    SWING_DAMAGE = SWING, RANGE_DAMAGE = SPELL, SPELL_DAMAGE = SPELL, SPELL_PERIODIC_DAMAGE = SPELL,
    SWING_MISSED = {}, RANGE_MISSED = MISS, SPELL_MISSED = MISS, SPELL_PERIODIC_MISSED = MISS,
    SPELL_INTERRUPT = MISS, SPELL_AURA_APPLIED = { spell = 13, aura = 15 },
}

local lastHitOnMe   -- { key, spell, at }: the enemy who hit you last
local deathCountedAt -- GetTime() when a kill on you was recorded (so PLAYER_DEAD doesn't count it twice)

local function Has(flags, flag)
    return band ~= nil and type(flags) == "number" and band(flags, flag) ~= 0
end

-- Whether the flags are an enemy player's.
local function EnemyPlayer(flags)
    return Has(flags, TYPE_PLAYER) and Has(flags, REACTION_HOSTILE)
end

-- Your GUID (it never changes, so it's read once).
local myGUID
function Combat.MyGUID()
    myGUID = myGUID or Safe.UnitGUID("player")
    return myGUID
end

-- Class token, race and English race from a player GUID.
local function FromGUID(guid)
    if type(GetPlayerInfoByGUID) ~= "function" then return nil end
    local ok, _, class, race, englishRace = pcall(GetPlayerInfoByGUID, guid)
    if not ok then return nil end
    return Safe.Str(class), Safe.Str(race), Safe.Str(englishRace)
end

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

-- One combat log event (the values CombatLogGetCurrentEventInfo returns). now: GetTime(); wall: time().
function Combat.Handle(now, wall, ...)
    local stats = Combat.stats
    stats.events = stats.events + 1
    local _, subevent, _, srcGUID, srcName, srcFlags, _, dstGUID, dstName, dstFlags = ...
    if Safe.IsSecret(subevent) or Safe.IsSecret(srcGUID) or Safe.IsSecret(dstGUID) or Safe.IsSecret(srcFlags)
        or Safe.IsSecret(dstFlags) then
        stats.hidden = stats.hidden + 1
        return
    end
    local me = Combat.MyGUID()
    if not me then return end
    local layout = EVENTS[subevent]
    if not layout and subevent ~= "PARTY_KILL" then return end
    local dir, guid, name, flags
    if dstGUID == me and EnemyPlayer(srcFlags) then
        dir, guid, name, flags = "in", srcGUID, srcName, srcFlags
    elseif (srcGUID == me or Has(srcFlags, AFFILIATION_MINE)) and EnemyPlayer(dstFlags) then
        dir, guid, name, flags = "out", dstGUID, dstName, dstFlags -- you, or your pet
    else
        return
    end
    stats.enemy = stats.enemy + 1
    guid, name = Safe.Str(guid), Safe.Name(name)
    if not (guid and name and flags) or not Combat.Tracking() then return end
    if subevent == "SPELL_AURA_APPLIED" and select(layout.aura, ...) ~= "DEBUFF" then return end
    if subevent == "PARTY_KILL" and dir == "in" then return end -- an enemy's kill: PLAYER_DEAD records yours

    local class, race, englishRace = FromGUID(guid)
    local mine = type(UnitFactionGroup) == "function" and UnitFactionGroup("player") or nil
    local theirs = Data.Faction(englishRace)
    if mine and theirs == mine and not ns.db.includeOwnFaction then return end

    local p = History.Touch(guid, name, { class = class, race = race, zone = Zone() }, wall)
    if subevent == "PARTY_KILL" then
        History.Kill(p, "out", wall)
        stats.recorded = stats.recorded + 1
        return
    end
    local amount = layout.amount and Safe.Num(select(layout.amount, ...)) or nil
    local spell = layout.spell and Safe.Str(select(layout.spell, ...)) or nil
    History.Hit(p, dir, amount, wall)
    stats.recorded = stats.recorded + 1
    if dir == "in" then
        lastHitOnMe = { key = p.key, spell = spell, at = now }
        local overkill = layout.overkill and Safe.Num(select(layout.overkill, ...)) or nil
        if overkill and overkill > 0 then
            History.Kill(p, "in", wall, spell)
            deathCountedAt = now
        end
    end
end

-- PLAYER_DEAD: an enemy player who hit you in the last few seconds killed you (unless the killing
-- blow was already recorded).
function Combat.PlayerDied(now, wall)
    if deathCountedAt and now - deathCountedAt <= Combat.KILL_WINDOW then return end
    local hit = lastHitOnMe
    if not hit or now - hit.at > Combat.KILL_WINDOW then return end
    local p = History.Get(hit.key)
    if p then History.Kill(p, "in", wall, hit.spell) end
    deathCountedAt = now
end

-- Reads the current combat log event (COMBAT_LOG_EVENT_UNFILTERED).
function Combat.OnEvent(now, wall)
    local get = (C_CombatLog and C_CombatLog.GetCurrentEventInfo) or CombatLogGetCurrentEventInfo
    if type(get) ~= "function" then return end
    local function After(ok, ...)
        if not ok then
            Combat.stats.hidden = Combat.stats.hidden + 1
            return
        end
        Combat.Handle(now, wall, ...)
    end
    After(pcall(get))
end

-- Whether the game is holding the combat log back from addons right now (nil when it can't say).
function Combat.Restricted()
    local fn = C_CombatLog and C_CombatLog.IsCombatLogRestricted
    if type(fn) ~= "function" then return nil end
    local ok, restricted = pcall(fn)
    if not ok or Safe.IsSecret(restricted) then return nil end
    return restricted and true or false
end
