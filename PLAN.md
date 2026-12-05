Status (2026-12-05): phases 0-3 are built in 1.0.0-beta.1 (the self test, the history, the warning, the tooltip, KOS and notes).
Decided: name Nullgate's PvP Tracker; battlegrounds off by default with a setting; history shared by every character.

NULLGATE'S PVP TRACKER - FOREVER
Implementation plan and name options
====================================

NAME OPTIONS
------------
  Name                                      Slash      Notes
  Nullgate's PvP Tracker - Forever (pick)   /npvp      Says what it does; easy to find on CurseForge
  Nullgate's PvP - Forever                  /npvp      Shorter, but vaguer
  Nullgate's Who Attacked Me - Forever      /nwam      Pairs with Who Whispered Me
  Nullgate's Grudges - Forever              /ngrudge   More character, harder to find in a search
  Nullgate's Rivals - Forever               /nrivals   Same as above


WHAT IT DOES
------------

1. Remembers every hostile player you fight
   - The combat log names everyone who hits or debuffs you, and everyone you hit.
     The addon keeps only enemy players and ignores mobs, duels and your own side.
   - For each player it keeps:
       * class and race (known straight away)
       * level, guild and zone, whenever their character is seen in game
         (the same way Who Whispered Me fills them in)
       * when you first and last fought, and where
       * how often they hit you, and how often you hit them
       * kills either way, plus the ability that killed you
       * your own note on them, and a KOS mark
   - History is shared across all your characters and survives logouts.
     Old entries are trimmed after a time you choose in the settings.

2. A window to look them up (/npvp)
   - Works like the Who Whispered Me window: three tabs (Attacked me, I attacked,
     Kills), sortable columns, and filters (class, level, guild, KOS, search box).
   - Right-click a player to whisper, target, copy their name, mark them KOS,
     add a note or remove them.

3. A line in the tooltip
   - Hover any enemy player and the tooltip adds something like:
     "Attacked you 3 times, last 2 days ago. Killed you once. KOS."
     So you recognise someone without opening the window.

4. A warning when a hostile player targets you
   - The addon checks what each nearby enemy is targeting: enemy nameplates,
     your target, your focus and your mouseover.
   - When an enemy player targets you, it plays a sound and shows a warning in
     the middle of the screen with their name, class and level. Players marked
     KOS or with a grudge get a stronger warning.
   - It warns once per player, then waits (30 seconds by default). Sound, screen
     warning and chat line can each be turned on or off.


WHAT THE GAME LIMITS (said up front, and in the addon's description)
---------------------------------------------------------------------
- Only targeters it can see. The game only lets an addon check the targets of
  players it can see on screen. An enemy without a visible nameplate (too far
  away, or nameplates turned off) can't be detected. Neither can a stealthed
  rogue, until they open on you. A setting will turn enemy nameplates on for you.
- Hidden values. Forever can hide unit comparisons and names from addons, usually
  in combat or instances. Every check tests for this first and skips quietly,
  like the shared aura reader in the buff addons does.
- Combat log restrictions. The Forever reference marks the combat log as
  restricted in some situations, probably instanced PvP. Phase 0 tests where it works.


BUILD PHASES
------------
0. In-game check (/npvp check), run in world PvP and in a battleground. It tests:
     - whether the combat log gives names
     - whether enemy nameplate targets can be read
     - whether the game hides any of it
   The results decide what phases 2 and 3 can promise.

1. Core: recording from the combat log, saved history with trimming, the window
   and its tabs, settings in its own window and in Addon Config, all 10 languages,
   the shared report window, tests and the release workflow.

2. The targeting warning.

3. Tooltip line, notes and KOS.

4. Polish: the logo, the CurseForge description, and a dry-run release as
   1.0.0-beta.1. The website's report form needs a "pvp" slug, plus the
   CurseForge project and token as usual.


DECIDE BEFORE BUILDING
----------------------
1. The name.
2. Battlegrounds: track them too, or only world PvP?
   Suggestion: world PvP by default, battlegrounds behind a setting.
3. History: shared across all your characters (suggested), or kept separate
   for each character?
