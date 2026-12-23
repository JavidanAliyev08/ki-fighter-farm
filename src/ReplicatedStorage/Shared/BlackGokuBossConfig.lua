-- ModuleScript: ReplicatedStorage/Shared/BlackGokuBossConfig
-- Goku Black boss döyüşünün (döyüş krateri, "Zamasu's Wish" cutscene-indən sonra) bütün tənzimləri.
-- Server: Modules/BlackGokuFight. Client: BlackGokuBoss.client.lua (model, VFX, HUD), LegendarySquad.client.lua (əsgərlər).
--
-- Döyüş Broly ilə eyni qaydadır: oyunçunun pad fighterləri bossa avtomatik vurur (boss gücü × DpsPerPower),
-- boss isə skill-lərini OYUNÇULARA atır. Fərq: Black çox sürətlidir — durmadan teleport (Instant Transmission) edir,
-- qısa xəbərdarlıqla skill spam edir, Ki Blade ilə kəsir, Black Kamehameha atır.
-- "Divine Wrath" (rage): qara-çəhrayı aura, ölümsüz, skill-lər daha sürətli/güclü. Super Saiyan Rose = gələcək Phase 2.
local C = {}

C.Name = "GOKU BLACK"
C.Title = "The Calamity from the Future"
C.MaxHP = 5e11            -- 500B (Broly: 300B)
C.DpsPerPower = 18.5      -- hər saniyə: EffectivePower(boss gücü) × bu. Balans (2026-12): ~25M güc 6 nəfər ~7-9 dəq (hər 2 faza), əvvəl 14: boss zərbəni az alırdı (+32%)
C.PlayerDmgMult = 0.75    -- bütün skill-lərin oyunçuya zərəri × bu (balans: boss çox güclü idi)
-- Zərər əyrisi (Broly ilə eyni): güc DamageRef-dən yuxarı olanda zərər (güc/ref)^DamageExp ilə artır (5.8B solo: ~30 s -> ~5 dəq)
C.DamageRef = 25e6
C.DamageExp = 0.3 -- 0.25 -> 0.3: maksimum Secret komanda solo ~6 dəq (hər 2 faza)
function C.EffectivePower(p: number): number
	if p <= C.DamageRef then return p end
	return C.DamageRef * (p / C.DamageRef) ^ C.DamageExp
end
C.TimeLimit = 900         -- 15 dəqiqə; vaxt bitsə Black gedir (məğlubiyyət)
C.Tick = 0.4              -- server zərər / qərar addımı
C.ArenaRadius = 198       -- boss krater mərkəzindən bu radiusdan kənara çıxmır (döşəmə r=200). Kənardakı oyunçulara da skill və blink bu sərhədə qədər çatır
C.FightRange = 290        -- oyunçu krater mərkəzindən bu qədər uzaqdırsa döyüşdə sayılmır
C.RescueRadius = 235      -- knockback-lə bundan kənara (yamac/çöl) atılan oyunçu döşəmənin içinə qaytarılır
C.RescueDepth = 20        -- döşəmədən bu qədər aşağı düşən də qaytarılır
C.KnockEdge = 170         -- client knockback: bu radiusdan kənarda itələmə içəriyə yönəlir
C.LeaveRange = 380       -- bundan uzaqlaşan (və ya ölən) oyunçu döyüşdən çıxır (qurbangahdan yenidən qoşula bilər)
C.PlayerHpBonus = { players = 2, bonus = 0.15 }
C.KillHeal = 0.04         -- hər öldürmədə maks. canın 4%-i bərpa (əvvəl 6.5%)
-- hər öldürmə: ölçü +10%, skill zərəri +5%, AoE ölçüsü +6%, AoE skill-lərin seçilmə şansı +25%
C.KillScale = { aoeWindup = 0.25, size = 0.02, sizeMax = 1.2, dmg = 0.05, aoe = 0.03, aoeMax = 1.3, aoeWeight = 0.05, tempo = 0.02, tempoMax = 0.3 } -- ölçü hər öldürmədə +2% (maks 1.2x); AoE seçilmə temposu çox az artır (+5%/öldürmə) -- aoe: köhnə 0.06 / maks 1.6
C.WipeReset = 5           -- hamı ölüb bu qədər saniyə keçəndə Black tam canına qayıdır
C.EndDelay = 45           -- qələbədən sonra krater bu qədər saniyəyə bağlanır (sandıqları açmağa vaxt), qurbangah sıfırlanır
C.EscapeDelay = 8         -- məğlubiyyətdən (vaxt bitdi) sonra
C.ModelScale = 4.2        -- client modelinin ölçüsü (~33 stud hündürlük, saçla; əvvəl 3.2; öldürdükcə böyüyür)

-- Phase 2: can triggerHp-yə (250B) düşəndə cutscene (BlackGokuRoseCutscene.client.lua): oyunçular rush edir, Black onları
-- spiritual pressure ilə itələyir, "Enough!", qışqırıb havaya qalxır və Super Saiyan Rose formunda yerə enir.
-- Sonra canı tam dolur (MaxHP) və adı "SUPER SAIYAN ROSE" olur. Hamı ölüb boss sıfırlansa Phase 1-ə qayıdır.
C.Phase2 = {
	triggerHp = 2.5e11,      -- 250B
	cutsceneTime = 48,      -- cutscene uzunluğu (server bu qədər gözləyir, boss ölümsüzdür); sonunda scythe slash + yarıq
	riftHeight = 60,
	rageMult = 1.8,          -- Rose-da Divine Wrath bu qədər tez dolur
	ultCooldown = 40,        -- Divine Scythe ultisi ən tez bu qədər saniyədən bir (yalnız Wrath girişində)         -- scythe yarığı krater mərkəzindən bu qədər yuxarıda (oyunçulara mane olmur)
	damageMult = 1.15,       -- Rose: skill zərəri (əvvəl 1.25)
	cooldownMult = 0.85,     -- Rose: skill fasilələri
	name = "GOKU BLACK — SUPER SAIYAN ROSÉ",
}

-- Clash (boğma): Black oyunçunun üstünə teleport olub boğazından tutur və qaldırır. Aşağıda bar: göy = oyunçu, bənövşəyi = Black.
-- Oyunçu klikləyir (+click), Black hər saniyə geri basır (bossPush, zamanla və öldürmələrlə artır). Bar 1 = qurtulur, 0 = ölür.
-- Döyüşün əvvəlində (startDelay) bir dəfə, sonra hər "every" saniyədən bir. Eyni oyunçu ən çox maxPerPlayer dəfə tutulur.
C.Clash = {
	startDelay = 2.5,
	every = { 26, 42 },
	maxPerPlayer = 2,
	duration = 10,            -- bu vaxtda bitməsə: bar yarıdan çoxdursa qurtulur, yoxsa ölür
	start = 0.52,             -- bar bir az bizim tərəfdə başlayır (ilk: 0.5, asan: 0.55)
	click = 0.034,            -- hər klik (ilk: 0.028, asan: 0.042)
	maxCps = 18,              -- saniyədə ən çox klik (server limiti)
	bossPush = 0.085,         -- Black-in saniyəlik basqısı (ilk: 0.1, asan: 0.07)
	pushGrow = 0.015,         -- hər saniyə + bu qədər (ilk: 0.02, asan: 0.01)
	pushPerKill = 0,          -- hər öldürmə artırmır: kill aldıqca boğmadan qurtulmaq çətinləşmir (ilk: 0.015, asan: 0.008)
	winStun = 1.6,            -- qurtulanda Black bu qədər saniyə skill atmır
	escapeKnock = 95,         -- qurtulan oyunçunu geri itələmə gücü
	quoteEvery = 1.7,
	phase2Delay = 6,          -- Phase 2 (Rose) başlayandan bu qədər saniyə sonra ilk clash; grab sayğacı Phase 2-də sıfırlanır
}

-- Böyük skill-lərdən dərhal sonra kombo: siyahılardan biri təsadüfi seçilir və fasiləsiz ardıcıl atılır
C.Combos = {
	BlackKamehameha = { { "TransmissionBarrage" }, { "KiBladeSlash", "KiBladeSlash" }, { "HuntingKi" } },
	GodlyCleave = { { "KiBladeSlash", "KiBladeSlash", "DivineBurst" }, { "TransmissionBarrage" } },
	MeteorVolley = { { "BladeCrescent", "KiBladeSlash" }, { "HuntingKi" } },
	DivineBurst = { { "TransmissionBarrage" }, { "SorrowSweep" } },
	JudgmentPulse = { { "KiBladeSlash", "TransmissionBarrage" }, { "HuntingKi" } },
	DivineLattice = { { "HuntingKi" }, { "KiBladeSlash", "KiBladeSlash" } },
	SorrowSweep = { { "GodlyCleave" }, { "KiBlastVolley" } },
	InstantKamehameha = { { "ShadowDance" } },
}

C.Rage = {
	name = "DIVINE WRATH",
	perSecond = 1.3,          -- (əvvəl 1.6, sonra 0.9) saniyəlik dolma
	perHpPercent = 0.9,       -- (əvvəl 1.8, sonra 1.0, 1.5) hər HP faizinə dolma (zərərdən gələn Rage)
	lowHpBoost = 0.4,         -- (əvvəl 1.5, ondan əvvəl 2.5) aşağı canda sürətlənmə zəiflədi
	duration = 10,            -- ölümsüz
	rest = 12,                -- rage bitəndən sonra dinclənmə (saniyə): bu müddətdə Rage dolmur, boss canını azalda bilmək üçün
	thresholds = { 0.85, 0.66, 0.45 },   -- (əvvəl +0.25, +0.1) aşağı canda ani dolma silindi
	damageMult = 1.4,         -- (əvvəl 1.6)
	cooldownMult = 0.5,       -- (əvvəl 0.3) rage-də skill fasilələri bir az uzanır
	gapMult = 0.55,           -- (əvvəl 0.35) skillərarası boşluq bir az artır
	sizeMult = 1.15,          -- Wrath zamanı görünən ölçü
}

C.SkillGap = 0.4 -- skill-lər arası baza fasilə (köhnə 0.28; Broly 1.0)

C.Aim = { lead = 0.95, weakest = 0.7 }

-- Instant Transmission: hər skill-dən sonra 3..N dəfə oyunçunun ətrafında teleport (dash görüntüsü, ~0.1 san)
C.Reposition = { chance = 1, blinks = 6, rageBlinks = 9, gap = 0.09, minDist = 6, maxDist = 20 }

-- hədəfdən "range"-dən uzaqdırsa hər "every" saniyədə dərhal yanına teleport; preCast: skill-dən əvvəl hədəfin yanına
C.LockOn = {
	every = 0.2, range = 10, dist = 6,
	preCast = { KiBladeSlash = true, DivineBurst = true, BladeCrescent = true, GodlyCleave = true, FuryBurst = true },
}

C.Taunt = { min = 14, max = 24 }

-- dmg = oyunçuya zərər (Humanoid HP 100), windup = xəbərdarlıq, cd = öz fasiləsi, busy = windup-dan sonra əlavə məşğulluq
C.Skills = {
	-- Ki Blade: hədəfin yanına teleport, əlindən çıxan Ki qılıncı ilə enli kəsik
	KiBladeSlash = { label = "Ki Blade", weight = 26, cd = 1.0, dmg = 75, windup = 0.42, length = 40, width = 16 },
	-- Instant Transmission Barrage: oyunçudan oyunçuya ildırım sürətli teleport-zərbələr
	TransmissionBarrage = { label = "Instant Transmission", weight = 24, cd = 2.4, dmg = 45, windup = 0.38, radius = 11, count = 12, stagger = 0.16, busy = 2.3 },
	-- Ki Blast Volley: iki əldən fasiləsiz Ki partlayışları (hər oyunçuya + ətrafa)
	KiBlastVolley = { label = "Ki Blast Volley", weight = 22, cd = 2.4, dmg = 35, windup = 0.45, radius = 9, count = 32, stagger = 0.045, busy = 1.8, aoe = true },
	-- Black Kamehameha: nəhəng qara-çəhrayı şüa, kraterin üstündən keçir
	BlackKamehameha = { label = "Black Kamehameha", weight = 18, cd = 4.5, dmg = 100, windup = 1.0, length = 240, width = 24, busy = 1.2, aoe = true },
	-- Blade Crescent: Ki qılıncı ilə yelpik şəklində 9 kəsik dalğası
	BladeCrescent = { label = "Blade Crescent", weight = 18, cd = 3, dmg = 70, windup = 0.65, beams = 7, spread = 120, length = 110, width = 10, aoe = true },
	-- Divine Burst: bədəndən çölə 3 qara-çəhrayı Ki dalğası
	DivineBurst = { label = "Divine Burst", weight = 14, cd = 4.5, dmg = 65, windup = 0.75, rings = { { 0, 25 }, { 25, 50 }, { 50, 78 } }, ringDelay = 0.3, busy = 0.8, knockback = 110, aoe = true, air = true }, -- air = havadakılara da dəyir (AirCombat)
	-- Godly Cleave: hədəfin üstündə nəhəng ulduz (4 çarpaz kəsik)
	GodlyCleave = { label = "Godly Cleave", weight = 14, cd = 3.5, dmg = 95, windup = 0.8, length = 160, width = 16, lines = 3, aoe = true },
	-- Black Meteor Volley: göyə Ki kürələri atır, hamısı oyunçuların üstünə düşür
	MeteorVolley = { label = "Black Meteor Volley", weight = 18, cd = 4.5, dmg = 55, windup = 0.9, radius = 11, count = 40, stagger = 0.06, busy = 2.6, aoe = true },
	-- YENİ (qaçması çətin AoE-lər)
	-- Judgment Pulse: hədəfin altında nəhəng dairə (qaç!), dərhal sonra ətrafında nəhəng halqa (geri qayıt!)
	JudgmentPulse = { label = "Judgment Pulse", weight = 16, cd = 5, dmg = 70, windup = 0.85, inner = 30, outer = 80, ringDelay = 0.7, busy = 1.0, aoe = true },
	-- Sorrow Sweep: bossun ətrafında fırlanan 18 kəsik — dairə boyu qaçmaq lazımdır
	SorrowSweep = { label = "Sorrow Sweep", weight = 14, cd = 5, dmg = 65, windup = 0.7, beams = 12, length = 120, width = 10, sweep = 0.08, busy = 1.4, aoe = true },
	-- Divine Lattice: kraterə şahmat taxtası kimi iki dalğa partlayış (boş xanaya keç, sonra yenə dəyiş)
	DivineLattice = { label = "Divine Lattice", weight = 14, cd = 6, dmg = 60, windup = 0.95, radius = 11, spacing = 30, extent = 120, waveDelay = 0.75, busy = 1.2, aoe = true },
	-- Hunting Ki: hər oyunçunu izləyən partlayışlar (dayanmaq olmaz)
	HuntingKi = { label = "Hunting Ki", weight = 16, cd = 5, dmg = 40, windup = 0.5, radius = 9, count = 8, every = 0.2, busy = 1.9, aoe = true },
	-- (Divine Wrath) Instant Kamehameha: 5 dəfə teleport, hər dəfə fərqli bucaqdan şüa
	InstantKamehameha = { label = "Instant Kamehameha", weight = 26, cd = 3, dmg = 85, windup = 0.65, length = 170, width = 16, count = 4, stagger = 0.5, rageOnly = true, busy = 2.2 },
	-- (Divine Wrath) Shadow Dance: 22 afterimage zərbəsi
	ShadowDance = { label = "Shadow Dance", weight = 24, cd = 2.5, dmg = 40, windup = 0.35, radius = 10, count = 18, stagger = 0.13, rageOnly = true, busy = 2.6 },
	-- ULTİ (yalnız Rose, Divine Wrath girişində): mərkəzə teleport, Divine Scythe ilə arenanın ön yarısını kəsir.
	-- Qaçmaq üçün bossun ARXASINA keçmək lazımdır. Uzun xəbərdarlıq, arena silkələnir.
	DivineScythe = { label = "ULTIMATE: DIVINE SCYTHE", weight = 0, cd = 0, dmg = 100, windup = 2.6, radius = 230, busy = 1.2, ult = true, air = true },
	-- Divine Wrath girişi: hər tərəfi itələyən partlayış (avtomatik)
	FuryBurst = { label = "Divine Wrath", weight = 0, cd = 0, dmg = 45, windup = 0.6, radius = 70, knockback = 120, air = true },
}

C.Quotes = {
	Start = {
		"So you are the uninvited guests... Very well. Witness the beauty of a god.",
		"Mortals... this body was made for battle. Let me show you.",
		"Kneel, and I may grant you a swift end.",
	},
	Rage = { "Feel the wrath of a god!", "You dare wound this body?!", "Enough games, mortals!", "This is divine justice!" },
	LowHP = { "Impossible... a god cannot fall to mortals!", "This body... is still not enough?!" },
	Kill = { "Return to dust.", "One less sin in this world.", "How fragile.", "Next.", "Pathetic." },
	Taunt = {
		"Such a beautiful body... and you cannot even touch it.",
		"Is this the strength of mortals? How disappointing.",
		"Run all you like. I am everywhere.",
		"Zero mortals... that is the ideal world.",
		"Your struggle only proves my justice.",
	},
	Blink = { "Too slow.", "Behind you.", "Over here.", "You cannot escape a god." },
	Defeat = { "No... this body... this power... was supposed to be... perfect..." },
	-- Clash (boğma) replikaları
	ClashStart = { "Got you.", "Your sin ends here, mortal.", "Let me take a closer look at you... how worthless." },
	Clash = {
		"Worthless... utterly worthless.",
		"Struggle all you like. A mortal's strength means nothing.",
		"Do you feel it? Your life, slipping between a god's fingers.",
		"This is the body of Son Goku... and you dare resist it?",
		"Your existence is a sin. I am merely correcting it.",
		"Such a fragile little neck...",
		"Look into my eyes, mortal. This is the face of justice.",
		"Kneel? No... you will hang.",
	},
	Phase2 = { "Behold the beauty of Super Saiyan Rose... and despair.", "This is the power of a god in a Saiyan's body!" },
	ClashKill = { "Return to nothing.", "As expected... worthless.", "One less sin in this world." },
	ClashEscape = { "What?! You dare...!", "Hmph... a lucky struggle.", "Impossible... a mortal broke a god's grip?!" },
	Escape = { "Enough. You are not worth my time... yet." },
}

-- Qələbə mükafatı (zərər payına görə) — sandıqlar (LegendaryChests)
C.Reward = {
	incomeSeconds = 2400,     -- gəlirin 40 dəqiqəsi × zərər payı
	minKi = 0,
	minShare = 0,
	shards = 60,
}
C.Chests = {
	kiTiers = { { 0.5, "Mythic" }, { 0.25, "Legendary" }, { 0.1, "Epic" }, { 0.03, "Rare" }, { 0, "Uncommon" } },
	shards = "Mythic",
	zenkaiTiers = { { 0.4, "Mythic" }, { 0.15, "Legendary" }, { 0.05, "Epic" }, { 0, "Rare" } },
	weaponTier = { Common = "Common", Rare = "Rare", Epic = "Epic", Legendary = "Legendary", Mythical = "Mythic", Secret = "Secret" },
}
C.Wrath = { duration = 900 } -- qalibə 15 dəqiqəlik 2x buff (Broly's Wrath ilə eyni sistem)
C.SquadOwn = 5

C.Colors = {
	Ki = Color3.fromRGB(150, 60, 220),       -- Black-in qara-bənövşəyi Ki-si
	KiCore = Color3.fromRGB(255, 120, 220),
	KiDark = Color3.fromRGB(40, 16, 52),
	Blade = Color3.fromRGB(235, 90, 255),
	Telegraph = Color3.fromRGB(255, 60, 120),
	Rage = Color3.fromRGB(255, 70, 190),
	Rose = Color3.fromRGB(255, 115, 190),     -- Super Saiyan Rose aurası
	RoseCore = Color3.fromRGB(255, 220, 240),
}

return C
