# Nullgate's PvP Tracker - Forever

> **Status: beta** (1.0.0-beta.2). Not yet tested in the real client. See [CHANGELOG.md](CHANGELOG.md).

**Nullgate's PvP Tracker** is a PvP addon for **World of Warcraft: Forever**. It remembers every enemy player you fight (who attacked you, who you attacked, kills either way) and warns you when an enemy player targets you.

---

## How It Works

1. **The combat log** (`COMBAT_LOG_EVENT_UNFILTERED`, read with `C_CombatLog.GetCurrentEventInfo` or `CombatLogGetCurrentEventInfo`): every damage, miss, interrupt or debuff between you (or your pet) and a unit flagged as a hostile player is a hit. Hits less than 2 minutes apart are one fight. An overkill hit on you, or your death within 10 seconds of an enemy player's hit, is their kill; `PARTY_KILL` by you is yours. Players of your own faction (by race, from `GetPlayerInfoByGUID`) are skipped unless the setting is on: they only fight you in duels and arenas. Battlegrounds and arenas (`IsInInstance`) only with the setting.
2. **Players are keyed by GUID**, so names in different formats (combat log, nameplates) match. Level and guild come from units you see (target, focus, mouseover, nameplates).
3. **The warning**: on `UNIT_TARGET`, nameplate and target events, and twice a second, every enemy player on a nameplate, your target, focus and mouseover is checked with `UnitIsUnit(unit .. "target", "player")`. When `C_Secrets.ShouldUnitComparisonBeSecret` says the answer would be hidden, the unit is skipped; when `ShouldUnitIdentityBeSecret` hides the name, the warning has no name. One warning each time a player starts targeting you, then a cooldown (30 s by default).
4. **The tooltip** (`TooltipDataProcessor.AddTooltipPostCall`, or `OnTooltipSetUnit` on older clients) adds your history with that player.
5. History is one saved table for every character (`SavedVariables`); players not fought for 90 days are pruned unless marked KOS or noted.

Every outside value goes through `Safe.lua` first: Forever can return secret values that must not be compared.

## Code

| File | What it does |
| :--- | :--- |
| `Safe.lua` | Guards for Forever's secret values. |
| `Data.lua` | Classes, race factions, class names and colours. |
| `History.lua` | The history: fights, kills, KOS, notes, pruning, filters and sorting (no game calls; `tests/run.lua`). |
| `Combat.lua` | Reads the combat log into the history. |
| `Seen.lua` | Level, guild and race from units you can see. |
| `Alert.lua` | The warning when an enemy player targets you. |
| `Tooltip.lua` | The tooltip lines. |
| `UI.lua` | The window. |
| `Options.lua` | Settings (own window and Nullgate's Addon Config). |
| `Check.lua` | `/npvp check` and the shared bug report window. |
| `Core.lua` | Saved data, events and slash commands. |

## Tests

```
lua tests/run.lua      # history and combat log logic
lua tests/smoke.lua    # the whole addon with stand-in game calls
lua tests/locales.lua  # every string in all 10 languages
```

`.\package.ps1` runs the tests and builds `zips/NullgatesPvPTracker-Forever-<version>.zip`.

## Commands

`/npvp` (window), `/npvp options`, `/npvp check`. Also `/pvptracker`.
