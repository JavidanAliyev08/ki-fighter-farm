-- ModuleScript: ReplicatedStorage/Shared/FarmLifeConfig
-- Farm-life sistemləri (server: ServerScriptService/Modules/FarmLife, client: FarmLifeUI / MutationFX):
--   Mutations   - sky event zamanı pad-dakı fighterlər mutasiya alır (item.mut), Ki/s çarpanı
--   Potions     - müvəqqəti boostlar (data.Potions say, data.Boosts[id] = bitmə os.time)
--   Playtime    - sessiya ərzində Capsule Corp hədiyyələri
--   Bond        - serverdə dost başına Ki bonusu
--   Missions    - Master Roshi gündəlik / həftəlik tapşırıqlar (stat snapshot)
--   Achievements- Saga nailiyyətləri (bir dəfəlik mükafat)
--   Porunga     - 7 Namek Dragon Ball -> 3 dilək
local RGB = Color3.fromRGB
local C = {}

-- Mutations -------------------------------------------------------------------
-- event = SkyEventConfig id (bu event aktiv olanda pad-dakı fighterlər roll edir), chance = hər RollEvery saniyədə şans
-- saiyan = yalnız ExtrasConfig.SaiyanZenkai.ids. porunga = yalnız Porunga diləyi ilə.
C.Mutations = {
	{ id = "Charged",  name = "Charged",  icon = "⚡", mult = 1.5,  color = RGB(140, 170, 255), event = "KiStorm",      chance = 0.015 },
	{ id = "Namekian", name = "Namekian", icon = "🌿", mult = 1.75, color = RGB(110, 230, 120), event = "NamekSun",     chance = 0.015 },
	{ id = "GreatApe", name = "Great Ape", icon = "🦍", mult = 2,   color = RGB(200, 110, 60),  event = "FullMoon",     chance = 0.03, saiyan = true },
	{ id = "Starborn", name = "Starborn", icon = "☄", mult = 2.5,  color = RGB(255, 140, 60),  event = "MeteorShower", chance = 0.025 },
	{ id = "Eternal",  name = "Eternal",  icon = "🐉", mult = 3,    color = RGB(80, 255, 170),  porunga = true },
}
C.RollEvery = 10
C.MutById = {}
C.MutByEvent = {}
for i, m in ipairs(C.Mutations) do
	m.order = i
	C.MutById[m.id] = m
	if m.event then C.MutByEvent[m.event] = m end
end
function C.MutMult(id: string?): number
	local m = id and C.MutById[id]
	return m and m.mult or 1
end

-- Potions -----------------------------------------------------------------------
-- stat: "ki" (Ki/s), "luck" (kapsul Legendary+ luck), "zenkai" (Zenkai XP), "variantLuck" (Shiny+ şansı)
C.Potions = {
	{ id = "KiDrink",     name = "Capsule Corp Drink", icon = "🥤", stat = "ki",          mult = 2, secs = 900, color = RGB(255, 210, 70),
	  desc = "x2 Ki for 15 min. Bulma's own recipe." },
	{ id = "DivineWater", name = "Ultra Divine Water", icon = "💧", stat = "luck",        mult = 2, secs = 900, color = RGB(120, 220, 255),
	  desc = "x2 capsule luck for 15 min. Korin's secret water." },
	{ id = "SacredWater", name = "Sacred Water",       icon = "🏺", stat = "zenkai",      mult = 2, secs = 900, color = RGB(255, 140, 80),
	  desc = "x2 Zenkai XP for 15 min. Earned at the top of Korin Tower." },
	{ id = "NamekWater",  name = "Namekian Water",     icon = "🫧", stat = "variantLuck", mult = 2, secs = 900, color = RGB(110, 230, 120),
	  desc = "x2 Shiny+ variant chance for 15 min." },
}
C.PotionById = {}
for _, p in ipairs(C.Potions) do C.PotionById[p.id] = p end
C.PotionMaxSecs = 2 * 3600 -- eyni iksiri yığanda maksimum qalan vaxt

-- Playtime gifts (sessiya, dəqiqə) ------------------------------------------------
-- reward kind: ki (minutes = Ki/s × 60 × minutes, min), potion (id, n), dballs (n), namek (n), senzu (n), shards (n)
C.Playtime = {
	{ min = 3,  reward = { kind = "ki", minutes = 3, min = 500 } },
	{ min = 8,  reward = { kind = "potion", id = "KiDrink", n = 1 } },
	{ min = 15, reward = { kind = "senzu", n = 2 } },
	{ min = 25, reward = { kind = "potion", id = "DivineWater", n = 1 } },
	{ min = 35, reward = { kind = "shards", n = 5 } },
	{ min = 45, reward = { kind = "namek", n = 1 } },
	{ min = 60, reward = { kind = "ki", minutes = 20, min = 5000 } },
	{ min = 80, reward = { kind = "potion", id = "SacredWater", n = 2 } },
	{ min = 100, reward = { kind = "namek", n = 2 } },
}

-- Z Fighters Bond: serverdə hər dost üçün +per Ki, max
C.Bond = { per = 0.1, max = 4 }

-- Master Roshi missions ---------------------------------------------------------------
-- stat: data-dan oxunan sayğac (FarmLife.Stat). goalKi = true: goal = Ki/s × 60 × goal (reset anında yazılır)
C.MissionPool = {
	{ id = "Hatch",   stat = "hatch",   text = "Hatch %d capsules",            daily = 15, weekly = 120 },
	{ id = "Tower",   stat = "tower",   text = "Win %d Infinity Tower fights", daily = 8,  weekly = 60 },
	{ id = "Earn",    stat = "earned",  text = "Earn %s Ki",                   daily = 30, weekly = 300, goalKi = true },
	{ id = "Aura",    stat = "aura",    text = "Roll %d auras",                daily = 5,  weekly = 40 },
	{ id = "Trait",   stat = "trait",   text = "Reroll %d traits",             daily = 3,  weekly = 25 },
	{ id = "Play",    stat = "play",    text = "Train for %d minutes",         daily = 30, weekly = 300 },
	{ id = "Mutate",  stat = "mutate",  text = "Get %d mutations",             daily = 2,  weekly = 12 },
	{ id = "Potion",  stat = "potion",  text = "Drink %d potions",             daily = 2,  weekly = 12 },
}
C.MissionById = {}
for _, m in ipairs(C.MissionPool) do C.MissionById[m.id] = m end
C.MissionsPer = 3
C.DailyReward = {
	{ kind = "ki", minutes = 10, min = 2000 },
	{ kind = "potion", id = "KiDrink", n = 1 },
}
C.DailyAllReward = { { kind = "potion", id = "NamekWater", n = 1 }, { kind = "shards", n = 3 } } -- 3-ü də bitəndə
C.WeeklyReward = {
	{ kind = "ki", minutes = 60, min = 20000 },
	{ kind = "namek", n = 1 },
	{ kind = "shards", n = 10 },
}
C.WeeklyAllReward = { { kind = "namek", n = 2 }, { kind = "potion", id = "DivineWater", n = 2 } }

-- gün / həftə nömrəsi (UTC; həftə bazar ertəsi başlayır)
function C.DayNum(t: number): number return math.floor(t / 86400) end
function C.WeekNum(t: number): number return math.floor((t + 3 * 86400) / 604800) end
function C.DayEnds(t: number): number return (C.DayNum(t) + 1) * 86400 end
function C.WeekEnds(t: number): number return (C.WeekNum(t) + 1) * 604800 - 3 * 86400 end

-- deterministic seçim: hamı eyni tapşırıqları görür
function C.Pick(seed: number, n: number): { string }
	local rng = Random.new(seed)
	local ids = {}
	for _, m in ipairs(C.MissionPool) do table.insert(ids, m.id) end
	local out = {}
	for _ = 1, n do
		table.insert(out, table.remove(ids, rng:NextInteger(1, #ids)))
	end
	return out
end

-- Achievements (Sagas) ------------------------------------------------------------------
-- stat + goal (FarmLife.Stat ilə yoxlanır), badge = BadgeService id (0 = yox)
C.Achievements = {
	{ id = "Index10",   name = "Scouting Report",   icon = "📖", stat = "discovered", goal = 10,   reward = { { kind = "potion", id = "KiDrink", n = 2 } } },
	{ id = "Index30",   name = "Encyclopedia Z",    icon = "📚", stat = "discovered", goal = 30,   reward = { { kind = "namek", n = 1 }, { kind = "shards", n = 10 } } },
	{ id = "Index60",   name = "Bulma's Database",  icon = "💾", stat = "discovered", goal = 60,   reward = { { kind = "namek", n = 3 }, { kind = "potion", id = "DivineWater", n = 3 } } },
	{ id = "Tower25",   name = "Korin's Climb",     icon = "🗼", stat = "towerBest",  goal = 25,   reward = { { kind = "potion", id = "SacredWater", n = 2 } } },
	{ id = "Tower100",  name = "Budokai Champion",  icon = "🏆", stat = "towerBest",  goal = 100,  reward = { { kind = "namek", n = 2 }, { kind = "shards", n = 25 } } },
	{ id = "Tower200",  name = "Strongest Under the Heavens", icon = "👑", stat = "towerBest", goal = 200, reward = { { kind = "namek", n = 4 }, { kind = "shards", n = 60 } } },
	{ id = "Boost1",    name = "First Zenkai",      icon = "🔥", stat = "boosts",     goal = 1,    reward = { { kind = "potion", id = "KiDrink", n = 3 } } },
	{ id = "Boost10",   name = "Saiyan Comeback",   icon = "💥", stat = "boosts",     goal = 10,   reward = { { kind = "namek", n = 2 }, { kind = "potion", id = "NamekWater", n = 3 } } },
	{ id = "Earn1M",    name = "Capsule Corp Intern", icon = "💰", stat = "total",    goal = 1e6,  reward = { { kind = "senzu", n = 3 } } },
	{ id = "Earn1B",    name = "Capsule Corp Partner", icon = "🏦", stat = "total",   goal = 1e9,  reward = { { kind = "namek", n = 1 }, { kind = "potion", id = "KiDrink", n = 3 } } },
	{ id = "Earn1T",    name = "Richer Than Mr. Satan", icon = "🥊", stat = "total",  goal = 1e12, reward = { { kind = "namek", n = 3 }, { kind = "shards", n = 40 } } },
	{ id = "Mutate1",   name = "Something Changed", icon = "🧬", stat = "mutateAll",  goal = 1,    reward = { { kind = "potion", id = "NamekWater", n = 1 } } },
	{ id = "Mutate25",  name = "Mad Scientist",     icon = "🧪", stat = "mutateAll",  goal = 25,   reward = { { kind = "namek", n = 2 } } },
	{ id = "GreatApe",  name = "Look at the Moon",  icon = "🦍", stat = "ownMut:GreatApe", goal = 1, reward = { { kind = "potion", id = "SacredWater", n = 2 } } },
	{ id = "Cosmic",    name = "Cosmic Being",      icon = "🌌", stat = "ownVariant:Cosmic", goal = 1, reward = { { kind = "namek", n = 2 } } },
	{ id = "Porunga",   name = "Takkaraputo!",      icon = "🐉", stat = "porunga",    goal = 1,    reward = { { kind = "potion", id = "DivineWater", n = 2 } } },
	{ id = "Fusion",    name = "FU-SION-HA!",       icon = "🤝", stat = "fusions",    goal = 1,    reward = { { kind = "shards", n = 15 } } },
}
for _, a in ipairs(C.Achievements) do a.badge = a.badge or 0 end
C.AchById = {}
for _, a in ipairs(C.Achievements) do C.AchById[a.id] = a end

-- Porunga ---------------------------------------------------------------------------------
C.Porunga = {
	need = 7,         -- Namek Dragon Ball
	wishes = 3,       -- bir çağırışda dilək sayı (fərqli olmalı)
	cooldown = 3 * 3600,
	Wishes = {
		{ id = "Eternal",  name = "Eternal Power",   icon = "🐉", desc = "Your best fighter on the farm becomes ETERNAL (x3 Ki mutation)." },
		{ id = "VariantUp", name = "Shining Body",   icon = "✨", desc = "Your best non-Cosmic fighter on the farm goes up one variant." },
		{ id = "Potions",  name = "Healing Waters",  icon = "🧪", desc = "2 of every potion." },
		{ id = "Riches",   name = "Namekian Riches", icon = "💰", desc = "90 minutes of your current Ki income." },
		{ id = "Shards",   name = "Ancient Shards",  icon = "🔮", desc = "30 Trait Shards." },
		{ id = "Senzu",    name = "Senzu Harvest",   icon = "🌱", desc = "+5 Senzu Beans." },
	},
}
C.WishById = {}
for _, w in ipairs(C.Porunga.Wishes) do C.WishById[w.id] = w end

-- mükafat mətni (UI)
function C.RewardText(r, income: number?): string
	if r.kind == "ki" then
		local v = math.max(r.min or 0, (income or 0) * 60 * (r.minutes or 0))
		return "💰 " .. (income and string.format("%.0f", v) or (r.minutes .. " min")) .. " Ki"
	elseif r.kind == "potion" then
		local p = C.PotionById[r.id]
		return (p and p.icon or "🧪") .. " " .. (r.n or 1) .. "x " .. (p and p.name or r.id)
	elseif r.kind == "dballs" then return "🟠 " .. r.n .. " Dragon Ball"
	elseif r.kind == "namek" then return "🟢 " .. r.n .. " Namek Ball"
	elseif r.kind == "senzu" then return "🌱 " .. r.n .. " Senzu"
	elseif r.kind == "shards" then return "🔮 " .. r.n .. " Trait Shards"
	end
	return "?"
end

return C
