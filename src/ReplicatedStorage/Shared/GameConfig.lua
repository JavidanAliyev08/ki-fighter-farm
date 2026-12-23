--!strict
-- Ki Fighter Farm - shared game configuration (Phase 1)
-- Fighter ids (KidKairo, ...) are internal keys kept for saved data; display names / looks are Dragon Ball characters (Looks block below).

local Config = {}

Config.GameName = "Ki Fighter Farm"
Config.CurrencyName = "Ki"
Config.StartingCurrency = 250
Config.SlotsPerPlot = 16
-- 2-ci mərtəbə: 1-ci mərtəbənin FloorSlots-cu slotu alınan kimi avtomatik açılır (Pad9..16, _build/SecondFloor)
Config.FloorSlots = 8
-- Buyable fighter slots: everyone starts with StartingSlots; the rest are
-- unlocked in order on the base pads. SlotPrices[n] = Ki to unlock slot n.
Config.StartingSlots = 3
Config.SlotPrices = { [4] = 5000, [5] = 40000, [6] = 250000, [7] = 2000000, [8] = 15000000,
	[9] = 30000000, [10] = 60000000, [11] = 120000000, [12] = 250000000,
	[13] = 500000000, [14] = 1000000000, [15] = 2000000000, [16] = 4000000000 }
function Config.GetSlotPrice(slot: number): number?
	return Config.SlotPrices[slot]
end

-- Permanent upgrades bought with Ki (Upgrades window / base Upgrade Station).
-- per = bonus per level; cost(level) = base * growth ^ level (level = current level).
-- knee / late: knee-dən yuxarı hər səviyyə əlavə late dəfə bahalaşır -> mid game-ə qədər sürətli, son səviyyələr uzun grind.
Config.Upgrades = {
	{ key = "Damage", name = "Damage Boost", icon = "💥", color = Color3.fromRGB(255, 90, 90), per = 0.05, max = 20, base = 25000, growth = 1.75, knee = 10, late = 1.3, -- 2026-12: Lv10-a qədər ucuz, son səviyyə ~11B
	  desc = "+5% boss fight damage each level" },
	{ key = "Income",   name = "Income Boost",     icon = "💰", color = Color3.fromRGB(90, 200, 110),  per = 0.05, max = 25, base = 12000, growth = 1.65, knee = 12, late = 1.3, -- 2026-12: Lv12-yə qədər ucuz, son səviyyə ~46B
	  desc = "+5% Ki per second each level" },
	{ key = "Luck",     name = "Luck Boost",       icon = "🍀", color = Color3.fromRGB(80, 200, 255),  per = 0.05, max = 20, base = 20000, growth = 1.75, knee = 10, late = 1.3, -- 2026-12: son səviyyə ~8.8B
	  desc = "+5% general luck each level (Legendary+ fighters roll more often from every capsule)" },
	{ key = "Speed",    name = "Walk Speed",       icon = "👟", color = Color3.fromRGB(255, 120, 200), per = 0.10, max = 15, base = 8000, growth = 1.6, knee = 8, late = 1.2, -- 2026-12: son səviyyə ~17M
	  desc = "+10% walk speed each level" },
		{ key = "AuraLuck", name = "Aura Luck", icon = "🌀", color = Color3.fromRGB(190, 90, 255), per = 0.05, max = 20, base = 60000, growth = 1.75, knee = 10, late = 1.3, -- 2026-12: son səviyyə ~26B
		  desc = "+5% aura roll luck each level (rarer auras more often)" },
	{ key = "VariantLuck", name = "Variant Luck", icon = "✨", color = Color3.fromRGB(255, 170, 230), per = 0.05, max = 20, base = 90000, growth = 1.75, knee = 10, late = 1.3, -- 2026-12: son səviyyə ~40B
	  desc = "+5% chance for Shiny and better variants each level" },
	{ key = "Health", name = "Health Boost", icon = "❤", color = Color3.fromRGB(255, 80, 120), per = 0.05, max = 10, base = 500000, growth = 2.0, knee = 5, late = 1.35, -- 2026-12: son səviyyə ~850M
	  desc = "+5% max HP each level (10 levels = +50%)" },
	-- Training Yard Zenkai XP (TrainingConfig). Son səviyyə ~6B Ki
	{ key = "Training", name = "Training Yard", icon = "🥋", color = Color3.fromRGB(255, 150, 40), per = 0.10, max = 10, base = 1000000, growth = 2.3, knee = 5, late = 1.35, -- 2026-12: (əvvəl 4M / 2.7)
	  desc = "+10% Training Yard Zenkai XP each level" },
	-- Scouter (Scouter.client.lua): bir dəfəlik alış, player attr HasScouter
	{ key = "Scouter", name = "Scouter", icon = "📡", color = Color3.fromRGB(80, 255, 120), per = 0, max = 1, base = 250000, growth = 1, unlock = true,
	  desc = "Unlocks the Scouter: press T to scan power levels (📡 button on mobile)" },
}
Config.UpgradeByKey = {}
for _, u in ipairs(Config.Upgrades) do Config.UpgradeByKey[u.key] = u end
function Config.UpgradeCost(key: string, level: number): number?
	local u = Config.UpgradeByKey[key]
	if not u or level >= u.max then return nil end
	local cost = u.base * u.growth ^ level
	if u.knee and level > u.knee then cost *= (u.late or 1) ^ (level - u.knee) end
	return math.floor(cost)
end
function Config.UpgradeBonus(key: string, level: number): number
	local u = Config.UpgradeByKey[key]
	return u and (u.per * (level or 0)) or 0
end
Config.MaxInventory = 60
Config.MaxLevel = 60
Config.PlotCount = 8
Config.DataVersion = 2

local RGB = Color3.fromRGB

---------------------------------------------------------------------------
-- RARITIES (8 tiers). incomeMin/Max are the design ranges per tier.
---------------------------------------------------------------------------
Config.Rarities = {
	{ id = "Common",    order = 1, color = RGB(190, 190, 190), incomeMin = 1,    incomeMax = 5 },
	{ id = "Uncommon",  order = 2, color = RGB(90, 220, 110),  incomeMin = 5,    incomeMax = 15 },
	{ id = "Rare",      order = 3, color = RGB(70, 150, 255),  incomeMin = 15,   incomeMax = 50 },
	{ id = "Epic",      order = 4, color = RGB(180, 90, 255),  incomeMin = 50,   incomeMax = 150 },
	{ id = "Legendary", order = 5, color = RGB(255, 180, 40),  incomeMin = 150,  incomeMax = 400 },
	{ id = "Mythic",    order = 6, color = RGB(255, 60, 90),   incomeMin = 450,  incomeMax = 1000 },
	{ id = "Divine",    order = 7, color = RGB(120, 240, 255), incomeMin = 1000, incomeMax = 2500 },
	{ id = "Secret",    order = 8, color = RGB(255, 255, 255), incomeMin = 3000, incomeMax = 7500, rainbow = true },
}
Config.RarityById = {}
for _, r in ipairs(Config.Rarities) do Config.RarityById[r.id] = r end

---------------------------------------------------------------------------
-- VARIANTS: rolled on every capsule open, separate from rarity.
---------------------------------------------------------------------------
Config.Variants = {
	-- mult = Ki/s və Power çarpanı, xp = Zenkai XP çarpanı (Tower döyüşləri)
	{ id = "Normal",    mult = 1,  xp = 1,    chance = 92.5, color = RGB(255, 255, 255) },
	{ id = "Shiny",     mult = 2,  xp = 1.15, chance = 5.0, color = RGB(255, 250, 200) },
	{ id = "Golden",    mult = 4,  xp = 1.35, chance = 1.75, color = RGB(255, 200, 40) },
	{ id = "Corrupted", mult = 7,  xp = 1.6,  chance = 0.6,  color = RGB(170, 40, 70) },
	{ id = "Cosmic",    mult = 12, xp = 2,    chance = 0.15, color = RGB(150, 110, 255) },
}
Config.VariantById = {}
for i, v in ipairs(Config.Variants) do
	v.order = i
	Config.VariantById[v.id] = v
end

-- Variant Fusion: eyni fighterin eyni variantından N ədəd -> 1 növbəti variant (5 Normal -> Shiny, sonra 3-3)
function Config.VariantFuseCost(variantId: string?): number
	return (variantId or "Normal") == "Normal" and 5 or 3
end
-- Variantın bütün bonusları bir sətirdə (fighter paneli / kart üçün)
function Config.VariantBuffText(variantId: string?): string
	local v = Config.VariantById[variantId or "Normal"]
	if not v or v.id == "Normal" then return "" end
	return ("x%g Ki  •  x%g Power  •  x%g Zenkai XP"):format(v.mult, v.mult, v.xp or 1)
end
function Config.VariantXPMult(variantId: string?): number
	local v = Config.VariantById[variantId or "Normal"]
	return v and v.xp or 1
end
function Config.NextVariant(variantId: string?)
	local v = Config.VariantById[variantId or "Normal"]
	return v and Config.Variants[v.order + 1] or nil
end

-- Variant luck (Upgrades "VariantLuck" × Gods' Blessing): Normal-dan başqa variantların çəkisi luck dəfə artır.
-- Faktiki şanslar (faizlə, cəmi 100)
function Config.VariantChances(luck: number?): { [string]: number }
	luck = math.max(1, luck or 1)
	local total = 0
	for _, v in ipairs(Config.Variants) do
		total += v.id == "Normal" and v.chance or v.chance * luck
	end
	local out = {}
	for _, v in ipairs(Config.Variants) do
		out[v.id] = (v.id == "Normal" and v.chance or v.chance * luck) / total * 100
	end
	return out
end

---------------------------------------------------------------------------
-- FIGHTERS
-- rarity and income are separate, configurable properties.
-- power = PowerIndex (story strength, shown to players; not used for income).
-- line/form = transformation line; each form is its own collectible unit.
-- look = { body, hair, hairStyle, aura } used by FighterBuilder.
---------------------------------------------------------------------------
Config.Fighters = {}
Config.FighterById = {}

local function F(id: string, name: string, rarity: string, income: number, power: number,
	line: string?, form: string?, body: Color3, hair: Color3?, hairStyle: string, aura: Color3?)
	local f = {
		id = id, name = name, rarity = rarity, income = income, power = power,
		line = line, form = form,
		body = body, hair = hair, hairStyle = hairStyle, aura = aura,
	}
	table.insert(Config.Fighters, f)
	Config.FighterById[id] = f
end

local BLACK, GOLD, ORANGE = RGB(30, 25, 25), RGB(255, 215, 70), RGB(240, 120, 40)
local CRIMSON, AZURE, SILVER = RGB(230, 40, 40), RGB(60, 200, 255), RGB(220, 225, 240)
local VIOLET, ROSE, EMERALD = RGB(170, 70, 255), RGB(255, 120, 190), RGB(70, 230, 110)

-- Common -----------------------------------------------------------------
F("KidKairo",     "Launch",                  "Common", 3, 120,   "Kairo", "Kid",  ORANGE, BLACK, "Spikes", nil)
F("MonkRin",      "Mr. Satan (Hercule)",     "Common", 2, 90,    nil, nil, RGB(240, 140, 50), nil, "Bald", nil)
F("DesertYaro",   "Oolong",                  "Common", 2, 85,    nil, nil, RGB(200, 160, 90), BLACK, "Long", nil)
F("ShellSage",    "Puar",                    "Common", 4, 140,   "Sage", "Elder", RGB(230, 120, 60), nil, "Bald", nil)
F("ScoutTrooper", "Emperor Pilaf",           "Common", 5, 160,   nil, nil, RGB(80, 90, 110), RGB(60, 60, 70), "Visor", nil)

-- Uncommon ---------------------------------------------------------------
F("TenraThreeEye","Chi-Chi",                 "Uncommon", 9, 300,  nil, nil, RGB(60, 120, 70), nil, "Bald", nil)
F("LittleChao",   "Videl",                   "Uncommon", 6, 220,  nil, nil, RGB(240, 240, 250), nil, "Bald", nil)
F("RakkusRaider", "Yajirobe",                "Uncommon", 12, 420, nil, nil, RGB(60, 50, 50), BLACK, "Long", nil)
F("SproutGrunt",  "Master Roshi (Base)",     "Uncommon", 7, 260,  nil, nil, RGB(90, 170, 70), nil, "Antenna", nil)

-- Rare -------------------------------------------------------------------
F("CloudKairo",   "Chiaotzu",                "Rare", 22, 650,  "Kairo", "Teen", ORANGE, BLACK, "Spikes", RGB(255, 255, 255))
F("BrutusBrute",  "Saibaman",                "Rare", 30, 900,  nil, nil, RGB(70, 60, 60), nil, "Bald", RGB(255, 230, 160))
F("PrinceVexar",  "Guldo",                   "Rare", 45, 1300, "Vexar", "Base", RGB(40, 60, 140), BLACK, "Upswept", RGB(140, 160, 255))
F("ZorrikVain",   "Yamcha",                  "Rare", 28, 850,  nil, nil, RGB(90, 160, 140), RGB(40, 90, 70), "Long", RGB(120, 230, 200))
F("DodrakBrute",  "Krillin",                 "Rare", 18, 700,  nil, nil, RGB(240, 130, 170), nil, "Horns", RGB(255, 150, 190))
F("CaptainGirr",  "Tien Shinhan",            "Rare", 40, 1200, nil, nil, RGB(110, 60, 160), nil, "Horns", RGB(200, 140, 255))
F("RukkoHeavy",   "Raditz",                  "Rare", 35, 1000, nil, nil, RGB(200, 120, 60), RGB(240, 240, 240), "Mohawk", RGB(255, 200, 120))
F("GlimFreezer",  "Nappa",                   "Rare", 16, 600, nil, nil, RGB(110, 170, 80), nil, "Antenna", RGB(160, 255, 140))
F("ZarkonFirst",  "Cui",                     "Rare", 48, 1500, "Zarkon", "First Form", RGB(240, 235, 245), nil, "Horns", RGB(200, 120, 255))
F("UnitNineteen", "Dodoria",                 "Rare", 25, 800,  "Units", "19", RGB(230, 230, 235), nil, "Visor", RGB(120, 220, 255))
F("UnitTwenty",   "Zarbon",                  "Rare", 32, 950,  "Units", "20", RGB(210, 210, 220), RGB(240, 240, 240), "Visor", RGB(120, 220, 255))

-- Epic -------------------------------------------------------------------
F("ShellSageMax",   "Recoome",               "Epic", 55, 1600,  "Sage", "Max Power", RGB(230, 120, 60), nil, "Bald", RGB(255, 240, 200))
F("CrimsonKairo",   "Burter",                "Epic", 80, 2600,  "Kairo", "Crimson Surge", ORANGE, BLACK, "Spikes", CRIMSON)
F("MoonbeastVexar", "Jeice",                 "Epic", 110, 3200, "Vexar", "Moonbeast", RGB(120, 70, 40), RGB(100, 60, 30), "Ears", RGB(255, 120, 60))
F("AscendedKairo",  "Captain Ginyu",         "Epic", 130, 4000, "Kairo", "Ascended", ORANGE, GOLD, "Spikes", GOLD)
F("AscendedVexar",  "Nail",                  "Epic", 125, 3900, "Vexar", "Ascended", RGB(40, 60, 140), GOLD, "Upswept", GOLD)
F("RivenBlade",     "Bardock",               "Epic", 105, 3400, nil, nil, RGB(40, 40, 60), RGB(170, 140, 220), "Long", RGB(170, 140, 255))
F("UnitSeventeen",  "Goku (Base / Kaioken)", "Epic", 95, 3000,  "Units", "17", RGB(40, 90, 70), BLACK, "Short", RGB(120, 255, 180))
F("UnitEighteen",   "Vegeta (Saiyan Saga)",  "Epic", 95, 3000,  "Units", "18", RGB(60, 70, 110), RGB(255, 230, 150), "Short", RGB(120, 220, 255))
F("ZarkonFinal",    "Piccolo (Base)",        "Epic", 140, 4500, "Zarkon", "Final Form", RGB(250, 250, 255), RGB(160, 60, 220), "Bald", RGB(190, 90, 255))

-- Legendary --------------------------------------------------------------
F("HiddenKid",       "Future Trunks (Base)",       "Legendary", 155, 5000,  "Kairo", "Hidden Power", ORANGE, BLACK, "Spikes", RGB(255, 255, 255))
F("SuperVexar",      "Android 19",                 "Legendary", 200, 7000,  "Vexar", "Super", RGB(40, 60, 140), GOLD, "Upswept", GOLD)
F("AscendedIIKairo", "Android 20 (Dr. Gero)",      "Legendary", 250, 9500,  "Kairo", "Ascended II", ORANGE, GOLD, "Spikes", RGB(255, 235, 120))
F("AscendedIIVexar", "Goten & Kid Trunks",         "Legendary", 245, 9200,  "Vexar", "Ascended II", RGB(40, 60, 140), GOLD, "Upswept", RGB(255, 235, 120))
F("AscendedIIKael",  "Android 18",                 "Legendary", 270, 10500, "Kael", "Ascended II", RGB(110, 60, 160), GOLD, "Spikes", RGB(255, 235, 120))
F("AscendedIIIKairo","Android 17",                 "Legendary", 325, 13000, "Kairo", "Ascended III", ORANGE, GOLD, "TallSpikes", GOLD)
F("CorruptVexar",    "Android 16",                 "Legendary", 300, 12000, "Vexar", "Corrupted", RGB(40, 60, 140), GOLD, "Upswept", RGB(255, 60, 160))
F("PerfectHexis",    "Frieza (Final Form)",        "Legendary", 340, 14000, "Hexis", "Perfect", RGB(90, 170, 90), RGB(30, 40, 30), "Crown", RGB(120, 255, 120))
F("UnleashedKael",   "Super Saiyan Goku (Namek)",  "Legendary", 360, 15000, "Kael", "Unleashed", RGB(110, 60, 160), BLACK, "Spikes", RGB(255, 255, 255))

-- Mythic -----------------------------------------------------------------
F("SuperBubbo",       "Super Vegeta",          "Mythic", 475, 22000,  "Bubbo", "Super", ROSE, nil, "Antenna", RGB(255, 100, 200))
F("KidBubbo",         "Gotenks (SSJ3)",        "Mythic", 575, 28000,  "Bubbo", "Kid", ROSE, nil, "Antenna", RGB(255, 60, 170))
F("Vexkai",           "Perfect Cell",          "Mythic", 620, 32000, "Vexkai", "Fused", RGB(50, 80, 170), BLACK, "Spikes", RGB(255, 255, 255))
F("SuperVexkai",      "Super Saiyan 2 Gohan (Teen)", "Mythic", 715, 38000, "Vexkai", "Super", RGB(50, 80, 170), GOLD, "Spikes", GOLD)
F("Kairex",           "Majin Vegeta",          "Mythic", 690, 36000, "Kairex", "Fused", RGB(30, 30, 40), CRIMSON, "Spikes", GOLD)
F("FlameDivineKairo", "Super Saiyan 3 Goku",   "Mythic", 760, 42000, "Kairo", "Divine Flame", ORANGE, CRIMSON, "Spikes", RGB(255, 80, 60))
F("FlameDivineVexar", "Ultimate Gohan (Buu Saga)", "Mythic", 735, 41000, "Vexar", "Divine Flame", RGB(40, 60, 140), CRIMSON, "Upswept", RGB(255, 80, 60))
F("GoldenZarkon",     "Super Buu (Buuhan)",    "Mythic", 800, 45000, "Zarkon", "Golden", GOLD, RGB(160, 60, 220), "Bald", GOLD)
F("VossAssassin",     "Kid Buu",               "Mythic", 670, 35000, nil, nil, RGB(40, 40, 50), RGB(120, 140, 200), "Crown", RGB(120, 120, 255))
F("ToppGuard",        "Dabura",                "Mythic", 525, 25000,  nil, nil, RGB(200, 40, 40), RGB(40, 40, 40), "Mohawk", RGB(255, 120, 80))
F("DyzSwift",         "Super Saiyan God Goku", "Mythic", 500, 24000,  nil, nil, RGB(200, 40, 40), RGB(240, 240, 240), "Ears", RGB(200, 200, 255))

-- Divine -----------------------------------------------------------------
F("LordBast",         "Golden Frieza",                  "Divine", 1760, 130000, nil, nil, VIOLET, RGB(60, 30, 90), "Ears", RGB(150, 60, 255))
F("WhelAttendant",    "Hit",                            "Divine", 1925, 150000, nil, nil, RGB(140, 180, 230), SILVER, "TallSpikes", RGB(180, 220, 255))
F("SSJ4Vegeta",       "Super Saiyan 4 Vegeta", "Divine", 1290, 84000, nil, nil, RGB(190, 40, 40), RGB(40, 60, 160), "Spikes", RGB(120, 200, 255))
F("AzureVexar",       "Fused Zamasu",                   "Divine", 1200, 78000,  "Vexar", "Azure Divine", RGB(40, 60, 140), AZURE, "Upswept", AZURE)
F("AzureCrimsonKairo","Toppo (God of Destruction Mode)","Divine", 1490, 100000, "Kairo", "Azure Crimson", ORANGE, AZURE, "Spikes", CRIMSON)
F("JornTitan",        "Kefla (SSJ2)",                   "Divine", 1825, 140000, nil, nil, RGB(200, 70, 60), nil, "Bald", RGB(255, 110, 60))
F("SilverSignKairo",  "Super Saiyan Blue Vegito",       "Divine", 1595, 115000, "Kairo", "Silver Sign", ORANGE, BLACK, "Spikes", SILVER)
F("JanembaDivine",    "Janemba (Demon Form)", "Divine", 1265, 82000, nil, nil, RGB(190, 40, 60), RGB(40, 30, 40), "Horns", RGB(255, 200, 60))
F("AzureKairex",        "Orange Piccolo",                "Divine", 1760, 110000, "Kairex", "Azure", RGB(30, 30, 40), AZURE, "Spikes", AZURE)

-- Secret -----------------------------------------------------------------
F("SilverInstinctKairo","Jiren (Full Power)",            "Secret", 4750, 500000, "Kairo", "Silver Instinct", ORANGE, SILVER, "Spikes", SILVER)
F("AzureVexkai",        "Beast Gohan",                   "Secret", 4400, 460000, "Vexkai", "Azure", RGB(50, 80, 170), AZURE, "Spikes", AZURE)
F("BeastKael",          "Ultra Ego Vegeta",              "Secret", 5000, 520000, "Kael", "Beast", RGB(110, 60, 160), SILVER, "TallSpikes", RGB(200, 60, 255))
F("OzarPrime",          "Mastered Ultra Instinct Goku",  "Secret", 3250, 300000,  nil, nil, RGB(255, 140, 50), nil, "Antenna", RGB(255, 150, 60))
F("BrakkBerserker",     "Super Saiyan Blue Gogeta",      "Secret", 5450, 600000, "Brakk", "Full Power", RGB(60, 50, 40), RGB(120, 255, 120), "TallSpikes", EMERALD)
F("EgoVexar",           "Black Frieza",                  "Secret", 4000, 400000, "Vexar", "Ego", RGB(40, 60, 140), RGB(150, 60, 220), "Upswept", VIOLET)
F("VoidZarkon",         "Beerus / Grand Zeno",           "Secret", 5900, 650000, "Zarkon", "Void", RGB(20, 20, 25), RGB(120, 40, 180), "Horns", RGB(90, 0, 160))

-- Daily Login exclusive (DailyConfig): kapsuldan çıxmır, yalnız 28 günlük Daily təqvimindən gəlir --
F("DailyDawnbringer", "Dawnbringer",               "Mythic",    900,  60000,  nil, "Login Exclusive", RGB(255, 150, 50), RGB(255, 236, 170), "TallSpikes", RGB(255, 170, 60))

-- Fusion only (FusionConfig, Piccolo): kapsuldan çıxmır -------------------
F("Tiencha",     "Tiencha",                   "Epic",      70,   2400,   nil, "Fusion", ORANGE, BLACK, "Long", nil)
F("Gokule",      "Gokule",                    "Epic",      135,  4200,   nil, "Fusion", ORANGE, BLACK, "Spikes", GOLD)
F("PiccoloNail", "Piccolo (Fused with Nail)", "Legendary", 320,  10500,  nil, "Fusion", VIOLET, nil, "Antenna", EMERALD)
F("SuperGogeta", "Super Gogeta",              "Divine",    1450, 88000,  nil, "Fusion", AZURE, GOLD, "TallSpikes", GOLD)
F("SuperVegito", "Super Vegito",              "Divine",    1650, 100000, nil, "Fusion", AZURE, GOLD, "Upswept", GOLD)

---------------------------------------------------------------------------
-- DRAGON BALL LOOKS: yuxarıdakı F(...) sətirlərinin rəngləri köhnə placeholder personajlardandır.
-- Bu cədvəl hər fighteri adına uyğun görünüşə gətirir (FighterBuilder: body = üst/gi, pants = alt,
-- skin = dəri, trim = kəmər/bilərzik/çəkmə xətti, hair + hairStyle, aura). power/income = lore güc sırası
-- (yalnız eyni rarity daxilində dəyişdirilib, kapsul balansı qalır). Id-lər dəyişmir (saxlanmış data).
---------------------------------------------------------------------------
do
	local GI, GI_D, GI_TRIM = RGB(240, 120, 40), RGB(222, 105, 32), RGB(40, 80, 200) -- Turtle School gi
	local ARMOR, SUIT, SUIT_B = RGB(232, 228, 210), RGB(40, 50, 115), RGB(40, 60, 160) -- Saiyan / Frieza Force zirehi
	local NAMEK, PURPLE_GI, SASH = RGB(105, 175, 80), RGB(95, 50, 145), RGB(90, 160, 220)
	local PINK, WHITE, GOLD_H = RGB(250, 150, 190), RGB(242, 242, 246), RGB(255, 220, 70)
	local BLK = RGB(30, 25, 25)
	local Looks = {
		-- Common
		KidKairo = { body = RGB(220, 80, 100), pants = RGB(60, 80, 140), hair = RGB(45, 70, 160), hairStyle = "Long" },
		MonkRin = { body = WHITE, pants = WHITE, trim = RGB(220, 170, 40), skin = RGB(205, 150, 110), hair = BLK, hairStyle = "Short" },
		DesertYaro = { body = RGB(60, 80, 150), pants = RGB(60, 80, 150), skin = RGB(250, 175, 190), hair = RGB(250, 175, 190), hairStyle = "Ears" },
		ShellSage = { body = RGB(120, 175, 235), pants = RGB(120, 175, 235), skin = RGB(120, 175, 235), hair = RGB(120, 175, 235), hairStyle = "Ears" },
		ScoutTrooper = { body = RGB(80, 90, 130), pants = RGB(60, 60, 80), skin = RGB(120, 160, 230), hair = RGB(240, 240, 230), hairStyle = "Crown" },
		-- Uncommon
		TenraThreeEye = { body = RGB(150, 60, 150), pants = RGB(150, 60, 150), hair = BLK, hairStyle = "Long" },
		LittleChao = { body = WHITE, pants = RGB(40, 40, 55), hair = BLK, hairStyle = "Short" },
		RakkusRaider = { body = RGB(150, 110, 70), pants = RGB(90, 110, 70), hair = BLK, hairStyle = "Long" },
		SproutGrunt = { body = RGB(240, 150, 60), pants = RGB(225, 205, 160), hair = WHITE, hairStyle = "Bald" },
		-- Rare (güc sırası: Saibaman < Chiaotzu < Yamcha < Krillin < Tien < Raditz < Guldo < Nappa < Cui < Dodoria < Zarbon)
		CloudKairo = { body = RGB(80, 140, 80), pants = RGB(240, 200, 80), skin = RGB(252, 240, 240), hairStyle = "Bald", power = 650, income = 22 },
		BrutusBrute = { body = RGB(90, 165, 70), pants = RGB(70, 140, 55), skin = RGB(90, 165, 70), hairStyle = "Bald", power = 600, income = 16 },
		PrinceVexar = { body = ARMOR, pants = SUIT, skin = RGB(120, 175, 95), hairStyle = "Bald", power = 950, income = 32 },
		ZorrikVain = { body = GI, pants = GI_D, trim = GI_TRIM, hair = BLK, hairStyle = "Long", power = 700, income = 18 },
		DodrakBrute = { body = GI, pants = GI_D, trim = GI_TRIM, hairStyle = "Bald", power = 800, income = 25 },
		CaptainGirr = { body = RGB(60, 120, 70), pants = RGB(220, 200, 140), trim = RGB(200, 40, 40), hairStyle = "Bald", power = 850, income = 28 },
		RukkoHeavy = { body = ARMOR, pants = RGB(35, 35, 45), trim = RGB(120, 80, 50), hair = BLK, hairStyle = "Long", power = 900, income = 30 },
		GlimFreezer = { body = ARMOR, pants = SUIT, hair = BLK, hairStyle = "Bald", power = 1000, income = 35 },
		ZarkonFirst = { body = ARMOR, pants = SUIT, skin = RGB(150, 95, 165), hair = RGB(150, 95, 165), hairStyle = "Ears", power = 1200, income = 40 },
		UnitNineteen = { body = ARMOR, pants = SUIT, skin = RGB(240, 130, 170), hair = RGB(240, 130, 170), hairStyle = "Horns", power = 1300, income = 45 },
		UnitTwenty = { body = ARMOR, pants = SUIT, skin = RGB(150, 205, 190), hair = RGB(70, 160, 90), hairStyle = "Long", power = 1500, income = 48 },
		-- Epic
		ShellSageMax = { body = ARMOR, pants = SUIT, hair = RGB(230, 90, 40), hairStyle = "Long" },
		CrimsonKairo = { body = ARMOR, pants = SUIT, skin = RGB(70, 110, 200), hair = RGB(70, 110, 200), hairStyle = "Ears" },
		MoonbeastVexar = { body = ARMOR, pants = SUIT, skin = RGB(205, 75, 65), hair = WHITE, hairStyle = "Long" },
		AscendedKairo = { body = ARMOR, pants = SUIT, skin = RGB(140, 90, 175), hair = BLK, hairStyle = "Horns" },
		AscendedVexar = { body = PURPLE_GI, pants = PURPLE_GI, trim = SASH, skin = NAMEK, hair = NAMEK, hairStyle = "Antenna" },
		RivenBlade = { body = RGB(60, 95, 60), pants = RGB(35, 35, 45), trim = RGB(210, 40, 40), hair = BLK, hairStyle = "Spikes" },
		UnitSeventeen = { body = GI, pants = GI_D, trim = GI_TRIM, hair = BLK, hairStyle = "Spikes", aura = RGB(230, 50, 50) },
		UnitEighteen = { body = ARMOR, pants = SUIT, trim = WHITE, hair = BLK, hairStyle = "Upswept", aura = RGB(160, 120, 255) },
		ZarkonFinal = { body = PURPLE_GI, pants = PURPLE_GI, trim = SASH, skin = NAMEK, hair = NAMEK, hairStyle = "Antenna", aura = RGB(240, 240, 210) },
		-- Legendary
		HiddenKid = { body = RGB(45, 55, 85), pants = RGB(70, 70, 80), trim = RGB(220, 180, 60), hair = RGB(190, 160, 225), hairStyle = "Long" },
		SuperVexar = { body = WHITE, pants = RGB(60, 85, 60), trim = RGB(230, 200, 60), skin = WHITE, hairStyle = "Bald" },
		AscendedIIKairo = { body = WHITE, pants = RGB(70, 80, 60), hair = WHITE, hairStyle = "Long" },
		AscendedIIVexar = { body = GI, pants = GI_D, trim = GI_TRIM, hair = BLK, hairStyle = "Spikes" },
		AscendedIIKael = { body = RGB(50, 85, 150), pants = RGB(40, 40, 50), trim = WHITE, hair = RGB(250, 225, 150), hairStyle = "Short" },
		AscendedIIIKairo = { body = RGB(40, 40, 45), pants = RGB(60, 85, 145), trim = GI, hair = BLK, hairStyle = "Long" },
		CorruptVexar = { body = RGB(70, 120, 70), pants = RGB(90, 95, 70), trim = RGB(40, 40, 40), hair = RGB(230, 90, 40), hairStyle = "Mohawk" },
		PerfectHexis = { body = WHITE, pants = WHITE, skin = WHITE, trim = RGB(150, 60, 200), hairStyle = "Bald", aura = RGB(190, 110, 255) },
		UnleashedKael = { body = GI, pants = GI_D, trim = GI_TRIM, hair = GOLD_H, hairStyle = "Spikes", aura = GOLD_H },
		-- Mythic
		SuperBubbo = { body = SUIT_B, pants = SUIT_B, trim = WHITE, hair = GOLD_H, hairStyle = "Upswept", aura = GOLD_H },
		KidBubbo = { body = WHITE, pants = WHITE, trim = RGB(60, 110, 200), hair = GOLD_H, hairStyle = "TallSpikes", aura = GOLD_H },
		Vexkai = { body = RGB(110, 180, 90), pants = RGB(40, 40, 40), trim = RGB(40, 40, 40), skin = RGB(225, 205, 225), hair = RGB(70, 130, 70), hairStyle = "Crown", aura = RGB(255, 230, 120) },
		SuperVexkai = { body = PURPLE_GI, pants = PURPLE_GI, trim = SASH, hair = GOLD_H, hairStyle = "Spikes", aura = GOLD_H },
		Kairex = { body = SUIT_B, pants = SUIT_B, trim = WHITE, hair = GOLD_H, hairStyle = "Upswept", aura = RGB(255, 200, 60) },
		FlameDivineKairo = { body = GI, pants = GI_D, trim = GI_TRIM, hair = GOLD_H, hairStyle = "TallSpikes", aura = GOLD_H },
		FlameDivineVexar = { body = GI, pants = GI_D, trim = GI_TRIM, hair = BLK, hairStyle = "Short", aura = RGB(240, 240, 255) },
		GoldenZarkon = { body = RGB(35, 35, 40), pants = WHITE, trim = RGB(240, 200, 60), skin = PINK, hair = PINK, hairStyle = "Antenna", aura = PINK, power = 24000, income = 500 },
		VossAssassin = { body = PINK, pants = WHITE, trim = RGB(240, 200, 60), skin = PINK, hair = PINK, hairStyle = "Antenna", aura = RGB(255, 110, 200) },
		ToppGuard = { body = RGB(40, 40, 55), pants = RGB(40, 40, 55), skin = RGB(200, 55, 55), hair = RGB(240, 235, 220), hairStyle = "Horns", aura = RGB(255, 90, 60) },
		DyzSwift = { body = GI, pants = GI_D, trim = GI_TRIM, hair = RGB(220, 40, 70), hairStyle = "Spikes", aura = RGB(255, 80, 90), power = 45000, income = 800 },
		-- Divine
		LordBast = { body = RGB(240, 195, 60), pants = RGB(240, 195, 60), skin = RGB(240, 195, 60), trim = RGB(150, 60, 200), hairStyle = "Bald", aura = RGB(255, 210, 70) },
		WhelAttendant = { body = RGB(55, 45, 80), pants = RGB(55, 45, 80), skin = RGB(150, 95, 175), hair = RGB(110, 60, 135), hairStyle = "Crown", aura = RGB(170, 120, 255), power = 115000, income = 1595 },
		SSJ4Vegeta = { body = RGB(185, 45, 45), pants = RGB(40, 40, 50), hair = BLK, hairStyle = "Upswept", aura = RGB(255, 80, 80) },
		AzureVexar = { body = RGB(60, 60, 80), pants = RGB(220, 220, 230), trim = RGB(220, 180, 60), skin = RGB(140, 195, 120), hair = WHITE, hairStyle = "Mohawk", aura = RGB(255, 120, 200) },
		AzureCrimsonKairo = { body = RGB(200, 40, 50), pants = RGB(30, 30, 35), skin = RGB(170, 120, 170), hairStyle = "Bald", aura = RGB(150, 60, 220) },
		JornTitan = { body = RGB(80, 190, 90), pants = RGB(225, 225, 235), hair = GOLD_H, hairStyle = "TallSpikes", aura = RGB(170, 255, 120) },
		SilverSignKairo = { body = GI, pants = SUIT_B, trim = WHITE, hair = RGB(60, 180, 255), hairStyle = "Upswept", aura = RGB(70, 190, 255), power = 150000, income = 1925 },
		JanembaDivine = { body = RGB(190, 40, 60), pants = RGB(60, 30, 50), skin = RGB(190, 40, 60), hair = RGB(240, 200, 60), hairStyle = "Horns", aura = RGB(255, 180, 60) },
		AzureKairex = { body = PURPLE_GI, pants = PURPLE_GI, trim = SASH, skin = RGB(240, 140, 60), hair = RGB(240, 140, 60), hairStyle = "Antenna", aura = RGB(255, 150, 60) },
		-- Secret
		SilverInstinctKairo = { body = RGB(200, 40, 50), pants = RGB(30, 30, 35), skin = RGB(175, 175, 195), hairStyle = "Bald", aura = RGB(255, 70, 70), power = 300000, income = 3250 },
		AzureVexkai = { body = PURPLE_GI, pants = PURPLE_GI, trim = RGB(200, 40, 40), hair = RGB(235, 235, 245), hairStyle = "TallSpikes", aura = RGB(220, 70, 190) },
		BeastKael = { body = ARMOR, pants = RGB(30, 40, 100), hair = RGB(140, 60, 200), hairStyle = "Upswept", aura = RGB(170, 60, 240) },
		OzarPrime = { body = GI, pants = GI_D, trim = GI_TRIM, hair = RGB(225, 230, 245), hairStyle = "Spikes", aura = RGB(220, 230, 255), power = 500000, income = 4750 },
		BrakkBerserker = { body = RGB(35, 35, 45), pants = WHITE, trim = GI, hair = RGB(60, 180, 255), hairStyle = "Spikes", aura = RGB(70, 190, 255) },
		EgoVexar = { body = RGB(35, 35, 40), pants = RGB(35, 35, 40), skin = RGB(35, 35, 40), trim = RGB(160, 70, 230), hairStyle = "Bald", aura = RGB(150, 60, 220) },
		VoidZarkon = { name = "Beerus (God of Destruction)", body = RGB(30, 30, 35), pants = WHITE, trim = RGB(220, 170, 60), skin = RGB(150, 110, 190), hair = RGB(150, 110, 190), hairStyle = "Ears", aura = RGB(150, 60, 220) },
	}
	-- Fusion unitləri (fusion = true: Index mükafatı bunları tələb etmir). split = bədənin sağ yarısının rəngləri { üst, alt }
	for id, look in pairs({
		Tiencha = { body = GI, pants = GI_D, trim = GI_TRIM, split = { RGB(60, 120, 70), RGB(220, 200, 140) }, hair = BLK, hairStyle = "Long" },
		Gokule = { body = GI, pants = GI_D, trim = RGB(220, 170, 40), split = { WHITE, WHITE }, cape = RGB(190, 35, 45), hair = BLK, hairStyle = "Spikes", aura = RGB(255, 190, 90) },
		PiccoloNail = { body = PURPLE_GI, pants = PURPLE_GI, trim = SASH, split = { RGB(40, 75, 150), RGB(40, 75, 150) }, skin = RGB(90, 190, 80), hair = NAMEK, hairStyle = "Antenna", aura = RGB(130, 255, 120) },
		SuperGogeta = { body = RGB(25, 35, 75), pants = WHITE, trim = RGB(70, 150, 220), vest = GI, hair = GOLD_H, hairStyle = "TallSpikes", aura = GOLD_H },
		SuperVegito = { body = RGB(35, 60, 170), pants = RGB(35, 60, 170), trim = GI, hair = GOLD_H, hairStyle = "Upswept", aura = RGB(255, 235, 110) },
	}) do
		look.fusion = true
		Looks[id] = look
	end
	Looks.BrakkBerserker.vest = GI
	Looks.KidBubbo.body, Looks.KidBubbo.vest = RGB(45, 95, 190), RGB(250, 200, 60)
	-- Daily Login exclusive (exclusive = true: Index mükafatı tələb etmir): sübh rəngləri
	Looks.DailyDawnbringer = { body = RGB(255, 140, 40), pants = RGB(40, 44, 70), trim = RGB(255, 214, 90), vest = RGB(30, 34, 58),
		cape = RGB(220, 50, 50), hair = RGB(255, 240, 190), hairStyle = "TallSpikes", aura = RGB(255, 180, 70), exclusive = true }
	for id, look in pairs(Looks) do
		local f = Config.FighterById[id]
		if f then
			for k, v in pairs(look) do f[k] = v end
		end
	end
end

---------------------------------------------------------------------------
-- CAPSULES: exact drop tables (percent, must total 100).
-- Roll order: rarity first, then a fighter of that rarity from `pool`.
-- unlockEarned = total Ki a player must have earned to buy it.
---------------------------------------------------------------------------
Config.Capsules = {
	{ id = "Meadow", name = "Kame House Capsule", price = 375, unlockEarned = 0,
	  color = RGB(235, 240, 255), accent = RGB(255, 255, 255),
	  weights = { Common = 65, Uncommon = 25, Rare = 8, Epic = 1.8, Legendary = 0.2 },
	  pool = { "KidKairo", "MonkRin", "DesertYaro", "ShellSage", "TenraThreeEye", "LittleChao", "CloudKairo", "ShellSageMax", "HiddenKid" } },

	{ id = "Forest", name = "Mount Paozu Capsule", price = 1500, unlockEarned = 800,
	  color = RGB(120, 200, 110), accent = RGB(230, 255, 180),
	  -- 2026-12 balans: əvvəl Meadow ilə eyni gəlir (x4 qiymətə) verirdi -> real addım olsun
	  weights = { Common = 50, Uncommon = 32, Rare = 13, Epic = 4, Legendary = 1 },
	  pool = { "KidKairo", "MonkRin", "DesertYaro", "ShellSage", "TenraThreeEye", "LittleChao", "CloudKairo", "ShellSageMax", "HiddenKid" } },

	{ id = "Stone", name = "Korin Tower Capsule", price = 6000, unlockEarned = 3000,
	  color = RGB(170, 160, 150), accent = RGB(120, 110, 100),
	  weights = { Common = 45, Uncommon = 32, Rare = 16, Epic = 6, Legendary = 1 },
	  pool = { "ScoutTrooper", "KidKairo", "RakkusRaider", "SproutGrunt", "BrutusBrute", "PrinceVexar", "CrimsonKairo", "MoonbeastVexar", "HiddenKid",
	           "MonkRin", "DesertYaro", "ShellSage", "TenraThreeEye", "LittleChao", "CloudKairo", "ShellSageMax" } },

	{ id = "Warrior", name = "Tenkaichi Budokai Capsule", price = 25000, unlockEarned = 10000,
	  color = RGB(255, 200, 60), accent = RGB(255, 140, 40),
	  weights = { Common = 40, Uncommon = 33, Rare = 18, Epic = 7.5, Legendary = 1.5 },
	  pool = { "ScoutTrooper", "KidKairo", "RakkusRaider", "SproutGrunt", "BrutusBrute", "PrinceVexar", "CrimsonKairo", "MoonbeastVexar", "HiddenKid" } },

	{ id = "Ruby", name = "Red Ribbon Capsule", price = 112500, unlockEarned = 45000,
	  color = RGB(255, 80, 90), accent = RGB(255, 200, 120),
	  weights = { Common = 35, Uncommon = 33, Rare = 20, Epic = 9, Legendary = 2.5, Mythic = 0.5 },
	  pool = { "ScoutTrooper", "KidKairo", "RakkusRaider", "SproutGrunt", "BrutusBrute", "PrinceVexar", "CrimsonKairo", "MoonbeastVexar", "HiddenKid",
	           "ZorrikVain", "DodrakBrute", "CaptainGirr", "RukkoHeavy", "GlimFreezer", "ZarkonFirst", "ZarkonFinal", "AscendedKairo", "SuperVexar", "GoldenZarkon" } },

	{ id = "Emerald", name = "Namek Capsule", price = 312500, unlockEarned = 100000,
	  color = RGB(80, 220, 120), accent = RGB(180, 90, 255),
	  weights = { Common = 30, Uncommon = 30, Rare = 22, Epic = 12, Legendary = 5, Mythic = 1 },
	  pool = { "ScoutTrooper", "SproutGrunt", "ZorrikVain", "DodrakBrute", "CaptainGirr", "RukkoHeavy", "GlimFreezer", "ZarkonFirst",
	           "ZarkonFinal", "AscendedKairo", "SuperVexar", "GoldenZarkon" } },

	{ id = "Sapphire", name = "Capsule Corp Capsule", price = 625000, unlockEarned = 300000,
	  color = RGB(60, 110, 255), accent = RGB(120, 220, 255),
	  weights = { Uncommon = 35, Rare = 30, Epic = 20, Legendary = 12, Mythic = 3 },
	  pool = { "ScoutTrooper", "SproutGrunt", "ZorrikVain", "DodrakBrute", "CaptainGirr", "RukkoHeavy", "GlimFreezer", "ZarkonFirst",
	           "ZarkonFinal", "AscendedKairo", "SuperVexar", "GoldenZarkon", "RakkusRaider", "UnitNineteen", "UnitTwenty", "UnitSeventeen",
	           "UnitEighteen", "RivenBlade", "AscendedVexar", "PerfectHexis", "AscendedIIKael", "FlameDivineKairo" } },

	{ id = "Circuit", name = "Android Lab Capsule", price = 2250000, unlockEarned = 750000,
	  color = RGB(80, 200, 255), accent = RGB(0, 255, 255),
	  weights = { Uncommon = 15, Rare = 25, Epic = 30, Legendary = 22, Mythic = 8 },
	  pool = { "ScoutTrooper", "RakkusRaider", "UnitNineteen", "UnitTwenty", "UnitSeventeen", "UnitEighteen", "RivenBlade", "AscendedVexar",
	           "SuperVexar", "PerfectHexis", "AscendedIIKael", "FlameDivineKairo" } },

	{ id = "Galaxy", name = "King Kai Capsule", price = 4375000, unlockEarned = 2000000,
	  color = RGB(150, 90, 255), accent = RGB(255, 120, 230),
	  weights = { Rare = 25, Epic = 30, Legendary = 25, Mythic = 15, Divine = 5 },
	  pool = { "ScoutTrooper", "RakkusRaider", "UnitNineteen", "UnitTwenty", "UnitSeventeen", "UnitEighteen", "RivenBlade", "AscendedVexar",
	           "SuperVexar", "PerfectHexis", "AscendedIIKael", "FlameDivineKairo", "LittleChao", "CaptainGirr", "AscendedKairo", "CorruptVexar",
	           "AscendedIIIKairo", "UnleashedKael", "AscendedIIKairo", "AscendedIIVexar", "SuperBubbo", "KidBubbo", "Vexkai", "SuperVexkai", "LordBast" } },

	{ id = "Chaos", name = "Majin Capsule", price = 9000000, unlockEarned = 5000000,
	  color = RGB(255, 120, 200), accent = RGB(170, 70, 255),
	  weights = { Rare = 10, Epic = 25, Legendary = 32, Mythic = 25, Divine = 8 },
	  pool = { "LittleChao", "CaptainGirr", "AscendedKairo", "AscendedVexar", "CorruptVexar", "AscendedIIIKairo", "UnleashedKael",
	           "AscendedIIKairo", "AscendedIIVexar", "SuperBubbo", "KidBubbo", "Vexkai", "SuperVexkai", "LordBast" } },

	{ id = "Titan", name = "Planet Vegeta Capsule", price = 20000000, unlockEarned = 12000000,
	  color = RGB(255, 150, 60), accent = RGB(255, 230, 120),
	  weights = { Epic = 15, Legendary = 30, Mythic = 32, Divine = 21, Secret = 2 },
	  pool = { "LittleChao", "CaptainGirr", "AscendedKairo", "AscendedVexar", "CorruptVexar", "AscendedIIIKairo", "UnleashedKael",
	           "AscendedIIKairo", "AscendedIIVexar", "SuperBubbo", "KidBubbo", "Vexkai", "SuperVexkai", "LordBast",
	           "PrinceVexar", "ZarkonFinal", "FlameDivineVexar", "GoldenZarkon", "WhelAttendant", "SSJ4Vegeta", "AzureVexar", "EgoVexar" } },

	{ id = "DivineKi", name = "Kami's Lookout Capsule", price = 40000000, unlockEarned = 30000000,
	  color = RGB(255, 215, 80), accent = RGB(80, 180, 255),
	  weights = { Epic = 8, Legendary = 20, Mythic = 34, Divine = 34, Secret = 4 },
	  pool = { "PrinceVexar", "ZarkonFinal", "AscendedIIIKairo", "AscendedIIVexar", "FlameDivineKairo", "FlameDivineVexar", "GoldenZarkon",
	           "LordBast", "WhelAttendant", "SSJ4Vegeta", "AzureVexar", "EgoVexar" } },

	{ id = "Nova", name = "Beerus Planet Capsule", price = 90000000, unlockEarned = 60000000,
	  color = RGB(255, 240, 150), accent = RGB(255, 90, 160),
	  weights = { Legendary = 12, Mythic = 32, Divine = 48, Secret = 8 },
	  pool = { "PrinceVexar", "ZarkonFinal", "AscendedIIIKairo", "AscendedIIVexar", "FlameDivineKairo", "FlameDivineVexar", "GoldenZarkon",
	           "LordBast", "WhelAttendant", "SSJ4Vegeta", "AzureVexar", "EgoVexar", "RivenBlade", "UnleashedKael", "VossAssassin", "ToppGuard",
	           "DyzSwift", "JanembaDivine", "JornTitan", "SilverSignKairo", "AzureCrimsonKairo", "SilverInstinctKairo" } },

	-- 2026-12 balans: son 3 kapsul əvvəl Nova-dan cəmi 3-20% çox gəlir verirdi (x4-x18 qiymətə) -> heç vaxt alınmırdı
	{ id = "Arena", name = "Tournament of Power Capsule", price = 200000000, unlockEarned = 120000000,
	  color = RGB(210, 220, 240), accent = RGB(80, 140, 255),
	  weights = { Legendary = 5, Mythic = 30, Divine = 50, Secret = 15 },
	  pool = { "RivenBlade", "UnleashedKael", "VossAssassin", "ToppGuard", "DyzSwift", "GoldenZarkon",
	           "JanembaDivine", "JornTitan", "SilverSignKairo", "AzureCrimsonKairo", "SilverInstinctKairo" } },

	{ id = "Eternal", name = "Time Chamber Capsule", price = 450000000, unlockEarned = 250000000,
	  color = RGB(120, 255, 200), accent = RGB(60, 90, 255),
	  weights = { Mythic = 25, Divine = 52, Secret = 23 },
	  pool = { "RivenBlade", "UnleashedKael", "VossAssassin", "ToppGuard", "DyzSwift", "GoldenZarkon",
	           "JanembaDivine", "JornTitan", "SilverSignKairo", "AzureCrimsonKairo", "SilverInstinctKairo",
	           "AscendedVexar", "PerfectHexis", "SuperVexkai", "Kairex", "AzureVexar", "BrakkBerserker", "AzureKairex", "AzureVexkai",
	           "BeastKael", "OzarPrime", "EgoVexar", "VoidZarkon" } },

	{ id = "Multiverse", name = "Zen-Oh Palace Capsule", price = 1000000000, unlockEarned = 500000000,
	  color = RGB(90, 60, 200), accent = RGB(200, 120, 255),
	  weights = { Mythic = 15, Divine = 50, Secret = 35 },
	  pool = { "AscendedVexar", "PerfectHexis", "SuperVexkai", "Kairex", "AzureCrimsonKairo", "JornTitan", "AzureVexar",
	           "BrakkBerserker", "AzureKairex", "AzureVexkai", "BeastKael", "OzarPrime", "EgoVexar", "VoidZarkon" } },
}
Config.CapsuleById = {}
for _, c in ipairs(Config.Capsules) do Config.CapsuleById[c.id] = c end

-- Checks drop tables total 100% and every rarity in a table has at least one
-- fighter in that capsule's pool. Returns a list of problems (empty = OK).
function Config.Validate(): { string }
	local problems = {}
	for _, c in ipairs(Config.Capsules) do
		local total = 0
		for rarity, w in pairs(c.weights) do
			total += w
			local found = false
			for _, id in ipairs(c.pool) do
				local f = Config.FighterById[id]
				if f and f.rarity == rarity then found = true break end
			end
			if not found then table.insert(problems, c.id .. ": no " .. rarity .. " fighter in pool") end
		end
		if math.abs(total - 100) > 1e-6 then
			table.insert(problems, c.id .. ": weights total " .. total .. "%")
		end
		for _, id in ipairs(c.pool) do
			if not Config.FighterById[id] then table.insert(problems, c.id .. ": unknown fighter " .. id) end
		end
	end
	local vt = 0
	for _, v in ipairs(Config.Variants) do vt += v.chance end
	if math.abs(vt - 100) > 1e-6 then table.insert(problems, "Variants total " .. vt .. "%") end
	for _, f in ipairs(Config.Fighters) do
		local r = Config.RarityById[f.rarity]
		if not r then
			table.insert(problems, f.id .. ": bad rarity")
		elseif f.income < r.incomeMin or f.income > r.incomeMax then
			table.insert(problems, f.id .. ": income " .. f.income .. " outside " .. r.id .. " range")
		end
	end
	return problems
end

---------------------------------------------------------------------------
-- GAME PASSES
-- Publish the place, create each pass in the Creator Dashboard
-- (Monetization > Passes), and paste its numeric ID into `id`.
---------------------------------------------------------------------------
Config.GamePasses = {
	{ key = "DoubleKi",   id = 0, robux = 199, name = "2x Ki",
	  desc = "Double ALL Ki your fighters earn, forever!", color = RGB(255, 210, 60) },
	{ key = "Lucky",      id = 0, robux = 249, name = "Lucky Capsules",
	  desc = "2x chance for Legendary, Mythic, Divine and Secret!", color = RGB(90, 230, 120) },
	{ key = "VIP",        id = 0, robux = 149, name = "VIP",
	  desc = "+25% Ki income and a gold VIP title.", color = RGB(255, 160, 40) },
	{ key = "BigStorage", id = 0, robux = 99,  name = "Big Storage",
	  desc = "Hold 60 more fighters in your inventory.", color = RGB(80, 170, 255) },
	-- Fast Open əvəzinə: kapsullar indi pad-da taymerlə açılır -> taymer yarıya enir (+ animasiya keçilir)
	{ key = "FastHatch",  id = 0, robux = 149, name = "Fast Hatch",
	  desc = "Capsules hatch 2x faster on your pads and skip the reveal spin.", color = RGB(190, 110, 255) },
	{ key = "OfflinePlus", id = 0, robux = 129, name = "Offline Plus",
	  desc = "Earn 20% (not 5%) while offline, for up to 12 hours.", color = RGB(120, 200, 255) },
	{ key = "DoubleBalls", id = 0, robux = 149, name = "2x Dragon Balls",
	  desc = "Every Dragon Ball you pick up counts twice.", color = RGB(255, 150, 40) },
	{ key = "AuraLuck",   id = 0, robux = 149, name = "Aura Luck",
	  desc = "2x luck on every Aura Shop roll.", color = RGB(200, 120, 255) },
	{ key = "AutoRoll",   id = 0, robux = 199, name = "Auto Roll",
	  desc = "Your base conveyor rolls new capsules by itself.", color = RGB(0, 210, 255) },
}
-- İD-ləri Creator Dashboard-da pass yaradılandan sonra bura yaz (0 = satışda deyil, "Coming soon")

-- Developer Products (təkrar alınır). GameServer ProcessReceipt verir. id = Creator Dashboard > Developer Products
-- kind: ki (minutes = cari gəlirin neçə dəqiqəsi, min = minimum), kiBoost / luckBoost (seconds), balls, shards (amount)
Config.DevProducts = {
	{ key = "KiSmall",  id = 0, robux = 25,  name = "Ki Pouch",  kind = "ki", minutes = 30,  min = 5000,
	  desc = "30 minutes of your current income", color = RGB(90, 200, 110) },
	{ key = "KiMedium", id = 0, robux = 79,  name = "Ki Chest",  kind = "ki", minutes = 120, min = 25000,
	  desc = "2 hours of your current income", color = RGB(255, 200, 60) },
	{ key = "KiLarge",  id = 0, robux = 249, name = "Ki Vault",  kind = "ki", minutes = 480, min = 100000,
	  desc = "8 hours of your current income", color = RGB(255, 140, 40) },
	{ key = "KiBoost",  id = 0, robux = 49,  name = "2x Ki (15 min)", kind = "kiBoost", seconds = 900,
	  desc = "Double Ki for 15 minutes (stacks time)", color = RGB(255, 210, 60) },
	{ key = "LuckBoost", id = 0, robux = 49, name = "2x Luck (15 min)", kind = "luckBoost", seconds = 900,
	  desc = "Double Legendary+ luck for 15 minutes", color = RGB(90, 230, 120) },
	{ key = "Balls5",   id = 0, robux = 39,  name = "5 Dragon Balls",  kind = "balls", amount = 5,
	  desc = "For rank rolls and wishes", color = RGB(255, 150, 40) },
	{ key = "Balls20",  id = 0, robux = 129, name = "20 Dragon Balls", kind = "balls", amount = 20,
	  desc = "For rank rolls and wishes", color = RGB(255, 120, 30) },
	{ key = "Shards10", id = 0, robux = 59,  name = "10 Trait Shards", kind = "shards", amount = 10,
	  desc = "Reroll fighter traits", color = RGB(180, 90, 255) },
}
Config.DevProductById = {}
for _, p in ipairs(Config.DevProducts) do
	if p.id > 0 then Config.DevProductById[p.id] = p end
end
Config.OfflinePlusRate = 0.2
Config.OfflinePlusMaxSeconds = 12 * 3600
Config.GamePassByKey = {}
for _, gp in ipairs(Config.GamePasses) do Config.GamePassByKey[gp.key] = gp end

Config.LuckyRarities = { Legendary = true, Mythic = true, Divine = true, Secret = true }
Config.IncomeScale = 0.5 -- bütün Ki/s gəlirinin ümumi çarpanı (progress yavaşlatmaq üçün; 1 = köhnə tempo)
Config.OfflineMaxSeconds = 6 * 3600 -- offline earning maksimum müddəti (6 saat)
Config.OfflineRate = 0.05 -- offline müddətdə yığılan gəlirin verilən payı (5%), pəncərədə "Take" ilə alınır
Config.BigStorageBonus = 60

function Config.GetIncomeMultiplier(owned): number
	local m = 1
	if owned then
		if owned.DoubleKi then m *= 2 end
		if owned.VIP then m *= 1.25 end
	end
	return m
end

function Config.GetMaxInventory(owned): number
	return Config.MaxInventory + ((owned and owned.BigStorage) and Config.BigStorageBonus or 0)
end

---------------------------------------------------------------------------
-- ECONOMY
---------------------------------------------------------------------------
local function variantMult(variant: string?): number
	local v = Config.VariantById[variant or "Normal"]
	return v and v.mult or 1
end
Config.VariantMult = variantMult

-- Güclü fighterlərin gəlir balansı: SoftCap-dan yuxarı baza gəlir yalnız SoftSlope qədər sayılır (yuxarı rarity-lər sıxılır)
Config.IncomeSoftCap = 150
Config.IncomeSoftSlope = 0.35

-- Ki per second for one fighter (before pass / rebirth multipliers)
function Config.GetIncome(fighterId: string, level: number, variant: string?): number
	local f = Config.FighterById[fighterId]
	if not f then return 0 end
	local base = f.income
	if base > Config.IncomeSoftCap then
		base = Config.IncomeSoftCap + (base - Config.IncomeSoftCap) * Config.IncomeSoftSlope
	end
	-- nadirliyə görə gəlir çarpanı: aşağı nadirlik daha çox Ki/s verir, yüksək nadirlik daha az
	local rarityMult = Config.RarityIncomeMult[f.rarity] or 1
	-- level başına artım da nadirliyə görə azalır (yüksək nadirlikdə level up az pul artımı verir)
	local levelGain = 0.3 * (Config.RarityLevelGainMult[f.rarity] or 1)
	return math.floor(base * rarityMult * (1 + levelGain * (level - 1)) * variantMult(variant) + 0.5)
end

-- Fighter nüsxəsinin baza gəliri (rank/Zenkai/silah/trait xaric). King Kai Evolution: evolve olunmuş nüsxə
-- gəliri köhnə formadan götürür (item.kiId) × item.kiMult; Power yeni formadan (TowerConfig.ItemPower, item.evoP)
---------------------------------------------------------------------------
-- LATENT POTENTIAL / SCALE (Normal, Large, Giant, Titanic)
---------------------------------------------------------------------------
Config.ScaleTiers = {
	{ id = "Normal",  tag = "",        min = 0.96, max = 1.08, mult = 1.0,  weight = 78.0, color = RGB(220, 225, 235) },
	{ id = "Large",   tag = "LARGE",   min = 1.22, max = 1.38, mult = 1.2,  weight = 16.0, color = RGB(110, 220, 255) },
	{ id = "Giant",   tag = "GIANT",   min = 1.52, max = 1.78, mult = 1.6,  weight = 5.0,  color = RGB(255, 185, 60) },
	{ id = "Titanic", tag = "TITANIC", min = 1.95, max = 2.35, mult = 2.5,  weight = 1.0,  color = RGB(255, 85, 125) },
}

function Config.ScaleTierOf(scale: number?)
	local s = tonumber(scale) or 1
	if s >= 1.90 then return Config.ScaleTiers[4]
	elseif s >= 1.48 then return Config.ScaleTiers[3]
	elseif s >= 1.20 then return Config.ScaleTiers[2]
	end
	return Config.ScaleTiers[1]
end

function Config.ScaleMult(scale: number?): number
	return Config.ScaleTierOf(scale).mult
end

function Config.ScaleLabel(scale: number?): string
	local s = tonumber(scale) or 1
	local t = Config.ScaleTierOf(s)
	if t.id == "Normal" then return "" end
	return string.format("%s %.2fx", t.tag, s)
end

function Config.RollScale(rng: Random, luck: number?): (number, any)
	local k = math.max(1, tonumber(luck) or 1)
	local total = 0
	local weights = {}
	for i, t in ipairs(Config.ScaleTiers) do
		local w = t.id == "Normal" and t.weight or (t.weight * k)
		weights[i] = w
		total += w
	end
	local r = rng:NextNumber() * total
	local chosen = Config.ScaleTiers[1]
	for i, w in ipairs(weights) do
		r -= w
		if r <= 0 then
			chosen = Config.ScaleTiers[i]
			break
		end
	end
	local raw = chosen.min + rng:NextNumber() * (chosen.max - chosen.min)
	local rounded = math.floor(raw * 100 + 0.5) / 100
	return rounded, chosen
end

function Config.ItemBaseIncome(item): number
	local id = item.kiId or item.id
	if not Config.FighterById[id] then id = item.id end
	return math.floor(Config.GetIncome(id, item.level or 1, item.variant or "Normal") * (tonumber(item.kiMult) or 1) * Config.ScaleMult(item.scale) + 0.5)
end

Config.RarityLevelGainMult = {
	Common = 1, Uncommon = 1, Rare = 0.9, Epic = 0.8, Legendary = 0.6,
	Mythic = 0.5, Divine = 0.4, Secret = 0.3,
}

Config.RarityIncomeMult = {
	Common = 1.5, Uncommon = 1.3, Rare = 1.15, Epic = 1, Legendary = 0.85,
	Mythic = 0.7, Divine = 0.55, Secret = 0.45,
}

function Config.GetUpgradeCost(fighterId: string, level: number, variant: string?): number
	local f = Config.FighterById[fighterId]
	if not f then return math.huge end
	-- Qiymət fighterin REAL baza gəlirindən (soft cap + rarity çarpanı, GetIncome ilə eyni) hesablanır.
	-- Əvvəl xam f.income × 30 × level^1.65 idi: Secret fighterin level-up-ı gəlirinə görə ~9x baha idi.
	local base = f.income
	if base > Config.IncomeSoftCap then
		base = Config.IncomeSoftCap + (base - Config.IncomeSoftCap) * Config.IncomeSoftSlope
	end
	base *= Config.RarityIncomeMult[f.rarity] or 1
	-- Lv30-a qədər sürətli; sonra hər level əlavə x1.08 (Lv59-da ~x9): son levellər uzun grind
	local late = level > 30 and 1.08 ^ (level - 30) or 1
	return math.floor(base * variantMult(variant) * 20 * (level ^ 1.6) * late)
end

function Config.GetSellValue(fighterId: string, level: number, variant: string?): number
	local f = Config.FighterById[fighterId]
	if not f then return 0 end
	return math.floor(f.income * variantMult(variant) * 8 * level)
end

-- Rebirths = Zenkai Boost sayı (ZenkaiConfig). Hər boost +10% Ki; əsas multiplier-lər Skill Tree-dədir.
function Config.GetRebirthMultiplier(rebirths: number?): number
	return 1 + 0.1 * (rebirths or 0)
end

function Config.DisplayName(fighterId: string, variant: string?): string
	local f = Config.FighterById[fighterId]
	if not f then return "?" end
	if variant and variant ~= "Normal" then return variant .. " " .. f.name end
	return f.name
end

function Config.FormatNumber(n: number): string
	local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }
	local i = 1
	while n >= 1000 and i < #suffixes do
		n = n / 1000
		i += 1
	end
	if i == 1 then return tostring(math.floor(n)) end
	local s = string.format("%.2f", n)
	s = s:gsub("0+$", ""):gsub("%.$", "")
	return s .. suffixes[i]
end

-- Ki SƏVİYYƏLƏRİ: oyunçu kiçik rəqəmlərdən başlayır, ümumi qazancı (TotalEarned) artdıqca ekrandakı bütün Ki rəqəmləri
-- (pul, gəlir, qiymət, mükafat) birlikdə böyüyür. Yalnız GÖRÜNTÜDÜR: yaddaş, qiymət və gəlir hesabı dəyişmir, balans eynidir.
-- earned = səviyyənin başladığı həqiqi TotalEarned (kapsul açılışları ilə eyni), mult = ekrandakı vurğu. Yalnız ilk sətir qalsa, köhnə görünüş qayıdır.
Config.KiTiers = {
	{ earned = 0, mult = 1 },
	{ earned = 10000, mult = 10 },
	{ earned = 100000, mult = 100 },
	{ earned = 750000, mult = 1000 },
	{ earned = 5000000, mult = 10000 },
	{ earned = 30000000, mult = 100000 },
	{ earned = 250000000, mult = 1000000 },
}
-- (səviyyə nömrəsi, vurğu)
function Config.KiTier(totalEarned: number?): (number, number)
	local total = totalEarned or 0
	local level = 1
	for i, t in ipairs(Config.KiTiers) do
		if total >= t.earned then level = i end
	end
	return level, Config.KiTiers[level].mult
end
-- Oyunçunun vurğusu: GameServer Player atributuna yazır (KiTierMult). Klientdə who verilməsə, öz oyunçumuzdur.
function Config.KiMult(who: any): number
	local p = who or game:GetService("Players").LocalPlayer
	return p and tonumber(p:GetAttribute("KiTierMult")) or 1
end
-- Bütün Ki rəqəmləri FormatKi ilə yazılmalıdır (serverdə who = rəqəmi görən oyunçu); Power / XP / Zeni / say üçün FormatNumber qalır.
function Config.FormatKi(n: number, who: any?): string
	return Config.FormatNumber(n * Config.KiMult(who))
end
-- Kilidli əşyanın qiyməti: açılacağı səviyyənin rəqəmi ilə (oyunçu ora çatanda qiymət dəyişmir)
function Config.FormatKiAt(n: number, unlockEarned: number, who: any?): string
	local _, mult = Config.KiTier(unlockEarned)
	return Config.FormatNumber(n * math.max(mult, Config.KiMult(who)))
end
-- Ümumi qazanc: hər hissə qazanıldığı səviyyənin rəqəmi ilə toplanır (sıçrayış yoxdur, liderlər lövhəsinin sırası dəyişmir)
function Config.KiTotal(totalEarned: number): number
	local sum = 0
	for i, t in ipairs(Config.KiTiers) do
		if totalEarned <= t.earned then break end
		local nextTier = Config.KiTiers[i + 1]
		local top = nextTier and math.min(totalEarned, nextTier.earned) or totalEarned
		sum += (top - t.earned) * t.mult
	end
	return sum
end
function Config.FormatKiTotal(totalEarned: number): string
	return Config.FormatNumber(Config.KiTotal(totalEarned))
end

return Config
