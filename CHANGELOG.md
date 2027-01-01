# Changelog

## 0.6.0-latest.1

### Expose Armor
- New page: while your Expose Armor is on an enemy, it shows on the nameplate and target frame, with a faster pulse during the last 5 seconds
- Three styles to choose from: the yellow selection frame of your target pulses silver, light hatching over the health bar, or a silver health bar

### Chest finder (beta)
- After you open a lockpicking chest in the world, an arrow and a small window lead you to the next chest in the zone; visited spots return after 15 minutes
- Over 500 known chest locations are included; map pins are coloured by their lockpicking level against your skill
- Chests above your skill can be skipped; when the zone is empty, the window names the next zone with chests that still give skill points
- "Zone »" button leads to the next zone with yellow or orange chests
- Action bar icon opens and closes the window

### Fixed
- The spell lock after a successful Kick now also shows on the nameplate, not only on the target frame

## 0.5.14-latest.2

### Combo points
- Full combo points light up in their own colour, adjustable (default white-yellow)

### Stealth
- Stealth cooldown shown as a clock sweep on the player portrait, behind the frame border

### Fixed
- The spell lock after a successful Kick was not always shown, especially for interrupted channelled spells
- Lockboxes in your bags could not be picked by right-click, and casting Pick Lock from its icon picked the box up instead

## 0.5.10-latest.1

### Weapons
- A sharpening stone or weightstone that is about to run out also comes to the front and pulses white when no poison is applied

### Fixed
- The smoke was missing in the Stealth portrait preview on the options page

## 0.5.8-latest.1

### Weapons
- Applied sharpening stone or weightstone shows a glowing white border with a sparkle in the stone view
- When the stone runs out before the poison, the button switches to the stone on its own and pulses white; left-click then applies the stone
- Green warning in the middle of the screen when combat starts without poison on a weapon (option, on by default)

### Fixed
- The line with your own lockpicking skill never appeared in map pin, chest and lockbox tooltips

## 0.5.3-latest.1

### Pick Pocket
- Right-click a locked box in your bags to cast Pick Lock on it (option, on by default)
- Tooltips with a lockpicking level (map pins, world chests, Pick Lock, lockboxes) also show your own lockpicking skill

### Fixed
- Remaining time of sharpening stones and weightstones was missing in the stone view (Shift), also while a poison is applied on top

## 0.4.0-latest.2

### General
- Help texts: new switch "Help texts" on the overview (on by default) shows short grey explanations below options

### Stealth
- Left-click on the player portrait toggles Stealth (option)
- Portrait while stealthed: smoke over the portrait (under the frame border), the Vanish icon, or both; portrait desaturated (option)
- Eight smoke styles from the game files, size and strength adjustable per style
- Own key to enter Stealth (default Shift + mouse button 3), shown in plain text; conflicts with existing bindings are reported, never overwritten
- Screen edge vignette while stealthed: colour, intensity and width adjustable, fades in and out smoothly
- Preview for the portrait functions on the options page

### Fixed
- Turning on the portrait click caused a Lua error (protected frame anchored to a texture)
- Clicking the portrait did not toggle Stealth with "cast on key down"

## 0.3.0-latest.2

First release. Lists what Imbue can do; all alpha and beta steps up to 0.2.36 are folded in.

### General
- Loads for rogues only; other classes get no options, commands or minimap entries, saved data is kept
- German and English, following the client language
- Options as sub-pages under IMBUE in Blizzard's settings: Overview, Combo points, Crowd control, Weapons, Pick Pocket, Stealth, Profiles
- Overview with module cards (on/off, settings button), debug switch and chat commands
- Live previews on the option pages with Blizzard-style player and target frames sized like your real frames (also ReFrame, ElvUI and similar); the combo points and crowd control pages also drive your real frames while open
- Profiles via AceDB
- Minimap icon, addon compartment entry and LibDataBroker launcher
- Chat command `/imbue` with `debug`, `diag`, `flashtest`, `coords` and `help`

### Weapons
- Two buttons in action bar style, main hand and off hand, sized like your action bar buttons
- Left-click applies the chosen poison, always the highest rank in your bags usable at your level
- Shift-left-click applies the fitting sharpening stone or weightstone; holding Shift shows the stone view
- Right-click opens the poison choice, opening towards free screen space
- Applied poison shown with poison border, remaining time and charges; dimmed without supply
- Running-low warning: pulsing green glow, screen message and/or chat message; threshold from 0:05 to 15:00
- Alt-drag moves both buttons; lock, size, spacing, hide in combat and reset in the options
- Poisons rank bar in the professions window in poison green

### Combo points
- Combo points on the target's nameplate in retail rogue artwork, glow and pulse at maximum
- Scale and vertical offset with snap points and presets, drag in the preview
- Optional combo point bar below your player frame (also addon player frames), all sockets or earned points only, size and distance

### Crowd control
- Bar below the nameplate health bar for your stuns, incapacitates, fears, silences, roots and slows, with effect icon and remaining time
- Colour per effect type; effects of other players in grey
- Nameplate health bar takes the effect colour while it is shown (option)
- Target frame: effect on the power bar, portrait replaced by the effect icon with cooldown swipe of your spell and remaining time
- Kidney Shot duration follows spent combo points; a successful Kick shows the 5 s lockout as silence
- Action bar flash when your crowd control spell is ready again, portrait ring flash while the effect runs; per spell on/off and test button
- Quest enemies: nameplate health bar tinted orange while untagged or tagged by you or your group

### Pick Pocket and Lockpicking
- Counts attempts, successes, empty pockets and detections, gold, items with vendor value and junkboxes
- Yield per enemy and zone, gold per hour in stealth
- Periods Today, Character and Account (with per-character list); every theft stored with date and time
- Own page in the professions window: tiles, chart, scrollable history, Today/Character/Account tabs
- Lockpicking statistics with skill bar, filter Pick Pocket / Lockpicking / both
- Movable statistics window (detailed or compact, optionally only in stealth) and chat lines
- Chests on minimap and world map: world chests that dropped a lockbox or that you picked are remembered by object ID, shared by all characters
- Chest map pins show the required Lockpicking skill (known values or estimated from the tooltip), coloured by your skill; built-in chest locations are greyed until you loot them yourself
- GatherMate2 lockpicking chests shown as unconfirmed pins; only one addon shows them at a time
- Button on the world map to show or hide the chests

### Stealth
- Turns on self highlight (outline by default, style selectable) and optionally the silhouette while stealthed, restores your settings afterwards (off by default)
