-- src-managed: Zenkai sistemi (server və client hər ikisi oxuyur).
-- 1) Fighter Zenkai: Tower-də hər döyüş (qələbə və ya məğlubiyyət) komandadakı fighterlərin Zenkai barını doldurur.
--    Bar dolanda fighter avtomatik Zenkai +1 olur: gəliri və gücü artır, oyunçu 1 Zenkai Point qazanır.
--    Məğlubiyyət daha çox verir (Saiyan kimi: uduzduqca güclənir).
-- 2) Player Zenkai Boost (rebirth): YALNIZ Ki sıfırlanır (slotlar, fighterlər, upgrade-lər qalır).
--    Hər boost Zenkai Point + kiçik ümumi Ki bonusu verir (GameConfig.GetRebirthMultiplier).
-- 3) Skill Tree: pointlərlə multiplier-lər alınır.
-- Inventar item: item.zk = Zenkai səviyyəsi, item.zxp = bar dolumu.
local Zenkai = {}

local RGB = Color3.fromRGB

---------------------------------------------------------------------------
-- Fighter Zenkai
---------------------------------------------------------------------------
Zenkai.FighterMax = 20
Zenkai.FighterIncomePer = 0.15 -- hər Zenkai səviyyəsi +15% gəlir (max 20-də x4)
Zenkai.FighterPowerPer = 0.10 -- hər Zenkai səviyyəsi +10% güc (max 20-də x3)
Zenkai.LossMult = 1.6 -- məğlubiyyət bu qədər çox XP verir
Zenkai.BossXPFull = 800 -- (köhnə: 400) Broly: zərər payının 100%-i üçün fighterə XP (pay × bu rəqəm, sonra variant/trait/skill)
Zenkai.FightGap = 3 -- XP üçün iki döyüş arası minimum saniyə (spam olmasın)
Zenkai.LowFloorRange = 10 -- ən yüksək mərtəbədən bu qədər aşağıda döyüşmək az XP verir
Zenkai.LowFloorMult = 0.25

-- level -> level+1 üçün lazım olan XP
function Zenkai.XPNeed(level: number): number
	return math.floor(600 * 1.45 ^ (level or 0)) -- köhnə: 600 * 2.9^level (20-yə çatmaq mümkün deyildi)
end

-- Bir döyüşün hər fighterə verdiyi XP (skill bonusundan əvvəl)
function Zenkai.FightXP(floor: number, win: boolean, highest: number): number
	local xp = 10 + floor * 0.9
	if not win then xp *= Zenkai.LossMult end
	if floor < (highest or 0) - Zenkai.LowFloorRange then xp *= Zenkai.LowFloorMult end
	return math.max(1, math.floor(xp))
end

function Zenkai.FighterIncomeMult(zk: number?): number
	return 1 + Zenkai.FighterIncomePer * (zk or 0)
end

function Zenkai.FighterPowerMult(zk: number?): number
	return 1 + Zenkai.FighterPowerPer * (zk or 0)
end

---------------------------------------------------------------------------
-- Player Zenkai Boost (rebirth, yalnız Ki sıfırlanır)
---------------------------------------------------------------------------
-- n = indiyə qədər edilmiş boost sayı
function Zenkai.BoostCost(n: number): number
	return math.floor(3_000_000 * 4 ^ (n or 0)) -- köhnə: 2M * 4^n
end

-- Fighter Zenkai: hər neçə səviyyədə 1 point (az point = daha çətin, skill qiymətləri eynidir)
Zenkai.FighterPointEvery = 3

function Zenkai.BoostPoints(n: number): number
	return 1 + math.floor((n or 0) / 2)
end

---------------------------------------------------------------------------
-- Skill Tree. cost(level) = base + floor(level * step). req = { key = minLevel }
---------------------------------------------------------------------------
Zenkai.Skills = {
	{ key = "Ki", name = "Ki Multiplier", icon = "💰", color = RGB(90, 210, 110), tier = 1,
	  per = 0.10, max = 20, base = 1, step = 0.5, desc = "+10% Ki income per level" },
	{ key = "Power", name = "Power Multiplier", icon = "💥", color = RGB(255, 90, 90), tier = 2,
	  per = 0.10, max = 20, base = 1, step = 0.5, req = { Ki = 3 }, desc = "+10% Tower team power per level" },
	{ key = "Training", name = "Zenkai Training", icon = "🔥", color = RGB(255, 170, 50), tier = 2,
	  per = 0.15, max = 10, base = 1, step = 0.5, req = { Ki = 3 }, desc = "+15% fighter Zenkai XP per level" },
	{ key = "Hatch", name = "Quick Hatch", icon = "⏱", color = RGB(80, 190, 255), tier = 3,
	  per = 0.04, max = 10, base = 2, step = 0.5, req = { Power = 5, Training = 3 }, desc = "-4% capsule hatch time per level" },
	{ key = "KiII", name = "Saiyan Pride", icon = "👑", color = RGB(255, 215, 70), tier = 3,
	  per = 0.25, max = 10, base = 3, step = 1, req = { Ki = 10, Power = 5 }, desc = "+25% Ki income per level (stacks)" },
	{ key = "Ultra", name = "Limit Breaker", icon = "✨", color = RGB(200, 120, 255), tier = 4,
	  per = 0.05, max = 10, base = 5, step = 1, req = { KiII = 5, Training = 8 }, desc = "+5% ALL multipliers per level" },
}
Zenkai.SkillByKey = {}
for _, s in ipairs(Zenkai.Skills) do Zenkai.SkillByKey[s.key] = s end

function Zenkai.SkillCost(key: string, level: number): number?
	local s = Zenkai.SkillByKey[key]
	if not s or (level or 0) >= s.max then return nil end
	return s.base + math.floor((level or 0) * s.step)
end

-- Hər skill səviyyəsi Zenkai Point ilə YANAŞI Ki də istəyir: tier-ə görə baza × KiGrowth^level
Zenkai.SkillKiBase = { [1] = 50_000, [2] = 250_000, [3] = 2_000_000, [4] = 15_000_000 }
Zenkai.SkillKiGrowth = 1.75 -- köhnə: 1.6

function Zenkai.SkillKiCost(key: string, level: number): number?
	local s = Zenkai.SkillByKey[key]
	if not s or (level or 0) >= s.max then return nil end
	return math.floor((Zenkai.SkillKiBase[s.tier] or 50_000) * Zenkai.SkillKiGrowth ^ (level or 0))
end

-- nil = açıqdır, yoxsa çatışmayan tələb mətni
function Zenkai.Locked(key: string, tree): string?
	local s = Zenkai.SkillByKey[key]
	if not s or not s.req then return nil end
	tree = tree or {}
	for k, lv in pairs(s.req) do
		if (tree[k] or 0) < lv then
			local r = Zenkai.SkillByKey[k]
			return "Needs " .. (r and r.name or k) .. " Lv " .. lv
		end
	end
	return nil
end

local function lv(tree, key) return (tree and tree[key]) or 0 end

-- Skill multiplier-ləri
function Zenkai.UltraMult(tree): number
	return 1 + Zenkai.SkillByKey.Ultra.per * lv(tree, "Ultra")
end

function Zenkai.KiMult(tree): number
	local m = (1 + Zenkai.SkillByKey.Ki.per * lv(tree, "Ki")) * (1 + Zenkai.SkillByKey.KiII.per * lv(tree, "KiII"))
	return m * Zenkai.UltraMult(tree)
end

function Zenkai.PowerMult(tree): number
	return (1 + Zenkai.SkillByKey.Power.per * lv(tree, "Power")) * Zenkai.UltraMult(tree)
end

function Zenkai.XPMult(tree): number
	return (1 + Zenkai.SkillByKey.Training.per * lv(tree, "Training")) * Zenkai.UltraMult(tree)
end

function Zenkai.HatchMult(tree): number
	return math.max(0.3, 1 - Zenkai.SkillByKey.Hatch.per * lv(tree, "Hatch"))
end

---------------------------------------------------------------------------
-- Oyunçu rankı (Tower mini/boss ilk keçidində xal verir) + skill tələbi
---------------------------------------------------------------------------
Zenkai.RankRewards = { mini = 2, boss = 10 }
Zenkai.RankPerBoost = 1 -- hər Zenkai Boost-da oyunçunun rank xalı (RankPoints) artır
Zenkai.RankPerLevel = 1 -- skill tələbi: RankPerLevel × (bütün skill səviyyələrinin cəmi + 1)
Zenkai.Titles = {
	{ min = 0, name = "Rookie" },
	{ min = 2, name = "Warrior" },
	{ min = 5, name = "Elite" },
	{ min = 8, name = "Veteran" },
	{ min = 10, name = "Champion" },
	{ min = 15, name = "Super Warrior" },
	{ min = 20, name = "Legend" },
	{ min = 30, name = "Super Saiyan" },
	{ min = 45, name = "Ultra Instinct" },
	{ min = 60, name = "God of Destruction" },
}

function Zenkai.TreeLevels(tree): number
	local n = 0
	for _, lv in pairs(tree or {}) do n += lv end
	return n
end

function Zenkai.RankNeeded(tree): number
	return Zenkai.RankPerLevel * (Zenkai.TreeLevels(tree) + 1)
end

function Zenkai.RankTitle(points: number?): string
	local p = tonumber(points) or 0
	local out = Zenkai.Titles[1].name
	for _, t in ipairs(Zenkai.Titles) do
		if p >= t.min then out = t.name end
	end
	return out
end

return Zenkai
