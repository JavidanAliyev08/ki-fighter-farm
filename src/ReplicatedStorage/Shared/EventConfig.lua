--!strict
-- Ki Fighter Farm - event tuning. Every time is in seconds.
-- Rewards are "seconds of your current Ki/s income", so they stay meaningful
-- at every stage of the game; min* values are the floor for new players.

local E = {}

-- Grand Ki Tournament: players step onto the arena stage during sign-up.
-- When sign-up closes, each fighter's team power is rolled with some luck
-- and the top three win.
E.Tournament = {
	interval = 360,          -- time between tournaments
	firstDelay = 60,         -- first tournament after server start
	signupTime = 60,         -- how long players have to get on the stage
	randomness = 0.15,       -- +/- luck applied to team power
	rewardSeconds = { 300, 150, 75 }, -- 1st, 2nd, 3rd
	minRewards = { 2000, 1000, 500 },
	participationSeconds = 30,
	minParticipation = 200,
}

-- Gravity Dome: stand inside the red ring to train. Finishing a session
-- boosts your income for a while.
E.Gravity = {
	trainSeconds = 30,
	boostMult = 1.5,         -- 1.5x Ki (əvvəl 2)
	boostSeconds = 900,      -- 15 dəqiqə
	cooldown = 3600,         -- 1 saat (əvvəl 900); counted from the end of a finished session
}

-- Meteor Crater raid: a meteor golem lands and everyone strikes it together.
-- Silah drop: GameServer QuestEvent "Raid" -> WeaponConfig `raid` şansları.
E.Raid = {
	interval = 480,
	firstDelay = 150,
	duration = 240,          -- golem leaves if not defeated in time
	hpPerPower = 1.5,        -- golem HP = total team power of everyone online * this
	minHp = 2500,
	damageFraction = 0.05,   -- one strike = your team power * this
	minDamage = 30,
	strikeCooldown = 0.4,
	strikeRange = 90,        -- how close you must be to strike
	rewardSeconds = 60,      -- top damage dealer's reward; others scale by share (əvvəl 180)
	minReward = 300,         -- (əvvəl 1000)
	minShare = 0.3,          -- everyone who hit it gets at least this share
}

-- Meteor Golem skill-ləri (ServerScriptService/Modules/GolemSkills + GolemFX.client.lua).
-- Golem = workspace-də adında "golem" olan Model (EventsServer yaradır). Hədəf = yaxındakı oyunçular.
E.GolemSkills = {
	range = 90,              -- golemdən bu məsafədəki oyunçulara skill atır
	firstDelay = 4,          -- golem çıxandan sonra ilk skill (saniyə)
	gapMin = 3.5,            -- skill-lər arası fasilə (bəzən atsın)
	gapMax = 6.5,
	Skills = {
		-- iki əl yuxarı qalxır, golemin ətrafına çırpılır (şok dalğası)
		GroundSlam = { label = "Ground Slam", weight = 30, windup = 1.4, radius = 26, dmg = 30, knockback = 75 },
		-- bir nəhəng daş yumruq oyunçunun üstünə enir
		FistSmash = { label = "Fist Smash", weight = 30, windup = 1.1, radius = 12, dmg = 35, knockback = 55, count = 2 },
		-- golem meteor daşı atır (qövslə uçur)
		MeteorThrow = { label = "Meteor Throw", weight = 25, windup = 1.3, radius = 10, dmg = 25, knockback = 40, count = 3 },
		-- göydən kiçik meteor yağışı
		MeteorRain = { label = "Meteor Rain", weight = 15, windup = 1.2, radius = 9, dmg = 18, knockback = 30, count = 12, stagger = 0.15 },
	},
}

-- Time Chamber (köhnə adı Ki Rift; daxili açar "Rift" qalır): opens now and then. Step onto its platform while it is open to
-- get Chamber Luck (double chance at rare rarities). The ring is a portal into workspace.TimeChamber (TimeChamber.server.lua).
E.Rift = {
	interval = 1800,         -- bağlı qalma müddəti (30 dəq), sonra openSeconds (6 dəq) açıq
	firstDelay = 100,
	openSeconds = 360,
	luckSeconds = 900,
	radius = 30,
}

-- Frieza Force Invasion (Invasion.server.lua + InvasionUI.client.lua): Plaza-ya (TeleportPoints.Plaza) Frieza əsgərləri enir.
-- Oyunçular klik ilə vurur (zərər = PowerLevel × hitFraction, ən az minHit). Əsgərlər bitəndə Golden Frieza çıxır.
-- HP-lər onlayn oyunçuların orta PowerLevel-inə görə. Mükafat: gəlirin (baseSeconds + shareSeconds × zərər payı) saniyəsi.
E.Invasion = {
	interval = 1500,         -- 25 dəqiqə
	firstDelay = 480,
	duration = 300,          -- 5 dəqiqə ərzində məğlub edilməsə Frieza qaçır
	introTime = 16,          -- FriezaCutscene.client.lua: gəmi enir, əsgərlər düşür; bu müddətdə düşmənlər hərəkət etmir / atmır
	soldiers = 6,            -- + hər onlayn oyunçu üçün 2
	soldiersPerPlayer = 2,
	soldierHits = 10,        -- orta oyunçu bir əsgəri ~bu qədər zərbə ilə yıxır
	friezaHitsPerPlayer = 45,
	hitFraction = 0.02,
	minHit = 25,
	hitRange = 22,            -- klik zərbəsinin məsafəsi (Frieza +6)
	hitCooldown = 0.35,
	shootEvery = 2.2,        -- əsgər Ki atəşi
	shootRange = 70,
	shootDamage = 8,
	friezaShootEvery = 1.4,
	friezaDamage = 18,
	spread = 60,             -- Plaza ətrafında yayılma radiusu
	baseSeconds = 30,
	shareSeconds = 240,
	minKi = 800,
	-- Follow squad (SquadFollow / FollowSquad.client.lua): sahibin squad-ı bu radiusda olan ən yaxın düşmənə
	-- saniyədə squadHitsPerSec × (oyunçunun bir zərbəsi) zərər vurur (zərər payı sahibə yazılır)
	squadRange = 90,          -- əsgərlərin atəş məsafəsindən (70) böyük: squad uzaqdan atanlara da çatır
	-- Refleks düymələri (InvasionUI, kompüterdə): düşmənə yaxın olanda ekranın təsadüfi yerində müddətli düymə çıxır,
	-- vaxtında kliklənsə zərbə x reflexMult
	reflexEveryMin = 0.7,
	reflexEveryMax = 1.5,
	reflexLife = 1.3,       -- düymə bu qədər saniyə ekranda qalır
	reflexMax = 3,          -- eyni anda maksimum düymə
	reflexMult = 4,
	reflexCooldown = 0.25,
	squadHitsPerSec = 1.5,
}

-- Beerus-un təhdidi (Beerus.server.lua + BeerusUI.client.lua): Beerus və Whis Plaza-ya gəlir, yemək (Ki) istəyir.
-- Hər oyunçu "Offer" ilə gəlirinin offerSeconds saniyəsini verir (+1 pay). Metr: need = needBase + needPerPlayer × oyunçu.
-- Dolsa: verənlərə happyMult Ki (happySeconds), ən çox verənə əlavə Trait Shard. Dolmasa: HAMIYA angryMult (angrySeconds) - "Hakai!".
E.Beerus = {
	interval = 2700,         -- 45 dəqiqə
	firstDelay = 1200,
	duration = 180,          -- 3 dəqiqə
	introTime = 11,          -- BeerusCutscene.client.lua: Beerus + Whis göydən enir (taymer bundan sonra başlayır)
	offerSeconds = 60,       -- hər təqdim = gəlirin 1 dəqiqəsi (minimum minOffer)
	minOffer = 500,
	offerCooldown = 4,
	maxOffers = 6,           -- oyunçu başına
	needBase = 3,
	needPerPlayer = 3,
	happyMult = 1.5,
	happySeconds = 900,
	angryMult = 0.8,
	angrySeconds = 600,
	topShards = 5,
	promptRange = 30,
}

E.TeleportCooldown = 3

return E
