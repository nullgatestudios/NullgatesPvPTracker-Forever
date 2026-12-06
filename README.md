# Nullgate's PvP Tracker - Forever

> **Status: beta** (1.0.0-beta.5). Not yet tested in the real client. See [CHANGELOG.md](CHANGELOG.md).

**Nullgate's PvP Tracker** is a PvP addon for **World of Warcraft: Forever**. It remembers every enemy player you fight (who attacked you, who you attacked, kills either way) and warns you when an enemy player targets you.

---

## How It Works

1. **No combat log.** Forever keeps the combat log from addons (`COMBAT_LOG_EVENT_UNFILTERED` is a callback event, and `RegisterEventCallback` for it is forbidden). Fights are worked out instead (`Combat.lua`): `UNIT_COMBAT` on the player while enemy players are seen targeting you (the warning's scan) = they attacked you; `UNIT_COMBAT` on your target (an enemy player) while you're auto-attacking (`PLAYER_ENTER_COMBAT`, `START_AUTOREPEAT_SPELL`) or within 3 s of your cast (`UNIT_SPELLCAST_SUCCEEDED`) = you attacked them. `PLAYER_DEAD` within 10 s of an enemy's attack is their kill; your target dying (`UNIT_HEALTH`, `UNIT_FLAGS`) within 10 s of your attack is yours. Hits less than 2 minutes apart are one fight. Players of your own faction (`UnitFactionGroup`) are skipped unless the setting is on. Battlegrounds and arenas (`IsInInstance`) only with the setting.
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
| `Combat.lua` | Works out fights and kills from damage, targets and your attacks. |
| `Seen.lua` | Level, guild and race from units you can see. |
| `Alert.lua` | The warning when an enemy player targets you. |
| `Marks.lua` | Add to KOS in the game's right-click menus (`Menu.ModifyMenu`), the skull on KOS players' nameplates and the target frame, the sound when one shows up, and the KOS target button (a secure button whose snippet cycles `/targetexact` through the KOS players seen in the last minute) and its macro. |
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

`/npvp` (window), `/npvp options`, `/npvp macro`, `/npvp check`. Also `/pvptracker`.
