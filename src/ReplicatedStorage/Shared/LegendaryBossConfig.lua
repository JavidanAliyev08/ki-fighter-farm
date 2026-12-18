-- ModuleScript: ReplicatedStorage/Shared/LegendaryBossConfig
-- "The Legendary Super Saiyan" boss döyüşünün bütün tənzimləri. Server (LegendaryFight) və client (HUD / VFX) oxuyur.
--
-- Döyüş: oyunçunun pad-dakı fighterləri (əsgərlər) bossa avtomatik vurur. Zərər/saniyə = boss gücü × DpsPerPower.
-- Boss gücü = bütün pad fighterlərinin tam gücü (rank, Zenkai, variant, silah) × aura Power.
-- Boss fighterlərə toxunmur — skill-ləri OYUNÇULARA atır (qaçmaq lazımdır). Ölən oyunçu döyüşdən çıxır.
-- Rage: zamanla və zərər aldıqca dolur; dolanda Duration saniyə ölümsüzdür, skill-ləri sürətlənir və güclənir.
local C = {}

C.Name = "THE LEGENDARY SUPER SAIYAN"
C.MaxHP = 3e11          -- 300B
C.DpsPerPower = 13        -- hər saniyə: EffectivePower(boss gücü) × bu. Balans (2026-12): ~25M güc 5 nəfər ~4-6 dəq, solo ~20 dəq (bu vaxtlar 10 ilə idi; +30%: boss zərbəni az alırdı)
C.PlayerDmgMult = 0.75    -- bütün skill-lərin oyunçuya zərəri × bu (balans: boss çox güclü idi)
-- Zərər əyrisi: güc DamageRef-dən yuxarı olanda zərər (güc/ref)^DamageExp ilə artır — late game boss-u saniyələrə keçmir
-- (5.8B güc solo: ~1 dəq -> ~4 dəq), 8-16 saatlıq oyunçulara az təsir edir
C.DamageRef = 25e6
C.DamageExp = 0.3 -- 0.25 -> 0.3: maksimum Secret komanda solo ~2.7 dəq
function C.EffectivePower(p: number): number
	if p <= C.DamageRef then return p end
	return C.DamageRef * (p / C.DamageRef) ^ C.DamageExp
end
C.WaitSeconds = 600       -- boss GO basılmasa bu qədər (10 dəqiqə) arenada gözləyir, sonra gedir
C.TimeLimit = 900         -- 15 dəqiqə; vaxt bitsə boss qaçır (məğlubiyyət)
C.Tick = 0.5              -- server zərər addımı
C.ArenaRadius = 110       -- boss bu radiusdan kənara çıxmır (arena mərkəzindən); sərhəd divarı 150-dədir
C.FightRange = 160        -- oyunçu bu məsafədən uzaqdırsa vurmur / vurulmur
C.PlayerHpBonus = { players = 2, bonus = 0.15 } -- döyüş zonasında 2-ci oyunçu olanda bossun canı başdan bu qədər (baza × 0.15) artır; sonra sabit qalır
C.VisualPerKill = 0.10    -- hər öldürmədə bossun görünən ölçüsü +10%
C.VisualMax = 3.0         -- görünən ölçünün maksimumu
C.KillHeal = 0.03         -- hər öldürmədə bossun canı maksimum canın 3%-i qədər bərpa olunur (əvvəl 5%)

C.Rage = {
	perSecond = 0.9,          -- saniyədə +rage
	perHpPercent = 1.2,       -- bossun itirdiyi hər 1% HP üçün +rage (baza)
	lowHpBoost = 2,           -- HP azaldıqca rage qazanma sürəti artır: x(1 + lowHpBoost * (1 - HP%)) (tam HP-də x1, 0-da x3)
	duration = 10,            -- rage müddəti (ölümsüz)
	sizeMult = 1.2,           -- rage zamanı bossun görünən ölçüsü (x1.2, yumşaq böyüyür)
	thresholds = { 0.66, 0.33 }, -- HP bu həddən keçəndə rage dərhal dolur
	damageMult = 1.6,         -- rage-də skill zərəri (əvvəl 1.9)
	cooldownMult = 0.35,      -- rage-də skill-lər arası fasilə
}

C.SkillGap = 0.9 -- skill-lər arası baza fasilə (saniyə, əvvəl 1.0)

-- Hədəf seçimi: lead = oyunçunun hərəkətini qabaqcadan təxmin (sürət × windup × lead), weakest = ən az canlı oyunçunu seçmə şansı
C.Aim = { lead = 0.75, weakest = 0.6 }

-- Sürətli yer dəyişmə (Instant blink): hər skill-dən sonra şans ilə 1..N dəfə oyunçunun yanına teleport olur
C.Reposition = { chance = 1, rageChance = 1, blinks = 3, rageBlinks = 4, gap = 0.25, minDist = 8, maxDist = 16 } -- dash oyunçunun o biri tərəfinə keçir (uzun məsafə)

-- Instant lock-on: boss hədəf oyunçudan "range"-dən uzaqdırsa hər "every" saniyədə dərhal yanına teleport olur;
-- preCast skill-lərindən əvvəl hədəfin düz yanına (dist) teleport edir
C.LockOn = { every = 0.5, range = 11, dist = 5, preCast = { EraserCannon = true, PlanetCrusher = true, GreenNova = true, GiganticRoar = true, LariatRush = true } }

-- Ara replikalar (Gogeta və s.): bu qədər saniyədən bir; öldürmədən sonra gogetaOnKill şansı ilə Gogeta replikası
C.Taunt = { min = 28, max = 45, gogetaOnKill = 0.6 }

-- dmg = oyunçuya zərər (Humanoid HP 100), windup = xəbərdarlıq müddəti, cd = həmin skill-in öz fasiləsi
-- busy = windup-dan sonra skill-in davam etdiyi əlavə vaxt (növbəti skill-ə qədər)
C.Skills = {
	EraserCannon = { label = "Eraser Cannon", weight = 26, cd = 1.8, dmg = 48, windup = 0.8, radius = 15 },
	OmegaBlaster = { label = "Omega Blaster", weight = 18, cd = 4.5, dmg = 72, windup = 1.05, length = 120, width = 14 },
	LariatRush = { label = "Lariat Rush", weight = 16, cd = 3.5, dmg = 62, windup = 0.65, width = 15, maxLength = 85 },
	GiganticMeteor = { label = "Gigantic Meteor", weight = 10, cd = 10, dmg = 100, windup = 2.0, radius = 42 },
	PlanetCrusher = { label = "Planet Crusher", weight = 14, cd = 6, dmg = 58, windup = 0.95, inner = 22, outer = 54, ringDelay = 0.5 },
	BlasterBarrage = { label = "Blaster Barrage", weight = 18, cd = 4, dmg = 40, windup = 0.7, radius = 12, count = 15, stagger = 0.12, busy = 1.8 },
	EraserRain = { label = "Eraser Rain", weight = 30, cd = 3, dmg = 45, windup = 0.85, radius = 13, count = 32, stagger = 0.065, rageOnly = true, busy = 2.1 },
	GiganticRoar = { label = "Gigantic Roar", weight = 0, cd = 0, dmg = 30, windup = 0.6, radius = 60, knockback = 110, air = true }, -- air = havadakılara da dəyir (AirCombat)
	-- YENİ
	BlinkAssault = { label = "Blink Assault", weight = 24, cd = 3.5, dmg = 38, windup = 0.6, radius = 14, count = 7, stagger = 0.34, busy = 2.3 },
	GreenNova = { label = "Green Nova", weight = 13, cd = 7, dmg = 52, windup = 0.95, rings = { { 0, 22 }, { 22, 42 }, { 42, 64 } }, ringDelay = 0.38, busy = 0.9, air = true },
	OmegaSweep = { label = "Omega Sweep", weight = 15, cd = 6, dmg = 58, windup = 0.95, beams = 9, length = 95, width = 9 },
	MeteorStorm = { label = "Meteor Storm", weight = 24, cd = 7, dmg = 50, windup = 1.15, radius = 16, count = 26, stagger = 0.09, rageOnly = true, busy = 2.4 },
	-- PHASE 2 (yalnız dirildikdən sonra): çox böyük AoE-lər
	GigaEraser = { label = "Giga Eraser", weight = 22, cd = 8, dmg = 110, windup = 2.2, radius = 58, phase2Only = true, busy = 0.8 },
	CosmicCross = { label = "Cosmic Cross", weight = 20, cd = 7, dmg = 95, windup = 1.4, length = 150, width = 22, ringR0 = 30, ringR1 = 78, ringDelay = 0.55, phase2Only = true, busy = 1.0 },
	KiDomeBurst = { label = "Ki Dome Burst", weight = 18, cd = 9, dmg = 90, windup = 1.6, rings = { { 0, 34 }, { 34, 72 }, { 72, 115 } }, ringDelay = 0.45, phase2Only = true, busy = 1.2, air = true },
	PillarBarrage = { label = "Pillar Barrage", weight = 22, cd = 6, dmg = 75, windup = 1.0, radius = 15, count = 18, stagger = 0.13, phase2Only = true, busy = 2.0 },
}

-- Phase 2: 1-ci dəfə öləndə Broly Rage cutscene oynayır, sonra Broly bu tənzimlərlə dirilir
C.Phase2 = {
	hpFrac = 0.5,         -- maksimum canın 50%-i ilə dirilir
	scale = 1.55,         -- görünən ölçü çarpanı (daha böyük cüssə)
	damageMult = 1.7,     -- bütün skill zərəri (əvvəl 1.5)
	cooldownMult = 0.7,   -- skill fasilələri (daha sürətli)
	gapMult = 0.65,       -- skill-lər arası boşluq
	blinkGapMult = 0.6,   -- blink/dash-lar arası boşluq
	timeBonus = 120,      -- döyüş vaxtına əlavə saniyə
	cutsceneWait = 52,    -- cutscene serveri siqnal verməsə bu qədər saniyədən sonra özü keçir
	quote = "THIS SHOULD NOT END HERE... I AM THE STRONGEST!",
}

C.Quotes = {
	Start = { "You woke the wrong Saiyan...", "I'll tear you apart. One by one.", "Another insect... come to die." },
	Rage = { "I AM THE DEVIL!!", "RAAAAAGH! I'LL CRUSH YOU ALL!", "IS THAT ALL YOUR ARMY CAN DO?!", "THERE IS NOWHERE TO RUN!", "MORE! GIVE ME MORE!", "PATHETIC INSECTS!" },
	LowHP = { "Impossible... I am the LEGENDARY Super Saiyan!", "You think you can defeat ME?!" },
	Kill = { "One down.", "Weakling!", "Who's next?!", "Too easy!", "Get up! I'm not done with you!" },
	Gogeta = {
		"GOGETA! After these insects, YOU are next!",
		"Where are you hiding, GOGETA?! Come out and face me!",
		"This is just a warm-up... I'm coming for you, Gogeta!",
		"Your fusion won't save you this time, GOGETA!",
		"Gogeta... I will crush you with my bare hands!",
		"Tell Gogeta the Legendary Super Saiyan is coming!",
		"Kakarot... Vegeta... GOGETA! I'll destroy you ALL!",
		"Once I'm done here, I'm hunting down Gogeta!",
	},
	Taunt = {
		"You can't run from me!",
		"Is this all you've got?!",
		"I'm just getting started!",
		"Keep running, insect!",
		"Your army is NOTHING!",
	},
	Blink = { "Too slow!", "Over here!", "Behind you!", "You can't escape!" },
	Defeat = { "This... can't... be..." },
	Escape = { "Too slow. Come back when you're worthy." },
}

-- Qələbə mükafatı (zərər payına görə; hər iştirakçı ən azı minShare alır)
C.Reward = {
	incomeSeconds = 1800,      -- gəlirin 30 dəqiqəsi × zərər payı (vurduğun zərər / bütün zərər)
	minKi = 0,                 -- minimum yoxdur: Ki tam zərər payına mütənasibdir (köhnə: 1.5B)
	minShare = 0,              -- minimum pay yoxdur (köhnə: 0.35)
}

-- Mükafat sandıqları: qələbədən sonra hər oyunçunun yanına düşür, yalnız sahibi açır (E basıb saxla).
-- lifetime saniyədən sonra açılmayan sandıq avtomatik toplanır. kiTiers = zərər payına görə Ki sandığının rarity-si.
C.Chests = {
	lifetime = 180,
	dropTime = 0.9,
	kiTiers = { { 0.5, "Mythic" }, { 0.25, "Legendary" }, { 0.1, "Epic" }, { 0.03, "Rare" }, { 0, "Uncommon" } },
	shards = "Epic",
	zenkaiTiers = { { 0.4, "Mythic" }, { 0.15, "Legendary" }, { 0.05, "Epic" }, { 0, "Rare" } },
	weaponTier = { Common = "Common", Rare = "Rare", Epic = "Epic", Legendary = "Legendary", Mythical = "Mythic", Secret = "Secret" },
}

-- Boss hər 40 dəqiqədən bir arenada peyda olur (Fight.Start); döyüş TimeLimit qədər davam edir
C.Spawn = { interval = 2400 } -- 40 dəqiqə
C.WipeReset = 5 -- hamı ölüb bu qədər saniyə keçəndə boss tam canına qayıdır (reset)
-- Broly's Wrath: boss öldürənlərə 15 dəqiqə 2x (Ki, weapon drop, rankings, speed, damage, trait luck)
C.Wrath = { duration = 900, mult = 2, traitLuck = 2 }

C.SquadOwn = 5   -- öz əsgərlərin (görünən) = döyüşə girən fighter sayı
C.SquadOther = 3 -- digər oyunçuların görünən əsgərləri

C.Colors = {
	Green = Color3.fromRGB(80, 255, 110),
	Telegraph = Color3.fromRGB(255, 120, 40),
	Rage = Color3.fromRGB(255, 50, 60),
}

return C
