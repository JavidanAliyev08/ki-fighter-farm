-- src-managed: Fighter rankları (Rankings stendində reroll olunur). Server və client hər ikisi oxuyur.
-- Hər fighter nüsxəsinin öz rankı var (Inventory[uid].rank), yeni fighter "E" ilə başlayır.
-- Reroll köhnə rankı tamamilə əvəz edir. Gəlir = GetIncome(...) * Mult(rank).
local RankConfig = {}

local RGB = Color3.fromRGB

-- aşağıdan yuxarıya; chance cəmi 100 olmalıdır
RankConfig.Ranks = {
	{ id = "E",  form = "Earthling",               mult = 1,    chance = 37.758, color = RGB(170, 170, 185) },
	{ id = "D",  form = "Saiyan",                  mult = 1.1,  chance = 25.5,   color = RGB(90, 220, 110) },
	{ id = "C",  form = "Super Saiyan",            mult = 1.25, chance = 17.5,   color = RGB(255, 220, 60) },
	{ id = "B",  form = "Super Saiyan 3",          mult = 1.5,  chance = 10.5,   color = RGB(255, 165, 40) },
	{ id = "A",  form = "Super Saiyan God",        mult = 2,    chance = 5.5,    color = RGB(255, 80, 80) },
	{ id = "S",  form = "Super Saiyan Blue",       mult = 2.5,  chance = 2.2,    color = RGB(60, 175, 255) },
	{ id = "SS", form = "Ultra Instinct",          mult = 4,    chance = 0.7,    color = RGB(220, 90, 255) },
	{ id = "X",  form = "Ultra Ego",               mult = 6,    chance = 0.28,   color = RGB(255, 140, 40) },
	{ id = "EX", form = "The Legendary Super Saiyan", mult = 9,    chance = 0.05,   color = RGB(255, 70, 160) },
	{ id = "UR", form = "Omni King",               mult = 12,   chance = 0.012,  color = RGB(120, 120, 255), rainbow = true },
}

-- Auto Stop-da göstərilən ranklar
RankConfig.AutoStop = { "S", "SS", "X", "EX", "UR" }

-- Pity (oyunçu üzrə, bütün fighterlər üçün ortaq): ən güclüsü birinci yoxlanılır
RankConfig.Pity = {
	{ rank = "UR", every = 3000 },
	{ rank = "EX", every = 1000 },
	{ rank = "S",  every = 100 },
}

RankConfig.RollInterval = 0.6 -- Auto Roll arası (saniyə)

-- Dragon Ball ilə roll: Ki əvəzinə top xərclənir, LuckFrom və yuxarı rankların şansı BallLuck dəfə artır
RankConfig.BallCost = 1
RankConfig.BallLuck = 3
RankConfig.LuckFrom = "S"

RankConfig.ById = {}
for i, r in ipairs(RankConfig.Ranks) do
	r.order = i
	RankConfig.ById[r.id] = r
end

function RankConfig.Get(rankId: string?)
	return RankConfig.ById[rankId or "E"] or RankConfig.Ranks[1]
end

function RankConfig.Order(rankId: string?): number
	return RankConfig.Get(rankId).order
end

function RankConfig.Mult(rankId: string?): number
	return RankConfig.Get(rankId).mult
end

-- Bir reroll-un qiyməti: fighterin baza gəlirinin 1000 saniyəsi (minimum 2000 Ki). Köhnə: 500 / 1000
function RankConfig.RollCost(baseIncome: number): number
	return math.max(2000, math.floor((baseIncome or 0) * 1000))
end

-- Rankın çəkisi (luck > 1 olanda LuckFrom və yuxarısı artır)
local function weight(r, luck: number?): number
	if luck and luck > 1 and r.order >= RankConfig.ById[RankConfig.LuckFrom].order then
		return r.chance * luck
	end
	return r.chance
end

-- Faktiki şanslar (faizlə, cəmi 100): Grades cədvəli üçün
function RankConfig.Chances(luck: number?): { [string]: number }
	local total = 0
	for _, r in ipairs(RankConfig.Ranks) do
		total += weight(r, luck)
	end
	local out = {}
	for _, r in ipairs(RankConfig.Ranks) do
		out[r.id] = weight(r, luck) / total * 100
	end
	return out
end

-- minOrder-dən aşağı rankları atır və qalan şansları yenidən bölüşdürür
function RankConfig.Roll(rng: Random, minOrder: number?, luck: number?): string
	minOrder = minOrder or 1
	local total = 0
	for _, r in ipairs(RankConfig.Ranks) do
		if r.order >= minOrder then
			total += weight(r, luck)
		end
	end
	local roll = rng:NextNumber() * total
	local last = RankConfig.Ranks[#RankConfig.Ranks].id
	for _, r in ipairs(RankConfig.Ranks) do
		if r.order >= minOrder then
			last = r.id
			roll -= weight(r, luck)
			if roll <= 0 then
				return r.id
			end
		end
	end
	return last
end

return RankConfig
