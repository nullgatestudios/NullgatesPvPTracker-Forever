-- Nullgate's PvP Tracker: the history of enemy players you fought. No game calls here, so it is
-- tested on its own (tests/run.lua).
--
-- A player: key (their GUID, or "name:<name>" when no GUID was seen), guid, name, class (token),
-- race, level, guild ("" = no guild, nil = not known), zone, first, last (when you last fought),
-- attackedMe / iAttacked (fights where they hit you / you hit them; hits less than FIGHT_GAP
-- apart are one fight), damageIn / damageOut, killedMe / iKilled, killedBy (the ability that last
-- killed you), lastIn / lastOut (their last hit on you / yours on them), kos, note.
local _, ns = ...

local History = {}
ns.History = History

History.FIGHT_GAP = 120 -- seconds without a hit before the next hit starts a new fight

local players = {} -- [key] = player (the saved table, set by Bind)
local byName = {}  -- [lowercase name] = player

local function Lower(name) return type(name) == "string" and string.lower(name) or nil end

-- Uses `saved` (the saved variables table) as the history.
function History.Bind(saved)
    players = saved
    byName = {}
    for key, p in pairs(players) do
        if type(p) ~= "table" or not p.name then
            players[key] = nil
        else
            p.key = key
            byName[Lower(p.name)] = p
        end
    end
end

function History.Get(key) return key and players[key] or nil end
function History.ByName(name) return byName[Lower(name) or ""] end

function History.All()
    local list = {}
    for _, p in pairs(players) do list[#list + 1] = p end
    return list
end

function History.Count()
    local n = 0
    for _ in pairs(players) do n = n + 1 end
    return n
end

-- The player with this GUID or name, made when new. info: class, race, level, guild, zone.
function History.Touch(guid, name, info, now)
    local key = guid or ("name:" .. Lower(name))
    local p = players[key]
    if not p and guid then
        -- seen by name before (no GUID then): keep that record under the GUID
        local old = byName[Lower(name) or ""]
        if old and not old.guid then
            players[old.key] = nil
            old.key, old.guid = key, guid
            p = old
            players[key] = p
        end
    end
    if not p then
        p = { key = key, guid = guid, name = name, first = now, last = now, attackedMe = 0, iAttacked = 0,
              killedMe = 0, iKilled = 0, damageIn = 0, damageOut = 0 }
        players[key] = p
    end
    if name and name ~= p.name then
        byName[Lower(p.name)] = nil
        p.name = name
    end
    byName[Lower(p.name)] = p
    History.SetInfo(p, info)
    return p
end

-- Merges what's known about the player (any field may be missing).
function History.SetInfo(p, info)
    if not info then return end
    for _, field in ipairs({ "class", "race", "level", "guild", "zone" }) do
        if info[field] ~= nil then p[field] = info[field] end
    end
end

-- A hit (or a harmful spell) between you and them. dir: "in" (they hit you) or "out" (you hit them).
function History.Hit(p, dir, amount, now)
    local lastField = dir == "in" and "lastIn" or "lastOut"
    local countField = dir == "in" and "attackedMe" or "iAttacked"
    if not p[lastField] or now - p[lastField] > History.FIGHT_GAP then p[countField] = p[countField] + 1 end
    p[lastField] = now
    p.last = now
    if amount and amount > 0 then
        local damageField = dir == "in" and "damageIn" or "damageOut"
        p[damageField] = p[damageField] + amount
    end
end

-- A kill. dir: "in" (they killed you; spell = the ability) or "out" (you killed them).
function History.Kill(p, dir, now, spell)
    if dir == "in" then
        p.killedMe = p.killedMe + 1
        p.killedBy = spell or p.killedBy
    else
        p.iKilled = p.iKilled + 1
    end
    p.last = now
end

function History.SetKOS(p, on) p.kos = on and true or nil end

function History.SetNote(p, text)
    p.note = (type(text) == "string" and text:match("%S")) and text or nil
end

function History.Remove(p)
    if not p then return end
    players[p.key] = nil
    if byName[Lower(p.name)] == p then byName[Lower(p.name)] = nil end
end

function History.Clear()
    for key in pairs(players) do players[key] = nil end
    byName = {}
end

-- Forgets players not fought for `days` days. Players marked KOS or with a note are kept.
function History.Prune(now, days)
    local limit = (days or 90) * 86400
    for _, p in ipairs(History.All()) do
        if not p.kos and not p.note and now - (p.last or 0) > limit then History.Remove(p) end
    end
end

-- --- Filters ----------------------------------------------------------------------------

-- "20-29, 58-60, 45, 55+" -> { {20,29}, {58,60}, {45,45}, {55,999} }; nil when it names no level.
function History.ParseLevels(text)
    local ranges = {}
    text = string.gsub(text or "", "%s*%-%s*", "-")
    for part in string.gmatch(text, "[^,;%s]+") do
        local lo, hi = part:match("^(%d+)%-(%d+)$")
        if not lo then
            lo = part:match("^(%d+)%+$")
            if lo then hi = "999" else lo = part:match("^(%d+)$"); hi = lo end
        end
        if lo then
            lo, hi = tonumber(lo), tonumber(hi)
            if lo > hi then lo, hi = hi, lo end
            ranges[#ranges + 1] = { lo, hi }
        end
    end
    return ranges[1] and ranges or nil
end

local function Contains(text, needle)
    return type(text) == "string" and string.find(string.lower(text), needle, 1, true) ~= nil
end

-- f: view ("all", "in", "out", "kills"), classes (set), levels (text), text (search), kos (only KOS).
-- A level or class that isn't known passes the level and class filters.
function History.Matches(p, f, ranges)
    if f.view == "in" and p.attackedMe == 0 and p.killedMe == 0 then return false end
    if f.view == "out" and p.iAttacked == 0 and p.iKilled == 0 then return false end
    if f.view == "kills" and p.killedMe == 0 and p.iKilled == 0 then return false end
    if f.kos and not p.kos then return false end
    if type(f.classes) == "table" and next(f.classes) and p.class and not f.classes[p.class] then return false end
    if ranges and p.level then
        local inside = false
        for _, r in ipairs(ranges) do
            if p.level >= r[1] and p.level <= r[2] then inside = true end
        end
        if not inside then return false end
    end
    local text = string.lower(f.text or "")
    if text ~= "" and not (Contains(p.name, text) or Contains(p.guild, text) or Contains(p.note, text) or Contains(p.zone, text)) then
        return false
    end
    return true
end

function History.Filter(list, f)
    local ranges = History.ParseLevels(f.levels)
    local out = {}
    for _, p in ipairs(list) do
        if History.Matches(p, f, ranges) then out[#out + 1] = p end
    end
    return out
end

-- --- Sorting ----------------------------------------------------------------------------

local NUMBERS = { level = true, attackedMe = true, iAttacked = true, killedMe = true, iKilled = true, last = true }

local function Value(p, key, className)
    if NUMBERS[key] then return p[key] end
    if key == "class" then return p.class and string.lower(className and className(p.class) or p.class) end
    local v = p[key]
    if type(v) ~= "string" or v == "" then return nil end
    return string.lower(v)
end

-- keys = { { key = "last", desc = true }, { key = "name" } }. Unknown values always sort last;
-- ties fall back to the name. className(token) gives class names for sorting by class.
function History.Sort(list, keys, className)
    table.sort(list, function(a, b)
        for _, k in ipairs(keys) do
            local va, vb = Value(a, k.key, className), Value(b, k.key, className)
            if va ~= vb then
                if va == nil then return false end
                if vb == nil then return true end
                if k.desc then return va > vb end
                return va < vb
            end
        end
        return Lower(a.name) < Lower(b.name)
    end)
    return list
end
