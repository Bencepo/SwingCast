-- lua5.1 tests/swinglog_test.lua (from the repo root): swings from the combat log (SwingLog.lua).
local ns = {}
assert(loadfile("SwingLog.lua"))("SwingCast", ns)
local Log = ns.SwingLog
local fails, n = 0, 0
local function eq(a, b, what)
	n = n + 1
	if a ~= b then
		fails = fails + 1
		print("FAIL " .. what .. ": " .. tostring(a) .. " ~= " .. tostring(b))
	end
end

local SECRET = {}
local got
local on = Log.New({ guid = "me", issecret = function(v) return v == SECRET end,
	isNext = function(name) return name == "Heroic Strike" end,
	start = function(hand) got = got .. hand end, parry = function() got = got .. "p" end })
local function entry(ts, sub, src, dst, ...)
	got = ""
	on(ts, sub, false, src, "a", 0, 0, dst, "b", 0, 0, ...)
	return got
end
-- SWING_DAMAGE: amount, overkill, school, resisted, blocked, absorbed, critical, glancing, crushing, off hand
eq(entry(1, "SWING_DAMAGE", "me", "mob", 10, -1, 1, nil, nil, nil, false, false, false, false), "1", "main hand hit")
eq(entry(1, "SWING_DAMAGE", "me", "mob", 10, -1, 1, nil, nil, nil, false, false, false, true), "2", "off hand hit")
eq(entry(1, "SWING_MISSED", "me", "mob", "DODGE", false), "1", "main hand miss")
eq(entry(1, "SWING_MISSED", "me", "mob", "MISS", true), "2", "off hand miss")
eq(entry(1, "SWING_DAMAGE", "other", "mob", 10, -1, 1, nil, nil, nil, false, false, false, false), "", "someone else")
eq(entry(1, "SPELL_DAMAGE", "me", "mob", 78, "Heroic Strike", 1, 50), "1", "next-swing ability")
eq(entry(1, "SPELL_MISSED", "me", "mob", 78, "Heroic Strike", 1, "PARRY"), "1", "next-swing ability parried")
eq(entry(1, "SPELL_DAMAGE", "me", "mob", 1464, "Slam", 1, 50), "", "another ability")
eq(entry(1, "SWING_MISSED", "mob", "me", "PARRY", false), "p", "you parry")
eq(entry(1, "SWING_MISSED", "mob", "me", "DODGE", false), "", "you dodge")
eq(entry(5, "SPELL_EXTRA_ATTACKS", "me", "me", 25584, "Windfury", 1, 2), "", "extra attacks proc")
eq(entry(5.01, "SWING_DAMAGE", "me", "mob", 10, -1, 1, nil, nil, nil, false, false, false, false), "", "extra attack 1")
eq(entry(5.02, "SWING_MISSED", "me", "mob", "MISS", false), "", "extra attack 2")
eq(entry(5.03, "SWING_DAMAGE", "me", "mob", 10, -1, 1, nil, nil, nil, false, false, false, false), "1", "a real swing again")
entry(9, "SPELL_EXTRA_ATTACKS", "me", "me", 25584, "Windfury", 1, 1)
eq(entry(11, "SWING_DAMAGE", "me", "mob", 10, -1, 1, nil, nil, nil, false, false, false, false), "1", "extra attack never came")
eq(entry(1, SECRET, "me", "mob"), "", "hidden entry")
-- parry haste
eq(math.abs(Log.Parry(3, 3) - 1.8) < 0.001, true, "early parry: 40 % sooner")
eq(Log.Parry(1, 3) > 0.599 and Log.Parry(1, 3) < 0.601, true, "never under 20 %")
eq(Log.Parry(0.3, 3), 0.3, "already under 20 %")
-- rules per game version
eq(Log.Rules(11509).castResets, true, "Era: casts restart")
eq(Log.Rules(50504).nextSwing, false, "Mists: no next-swing abilities")
eq(Log.Reader(), nil, "no combat log reader here")

print(("%d checks, %d failed"):format(n, fails))
if fails > 0 then os.exit(1) end
