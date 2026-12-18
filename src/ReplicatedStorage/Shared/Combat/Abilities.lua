-- ModuleScript: ReplicatedStorage/Shared/Combat/Abilities
-- One signature move for each of the 36 Legendary and higher fighters: moves (poses) + effect blocks on a short timeline.
--   dur     whole length in seconds
--   moves   { time, move name, approach? }   approach: "step" "dash" "blink" "stay" (default "stay")
--   blocks  b(time, kind, { ...see FightFx })   k = hit strength; the block with k = 1 is the main hit
-- Names here are for the code and the admin panel only.
local RGB = Color3.fromRGB
local GOLD, BLUE, PINK, GREEN, RED = RGB(255, 215, 80), RGB(90, 190, 255), RGB(255, 110, 200), RGB(120, 255, 120), RGB(255, 70, 60)
local PURPLE, WHITE, CYAN, SILVER = RGB(165, 70, 255), RGB(255, 255, 255), RGB(110, 240, 255), RGB(215, 225, 245)

local Abilities = {}
local function b(at: number, kind: string, d)
	d.at, d.kind = at, kind
	return d
end

Abilities.List = {
	-- Legendary
	HiddenKid = { name = "Blade Fan", dur = 1.45, moves = { { 0, "SlashUp", "dash" }, { 0.4, "SlashDown", "step" }, { 0.85, "KiShot" } },
		blocks = { b(0.2, "slash", { n = 8, gap = 0.07, fan = true, color = SILVER }), b(1.03, "ball", { size = 1.6, color = GOLD, k = 1 }) } },
	SuperVexar = { name = "Energy Drain", dur = 1.75, moves = { { 0, "KiShot" }, { 0.85, "Hammer", "step" } },
		blocks = { b(0.2, "beam", { pull = true, from = "hand", dur = 0.7, w = 0.6, color = RED, k = 0.3 }), b(1.35, "quake", { r = 5, k = 1 }) } },
	AscendedIIKairo = { name = "Eye Sweep", dur = 1.2, moves = { { 0, "Point" } },
		blocks = { b(0.2, "beam", { from = "eyes", dur = 0.75, w = 0.28, sweep = 3, color = RED, k = 1 }) } },
	AscendedIIVexar = { name = "Twin Rush", dur = 1.3, moves = { { 0, "Cross", "dash" }, { 0.35, "FrontKick", "step" }, { 0.66, "RoundKick", "step" } },
		blocks = { b(0.12, "clones", { n = 1, dur = 0.45, color = GOLD, k = 0.5 }), b(0.2, "rush", { n = 2, gap = 0.16, color = PURPLE }), b(0.82, "pulse", { color = GOLD, k = 1 }) } },
	AscendedIIKael = { name = "Kick Chain Disc", dur = 1.55, moves = { { 0, "SpinKick", "blink" }, { 0.42, "RoundKick", "step" }, { 0.86, "DiscThrow" } },
		blocks = { b(0.84, "blink", { to = "home", color = PINK }), b(1.12, "disc", { color = PINK, size = 2.6, k = 1 }) } },
	AscendedIIIKairo = { name = "Barrier Burst", dur = 1.25, moves = { { 0, "PowerUp" } },
		blocks = { b(0.1, "dome", { on = "self", mode = "shield", r = 4, dur = 0.5, color = GREEN, silent = true }), b(0.6, "dome", { on = "self", r = 8, dur = 0.35, color = GREEN, k = 1 }) } },
	CorruptVexar = { name = "Ground Flash", dur = 1.6, moves = { { 0.1, "Hammer" } },
		blocks = { b(0.6, "quake", { on = "self", r = 4, color = GOLD, k = 0.5 }), b(0.75, "beam", { from = "ground", w = 3.4, dur = 0.65, color = GOLD, k = 1 }) } },
	PerfectHexis = { name = "Finger Storm", dur = 1.75, moves = { { 0, "Point" }, { 0.6, "OrbThrow" } },
		blocks = { b(0.18, "volley", { n = 5, gap = 0.07, size = 0.3, blade = true, color = PINK, k = 0.4 }), b(0.75, "orb", { from = "above", size = 3.6, dark = true, charge = 0.5, travel = 0.25, color = PURPLE }) } },
	UnleashedKael = { name = "Golden Rush Wave", dur = 2.1, moves = { { 0, "Cross", "dash" }, { 0.28, "Uppercut", "step" }, { 0.6, "KiBeam" } },
		blocks = { b(0.58, "blink", { to = "home", color = GOLD }), b(1.2, "beam", { w = 1.8, dur = 0.65, color = BLUE, k = 1 }) } },

	-- Mythic
	SuperBubbo = { name = "Big Flash", dur = 1.1, moves = { { 0, "KiShot" } },
		blocks = { b(0.18, "beam", { from = "hand", w = 2.6, dur = 0.6, color = GOLD, k = 1 }), b(0.25, "dome", { r = 4, dur = 0.4, color = GOLD, k = 0.6 }) } },
	KidBubbo = { name = "Ghost Trio", dur = 1.5, moves = { { 0, "PowerUp" } },
		blocks = { b(0.3, "clones", { n = 3, dur = 0.7, color = WHITE, k = 1 }) } },
	Vexkai = { name = "Shell and Wave", dur = 2.05, moves = { { 0, "PowerUp" }, { 0.5, "KiBeam" } },
		blocks = { b(0.1, "dome", { on = "self", mode = "shield", r = 3.8, dur = 0.5, color = GREEN, silent = true }), b(1.12, "beam", { w = 2, dur = 0.7, color = GREEN, k = 1 }) } },
	SuperVexkai = { name = "One Hand Wave", dur = 1.5, moves = { { 0, "KiShot" }, { 0.36, "Point" }, { 0.85, "Point" } },
		blocks = { b(0.05, "dome", { on = "self", r = 3, dur = 0.3, color = GOLD, silent = true }), b(0.5, "beam", { from = "hand", w = 2.2, dur = 0.8, color = BLUE, spiral = WHITE, k = 1 }) } },
	Kairex = { name = "Golden Dome", dur = 1.35, moves = { { 0, "PowerUp" } },
		blocks = { b(0.3, "quake", { on = "self", r = 5, color = GOLD, k = 0.3 }), b(0.35, "dome", { on = "self", r = 9, dur = 0.6, color = GOLD, k = 1 }) } },
	FlameDivineKairo = { name = "Launch Fist", dur = 1.6, moves = { { 0, "Uppercut", "dash" }, { 0.66, "Haymaker", "step" } },
		blocks = { b(0.3, "rush", { n = 2, gap = 0.14, color = GOLD, k = 0.5 }), b(0.6, "orb", { from = "hand", size = 2.4, charge = 0.4, travel = 0.12, color = GOLD }) } },
	FlameDivineVexar = { name = "Three Heavy Steps", dur = 2.2, moves = { { 0, "Hook", "step" }, { 0.5, "Stomp", "step" }, { 1.26, "Haymaker", "step" } },
		blocks = { b(0.2, "quake", { r = 3, rocks = 3, color = WHITE, k = 0.4 }), b(0.96, "quake", { r = 5, rocks = 5, color = WHITE, k = 0.6 }), b(1.72, "quake", { r = 8, rocks = 9, color = WHITE, k = 1 }) } },
	GoldenZarkon = { name = "Pink Squeeze", dur = 1.65, moves = { { 0.05, "DoublePalm" }, { 0.64, "Hammer" } },
		blocks = { b(0.29, "dome", { mode = "close", r = 4, dur = 0.7, color = PINK, k = 1 }), b(1.14, "quake", { r = 4, color = PINK, k = 0.5 }) } },
	VossAssassin = { name = "Wild Ball", dur = 1.8, moves = { { 0, "SpinKick", "dash" }, { 0.56, "OrbThrow" } },
		blocks = { b(0.1, "rush", { n = 4, gap = 0.09, color = PINK, k = 0.4 }), b(0.5, "blink", { to = "home", color = PINK }), b(0.6, "orb", { size = 4.5, charge = 0.66, travel = 0.25, color = PINK }) } },
	ToppGuard = { name = "Dark Spear", dur = 1.35, moves = { { 0, "DiscThrow" }, { 0.6, "SlashDown", "dash" } },
		blocks = { b(0.36, "volley", { n = 1, size = 1, blade = true, color = PURPLE, travel = 0.14, k = 0.6 }), b(0.82, "slash", { n = 3, gap = 0.12, cross = true, color = RED, k = 1 }) } },
	DyzSwift = { name = "Fire Steps", dur = 1.5, moves = { { 0.1, "Cross", "blink" }, { 0.45, "Jab", "step" }, { 0.78, "DoublePalm", "step" } },
		blocks = { b(0.4, "blink", { to = "behind", color = RED }), b(0.74, "blink", { to = "front", color = RED }), b(0.8, "dome", { r = 5, dur = 0.3, color = RED, k = 1 }) } },

	-- Divine
	LordBast = { name = "Crossing Discs", dur = 1.1, moves = { { 0, "DiscThrow" } },
		blocks = { b(0.36, "disc", { n = 2, size = 3, color = GOLD, k = 1 }) } },
	WhelAttendant = { name = "Frozen Second", dur = 1.15, moves = { { 0.46, "Cross", "blink" } },
		blocks = { b(0.2, "timestop", { dur = 0.4, hits = 5, color = PURPLE, k = 1 }) } },
	SSJ4Vegeta = { name = "Crossed Beam", dur = 1.8, moves = { { 0, "KiBeam" } },
		blocks = { b(0.2, "dome", { on = "self", r = 3, dur = 0.35, color = RED, silent = true }), b(0.62, "beam", { w = 2.4, dur = 0.7, color = RED, spiral = BLUE, k = 1 }) } },
	AzureVexar = { name = "Halo Blades", dur = 1.6, moves = { { 0, "Point" }, { 0.5, "Point" }, { 1.0, "Point" } },
		blocks = { b(0.25, "volley", { n = 10, gap = 0.07, from = "halo", blade = true, size = 0.5, color = WHITE, color2 = PINK, travel = 0.25, k = 0.7 }), b(1.2, "slash", { n = 2, gap = 0.1, cross = true, color = PINK, k = 1 }) } },
	AzureCrimsonKairo = { name = "Broken Field", dur = 1.4, moves = { { 0, "Point" }, { 0.5, "Point" } },
		blocks = { b(0.25, "dome", { mode = "close", r = 4.5, dur = 0.75, color = PURPLE, k = 1 }), b(0.3, "volley", { n = 8, gap = 0.06, from = "sky", size = 0.6, color = PURPLE, k = 0.3 }) } },
	JornTitan = { name = "Curving Rays", dur = 1.35, moves = { { 0, "PowerUp" } },
		blocks = { b(0.3, "volley", { n = 11, gap = 0.045, curve = 6, size = 0.7, color = GREEN, color2 = RED, travel = 0.3, k = 1 }) } },
	SilverSignKairo = { name = "Splitting Blade", dur = 1.5, moves = { { 0, "Thrust", "dash" }, { 0.6, "SlashDown", "step" } },
		blocks = { b(0.2, "beam", { from = "hand", w = 0.9, dur = 0.45, color = CYAN, k = 0.5 }), b(0.84, "slash", { n = 6, gap = 0.02, fan = true, size = 3.6, color = CYAN, k = 1 }) } },
	JanembaDivine = { name = "Rift Fist", dur = 1.1, moves = { { 0, "Cross" }, { 0.3, "Point" } },
		blocks = { b(0.16, "rift", { color = RED, fist = RGB(220, 60, 70), dur = 0.7, k = 1 }) } },
	AzureKairex = { name = "Giant Slam", dur = 1.6, moves = { { 0, "PowerUp" }, { 0.4, "Hammer", "step" } },
		blocks = { b(0.1, "dome", { on = "self", r = 5, dur = 0.3, color = RGB(255, 160, 60), silent = true }), b(0.9, "quake", { r = 9, rocks = 10, color = RGB(255, 160, 60), k = 1 }) } },

	-- Secret
	SilverInstinctKairo = { name = "Glare", dur = 1.85, moves = { { 0, "Point" }, { 0.86, "Haymaker", "step" } },
		blocks = { b(0.1, "pulse", { from = "eyes", color = RED, k = 0.4 }), b(0.35, "pulse", { from = "eyes", color = RED, k = 0.5 }), b(0.6, "pulse", { from = "eyes", color = RED, k = 0.6 }), b(1.32, "quake", { r = 9, rocks = 10, color = RED, k = 1 }) } },
	AzureVexkai = { name = "Spiral Beam", dur = 1.6, moves = { { 0.1, "Point" }, { 0.6, "Point" }, { 1.0, "Point" } },
		blocks = { b(0.1, "dome", { on = "self", r = 3.5, dur = 0.35, color = SILVER, silent = true }), b(0.5, "beam", { from = "finger", w = 0.9, dur = 0.85, color = SILVER, spiral = PURPLE, k = 1 }) } },
	BeastKael = { name = "Rising Pain", dur = 1.75, moves = { { 0, "PowerUp" }, { 0.75, "KiVolley" } },
		blocks = { b(0.1, "dome", { on = "self", r = 3, dur = 0.3, color = PURPLE, silent = true }), b(0.45, "dome", { on = "self", r = 5, dur = 0.3, color = PURPLE, silent = true }), b(0.95, "volley", { n = 7, gap = 0.06, size = 1.1, color = PURPLE, travel = 0.16, k = 1 }) } },
	OzarPrime = { name = "Silver Touch", dur = 1.5, moves = { { 0.98, "Cross", "step" } },
		blocks = { b(0.05, "rush", { n = 4, gap = 0.17, color = SILVER, k = 0.2 }), b(0.8, "timestop", { dur = 0.35, hits = 1, color = SILVER, k = 1 }) } },
	BrakkBerserker = { name = "Star Dust", dur = 1.5, moves = { { 0, "DoublePalm" }, { 0.62, "KiShot" } },
		blocks = { b(0.1, "orb", { from = "hand", size = 2.2, charge = 0.7, travel = 0.25, color = CYAN }), b(1.06, "volley", { n = 8, gap = 0.03, from = "sky", size = 0.35, color = GOLD, color2 = PINK, spread = 2.5, travel = 0.25, k = 0.3 }) } },
	EgoVexar = { name = "Black Flash", dur = 1.15, moves = { { 0.44, "Cross", "step" } },
		blocks = { b(0.1, "blink", { to = "behind", color = RGB(20, 10, 30) }), b(0.3, "timestop", { dur = 0.3, hits = 6, color = PURPLE, k = 1 }), b(0.62, "quake", { r = 5, color = PURPLE, k = 0.5 }) } },

	-- Fusion (FusionConfig)
	PiccoloNail = { name = "Twin Namek Beam", dur = 1.6, moves = { { 0.1, "Point" }, { 0.6, "Point" } },
		blocks = { b(0.1, "clones", { n = 1, dur = 0.5, color = GREEN, k = 0.3 }), b(0.6, "beam", { from = "finger", w = 0.7, dur = 0.75, color = GOLD, spiral = GREEN, k = 1 }) } },
	SuperGogeta = { name = "Rainbow Dust", dur = 1.6, moves = { { 0, "RoundKick", "dash" }, { 0.6, "KiShot" } },
		blocks = { b(0.15, "rush", { n = 3, gap = 0.1, color = GOLD, k = 0.4 }), b(0.95, "volley", { n = 10, gap = 0.03, size = 0.4, color = PINK, color2 = CYAN, spread = 2, travel = 0.2, k = 1 }) } },
	SuperVegito = { name = "Spirit Blade", dur = 1.5, moves = { { 0, "Thrust", "dash" }, { 0.6, "SlashDown", "step" } },
		blocks = { b(0.2, "beam", { from = "hand", w = 0.9, dur = 0.45, color = GOLD, k = 0.5 }), b(0.84, "slash", { n = 3, gap = 0.08, cross = true, size = 3.8, color = GOLD, k = 1 }) } },
	VoidZarkon = { name = "Turn to Dust", dur = 1.6, moves = { { 0.1, "Point" }, { 0.75, "Point" } },
		blocks = { b(0.1, "orb", { from = "hand", size = 1.6, charge = 0.35, travel = 0.15, color = PURPLE, k = 0.4 }), b(0.7, "dome", { mode = "close", r = 4, dur = 0.5, color = PURPLE, k = 1 }) } },
}

function Abilities.Of(fighterId: string?)
	return fighterId and Abilities.List[fighterId] or nil
end

return Abilities
