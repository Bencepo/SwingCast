# Notes for Claude

SwingCast: extends the standard player cast bar for WoW Forever (Lua 5.1). Author and rights holder: Bencepo. All rights reserved, no open-source license.

## Layout

- `SwingCast.lua`: everything (cast bar additions, swing strip, options window, minimap button, events). `/swc` opens the options.
- `Icons/minimap.tga`: in-game icon from the Bencepo logo family. `media/logo.png`: logo for CurseForge, Wago and the website (not packaged).
- `Libs/`: LibStub, CallbackHandler, LibDataBroker, LibDBIcon, BencepoUI. The options window is its own frame (BencepoUI, like the other Bencepo addons; `opts.bugUrl` gives the "Report a bug" button).
- `Libs/BencepoUI` is shared by all Bencepo addons and must be the same file in each (canonical: minor 27, Dec 2026: sections (centred titles), banner, styles, sound picks, crest header, tiles, switches, compact header, texts never cut, dropdowns kept inside the window, skin helpers for own frames, UI:RoundButton, UI:ArtTex, UI:Coins, buttons with icons, centred compact header, UI:SkinAHTabs, UI:SkinCloseButton, labels and slider bars fit their section, sections centred (top to bottom, one-column ones also left to right), window look per addon (UI:Look, sec:WindowLook, UI:Paint: opacity and background live, accent after reload), opts.addon required, own reload prompt and colour picker in the look of UI:ShowLink (StaticPopupDialogs and ColorPickerFrame untouched), UI:PickColor for an addon's own colours (optional opacity slider), UI:AskReload(T, text), a background colour of the window look also colours panels and wells (minor 23: kept dark by luminance for contrast on a bright colour; settings windows keep the style colours completely; no background colour with WindowLook noOpacity; minor 24: no discs behind the round buttons, header bars in theme.head (dark on a bright colour), the background colour applies fully live, UI:OnLook(owner, fn) for colours an addon sets itself; minor 25: with a background colour the header is a gradient from near black into it, UI:HeaderShade; minor 26: UI:SkinCloseButton shows only the X, no ring; minor 27: the header shade lies above the window's backdrop, UI:EditMode(frame, o) places an addon's own screen frames in the game's Edit Mode: mover with the addon's name, drag, Snap to the grid and other frames, a panel with the frame's size; UI:Snap(frame) the same snapping after a drag of the addon's own move mode); art in Libs/BencepoUI/art: icons, shapes, Cinzel font under OFL; the radar card art (radar_face*, arc*, glow_sq, sweep, donut*) only in Bonanza, the one addon using it). LibStub loads only the highest minor, so two different copies with the same minor make the result depend on load order. Change it in one repo, bump the minor, copy it to the others.

## How it works

- Adds to Blizzard's cast bar instead of replacing it: spell icon, remaining cast time, latency zone.
- The swing strip runs on the `PLAYER_SWING` event (duration, Enum.PlayerSwingType; readable, no secret values). Fallback duration: `UnitAttackSpeed` / `UnitRangedDamage`, which include forms, haste and slows. `UNIT_ATTACK_SPEED` and `UPDATE_SHAPESHIFT_FORM` rescale the rest of a running swing. A strip shows only while its swing runs (plus 0.4 s grace); the off-hand strip only with a weapon in the off hand. It no longer reads Blizzard_SwingTimer (in Nov 2026 those frames never showed for Ben, option on or off); if that timer is on, its bars can still be hidden. Ben rejected a dimmed idle strip in combat: no strip without a running swing.
- The strip is tinted while an on-next-swing ability (Maul, Heroic Strike, Cleave, Raptor Strike) is queued.
- Some combat values arrive as secret values: pass them through, never compare or do math on them.
- Height, font, font size and colours are adjustable (Ben asked for this). Energy ticks are not needed: energy regenerates continuously in Forever.
- Moving is done in Edit Mode (hooked) or the unlock button.

## Rules

- Never close or hide the game's own panels from addon code (`HideUIPanel(SettingsPanel)` and the like, Ben, Dec 2026): it taints them. The SwingCast window (strata DIALOG) opens on top of the game's options instead.
- English only: UI texts, commands, descriptions. No translations, no `Notes-xxXX` in the .toc. Settings in a window of its own, not Blizzard's options.
- CI runs luacheck and LuaLS with the WoW API annotations; LuaLS must report zero diagnostics or the release stops.
- Release: new version heading at the top of `CHANGELOG.md`, push to `main`; the workflow uploads to CurseForge and Wago. Test in game first.
- Release rhythm (Ben, Nov 2026): at most one release per addon per week. Tested changes are collected under `## Unreleased` at the top of `CHANGELOG.md` (the workflow only releases a numbered heading, so pushes to `main` with `## Unreleased` release nothing); the weekly release renames it to the version. Exception: hotfixes for Lua errors or a broken core feature go out at once.
- Comments (Ben, Dec 2026): before each release read the comments on CurseForge (and Wago, if any) and take open requests and bug reports into the release. After the release, reply to everyone whose topic it covers (what changed, which version). Every reply is drafted first and posted only after Ben's go.
