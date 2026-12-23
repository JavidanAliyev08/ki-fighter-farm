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
-- Multi-Mutation Stacking: hər fighter 3 fərqli kateqoriyadan (slot: "weather", "lunar", "divine")
-- eyni anda 1 mutasiya daşıya bilər (cəmi 3 qat üst-üstə vurulur!).
C.Mutations = {
	{ id = "Charged",   name = "Charged",       icon = "⚡", slot = "weather", mult = 1.5,  color = RGB(140, 170, 255), event = "KiStorm",      chance = 0.018 },
	{ id = "Namekian",  name = "Namekian",      icon = "🌿", slot = "weather", mult = 1.75, color = RGB(110, 230, 120), event = "NamekSun",     chance = 0.018 },
	{ id = "Starborn",  name = "Starborn",      icon = "☄", slot = "weather", mult = 2.5,  color = RGB(255, 140, 60),  event = "MeteorShower", chance = 0.025 },
	{ id = "Overdrive", name = "Full Power",    icon = "🔥", slot = "lunar",   mult = 1.8,  color = RGB(255, 120, 90),  event = "FullMoon",     chance = 0.024, nonSaiyan = true },
	{ id = "GreatApe",  name = "Great Ape",     icon = "🦍", slot = "lunar",   mult = 2.0,  color = RGB(200, 110, 60),  event = "FullMoon",     chance = 0.032, saiyan = true },
	{ id = "GoldenApe", name = "Golden Oozaru", icon = "👑", slot = "lunar",   mult = 3.2,  color = RGB(255, 215, 55),  event = "FullMoon",     chance = 0.016, saiyan = true, needsWeather = true },
	{ id = "GodKi",     name = "God Ki",        icon = "💠", slot = "divine",  mult = 2.4,  color = RGB(95, 230, 255),  rodOnly = true,         chance = 0.016 },
	{ id = "Eternal",   name = "Eternal",       icon = "🐉", slot = "divine",  mult = 3.0,  color = RGB(80, 255, 170),  porunga = true },
}
C.RollEvery = 10
C.MutById = {}
C.MutByEvent = {}
C.MutsByEvent = {}
for i, m in ipairs(C.Mutations) do
	m.order = i
	C.MutById[m.id] = m
	if m.event then
		C.MutByEvent[m.event] = m
		C.MutsByEvent[m.event] = C.MutsByEvent[m.event] or {}
		table.insert(C.MutsByEvent[m.event], m)
	end
end

function C.ParseMuts(arg: any): { string }
	local raw = arg
	if type(arg) == "table" and (arg.id ~= nil or arg.mut ~= nil or arg.muts ~= nil) then
		raw = type(arg.muts) == "table" and arg.muts or arg.mut
	end
	local bySlot = {}
	if type(raw) == "string" and raw ~= "" then
		for token in string.gmatch(raw, "[^,%s]+") do
			local m = C.MutById[token]
			if m then
				local s = m.slot or "weather"
				if not bySlot[s] or m.mult > bySlot[s].mult then bySlot[s] = m end
			end
		end
	elseif type(raw) == "table" then
		for _, token in ipairs(raw) do
			local m = C.MutById[tostring(token)]
			if m then
				local s = m.slot or "weather"
				if not bySlot[s] or m.mult > bySlot[s].mult then bySlot[s] = m end
			end
		end
	end
	local list = {}
	for _, m in pairs(bySlot) do table.insert(list, m) end
	table.sort(list, function(a, b) return a.order < b.order end)
	local out = {}
	for _, m in ipairs(list) do table.insert(out, m.id) end
	return out
end

function C.HasMut(arg: any, mutId: string): boolean
	for _, id in ipairs(C.ParseMuts(arg)) do
		if id == mutId then return true end
	end
	return false
end

function C.HasSlotMut(arg: any, slotName: string): any?
	for _, id in ipairs(C.ParseMuts(arg)) do
		local m = C.MutById[id]
		if m and (m.slot or "weather") == slotName then return m end
	end
	return nil
end

function C.MutMult(arg: any): number
	local mult = 1
	for _, id in ipairs(C.ParseMuts(arg)) do
		local m = C.MutById[id]
		if m then mult *= m.mult end
	end
	return mult
end

function C.MutTag(arg: any): (string, Color3?)
	local ids = C.ParseMuts(arg)
	if #ids == 0 then return "", nil end
	if #ids == 1 then
		local m = C.MutById[ids[1]]
		return m.icon .. " " .. m.name, m.color
	end
	local icons, best = {}, nil
	for _, id in ipairs(ids) do
		local m = C.MutById[id]
		if m then
			table.insert(icons, m.icon)
			if not best or m.mult > best.mult then best = m end
		end
	end
	return table.concat(icons, "") .. string.format(" x%.2g", C.MutMult(ids)), best and best.color or nil
end

function C.ApplyMut(item: any, mutId: string): boolean
	local m = C.MutById[mutId]
	if not m or type(item) ~= "table" then return false end
	local cur = C.HasSlotMut(item, m.slot or "weather")
	if cur and cur.mult >= m.mult then return false end
	local nextList = {}
	for _, id in ipairs(C.ParseMuts(item)) do
		local old = C.MutById[id]
		if old and (old.slot or "weather") ~= (m.slot or "weather") then
			table.insert(nextList, id)
		end
	end
	table.insert(nextList, m.id)
	item.muts = C.ParseMuts(nextList)
	item.mut = #item.muts > 0 and table.concat(item.muts, ",") or nil
	return true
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

-- Playtime gifts (GÜNDƏLIK, dəqiqə) ------------------------------------------------
-- Gün ərzində oynanan dəqiqələr data.Life.PT-də saxlanır (çıxıb-girəndə itmir), 00:00 UTC-də sıfırlanır.
-- reward kind: ki (minutes = Ki/s × 60 × minutes, min, mult?), potion (id, n), dballs (n), namek (n), senzu (n), shards (n),
--              capsule (n: oyunçunun açdığı ən yaxşı kapsul), mystery (n: C.Mystery), fighter (id, variant)
C.Playtime = {
	{ min = 3,   reward = { kind = "ki", minutes = 3, min = 500 } },
	{ min = 8,   reward = { kind = "potion", id = "KiDrink", n = 1 } },
	{ min = 15,  reward = { kind = "senzu", n = 2 } },
	{ min = 25,  reward = { kind = "potion", id = "DivineWater", n = 1 } },
	{ min = 35,  reward = { kind = "shards", n = 5 } },
	{ min = 45,  reward = { kind = "namek", n = 1 } },
	{ min = 60,  reward = { kind = "mystery", n = 1 }, big = true },
	{ min = 80,  reward = { kind = "potion", id = "SacredWater", n = 2 } },
	{ min = 100, reward = { kind = "capsule", n = 2 } },
}

-- ❓ Sirli Kapsul: hər biri bir dəfə roll edir (chance cəmi 100). secret = təsadüfi Secret fighter (Normal)
C.Mystery = {
	{ chance = 1.5, secret = true, text = "JACKPOT! Secret fighter" },
	{ chance = 13.5, rewards = { { kind = "capsule", n = 3 } } },
	{ chance = 35, rewards = { { kind = "capsule", n = 2 }, { kind = "potion", id = "DivineWater", n = 1 } } },
	{ chance = 50, rewards = { { kind = "capsule", n = 1 }, { kind = "potion", id = "KiDrink", n = 1 }, { kind = "dballs", n = 3 } } },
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
		local v = math.max(r.min or 0, (income or 0) * 60 * (r.minutes or 0)) * (r.mult or 1)
		return "💰 " .. (income and string.format("%.0f", v) or (r.minutes .. " min")) .. " Ki"
	elseif r.kind == "potion" then
		local p = C.PotionById[r.id]
		return (p and p.icon or "🧪") .. " " .. (r.n or 1) .. "x " .. (p and p.name or r.id)
	elseif r.kind == "dballs" then return "🟠 " .. r.n .. " Dragon Ball"
	elseif r.kind == "namek" then return "🟢 " .. r.n .. " Namek Ball"
	elseif r.kind == "senzu" then return "🌱 " .. r.n .. " Senzu"
	elseif r.kind == "shards" then return "🔮 " .. r.n .. " Trait Shards"
	elseif r.kind == "capsule" then return "🎁 " .. r.n .. (r.n == 1 and " Best Capsule" or " Best Capsules")
	elseif r.kind == "mystery" then return "❓ " .. r.n .. (r.n == 1 and " Mystery Capsule" or " Mystery Capsules")
	elseif r.kind == "fighter" then
		local ok, Config = pcall(require, script.Parent:WaitForChild("GameConfig"))
		local f = ok and Config.FighterById[r.id]
		local v = (r.variant and r.variant ~= "Normal") and (r.variant .. " ") or ""
		return "⭐ " .. v .. (f and f.name or tostring(r.id))
	end
	return "?"
end

return C
