-- Saved positions of the swing strip (pure logic, no frames; tests/position_test.lua runs it with lua5.1).
-- A position is { point, relPoint, x, y }: the strip's point on UIParent's same point, x and y in
-- UIParent units. The point is the nearest of nine (a third of the screen each way), as the game
-- saves its own frames, so a strip in the middle stays in the middle when the screen size or the
-- UI scale differs at the next login. Older saves ({ "TOPLEFT", "BOTTOMLEFT", left, top }, castPos
-- { left, top, width }) are still read; Pos.Old tells them apart so they are saved anew once.
local _, ns = ...
ns = ns or {}

local Pos = {}

local function round(v) return math.floor(v * 10 + 0.5) / 10 end

-- rect of the strip (left, right, bottom, top) and the size of UIParent -> { point, point, x, y }
function Pos.From(l, r, b, t, w, h)
	if not (l and r and b and t and w and h) or w <= 0 or h <= 0 then return nil end
	local cx, cy = (l + r) / 2, (b + t) / 2
	local hp, x, vp, y
	if cx < w / 3 then
		hp, x = "LEFT", l
	elseif cx > w * 2 / 3 then
		hp, x = "RIGHT", r - w
	else
		hp, x = "", cx - w / 2
	end
	if cy > h * 2 / 3 then
		vp, y = "TOP", t - h
	elseif cy < h / 3 then
		vp, y = "BOTTOM", b
	else
		vp, y = "", cy - h / 2
	end
	local p = vp .. hp
	if p == "" then p = "CENTER" end
	return { p, p, round(x), round(y) }
end

-- The spot under the cast bar from the strip's top left (l, t), width w and height h:
-- { point, point, x, y, width }, x and y from that point to the strip's top left (the cast
-- bar's own point would shift the strip by its height; Pos.From measures the centre).
function Pos.CastFrom(l, t, w, h, W, H)
	local p = Pos.From(l, l + w, t - h, t, W, H)
	if not p then return nil end
	local px = p[1]:find("LEFT") and 0 or p[1]:find("RIGHT") and W or W / 2
	local py = p[1]:find("TOP") and H or p[1]:find("BOTTOM") and 0 or H / 2
	return { p[1], p[1], round(l - px), round(t - py), round(w) }
end

local POINTS = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
	BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }

-- A usable saved position: point, relPoint, x, y (nil for anything else).
function Pos.Valid(p)
	return type(p) == "table" and POINTS[p[1]] and POINTS[p[2]] and type(p[3]) == "number" and type(p[4]) == "number"
		and p[3] == p[3] and p[4] == p[4] or false
end

-- Saved before 2.0: the top left from UIParent's bottom left.
function Pos.Old(p)
	return Pos.Valid(p) and p[1] == "TOPLEFT" and p[2] == "BOTTOMLEFT"
end

-- The spot under the cast bar (db.castPos): { point, point, x, y, width }. The old form
-- { left, top, width } becomes a TOPLEFT from BOTTOMLEFT position.
function Pos.Cast(cp)
	if type(cp) ~= "table" then return nil end
	if type(cp[1]) == "number" then
		if type(cp[2]) == "number" and type(cp[3]) == "number" then
			return { "TOPLEFT", "BOTTOMLEFT", cp[1], cp[2] }, cp[3], true
		end
		return nil
	end
	if Pos.Valid(cp) and type(cp[5]) == "number" then
		return { cp[1], cp[2], cp[3], cp[4] }, cp[5], Pos.Old(cp)
	end
	return nil
end

-- One line for /swc debug pos.
function Pos.Text(p)
	if not Pos.Valid(p) then return "none" end
	return string.format("%s on UIParent %s %.1f, %.1f", p[1], p[2], p[3], p[4])
end

ns.Pos = Pos
return Pos
