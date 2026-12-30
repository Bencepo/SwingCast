-- lua5.1 tests/position_test.lua (from the repo root): the saved strip positions (Position.lua).
local Pos = dofile("Position.lua")
local fails, n = 0, 0
local function eq(a, b, what)
	n = n + 1
	if a ~= b then
		fails = fails + 1
		print("FAIL " .. what .. ": " .. tostring(a) .. " ~= " .. tostring(b))
	end
end

-- a 1920 x 1080 screen; the strip 220 x 6, centred, 180 below the middle
local W, H = 1920, 1080
local l, t = (W - 220) / 2, H / 2 - 180
local p = Pos.From(l, l + 220, t - 6, t, W, H)
eq(p[1], "BOTTOM", "centred low strip: point") -- its centre is in the lower third
eq(p[2], "BOTTOM", "relPoint")
eq(p[3], 0, "centred: x 0")
eq(p[4], t - 6, "bottom offset")

-- the same save on a smaller screen (other UI scale) stays centred
local W2 = 1600
local x2 = W2 / 2 + p[3] - 110
eq(x2, (W2 - 220) / 2, "still centred on another width")

-- middle of the screen: CENTER
p = Pos.From(850, 1070, 537, 543, W, H)
eq(p[1], "CENTER", "centre point")
eq(p[3], 0, "centre x")
eq(p[4], 0, "centre y")

-- top left and right corners
p = Pos.From(10, 230, 1064, 1070, W, H)
eq(p[1], "TOPLEFT", "top left point"); eq(p[3], 10, "left x"); eq(p[4], -10, "top y")
p = Pos.From(1690, 1910, 1064, 1070, W, H)
eq(p[1], "TOPRIGHT", "top right point"); eq(p[3], -10, "right x")

-- validity and old saves
eq(Pos.Valid({ "CENTER", "CENTER", 0, -180 }), true, "valid")
eq(Pos.Valid({ "TOPLEFT", "BOTTOMLEFT" }), false, "missing numbers")
eq(Pos.Valid({ "NOWHERE", "CENTER", 0, 0 }), false, "bad point")
eq(Pos.Valid(nil), false, "nil")
eq(Pos.Valid({ "CENTER", "CENTER", 0 / 0, 0 }), false, "NaN")
eq(Pos.Old({ "TOPLEFT", "BOTTOMLEFT", 850, 360 }), true, "old form")
eq(Pos.Old({ "BOTTOM", "BOTTOM", 0, 354 }), false, "new form")

-- castPos: old { left, top, width } and new { point, point, x, y, width }
local cp, w, old = Pos.Cast({ 850, 360, 220 })
eq(cp[1], "TOPLEFT", "old castPos point"); eq(cp[2], "BOTTOMLEFT", "old castPos rel")
eq(cp[3], 850, "old castPos x"); eq(w, 220, "old castPos width"); eq(old, true, "old castPos flagged")
cp, w, old = Pos.Cast({ "BOTTOM", "BOTTOM", -110, 200, 220 })
eq(cp[1], "BOTTOM", "new castPos"); eq(cp[4], 200, "new castPos y"); eq(w, 220, "new castPos width"); eq(old, false, "new not old")
eq(Pos.Cast({ "BOTTOM", "BOTTOM", -110, 200 }), nil, "castPos without width")
eq(Pos.Cast({ 1, 2 }), nil, "old castPos cut short")
eq(Pos.Cast("x"), nil, "not a table")

-- castPos from the strip's top left: x and y from the chosen point to that corner
cp = Pos.CastFrom(850, 360, 220, 6, W, H)
eq(cp[1], "BOTTOM", "castFrom point"); eq(cp[2], "BOTTOM", "castFrom rel")
eq(cp[3], 850 - W / 2, "castFrom x from the bottom middle"); eq(cp[4], 360, "castFrom y"); eq(cp[5], 220, "castFrom width")
cp = Pos.CastFrom(10.04, 1070, 220.06, 6, W, H)
eq(cp[1], "TOPLEFT", "castFrom top left"); eq(cp[3], 10, "castFrom rounded x"); eq(cp[4], -10, "castFrom y from the top")
eq(cp[5], 220.1, "castFrom rounded width")
eq(Pos.CastFrom(0, 0, 220, 6, 0, H), nil, "castFrom without a screen")

eq(Pos.Text({ "CENTER", "CENTER", 0, -180 }), "CENTER on UIParent CENTER 0.0, -180.0", "debug text")
eq(Pos.Text(nil), "none", "debug text none")

print(string.format("%d checks, %d failed", n, fails))
os.exit(fails == 0 and 0 or 1)
