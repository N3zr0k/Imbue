# Changelog

## 0.2.14-alpha.1
- Imbue only loads for rogues; other classes get no options, commands or minimap entries, saved data is kept
- Stealth page has its own icon in the options list
- Pick pocket options page no longer shows the statistics block (time period, tables); values stay in the stats window and the professions window, reset buttons get their own block

## 0.2.12-alpha.1
- Poisons rank bar in the professions window uses the fishing bar art tinted poison green instead of the plain blue default

## 0.2.11-alpha.1
- New Stealth module (off by default): turns on self highlight (outline by default, style selectable) and optionally the silhouette while stealthed, restores your settings afterwards; an already enabled self highlight is left as it is

## 0.2.9-alpha.1
- Remaining time belongs to the view: poison view shows the poison's time, stone view (Shift) the stone's time
- New running-low glow: soft green light, brightest at the frame and fading inwards, inner area glows, smooth pulse (like the clock glow in Can't Play Forever)

## 0.2.6-alpha.1
- While the poison choice is open, clicking a weapon button only closes it; applying works again once it is closed

## 0.2.5-alpha.1
- Default spacing of the weapon buttons matches your action bar; button to return to it

## 0.2.4-alpha.1
- Weapons preview shows all stages as an animation: no poison, poison in bags, applied (time running, warning), expired
- Adjustable spacing between the two weapon buttons
- While a poison is applied, the button shows its charges on the weapon in green instead of the supply in your bags

## 0.2.3-alpha.1
- Weapon buttons and poison choice are built from Blizzard's ActionButtonTemplate (same frame, icon mask, pressed and hover art as the action bar); the poison border replaces the button frame

## 0.2.2-alpha.1
- Weapon buttons now match the size of your action bar buttons; the size option scales from there

## 0.2.0-alpha.1
- Weapon buttons: main hand and off hand in action button style, apply the chosen poison with left-click
- Shift-left-click applies the fitting sharpening stone or weightstone from your bags
- Right-click opens the poison choice, opening towards free screen space
- Active poison shown with poison border, remaining time in the centre, supply count at the bottom right; dimmed without supply
- Warning when running low: pulsing frame, screen message and/or chat message (options)
- Alt-drag moves both buttons; position can be locked, size and reset in the options

## 0.1.103-alpha.1
- Removed: pulsing name on quest enemy corpses

## 0.1.102-alpha.1
- Quest enemy colour only when untagged or tagged by you or your group
- Lootable corpse of a quest enemy: its name pulses in the quest colour (if the client shows corpse nameplates)

## 0.1.101-alpha.1
- Quest enemies: nameplate health bar tinted (orange by default) while the enemy belongs to an active quest; crowd control colour takes priority (option)

## 0.1.100-alpha.1
- Nameplate health bar itself takes the crowd control bar's colour while an effect is shown; original colour (e.g. quest orange) returns afterwards (option, on by default)

## 0.1.99-alpha.1
- Fix: opening the Pick Pocket page in combat no longer triggers ADDON_ACTION_BLOCKED; in combat the page covers Blizzard's page and hides it after combat

## 0.1.98-alpha.1
- Today chart: lines snap to whole screen pixels and are exactly one pixel thick, so flat parts (e.g. Lockpicking) look as thin as the rest; lines sit 1 px above the bottom grid line
- Today chart: every source gets the same thin line with gradient below, also without yield (dots only is gone)
- Successes / attempts tile: mouseover shows the split by Pick Pocket and Lockpicking
- Lockpicking bar tinted silver-blue like the Thieves' Tools icon
- Filter button at a fixed position next to the Lockpicking bar, label 2 px higher (measured in game)

## 0.1.97-alpha.1
- Pick Pocket: "Session" becomes "Today" (calendar day from midnight); values are kept across /reload and logout and start again at midnight

## 0.1.96-alpha.1
- Fix: pick pocket on an already robbed target no longer counts as an attempt
- Targets without pockets no longer count as an attempt
- "Detected" only when the robbed mob attacks you; late detection (up to 10 s) turns "empty" into "detected"
- Robbed mobs are remembered for 15 minutes, also across /reload
- Pick pocket via @mouseover/@focus macros uses the actual spell target
- Charts: a source without any yield (e.g. Lockpicking without loot) is drawn as dots only in the session chart and as a short stub on days with attempts

## 0.1.95-alpha.1
- Fix: Lua error when opening the Pick Pocket page (template check was defined after the scrolling list used it)
- Crowd control: the target frame duration bar always shows the effect icon in the middle, also when the portrait shows it

## 0.1.94-alpha.1
- Chart: hovering a point shows its values (time, target, loot, gold, running total) and highlights the matching history rows like a selected recipe, tinted in the chart colour
- Day bars: hovering highlights that day's history rows
- History and per-character list scroll (Blizzard scroll list with scroll bar) instead of running out of the frame; a hovered point scrolls its rows into view
- Account view: hovering a day bar highlights the characters with entries on that day
- German: "Konto" renamed to "Account"

## 0.1.93-alpha.1
- Fix: Lua error in the session chart when opening the profession page (gradient fill helper was defined after its use)

## 0.1.92-alpha.1
- Session chart: thinner line, a dot for every attempt and a gradient fill below the line

## 0.1.91-alpha.1
- Profession page: filter dropdown sits at the height of the Lockpicking bar

## 0.1.90-alpha.1
- Code clean-up: Pick Pocket display split into separate files (shared building blocks, statistics window, options widgets, profession page, minimap icon); shared helpers (Safe, IsRogue, SpellName, Hex) moved to Util.lua instead of one copy per module; leftovers of the removed Imbue window and unused texts removed
- Lockpicking bar shows its text ("Lockpicking 0/100")
- New Lockpicking statistics: Pick Lock casts count as attempts (unlocked or interrupted), loot from opened lockboxes and picked chests counts as yield
- Profession page: filter dropdown at the top right (Pick Pocket, Lockpicking, multi-select)
- Both sources selected: narrower bars side by side per day, one line per source in the session chart, gold and item tiles show the split by source, history shows the source icon
- Only Lockpicking selected: title "Lockpicking", Thieves' Tools as portrait and its own background image

## 0.1.89-alpha.1
- Pick Pocket profession page: Lockpicking skill bar at the top like the rank bar of the other professions (Blizzard's rank bar template, Engineering fill art for now)

## 0.1.88-alpha.1
- The separate Imbue window is removed; left-click on the minimap icon, the addon compartment and the statistics window opens the Pick Pocket page in the profession frame (click again closes it)
- Pick Pocket profession page keeps its title and portrait when Blizzard refreshes the profession in the background
- Session chart: first and last time label are aligned to the chart edges and no longer stick out of the frame
- Pick Pocket tiles in the Imbue window and profession tab all take the height of the tallest tile, so the extra line (e.g. junkboxes) stays inside

## 0.1.87-alpha.1
- Pick Pocket profession tab follows ATT's "profession tab" option: directly below the ATT tab when ATT shows it, otherwise attached directly to Blizzard's tabs
- Pick Pocket profession tab is now its own page like Blizzard's pages: the recipe/overview page is hidden while it is shown, the title reads "Pick Pocket" and the portrait shows the tab icon; selecting a profession or the overview brings Blizzard's page back
- Pick Pocket background picture about 20 % smaller, in the bottom right corner, with a narrow soft edge on the left and top

## 0.1.86-alpha.1
- Pick Pocket profession tab behaves like the other tabs: a click selects it, selecting a profession or the overview deselects it
- Pick Pocket profession tab: placed directly after the last Blizzard tab (one slot further when ATT is loaded) instead of searching for other tabs by position
- Pick Pocket profession tab: view is raised one frame strata above the profession frame so the overview rank bars no longer show through
- Pick Pocket background picture fills the whole area again (as in 0.1.84)

## 0.1.85-alpha.1
- Pick Pocket profession tab: leaves one tab slot free for ATT when ATT is loaded (the tab covered the ATT tab)
- Pick Pocket profession tab: view now lies above the profession overview rank bars
- Chart legend uses colour swatches instead of a glyph the game font lacks; no y-axis labels without gold
- Pick Pocket background picture: half size in the bottom right corner, faded out to the left

## 0.1.84-alpha.1
- Pick Pocket: own background picture (thief's hideout) behind the content of the Imbue window and the profession frame tab, stretched to fill like Blizzard's recipe page; panels more transparent
- Pick Pocket tab on the profession frame: appended below the existing side tabs (also those of other addons such as ATT), shows tiles, chart and history like the Imbue window, time period tabs at the bottom

## 0.1.83-alpha.1
- Pick Pocket options: statistics window block in three columns: checkboxes stacked, sliders stacked, preview on the right
- Imbue window rebuilt like Blizzard's profession frame: portrait frame with title and close button, module tabs on the right side, time period tabs at the bottom
- Imbue window: chart between tiles and history; session shows cumulative gold with detected attempts and breaks, character and account show the last 14 days as gold + vendor value bars with tooltip
- Pick Pocket: each history entry also stores the vendor value of the stolen items (junkboxes excluded)

## 0.1.82-alpha.1
- Pick Pocket options: General and Chat options stacked, statistics window options two per row
- Pick Pocket options: live preview of the statistics window (size, border, opacity, compact)
- Pick Pocket statistics redesigned: time period as dropdown with hint, two lists (attempts, yield) with full labels, one wide breakdown table with tabs Enemies/Zone/Loot and share-of-yield bars, clearly labelled buttons

## 0.1.81-alpha.1
- Overview: a disabled module card is greyed out completely (title, text, icon, border and button)
- Overview: the module checkbox has no "Enabled" label any more (tooltip only)
- Imbue appears in the addon compartment at the minimap: tooltip with version and mouse controls, logo left of the tooltip; left-click Imbue window, right-click options

## 0.1.80-alpha.1
- Pick Pocket: with the statistics window off or compact, the minimap tooltip and the compact window tooltip show the full session values
- Pick Pocket: every pick pocket is stored permanently with date and time (history no longer cleared at login or session reset); history shows date and time
- Pick Pocket options reorganised: General and Chat side by side, all statistics window options in one block (checkboxes in one row, size and opacity side by side), eight tiles in one row, reset buttons below the statistics

## 0.1.79-alpha.1
- Minimap icon: black round background behind the poison icon
- Pick Pocket: statistics window background opacity slider and option to hide the border

## 0.1.78-alpha.1
- Pick Pocket: the Imbue window remembers its position like the statistics window; positions are stored per profile
- Pick Pocket: money is shown with gold, silver and copper coin icons instead of letters
- Pick Pocket: the success rate bar at the bottom of the statistics window is removed

## 0.1.77-alpha.1
- Pick Pocket: "detected" is recognised by entering combat right after the attempt; the combat log is no longer used

## 0.1.76-alpha.1
- Pick Pocket statistics (new module): attempts, successes, empty pockets, detections, gold, items with vendor value and junkboxes, yield per enemy and zone, gold per hour in stealth; per session, character and account
- Pick Pocket: options page with tiles and loot/enemy/zone tables, reset buttons for session, character and everything
- Pick Pocket: movable statistics window (detailed or compact, optionally only while stealthed) and a chat line after each pick pocket
- Minimap icon opens the new Imbue window (session history, tabs session/character/account with per-character list); LibDataBroker launcher for broker bars

## 0.1.75-alpha.1
- Crowd control: a successful Kick shows the 5 second spell lockout as a silence effect on the target (nameplate and target frame). Success is detected from the target's UNIT_SPELLCAST_INTERRUPTED right before or after your Kick, since the lockout is no readable aura
- Crowd control: the Kick lockout display ends as soon as the target starts casting again (cast, channel or instant spell)
- Options: the silence colour no longer says "(talent)" for Kick

## 0.1.74-alpha.1
- Unit frame previews: the 0.1.73 changes (runtime textures transparent, standard fill for runtime bar textures) are reverted; the preview draws like 0.1.72 again

## 0.1.73-alpha.1
- Unit frame previews: bars whose texture is a runtime texture (negative file id, e.g. ReFrame) are filled with the standard bar texture and colour instead of staying black
- Unit frame previews: copied runtime textures (colour textures such as ReFrame bar backgrounds and borders) are drawn fully transparent (areas) or as a grey border line (thin strips) instead of opaque black, so the effect bar shows through like in the game

## 0.1.72-alpha.1
- Crowd control preview: the effect bar sits one layer behind the power bar frame, like in the game, so the frame border is in front of it; repeating border pieces on top is no longer needed
- Debug mode: the preview logs where it found health bar, power bar and portrait of the copied target frame

## 0.1.71-alpha.1
- Crowd control preview: the effect icon in the portrait is its own round-masked texture inside the portrait ring

## 0.1.70-alpha.1
- Crowd control preview: layered like the game: the copied frame keeps free frame levels between its layers, the effect bar sits right above the power bar and below the frame border, the cooldown swipe right above the portrait and below the portrait ring
- Unit frame previews: invented bar fills are drawn above bar backgrounds that addons put on a higher layer (e.g. ReFrame), so health and power are no longer black
- Remembered target frame is recorded again once (new format)

## 0.1.69-alpha.1
- Crowd control preview: only real border pieces are drawn in front of the effect bar; the cooldown swipe sits slightly inset in the portrait so its ring stays visible

## 0.1.68-alpha.1
- Author is now N3zr0k (TOC, overview, license)
- Overview: header laid out like BugLab: logo without frame, IMBUE title in bold, the addon description below it instead of the tagline; the separate description line is gone; long chat command help no longer overlaps the next line
- Page titles of all option pages: IMBUE in capitals, white with a green U, instead of the gold "Imbue"
- Addon icon is the WoW poison icon again (atlas icons_64x64_poison) in the lists, page titles and overview; the own drop image is removed

## 0.1.67-alpha.1
- Overview: header, cards and panels use the Blizzard menu frame and background; IMBUE title in a plain Arial-like font; on/off as a Blizzard check box "Enabled" with label; gold headings and labels like the other pages; red Blizzard settings buttons; version and author as gold label with white value; descriptions wrap instead of being cut off

## 0.1.66-alpha.1
- New overview page in Imbue colours (mockup "Übersicht neu"): header with logo, IMBUE and tagline, version and author; modules as cards with icon, status (on, off, coming soon), short description, an on/off switch and a settings button; General (debug switch) and chat commands as two panels

## 0.1.65-alpha.1
- Addon name in Imbue colours (IMBUE light, only the U poison green) with the new drop icon (Media/Icon.tga) in the addon list and the options list
- Options list: small icons in front of the sub pages
- Crowd control preview: the effect bar, cooldown swipe and effect icon now sit behind the frame border of the copied target frame, as in the game

## 0.1.64-alpha.1
- Unit frame previews: texts inside health and power bars (values, "Dead") are no longer copied, the preview fills the bars itself
- Dead targets are no longer remembered as the look of your target frame
- Crowd control preview: portrait and effect icon are round, matching the round cooldown swipe
- Crowd control preview: remaining time sits centered on the portrait, with the same font and size as the real display
- Addon icon now also shows in the addon list and the options list (embedded in the name, since this client ignores the TOC icon field)

## 0.1.63-alpha.1
- Combo points on the nameplate: new defaults scale 75 % and vertical offset -8
- Addon icon: the poison icon (atlas icons_64x64_poison) in the addon list
- Fixed Lua error "Target-of-target unit tokens are not allowed" from combat events for units like targettarget

## 0.1.62-alpha.1
- Unit frame previews remember how your frames look (ImbueDB, also addon frames like ReFrame or ElvUI); without a target the crowd control preview now draws your last seen target frame instead of a generic one
- Target frame look is recorded in the background on each target change out of combat (at most every 5 seconds)
- Crowd control preview: the portrait now shows the effect icon with cooldown swipe and remaining time also on clients without SetPortraitToTexture

## 0.1.61-alpha.1
- Preview: the player frame now shows full health and a full power bar
- Vertical offset slider: snap points are no longer drawn as marks, the slider only snaps

## 0.1.60-alpha.1
- All sliders in Imbue's options now use Blizzard's own settings slider (thin bar, arrow buttons, value on the right); snap points stay as gold marks

## 0.1.59-alpha.1
- Combo points page: both option columns now start at the same height and always have the same length
- Preview frame on all pages uses the same border and background as the option blocks of the Blizzard menu
- Shorter labels for the offset buttons (Bar, Name, Default) so they are no longer cut off

## 0.1.58-alpha.1
- New reusable helper Imbue.UnitFramePreview: copies a unit frame (Blizzard or addon) into a preview and fills it with invented values (health, power, portrait)
- Crowd control preview: the target frame now uses the same helper, so its health and mana bars are filled and the portrait is drawn instead of staying empty

## 0.1.57-alpha.1
- Combo points page: one shared preview frame above both columns (player frame left, nameplate right)
- Combo points preview: the player frame now shows invented values (filled health and power bar, your portrait)
- Fixed the combo point animation on the player frame preview not playing with "All sockets always"
- Option texts no longer mention Retail; shorter button labels (Below bar, Above name, Default, 100 %)

## 0.1.56-alpha.1
- Combo points page rebuilt after the mockup: two columns, player frame preview above its options on the left, nameplate preview above its options on the right
- Combo points page: live hint, explanation toggle, buttons 0–5 and pause/play to hold a point count in the preview and on the real frames
- Combo points page: options of a switched-off display are hidden instead of greyed out, with a short note
- Nameplate: buttons for the snap points (-15, 30), default (35) and scale presets (65 %, 100 %)
- Nameplate preview: drag the combo points up or down to set the vertical offset (snaps at -15 and 30)
- Player frame: new size (50–150 %) and distance (-30 to 30 px) settings with a reset to the Retail values
- Player frame: the position choice is now a single switch "Show on player frame"

## 0.1.55-alpha.1
- Fixed Blizzard's combo points still showing on the target frame while combo points are set to the player frame

## 0.1.54-alpha.1
- Combo points on the player frame: new option to show all sockets always (like Retail) or only the points you have earned

## 0.1.53-alpha.1
- Combo points: nameplate display and frame display are now separate options; "Combo points on frame" switches between Blizzard's target frame and your own player frame (Retail style), the nameplate keeps its own switch
- Preview shows player frame and nameplate side by side when both are on

## 0.1.52-alpha.1
- Fixed combo points on the player frame not showing at all: the Retail-style player frame keeps its health bar four levels deep and was rejected by the frame search; Blizzard's own player and target frames are now always accepted when visible

## 0.1.51-alpha.1
- Live preview on the real game frames while an options page is open: the combo points page fills your real combo points (player frame or target nameplate), the crowd control page shows the sample effect on your current target's nameplate, target frame and portrait (any target, also friendly)
- Live preview stops when the page is closed or changed

## 0.1.50-alpha.1
- Fixed combo points on the player frame showing in the top right corner instead of below the player frame
- Player and target frame search only takes frames you can really see (not transparent, on screen, with a health bar); Blizzard's own frame wins when it is visible
- Debug line shows which player frame the combo points use

## 0.1.49-alpha.1
- Combo points: new option to show them below your own player frame like the Retail combo point bar (original size, always visible); player frames of addons like ElvUI are found too
- Combo points on the player frame hide Blizzard's combo points on the target frame
- Combo points: vertical offset slider has snap points at -15 and 30 (gold marks, the slider snaps there)
- Preview target frame is a copy of your real target frame, also when an addon (ReFrame, ElvUI, EllesmereUI …) restyles or replaces it; the copy stays after the target is gone
- Preview shows the copied player frame with combo points when that option is chosen

## 0.1.48-alpha.1
- Preview nameplate is rebuilt from Blizzard's own nameplate layout values (NamePlateSetupOptions): same bar texture, border, name position, level and size as in the game for every nameplate style and size, with invented values (72 % health, sample name and level)
- Preview nameplate no longer needs a visible nameplate in the world
- Only reads Blizzard's values and runs no Blizzard nameplate code, so no taint and no secret values
- Copy of a visible nameplate and estimate stay as fallbacks

## 0.1.47-alpha.1
- Preview nameplate is now a full copy of a visible in-game nameplate: every visible texture and text of the nameplate (bar, border, level box, icons, name) at its real position and size
- Copy only reads the real nameplate, nothing is changed there
- Debug lines for the preview (nameplate copied or estimated, crowd control and combo point cycles)

## 0.1.46-alpha.1
- Fixed Lua error from the preview nameplate (secret health values in Blizzard's TextStatusBar); the preview copies the look of a visible nameplate again instead of building a real Blizzard nameplate

## 0.1.45-alpha.1
- Preview shows a real Blizzard nameplate, built the way Blizzard's own nameplate settings preview builds it (same template, mixins and enemy options), so every in-game nameplate style and changes by other addons show up
- Own unit frame instead of Blizzard's frame pool, so no taint reaches real nameplates
- Crowd control bar in the preview pushes the preview nameplate's own auras down, as in the game
- Target frame sits in the middle of the preview, nameplate and action button centred in the space left and right
- Copied or estimated nameplate stays as fallback when the Blizzard nameplate cannot be built

## 0.1.44-alpha.1
- Options pages are now sub-entries under Imbue in the Blizzard settings list (like other addons); Imbue itself shows the overview
- Preview nameplate copies the look of a real in-game nameplate (border, background, bar texture, name font), so it follows any nameplate option chosen in the game
- Without a visible nameplate the preview estimates size from the game settings and shows a hint to press V
- Preview places nameplate, target frame and action button side by side without overlap

## 0.1.43-alpha.1
- Options use a sidebar with pages: Overview, Combo points, Crowd control, Weapons, Profiles
- Live preview with real frames on top of the Combo points, Crowd control and Weapons pages
- Preview nameplate follows the game's nameplate settings (Larger Nameplates, scale) or a visible nameplate
- Test flash also flashes the preview button and portrait ring
- Crowd control colours list only rogue effects, with their spells
- Turned-off spell icons show red text; not learned spells are half transparent with dark text
- Overview lists modules with status, debug and chat commands
- New Weapons page to pick a poison per hand (apply buttons come later)

## 0.1.42-alpha.1
- Spells not learned yet: grey icon, red name, tooltip "Not learned yet"

## 0.1.41-alpha.1
- Per-spell flash options show the spell icons: normal = on, grey = off, red with grey text = not learned

## 0.1.40-alpha.1
- Options button to test the flash (action bar and portrait ring)

## 0.1.39-alpha.1
- Flash can be turned on or off per rogue crowd control spell (Cheap Shot, Kidney Shot, Gouge, Sap, Blind)

## 0.1.38-alpha.1
- Options to turn the action bar flash and the portrait flash on or off

## 0.1.37-alpha.1
- Action bar flash fires whenever your crowd control spell is ready again (cooldown over, enough energy), independent of the effect
- Portrait ring still flashes only when the spell is ready while the effect is running

## 0.1.36-alpha.1
- New command /imbue flashtest to test the action bar flash
- Debug output for cooldown end and action bar flash

## 0.1.35-alpha.1
- Action bar flash uses the game's spell alert (proc) animation, with the green frame as fallback

## 0.1.34-alpha.1
- The spell's action bar button flashes green together with the portrait ring

## 0.1.33-alpha.1
- Portrait ring flashes green once when the spell is ready again (off cooldown and enough energy) while the effect is still running

## 0.1.32-alpha.1
- Portrait clock wipe shows the remaining cooldown of your crowd control spell instead of the effect duration

## 0.1.31-alpha.1
- Fix: Gouge display ended right away again; hits in the first second after Gouge (its own damage, poison procs) are ignored

## 0.1.30-alpha.1
- Fix: Gouge's own damage no longer ends its crowd control display

## 0.1.29-alpha.1
- Round clock wipe on the target frame portrait for the remaining crowd control duration

## 0.1.28-alpha.1
- Fix: crowd control bar now covers the target frame power bar of enemies with mana or energy

## 0.1.27-alpha.1
- Fix: target frame portrait is now swapped directly to the effect icon and restored afterwards

## 0.1.26-alpha.1
- Fix: target frame portrait icon was drawn below the portrait

## 0.1.25-alpha.1
- Fix: target frame portrait also shows hidden crowd control effects, with a fallback icon
- Fix: remaining time on the portrait also for hidden durations

## 0.1.24-alpha.1
- Nameplate crowd control bar sits below the health bar and uses the game's resource bar graphics
- Nameplate buffs/debuffs below the health bar move down while the bar is shown
- Kidney Shot duration follows the combo points spent
- Fix: missed auto attacks no longer cancel a tracked stun
- Fix: combo points and crowd control hidden on dead targets

## 0.1.23-alpha.1
- Incapacitate now uses blue by default, like stun

## 0.1.22-alpha.1
- Fix: crowd control bar and portrait icon on the target frame drew over the frame border

## 0.1.21-alpha.1
- Larger remaining time on the target frame portrait
- Fix: crowd control bar on the target frame stayed hidden when the power bar was hidden

## 0.1.20-alpha.1
- Target frame portrait shows the crowd control icon with the remaining time
- New option to turn the portrait icon off

## 0.1.19-alpha.1
- Crowd control display on the target frame uses the power bar at full height

## 0.1.18-alpha.1
- Crowd control bar sits at the bottom edge of the health bar; icon as tall as the health bar

## 0.1.17-alpha.1
- Crowd control bar is half the health bar height, centered, and opaque by default

## 0.1.16-alpha.1
- Crowd control bar closes from both edges to the middle (as in Dotty); icon never taller than the bar

## 0.1.15-alpha.1
- Crowd control detection taken from Dotty: readable auras, own casts with duration from the spell description, break on damage
- Only own effects use their type color; effects of others are gray (configurable)
- Hidden crowd control of others shown via the client's duration object

## 0.1.14-alpha.1
- Crowd control timer also on the target frame health bar (toggle)
- Debug mode logs target debuffs with their crowd control category

## 0.1.13-alpha.1
- New crowd control colors (stun blue, fear purple, silence orange, root and slow yellow)
- New crowd control type: slows (own spell list)

## 0.1.12-alpha.1
- Crowd control timer on nameplates: transparent bar over the health bar with the effect icon, colors per type configurable
- Embedded DRList-1.0 for crowd control categories

## 0.1.11-alpha.1
- Combo point offset measured from the health bar center (default 35 px)

## 0.1.10-alpha.1
- Combo points default to 65% scale; vertical offset range -100 to 100

## 0.1.9-alpha.1
- Combo points sit 10 px above the nameplate name; offset is now in screen pixels regardless of scale

## 0.1.8-alpha.1
- Combo points default to 50% scale

## 0.1.7-alpha.1
- Combo points use the retail rogue combo point artwork when the client has it (classic artwork as fallback)
- Combo points sit below the nameplate health bar; new points fade in; glow pulses at max points

## 0.1.6-alpha.1
- Combo points use original target frame sizes and shine texture; no longer scale with nameplate distance
- Size option replaced by scale (100% = original)

## 0.1.5-alpha.1
- Combo points glow and pulse at maximum points

## 0.1.4-alpha.1
- Combo points use the original Blizzard target frame graphic

## 0.1.3-alpha.1
- Combo points drawn as circles (own textures) instead of squares

## 0.1.2-alpha.1
- TOC interface version set to 16001 (WoW Forever client)

## 0.1.1-alpha.1
- Rogue combo points shown above the target's nameplate (toggle, size, offset)
- `/imbue diag` reports nameplate and combo point APIs and events

## 0.1.0-alpha.1
- Initial scaffold: TOC, embedded Ace3 (r1403) and LibDataBroker-1.1
- German and English localization with client language detection
- Options page with Overview, General and Profiles tabs
- Slash command `/imbue` with `debug`, `diag` and `help`
