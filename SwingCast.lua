-- SwingCast
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- Adds to the standard player cast bar instead of replacing it:
--   * spell icon inside the bar (or left of it)
--   * remaining cast time on the bar
--   * latency zone at the end of the bar (red: what the server still needs)
--   * the swing timer as a thin strip right under the bar, with a latency zone at its end
--     (Auto Shot and wands: plus the shot's wind-up on the ranged strip)
-- The swing strip runs on the game's PLAYER_SWING event: Forever reports each of your
-- swings (main hand, off hand, ranged) with its duration and without secrecy, so the
-- strip needs neither the combat log nor the built-in swing timer. Game versions without that
-- event (Mists, TBC Anniversary, Classic Era) use the combat log (SwingLog.lua). It is tinted while an
-- on-next-swing ability (Maul, Heroic Strike, Cleave, Raptor Strike) is queued.
-- The game's own "Swing Timer" option is not needed (players switch it off to avoid two timers).
--
-- /swc  opens the options window (/swc help lists the settings).

local ADDON, ns = ...
local L = ns.L
local pairs, ipairs, type, tonumber = pairs, ipairs, type, tonumber
local floor, max, min, huge = math.floor, math.max, math.min, math.huge
local format = string.format
local GetTime = GetTime
local WHITE = "Interface\\Buttons\\WHITE8x8"
local SWING_NOT_FOUND = L["swing strip not ready yet, try again in a moment."]

local function clampInt(v, lo, hi)
	return min(max(floor(v), lo), hi)
end

local DEFAULTS = {
	icon = true,       -- spell icon on the cast bar
	iconInside = true, -- icon inside the bar; off: left of it (needs room there)
	time = true,       -- remaining cast time on the cast bar
	latency = true,    -- latency zone at the end of the cast bar
	swing = true,      -- swing strip under the cast bar
	swingText = true,  -- seconds to the next swing on the strip
	swingLatency = true, -- latency zone at the end of the swing strip (#34)
	height = 6,        -- height of a swing strip in pixels
	showMinimap = true, -- minimap button
	font = "FRIZQT",    -- font of the cast time and the swing seconds
	fontSize = 10,      -- size of the cast time; the swing seconds are 2 smaller
	attach = true,      -- swing strip under the cast bar; off: its own, movable position
	width = 200,        -- width of the swing strip at its own position
}
local WIDTH_MIN, WIDTH_MAX = 60, 600
-- Wind-up of Auto Shot and wand shots at the weapon's base speed: the shot fires this long after
-- the ranged strip's zone starts, and moving in it delays the shot. Ranged haste shortens it
-- (0.5 / haste multiplier; Ben, #34, from the Forever hunter wiki and Blizzard's beta post).
local SHOT_WINDUP = 0.5

-- Ready-made looks of the swing strip (Ben, #13): each sets these keys, the player can fine-tune
-- afterwards. Standard is the defaults; Detached also puts the strip on its own spot below the
-- screen centre (db.pos nil).
local PRESET_KEYS = { "width", "height", "fontSize", "swingText", "attach" }
local PRESETS = {
	{ key = "compact", label = L["Compact"], width = 200, height = 3, fontSize = 10, swingText = false, attach = true },
	{ key = "standard", label = L["Standard"], width = DEFAULTS.width, height = DEFAULTS.height,
		fontSize = DEFAULTS.fontSize, swingText = DEFAULTS.swingText, attach = DEFAULTS.attach },
	{ key = "large", label = L["Large"], width = 260, height = 12, fontSize = 14, swingText = true, attach = true },
	{ key = "detached", label = L["Detached"], width = 300, height = 8, fontSize = 12, swingText = true, attach = false },
}
local PRESET_ITEMS = {} -- { key, label } for the dropdowns (options window, Edit Mode panel)
for _, p in ipairs(PRESETS) do PRESET_ITEMS[#PRESET_ITEMS + 1] = { p.key, p.label } end
local PRESET_TIP = L["Ready-made strip looks: Compact (thin, no seconds), Standard (the defaults), Large (taller, bigger font), Detached (own spot below the screen centre, wider). Sets width, height, font size, seconds and attach; fine-tune them afterwards."]

-- Colours as { r, g, b }, kept in db.colors and changed in the options window.
local DEFAULT_COLORS = {
	swing = { 0.85, 0.85, 0.85 },   -- swing strip
	queued = { 1.00, 0.55, 0.10 },  -- Maul, Heroic Strike, Raptor Strike queued
	cleave = { 0.25, 0.60, 1.00 },  -- Cleave queued
	latency = { 1.00, 0.10, 0.10 }, -- latency zone on the cast bar and the swing strip
}
local COLOR_LABELS = {
	{ "swing", L["Swing strip colour"], L["Colour of the swing strip."] },
	{ "queued", L["Queued swing colour"], L["Colour while Maul, Heroic Strike or Raptor Strike is queued."] },
	{ "cleave", L["Cleave colour"], L["Colour while Cleave is queued (warriors)."] },
	{ "latency", L["Latency zone colour"], L["Colour of the latency zone at the end of the cast bar and the swing strip."] },
}

-- Fonts that ship with every game client.
local FONTS = {
	{ key = "FRIZQT", label = L["Friz Quadrata (game default)"], path = "Fonts\\FRIZQT__.TTF" },
	{ key = "ARIALN", label = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
	{ key = "MORPHEUS", label = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
	{ key = "SKURRI", label = "Skurri", path = "Fonts\\SKURRI.TTF" },
}

-- A full strip stays this long after its swing is due, so it does not flicker while
-- the next swing's event is on its way, and hides when auto attack stops.
local SWING_GRACE = 0.4

-- All ranks: an old action button can still hold a low rank, and IsCurrentSpell
-- only reports the exact rank that was queued. First match decides the colour.
local QUEUE = {
	DRUID = { -- Maul
		{ ids = { 6807, 6808, 6809, 8972, 9745, 9880, 9881 }, color = "queued" },
	},
	WARRIOR = { -- Heroic Strike, Cleave
		{ ids = { 78, 284, 285, 1608, 11564, 11565, 11566, 11567, 25286 }, color = "queued" },
		{ ids = { 845, 7369, 11608, 11609, 20569 }, color = "cleave" },
	},
	HUNTER = { -- Raptor Strike
		{ ids = { 2973, 14260, 14261, 14262, 14263, 14264, 14265, 14266 }, color = "queued" },
	},
}

local IsCurrentSpell = (C_Spell and C_Spell.IsCurrentSpell) or IsCurrentSpell
local logRules -- SwingLog.Rules where the swings come from the combat log; nil on Forever
local issecret = issecretvalue or function() return false end
local _, playerClass = UnitClass("player")
local queueList = QUEUE[playerClass]

local db
local castBar -- the standard player cast bar
local applyLook -- font and colours, defined with the swing strips
local applyIcon -- icon size and place, defined with the cast bar
local syncDriver -- defined with the swing driver

local function P(msg) print("|cff7fbf3fSwingCast:|r " .. msg) end

local function color(key)
	local c = db and db.colors and db.colors[key] or DEFAULT_COLORS[key]
	return c[1], c[2], c[3]
end

local function fontPath()
	for _, f in ipairs(FONTS) do
		if f.key == db.font then return f.path end
	end
	return FONTS[1].path
end

---------------------------------------------------------------- logo look
-- The cast bar and the swing strips in the look of the Bencepo menus: flat bar, dark well, thin line,
-- a soft light on top. Appearance "Blizzard (game look)" keeps the game's own art.
local Look = { accent = { 1.00, 0.55, 0.10, 1 }, hidden = setmetatable({}, { __mode = "k" }) }

function Look.on()
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	return UI and UI.Theme and db and db.style ~= "blizzard" and UI or nil
end

-- Keeps a texture of the game's cast bar invisible, also when the game shows it again.
function Look.hide(tex)
	if not tex or Look.hidden[tex] then return end
	Look.hidden[tex] = true -- kept here, not on the game's texture
	tex:SetAlpha(0)
	hooksecurefunc(tex, "SetAlpha", function(self, a) if a and a > 0 then self:SetAlpha(0) end end)
end

-- A dark backing and a thin frame for a status bar; with UI (logo look) also the light on top.
function Look.frame(bar, bg, bgAlpha, line, lineAlpha, UI)
	local back = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
	back:SetAllPoints()
	back:SetColorTexture(bg[1], bg[2], bg[3], bgAlpha)
	local edge = CreateFrame("Frame", nil, bar, "BackdropTemplate")
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
	edge:SetBackdropBorderColor(line[1], line[2], line[3], lineAlpha)
	if UI then UI:Gloss(bar) end
end

-- The player cast bar: flat fill coloured by the kind of cast, the game's frame art hidden.
function Look.castBar(bar, iconTex)
	local UI = Look.on()
	if not UI then return end
	local T = UI:Theme(Look.accent, db.style, UI:Look(db))
	local colors = {
		standard = T.accent, empowered = T.accent,
		channel = { 0.373, 0.780, 0.471 },
		uninterruptable = { T.muted[1], T.muted[2], T.muted[3] },
		interrupted = { 0.86, 0.25, 0.20 },
	}
	for _, k in ipairs({ "Border", "BorderShield", "TextBorder", "Flash", "Background" }) do Look.hide(bar[k]) end
	Look.frame(bar, T.well, 0.85, T.line, 1, UI)
	local function paint()
		bar:SetStatusBarTexture(UI.BAR)
		local c = colors[bar.barType or "standard"] or T.accent
		bar:SetStatusBarColor(c[1], c[2], c[3], 1)
	end
	paint()
	bar:HookScript("OnEvent", paint)
	bar:HookScript("OnShow", paint)
	if bar.Text and bar.Text.SetTextColor then bar.Text:SetTextColor(T.text[1], T.text[2], T.text[3]) end
	-- the spell icon gets the same thin frame and shows with it
	local ring = UI:SkinIcon(iconTex, bar, T)
	local function follow() ring:SetShown(iconTex:IsShown()) end
	hooksecurefunc(iconTex, "Show", follow)
	hooksecurefunc(iconTex, "Hide", follow)
	hooksecurefunc(iconTex, "SetShown", follow)
	follow()
end

---------------------------------------------------------------- cast bar
local icon, timeText, lagTex
local castEnd
local shownTenths

local function castInfo()
	local name, _, tex, startMS, endMS = UnitCastingInfo("player")
	if name then return tex, startMS, endMS, false end
	name, _, tex, startMS, endMS = UnitChannelInfo("player")
	if name then return tex, startMS, endMS, true end
end

local editModeOpen = false
local lagChannel

-- The player's latency in seconds: world latency, which is what delays casts and swings (#36);
-- home latency only when world is unknown. 0 if unknown or secret.
local function latencySeconds()
	local _, _, home, world = GetNetStats()
	if issecret(home) or issecret(world) then return 0 end
	if type(world) == "number" and world > 0 then return world / 1000 end
	if type(home) == "number" and home > 0 then return home / 1000 end
	return 0
end

local function castRefresh()
	local tex, startMS, endMS, channel = castInfo()
	if not tex then
		castEnd = nil
		shownTenths = nil
		if timeText then timeText:SetText("") end
		lagTex:Hide()
		-- the icon goes with the cast; Edit Mode keeps its placeholder
		if editModeOpen then icon:SetTexture(134400) else icon:Hide() end
		return
	end
	local hasTimes = startMS ~= nil and endMS ~= nil and not (issecret(startMS) or issecret(endMS))
	castEnd = hasTimes and (endMS / 1000) or nil

	icon:SetTexture(tex)
	icon:SetShown(db.icon)

	local dur = hasTimes and ((endMS - startMS) / 1000) or 0
	local lag = latencySeconds()
	if db.latency and dur > 0 and lag > 0 then
		local w = castBar:GetWidth() * min(lag / dur, 1)
		if lagChannel ~= channel then
			lagTex:ClearAllPoints()
			if channel then
				lagTex:SetPoint("TOPLEFT", castBar, "TOPLEFT")
				lagTex:SetPoint("BOTTOMLEFT", castBar, "BOTTOMLEFT")
			else
				lagTex:SetPoint("TOPRIGHT", castBar, "TOPRIGHT")
				lagTex:SetPoint("BOTTOMRIGHT", castBar, "BOTTOMRIGHT")
			end
			lagChannel = channel
		end
		lagTex:SetWidth(max(w, 1))
		lagTex:Show()
	else
		lagTex:Hide()
	end
end

-- Runs every frame while the cast bar is shown: only touch the label when the shown
-- tenth of a second changes.
local function castOnUpdate()
	local tenths
	if db.time and castEnd then
		local left = castEnd - GetTime()
		if left > 0 then tenths = floor(left * 10 + 0.5) end
	end
	if tenths == shownTenths then return end
	shownTenths = tenths
	timeText:SetText(tenths and format("%.1f", tenths / 10) or "")
end

-- Edit Mode's box around the cast bar: widened to the left while the icon sits
-- outside the bar, so the room the icon needs is visible while placing the bar.
local selPoints
local pendingSelection = false
local function applySelection()
	local sel = castBar and castBar.Selection
	if not sel then return end
	if InCombatLockdown() then
		pendingSelection = true
		return
	end
	pendingSelection = false
	if not selPoints then
		local pts = {}
		for i = 1, sel:GetNumPoints() do pts[i] = { sel:GetPoint(i) } end
		if #pts == 0 then return end
		selPoints = pts
	end
	local extra = 0
	if db.icon and not db.iconInside then extra = icon:GetWidth() + 5 end
	sel:ClearAllPoints()
	for _, pt in ipairs(selPoints) do
		local x = pt[4] or 0
		if pt[1]:find("LEFT") then x = x - extra end
		sel:SetPoint(pt[1], pt[2], pt[3], x, pt[5] or 0)
	end
end

applyIcon = function()
	if not icon then return end
	local h = max(castBar:GetHeight(), 10)
	icon:ClearAllPoints()
	if db.iconInside then
		icon:SetSize(h, h)
		icon:SetPoint("LEFT", castBar, "LEFT", 0, 0)
	else
		icon:SetSize(h + 6, h + 6)
		icon:SetPoint("RIGHT", castBar, "LEFT", -5, 0)
	end
	-- in Edit Mode the bar shows without a cast: show a placeholder icon there.
	-- Asks the game, not castEnd: castEnd stays nil while a cast's times are secret.
	local tex = castInfo()
	local casting = issecret(tex) or tex ~= nil
	if editModeOpen and not casting then
		icon:SetTexture(134400)
		icon:SetShown(db.icon)
	elseif not casting then
		icon:Hide()
	else
		icon:SetShown(db.icon)
	end
	applySelection()
end

local CAST_EVENTS = {
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_STOP",
	"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_START",
	"UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP",
}

local function setupCastBar()
	castBar = PlayerCastingBarFrame or CastingBarFrame
	if not castBar then
		P(L["standard cast bar not found, cast bar parts are off."])
		return
	end

	icon = castBar:CreateTexture(nil, "OVERLAY", nil, 7)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	icon:Hide()
	applyIcon()

	timeText = castBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	timeText:SetPoint("RIGHT", castBar, "RIGHT", -4, 0)
	timeText:SetJustifyH("RIGHT")

	lagTex = castBar:CreateTexture(nil, "ARTWORK", nil, 7)
	local r, g, b = color("latency")
	lagTex:SetColorTexture(r, g, b, 0.45)
	lagTex:Hide()

	castBar:HookScript("OnUpdate", castOnUpdate)
	pcall(Look.castBar, castBar, icon)
	applyLook()

	local ev = CreateFrame("Frame")
	for _, e in ipairs(CAST_EVENTS) do
		ev:RegisterUnitEvent(e, "player")
	end
	ev:RegisterEvent("PLAYER_REGEN_ENABLED")
	ev:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_REGEN_ENABLED" then
			if pendingSelection then applySelection() end
			return
		end
		if event == "UNIT_SPELLCAST_FAILED" and (UnitCastingInfo("player") or UnitChannelInfo("player")) then
			return
		end
		castRefresh()
	end)
end

---------------------------------------------------------------- swing strips
-- { bar, text, spark, isMainHand, visible,
--   swingStart, swingDur, swingEnd, swingSpeed }
local strips = {}

-- Current swing speed of a hand (1 main, 2 off, 3 ranged). The game already counts
-- in Cat Form, Bear Form, haste buffs and slows; nil when that hand has no weapon.
-- Off hand counts only with a weapon in it: a shield or held-in-off-hand item never swings.
local offHandWeapon
local function hasOffHandWeapon()
	if offHandWeapon == nil then
		local id = GetInventoryItemID("player", 17)
		local classID = id and select(6, C_Item.GetItemInfoInstant(id))
		offHandWeapon = classID == 2 -- Enum.ItemClass.Weapon
	end
	return offHandWeapon
end

local function speedFor(i)
	local v
	if i == 2 and not hasOffHandWeapon() then return nil end
	if i == 3 then
		v = UnitRangedDamage("player")
	else
		local mh, oh = UnitAttackSpeed("player")
		v = (i == 2) and oh or mh
	end
	if issecret(v) or type(v) ~= "number" or v <= 0 then return nil end
	return v
end

-- The ranged weapon (slot 18): does its shot have a wind-up, and its base speed from the
-- tooltip ("Speed 2.80"). Cached until the ranged slot changes; a tooltip that has not loaded
-- yet is asked again next time.
local WINDUP_SUBCLASS = { [2] = "HUNTER", [3] = "HUNTER", [18] = "HUNTER", [19] = true } -- bow, gun, crossbow; wand
local rangedWindup, rangedBase -- nil: not looked up yet; false: none
local function rangedWeapon()
	if rangedWindup == nil then
		local id = GetInventoryItemID("player", 18)
		local sub = id and select(7, C_Item.GetItemInfoInstant(id))
		local need = sub and WINDUP_SUBCLASS[sub]
		rangedWindup = need == true or (need ~= nil and need == playerClass)
	end
	if rangedWindup and not rangedBase and C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
		local data = C_TooltipInfo.GetInventoryItem("player", 18)
		local label = _G["SPEED"] -- "Speed" in the client's language
		if type(label) ~= "string" then label = "Speed" end
		for _, line in ipairs(data and data.lines or {}) do
			local t = line.rightText
			if type(t) == "string" and not issecret(t) then
				-- "Speed 2.80" on the right of the damage line; other languages: a number with
				-- two decimals there
				local at = t:find(label, 1, true)
				local n = at and t:match("(%d+[%.,]%d+)", at) or t:match("(%d+[%.,]%d%d)%s*$")
				n = n and tonumber((n:gsub(",", ".")))
				if n and n > 0 then rangedBase = n end
			end
		end
	end
	return rangedWindup, rangedBase
end

-- The wind-up of the next ranged shot in seconds (0: none): SHOT_WINDUP scaled by ranged haste,
-- the ratio of the current speed (UnitRangedDamage, hasted) to the weapon's base speed.
local function shotWindup(speed)
	if logRules and not logRules.windup then return 0 end
	local windup, base = rangedWeapon()
	if not windup then return 0 end
	if issecret(speed) or type(speed) ~= "number" or speed <= 0 or not base then return SHOT_WINDUP end
	return min(max(SHOT_WINDUP * speed / base, 0.05), 1)
end
local tint = "swing"
local testUntil
local testEnd -- end of the 8 s preview (startTest); outlives the window's preview

local function queuedColor()
	if not queueList then return "swing" end
	for i = 1, #queueList do
		local ids = queueList[i].ids
		-- by name: the highest rank you know, also one this list does not have (combat log versions)
		local name = queueList[i].name
		if name and IsCurrentSpell(name) then return queueList[i].color end
		for j = 1, #ids do
			if IsCurrentSpell(ids[j]) then return queueList[i].color end
		end
	end
	return "swing"
end

local function applyBarColors()
	local sr, sg, sb = color("swing")
	local tr, tg, tb = color(tint)
	for i = 1, #strips do
		local s = strips[i]
		-- Queued abilities (Maul, Heroic Strike, Cleave, Raptor Strike) only affect the Main-Hand swing.
		if s.isMainHand or testUntil then
			s.bar:SetStatusBarColor(tr, tg, tb)
		else
			s.bar:SetStatusBarColor(sr, sg, sb)
		end
	end
end

local function refreshTint(newTint)
	if newTint ~= tint then
		tint = newTint
		applyBarColors()
	end
end

-- The strip's own position: a frame the player can drag, used when the strip is not
-- attached to the cast bar or the cast bar cannot carry it (see castBarUsable).
-- It is shown and draggable while unlocked (/swc unlock, options window) and while the
-- game's Edit Mode is open.
local mover = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
mover:SetMovable(true)
mover:SetClampedToScreen(true)
mover:SetFrameStrata("HIGH")
mover:EnableMouse(false)
mover:RegisterForDrag("LeftButton")
mover:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
local moverLabel = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
moverLabel:SetPoint("BOTTOM", mover, "TOP", 0, 4)
local unlocked -- nil, "manual" or "editmode"
local optionsShown = false -- the options window is open: the strip shows a preview

local Pos = ns.Pos
-- Positions are applied for good only once the game's Edit Mode layout is in place
-- (EDIT_MODE_LAYOUTS_UPDATED, or a few seconds after entering the world): before that the
-- screen and the cast bar may not have their final place, so nothing is saved from them.
local layoutReady = false

-- The strip's own position as { point, point, x, y } on UIParent (Position.lua), from where
-- the frame is now; used after every drag.
local function savePos(f)
	local p = Pos.From(f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop(), UIParent:GetWidth(), UIParent:GetHeight())
	if p then db.pos = p end
	return p
end

local function placeMover()
	mover:ClearAllPoints()
	local p = db.pos
	if Pos.Valid(p) then
		mover:SetPoint(p[1], UIParent, p[2], p[3], p[4])
		-- a save from before 2.0 (top left from the bottom left): saved anew from the nearest
		-- point once the screen has its final size, so it no longer shifts with it
		if layoutReady and Pos.Old(p) and mover:GetLeft() then savePos(mover) end
	else
		db.pos = nil
		mover:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
	end
end

-- The cast bar can only carry the strip while it has a place on the screen and is the
-- one that shows casts. Another cast bar or unit frame addon may hide it, take its
-- events away or park it somewhere; then the strip uses its own position.
local function castBarUsable()
	if not castBar then return false end
	local left, top = castBar:GetLeft(), castBar:GetTop()
	if left == nil or top == nil then return false end
	-- a cast bar the game has not placed yet (or another addon parked) sits in the
	-- top-left corner or off the screen: the strip must not follow it there
	local screenTop, screenRight = UIParent:GetTop(), UIParent:GetRight()
	if screenTop and screenRight then
		if left < 0 or left > screenRight or top <= 0 or top > screenTop + 1 then return false end
		if left < 2 and top > screenTop - 2 then return false end
	end
	if castBar.IsEventRegistered and not castBar:IsEventRegistered("UNIT_SPELLCAST_START") then return false end
	return true
end

-- The game places its cast bar only when it first shows (a managed frame without anchors of its
-- own): after login it has no place until the first cast (#28). It is still the cast bar then,
-- so the strip waits at its last spot under it (db.castPos) instead of its own position.
local function castBarWaiting()
	if not castBar then return false end
	if castBar.IsEventRegistered and not castBar:IsEventRegistered("UNIT_SPELLCAST_START") then return false end
	return castBar:GetNumPoints() == 0 or castBar:GetLeft() == nil
end

-- How far the cast bar reaches below its bar: its text box (the spell name) and Edit Mode's
-- selection box hang about 12 px under it (editModeSelectionBottomOffset), at a higher strata
-- than the strip. Measured from the game's frames (only read), in the strip's units; 0 if none.
local function castBarDrop()
	local bottom = castBar:GetBottom()
	if not bottom then return 0 end
	local low = bottom
	local tb, sel = castBar.TextBorder, castBar.Selection
	local b = tb and tb.GetBottom and tb:GetBottom()
	if b and b < low then low = b end
	b = sel and sel.GetBottom and sel:GetBottom()
	if b and b < low then low = b end
	return min(bottom - low, 40) * castBar:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local onCastBarNow = false -- the last layout put the strip on the cast bar
local onCastPos = false -- the last layout put it on its last spot under the cast bar (db.castPos)

-- Remembers where the strip sits under the cast bar (screen units, like db.pos), for the next
-- login: left, top and width of the top strip.
-- Saved as { point, point, x, y, width } (Position.lua), only once the layout is ready: a cast bar
-- read earlier may still be at a spot the game moves it away from.
local function saveCastPos(gap)
	if not layoutReady then return end
	local left, bottom, width = castBar:GetLeft(), castBar:GetBottom(), castBar:GetWidth()
	if not (left and bottom and width) then return end
	local k = castBar:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local l, t, w = left * k, bottom * k + gap, width * k
	local p = Pos.From(l, l + w, t - db.height, t, UIParent:GetWidth(), UIParent:GetHeight())
	if not p then return end
	-- the strip's top left from that point: the cast bar's own point would shift the strip by
	-- its height; Pos.From measured the centre, so go back to the top left edge
	local W, H = UIParent:GetWidth(), UIParent:GetHeight()
	local px = p[1]:find("LEFT") and 0 or p[1]:find("RIGHT") and W or W / 2
	local py = p[1]:find("TOP") and H or p[1]:find("BOTTOM") and 0 or H / 2
	db.castPos = { p[1], p[1], floor((l - px) * 10 + 0.5) / 10, floor((t - py) * 10 + 0.5) / 10, floor(w * 10 + 0.5) / 10 }
end

local function layoutStrips()
	if #strips == 0 then return end
	local onCastBar = db.attach and castBarUsable()
	local cpPos, cpWidth = Pos.Cast(db.castPos)
	local useCastPos = db.attach and not onCastBar and castBarWaiting() and cpPos ~= nil
	onCastBarNow, onCastPos = onCastBar, useCastPos
	local showAll = testUntil ~= nil or unlocked ~= nil
	local activeCount = 0
	if not showAll then
		for i = 1, #strips do
			if strips[i].visible then activeCount = activeCount + 1 end
		end
	end
	local stackAll = showAll or activeCount == 0
	local count = stackAll and #strips or activeCount

	if useCastPos then
		mover:SetSize(clampInt(cpWidth + 0.5, WIDTH_MIN, WIDTH_MAX), count * db.height + (count - 1) * 2)
		mover:ClearAllPoints()
		-- the strip's top left at the saved spot (the old form is TOPLEFT from BOTTOMLEFT already)
		mover:SetPoint("TOPLEFT", UIParent, cpPos[2], cpPos[3], cpPos[4])
	elseif not onCastBar then
		mover:SetSize(db.width, count * db.height + (count - 1) * 2)
		placeMover()
	end
	local anchor, first = onCastBar and castBar or mover, true
	-- attached: below the cast bar's text box and Edit Mode's box, never behind them (Ben, #13)
	local drop = onCastBar and castBarDrop() or 0
	local top = drop > 0 and -(drop + 6) or -4
	if onCastBar then saveCastPos(top) end
	local firstBar, lastBar
	for i = 1, #strips do
		local s = strips[i]
		s.bar:SetHeight(db.height)
		s.spark:SetHeight(db.height * 2.5)
		if stackAll or s.visible then
			s.bar:ClearAllPoints()
			local from = (first and not onCastBar) and "TOP" or "BOTTOM"
			local gap = first and (onCastBar and top or 0) or -2
			s.bar:SetPoint("TOPLEFT", anchor, from .. "LEFT", 0, gap)
			s.bar:SetPoint("TOPRIGHT", anchor, from .. "RIGHT", 0, gap)
			anchor, first = s.bar, false
			if not firstBar then firstBar = s.bar end
			lastBar = s.bar
		end
	end
	-- attached: the (unlocked) frame lies over the strip, so Edit Mode can show and grab it
	if onCastBar and firstBar and lastBar then
		mover:ClearAllPoints()
		mover:SetPoint("TOPLEFT", firstBar, "TOPLEFT")
		mover:SetPoint("BOTTOMRIGHT", lastBar, "BOTTOMRIGHT")
	end
end

-- The game places its cast bar when it first shows (#28): the strip moves onto it then.
local function onCastBarShow()
	if db.attach and not onCastBarNow then layoutStrips() end
end

local function endPreviewState()
	for i = 1, #strips do
		strips[i].previewInit = false
	end
	tint = queuedColor()
	applyBarColors()
	layoutStrips()
end

-- The preview runs while the strip is unlocked or the options window is open.
local function updatePreview()
	local wasPreview = testUntil ~= nil
	local timed = testEnd and testEnd > GetTime() and testEnd or nil
	testUntil = (unlocked or optionsShown) and huge or timed
	if wasPreview and not testUntil then
		endPreviewState()
	elseif testUntil and not wasPreview then
		layoutStrips()
	end
	if syncDriver then syncDriver() end
end

local refreshWindow = function() end -- set by the options window
local editHandle -- BencepoUI's Edit Mode handle of the strip (hookEditMode); .panel once opened
-- The Edit Mode panel shows preset, width and height too: redrawn with the options window, so
-- both always show the same values (a hidden window or panel skips its redraw).
local function refreshEditPanel()
	local panel = editHandle and editHandle.panel
	if panel then panel:Refresh() end
end
local function refreshOptions()
	refreshWindow()
	refreshEditPanel()
end

-- Takes the strip off the cast bar, starting exactly where it is now.
local function detach()
	if not db.attach then return end
	local b = strips[1] and strips[1].bar
	if (castBarUsable() or onCastPos) and b and b:GetLeft() then
		db.width = clampInt(b:GetWidth() + 0.5, WIDTH_MIN, WIDTH_MAX)
		-- the rect the strip will have at its own spot: its top left now, the width just set and
		-- the stack's height (the mover lies over the strips while they are on the cast bar)
		local l, t = b:GetLeft(), b:GetTop()
		local h = mover:GetHeight()
		if not h or h < db.height then h = db.height end
		local p = Pos.From(l, l + db.width, t - h, t, UIParent:GetWidth(), UIParent:GetHeight())
		if p then db.pos = p end
	end
	db.attach = false
	layoutStrips()
	refreshOptions()
end

local function lock()
	if not unlocked then return false end
	unlocked = nil
	mover:EnableMouse(false)
	mover:SetBackdropColor(0, 0, 0, 0)
	mover:SetBackdropBorderColor(0, 0, 0, 0)
	moverLabel:Hide()
	updatePreview()
	refreshOptions()
	return true
end

-- how: "manual" (/swc unlock, options window) takes the strip off the cast bar at once;
-- "editmode" leaves it attached until it is actually dragged, like the game's own frames.
local function unlock(how)
	if #strips == 0 then
		if how ~= "editmode" then
			P(SWING_NOT_FOUND)
		end
		return
	end
	if how == "manual" then detach() end
	unlocked = how
	layoutStrips()
	-- in Edit Mode BencepoUI's mover lies over the strip (hookEditMode)
	if how == "manual" then
		mover:EnableMouse(true)
		mover:SetBackdropColor(0.25, 0.75, 0.25, 0.35)
		mover:SetBackdropBorderColor(0.25, 0.75, 0.25, 1)
		moverLabel:SetText(L["SwingCast: drag to move, right-click to lock"])
		moverLabel:Show()
		P(L["swing strip unlocked: drag it, right-click it or /swc lock to lock."])
	end
	updatePreview()
	refreshOptions()
end

mover:SetScript("OnDragStart", function(self)
	detach()
	self:StartMoving()
end)
mover:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	-- with Edit Mode's Snap on it snaps like in Edit Mode (grid, screen, other frames)
	LibStub("BencepoUI-1.0"):Snap(self)
	savePos(self)
	placeMover()
end)
mover:SetScript("OnMouseUp", function(_, button)
	if button == "RightButton" and unlocked == "manual" then
		lock()
		P(L["swing strip locked."])
	end
end)
-- locked at start: the frame stays invisible and lets clicks through
mover:SetBackdropColor(0, 0, 0, 0)
mover:SetBackdropBorderColor(0, 0, 0, 0)
moverLabel:Hide()

local function resetPosition()
	db.pos = nil
	db.attach = true
	db.width = DEFAULTS.width
	layoutStrips()
	refreshOptions()
end

-- Checked on login, world transitions, Edit Mode exit, and attach changes: the cast bar
-- may get its place late (layouts load after login) or lose it to another addon.
local loginTime
local hinted = false
local function checkCastBar()
	if not (db and db.attach) then return end
	local ok = castBarUsable()
	layoutStrips()
	-- a cast bar the game has not placed yet (no cast since login) is no reason for the hint
	if not ok and not hinted and #strips > 0 and loginTime and GetTime() - loginTime > 5 and not castBarWaiting() then
		hinted = true
		P(L["the standard cast bar is hidden or replaced by another addon, so the swing strip uses its own position. /swc unlock or Edit Mode to move it."])
	end
end

-- The game's Edit Mode layout is in place: positions are final from now on, the strip is laid
-- out again (on the cast bar, at the spot under it or at its own spot) and once more a second
-- later, in case the game moves the cast bar right after its layout.
local function markReady()
	if not db then return end
	local first = not layoutReady
	layoutReady = true
	if db.attach then checkCastBar() else layoutStrips() end
	if first then C_Timer.After(1, checkCastBar) end
end

-- The game moved its cast bar (Edit Mode layout, its first show, a drag in Edit Mode): the strip
-- follows its anchor anyway; this lays it out again (one frame later, once per frame) so the
-- spot under the cast bar is saved anew and a strip waiting at the old spot moves onto it.
local castMoveQueued = false
local function onCastBarMoved()
	if castMoveQueued then return end
	castMoveQueued = true
	C_Timer.After(0, function()
		castMoveQueued = false
		if db and db.attach then layoutStrips() end
	end)
end

-- /swc debug pos: what is saved and where the strip is anchored now.
local function anchorText(f)
	if not f or f:GetNumPoints() == 0 then return "no anchor" end
	local pt, rel, relPt, x, y = f:GetPoint(1)
	local name = rel == UIParent and "UIParent" or rel == castBar and "cast bar" or rel == mover and "own frame"
		or (rel and rel.GetName and rel:GetName()) or (rel and "strip/other frame") or "screen"
	local l, t = f:GetLeft(), f:GetTop()
	return format("%s on %s %s %.1f, %.1f (top left %s, %s)", pt, name, relPt or "?", x or 0, y or 0,
		l and format("%.1f", l) or "?", t and format("%.1f", t) or "?")
end
local function debugPos()
	local cpPos, cpWidth, cpOld = Pos.Cast(db.castPos)
	P(format("position: attach %s, layout ready %s, %s", tostring(db.attach), tostring(layoutReady),
		onCastBarNow and "on the cast bar" or onCastPos and "waiting at its spot under the cast bar" or "at its own spot"))
	print("  saved own spot (db.pos): " .. Pos.Text(db.pos) .. (Pos.Old(db.pos) and " (old form)" or ""))
	print("  saved spot under the cast bar (db.castPos): " .. (cpPos and (Pos.Text(cpPos) .. format(", width %.1f", cpWidth)
		.. (cpOld and " (old form)" or "")) or "none"))
	print("  strip: " .. anchorText(strips[1] and strips[1].bar))
	print("  own frame: " .. anchorText(mover))
	if castBar then
		print(format("  cast bar: %s, usable %s, waiting %s", anchorText(castBar), tostring(castBarUsable()), tostring(castBarWaiting())))
	end
	print(format("  screen: %.0f x %.0f, scale %.3f", UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale()))
end

-- The preset the current settings match, or nil (values of the player's own).
local function currentPreset()
	for _, p in ipairs(PRESETS) do
		local same = true
		for _, k in ipairs(PRESET_KEYS) do
			if db[k] ~= p[k] then same = false end
		end
		if same then return p end
	end
end

local function applyPreset(key)
	for _, p in ipairs(PRESETS) do
		if p.key == key then
			for _, k in ipairs(PRESET_KEYS) do db[k] = p[k] end
			if not p.attach then db.pos = nil end -- Detached: own spot below the screen centre
			applyLook()
			checkCastBar()
			layoutStrips()
			refreshOptions()
			return p
		end
	end
end

local function onEditModeEnter()
	editModeOpen = true
	applyIcon()
	-- Edit Mode's mover takes over from /swc unlock: no second overlay and label under it
	-- (the strip was locked after Edit Mode before too)
	if unlocked == "manual" then lock() end
	unlock("editmode")
end

local function onEditModeExit()
	editModeOpen = false
	applyIcon()
	if unlocked == "editmode" then lock() end
	checkCastBar()
end

-- The game's Edit Mode: the strip shows up there and moves like the game's frames, with Snap,
-- and its width and height on a click (BencepoUI's UI:EditMode). Attached to the cast bar it
-- stays there until it is actually dragged.
local function hookEditMode()
	local UI = LibStub("BencepoUI-1.0")
	local function size(label, key, minV, maxV, step, tip)
		return { label, minV, maxV, step, function() return db[key] end,
			function(v) db[key] = v; layoutStrips(); refreshWindow() end, nil, tip }
	end
	editHandle = UI:EditMode(mover, {
		addon = ADDON,
		theme = UI:ApplyStyle({ accent = Look.accent }, db.style, UI:Look(db)),
		onEnter = function()
			onEditModeEnter()
			return #strips > 0 -- no swing timer found: nothing to place
		end,
		onExit = onEditModeExit,
		onDragStart = detach,
		onMoved = function(f)
			savePos(f)
			placeMover()
			refreshOptions()
		end,
		choices = {
			{ L["Preset"], PRESET_ITEMS, function() local p = currentPreset() return p and p.key end,
				applyPreset, PRESET_TIP, L["Custom"] },
		},
		sliders = {
			size(L["Strip width (own position)"], "width", WIDTH_MIN, WIDTH_MAX, 5,
				L["Width of the strip at its own position. Under the cast bar it takes the cast bar's width."]),
			size(L["Strip height"], "height", 2, 20, 1, L["Height of the swing strip in pixels."]),
		},
	})
end

local failed -- the strip hit an error: it stays off until a /reload

local function setStripVisible(s, show)
	if s.visible == show then return false end
	s.visible = show
	if show then s.bar:Show() else s.bar:Hide() end
	return true
end

-- Seconds label: only touched when the shown tenth changes (secs nil clears it).
local function setSeconds(s, secs)
	if not (secs and db.swingText) then
		if s.hadText then
			s.text:SetText("")
			s.hadText = false
			s.tenths = nil
		end
		return
	end
	local tenths = floor(secs * 10 + 0.5)
	if tenths == s.tenths then return end
	s.tenths = tenths
	s.text:SetText(format("%.1f", tenths / 10))
	s.hadText = true
end

-- Seconds at the end of a swing that are too late to act on (#34): the latency, and for a
-- ranged strip also the shot's wind-up for Auto Shot and wands (stop moving before it, or the
-- shot waits). Thrown weapons: latency only.
local function zoneFor(s)
	if not db.swingLatency then return 0 end
	local secs = latencySeconds()
	if s.isRanged then secs = secs + shotWindup(s.swingSpeed or speedFor(3)) end
	return secs
end

-- The zone at the strip's right end: only resized when its width in pixels changes.
local function setZone(s, secs, dur)
	local w = 0
	if secs and secs > 0 and dur and dur > 0 then
		w = floor(s.bar:GetWidth() * min(secs / dur, 1) + 0.5)
	end
	if w == s.zoneW then return end
	s.zoneW = w
	if w > 0 then
		s.lag:SetWidth(w)
		s.lag:Show()
	else
		s.lag:Hide()
	end
end

-- The strip draws its own swing times from PLAYER_SWING (no secret values involved).
local function stripUpdate(s, now)
	if testUntil then
		local f = (now % 2) / 2
		if not s.previewInit then
			s.bar:SetMinMaxValues(0, 1)
			s.previewInit = true
			s.liveDur = nil
			s.previewZone = zoneFor(s)
		end
		s.bar:SetValue(f)
		setSeconds(s, 2 - f * 2)
		setZone(s, s.previewZone, 2)
		return setStripVisible(s, true)
	end
	local dur = s.swingDur
	local left = max(s.swingEnd - now, 0)
	if s.liveDur ~= dur then
		s.bar:SetMinMaxValues(0, dur)
		s.liveDur = dur
	end
	s.bar:SetValue(dur - left)
	setSeconds(s, left)
	setZone(s, s.zoneSecs, dur)
	return setStripVisible(s, true)
end

-- A strip only shows while its swing runs (plus the grace time).
local function swingRunning(s, now)
	return s.swingEnd ~= nil and now < s.swingEnd + SWING_GRACE
end

-- If the strip ever fails it switches itself off (no endless errors every frame).
local function safeUpdate(s, now)
	if failed then return false end
	if not testUntil and not (db.swing and swingRunning(s, now)) then
		return setStripVisible(s, false)
	end
	local ok, changed = pcall(stripUpdate, s, now)
	if not ok then
		failed = true
		for _, x in ipairs(strips) do
			x.visible = false
			x.bar:Hide()
		end
		P(format(L["swing strip off after an error. /reload to retry. %s"], tostring(changed)))
		if syncDriver then syncDriver() end
		return false
	end
	return changed
end

local driver = CreateFrame("Frame")
driver:Hide()

local function anySwingRunning()
	local now = GetTime()
	for i = 1, #strips do
		if swingRunning(strips[i], now) then return true end
	end
	return false
end

syncDriver = function()
	local active = #strips > 0 and not failed and (testUntil ~= nil or (db and db.swing and anySwingRunning()))
	if active then
		driver:Show()
	else
		driver:Hide()
		local relayout = false
		for i = 1, #strips do
			if setStripVisible(strips[i], false) then relayout = true end
		end
		if relayout then layoutStrips() end
	end
end

driver:SetScript("OnUpdate", function()
	if #strips == 0 or failed then
		syncDriver()
		return
	end
	local now = GetTime()
	if testUntil and now > testUntil then
		testUntil = nil
		endPreviewState()
	end
	if not (db.swing or testUntil) then
		syncDriver()
		return
	end
	if testUntil then
		refreshTint((now % 4 < 2) and "queued" or "swing")
	end
	local anyShown, relayout = false, false
	for i = 1, #strips do
		if safeUpdate(strips[i], now) then relayout = true end
		if strips[i].visible then anyShown = true end
	end
	if relayout then layoutStrips() end
	if not anyShown and not testUntil then syncDriver() end
end)

local function makeStrip(isMainHand)
	local bar = CreateFrame("StatusBar", nil, UIParent)
	bar:SetStatusBarColor(color("swing"))
	bar:SetFrameStrata("MEDIUM")
	bar:Hide()

	local UI = Look.on()
	if UI then
		bar:SetStatusBarTexture(UI.BAR)
		bar:SetHeight(db.height)
		local T = UI:Theme(Look.accent, db.style, UI:Look(db))
		Look.frame(bar, T.well, 0.85, T.line, 1, UI)
	else
		bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
		Look.frame(bar, { 0, 0, 0 }, 0.6, { 0, 0, 0 }, 0.9)
	end

	local spark = bar:CreateTexture(nil, "OVERLAY")
	spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
	spark:SetBlendMode("ADD")
	spark:SetSize(10, db.height * 2.5)
	spark:SetPoint("CENTER", bar:GetStatusBarTexture(), "RIGHT", 0, 0)

	local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetPoint("RIGHT", bar, "RIGHT", -2, 0)

	-- latency zone at the right end, over the fill (#34)
	local lag = bar:CreateTexture(nil, "ARTWORK", nil, 7)
	lag:SetPoint("TOPRIGHT", bar, "TOPRIGHT")
	lag:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
	lag:Hide()

	return { bar = bar, text = text, spark = spark, lag = lag, isMainHand = isMainHand, visible = false,
		hadText = false, zoneW = 0 }
end

-- Font and colours, applied again whenever a setting changes.
applyLook = function()
	local path = fontPath()
	if timeText then timeText:SetFont(path, db.fontSize, "OUTLINE") end
	local lr, lg, lb = color("latency")
	if lagTex then lagTex:SetColorTexture(lr, lg, lb, 0.45) end
	for _, s in ipairs(strips) do
		s.text:SetFont(path, max(db.fontSize - 2, 7), "OUTLINE")
		s.lag:SetColorTexture(lr, lg, lb, 0.45)
	end
	applyBarColors()
end

-- A swing of hand i starts now (1 main, 2 off, 3 ranged). dur nil: the weapon speed.
local function startSwing(i, dur)
	local s = strips[i]
	if not s then return end
	local speed = speedFor(i)
	if type(dur) ~= "number" or dur <= 0 then dur = speed end
	if not dur then return end
	local now = GetTime()
	s.swingStart, s.swingDur, s.swingEnd, s.swingSpeed = now, dur, now + dur, speed
	s.zoneSecs = zoneFor(s)
	syncDriver()
end

-- PLAYER_SWING: (duration, swing type).
local HAND_INDEX = {}
local function onSwing(dur, kind)
	if issecret(kind) or issecret(dur) then return end
	local i = HAND_INDEX[kind]
	if i then startSwing(i, dur) end
end

-- Game versions without PLAYER_SWING: melee swings from the combat log, Auto Shot and wand shots
-- from their own casts (SwingLog.lua).
local AUTO_ATTACK, RANGED_SHOT = 6603, { [75] = true, [5019] = true } -- Auto Shot, Shoot (wand)
local function setupSwingLog(read)
	local rules = ns.SwingLog.Rules((select(4, GetBuildInfo())))
	logRules = rules
	local getName = C_Spell and C_Spell.GetSpellName
	local nextNames = {}
	if rules.nextSwing and queueList and getName then
		for _, q in ipairs(queueList) do
			q.name = getName(q.ids[1])
			if q.name then nextNames[q.name] = true end
		end
	end
	local onEntry = ns.SwingLog.New({
		guid = UnitGUID("player"), issecret = issecret,
		isNext = function(name) return nextNames[name] end,
		start = startSwing,
		parry = function()
			local s, now = strips[1], GetTime()
			if not (s and s.swingEnd and now < s.swingEnd and s.swingDur) then return end
			local left = ns.SwingLog.Parry(s.swingEnd - now, s.swingSpeed or s.swingDur)
			s.swingEnd = now + left
			s.swingDur = (now - s.swingStart) + left
		end,
	})
	local casting -- the cast with a cast time that runs now
	local f = CreateFrame("Frame")
	f:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
	f:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	if rules.castResets then f:RegisterUnitEvent("UNIT_SPELLCAST_START", "player") end
	f:SetScript("OnEvent", function(_, event, _, castGUID, spellID)
		if event == "COMBAT_LOG_EVENT_UNFILTERED" then
			onEntry(read())
		elseif issecret(castGUID) or issecret(spellID) then
			return
		elseif event == "UNIT_SPELLCAST_START" then
			casting = castGUID
		elseif RANGED_SHOT[spellID] then
			startSwing(3)
		elseif casting and castGUID == casting then
			casting = nil
			if IsCurrentSpell(AUTO_ATTACK) then
				startSwing(1)
				startSwing(2)
			end
		end
	end)
end

-- Speed changed mid-swing (shapeshift, haste buff on or off, slow): the rest of the
-- running swing scales with it, as the game does.
local function onSpeedChange()
	local now = GetTime()
	for i = 1, 2 do
		local s = strips[i]
		if s and s.swingEnd and now < s.swingEnd and s.swingSpeed then
			local new = speedFor(i)
			if new and new ~= s.swingSpeed then
				local left = (s.swingEnd - now) * new / s.swingSpeed
				s.swingEnd = now + left
				s.swingDur = (now - s.swingStart) + left
				s.swingSpeed = new
			end
		end
	end
end

local function setupSwing()
	if #strips > 0 then return end
	-- main hand, off hand, ranged; queued abilities tint only the main hand
	strips[1], strips[2], strips[3] = makeStrip(true), makeStrip(false), makeStrip(false)
	strips[3].isRanged = true
	local e = Enum and Enum.PlayerSwingType
	if e then
		if e.MainHand then HAND_INDEX[e.MainHand] = 1 end
		if e.OffHand then HAND_INDEX[e.OffHand] = 2 end
		if e.Ranged then HAND_INDEX[e.Ranged] = 3 end
	else
		HAND_INDEX[0], HAND_INDEX[1], HAND_INDEX[2] = 1, 2, 3
	end
	local swingEvents = CreateFrame("Frame")
	local read = not e and ns.SwingLog.Reader()
	if read then setupSwingLog(read) else swingEvents:RegisterEvent("PLAYER_SWING") end
	swingEvents:RegisterUnitEvent("UNIT_ATTACK_SPEED", "player")
	swingEvents:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
	swingEvents:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
	swingEvents:SetScript("OnEvent", function(_, event, a1, a2)
		if event == "PLAYER_SWING" then
			onSwing(a1, a2)
		elseif event == "PLAYER_EQUIPMENT_CHANGED" then
			if a1 == 17 then
				offHandWeapon = nil
				if not hasOffHandWeapon() and strips[2] then strips[2].swingEnd = nil end
			elseif a1 == 18 then
				rangedWindup, rangedBase = nil, nil
			end
			onSpeedChange()
		else
			onSpeedChange()
		end
	end)
	if queueList then
		local queueEvents = CreateFrame("Frame")
		queueEvents:RegisterEvent("CURRENT_SPELL_CAST_CHANGED")
		queueEvents:SetScript("OnEvent", function()
			if not testUntil then refreshTint(queuedColor()) end
		end)
	end
	tint = queuedColor()
	layoutStrips()
	applyLook()
	syncDriver()
end

---------------------------------------------------------------- options window, minimap button
local LDBIcon

local function applyMinimap()
	if not LDBIcon then return end
	db.minimap = db.minimap or {}
	db.minimap.hide = not db.showMinimap
	if db.showMinimap then LDBIcon:Show(ADDON) else LDBIcon:Hide(ADDON) end
end

local win -- the options window (buildWindow below)

-- BencepoUI's own colour picker in the look of the options window (the game's ColorPickerFrame is
-- left alone); Cancel restores the old colour through set. anchor: the swatch, the picker opens below.
local function pickColor(key, anchor)
	local r, g, b = color(key)
	local title = key
	for _, c in ipairs(COLOR_LABELS) do
		if c[1] == key then title = c[2] end
	end
	local UI = LibStub("BencepoUI-1.0")
	UI:PickColor(win and win.T, title, { r, g, b }, function(nr, ng, nb)
		db.colors[key] = { nr, ng, nb }
		applyLook()
		refreshOptions()
	end, nil, false, anchor)
end

local function resetColors()
	db.colors = CopyTable(DEFAULT_COLORS)
	applyLook()
	refreshOptions()
end

local function startTest()
	if #strips == 0 then
		P(SWING_NOT_FOUND)
		return
	end
	testEnd = GetTime() + 8
	testUntil = max(testUntil or 0, testEnd) -- never cuts short the open window's preview
	layoutStrips()
	syncDriver()
	P(L["8 s preview of the swing strip; every other swing shows the queued colour."])
end

-- Changing a switch: store it and redraw what depends on it.
local function setToggle(key, value)
	-- "Attach to cast bar" off without an own position yet: the strip starts where it is now,
	-- as after a drag (Ben, #13); a saved own position is still used
	if key == "attach" and not value and db.attach and not (type(db.pos) == "table" and db.pos[1]) then
		detach()
	end
	db[key] = value
	if key == "swing" then
		syncDriver()
	elseif key == "attach" then
		checkCastBar()
		layoutStrips()
	elseif key == "icon" or key == "iconInside" then
		applyIcon()
	elseif key == "latency" then
		if castBar then castRefresh() end
	elseif key == "swingLatency" then
		for _, s in ipairs(strips) do
			s.zoneSecs = zoneFor(s)
			s.previewInit = false
		end
	elseif key == "showMinimap" then
		applyMinimap()
	end
	refreshOptions()
end

-- Own window instead of a page in the game's options (BencepoUI, as in Bencepo's other
-- addons): it can be dragged anywhere and stays open while you play, so every change
-- shows live on the cast bar and the strip.
local BUG_URL = "https://github.com/Bencepo/SwingCast/issues/new/choose"

local function buildWindow()
	local UI = LibStub("BencepoUI-1.0")
	local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")
	-- colours of the logo family with SwingCast's orange; the player's style (Appearance) on top
	local THEME = UI:ApplyStyle({ accent = Look.accent }, db.style, UI:Look(db))
	win = UI:CreateWindow({ solid = true,
		name = "SwingCastOptionsFrame", title = ADDON, addon = ADDON,
		subtitle = (version and not version:find("@")) and version or nil,
		width = 500, height = 400, theme = THEME, accent = Look.accent, db = db, posKey = "optPos", bugUrl = BUG_URL,
		onShow = function() optionsShown = true; updatePreview() end,
		onHide = function() optionsShown = false; updatePreview() end,
		tabs = true, site = "https://bencepo.github.io/swingcast/",
	})
	local w = win
	-- tabs (BencepoUI 33), in this order; the sections below pick theirs with w:Tab(key)
	-- menu audit (Dec 25): Size and Colours became the pages of "Strip look", General went (the
	-- minimap switch is on Look); a saved tab of the old layout opens its new place
	if db.uiTab == "size" or db.uiTab == "colours" then
		if type(db.uiPage) ~= "table" then db.uiPage = {} end
		db.uiPage.strip = db.uiTab
		db.uiTab = "strip"
	elseif db.uiTab == "general" then
		db.uiTab = "look"
	end
	for _, t in ipairs({ { "bars", L["Bars"], "bar" }, { "strip", L["Strip look"], "sliders" }, { "look", L["Look"], "palette" } }) do
		w:Tab(t[1], t[2], t[3])
	end
	local stripPages = w:Tab("strip"):SubTabs({ { "size", L["Size"], "sliders" }, { "colours", L["Colours"], "droplet" } })
	w:Tab("bars")
	w:Tab("bars")
	local LX, R = 16, 262
	local function check(sec, x, y, key, label, tip)
		sec:Check(x, y, label, tip, function() return db[key] end, function(v) setToggle(key, v and true or false) end)
	end
	local function slider(sec, x, y, key, label, minV, maxV, step, onChange, tip)
		sec:Slider(x, y, label, minV, maxV, step, function() return db[key] end,
			function(v) db[key] = v; onChange(); refreshEditPanel() end, tip, 170)
	end

	-- always visible: position of the strip
	local top = w:Banner(86)
	local _, tiles = top:Tiles(0, 0, 476, 3, {
		{ "move", L["Move strip"], function() if unlocked then lock() else unlock("manual") end end,
			L["Takes the strip off the cast bar so you can drag it anywhere. Click again or right-click the strip to lock. The game's Edit Mode moves it too."] },
		{ "target", L["Default position"], resetPosition, L["Put the strip back under the cast bar."] },
		{ "reset", L["Reset all"], function() SlashCmdList.SWINGCAST("reset") end, L["All settings except the style and the window look back to the defaults."] },
	}, 54)
	w:OnRefresh(function() tiles[1]:SetText(unlocked == "manual" and L["Lock strip"] or L["Move strip"]) end)
	top:Text(2, -64, L["While this window is open the swing strip shows a preview. Open it with /swc menu."], 470)

	-- collapsible sections, all closed at first
	local sec = w:Section("castbar", L["Cast bar"], 56, "bar")
	check(sec, LX, -8, "icon", L["Spell icon"], L["Show the spell icon on the cast bar."])
	check(sec, LX, -32, "iconInside", L["Icon inside the bar"], L["Icon at the left end inside the cast bar. Off: left of the bar; Edit Mode's box then includes the icon's room."])
	check(sec, R, -8, "time", L["Cast time"], L["Show the remaining cast time on the cast bar."])
	check(sec, R, -32, "latency", L["Latency zone"], L["Zone at the end of the cast bar: once the bar reaches it, the next spell can be pressed."])

	sec = w:Section("swing", L["Swing strip"], 56, "sword")
	check(sec, LX, -8, "swing", L["Swing strip"], L["Swing timer as a thin strip under the cast bar."])
	check(sec, LX, -32, "swingText", L["Swing seconds"], L["Seconds to the next swing on the strip."])
	check(sec, R, -32, "swingLatency", L["Latency zone"], L["Zone at the end of the swing strip: the time the game still needs. Auto Shot and wands: the ranged strip's zone includes the shot's wind-up, so stop moving once the strip reaches it."])
	check(sec, R, -8, "attach", L["Attach to cast bar"], L["Strip right under the cast bar. Off: its own position, set by dragging it (Move, or the game's Edit Mode)."])

	-- Strip look > Size: the preset on top, the values it sets right under it
	sec = stripPages.size:Section("size", L["Size and font"], 148, "sliders")
	-- "Custom" shows while the settings match no preset (same list as the Edit Mode panel)
	sec:Dropdown(LX, -6, L["Preset"], 210, PRESET_ITEMS, function() local p = currentPreset() return p and p.key end,
		applyPreset, PRESET_TIP, L["Custom"])
	sec:Text(R, -10, L["A preset sets width, height, font size, seconds and attach. Change any of them afterwards."], 200)
	slider(sec, LX, -60, "height", L["Strip height"], 2, 20, 1, layoutStrips, L["Height of the swing strip in pixels."])
	slider(sec, R, -60, "width", L["Strip width (own position)"], WIDTH_MIN, WIDTH_MAX, 5, layoutStrips,
		L["Width of the strip at its own position. Under the cast bar it takes the cast bar's width."])
	slider(sec, LX, -100, "fontSize", L["Font size"], 7, 20, 1, applyLook, L["Size of the cast time. The swing seconds are 2 smaller."])
	local fontItems = {}
	for _, f in ipairs(FONTS) do fontItems[#fontItems + 1] = { f.key, f.label } end
	sec:Dropdown(R, -98, L["Font"], 210, fontItems, function() return db.font end,
		function(v) db.font = v; applyLook() end, L["Font of the cast time and the swing seconds."])

	-- each colour is a bar with its name inside, in dark or light text depending on the colour
	local swatchRows = math.ceil(#COLOR_LABELS / 2) * 28
	sec = stripPages.colours:Section("colours", L["Colours"], 8 + swatchRows + 32, "droplet")
	for i, c in ipairs(COLOR_LABELS) do
		local key = c[1]
		local sw
		sw = sec:Button("", R - LX - 24, function() pickColor(key, sw) end, format(L["%s Click to choose."], c[3]))
		sw:SetHeight(22)
		sw:SetPoint("TOPLEFT", (i % 2 == 1) and LX or R, -8 - floor((i - 1) / 2) * 28)
		local fill = sw:CreateTexture(nil, "ARTWORK")
		fill:SetPoint("TOPLEFT", 2, -2)
		fill:SetPoint("BOTTOMRIGHT", -2, 2)
		local t = sw:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		t:SetPoint("CENTER")
		t:SetText(c[2])
		w:OnRefresh(function()
			local r, g, b = color(key)
			fill:SetColorTexture(r, g, b)
			if 0.299 * r + 0.587 * g + 0.114 * b > 0.55 then t:SetTextColor(0.08, 0.07, 0.06) else t:SetTextColor(1, 1, 1) end
		end)
	end
	sec:Button(L["Default colours"], 140, resetColors, L["Set all colours back to the defaults."])
		:SetPoint("TOPLEFT", LX, -8 - swatchRows)

	w:Tab("look")
	sec = w:Section("style", L["Window"], 56, "palette")
	local function style() return db.style or "logo" end
	sec:Dropdown(LX, -6, L["Style"], 200, UI:StyleChoices(true), style, function(v)
		if v == style() then return end
		db.style = v
		UI:AskReload()
	end, L["Colours of SwingCast's window, cast bar and swing strip. Blizzard keeps the game's look for the bars. Applies after reloading the interface."])
	sec:Text(R, -10, L["A new style applies after reloading the interface (/reload)."], 200)
	sec:WindowLook(UI:Look(db), nil, true)
	-- the minimap switch sits here in every Bencepo addon (menu audit, Dec 25)
	sec = w:Section("general", L["General"], 32, "gear")
	check(sec, LX, -8, "showMinimap", L["Minimap button"], L["Show the SwingCast button at the minimap."])
	w:Footer()

	refreshWindow = function() win:Refresh() end
end

local function ensureWindow()
	if not win then buildWindow() end
	return win
end

local function openOptions()
	if not db then return end
	ensureWindow():Toggle()
end

-- The game's options only point to the window, so the addon is still found there.
local function registerSettings()
	if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local category, layout = Settings.RegisterVerticalLayoutCategory(ADDON)
	if layout and CreateSettingsButtonInitializer then
		layout:AddInitializer(CreateSettingsButtonInitializer(L["SwingCast has its own window"], L["Open"], function()
			-- the game's options stay open under it: HideUIPanel from addon code taints the game's
			-- panels (as closing the auction house did, BencepoUI minor 14)
			if not db then return end
			ensureWindow():Show()
		end, L["Opens the SwingCast window. It can be dragged anywhere and stays open while you play."], true))
	end
	Settings.RegisterAddOnCategory(category)
end

-- Entry in the game's addon menu (the button next to the minimap) and minimap click handler.
function SwingCast_OnCompartmentClick(_, button)
	if button == "RightButton" then startTest() else openOptions() end
end

local function registerMinimap()
	local LibStub = _G.LibStub
	local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
	LDBIcon = LibStub and LibStub("LibDBIcon-1.0", true)
	if not (LDB and LDBIcon) then return end
	local obj = LDB:NewDataObject(ADDON, {
		type = "launcher",
		text = ADDON,
		icon = "Interface\\AddOns\\SwingCast\\Icons\\minimap",
		OnClick = SwingCast_OnCompartmentClick,
		OnTooltipShow = function(tt)
			tt:AddLine(ADDON)
			tt:AddLine(L["|cffffffffLeft-click:|r options"], 0.8, 0.8, 0.8)
			tt:AddLine(L["|cffffffffRight-click:|r swing strip preview"], 0.8, 0.8, 0.8)
		end,
	})
	db.minimap = db.minimap or {}
	db.minimap.hide = not db.showMinimap
	LDBIcon:Register(ADDON, obj, db.minimap)
end

---------------------------------------------------------------- settings
-- /swc <key> switches a setting on or off (in this order in /swc help)
local TOGGLES = {
	{ "icon", L["spell icon"] },
	{ "iconInside", L["spell icon inside the cast bar"] },
	{ "time", L["cast time"] },
	{ "latency", L["latency zone"] },
	{ "swing", L["swing strip"] },
	{ "swingText", L["swing seconds"] },
	{ "swingLatency", L["latency zone on the swing strip"] },
	{ "attach", L["swing strip attached to the cast bar"] },
}
local KEY = {} -- lower-case command -> toggle, so /swc swingtext works too
for _, t in ipairs(TOGGLES) do KEY[t[1]:lower()] = t end

SLASH_SWINGCAST1 = "/swc"
SLASH_SWINGCAST2 = "/swingcast"
SLASH_SWINGCAST3 = "/sc"
SlashCmdList.SWINGCAST = function(msg)
	if not db then return end
	local cmd, arg = strtrim(msg or ""):lower():match("^(%S*)%s*(.-)$")
	if arg == "" then arg = nil end
	LibStub("BencepoUI-1.0"):Trail(ADDON, "/swc " .. (msg or ""))
	local num = tonumber(arg)
	local toggle = KEY[cmd or ""]
	if toggle then
		local key = toggle[1]
		setToggle(key, not db[key])
		P(format("%s: %s", toggle[2], db[key] and L["on"] or L["off"]))
	elseif cmd == nil or cmd == "" or cmd == "options" or cmd == "config" or cmd == "menu" or cmd == "settings" then
		openOptions()
	elseif cmd == "unlock" or cmd == "move" then
		unlock("manual")
	elseif cmd == "lock" then
		P(lock() and L["swing strip locked."] or L["swing strip is already locked."])
	elseif cmd == "width" and num then
		db.width = clampInt(num, WIDTH_MIN, WIDTH_MAX)
		layoutStrips()
		P(format(db.attach and L["swing strip width: %s (used once the strip has its own position)"] or L["swing strip width: %s"], db.width))
	elseif cmd == "debug" and arg == "pos" then
		debugPos()
	elseif cmd == "position" and arg == "reset" then
		resetPosition()
		P(L["swing strip back under the cast bar."])
	elseif cmd == "height" and num then
		db.height = clampInt(num, 2, 20)
		layoutStrips()
		P(format(L["swing strip height: %s"], db.height))
	elseif cmd == "preset" then
		local p = arg and applyPreset(arg)
		P(p and format(L["swing strip preset: %s"], p.label) or "/swc preset compact|standard|large|detached")
	elseif cmd == "test" then
		startTest()
	elseif cmd == "color" or cmd == "colour" then
		if arg == "reset" then
			resetColors()
			P(L["colours reset."])
		elseif arg and DEFAULT_COLORS[arg] then
			pickColor(arg)
		else
			P("/swc color swing|queued|cleave|latency|reset")
		end
	elseif cmd == "font" and num then
		db.fontSize = clampInt(num, 7, 20)
		applyLook()
		P(format(L["font size: %s"], db.fontSize))
	elseif cmd == "minimap" then
		setToggle("showMinimap", not db.showMinimap)
		P(format(L["minimap button: %s"], db.showMinimap and L["on"] or L["off"]))
	elseif cmd == "reset" then
		lock()
		for k, v in pairs(DEFAULTS) do db[k] = v end
		db.pos = nil
		db.optPos = nil
		if win then
			win:ClearAllPoints()
			win:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
		end
		db.colors = CopyTable(DEFAULT_COLORS)
		-- the latency zones as after setToggle: the open window's preview reads them once
		for _, s in ipairs(strips) do
			s.zoneSecs = zoneFor(s)
			s.previewInit = false
		end
		applyLook()
		applyIcon()
		layoutStrips()
		applyMinimap()
		syncDriver()
		P(L["settings reset."])
	else
		P(L["/swc opens the window. /swc <setting> switches it on or off:"])
		for _, t in ipairs(TOGGLES) do
			print(format("  %s - %s (%s)", t[1], t[2], db[t[1]] and L["on"] or L["off"]))
		end
		print(format(L["  height <2-20> - swing strip height (%s)"], db.height))
		print(L["  preset compact|standard|large|detached - ready-made swing strip look"])
		print(L["  unlock - drag the swing strip anywhere, lock - fix it again"])
		print(format(L["  width <%s-%s> - swing strip width at its own position (%s)"], WIDTH_MIN, WIDTH_MAX, db.width))
		print(L["  position reset - swing strip back under the cast bar"])
		print(L["  debug pos - the saved position and where the strip is anchored"])
		print(L["  test - 8 s preview of the swing strip"])
		print(L["  color swing|queued|cleave|latency - pick a colour, color reset - default colours"])
		print(L["  font <7-20> - font size"])
		print(L["  options - SwingCast window (same as /swc)"])
		print(L["  minimap - minimap button on or off"])
		print(L["  reset - default settings"])
	end
	refreshOptions()
end

---------------------------------------------------------------- start
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
loader:RegisterEvent("PLAYER_LOGOUT")
loader:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" and name == ADDON then
		SwingCastDB = SwingCastDB or {}
		db = SwingCastDB
		for k, v in pairs(DEFAULTS) do
			if db[k] == nil then db[k] = v end
		end
		db.hideNative = nil -- option removed in 2.0 (the built-in swing timer is no longer hidden)
		db.colors = db.colors or {}
		for k, v in pairs(DEFAULT_COLORS) do
			if type(db.colors[k]) ~= "table" then db.colors[k] = CopyTable(v) end
		end
		registerSettings()
		registerMinimap()
		-- Report a bug, What's new and settings strings (BencepoUI 33): every option, no position
		local UI = LibStub("BencepoUI-1.0")
		local share = { "look", "colors" }
		for k in pairs(DEFAULTS) do share[#share + 1] = k end
		UI:Register(ADDON, { sv = db, bugUrl = BUG_URL, site = "https://bencepo.github.io/swingcast/", whatsNew = ns.WhatsNew,
			theme = function() return win and win.T or UI:ApplyStyle({ accent = Look.accent }, db.style, UI:Look(db)) end,
			share = { version = 1, db = function() return db end, defaults = DEFAULTS,
				keys = function()
					local list = {}
					for _, k in ipairs(share) do
						if not k:lower():find("pos") and not k:lower():find("point") then list[#list + 1] = k end
					end
					table.sort(list)
					return list
				end } })
	elseif event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		loginTime = GetTime()
		setupCastBar()
		if castBar then
			castBar:HookScript("OnShow", onCastBarShow)
			hooksecurefunc(castBar, "SetPoint", onCastBarMoved)
		end
		hookEditMode()
		setupSwing()
		-- Check cast bar layout again once Edit Mode / other UI addons have finished placing frames.
		C_Timer.After(6, checkCastBar)
	elseif event == "PLAYER_ENTERING_WORLD" then
		checkCastBar()
		-- clients without Edit Mode layouts (or a late event): ready a few seconds later anyway
		if not layoutReady then C_Timer.After(3, markReady) end
	elseif event == "EDIT_MODE_LAYOUTS_UPDATED" then
		-- the game applies the layout right after this event: lay out once it has
		C_Timer.After(0.2, markReady)
	elseif event == "PLAYER_LOGOUT" then
		-- the spot under the cast bar as it is now, for the strip's wait after the next login
		if db and db.attach and onCastBarNow and castBar and layoutReady then layoutStrips() end
	end
end)
