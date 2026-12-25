# Changelog

## Unreleased

SwingCast 2.0: a new look for the cast bar, the swing strip and the settings window, strip presets, Edit Mode with snapping, colours and a window look of your own, and fixes for taint, the strip's place under the cast bar and the preview.

### New

- Settings reorganised: Size and Colours are now the two pages of one tab, Strip look, with the Preset on top of the Size page; the Minimap button moved to Look > General, the General tab is gone.
- Latency zone: uses world latency, which is what delays casts and swings, instead of the larger of home and world (#36). Home latency only when world latency is unknown.
- Settings in tabs (BencepoUI 33): Bars, Strip look and Look. A centred header with the logo next to the name, What's new, Report a bug and Website as round buttons, and Export and Import at the bottom. Sections inside a tab are always open; the window opens on the tab you used last; a tab taller than the screen scrolls.
- Report a bug (round bug button in the settings header): a window with the link for a new issue and a report to copy: version, game client, language, the errors this addon caught (with how often) and its last steps. "Clear errors" empties the list.
- When this addon causes a Lua error, a small message says so once per error and session (never in combat); a click opens the report.
- What's new: after an update, once per version, a window lists the changes of that version. Switch "Show after an update" in it; the round sparkle button in the settings header opens it any time.
- Share settings: Export gives your settings as one line of text, Import takes such a line and shows each change ("setting: now -> new") before anything is applied. Window positions, histories and records are not part of it.
- Shared toolkit updated to BencepoUI 35: the round buttons in the settings header (What's new, Report a bug, Website) keep at least 14 px from the logo; with a long name they move closer to the edge and get a little smaller instead of touching it, the close button takes the same size.
- Latency zone on the swing strip (CurseForge request): the end of the strip shows your latency, like the cast bar's zone, so you see how early you can start a cast before the swing. For hunters the ranged strip's zone also includes Auto Shot's wind-up: stop moving once the strip reaches it. Options > Swing strip > Latency zone or /swc swinglatency; on by default, in the latency zone colour.
- Swing strip latency zone: the shot's wind-up on the ranged strip now gets shorter with ranged haste (0.5 s at base speed, for example about 0.45 s with 10 % haste), and wands get it too. Thrown weapons show the latency only.
- Swing strip presets (Strip look > Size > Preset, /swc preset): Compact, Standard, Large and Detached set width, height, font size, seconds and attach in one go; fine-tune them afterwards. Standard is the defaults.
- Edit Mode: a click on the strip's mover opens its panel with the Preset choice above width and height. The panel and Strip look > Size > Preset always show the same preset ("Custom" when your values match none).
- Edit Mode (BencepoUI 27): the strip's mover now looks and works like the other Bencepo addons': with Snap on it snaps to Edit Mode's grid and to other frames, and a click on it opens a small panel with the strip width and height.
- Swing strip unlocked with /swc unlock: with Edit Mode's Snap on (Esc > Edit Mode), it now also snaps when you drag it outside Edit Mode: to the grid when it is switched on, the screen's edges and centre lines, and other frames.
- Appearance > window look: background colour (applies at once) and an accent colour of your own (applies after a reload), with Reset look.
- Short command /sc opens the addon (next to the long one).
- /swc menu (or /swc settings) opens the window.

### Look

- Shared toolkit updated to BencepoUI 29 (choices as dropdown rows in the Edit Mode panel, for SwingCast's strip presets later); no visible change here.
- Shared toolkit updated to BencepoUI 30 (a confirm dialog in the popup look, for ProfCD's questions later; Edit Mode panels can be redrawn by the addon); no visible change here.
- The cast bar and the swing strip in the new look: flat bars on a dark background with a thin frame and a soft light on top, the cast bar coloured by the kind of cast (cast, channel, not interruptible, interrupted), a thin frame around the spell icon. Appearance > Style "Blizzard (game look)" keeps the game's cast bar.
- New look of the settings window: the logo large at the top with the name in Cinzel, Report a bug, Ko-fi and the website as round buttons, the main actions as tiles with icons, sections with icons and switches instead of tick boxes.
- The options window is grouped in sections that open and close with a click on their heading, all closed at first; Move strip, Default position and Reset all stay on top. The window is only as tall as the open sections and remembers which ones you opened.
- Colours of the Bencepo logo family (warm black, SwingCast orange). Options > Appearance > Style: Logo, Slate (the old blue grey) or Graphite; applies after a reload.
- The logo in the game (header of the windows) is round now, without the dark square corners, so it fits every background colour.
- Colours (Options > Colours, /swc color): the toolkit's own colour picker in the look of the options window instead of the game's, opening below the colour bar; Cancel puts the old colour back. Shared settings window (BencepoUI 22): a background colour of your own under Appearance > window look now also colours the panels, darker than the frame so the texts stay readable, and the picker offers a light silver grey instead of a second blue.
- Shared settings window (BencepoUI 21): the colour boxes of the window look (background and accent colour) open a small colour picker in the addon's look, with 16 presets and a hex field, instead of the game's. The prompt to reload after a style or accent change is a small window in the same look.
- Settings window (BencepoUI 23): Appearance > window look no longer offers a background colour. The settings window is the addon's only window and keeps the style's own colours completely, frame lines included; a background colour saved before is dropped when the settings window opens. Accent colour and Reset look stay.
- Settings window (BencepoUI 24): the round buttons at the top (Report a bug, Ko-fi, More from Bencepo, Close) have no discs any more.
- Edit Mode panel (the strip width and height): it now uses your own accent colour from the window look, like the settings window.
- Section titles are centred; dropdowns stay inside the window (a long choice uses a smaller font) and show a chevron.
- Settings: the options of a section are centred from top to bottom; with one column also from left to right.
- Settings: switch labels and slider bars always stay inside their section (smaller font or a second line where needed).
- No text in the windows is cut off any more: buttons, tiles and dropdowns grow or wrap to fit their text.
- Colours: each colour is a bar with its name inside, so no name runs out of the window.
- Colours: the colour buttons stay inside their section.
- The Appearance note no longer touches the window edge.
- Shared settings window (BencepoUI 20): simpler and faster code, no visible change.
- Shared toolkit updated to BencepoUI 25 (the header gradient in the other Bencepo addons' windows); no visible change here.
- Shared toolkit updated to BencepoUI 26 (the auction house close button of VendorFloor and TransmogSweep without its ring); no visible change here.
- Shared toolkit updated to BencepoUI 28 (auction house helpers for VendorFloor and TransmogSweep: centred tab text, the auction house window movable by its header); no visible change here.
- Code tidied up for 2.0 (shorter, same behaviour); no visible change.

### Fixes

- The swing strip keeps its place after logging in (reported on CurseForge). Its own spot and its spot under the cast bar are now saved from the nearest screen point (centre, edge or corner), so a centred strip stays centred when the screen size or UI scale is different at login; they are applied once the game has placed its frames (Edit Mode layout) and again when the game moves the cast bar. /swc debug pos shows the saved position and where the strip is anchored.
- Fix (CurseForge report): after login the swing strip could sit below the screen centre (or at an old position of its own) instead of under the cast bar, until your first cast. The game places its cast bar only when it first shows; until then the strip now waits at its last spot under the cast bar and moves onto the cast bar with the first cast. The chat hint "the standard cast bar is hidden or replaced" no longer shows for that.
- Swing strip under the cast bar: it now starts below the cast bar's text box (the spell name) instead of 4 px under the bar, so Edit Mode's yellow Cast Bar box and the spell name no longer cover the top strip.
- Swing strip > "Attach to cast bar" off (or /swc attach): without a position of its own yet, the strip now stays where it is under the cast bar instead of jumping below the screen centre; a position you set before is still used. "Reset all" says in its tooltip that Appearance (style, accent colour) is kept.
- Fix: "Open" under Options > AddOns > SwingCast no longer closes the game's options; the SwingCast window opens on top of them. Closing them from the addon could taint the game's panels (blocked actions).
- Fix: the settings toolkit no longer taints the game's popups and Escape menu (blocked actions such as stopping a cast or opening the spellbook).
- Fix: the spell icon could vanish from a running cast when you switched "Spell icon" or "Icon inside the bar" or left Edit Mode during the cast, if the game hid that cast's times.
- Fix: the 8 s strip preview (right-click on the minimap button, /swc test) no longer stops at once when you close the settings window or lock the strip during it. Its chat line now says what it shows: every other swing in the queued colour.
- Fix: opening Edit Mode while the strip was unlocked with /swc unlock or "Move strip" showed the green unlock frame and its label under Edit Mode's mover, the two labels on top of each other. Edit Mode now takes over alone; afterwards the strip is locked, as before.
- The "Hide built-in swing bars" option (/swc hidenative) is gone: SwingCast no longer changes the game's own swing timer bars (writing to the game's frames risks taint). SwingCast does not need the game's "Swing Timer" option; if you switched it on, switch it off again (Esc > Options, search "Swing Timer"), or you see two swing timers.

## 1.1.6

- Code cleanup, no change in behaviour.

## 1.1.5

- Fix: "Default position" (and `/swc reset`) could put the swing strip in the top-left corner of the screen. The strip now only attaches to the cast bar while the cast bar actually has a place on the screen; otherwise it uses its own default spot below the screen centre.

## 1.1.4

- Fix: the swing strip did not show in combat. It no longer depends on Forever's built-in swing timer: it now runs on the game's own swing event, so the "Swing Timer" game option is no longer needed.
- The swing time follows your attack speed: Cat Form, Bear Form, haste buffs and slows are counted in, and a change mid-swing rescales the rest of the running swing.
- The off-hand strip only shows with a weapon in the off hand.
- Settings window: "More from Bencepo" button in the footer links to all Bencepo addons (BencepoUI 6).
- Code cleanup, no change in behaviour.

## 1.1.3

- Zero idle frame work: the swing driver sleeps whenever no swing bar or preview is active, and queued-ability tinting updates on `CURRENT_SPELL_CAST_CHANGED` instead of polling `IsCurrentSpell` 20 times per second.
- Fixed: `applySelection` no longer wipes the cast bar's Edit Mode selection box if anchors were not ready yet, and respects combat lockdown; queued-ability tinting now colours only the Main-Hand bar (not Off-Hand or Ranged); visible strips stack without empty gaps; toggling the latency zone updates an active cast immediately.
- Shared settings window updated to BencepoUI 5.

## 1.1.2

- The shared settings window (BencepoUI 4): the hint in its title row ("drag to move …") no longer runs into the title and version; it is shortened or left out when there is no room.

## 1.1.1

- The swing strip preview from the minimap button no longer ends the preview of the open settings window after 8 seconds.
- English only: the German description in the addon list is removed.
- The shared settings window (BencepoUI) is now one version for all Bencepo addons: every settings window looks and works the same, whichever addon loads first.

## 1.1.0

- The settings window now uses the same look as the other Bencepo addons. The font is picked from a list.

## 1.0.0

- New icon in the addon list and on the minimap button, part of the new Bencepo logo family.
- SwingCast is now 1.0: stable after the 0.x releases, nothing else changes.

## 0.5.4

- Fix: Lua error at login ("attempt to call a nil value", line 585) with other addons' frames loaded, for example the damage meter. The swing strip then stayed without its position. The search for swing bars under other names from 0.5.3 is removed again.

## 0.5.3

- Fix: the built-in swing timer showed up again next to SwingCast's strip. The game sets its bars visible again on its own (on a swing, after Edit Mode or a loading screen); SwingCast now keeps them hidden on every frame while "Hide built-in swing bars" is on.
- Swing bars the game adds under another name are picked up as well.

## 0.5.2

- "Report a bug" button in the window: shows the link to the bug reports, ready to copy with Ctrl+C.
- Fix: the spell icon disappears with the cast instead of staying while the cast bar fades out.
- Fix: `/swc reset` also puts the window back in its default place.
- Fix: `/swc lock` says so when the strip is already locked.
- Fix: extra spaces in commands (`/swc color  swing`) no longer break them.

## 0.5.1

- Spell icon inside the cast bar, at its left end and as high as the bar (new default), so it needs no room next to the bar. "Icon inside the bar" off puts it left of the bar as before.
- With the icon left of the bar, Edit Mode's box around the cast bar includes the icon's room, and Edit Mode shows a placeholder icon, so you see where it lands while placing the bar.

## 0.5.0

- Own options window instead of a page in the game's options: drag it anywhere, it stays open while you play and every change shows live. `/swc`, the minimap button or the addon menu open it; the game's options only point to it. While it is open the swing strip shows a preview.
- Move the swing strip: in the game's Edit Mode it shows up as a blue frame you can drag, like the game's own frames. Or "Move strip" in the window (`/swc unlock`), right-click to lock. Width for the free position, "Default position" puts it back under the cast bar.
- Fix: when another addon hides or replaces the standard cast bar, the swing strip no longer ends up in the top left corner. It switches to its own position and tells you once in chat.
- New commands: `/swc unlock`, `/swc lock`, `/swc width <60-600>`, `/swc attach`, `/swc position reset`. `/swc help` lists all.

## 0.4.4

- Brighter icon that stays readable on the round minimap button.

## 0.4.3

- New icon: a blazing weapon swing above a cast bar, for the minimap button and the addon list.

## 0.4.2

- With the swing strip switched off, SwingCast no longer does any work each frame.

## 0.4.1

- The cast time label is only redrawn when the shown value changes, not every frame.
- Code check with LuaLS and the WoW API annotations runs with every change; removed fallbacks for old clients.

## 0.4.0

- First stable release. No functional changes since 0.3.2.
- README and project description now lead with the options window; chat commands moved to an advanced section.

## 0.3.2-alpha

- Own minimap and addon list icon.

## 0.3.1-alpha

- Now also released on Wago.

## 0.3.0-alpha

- Font: choose the font of the cast time and the swing seconds (the fonts every client has) and its size, in the options window or with `/swc font <7-20>`.
- Colours: swing strip, queued swing, Cleave and latency zone each get a "Choose" button in the options window that opens the game's colour picker, plus a reset button. Also `/swc color swing|queued|cleave|latency|reset`.

## 0.2.0-alpha

- Minimap button: left-click opens the options, right-click shows the swing strip preview. `/swc minimap` hides or shows it.
- Entry in the game's addon menu next to the minimap, with the same clicks.
- Options window under Options > AddOns > SwingCast with every setting, including the strip height.
- `/swc options` opens the options window.
- Fixed: `/swc swingText` and `/swc hideNative` did nothing because the command is read in lower case.

## 0.1.1-alpha

- Swing strip copies the built-in timer's values and seconds label as they are. Forever hands the attack speed to addons as a secret value that cannot be calculated with.
- If the strip fails, it switches itself off and the built-in swing timer is shown again.

## 0.1.0-alpha

- Spell icon, remaining cast time and latency zone on the standard player cast bar.
- Swing strip under the cast bar, mirrored from Forever's built-in swing timer (main hand, off hand and ranged where present).
- Strip turns orange while Maul, Heroic Strike or Raptor Strike is queued, blue for Cleave.
- `/swc` settings, `/swc test` preview.
- Released on CurseForge (project 1800255).
