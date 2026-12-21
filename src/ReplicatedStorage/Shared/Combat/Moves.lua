-- ModuleScript: ReplicatedStorage/Shared/Combat/Moves
-- 24 reusable attack moves as key poses on FighterRig fields. Every move has one contact moment.
--   { dur, contact, limb, stop, push, trail?, spin?, keys = { { time, ease, { field = Vector3 } } } }
--   limb  "R" "L" hand | "FR" "FL" foot | "B" blade tip | "C" chest | "2" both hands | nil = ranged (no body contact)
--   stop  = hit-stop seconds, push = knockback 0..1, spin = full turns, finished exactly at contact
-- A field that a key does not name goes back to the stance, so any style can use any move.
local Rig = require(script.Parent.Parent:WaitForChild("FighterRig"))
local V = Vector3.new

local Moves = {}
Moves.List = {}

-- arm shapes
local OUTF = V(0.08, 0, 0) -- straight elbow
local OUTL = V(1.55, 0, 0.12)
local CK, CKF = V(-0.35, 0, 0.35), V(2.1, 0, -0.2) -- right fist cocked at the hip
local CKL = V(-0.35, 0, -0.35)
local UP, UPL = V(2.9, 0, 0.12), V(2.9, 0, -0.12)

local function move(name: string, dur: number, contact: number, limb: string?, stop: number, push: number, keys, extra)
	local m = { name = name, dur = dur, contact = contact, limb = limb, stop = stop, push = push, keys = keys }
	for k, v in pairs(extra or {}) do (m :: any)[k] = v end
	Moves.List[name] = m
end

-- fists ---------------------------------------------------------------------
move("Jab", 0.3, 0.12, "L", 0.04, 0.2, {
	{ 0.06, "in", { uaL = V(0.6, 0, -0.2), laL = V(1.9, 0, 0.2), chest = V(-0.08, 0.3, 0) } },
	{ 0.12, "snap", { uaL = OUTL, laL = OUTF, chest = V(-0.16, -0.4, 0), pel = V(0, -0.34, -0.12) } },
	{ 0.3, "out", {} },
})
move("Cross", 0.38, 0.16, "R", 0.05, 0.35, {
	{ 0.09, "in", { uaR = CK, laR = CKF, chest = V(-0.05, -0.45, 0), pelR = V(0, -0.35, 0) } },
	{ 0.16, "snap", { uaR = V(1.55, 0, 0.6), laR = OUTF, chest = V(-0.22, 0.6, 0), pelR = V(0, 0.25, 0), pel = V(0, -0.4, -0.25) } },
	{ 0.38, "out", {} },
})
move("Hook", 0.46, 0.2, "R", 0.06, 0.5, {
	{ 0.11, "in", { uaR = V(0.9, 0, 1.0), laR = V(0.9, 0, 0), chest = V(0, -0.75, 0), pelR = V(0, -0.45, 0) } },
	{ 0.2, "snap", { uaR = V(1.5, 0, 0.45), laR = V(0.25, 0, 0), chest = V(-0.12, 0.85, 0.1), pelR = V(0, 0.45, 0), pel = V(0, -0.35, -0.15) } },
	{ 0.46, "out", {} },
})
move("Uppercut", 0.5, 0.2, "R", 0.08, 0.7, {
	{ 0.12, "in", { uaR = V(0, 0, 0.3), laR = V(1.4, 0, 0), chest = V(-0.35, -0.5, 0), pel = V(0, -0.85, 0), pelR = V(0, -0.3, 0) } },
	{ 0.2, "snap", { uaR = V(2.15, 0, -0.1), laR = V(0.7, 0, 0), chest = V(0.12, 0.5, 0), pel = V(0, 0.15, -0.2), head = V(0.25, 0, 0) } },
	{ 0.3, "out", { uaR = V(2.5, 0, 0), laR = V(0.5, 0, 0), chest = V(0.18, 0.5, 0), pel = V(0, 0.3, -0.2) } },
	{ 0.5, "out", {} },
})
move("DoublePalm", 0.56, 0.24, "2", 0.07, 0.7, {
	{ 0.15, "in", { uaR = V(0.2, 0, 0.6), laR = V(2.2, 0, -0.5), uaL = V(0.2, 0, -0.6), laL = V(2.2, 0, 0.5), chest = V(0.15, 0, 0), pel = V(0, -0.45, 0.2) } },
	{ 0.24, "snap", { uaR = V(1.5, 0, -0.28), laR = OUTF, uaL = V(1.5, 0, 0.28), laL = OUTF, chest = V(-0.3, 0, 0), pel = V(0, -0.5, -0.35), pelR = V(0, 0, 0) } },
	{ 0.36, "hold", { uaR = V(1.5, 0, -0.28), laR = OUTF, uaL = V(1.5, 0, 0.28), laL = OUTF, chest = V(-0.3, 0, 0), pel = V(0, -0.5, -0.35), pelR = V(0, 0, 0) } },
	{ 0.56, "out", {} },
})
move("Hammer", 0.95, 0.5, "2", 0.12, 1, {
	{ 0.36, "in", { uaR = UP, laR = V(0.6, 0, -0.5), uaL = UPL, laL = V(0.6, 0, 0.5), chest = V(0.35, 0, 0), head = V(0.2, 0, 0), pel = V(0, 0.1, 0.1) } },
	{ 0.5, "snap", { uaR = V(0.95, 0, -0.3), laR = V(0.1, 0, 0), uaL = V(0.95, 0, 0.3), laL = V(0.1, 0, 0), chest = V(-0.6, 0, 0), head = V(0.3, 0, 0), pel = V(0, -0.85, -0.2) } },
	{ 0.68, "hold", { uaR = V(0.85, 0, -0.3), laR = V(0.1, 0, 0), uaL = V(0.85, 0, 0.3), laL = V(0.1, 0, 0), chest = V(-0.65, 0, 0), head = V(0.3, 0, 0), pel = V(0, -0.9, -0.2) } },
	{ 0.95, "out", {} },
})
move("Haymaker", 0.9, 0.46, "R", 0.12, 1, {
	{ 0.34, "in", { uaR = V(-0.8, 0, 0.7), laR = V(1.7, 0, 0), chest = V(0.1, -0.95, 0), pelR = V(0, -0.6, 0), pel = V(0, -0.5, 0.35), uaL = V(1.4, 0, 0), laL = V(0.4, 0, 0) } },
	{ 0.46, "snap", { uaR = V(1.6, 0, 0.95), laR = V(0.02, 0, 0), chest = V(-0.3, 0.85, 0), pelR = V(0, 0.45, 0), pel = V(0, -0.55, -0.5), uaL = V(-0.5, 0, -0.4), laL = V(1.4, 0, 0) } },
	{ 0.62, "hold", { uaR = V(1.6, 0, 0.95), laR = V(0.02, 0, 0), chest = V(-0.32, 0.9, 0), pelR = V(0, 0.45, 0), pel = V(0, -0.55, -0.5), uaL = V(-0.5, 0, -0.4), laL = V(1.4, 0, 0) } },
	{ 0.9, "out", {} },
})

-- legs ----------------------------------------------------------------------
move("FrontKick", 0.5, 0.22, "FR", 0.06, 0.6, {
	{ 0.12, "in", { fR = V(0.6, 2.1, -0.6), frR = V(0.9, 0, 0), chest = V(0.12, 0, 0) } },
	{ 0.22, "snap", { fR = V(0.4, 2.8, -2.0), frR = V(0.9, 0, 0), chest = V(0.32, -0.1, 0), pelR = V(0, 0.2, 0), pel = V(0, -0.1, -0.1) } },
	{ 0.32, "out", { fR = V(0.6, 2.1, -0.7), frR = V(0.7, 0, 0), chest = V(0.12, 0, 0) } },
	{ 0.5, "out", {} },
})
move("RoundKick", 0.56, 0.25, "FR", 0.07, 0.7, {
	{ 0.14, "in", { fR = V(1.5, 1.9, -0.1), frR = V(0.3, 0.6, 0), pelR = V(0, -0.4, 0), chest = V(0, -0.4, 0) } },
	{ 0.25, "snap", { fR = V(0.1, 3.3, -1.95), frR = V(0.4, 1.0, -0.6), pelR = V(0, 0.7, 0.15), chest = V(0.2, -0.5, 0.25), uaL = V(0.2, 0, -0.8) } },
	{ 0.36, "out", { fR = V(0.5, 2.2, -0.8), frR = V(0.4, 0.3, 0), pelR = V(0, 0.3, 0) } },
	{ 0.56, "out", {} },
})
move("SpinKick", 0.66, 0.34, "FL", 0.08, 0.85, {
	{ 0.2, "in", { fL = V(-0.7, 1.9, -0.2), pel = V(0, 0.25, 0), chest = V(-0.1, 0, 0) } },
	{ 0.34, "snap", { fL = V(-0.2, 3.1, -2.0), frL = V(0.4, -0.8, 0.5), pel = V(0, 0.45, 0), chest = V(0.25, 0.4, -0.2), uaR = V(0.2, 0, 0.9) } },
	{ 0.46, "out", { fL = V(-0.6, 1.9, -0.6), pel = V(0, 0.1, 0) } },
	{ 0.66, "out", {} },
}, { spin = 1 })
move("Stomp", 0.85, 0.46, "FR", 0.12, 0.8, {
	{ 0.32, "in", { fR = V(0.6, 2.9, -0.6), frR = V(0.5, 0, 0), pel = V(0, 0.1, 0.1), chest = V(0.15, 0, 0), uaR = V(0.3, 0, 0.9), uaL = V(0.3, 0, -0.9) } },
	{ 0.46, "snap", { fR = V(0.6, 0.6, -1.1), pel = V(0, -0.75, -0.2), chest = V(-0.35, 0, 0), uaR = V(0.1, 0, 0.6), uaL = V(0.1, 0, -0.6) } },
	{ 0.62, "hold", { fR = V(0.6, 0.6, -1.1), pel = V(0, -0.8, -0.2), chest = V(-0.35, 0, 0), uaR = V(0.1, 0, 0.6), uaL = V(0.1, 0, -0.6) } },
	{ 0.85, "out", {} },
})
move("Tackle", 0.6, 0.28, "C", 0.1, 0.9, {
	{ 0.14, "in", { chest = V(-0.2, -0.3, 0), pel = V(0, -0.8, 0.2), uaR = V(-0.3, 0, 0.4), uaL = V(0.8, 0, 0) } },
	{ 0.28, "snap", { chest = V(-0.55, 0.7, 0), pel = V(0, -0.5, -0.4), uaR = V(0.4, 0, 0), laR = V(2.2, 0, 0), fR = V(0.6, 0.9, 1.1) } },
	{ 0.4, "hold", { chest = V(-0.5, 0.7, 0), pel = V(0, -0.5, -0.4), uaR = V(0.4, 0, 0), laR = V(2.2, 0, 0) } },
	{ 0.6, "out", {} },
})

-- claws and blade -----------------------------------------------------------
move("ClawR", 0.42, 0.18, "R", 0.05, 0.4, {
	{ 0.1, "in", { uaR = V(2.4, 0, 0.7), laR = V(0.7, 0, 0), chest = V(0.15, -0.6, 0), pel = V(0, -0.35, 0.1) } },
	{ 0.18, "snap", { uaR = V(1.35, 0, 0.1), laR = V(0.3, 0, 0), chest = V(-0.4, 0.5, 0.1), pel = V(0, -0.7, -0.3) } },
	{ 0.27, "out", { uaR = V(0.5, 0, -0.5), laR = V(0.3, 0, 0), chest = V(-0.45, 0.75, 0.1), pel = V(0, -0.75, -0.3) } },
	{ 0.42, "out", {} },
}, { trail = "claw" })
move("ClawL", 0.42, 0.18, "L", 0.05, 0.4, {
	{ 0.1, "in", { uaL = V(2.4, 0, -0.7), laL = V(0.7, 0, 0), chest = V(0.15, 0.6, 0), pel = V(0, -0.35, 0.1) } },
	{ 0.18, "snap", { uaL = V(1.35, 0, -0.1), laL = V(0.3, 0, 0), chest = V(-0.4, -0.5, -0.1), pel = V(0, -0.7, -0.3) } },
	{ 0.27, "out", { uaL = V(0.5, 0, 0.5), laL = V(0.3, 0, 0), chest = V(-0.45, -0.75, -0.1), pel = V(0, -0.75, -0.3) } },
	{ 0.42, "out", {} },
}, { trail = "claw" })
move("SlashDown", 0.55, 0.24, "B", 0.07, 0.6, {
	{ 0.14, "in", { uaR = V(2.8, 0, 0.35), laR = V(0.8, 0, 0), uaL = V(2.3, 0, 0.3), laL = V(1.2, 0, 0), chest = V(0.2, -0.45, 0) } },
	{ 0.24, "snap", { uaR = V(1.3, 0, -0.05), laR = V(0.05, 0, 0), uaL = V(1.1, 0, 0.5), laL = V(0.5, 0, 0), chest = V(-0.35, 0.4, 0), pel = V(0, -0.55, -0.3) } },
	{ 0.34, "out", { uaR = V(0.6, 0, -0.5), laR = V(0.05, 0, 0), uaL = V(0.6, 0, 0.5), laL = V(0.6, 0, 0), chest = V(-0.4, 0.6, 0), pel = V(0, -0.6, -0.3) } },
	{ 0.55, "out", {} },
}, { trail = "blade" })
move("SlashUp", 0.5, 0.2, "B", 0.06, 0.6, {
	{ 0.11, "in", { uaR = V(0.1, 0, -0.5), laR = V(0.3, 0, 0), chest = V(-0.3, 0.6, 0), pel = V(0, -0.65, 0) } },
	{ 0.2, "snap", { uaR = V(1.45, 0, -0.35), laR = V(0.05, 0, 0), chest = V(0, -0.2, 0), pel = V(0, -0.3, -0.2) } },
	{ 0.3, "out", { uaR = V(2.5, 0, 0.6), laR = V(0.1, 0, 0), chest = V(0.15, -0.5, 0), pel = V(0, -0.2, -0.2) } },
	{ 0.5, "out", {} },
}, { trail = "blade" })
move("Thrust", 0.55, 0.22, "B", 0.07, 0.7, {
	{ 0.13, "in", { uaR = V(-0.7, 0, 0.2), laR = V(1.9, 0, 0), chest = V(0, -0.8, 0), pelR = V(0, -0.4, 0), uaL = V(1.4, 0, 0), laL = V(0.2, 0, 0) } },
	{ 0.22, "snap", { uaR = V(1.55, 0, 0.95), laR = V(0, 0, 0), chest = V(-0.3, 0.75, 0), pelR = V(0, 0.4, 0), pel = V(0, -0.6, -0.5), uaL = V(-0.4, 0, -0.4) } },
	{ 0.34, "hold", { uaR = V(1.55, 0, 0.95), laR = V(0, 0, 0), chest = V(-0.3, 0.75, 0), pelR = V(0, 0.4, 0), pel = V(0, -0.6, -0.5), uaL = V(-0.4, 0, -0.4) } },
	{ 0.55, "out", {} },
}, { trail = "blade" })

-- ki (ranged: contact = the moment the energy leaves the hand) --------------
move("KiShot", 0.45, 0.18, nil, 0, 0.4, {
	{ 0.1, "in", { uaR = V(0.2, 0, 0.5), laR = V(2.0, 0, 0), chest = V(0, -0.4, 0) } },
	{ 0.18, "snap", { uaR = V(1.55, 0, -0.05), laR = V(0.05, 0, 0), chest = V(-0.1, 0.45, 0), pel = V(0, -0.35, 0.05) } },
	{ 0.28, "hold", { uaR = V(1.65, 0, -0.05), laR = V(0.15, 0, 0), chest = V(0, 0.4, 0) } },
	{ 0.45, "out", {} },
})
move("KiVolley", 0.95, 0.2, nil, 0, 0.5, {
	{ 0.12, "in", { uaR = V(0.4, 0, 0.5), laR = V(1.9, 0, 0), uaL = V(1.5, 0, 0.1), laL = V(0.1, 0, 0), pel = V(0, -0.5, 0) } },
	{ 0.2, "snap", { uaR = V(1.55, 0, 0), laR = V(0.05, 0, 0), uaL = V(0.7, 0, -0.2), laL = V(1.7, 0, 0), chest = V(-0.1, 0.35, 0), pel = V(0, -0.5, 0) } },
	{ 0.32, "snap", { uaR = V(0.7, 0, 0.2), laR = V(1.7, 0, 0), uaL = V(1.55, 0, 0), laL = V(0.05, 0, 0), chest = V(-0.1, -0.35, 0), pel = V(0, -0.5, 0) } },
	{ 0.44, "snap", { uaR = V(1.55, 0, 0), laR = V(0.05, 0, 0), uaL = V(0.7, 0, -0.2), laL = V(1.7, 0, 0), chest = V(-0.1, 0.35, 0), pel = V(0, -0.5, 0) } },
	{ 0.56, "snap", { uaR = V(0.7, 0, 0.2), laR = V(1.7, 0, 0), uaL = V(1.55, 0, 0), laL = V(0.05, 0, 0), chest = V(-0.1, -0.35, 0), pel = V(0, -0.5, 0) } },
	{ 0.68, "snap", { uaR = V(1.55, 0, 0), laR = V(0.05, 0, 0), uaL = V(0.7, 0, -0.2), laL = V(1.7, 0, 0), chest = V(-0.1, 0.35, 0), pel = V(0, -0.5, 0) } },
	{ 0.95, "out", {} },
})
move("KiBeam", 1.5, 0.62, nil, 0, 0.9, {
	{ 0.28, "in", { uaR = V(-0.35, 0, 0.15), laR = V(1.45, 0, -0.35), uaL = V(0.35, 0, 0.8), laL = V(1.5, 0, 0.35), chest = V(0, -0.55, 0), head = V(0.08, 0.45, 0), pel = V(0, -0.55, 0), pelR = V(0, -0.1, 0) } },
	{ 0.54, "hold", { uaR = V(-0.4, 0, 0.15), laR = V(1.5, 0, -0.35), uaL = V(0.32, 0, 0.8), laL = V(1.5, 0, 0.35), chest = V(0, -0.62, 0), head = V(0.08, 0.5, 0), pel = V(0, -0.65, 0), pelR = V(0, -0.1, 0) } },
	{ 0.62, "snap", { uaR = V(1.5, 0, -0.3), laR = V(0.12, 0, 0), uaL = V(1.5, 0, 0.3), laL = V(0.12, 0, 0), chest = V(-0.15, 0.1, 0), pel = V(0, -0.45, -0.1), fL = V(-0.85, 0.65, -0.65) } },
	{ 1.2, "hold", { uaR = V(1.55, 0, -0.3), laR = V(0.12, 0, 0), uaL = V(1.55, 0, 0.3), laL = V(0.12, 0, 0), chest = V(-0.08, 0.1, 0), pel = V(0, -0.45, 0.1), fL = V(-0.85, 0.65, -0.65) } },
	{ 1.5, "out", {} },
})
move("DiscThrow", 0.7, 0.38, nil, 0, 0.5, {
	{ 0.24, "in", { uaR = UP, laR = V(-0.2, 0, 0), chest = V(0.2, -0.4, 0), head = V(0.15, 0, 0) } },
	{ 0.38, "snap", { uaR = V(1.4, 0, 0), laR = V(0.05, 0, 0), chest = V(-0.3, 0.6, 0), pel = V(0, -0.5, -0.2) } },
	{ 0.7, "out", {} },
})
move("OrbThrow", 1.1, 0.72, nil, 0, 0.9, {
	{ 0.24, "in", { uaR = UP, laR = V(0.1, 0, -0.2), uaL = UPL, laL = V(0.1, 0, 0.2), chest = V(0.15, 0, 0), head = V(0.3, 0, 0), pel = V(0, 0, 0) } },
	{ 0.58, "hold", { uaR = V(3.0, 0, 0.12), laR = V(0.1, 0, -0.2), uaL = V(3.0, 0, -0.12), laL = V(0.1, 0, 0.2), chest = V(0.25, 0, 0), head = V(0.3, 0, 0), pel = V(0, 0.05, 0.1) } },
	{ 0.72, "snap", { uaR = V(1.3, 0, -0.2), laR = V(0.1, 0, 0), uaL = V(1.3, 0, 0.2), laL = V(0.1, 0, 0), chest = V(-0.4, 0, 0), pel = V(0, -0.5, -0.2) } },
	{ 1.1, "out", {} },
})
move("Point", 0.6, 0.2, nil, 0, 0.4, {
	{ 0.2, "snap", { uaR = V(1.6, 0, -0.1), laR = V(0, 0, 0), uaL = V(-0.1, 0, -0.12), laL = V(0.15, 0, 0), chest = V(0.02, 0.35, 0), head = V(0, -0.2, 0), pel = V(0, 0, 0), fR = V(0.55, 0.65, 0.15), fL = V(-0.55, 0.65, -0.1) } },
	{ 0.42, "hold", { uaR = V(1.62, 0, -0.1), laR = V(0, 0, 0), uaL = V(-0.1, 0, -0.12), laL = V(0.15, 0, 0), chest = V(0.02, 0.35, 0), head = V(0, -0.2, 0), pel = V(0, 0, 0), fR = V(0.55, 0.65, 0.15), fL = V(-0.55, 0.65, -0.1) } },
	{ 0.6, "out", {} },
})
move("PowerUp", 1.1, 0.3, nil, 0, 0.6, {
	{ 0.2, "in", { uaR = V(0.6, 0, 0.2), laR = V(2.2, 0, -0.6), uaL = V(0.6, 0, -0.2), laL = V(2.2, 0, 0.6), chest = V(-0.4, 0, 0), head = V(-0.2, 0, 0), pel = V(0, -0.8, 0), pelR = V(0, 0, 0) } },
	{ 0.3, "snap", { uaR = V(0.1, 0, 0.75), laR = V(0.7, 0, 0.1), uaL = V(0.1, 0, -0.75), laL = V(0.7, 0, -0.1), chest = V(0.25, 0, 0), head = V(0.4, 0, 0), pel = V(0, -0.5, 0), pelR = V(0, 0, 0), fR = V(0.95, 0.65, 0.1), fL = V(-0.95, 0.65, -0.1) } },
	{ 0.85, "hold", { uaR = V(0.15, 0, 0.7), laR = V(0.7, 0, 0.1), uaL = V(0.15, 0, -0.7), laL = V(0.7, 0, -0.1), chest = V(0.22, 0, 0), head = V(0.38, 0, 0), pel = V(0, -0.5, 0), pelR = V(0, 0, 0), fR = V(0.95, 0.65, 0.1), fL = V(-0.95, 0.65, -0.1) } },
	{ 1.1, "out", {} },
})

---------------------------------------------------------------------------
local EASE = {
	["in"] = function(x) return x * x * (3 - 2 * x) end,
	hold = function(x) return x end,
	snap = function(x) return 1 - (1 - x) ^ 3 end,
	out = function(x) return x * x * (3 - 2 * x) end,
}

function Moves.Get(name: string)
	return Moves.List[name]
end

-- pose of a move at time u over a stance pose; `from` = pose at the moment the move began. Writes into out.
function Moves.Pose(m, u: number, stance, from, out)
	local keys = m.keys
	local i = 1
	while i < #keys and u > keys[i][1] do i += 1 end
	local key = keys[i]
	local prev = keys[i - 1]
	local a = prev and prev[1] or 0
	local k = EASE[key[2]](math.clamp((u - a) / math.max(key[1] - a, 1e-3), 0, 1))
	for _, f in ipairs(Rig.Fields) do
		local p0
		if prev then p0 = prev[3][f] or stance[f] else p0 = from[f] end
		out[f] = p0:Lerp(key[3][f] or stance[f], k)
	end
	return out
end

local HAND = { R = Vector3.new(1.33, 2.3, -0.1), L = Vector3.new(-1.33, 2.3, -0.1) }
local BLADE = 1.6 -- useful blade length past the fist

-- striking point of a solved skeleton, model space at scale 1
function Moves.LimbPoint(limb: string, solved): Vector3
	if limb == "R" or limb == "L" then return solved["LArm" .. limb] * HAND[limb] end
	if limb == "2" then return (solved.LArmR * HAND.R + solved.LArmL * HAND.L) / 2 end
	if limb == "FR" then return solved.FootR * Rig.Joints.FootR end
	if limb == "FL" then return solved.FootL * Rig.Joints.FootL end
	if limb == "B" then return solved.LArmR * (HAND.R + V(0, -BLADE, 0)) end
	return solved.Chest * V(0, 4.6, -0.6)
end

return Moves
