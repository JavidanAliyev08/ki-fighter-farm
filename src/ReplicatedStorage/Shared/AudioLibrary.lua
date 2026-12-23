-- ModuleScript: ReplicatedStorage/Shared/AudioLibrary
-- Every sound and song of the game in one place. Played by Shared/GameAudio (client).
--   Music[key] = { id, name, vol, resume = goes on where it stopped, hook = second where the best part starts, loop = second to go back to (default = hook), fallback = key }
--   Sfx[name]  = { ids = {...}, vol, speed = { min, max }, gap = seconds between two plays, max = voices, range = studs (3D) }
-- The songs marked FAN are covers / fan tracks from the Creator Store: their rights are not confirmed. Fine for testing,
-- replace them before a public release (set another id, or 0 = the fallback plays).
local Lib = {}

-- YOUR OWN ULTRA INSTINCT TRACK: when you own the rights and uploaded the song, put its id here (0 = the store cover plays).
-- hook = the second in YOUR file that must hit exactly when Ultra Instinct bursts out.
Lib.UltraInstinct = { id = 0, hook = 60 }

Lib.Music = {
	-- world
	farm1 = { id = 1838864483, name = "Sensei", vol = 0.26, hook = 0, next = "farm2" },
	farm2 = { id = 1838864418, name = "Fushigi", vol = 0.26, hook = 0, next = "farm1" },
	lookout = { id = 1845532448, name = "Kami's Lookout", vol = 0.35, hook = 31, loop = 0 },
	chamber = { id = 1846999385, name = "Time Chamber", vol = 0.35, hook = 19, loop = 0 },
	tower = { id = 9046674561, name = "Infinity Tower", vol = 0.4, hook = 103, loop = 0 },
	top = { id = 9046414224, name = "Tournament of Power", vol = 0.45, hook = 101, loop = 0 },
	invasion = { id = 9040159960, name = "Frieza Force", vol = 0.42, hook = 120, loop = 0 },
	beerus = { id = 1838551095, name = "Beerus", vol = 0.35, hook = 80, loop = 0 },
	-- Dragon Ball game style (Budokai / Tenkaichi menus): funk, slap bass, fast guitars. Licensed Roblox catalogue (APM)
	shop = { id = 9046290886, name = "Capsule Corp Funk", vol = 0.32, hook = 69, loop = 19, resume = true },
	roster = { id = 1836523952, name = "Fighter Select", vol = 0.32, hook = 37, loop = 0, resume = true },
	budokai = { id = 9043386890, name = "Tenkaichi Budokai", vol = 0.32, hook = 60, loop = 0, resume = true },
	training = { id = 9043385371, name = "Training Arc", vol = 0.3, hook = 53, loop = 0, resume = true },
	towerboss = { id = 9042826949, name = "Budokai Boss", vol = 0.5, hook = 20, loop = 6 },
	-- menu songs (intro logo -> first minute on the farm)
	chala = { id = 139780189764790, name = "Cha-La Head-Cha-La", vol = 0.45, hook = 1, fallback = "farm1" }, -- FAN
	dandan = { id = 113771428513031, name = "Dan Dan Kokoro Hikareteku", vol = 0.45, hook = 62, fallback = "chala" }, -- FAN
	-- bosses and cutscenes
	broly = { id = 9038254050, name = "Broly", vol = 0.5, hook = 159, loop = 0 },
	broly2 = { id = 9038254290, name = "Broly - Rage", vol = 0.55, hook = 161, loop = 0 },
	wish = { id = 1843770513, name = "Zamasu's Wish", vol = 0.4, hook = 6 },
	black = { id = 1843640242, name = "Goku Black", vol = 0.5, hook = 50, loop = 0 },
	rose = { id = 9041780929, name = "Super Saiyan Rose", vol = 0.52, hook = 87, loop = 0 },
	tension = { id = 1837463124, name = "Tension", vol = 0.4, hook = 52, loop = 0 },
	shenron = { id = 1843770513, name = "Shenron", vol = 0.4, hook = 6 },
	-- character themes
	ui = { id = 107262355591095, name = "Ultra Instinct (Ultimate Battle)", vol = 0.6, hook = 201, loop = 145, fallback = "ui2" }, -- FAN
	ui2 = { id = 79250502946467, name = "Ultra Instinct", vol = 0.55, hook = 61, fallback = "awaken" }, -- FAN
	goku = { id = 71513486182564, name = "Super Saiyan Goku", vol = 0.5, hook = 15, fallback = "ganbatte" }, -- FAN
	vegeta = { id = 130982150855564, name = "Final Flash", vol = 0.5, hook = 111, fallback = "awaken" }, -- FAN
	gohan = { id = 81405923816676, name = "Super Saiyan 2", vol = 0.5, hook = 74, fallback = "ganbatte" }, -- FAN
	frieza = { id = 113518372359765, name = "Golden Frieza", vol = 0.5, hook = 80, fallback = "invasion" }, -- FAN
	buu = { id = 106058359539266, name = "Goku vs Majin Buu", vol = 0.5, hook = 1, fallback = "awaken" }, -- FAN
	zamasu = { id = 77730408531782, name = "Goku Black Rose", vol = 0.5, hook = 148, fallback = "rose" }, -- FAN
	gogeta = { id = 136793394987081, name = "Gogeta vs Janemba", vol = 0.5, hook = 103, fallback = "awaken" }, -- FAN
	vegito = { id = 90405263385697, name = "Vegito", vol = 0.5, hook = 1, fallback = "awaken" }, -- FAN
	universe = { id = 1836552129, name = "Universe Rivals", vol = 0.45, hook = 87 },
	ganbatte = { id = 140373881827553, name = "Ganbatte", vol = 0.45, hook = 121, fallback = "challenge" },
	awaken = { id = 122960510610845, name = "Awaken", vol = 0.45, hook = 91, fallback = "challenge" },
	challenge = { id = 1836691037, name = "Extreme Challenge", vol = 0.42, hook = 4 },
}
Lib.MenuSongs = { "chala", "dandan" }
-- window title (PanelStyle.window / UIFx.nameWindow) -> song while it is open
Lib.WindowSongs = {
	["Capsule Shop"] = "shop", ["Weapon Shop"] = "shop", ["Trait Shop"] = "shop", ["Aura Shop"] = "shop",
	["Game Passes"] = "shop", ["Upgrades"] = "shop",
	["Inventory"] = "roster", ["My Capsules"] = "roster", ["Index"] = "roster", ["Rankings"] = "roster",
	["Tenkaichi Budokai"] = "budokai",
	["Training Yard"] = "training", ["Skill Tree"] = "training", ["King Kai • Evolution"] = "training",
}

-- fighter id -> theme (all others: by rarity)
Lib.FighterThemes = {
	OzarPrime = "ui",
	UnitSeventeen = "goku", UnleashedKael = "goku", FlameDivineKairo = "goku", DyzSwift = "goku",
	UnitEighteen = "vegeta", SuperBubbo = "vegeta", Kairex = "vegeta", SSJ4Vegeta = "vegeta", BeastKael = "vegeta",
	SuperVexkai = "gohan", FlameDivineVexar = "gohan", AzureVexkai = "gohan",
	PerfectHexis = "frieza", LordBast = "frieza", EgoVexar = "frieza",
	GoldenZarkon = "buu", VossAssassin = "buu",
	AzureVexar = "zamasu",
	BrakkBerserker = "gogeta", SuperGogeta = "gogeta", GogetaBlue = "gogeta", JanembaDivine = "gogeta",
	SilverSignKairo = "vegito", SuperVegito = "vegito", VegitoBlue = "vegito",
	SilverInstinctKairo = "universe", WhelAttendant = "universe", AzureCrimsonKairo = "universe",
	VoidZarkon = "beerus",
}
function Lib.ThemeOf(fighterId: string): string
	local key = Lib.FighterThemes[fighterId]
	if key then return key end
	local Config = require(script.Parent:WaitForChild("GameConfig"))
	local f = Config.FighterById[fighterId]
	local r = f and Config.RarityById[f.rarity]
	local order = r and r.order or 1
	return order >= 6 and "awaken" or order >= 4 and "ganbatte" or "challenge"
end

Lib.Sfx = {
	-- interface
	click = { ids = { 9119717523 }, vol = 0.3, speed = { 1, 1.08 }, gap = 0.04, max = 3 },
	pop = { ids = { 9119669074 }, vol = 0.35, speed = { 0.95, 1.1 }, gap = 0.05 },
	coin = { ids = { 9113849492, 9113849445 }, vol = 0.4, gap = 0.4 },
	register = { ids = { 9113728049 }, vol = 0.4, gap = 0.4 },
	error = { ids = { 9113085801 }, vol = 0.25, gap = 0.3, dur = 0.6 },
	ding = { ids = { 9126073011, 9126073001 }, vol = 0.4, gap = 0.12 },
	beep = { ids = { 9118777437 }, vol = 0.35, gap = 0.2, dur = 1.2 },
	siren = { ids = { 9118805558 }, vol = 0.35, gap = 5, dur = 4 },
	-- hits
	punch = { ids = { 9117969687, 9117969717 }, vol = 0.5, speed = { 0.92, 1.12 }, gap = 0.07, range = 70 },
	farmPunch = { ids = { 9117969687, 9117969717 }, vol = 0.26, speed = { 0.95, 1.2 }, gap = 0.16, range = 45 },
	heavyPunch = { ids = { 9120728815 }, vol = 0.65, speed = { 0.9, 1.05 }, gap = 0.1, range = 110 },
	deepHit = { ids = { 9125484743 }, vol = 0.8, gap = 0.1, range = 160 },
	bass = { ids = { 9125404320 }, vol = 0.9, gap = 0.2, range = 220 },
	metalBoom = { ids = { 9116892160 }, vol = 0.7, gap = 0.2, range = 200 },
	slash = { ids = { 9120742716 }, vol = 0.6, speed = { 0.9, 1.1 }, gap = 0.08, range = 110 },
	-- movement
	dash = { ids = { 9126229255 }, vol = 0.45, speed = { 0.95, 1.1 }, gap = 0.12, range = 70, dur = 1 },
	whoosh = { ids = { 9120709477 }, vol = 0.5, speed = { 0.92, 1.08 }, gap = 0.08, range = 90 },
	teleport = { ids = { 9125648149 }, vol = 0.5, speed = { 1, 1.15 }, gap = 0.1, range = 80, dur = 1.5 },
	sonicBoom = { ids = { 9120769331 }, vol = 0.6, gap = 0.4, range = 160 },
	-- ki
	kiShot = { ids = { 9116228469 }, vol = 0.4, speed = { 0.95, 1.15 }, gap = 0.08, range = 80, dur = 1.5 },
	kiBlast = { ids = { 9125544480, 9114314399 }, vol = 0.5, speed = { 0.95, 1.05 }, gap = 0.12, range = 130 },
	zap = { ids = { 9114277757, 9120985853 }, vol = 0.4, speed = { 0.9, 1.15 }, gap = 0.1, range = 90, dur = 1.5 },
	powerUp = { ids = { 9114583503, 9117297453, 9117882503 }, vol = 0.6, gap = 0.3, range = 120 },
	transform = { ids = { 9116426727 }, vol = 0.7, gap = 0.5 },
	magic = { ids = { 9116395085 }, vol = 0.5, gap = 0.3 },
	sparkle = { ids = { 9125635650 }, vol = 0.55, gap = 0.2, range = 90 },
	riser = { ids = { 9125626856 }, vol = 0.6, gap = 0.5 }, -- 3.1 s, peak at the end
	riserLong = { ids = { 9125626779 }, vol = 0.6, gap = 0.5 }, -- 5.5 s, peak at the end
	-- big booms and nature
	explosion = { ids = { 9114224354 }, vol = 0.7, speed = { 0.92, 1.08 }, gap = 0.12, range = 240 },
	cosmicBoom = { ids = { 9126102254 }, vol = 0.8, gap = 0.4, range = 400 },
	thunder = { ids = { 9120016037 }, vol = 0.6, gap = 0.5, max = 2 },
	lightning = { ids = { 9116282791, 9126068434 }, vol = 0.5, speed = { 0.95, 1.1 }, gap = 0.15, range = 220 },
	groundCrack = { ids = { 9114219688 }, vol = 0.6, gap = 0.2 },
	rockCrack = { ids = { 9125869504 }, vol = 0.6, gap = 0.2, range = 120 },
	debris = { ids = { 9114221862 }, vol = 0.55, gap = 0.3 },
	glass = { ids = { 9114591515, 9114590265 }, vol = 0.55, gap = 0.15, range = 90 },
	fireWhoosh = { ids = { 9114446277 }, vol = 0.55, gap = 0.2 },
	wind = { ids = { 9120698415 }, vol = 0.35 },
	rumble = { ids = { 9112863325 }, vol = 0.6 },
	crackle = { ids = { 9114468521 }, vol = 0.45 },
	throb = { ids = { 9116329971 }, vol = 0.5 },
	heartbeat = { ids = { 9119855896, 9119855716 }, vol = 0.6, gap = 0.2 },
	-- voices and creatures
	evilLaugh = { ids = { 9116239333, 9116239334 }, vol = 0.7, gap = 1 },
	scream = { ids = { 9125652949, 9125651408 }, vol = 0.65, gap = 0.5 },
	dragonRoar = { ids = { 9120030507, 9120028291 }, vol = 0.85, gap = 1 },
	monsterRoar = { ids = { 9113980507 }, vol = 0.85, gap = 0.8, range = 260 },
	breathing = { ids = { 9113984056, 9113984054 }, vol = 0.6 },
	purr = { ids = { 9113984526 }, vol = 0.5, gap = 1 },
	victory = { ids = { 9047100191 }, vol = 0.55, gap = 6, dur = 6 },
	crowd = { ids = { 9120975204 }, vol = 0.45, gap = 2 },
	-- props
	eggCrack = { ids = { 9113959343, 9113959071 }, vol = 0.55, speed = { 0.95, 1.2 }, gap = 0.06 },
	gong = { ids = { 9125585534, 9114630316 }, vol = 0.65, gap = 0.5 },
	shipHover = { ids = { 9119412790 }, vol = 0.5 },
	shipDoor = { ids = { 9125975673 }, vol = 0.6, gap = 1 },
	shipLand = { ids = { 9125772427, 9117730563 }, vol = 0.6, gap = 0.5 },
	land = { ids = { 9125484743 }, vol = 0.28, speed = { 1.2, 1.4 }, gap = 0.15, range = 60 },
}

-- Broly rage cutscene (names of ReplicatedStorage.Sounds; an id set there by hand wins)
Lib.BrolyRage = {
	BrolyLowBreathing = 9113984056, GroundCrack = 9114219688, RageGrowl = 9113980507, PowerUp = 9114583503,
	TransformScream = 9125652949, CosmicBreak = 9126102254, FinalBassHit = 9125404320,
	Heartbeat = 9116329971, DarkAmbient = 9112863325, CosmicAmbience = 9116395085, GlassBreak = 9114591515,
}

function Lib.Asset(id: number): string
	return "rbxassetid://" .. id
end

return Lib
