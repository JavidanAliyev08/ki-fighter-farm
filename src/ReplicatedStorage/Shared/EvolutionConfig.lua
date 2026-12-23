-- ModuleScript: ReplicatedStorage/Shared/EvolutionConfig
-- King Kai (Kaio-sama) Evolution: fighter nüsxəsi (uid) eyni qalır, id üst formaya keçir
-- (level / variant / rank / Zenkai / trait / silah saxlanılır). Server: GameServer Actions.Evolve, UI: EvolutionUI.client.lua,
-- NPC: _build/KingKai.build.lua (prompt "OpenEvolution").
-- Xərc: boss item-ləri (lore-a uyğun boss-lardan düşür) + Ki + Dragon Ball + Trait Shard + minimum level / Zenkai,
-- füzyonlarda əlavə olaraq partnyor fighterin bir nüsxəsi.
local E = {}

local RGB = Color3.fromRGB

-- Evolution item-ləri. data.EvoItems[id] = say
E.Items = {
	{ id = "NamekRage", name = "Namek Rage Crystal", icon = "💢", color = RGB(255, 90, 70), source = "Tower 50 • Frieza (Final Form)" },
	{ id = "GeroCore", name = "Dr. Gero's Core", icon = "⚙️", color = RGB(120, 220, 255), source = "Tower 60 • Android 19" },
	{ id = "CellCore", name = "Cell Max Core", icon = "🧬", color = RGB(150, 230, 90), source = "Tower 100 • Perfect Cell" },
	{ id = "BabidiSeal", name = "Babidi's M Seal", icon = "Ⓜ️", color = RGB(230, 60, 90), source = "Tower 110 • Dabura" },
	{ id = "OtherworldHalo", name = "Otherworld Halo", icon = "😇", color = RGB(255, 235, 140), source = "Tower 130 • Janemba" },
	{ id = "MajinEssence", name = "Majin Essence", icon = "🍬", color = RGB(255, 130, 200), source = "Tower 140 • Super Buu" },
	{ id = "ZSword", name = "Z Sword Shard", icon = "🗡️", color = RGB(200, 210, 230), source = "Tower 150 • Kid Buu" },
	{ id = "GoldenCocoon", name = "Golden Cocoon", icon = "🥚", color = RGB(255, 205, 60), source = "Tower 160 • Golden Frieza" },
	{ id = "GodKi", name = "God Ki Ember", icon = "🔥", color = RGB(255, 80, 90), source = "Tower 160 / 170 • Golden Frieza, Hit" },
	{ id = "Potara", name = "Potara Earrings", icon = "💎", color = RGB(250, 215, 80), source = "Tower 180 • Fused Zamasu, Goku Black event" },
	{ id = "HakaiMark", name = "Hakai Mark", icon = "🟣", color = RGB(170, 70, 255), source = "Tower 190 • Toppo (God of Destruction)" },
	{ id = "UIOmen", name = "Ultra Instinct Omen", icon = "🌀", color = RGB(210, 225, 255), source = "Tower 200 • Jiren (Full Power)" },
	{ id = "FusionScroll", name = "Metamoran Fusion Scroll", short = "Fusion Scroll", icon = "📜", color = RGB(255, 170, 60), source = "Legendary Broly event" },
}
E.ItemById = {}
for i, it in ipairs(E.Items) do
	it.order = i
	E.ItemById[it.id] = it
end

-- Drop-lar ---------------------------------------------------------------------
-- Tower: mərtəbə -> item-lər (biri təsadüfi seçilir). Bu dövrdə ilk dəfə keçəndə (Tower.Best) zəmanətlidir,
-- təkrar qələbələrdə şans (mini/boss) və oyunçu başına DropGap saniyə fasilə (farm spam-ı olmasın).
E.TowerDrops = {
	[50] = { "NamekRage" },
	[60] = { "GeroCore" },
	[100] = { "CellCore" },
	[110] = { "BabidiSeal" },
	[130] = { "OtherworldHalo" },
	[140] = { "MajinEssence" },
	[150] = { "ZSword" },
	[160] = { "GoldenCocoon", "GodKi" },
	[170] = { "GodKi" },
	[180] = { "Potara" },
	[190] = { "HakaiMark" },
	[200] = { "UIOmen" },
}
E.TowerChance = { mini = 0.22, boss = 0.35 } -- (əvvəl: 0.15 / 0.25)
E.DropGap = 90 -- saniyə (yalnız təkrar Tower qələbələri üçün)

-- Event boss-lar: zərər payı minShare-dən çoxdursa chance ilə 1 ədəd (bigShare-dən çox vuranlara 2). Əvvəl: chance 0.6, bigShare 0.25. Ekrandakı faizlər: Shared/BossDrops
E.EventDrops = {
	legendary = { item = "FusionScroll", chance = 0.7, minShare = 0.03, bigShare = 0.15 }, -- Broly (DBS: Broly -> Gogeta)
	blackgoku = { item = "Potara", chance = 0.7, minShare = 0.03, bigShare = 0.15 }, -- Goku Black / Zamasu -> Vegito
}

-- Hədəf rarity-yə görə standart xərc və tələblər (fighter səviyyəsi + Zenkai)
E.Cost = {
	Legendary = { ki = 25e6, balls = 3, shards = 12, level = 25, zk = 1, years = 1 },
	Mythic = { ki = 250e6, balls = 5, shards = 30, level = 35, zk = 2, years = 2 },
	Divine = { ki = 2.5e9, balls = 7, shards = 70, level = 45, zk = 3, years = 4 },
	Secret = { ki = 25e9, balls = 14, shards = 180, level = 55, zk = 4, years = 6 },
}
-- years = fighterin Time Chamber-də keçirdiyi il (item.htcY, TimeChamberConfig); evolution zamanı xərclənir.

-- Evolution gücü artırır, gəliri az: evolve olan fighterin gəliri köhnə formasının gəliri × KiGrowth
-- (item.kiId = gəlir cədvəli götürülən forma, item.kiMult = yığılmış çarpan), Power isə yeni formanın gücü × PowerBonus
-- (item.evoP = yığılmış çarpan; hər evolution-da vurulur). Kapsuldan çıxan eyni forma tam gəlirlidir, evolve olunan daha güclüdür.
E.KiGrowth = 1.1
E.PowerBonus = 1.3 -- Gəlir: Config.ItemBaseIncome, Power: TowerConfig.ItemPower

-- Evolution zəncirləri. from/to = GameConfig fighter id. items = { [itemId] = say }.
-- theme = özəl səhnə (Cutscene/EvolutionThemes), color = səhnənin rəngi.
-- partner = xərclənən ikinci fighter (füzyon). balls/ki və s. verilibsə E.Cost-u əvəz edir.
E.List = {
	-- Goku
	{ id = "GokuSSJ", theme = "Rage", color = RGB(255, 215, 70), from = "UnitSeventeen", to = "UnleashedKael", items = { NamekRage = 2 }, cutsceneTime = 19,
	  lore = "Frieza killed Krillin on Namek. Goku's rage awakened the legendary Super Saiyan." },
	{ id = "GokuSSJ3", theme = "Rage", color = RGB(255, 225, 90), from = "UnleashedKael", to = "FlameDivineKairo", items = { OtherworldHalo = 3 },
	  lore = "Training in Other World after his death, Goku reached Super Saiyan 3. He later used it against Janemba." },
	{ id = "GokuSSG", theme = "Ritual", color = RGB(255, 70, 70), from = "FlameDivineKairo", to = "DyzSwift", items = { GodKi = 3 }, balls = 7,
	  lore = "Shenron revealed the Saiyan God ritual. With god ki, Goku stood against Beerus and later Golden Frieza." },
	{ id = "GokuMUI", theme = "Silver", color = RGB(215, 228, 255), from = "DyzSwift", to = "OzarPrime", items = { UIOmen = 8 }, cutsceneTime = 31,
	  lore = "Facing Kefla's overwhelming barrage in the Tournament of Power, Goku broke through his shell and awakened Ultra Instinct." },
	-- Füzyonlar (Gogeta, Vegito, Gotenks) FusionConfig-dədir (Piccolo)
	-- Vegeta
	{ id = "VegetaSSJ", theme = "Rage", color = RGB(255, 205, 60), from = "UnitEighteen", to = "SuperBubbo", items = { GeroCore = 3 },
	  lore = "Vegeta returned from space as a Super Saiyan and tore Android 19 apart." },
	{ id = "MajinVegeta", theme = "Dark", color = RGB(235, 70, 170), from = "SuperBubbo", to = "Kairex", items = { BabidiSeal = 3 }, cutsceneTime = 18.5,
	  lore = "Vegeta let Babidi's spell take him to settle his rivalry with Goku. Dabura welcomed him." },
	{ id = "UltraEgo", theme = "Dark", color = RGB(170, 60, 255), from = "Kairex", to = "BeastKael", items = { HakaiMark = 8 }, cutsceneTime = 18.5,
	  lore = "Vegeta trained on the path of a God of Destruction. His pride became Ultra Ego." },
	-- Gohan
	{ id = "UltimateGohan", theme = "Unleash", color = RGB(190, 225, 255), from = "SuperVexkai", to = "FlameDivineVexar", items = { ZSword = 3 },
	  lore = "On the Sacred World of the Kai, Gohan broke the Z Sword and the Elder Kai unlocked his hidden power." },
	{ id = "BeastGohan", theme = "Unleash", color = RGB(255, 90, 130), from = "FlameDivineVexar", to = "AzureVexkai", items = { CellCore = 8 }, cutsceneTime = 18.5,
	  lore = "When Cell Max struck down Piccolo, Gohan's rage awakened his Beast form." },
	-- Piccolo
	{ id = "OrangePiccolo", theme = "Unleash", color = RGB(255, 150, 50), from = "ZarkonFinal", to = "AzureKairex", items = { CellCore = 5 }, balls = 7,
	  lore = "Before the battle with Cell Max, Piccolo asked Shenron to unlock his potential." },
	-- Buu
	{ id = "KidBuu", theme = "Candy", color = RGB(255, 135, 200), from = "GoldenZarkon", to = "VossAssassin", items = { MajinEssence = 3 },
	  lore = "When the fighters Buu absorbed were freed, Kid Buu, the original pure Majin, was reborn." },
	-- Frieza
	{ id = "GoldenFrieza", theme = "Cocoon", color = RGB(255, 205, 60), from = "PerfectHexis", to = "LordBast", items = { GoldenCocoon = 5 }, balls = 7, cutsceneTime = 18.5,
	  lore = "Revived with the Dragon Balls, Frieza trained for the first time in his life and became Golden Frieza." },
	{ id = "BlackFrieza", theme = "Cocoon", color = RGB(96, 70, 150), from = "LordBast", to = "EgoVexar", items = { GoldenCocoon = 8 }, years = 10,
	  lore = "Ten years of training in the Room of Spirit and Time turned Frieza Black." },
}
E.ById = {}
E.ByFrom = {} -- [fromId] = { evo, ... }
E.ByTo = {} -- [toId] = evo
for i, e in ipairs(E.List) do
	e.order = i
	E.ById[e.id] = e
	E.ByTo[e.to] = e
	E.ByFrom[e.from] = E.ByFrom[e.from] or {}
	table.insert(E.ByFrom[e.from], e)
end

-- Evolution ulduzu: nüsxə neçə dəfə evolve olub. item.evo sayğacı sonradan əlavə olunub, ona görə köhnə nüsxələr
-- evoP-dən (hər evolution × PowerBonus) hesablanır. Fusion uniti (parts) evoP-ni füzyondan alır, ona görə yalnız sayğac.
E.MaxStars = 5
function E.Stars(item): number
	if type(item) ~= "table" then return 0 end
	local n = tonumber(item.evo) or 0
	local p = tonumber(item.evoP) or 1
	if not item.parts and p > 1 then
		n = math.max(n, math.floor(math.log(p) / math.log(E.PowerBonus) + 0.5))
	end
	return math.clamp(math.floor(n), 0, E.MaxStars)
end

-- Fighterin bütün yolu, başdan axıra: { fromId, ..., toId }
function E.ChainOf(id: string): { string }
	local out, first = {}, id
	while E.ByTo[first] and #out < 10 do
		first = E.ByTo[first].from
		table.insert(out, first)
	end
	local chain, cur = {}, first :: string?
	while cur and #chain < 10 do
		table.insert(chain, cur)
		local nxt = E.ByFrom[cur]
		cur = nxt and nxt[1].to or nil
	end
	return chain
end

-- Bu evolution-un tam xərci: { ki, balls, shards, level, zk, items, partner }
function E.CostOf(evo, toRarity: string?)
	local base = E.Cost[toRarity or ""] or E.Cost.Mythic
	return {
		ki = evo.ki or base.ki,
		balls = evo.balls or base.balls,
		shards = evo.shards or base.shards,
		level = evo.level or base.level,
		zk = evo.zk or base.zk,
		years = evo.years or base.years or 0,
		items = evo.items or {},
		partner = evo.partner,
	}
end

-- Tower qələbəsindən sonra roll: (itemId, say) və ya nil
function E.RollTower(rng: Random, floor: number, kind: string, guaranteed: boolean?): string?
	local list = E.TowerDrops[floor]
	if not list then return nil end
	if not guaranteed and rng:NextNumber() >= (E.TowerChance[kind] or 0) then return nil end
	return list[rng:NextInteger(1, #list)]
end

function E.RollEvent(rng: Random, source: string, share: number?): (string?, number)
	local d = E.EventDrops[source]
	if not d then return nil, 0 end
	share = share or 1
	if share < d.minShare or rng:NextNumber() >= d.chance then return nil, 0 end
	return d.item, (share >= d.bigShare and 2 or 1)
end

return E
