-- Nullgate's PvP Tracker: a line in the tooltip of enemy players you've fought ("Attacked you 3
-- times, last 2 d ago. Killed you once. KOS."), so you know them without opening the window.
local _, ns = ...

local L = ns.L
local Safe, History = ns.Safe, ns.History

local Tooltip = {}
ns.Tooltip = Tooltip

-- "now", "5 min", "3 h" or "2 d".
function ns.Ago(seconds)
    seconds = math.max(0, seconds or 0)
    if seconds < 60 then return L["now"] end
    if seconds < 3600 then return string.format(L["%d min"], math.floor(seconds / 60)) end
    if seconds < 86400 then return string.format(L["%d h"], math.floor(seconds / 3600)) end
    return string.format(L["%d d"], math.floor(seconds / 86400))
end

-- The tooltip lines for a player in the history: { { text, r, g, b }, ... }.
function Tooltip.Lines(p, now)
    local lines = {}
    if p.kos then lines[#lines + 1] = { L["Kill on sight"], 1, 0.15, 0.15 } end
    local parts = {}
    if p.attackedMe > 0 then parts[#parts + 1] = string.format(L["Attacked you: %d"], p.attackedMe) end
    if p.iAttacked > 0 then parts[#parts + 1] = string.format(L["You attacked: %d"], p.iAttacked) end
    if #parts > 0 then lines[#lines + 1] = { table.concat(parts, "  "), 1, 0.82, 0 } end
    parts = {}
    if p.killedMe > 0 then parts[#parts + 1] = string.format(L["Killed you: %d"], p.killedMe) end
    if p.iKilled > 0 then parts[#parts + 1] = string.format(L["You killed: %d"], p.iKilled) end
    if #parts > 0 then lines[#lines + 1] = { table.concat(parts, "  "), 1, 0.5, 0.25 } end
    lines[#lines + 1] = { string.format(L["Last fought: %s ago"], ns.Ago(now - (p.last or now))), 0.7, 0.7, 0.7 }
    if p.note then lines[#lines + 1] = { string.format(L["Note: %s"], p.note), 0.6, 0.8, 1 } end
    return lines
end

-- Adds the lines for the tooltip's unit, when that player is in the history.
local function Add(tooltip)
    if not (ns.db and ns.db.tooltip) or not tooltip or type(tooltip.GetUnit) ~= "function" then return end
    local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
    unit = ok and Safe.Str(unit) or nil
    if not unit then return end
    local guid = Safe.UnitGUID(unit)
    local p = guid and History.Get(guid)
    if not p then return end
    tooltip:AddLine("Nullgate's PvP Tracker", 0, 0.75, 1)
    for _, line in ipairs(Tooltip.Lines(p, time())) do tooltip:AddLine(line[1], line[2], line[3], line[4], true) end
    tooltip:Show()
end
Tooltip.Add = Add

-- Hooks the game tooltip: the newer tooltip processor when the client has it, else OnTooltipSetUnit.
function Tooltip.Hook()
    if Tooltip.hooked then return end
    local processor = TooltipDataProcessor
    local kinds = Enum and Enum.TooltipDataType
    if processor and processor.AddTooltipPostCall and kinds and kinds.Unit then
        processor.AddTooltipPostCall(kinds.Unit, function(tooltip) if tooltip == GameTooltip then Add(tooltip) end end)
        Tooltip.hooked = "processor"
    elseif GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", Add)
        Tooltip.hooked = "script"
    end
end
