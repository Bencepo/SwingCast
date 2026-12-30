-- SwingCast: swing times from the combat log
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- Only WoW Forever reports each swing itself (PLAYER_SWING). Mists Classic, Burning Crusade Classic
-- Anniversary and Classic Era let addons read the combat log instead: your white hits and misses
-- restart the strip. Loaded everywhere, used only where the game has no PLAYER_SWING.

local _, ns = ...
local type, select = type, select
local max = math.max

local Log = {}
ns.SwingLog = Log

local EXTRA_WINDOW = 0.1 -- an extra attack (Windfury, Sword Specialization) lands this close to its proc

-- The game's reader, or nil where addons cannot use it (Forever, Retail).
function Log.Reader()
	local cl = _G["C_CombatLog"]
	return type(cl) == "table" and cl["GetCurrentEventInfo"] or nil
end

-- What differs between the game versions, by interface number.
function Log.Rules(toc)
	return {
		nextSwing = toc < 40000,  -- Heroic Strike, Maul ... replace the next swing (instant later on)
		castResets = toc < 30000, -- a cast with a cast time restarts the melee swing
		windup = toc < 40000,     -- Auto Shot needs you to stand still at the end
	}
end

-- What is left of a main hand swing after you parried: 40 % of the swing sooner, never under 20 %.
function Log.Parry(left, dur)
	local floor = 0.2 * dur
	if left <= floor then return left end
	return max(left - 0.4 * dur, floor)
end

-- o: guid = your GUID; isNext(name) = is that your on-next-swing ability; start(hand) with 1 main and
-- 2 off hand; parry(); issecret. Returns the handler for one combat log entry.
function Log.New(o)
	local extra, extraAt = 0, 0
	return function(ts, sub, _, src, _, _, _, dst, _, _, _, ...)
		if o.issecret(sub) or o.issecret(src) or o.issecret(dst) then return end
		if src == o.guid then
			if sub == "SWING_DAMAGE" or sub == "SWING_MISSED" then
				local off
				if sub == "SWING_DAMAGE" then off = select(10, ...) else off = select(2, ...) end
				if o.issecret(off) then return end
				if not off and extra > 0 then
					-- an extra attack does not restart the swing
					if ts - extraAt <= EXTRA_WINDOW then
						extra = extra - 1
						return
					end
					extra = 0
				end
				o.start(off and 2 or 1)
			elseif sub == "SPELL_EXTRA_ATTACKS" then
				local n = select(4, ...)
				if type(n) == "number" and not o.issecret(n) then extra, extraAt = n, ts end
			elseif sub == "SPELL_DAMAGE" or sub == "SPELL_MISSED" then
				local name = select(2, ...)
				if not o.issecret(name) and o.isNext(name) then o.start(1) end
			end
		elseif dst == o.guid and sub == "SWING_MISSED" then
			local how = ...
			if not o.issecret(how) and how == "PARRY" then o.parry() end
		end
	end
end
