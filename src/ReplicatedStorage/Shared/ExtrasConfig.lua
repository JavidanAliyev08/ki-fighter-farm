-- ModuleScript: ReplicatedStorage/Shared/ExtrasConfig
-- Lore əlavələri (server: GameServer Actions, UI: ExtrasUI.client.lua):
--   Dragon Radar (Bulma) - ən yaxın Dragon Ball-un istiqaməti / məsafəsi. data.Radar = true
--   Kaioken (King Kai öyrədir) - müvəqqəti Tower / boss Power çarpanı, yüksək səviyyədə bədən gərginliyi (KO). data.Kaioken = öyrənilən ən yüksək səviyyə
--   Flying Nimbus - "qəlbi təmiz" olanlar (Kaz Varro kontraktları) uçan buludla gəzir. data.Nimbus = true (açılanda)
--   Gravity Room (Capsule Corp) - Gravity Dome boost-unu gücləndirir və uzadır. data.GravityLevel = 1..#Levels
local C = {}

C.Radar = {
	price = 100_000,
	range = 2000, -- bundan uzaq toplar göstərilmir
}

C.Kaioken = {
	learnRange = 35, -- öyrənmək üçün King Kai-a məsafə (workspace.KingKai)
	Levels = {
		{ name = "Kaioken", mult = 2, duration = 90, cooldown = 300, learn = 1e6, strain = 0 },
		{ name = "Kaioken x3", mult = 3, duration = 75, cooldown = 480, learn = 15e6, strain = 0 },
		{ name = "Kaioken x10", mult = 10, duration = 60, cooldown = 900, learn = 400e6, strain = 0.25 },
		{ name = "Kaioken x20", mult = 20, duration = 45, cooldown = 1500, learn = 5e9, strain = 0.5 },
	},
	-- strain: bitəndə bu ehtimalla pad-dakı fighterlər TowerConfig.KORecoverSeconds müddətinə KO olur (bədən dözmür)
}

C.Nimbus = {
	questIndex = 6, -- Kaz Varro-nun ilk 5 kontraktı bitib (data.Quest.Index >= 6) = "qəlbi təmiz"
	speed = 90,
	climb = 58,
	key = Enum.KeyCode.N,
}

C.Gravity = {
	Levels = {
		{ name = "10x Gravity", mult = 1.5, extra = 0, price = 0 },
		{ name = "50x Gravity", mult = 1.75, extra = 300, price = 2e6 },
		{ name = "100x Gravity", mult = 2, extra = 600, price = 25e6 },
		{ name = "300x Gravity", mult = 2.5, extra = 900, price = 300e6 },
		{ name = "500x Gravity", mult = 3, extra = 1200, price = 3e9 },
	},
	-- mult = Gravity Dome boost-unun Ki çarpanı (EventsServer 1.5 verir, server səviyyəyə görə əvəz edir), extra = əlavə saniyə
	-- Hər bitən Gravity Dome sessiyası Training Yard-dakı fighterlərə bu qədər Training tick-i (Zenkai XP) verir: (səviyyə - 1) × ZenkaiTicksPerLevel
	ZenkaiTicksPerLevel = 4,
}

-- Fusion Dance (Metamoran): eyni rarity-li 2 fighter `duration` saniyəlik birləşir. Host gücü x powerMult,
-- partner "içəridə" (güc 0, gəlir 0). Bitəndə ayrılırlar. data.Fusion = { host, part, untilT, cdUntil }
-- Item sahələri: fuseUntil (os.time), fuseRole = "host" | "part". TowerConfig.ItemPower / GameServer itemIncome oxuyur.
C.Fusion = {
	duration = 1800, -- 30 dəqiqə (lore)
	cooldown = 7200, -- bitəndən sonra yenidən 2 saat
	powerMult = 3,
	incomeMult = 3, -- host-un Ki gəliri (partner 0 verir, cəmi yenə də artır)
	minLevel = 10, -- hər iki fighter ən azı bu səviyyədə (rəqs öyrənmək üçün güc lazımdır)
	-- Kami's Lookout-da Piccolo öyrədir (data.FusionLearned), Fusion yalnız onun yanında edilir
	learnCost = 2_000_000,
	piccoloRange = 40,
}

-- Saiyan Zenkai: boss döyüşündə (Broly / Goku Black) ölən oyunçunun pad-dakı ən güclü squad-ında olan
-- Saiyan fighterləri "ölümdən qayıdıb güclənir": cari Zenkai səviyyəsinin xpFrac qədər XP (cooldown saniyədə 1 dəfə)
C.SaiyanZenkai = {
	xpFrac = 0.4,
	cooldown = 120,
	squad = 5,
	-- GameConfig id-ləri (göstərilən adlar Dragon Ball personajlarıdır)
	ids = {
		RivenBlade = true, RukkoHeavy = true, GlimFreezer = true, DyzSwift = true, SSJ4Vegeta = true, JornTitan = true,
		OzarPrime = true, BrakkBerserker = true, SuperBubbo = true, KidBubbo = true, UnleashedKael = true, BeastKael = true,
		Kairex = true, HiddenKid = true, FlameDivineKairo = true, SilverSignKairo = true, UnitSeventeen = true, UnitEighteen = true,
		AscendedIIVexar = true, FlameDivineVexar = true, SuperVexkai = true, AzureVexkai = true,
	},
}

function C.FusionPowerMult(item): number
	local t = item and tonumber(item.fuseUntil)
	if not t or os.time() >= t then return 1 end
	if item.fuseRole == "host" then return C.Fusion.powerMult end
	if item.fuseRole == "part" then return 0 end
	return 1
end

function C.FusionIncomeMult(item): number
	local t = item and tonumber(item.fuseUntil)
	if not t or os.time() >= t then return 1 end
	if item.fuseRole == "host" then return C.Fusion.incomeMult or 1 end
	if item.fuseRole == "part" then return 0 end
	return 1
end

return C
