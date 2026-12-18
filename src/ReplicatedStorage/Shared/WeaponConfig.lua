-- ModuleScript: ReplicatedStorage/Shared/WeaponConfig
-- Silahlar: fighterə taxılır (item.weapon = id) və Ki/s, HP, Dmg bonusu verir.
-- Əldə etmə: Weapon Shop stoku (hər 15 dəq yenilənir, Ki ilə), Tower qələbəsi (az ehtimal), Tower boss/mini-boss.
-- Secret silahlar satılmır və düşmür: şərt yerinə yetəndə avtomatik verilir.
local RGB = Color3.fromRGB

local WeaponConfig = {}

WeaponConfig.RefreshSeconds = 15 * 60 -- stok yenilənmə müddəti
WeaponConfig.DropGap = 8 -- saniyə: iki drop roll arası minimum (tower spam-ı ilə farm olmasın)
WeaponConfig.SecretFloor = 150 -- Super Saiyan Nyoibo: bu tower mərtəbəsini keçmək + Mythical silah
-- Stokda bir silahın miqdarı: 1 (60%), 2 (30%), 3 (10%) -> sonra maxStock ilə məhdudlaşır
WeaponConfig.QtyChances = { 0.6, 0.3, 0.1 }

WeaponConfig.Tiers = {
	{ id = "Common", color = RGB(200, 200, 210) },
	{ id = "Rare", color = RGB(70, 160, 255) },
	{ id = "Epic", color = RGB(180, 90, 255) },
	{ id = "Legendary", color = RGB(255, 190, 40) },
	{ id = "Mythical", color = RGB(255, 70, 90) },
	{ id = "Secret", color = RGB(255, 255, 255), rainbow = true },
}

-- ki = Ki/s çarpanı, hp / dmg = fighterin HP / Dmg faiz bonusu (0.25 = +25%)
-- price = Ki qiyməti (nil = satılmır), stockChance = stokda görünmə ehtimalı (0-1), maxStock = stokda max ədəd
-- tower / boss / raid / legendary = drop ehtimalı (%). legendary = Legendary Super Saiyan qələbəsi (Mythical daxil). minFloor = bu mərtəbədən aşağıda düşmür
WeaponConfig.List = {
	{ id = "PowerPole", name = "Nyoibo (Power Pole)", tier = "Common", ki = 1.20, hp = 0.02, dmg = 0.07,
	  price = 25_000, stockChance = 0.75, maxStock = 3, tower = 25, boss = 3, raid = 8, minFloor = 1,
	  color = RGB(220, 60, 40), color2 = RGB(255, 200, 60) },
	{ id = "YajirobeKatana", name = "Yajirobe Katana", tier = "Rare", ki = 1.40, hp = 0.05, dmg = 0.14,
	  price = 400_000, stockChance = 0.45, maxStock = 3, tower = 12, boss = 2, raid = 5, legendary = 15, minFloor = 10,
	  color = RGB(200, 210, 225), color2 = RGB(60, 50, 40) },
	{ id = "Gunbai", name = "Gunbai", tier = "Rare", ki = 1.60, hp = 0.08, dmg = 0.12,
	  price = 750_000, stockChance = 0.40, maxStock = 3, tower = 10, boss = 1.5, raid = 4, legendary = 15, minFloor = 10,
	  color = RGB(240, 230, 200), color2 = RGB(200, 40, 40) },
	{ id = "TrunksSword", name = "Trunks' Sword", tier = "Epic", ki = 1.90, hp = 0.15, dmg = 0.32,
	  price = 25_000_000, stockChance = 0.20, maxStock = 2, tower = 3, boss = 0.8, raid = 1.5, legendary = 20, minFloor = 30,
	  color = RGB(190, 200, 215), color2 = RGB(90, 60, 140) },
	{ id = "KiNyoibo", name = "Ki Nyoibo", tier = "Legendary", ki = 2.20, hp = 0.25, dmg = 0.45,
	  price = 500_000_000, stockChance = 0.08, maxStock = 1, tower = 1, boss = 0.3, raid = 0.5, legendary = 10, minFloor = 60,
	  color = RGB(80, 200, 255), color2 = RGB(255, 220, 80) },
	{ id = "DragonStaff", name = "Dragon Staff", tier = "Legendary", ki = 2.50, hp = 0.30, dmg = 0.52,
	  price = 1_000_000_000, stockChance = 0.06, maxStock = 1, tower = 0.8, boss = 0.2, raid = 0.3, legendary = 8, minFloor = 60,
	  color = RGB(60, 200, 90), color2 = RGB(255, 170, 40) },
	{ id = "SaiyanArmorBlade", name = "Saiyan Armor Blade", tier = "Mythical", ki = 2.80, hp = 0.45, dmg = 0.65,
	  price = 15_000_000_000, stockChance = 0.02, maxStock = 1, tower = 0.2, boss = 0.05, raid = 0.08, legendary = 4, minFloor = 100,
	  color = RGB(240, 240, 250), color2 = RGB(60, 90, 200) },
	{ id = "NamekDragonStaff", name = "Namek Dragon Staff", tier = "Mythical", ki = 3.10, hp = 0.50, dmg = 0.72,
	  price = 35_000_000_000, stockChance = 0.015, maxStock = 1, tower = 0.15, boss = 0.03, raid = 0.05, legendary = 3, minFloor = 100,
	  color = RGB(110, 220, 110), color2 = RGB(170, 90, 255) },
	{ id = "SuperSaiyanNyoibo", name = "Super Saiyan Nyoibo", tier = "Secret", ki = 3.50, hp = 0.80, dmg = 1.00,
	  secret = "Clear Tower floor " .. WeaponConfig.SecretFloor .. " + own a Mythical weapon",
	  color = RGB(255, 220, 60), color2 = RGB(255, 255, 200) },
	{ id = "KaioshinSword", name = "Kaioshin's Sword", tier = "Secret", ki = 4.00, hp = 1.00, dmg = 1.30,
	  secret = "Collect every non-Secret weapon",
	  color = RGB(255, 240, 200), color2 = RGB(200, 120, 255) },
}

WeaponConfig.ById = {}
for i, w in ipairs(WeaponConfig.List) do
	w.order = i
	WeaponConfig.ById[w.id] = w
end
WeaponConfig.TierById = {}
for i, t in ipairs(WeaponConfig.Tiers) do
	t.order = i
	WeaponConfig.TierById[t.id] = t
end

function WeaponConfig.Get(id)
	return id and WeaponConfig.ById[id] or nil
end

function WeaponConfig.TierColor(id)
	local w = WeaponConfig.Get(id)
	local t = w and WeaponConfig.TierById[w.tier]
	return t and t.color or RGB(255, 255, 255)
end

-- Fighter gəlirinə çarpan
function WeaponConfig.KiMult(id): number
	local w = WeaponConfig.Get(id)
	return w and w.ki or 1
end

-- Tower / event gücünə çarpan: Dmg tam, HP yarı təsir edir (HP = dözümlülük)
function WeaponConfig.PowerMult(id): number
	local w = WeaponConfig.Get(id)
	if not w then return 1 end
	return (1 + w.dmg) * (1 + w.hp * 0.5)
end

function WeaponConfig.BonusText(w): string
	return string.format("Ki/s x%.2f  •  HP +%d%%  •  Dmg +%d%%", w.ki, math.floor(w.hp * 100 + 0.5), math.floor(w.dmg * 100 + 0.5))
end

-- Stok ---------------------------------------------------------------------------
function WeaponConfig.Window(t: number): number
	return math.floor(t / WeaponConfig.RefreshSeconds)
end

function WeaponConfig.WindowEnds(window: number): number
	return (window + 1) * WeaponConfig.RefreshSeconds
end

-- Pəncərənin stoku: { [weaponId] = miqdar }. Seed = pəncərə nömrəsi -> bütün serverlərdə və klientdə eyni.
local stockCache = {}
function WeaponConfig.Stock(window: number)
	local cached = stockCache[window]
	if cached then return cached end
	local rng = Random.new(window * 7919 + 1337)
	local out = {}
	for _, w in ipairs(WeaponConfig.List) do
		if w.price then
			local appear = rng:NextNumber() < (w.stockChance or 0)
			local q = rng:NextNumber()
			if appear then
				local n, acc = 1, 0
				for i, c in ipairs(WeaponConfig.QtyChances) do
					acc += c
					if q < acc then n = i break end
				end
				out[w.id] = math.min(n, w.maxStock or 3)
			end
		end
	end
	if next(out) == nil then out[WeaponConfig.List[1].id] = 1 end -- stok heç vaxt boş olmasın
	stockCache = { [window] = out }
	return out
end

-- Drop ---------------------------------------------------------------------------
-- Boss zərər payı (0..1) -> tier şans çarpanı. f = min(1, pay / full); çarpan = lo + (hi - lo) * f.
-- minShare: bu paydan az zərər vuran o tier-i ümumiyyətlə ala bilməz (az vuran Mythical çıxarmasın).
WeaponConfig.DamageScaling = {
	full = 0.25, -- zərərin 25%-i = tam (maksimum) şans
	tiers = {
		Common = { 1.0, 1.0 },
		Rare = { 0.7, 1.0 },
		Epic = { 0.35, 1.2 },
		Legendary = { 0.08, 1.4 },
		Mythical = { 0.0, 1.6 },
	},
	minShare = { Legendary = 0.03, Mythical = 0.08 },
}

function WeaponConfig.ShareMult(tier: string, share: number?): number
	if share == nil then return 1 end
	local ds = WeaponConfig.DamageScaling
	if share < (ds.minShare[tier] or 0) then return 0 end
	local lh = ds.tiers[tier]
	if not lh then return 1 end
	local f = math.clamp(share / ds.full, 0, 1)
	return lh[1] + (lh[2] - lh[1]) * f
end

-- source = "tower" | "boss" | "raid" | "legendary". share = boss zərər payı (nil = miqyaslanmır).
-- Ən çox bir silah düşür; nil = heç nə.
function WeaponConfig.RollDrop(rng: Random, source: string, floor: number?, share: number?): string?
	floor = floor or math.huge
	local r = rng:NextNumber() * 100
	for _, w in ipairs(WeaponConfig.List) do
		local chance = w[source]
		if chance and share ~= nil then chance *= WeaponConfig.ShareMult(w.tier, share) end
		if chance and chance > 0 and floor >= (w.minFloor or 1) then
			r -= chance
			if r <= 0 then return w.id end
		end
	end
	return nil
end

-- RollDrop-un hər silah üçün həqiqi şansı: { [weaponId] = 0..1 }. RollDrop dəyişsə, bura da dəyişməlidir.
-- rolls = cəhd sayı (Wrath: 2), luck = boş qalanda əlavə cəhdin ehtimalı (Scavenger trait).
function WeaponConfig.DropChances(source: string, floor: number?, share: number?, rolls: number?, luck: number?): { [string]: number }
	floor = floor or math.huge
	local out, sum = {}, 0
	for _, w in ipairs(WeaponConfig.List) do
		local chance = w[source]
		if chance and floor >= (w.minFloor or 1) then
			if share ~= nil then chance *= WeaponConfig.ShareMult(w.tier, share) end
			local p = math.clamp(chance / 100, 0, 1 - sum)
			out[w.id] = p
			sum += p
		end
	end
	local miss = 1 - sum
	local factor = 0
	for k = 0, (rolls or 1) - 1 do factor += miss ^ k end
	factor += (luck or 0) * miss ^ (rolls or 1)
	for id, p in pairs(out) do out[id] = p * factor end
	return out
end

return WeaponConfig
