-- ModuleScript: ReplicatedStorage/Shared/CapsuleRoster
-- 65 döyüşçü, 8 nadirlik, 6 kapsul. Hər kapsulun pool-u öz weights-indəki nadirliklərə düşən döyüşçülərdən ibarətdir.
local CapsuleRoster = {}

CapsuleRoster.Rarities = {
	{ id = "Common",    order = 1, color = Color3.fromRGB(200, 200, 200) },
	{ id = "Uncommon",  order = 2, color = Color3.fromRGB(90, 220, 90) },
	{ id = "Rare",      order = 3, color = Color3.fromRGB(70, 150, 255) },
	{ id = "Epic",      order = 4, color = Color3.fromRGB(170, 90, 255) },
	{ id = "Legendary", order = 5, color = Color3.fromRGB(255, 170, 40) },
	{ id = "Mythic",    order = 6, color = Color3.fromRGB(255, 70, 90) },
	{ id = "Divine",    order = 7, color = Color3.fromRGB(90, 230, 255) },
	{ id = "Secret",    order = 8, color = Color3.fromRGB(255, 120, 220), rainbow = true },
}

CapsuleRoster.Fighters = {
	-- Common (12)
	{ id = "launch", name = "Launch", rarity = "Common" },
	{ id = "mr_satan", name = "Mr. Satan (Hercule)", rarity = "Common" },
	{ id = "oolong", name = "Oolong", rarity = "Common" },
	{ id = "puar", name = "Puar", rarity = "Common" },
	{ id = "emperor_pilaf", name = "Emperor Pilaf", rarity = "Common" },
	{ id = "chi_chi", name = "Chi-Chi", rarity = "Common" },
	{ id = "videl", name = "Videl", rarity = "Common" },
	{ id = "yajirobe", name = "Yajirobe", rarity = "Common" },
	{ id = "master_roshi_base", name = "Master Roshi (Base)", rarity = "Common" },
	{ id = "chiaotzu", name = "Chiaotzu", rarity = "Common" },
	{ id = "saibaman", name = "Saibaman", rarity = "Common" },
	{ id = "guldo", name = "Guldo", rarity = "Common" },
	-- Uncommon (11)
	{ id = "yamcha", name = "Yamcha", rarity = "Uncommon" },
	{ id = "krillin", name = "Krillin", rarity = "Uncommon" },
	{ id = "tien_shinhan", name = "Tien Shinhan", rarity = "Uncommon" },
	{ id = "raditz", name = "Raditz", rarity = "Uncommon" },
	{ id = "nappa", name = "Nappa", rarity = "Uncommon" },
	{ id = "cui", name = "Cui", rarity = "Uncommon" },
	{ id = "dodoria", name = "Dodoria", rarity = "Uncommon" },
	{ id = "zarbon", name = "Zarbon", rarity = "Uncommon" },
	{ id = "recoome", name = "Recoome", rarity = "Uncommon" },
	{ id = "burter", name = "Burter", rarity = "Uncommon" },
	{ id = "jeice", name = "Jeice", rarity = "Uncommon" },
	-- Rare (10)
	{ id = "captain_ginyu", name = "Captain Ginyu", rarity = "Rare" },
	{ id = "nail", name = "Nail", rarity = "Rare" },
	{ id = "bardock", name = "Bardock", rarity = "Rare" },
	{ id = "goku_base", name = "Goku (Base / Kaioken)", rarity = "Rare" },
	{ id = "vegeta_saiyan_saga", name = "Vegeta (Saiyan Saga)", rarity = "Rare" },
	{ id = "piccolo_base", name = "Piccolo (Base)", rarity = "Rare" },
	{ id = "future_trunks_base", name = "Future Trunks (Base)", rarity = "Rare" },
	{ id = "android_19", name = "Android 19", rarity = "Rare" },
	{ id = "android_20", name = "Android 20 (Dr. Gero)", rarity = "Rare" },
	{ id = "goten_kid_trunks", name = "Goten & Kid Trunks", rarity = "Rare" },
	-- Epic (10)
	{ id = "android_18", name = "Android 18", rarity = "Epic" },
	{ id = "android_17", name = "Android 17", rarity = "Epic" },
	{ id = "android_16", name = "Android 16", rarity = "Epic" },
	{ id = "frieza_final_form", name = "Frieza (Final Form)", rarity = "Epic" },
	{ id = "ssj_goku_namek", name = "Super Saiyan Goku (Namek)", rarity = "Epic" },
	{ id = "super_vegeta", name = "Super Vegeta", rarity = "Epic" },
	{ id = "gotenks_ssj3", name = "Gotenks (SSJ3)", rarity = "Epic" },
	{ id = "perfect_cell", name = "Perfect Cell", rarity = "Epic" },
	{ id = "ssj2_gohan_teen", name = "Super Saiyan 2 Gohan (Teen)", rarity = "Epic" },
	{ id = "majin_vegeta", name = "Majin Vegeta", rarity = "Epic" },
	-- Legendary (9)
	{ id = "ssj3_goku", name = "Super Saiyan 3 Goku", rarity = "Legendary" },
	{ id = "ultimate_gohan_buu", name = "Ultimate Gohan (Buu Saga)", rarity = "Legendary" },
	{ id = "super_buu", name = "Super Buu (Buuhan)", rarity = "Legendary" },
	{ id = "kid_buu", name = "Kid Buu", rarity = "Legendary" },
	{ id = "dabura", name = "Dabura", rarity = "Legendary" },
	{ id = "ssg_goku", name = "Super Saiyan God Goku", rarity = "Legendary" },
	{ id = "golden_frieza", name = "Golden Frieza", rarity = "Legendary" },
	{ id = "hit", name = "Hit", rarity = "Legendary" },
	-- Mythic (6)
	{ id = "fused_zamasu", name = "Fused Zamasu", rarity = "Mythic" },
	{ id = "toppo_god_mode", name = "Toppo (God of Destruction Mode)", rarity = "Mythic" },
	{ id = "kefla_ssj2", name = "Kefla (SSJ2)", rarity = "Mythic" },
	{ id = "ssb_vegito", name = "Super Saiyan Blue Vegito", rarity = "Mythic" },
	{ id = "broly_full_power", name = "Broly (Full Power Super Saiyan)", rarity = "Mythic" },
	{ id = "jiren_full_power", name = "Jiren (Full Power)", rarity = "Mythic" },
	-- Divine (4)
	{ id = "orange_piccolo", name = "Orange Piccolo", rarity = "Divine" },
	{ id = "beast_gohan", name = "Beast Gohan", rarity = "Divine" },
	{ id = "ultra_ego_vegeta", name = "Ultra Ego Vegeta", rarity = "Divine" },
	{ id = "mastered_ui_goku", name = "Mastered Ultra Instinct Goku", rarity = "Divine" },
	-- Secret (3)
	{ id = "ssb_gogeta", name = "Super Saiyan Blue Gogeta", rarity = "Secret" },
	{ id = "black_frieza", name = "Black Frieza", rarity = "Secret" },
	{ id = "beerus_grand_zeno", name = "Beerus / Grand Zeno", rarity = "Secret" },
}

-- weights: nadirlik -> faiz (cəm 100). price / unlockKi: screenshot-dan.
-- Arena və Multiverse-in qiyməti screenshot-da görünmür -> nil, sonra doldurun.
CapsuleRoster.Capsules = {
	{ id = "Emerald", name = "Emerald Capsule", price = 15000, unlockKi = 15000,
		weights = { Common = 20, Uncommon = 25, Rare = 30, Epic = 17, Legendary = 7, Mythic = 1 } },
	{ id = "Circuit", name = "Circuit Capsule", price = 60000, unlockKi = 120000,
		weights = { Common = 10, Uncommon = 15, Rare = 25, Epic = 30, Legendary = 15, Mythic = 5 } },
	{ id = "Chaos", name = "Chaos Capsule", price = 300000, unlockKi = 800000,
		weights = { Uncommon = 5, Rare = 15, Epic = 25, Legendary = 30, Mythic = 20, Divine = 5 } },
	{ id = "DivineKi", name = "Divine Ki Capsule", price = 1500000, unlockKi = 5000000,
		weights = { Rare = 5, Epic = 15, Legendary = 25, Mythic = 30, Divine = 20, Secret = 5 } },
	{ id = "Arena", name = "Arena Capsule", price = nil, unlockKi = nil,
		weights = { Epic = 10, Legendary = 20, Mythic = 30, Divine = 25, Secret = 15 } },
	{ id = "Multiverse", name = "Multiverse Capsule", price = nil, unlockKi = nil,
		weights = { Epic = 5, Legendary = 10, Mythic = 20, Divine = 30, Secret = 35 } },
}

-- Lookup-lar (GameServer / ClientUI ilə eyni açarlar)
CapsuleRoster.RarityById = {}
for _, r in ipairs(CapsuleRoster.Rarities) do
	CapsuleRoster.RarityById[r.id] = r
end

CapsuleRoster.FighterById = {}
for _, f in ipairs(CapsuleRoster.Fighters) do
	CapsuleRoster.FighterById[f.id] = f
end

CapsuleRoster.CapsuleById = {}
for _, cube in ipairs(CapsuleRoster.Capsules) do
	-- pool: weights-də olan nadirliklərə düşən bütün döyüşçülərin id-ləri
	cube.pool = {}
	for _, f in ipairs(CapsuleRoster.Fighters) do
		if cube.weights[f.rarity] then
			table.insert(cube.pool, f.id)
		end
	end
	CapsuleRoster.CapsuleById[cube.id] = cube
end

return CapsuleRoster
