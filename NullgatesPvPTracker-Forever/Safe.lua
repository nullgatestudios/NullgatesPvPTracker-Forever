-- Nullgate's PvP Tracker: guards for Forever's secret values. Combat log, unit and tooltip calls
-- can return secret values (usually in combat or instances); they must never be compared, joined
-- or used as table keys, so every outside value passes through here first.
local _, ns = ...

local Safe = {}
ns.Safe = Safe

-- issecretvalue is missing on older clients; missing means "not secret".
function Safe.IsSecret(value)
    if type(issecretvalue) ~= "function" then return false end
    return issecretvalue(value) and true or false
end

-- The value when it is a non-secret, non-empty string, else nil.
function Safe.Str(value)
    if type(value) ~= "string" or Safe.IsSecret(value) or value == "" then return nil end
    return value
end

-- The value when it is a non-secret number, else nil.
function Safe.Num(value)
    if type(value) ~= "number" or Safe.IsSecret(value) then return nil end
    return value
end

-- The value when it is a non-secret number above 0, else nil (UnitLevel says -1 or 0 when unknown).
function Safe.Level(value)
    local n = Safe.Num(value)
    return (n and n > 0) and n or nil
end

-- Calls fn(...) and returns true, false, or nil when the call fails or its answer is secret.
function Safe.Bool(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if not ok or Safe.IsSecret(value) then return nil end
    return value and true or false
end

-- Whether the game says a check would only give secret answers (C_Secrets.<predicate>(...)).
function Safe.Hidden(predicate, ...)
    local secrets = C_Secrets
    local fn = secrets and secrets[predicate]
    if type(fn) ~= "function" then return false end
    local ok, hidden = pcall(fn, ...)
    return ok and hidden == true
end

-- A player name without its realm ("Name-Realm" -> "Name" on the player's own realm).
function Safe.Name(value)
    local name = Safe.Str(value)
    if not name then return nil end
    if type(Ambiguate) == "function" then
        local ok, short = pcall(Ambiguate, name, "none")
        if ok and Safe.Str(short) then return short end
    end
    return name
end

-- A unit's full name. In Forever UnitName returns the first name and the surname separately;
-- the game's own NameUtil.FormatUnitNameForDisplay joins them (as chat and the combat log show them).
function Safe.UnitFullName(unit)
    local format = NameUtil and NameUtil.FormatUnitNameForDisplay
    if type(format) == "function" then
        local ok, full = pcall(format, unit)
        if ok and Safe.Str(full) then return Safe.Name(full) end
    end
    local ok, name = pcall(UnitName, unit)
    return ok and Safe.Name(name) or nil
end

-- A unit's GUID, or nil when it's hidden.
function Safe.UnitGUID(unit)
    if type(UnitGUID) ~= "function" then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    return ok and Safe.Str(guid) or nil
end
