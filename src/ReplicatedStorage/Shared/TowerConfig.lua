-- ModuleScript: ReplicatedStorage/Shared/TowerConfig
-- Infinity Tower: mərtəbələr, düşmənlər, bosslar və mükafatlar. Server və client hər ikisi oxuyur.
-- Komanda gücü = 4 fighterin cəmi: power × səviyyə × variant × rank.
-- Qələbə: komanda gücü >= düşmən gücü. Mükafatlar HƏR qələbədə verilir (rank point / x2 shard yalnız ilk keçiddə).
local Shared = script.Parent
local Config = require(Shared:WaitForChild("GameConfig"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local ZenkaiConfig = require(Shared:WaitForChild("ZenkaiConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
local ExtrasConfig = require(Shared:WaitForChild("ExtrasConfig")) -- Fusion Dance çarpanı

local TowerConfig = {}

TowerConfig.MaxFloor = 200 -- gələcəkdə artırmaq üçün: bu rəqəm + yeni Zones/Bosses
TowerConfig.TeamSize = 4
TowerConfig.FightCooldown = 0.5 -- saniyə, iki döyüş arası (server)
TowerConfig.HitsPerFighter = 5 -- döyüş animasiyası: hər fighter 5 zərbə vurur (HP = güc × 5), nəticəyə təsir etmir

-- Çətinlik əyrisi: 1-ci mərtəbə FirstPower, 200-cü mərtəbə LastPower (boss çarpanından əvvəl)
TowerConfig.FirstPower = 80 -- yeni oyunçunun tək starter fighteri də keçə bilsin
TowerConfig.LastPower = 3_200_000_000 -- × BossMult = 200-cü mərtəbə Jiren 4B
-- Hər mərtəbədəki artım faizi tədricən azalır: əvvəldə +15%, sonda ~+3.7%.
-- Belə olanda son bosslar arasında böyük boşluq olmur (Kid Buu ~350M, Jiren 4B).
TowerConfig.GrowthStart = 0.14 -- log artım (1-ci addım)
TowerConfig.GrowthEnd = TowerConfig.GrowthStart
	+ (math.log(TowerConfig.LastPower / TowerConfig.FirstPower) - 199 * TowerConfig.GrowthStart) / 99.5 -- 200-cü mərtəbə dəqiq LastPower olsun

-- Boss çarpanından əvvəlki güc
function TowerConfig.BasePower(floor: number): number
	local n = floor - 1
	local g0, g1 = TowerConfig.GrowthStart, TowerConfig.GrowthEnd
	return TowerConfig.FirstPower * math.exp(n * g0 + (g1 - g0) * n * (n - 1) / 396)
end
TowerConfig.MiniBossMult = 1.1 -- kiçik sıçrayış, mərtəbələr arası böyük boşluq olmasın
TowerConfig.BossMult = 1.25

-- Ki mükafatı = düşmən gücü × KiPerPower
TowerConfig.KiPerPower = 3
-- Döyüşdə yıxılan fighter (KO) bu qədər saniyə sonra yenidən döyüşə hazır olur. Mərtəbələr arası canı yenilənmir.
TowerConfig.KORecoverSeconds = 300

local RGB = Color3.fromRGB

-- Bölgələr (hər 50 mərtəbə). look = modeli götürüləcək GameConfig fighter id-si.
TowerConfig.Zones = {
	{ from = 1, to = 50, name = "Saiyan Frontier", color = RGB(255, 170, 60),
	  grunts = {
		{ name = "Saibaman", look = "BrutusBrute" },
		{ name = "Frieza Force Soldier", look = "ZarkonFirst" },
		{ name = "Ginyu Force Recruit", look = "CrimsonKairo" },
	  } },
	{ from = 51, to = 100, name = "Android Lab", color = RGB(90, 200, 255),
	  grunts = {
		{ name = "Red Ribbon Robot", look = "CorruptVexar" },
		{ name = "Cell Jr.", look = "Vexkai" },
		{ name = "Android Prototype", look = "SuperVexar" },
	  } },
	{ from = 101, to = 150, name = "Majin Realm", color = RGB(255, 110, 190),
	  grunts = {
		{ name = "Demon Realm Soldier", look = "ToppGuard" },
		{ name = "Buu Clone", look = "VossAssassin" },
		{ name = "Babidi's Minion", look = "BrutusBrute" },
	  } },
	{ from = 151, to = 200, name = "Tournament of Power", color = RGB(170, 110, 255),
	  grunts = {
		{ name = "Pride Trooper", look = "AzureCrimsonKairo" },
		{ name = "Universe 6 Fighter", look = "JornTitan" },
		{ name = "Universe 6 Assassin", look = "WhelAttendant" },
	  } },
}

-- kind = "mini" (hər 10 mərtəbə) və ya "boss" (50/100/150/200). look = eyni adlı GameConfig fighteri (Looks)
TowerConfig.Bosses = {
	[10]  = { kind = "mini", name = "Raditz", look = "RukkoHeavy" },
	[20]  = { kind = "mini", name = "Nappa", look = "GlimFreezer" },
	[30]  = { kind = "mini", name = "Vegeta (Saiyan Saga)", look = "UnitEighteen" },
	[40]  = { kind = "mini", name = "Captain Ginyu", look = "AscendedKairo" },
	[50]  = { kind = "boss", name = "Frieza (Final Form)", title = "Tyrant of Namek", look = "PerfectHexis" },
	[60]  = { kind = "mini", name = "Android 19", look = "SuperVexar" },
	[70]  = { kind = "mini", name = "Android 17", look = "AscendedIIIKairo" },
	[80]  = { kind = "mini", name = "Android 18", look = "AscendedIIKael" },
	[90]  = { kind = "mini", name = "Android 16", look = "CorruptVexar" },
	[100] = { kind = "boss", name = "Perfect Cell", title = "The Perfect Being", look = "Vexkai" },
	[110] = { kind = "mini", name = "Dabura", look = "ToppGuard" },
	[120] = { kind = "mini", name = "Majin Vegeta", look = "Kairex" },
	[130] = { kind = "mini", name = "Janemba", look = "JanembaDivine" },
	[140] = { kind = "mini", name = "Super Buu (Buuhan)", look = "GoldenZarkon" },
	[150] = { kind = "boss", name = "Kid Buu", title = "Pure Destruction", look = "VossAssassin" },
	[160] = { kind = "mini", name = "Golden Frieza", look = "LordBast" },
	[170] = { kind = "mini", name = "Hit", look = "WhelAttendant" },
	[180] = { kind = "mini", name = "Fused Zamasu", look = "AzureVexar" },
	[190] = { kind = "mini", name = "Toppo (God of Destruction)", look = "AzureCrimsonKairo" },
	[200] = { kind = "boss", name = "Jiren (Full Power)", title = "The Unbreakable Wall", look = "SilverInstinctKairo" },
}

-- Saga-lar: zona bossunu İLK DƏFƏ (bütün dövrlərdə bir dəfə) keçəndə StoryDialog hekayəsi + baş üstündə titul +
-- həmişəlik +kiBonus Ki (hər saga). data.Sagas[floor] = true. GameServer TowerFight / globalIncomeMult oxuyur.
TowerConfig.SagaKiBonus = 0.03
TowerConfig.Sagas = {
	[50] = { name = "Frieza Saga", title = "Namek Hero", color = RGB(255, 170, 60), speaker = "📜 Frieza Saga - Complete",
		lines = {
			"Frieza's final form crumbles. For the first time, the tyrant of the universe knows fear.",
			"Word spreads across the galaxy: a new warrior has risen from the Saiyan Frontier.",
			"But in a hidden lab, Dr. Gero is already watching... The Android Lab awaits on floor 51.",
		} },
	[100] = { name = "Cell Saga", title = "Cell Games Champion", color = RGB(90, 200, 255), speaker = "📜 Cell Saga - Complete",
		lines = {
			"Perfect Cell falls. The Cell Games end with your name on every broadcast.",
			"Somewhere, a certain mustached champion is already taking the credit...",
			"Deep in space, an ancient seal weakens. The Majin Realm opens on floor 101.",
		} },
	[150] = { name = "Buu Saga", title = "Majin Buster", color = RGB(255, 110, 190), speaker = "📜 Buu Saga - Complete",
		lines = {
			"Kid Buu, pure destruction, is finally gone. The whole Earth cheers.",
			"The Grand Priest takes notice. Eight universes will fight - and the losers will be erased.",
			"The Tournament of Power begins on floor 151. Only one universe will remain.",
		} },
	[200] = { name = "Universe Survival Saga", title = "Tournament of Power Victor", color = RGB(170, 110, 255), speaker = "📜 Universe Survival Saga - Complete",
		lines = {
			"Jiren, the Unbreakable Wall, is knocked off the stage. Universe 7 survives!",
			"Your fighters are legends now. Even the gods whisper your name.",
			"But a true warrior never stops. The tower resets - and every enemy grows stronger...",
		} },
}

-- Xüsusi mükafatlar (mərtəbə -> kapsul id / Dragon Ball). Qalan mini-bosslar +1 Dragon Ball verir.
TowerConfig.CapsuleRewards = {
	[50] = "Emerald", [100] = "Circuit",
	[150] = "Chaos", [200] = "DivineKi",
}
TowerConfig.BallRewards = { [50] = 3, [100] = 5, [150] = 7, [200] = 10 }
TowerConfig.MiniBossBalls = 1

-- Senzu Bean: KO olmuş bütün fighterləri dərhal sağaldır (Action SenzuUse, TowerUI düyməsi).
-- Mənbə: mini-boss / boss qələbəsi, Shenron arzusu; yoxdursa Korin-dən Ki ilə alınır (gəlirin buySeconds saniyəsi)
TowerConfig.Senzu = { start = 3, max = 99, mini = 1, boss = 2, buySeconds = 120, minCost = 5000 }
function TowerConfig.SenzuCost(income: number?): number
	return math.max(TowerConfig.Senzu.minCost, math.floor((income or 0) * TowerConfig.Senzu.buySeconds))
end

function TowerConfig.ZoneOf(floor: number)
	for _, z in ipairs(TowerConfig.Zones) do
		if floor >= z.from and floor <= z.to then return z end
	end
	return TowerConfig.Zones[#TowerConfig.Zones]
end

-- Mərtəbənin düşməni: { name, look, kind ("grunt"/"mini"/"boss"), title?, power }
function TowerConfig.Enemy(floor: number)
	local base = TowerConfig.BasePower(floor)
	local b = TowerConfig.Bosses[floor]
	if b then
		local mult = b.kind == "boss" and TowerConfig.BossMult or TowerConfig.MiniBossMult
		return { name = b.name, look = b.look, kind = b.kind, title = b.title, power = math.floor(base * mult) }
	end
	local zone = TowerConfig.ZoneOf(floor)
	local g = zone.grunts[(floor - 1) % #zone.grunts + 1]
	return { name = g.name, look = g.look, kind = "grunt", power = math.floor(base) }
end

-- İlk keçid mükafatları: { { kind = "Ki" | "DragonBalls" | "Capsule", amount = n, id = capsuleId? } }
function TowerConfig.Rewards(floor: number)
	local enemy = TowerConfig.Enemy(floor)
	local list = { { kind = "Ki", amount = math.floor(enemy.power * TowerConfig.KiPerPower) } }
	local balls = TowerConfig.BallRewards[floor] or (enemy.kind == "mini" and TowerConfig.MiniBossBalls or 0)
	if balls > 0 then
		table.insert(list, { kind = "DragonBalls", amount = balls })
	end
	local cap = TowerConfig.CapsuleRewards[floor]
	if cap and Config.CapsuleById[cap] then
		table.insert(list, { kind = "Capsule", amount = 1, id = cap })
	end
	local senzu = TowerConfig.Senzu[enemy.kind]
	if senzu then
		table.insert(list, { kind = "Senzu", amount = senzu })
	end
	return list
end

-- Bir fighter nüsxəsinin tower gücü (GameServer teamPower + rank çarpanı + trait)
-- boss = true -> boss / mini-boss mərtəbəsi (trait bossPower işləyir)
function TowerConfig.ItemPower(item, boss: boolean?): number
	local f = item and Config.FighterById[item.id]
	if not f then return 0 end
	local ok, vm = pcall(Config.VariantMult, item.variant)
	local mult = (ok and type(vm) == "number") and vm or 1
	return math.floor(f.power * (1 + 0.25 * ((item.level or 1) - 1)) * mult * RankConfig.Mult(item.rank) * ZenkaiConfig.FighterPowerMult(item.zk)
		* WeaponConfig.PowerMult(item.weapon) * TraitConfig.PowerMult(item.trait, boss) * (tonumber(item.evoP) or 1) -- evoP: King Kai Evolution
		* ExtrasConfig.FusionPowerMult(item)) -- Fusion Dance: host x2.5, partner 0
end

-- Dövr (cycle): 200-ü bitirəndən sonra mərtəbələr 1-dən təkrar başlayır, düşmənlər hər dövrdə CycleMult dəfə güclü olur
TowerConfig.CycleMult = 1.11
local EnemyBase = TowerConfig.Enemy
local RewardsBase = TowerConfig.Rewards

function TowerConfig.CyclePower(cycle: number?): number
	return TowerConfig.CycleMult ^ (math.max(1, cycle or 1) - 1)
end

-- Düşmən gücü çarpanı (Ki mükafatı dəyişmir, çarpandan əvvəlki güclə hesablanır). Silahlar gəldiyi üçün 0.9 -> 1.15
TowerConfig.EnemyPowerMult = 1.15

function TowerConfig.Enemy(floor: number, cycle: number?)
	local e = EnemyBase(floor)
	e.power = math.floor(e.power * TowerConfig.EnemyPowerMult * TowerConfig.CyclePower(cycle))
	e.cycle = cycle or 1
	return e
end

function TowerConfig.Rewards(floor: number, cycle: number?)
	local list = RewardsBase(floor) -- list[1] = Ki
	list[1].amount = math.floor(EnemyBase(floor).power * TowerConfig.KiPerPower * TowerConfig.CyclePower(cycle))
	return list
end

return TowerConfig
