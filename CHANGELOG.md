# Changelog - Nullgate's PvP Tracker (Forever)

All notable changes to **Nullgate's PvP Tracker - Forever** are documented below.

## [1.0.0-beta.7] - 2026-12-06

### Changed

- **The KOS target macro says when it finds nobody.** A press that targets no one tells you in chat: either no KOS player has been seen in the last minute, or which KOS players it tried.
- `/npvp check` now reports what the last press of the KOS target macro tried and what you were targeting after it, the KOS players on its list, and how often the game hid a player's identity.

## [1.0.0-beta.6] - 2026-12-06

### Fixed

- No more "Binding header NULLGATESPVPTRACKER was attempted to be loaded more than once" warning at login.

## [1.0.0-beta.5] - 2026-12-06

### New

- **A sound when a KOS player shows up.** When a player on your KOS list appears on a nameplate, as your target or under your mouse, you hear a warning sound and get a line in chat. You're warned again about the same player only after they've been out of sight for a minute. Turn it off with **Warn me when a player on my KOS list shows up** in the settings.
- **A KOS target macro.** Type `/npvp macro`, or click **Make a KOS target macro** in the settings, and the macro **NPvP KOS** lands on your cursor, ready for an action bar. Each press targets the next KOS player seen in the last minute, so pressing again cycles through them. There's also a key binding for it under Key Bindings > AddOns.

### Good to know

- The game doesn't let addons change what a macro targets during combat. KOS players who show up while you're in combat are added to the macro as soon as the fight ends. The ones seen before it still work.
- Each press picks the next KOS player who is in range. If they've just gone out of sight, the macro picks the one after them.

## [1.0.0-beta.4] - 2026-12-06

### New

- **Add to KOS from the game's right-click menus.** Right-click a player's portrait, nameplate, name in chat or entry in a list and pick **Add to KOS** (or **Remove from KOS**). Someone you've never fought is added to the list straight away.
- **A skull over KOS players.** When a player on your KOS list shows up, a skull appears over their nameplate, and on your target frame when you target them. Turn it off with **Show a skull over players on your KOS list** in the settings.

### Good to know

- The skull over nameplates needs enemy nameplates on. In some instances the game keeps nameplates from addons; then only the target frame shows the skull.

## [1.0.0-beta.3] - 2026-12-05

### Changed

- **Fights are worked out without the combat log.** WoW: Forever doesn't let addons read the combat log at all, and beta.2's attempt caused a "blocked" error. The addon now records:
  - **Attacked you**: you take damage while an enemy player is targeting you.
  - **You attacked**: your target is an enemy player, you're attacking (auto-attack on, or you just cast a spell) and your target takes damage.
  - **Killed you**: you die within 10 seconds of an enemy player's attack.
  - **You killed**: your target dies within 10 seconds of your attack.

### Fixed

- No more "AddOn tried to call the protected function" error at login.

### Good to know

- An attacker is only noticed while the addon can see them targeting you, so turn on enemy nameplates. Someone who attacks you while you can't see them (too far away, or stealthed until they open on you) may be missed.
- If a mob and an enemy player hit you at the same time, the hit is counted for the player.
- "You killed" means your target died soon after you attacked them, even if someone else landed the last blow. The ability that killed you can't be known any more.

## [1.0.0-beta.2] - 2026-12-05

### Fixed

- **Fights are recorded now.** WoW: Forever only lets addons listen to the combat log in a newer way, which beta.1 didn't use, so nothing was recorded. The addon now listens the way Forever expects.
- The **Last fought** column no longer runs into the **Zone** heading.

### Good to know

- `/npvp check` now says how the addon listens to the combat log.

## [1.0.0-beta.1] - 2026-12-05: First Beta

The first test version. Everything below is built and tested outside the game, but not yet in the real client, so please report anything that doesn't work.

### New

- **Remembers every enemy player you fight**: who attacked you, who you attacked, who killed you (and with what) and who you killed, with their class, race, level, guild, zone and when you last fought.
- **A warning when an enemy player targets you**: their name, level and class in the middle of your screen, with a sound. Stronger for players marked KOS or who attacked or killed you before. Once per player, then a 30-second wait (you can change this).
- **The window** (`/npvp`): tabs for Everyone, Attacked you, You attacked and Kills, sortable columns, and filters for class, level, KOS and a search box.
- **Kill on sight and notes**: right-click a player to mark them KOS, add a note, copy their name or remove them.
- **A line in the tooltip** of enemy players you've fought.
- **Shared by all your characters.** Players you haven't fought for 90 days are forgotten, unless they're marked KOS or have a note.
- **Settings** in their own window (`/npvp options`) or inside Nullgate's Addon Config, including a button that turns on enemy nameplates.
- `/npvp check`: tests what your client lets the addon see (the combat log, and who enemies are targeting), with a bug report window ready to copy.

### Good to know

- The warning only sees enemies the game shows you: their nameplate, your target, focus or mouseover. Turn on enemy nameplates so it can see the enemies around you.
- WoW: Forever can hide who an enemy is targeting, or their name, from addons. Then the addon skips that enemy, or warns without a name.
- Battlegrounds and arenas aren't recorded or warned about unless you turn that on. Duels and players of your own faction are ignored.
