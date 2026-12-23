-- ModuleScript: ReplicatedStorage/Shared/FusionConfig
-- Fusion (Piccolo, Kami's Lookout): yalnız aşağıdakı cütlər birləşir və BİR yeni fighter olur (həmişəlik, Split ilə ayrılır).
-- Server: GameServer Actions FusionLearn / FusionDance / FusionSplit, UI: FusionUI.client.lua, səhnə: EvolutionCutscene.client.lua.
-- Yeni unitin item-i: id = recipe.to, parts = { a, b, lv, zk, rank, trait, variant } (valideynlərin fusion anındakı nüsxələri).
-- Check / Result server və client-də eynidir (pəncərədəki rəqəm = real nəticə).
local Shared = script.Parent
local Config = require(Shared:WaitForChild("GameConfig"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
local EvolutionConfig = require(Shared:WaitForChild("EvolutionConfig"))
local ZenkaiConfig = require(Shared:WaitForChild("ZenkaiConfig"))

local M = {}

M.LearnCost = 2_000_000
M.PiccoloRange = 40
M.PowerBonus = 1.3  -- item.evoP = valideynlərin ən yüksək evoP-si × bu
M.IncomeBonus = 1.25 -- gəlir = iki valideynin baza gəlirinin cəmi × bu

M.Kinds = {
	dance = { name = "Fusion Dance", icon = "🕺", color = Color3.fromRGB(90, 220, 200) },
	potara = { name = "Potara Fusion", icon = "💎", color = Color3.fromRGB(250, 215, 80) },
	namek = { name = "Namekian Fusion", icon = "🟢", color = Color3.fromRGB(120, 220, 110) },
}

-- a / b = GameConfig id (b yoxdursa kartın içində artıq iki nəfər var; show = səhnədə ikinci model).
-- level / zk / years tələbi iki valideyndən yaxşısına baxır; years Time Chamber illəridir və xərclənir.
M.List = {
	{ id = "Tiencha", kind = "dance", a = "CaptainGirr", b = "ZorrikVain", to = "Tiencha", whatIf = true,
	  ki = 100e3, level = 10,
	  lore = "Tien and Yamcha never fused in the story. What if they had?" },
	{ id = "Gokule", kind = "dance", a = "UnitSeventeen", b = "MonkRin", to = "Gokule", whatIf = true,
	  ki = 5e6, level = 15,
	  lore = "Goku's strength and Mr. Satan's confidence in one body. Nobody asked for this." },
	{ id = "PiccoloNail", kind = "namek", a = "ZarkonFinal", b = "AscendedVexar", to = "PiccoloNail",
	  ki = 50e6, shards = 10, level = 25, zk = 1,
	  lore = "On Namek, the dying Nail gave Piccolo his power so he could face Frieza." },
	{ id = "Gotenks", kind = "dance", a = "AscendedIIVexar", show = "HiddenKid", to = "KidBubbo",
	  ki = 250e6, balls = 5, shards = 30, level = 35, zk = 2, years = 3, items = { MajinEssence = 3 },
	  lore = "Goten and Trunks mastered the Fusion Dance in the Room of Spirit and Time and fought Super Buu." },
	{ id = "SuperGogeta", kind = "dance", a = "FlameDivineKairo", b = "SuperBubbo", to = "SuperGogeta",
	  ki = 1e9, balls = 5, shards = 45, level = 40, zk = 2, items = { FusionScroll = 2 },
	  lore = "Janemba was too much for Goku and Vegeta alone. The Fusion Dance created Gogeta." },
	{ id = "SuperVegito", kind = "potara", a = "FlameDivineKairo", b = "Kairex", to = "SuperVegito",
	  ki = 1.5e9, balls = 5, shards = 50, level = 40, zk = 2, items = { Potara = 2 },
	  lore = "With Earth lost to Super Buu, Goku and Vegeta put on the Potara earrings." },
	{ id = "VegitoBlue", kind = "potara", a = "DyzSwift", b = "SuperBubbo", to = "SilverSignKairo",
	  ki = 2.5e9, balls = 7, shards = 70, level = 45, zk = 3, years = 4, items = { Potara = 5 },
	  lore = "Against the immortal Fused Zamasu, Goku and Vegeta became Vegito once more." },
	{ id = "GogetaBlue", kind = "dance", a = "DyzSwift", b = "SuperBubbo", to = "BrakkBerserker",
	  ki = 25e9, balls = 14, shards = 180, level = 55, zk = 4, years = 6, items = { FusionScroll = 5 },
	  lore = "Broly was too strong for Goku and Vegeta alone. The Fusion Dance created Gogeta." },
}
M.ById = {}
for i, r in ipairs(M.List) do
	r.order = i
	M.ById[r.id] = r
end

local function nameOf(id: string): string
	local f = Config.FighterById[id]
	return f and f.name or id
end
M.NameOf = nameOf

-- Tələblər. s = { coins, balls, shards, evoItems }, a / b = item nüsxələri (nil = oyunçuda yoxdur).
-- Qaytarır: { { text, ok, msg } ... }, hamısı ödənirmi, ilk çatışmayanın mesajı
function M.Check(r, s, a, b)
	local rows, all, first = {}, true, nil
	local function add(text: string, ok: boolean, msg: string)
		table.insert(rows, { text = text, ok = ok })
		if not ok then
			all = false
			first = first or msg
		end
	end
	if not a then all, first = false, "You need " .. nameOf(r.a) end
	if r.b and not b then all, first = false, first or ("You need " .. nameOf(r.b)) end
	local function best(key: string, min: number): number
		return math.max(a and tonumber(a[key]) or min, b and tonumber(b[key]) or min)
	end
	for _, it in ipairs(EvolutionConfig.Items) do
		local n = r.items and r.items[it.id]
		if n then
			local have = s.evoItems and s.evoItems[it.id] or 0
			add(("%s %s %d/%d"):format(it.icon, it.name, have, n), have >= n, ("Missing %s (%d/%d) - %s"):format(it.name, have, n, it.source))
		end
	end
	local ki = Config.FormatKi(r.ki, s.who) .. -- s.who: serverdə oyunçu, klientdə nil = özümüz
		 " " .. Config.CurrencyName
	add("💰 " .. ki, (s.coins or 0) >= r.ki, "Needs " .. ki)
	if r.balls then add(("🐉 Dragon Balls %d/%d"):format(s.balls or 0, r.balls), (s.balls or 0) >= r.balls, "Needs " .. r.balls .. " Dragon Balls") end
	if r.shards then add(("🔮 Trait Shards %d/%d"):format(s.shards or 0, r.shards), (s.shards or 0) >= r.shards, "Needs " .. r.shards .. " Trait Shards") end
	add(("⭐ One fighter Lv %d (%d)"):format(r.level, best("level", 1)), best("level", 1) >= r.level, "One of the two must reach Lv " .. r.level)
	if r.zk then add(("⚡ One fighter Zenkai %d (%d)"):format(r.zk, best("zk", 0)), best("zk", 0) >= r.zk, "One of the two needs Zenkai " .. r.zk) end
	if r.years then
		add(("⏳ One fighter %d Time Chamber years (%d)"):format(r.years, best("htcY", 0)), best("htcY", 0) >= r.years,
			"One of the two needs " .. r.years .. " Time Chamber years")
	end
	return rows, all, first
end

local function record(item)
	local c = table.clone(item)
	c.weapon = nil
	c.rp = type(item.rp) == "table" and table.clone(item.rp) or nil
	c.tp = type(item.tp) == "table" and table.clone(item.tp) or nil
	return c
end

-- İki nüsxədən yeni unit (a və b dəyişmir; illər, pul və item xərci serverdədir)
function M.Result(r, a, b)
	local item = record(a)
	item.id = r.to
	item.htcY = nil
	item.weapon = a.weapon or (b and b.weapon)
	if b then
		item.level = math.max(a.level or 1, b.level or 1)
		if (b.zk or 0) > (a.zk or 0) then item.zk, item.zxp = b.zk, b.zxp end
		if RankConfig.Order(b.rank) > RankConfig.Order(a.rank) then item.rank = b.rank end
		if TraitConfig.TierOrder(b.trait) > TraitConfig.TierOrder(a.trait) then item.trait = b.trait end
		local va, vb = Config.VariantById[a.variant or "Normal"], Config.VariantById[b.variant or "Normal"]
		-- eyni rarity-dirsə yaxşı variant qalır, yoxsa birincininki (Cosmic Mr. Satan Goku-nu x12 etməsin)
		local same = Config.FighterById[a.id].rarity == Config.FighterById[b.id].rarity
		if same and va and vb and vb.order > va.order then item.variant = b.variant end
	end
	-- gəlir: iki valideynin Normal baza gəliri toplanır (variant / rank / trait çarpanları sonra vurulur)
	local function base(x): number
		return Config.ItemBaseIncome({ id = x.id, kiId = x.kiId, kiMult = x.kiMult, level = item.level, variant = "Normal" })
	end
	local ia, ib = math.max(1, base(a)), b and base(b) or 0
	local lead = ib > ia and b or a
	item.kiId = lead.kiId or lead.id
	item.kiMult = (tonumber(lead.kiMult) or 1) * M.IncomeBonus * (ia + ib) / math.max(ia, ib)
	item.evoP = math.max(tonumber(a.evoP) or 1, b and tonumber(b.evoP) or 1) * M.PowerBonus
	item.parts = { a = record(a), b = b and record(b) or nil, lv = item.level, zk = item.zk or 0,
		rank = item.rank, trait = item.trait, variant = item.variant }
	return item
end

-- Split: valideynlər geri qayıdır. Birləşik vaxtda qazanılan level / Zenkai / rank / trait / variant birinciyə keçir.
function M.Split(item)
	local p = item.parts
	if type(p) ~= "table" or type(p.a) ~= "table" then return nil, nil end
	local a, b = p.a, type(p.b) == "table" and p.b or nil
	a.level = math.min(Config.MaxLevel, (a.level or 1) + math.max(0, (item.level or 1) - (p.lv or item.level or 1)))
	local gained = math.max(0, (item.zk or 0) - (p.zk or 0))
	if gained > 0 then a.zk, a.zxp = math.min(ZenkaiConfig.FighterMax, (a.zk or 0) + gained), 0 end
	if item.rank ~= p.rank then a.rank = item.rank end
	if item.trait ~= p.trait then a.trait = item.trait end
	if item.variant ~= p.variant then a.variant = item.variant end
	if item.htcY then a.htcY = (a.htcY or 0) + item.htcY end
	a.rp, a.tp = item.rp, item.tp
	a.weapon = item.weapon
	return a, b
end

return M
