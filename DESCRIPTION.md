**Nullgate's PvP Tracker** is a PvP addon for **World of Warcraft: Forever**. It's hard to remember who ganked you last week, or who you fought in the hills yesterday. This addon remembers every enemy player you fight, and warns you when an enemy player targets you.

> **Beta:** this is an early test version. If something doesn't work, run `/npvp check`, then send us the results with a short description.

---

## Features

- **Remembers every enemy player you fight**: who attacked you, who you attacked, who killed you and who you killed. It records their class and race, their level and guild when you see them, the zone, and when you last fought.
- **A warning when an enemy player targets you**: a message in the middle of your screen with their name, level and class, plus a sound. The warning is stronger for players marked **KOS** or who attacked or killed you before.
- **One window to look them up** (`/npvp`): tabs for **Everyone**, **Attacked you**, **You attacked** and **Kills**, sortable columns, and filters for class, level, KOS and a search box.
- **Kill on sight**: right-click any player (their portrait, nameplate or name in chat) and pick **Add to KOS**. A **skull** then shows over their nameplate and on your target frame whenever you see them, and you hear a warning sound when they show up.
- **A KOS target macro** (`/npvp macro`): each press targets the next KOS player nearby, so you can cycle through them. Also available as a key binding.
- **Notes**: right-click a player in the window to add a note, copy their name or remove them.
- **A line in the tooltip**: hover an enemy player you've fought and see how often they attacked you, how often you attacked them, kills either way and your note.
- **Shared by all your characters**: the history follows you to your alts. Players you haven't fought for 90 days are forgotten, unless they're marked KOS or have a note.
- **Settings** in its own window or inside Nullgate's Addon Config.

---

## How It Works

1. **Fight.** WoW: Forever doesn't let addons read the combat log, so the addon works fights out from what it can see. An enemy player **attacked you** when you take damage while they're targeting you. You **attacked them** when they're your target and take damage while you're attacking. A death within 10 seconds of an attack counts as a kill. Mobs, your own side and duels are ignored.
2. **See them.** Name, level, class and guild come from seeing a player: your target, mouseover or their nameplate.
3. **Get warned.** Twice a second the addon checks what nearby enemy players are targeting. If one has just targeted you, you're warned once, then not again about that player for 30 seconds (you can change this).

Battlegrounds and arenas aren't recorded or warned about by default, since everyone there is fighting you anyway. Both have a setting.

---

## Slash Commands

| Command | Action |
| :--- | :--- |
| `/npvp` or `/pvptracker` | Open or close the window. |
| `/npvp options` | Open the settings. |
| `/npvp macro` | Make the KOS target macro and put it on your cursor. |
| `/npvp check` | Test the addon in your game client and open a bug report to copy. |

Key bindings for **Open or close the window** and **Target the next KOS player nearby** are under Key Bindings > AddOns.

---

## Supported Languages

All 10 languages the game client runs in:

- English
- Deutsch (German)
- Español (Spanish)
- Français (French)
- Italiano (Italian)
- Português do Brasil (Brazilian Portuguese)
- Русский (Russian)
- 한국어 (Korean)
- 简体中文 (Simplified Chinese)
- 繁體中文 (Traditional Chinese)

Translations are machine-assisted. Corrections are welcome.

---

## Installation

1. Download the latest release.
2. Extract the `NullgatesPvPTracker-Forever` folder into the `Interface\AddOns` folder of your World of Warcraft: Forever installation.
3. Log in and type `/npvp`.

---

## Good to Know

- **Attackers you can't see may be missed.** Since the combat log is closed to addons, an attacker only counts while the addon can see them targeting you. Someone who hits you from out of sight, or a stealthed rogue's opener, may not be recorded.
- **The warning only sees enemies on your screen.** The game only lets addons check what an enemy is targeting when it shows that enemy to you: their nameplate, your target, focus or mouseover. Turn on enemy nameplates (there's a button in the settings) so the addon can see enemies around you. Enemies too far away, or stealthed, can't be detected.
- **The game can hide things.** WoW: Forever sometimes hides who an enemy is targeting, or their name, from addons. Then the addon doesn't guess: it skips that enemy, or warns without a name.
- **The KOS target macro targets only when you press it**, like a `/target` macro you'd write yourself. It cycles through the KOS players seen in the last minute. During combat the game doesn't let addons change it, so KOS players who show up then are added once the fight ends.
- **It only reads what the game gives addons.** It doesn't attack or do anything for you.
- Run `/npvp check` after a fight with enemies around you: it reports what your client lets the addon see.
