-- ModuleScript: ReplicatedStorage/Shared/AuraConfig
-- Aura Shop: Ki ilə aura roll. Taxılan aura oyunçunun üstündə görünür və bonus verir:
--   ki    = gəlir çarpanı (incomePerSecond)
--   luck  = kapsul (LuckyRarities) və rank roll (S+) şansı
--   power = Infinity Tower komanda gücü
-- Server və client hər ikisi oxuyur.
local AuraConfig = {}

local RGB = Color3.fromRGB

-- Roll qiyməti: ən azı BaseCost, oyunçu güclənəndə ən yüksək gəlirinin (Ki/s, aura bonusu olmadan) CostIncomeSeconds saniyəsi.
-- "Ən yüksək" saxlanılır (Auras.PeakIncome), fighterləri götürüb qiyməti endirmək olmur.
AuraConfig.BaseCost = 12_500
AuraConfig.CostIncomeSeconds = 5 -- ~5 saniyəlik gəlirə bir roll (əvvəl 10)

-- Shop Luck: qiymət qalxdıqca LuckFrom və daha nadir auraların şansı bir az artır.
-- Hər 10x qiymət artımı +ShopLuckPer10x, ən çox MaxShopLuck. (50K -> x1, 50M -> x1.15, 50B -> x1.3)
AuraConfig.ShopLuckPer10x = 0.05
AuraConfig.MaxShopLuck = 1.5
AuraConfig.LuckFrom = "Rare"

-- 3 rəqəmə yuvarlaqlaşdırır (123456 -> 123000)
local function nice(n: number): number
	if n < 1000 then return math.floor(n) end
	local p = 10 ^ (math.floor(math.log10(n)) - 2)
	return math.floor(n / p) * p
end

function AuraConfig.RollCost(peakIncome: number?): number
	return nice(math.max(AuraConfig.BaseCost, (tonumber(peakIncome) or 0) * AuraConfig.CostIncomeSeconds))
end

-- upgradeBonus: Upgrades > Aura Luck faktoru (Config.UpgradeBonus("AuraLuck", level), məs. 0.25 = +25%)
function AuraConfig.ShopLuck(peakIncome: number?, upgradeBonus: number?): number
	local ratio = AuraConfig.RollCost(peakIncome) / AuraConfig.BaseCost
	local base = ratio <= 1 and 1 or math.min(AuraConfig.MaxShopLuck, 1 + AuraConfig.ShopLuckPer10x * math.log10(ratio))
	return base * (1 + (upgradeBonus or 0))
end
AuraConfig.PityEvery = 2000 -- bu qədər roll ərzində PityRarity+ çıxmasa, növbəti zəmanətlidir
AuraConfig.PityRarity = "Mythic"
AuraConfig.AnnounceRarity = "Secret" -- bu və yuxarısı bütün serverə elan olunur
AuraConfig.NotifyRarity = "Legendary" -- bu və yuxarısı oyunçuya toast
AuraConfig.ScreenFxRarity = "Epic" -- bu və yuxarısı roll-da ekran effekti

AuraConfig.Rarities = {
	{ id = "Common", color = RGB(190, 190, 205) },
	{ id = "Uncommon", color = RGB(90, 220, 110) },
	{ id = "Rare", color = RGB(70, 160, 255) },
	{ id = "Epic", color = RGB(190, 90, 255) },
	{ id = "Legendary", color = RGB(255, 190, 40) },
	{ id = "Mythic", color = RGB(255, 70, 110) },
	{ id = "Secret", color = RGB(255, 255, 255), rainbow = true },
}

-- style: PlayerAura.client.lua-dakı görüntü növü
AuraConfig.List = {
	{ id = "KiSpark", name = "Ki Spark", rarity = "Common", chance = 40,
	  ki = 1.02, luck = 1, power = 1.01, color = RGB(255, 255, 255), color2 = RGB(190, 225, 255), style = "spark" },
	{ id = "TurtleGlow", name = "Turtle Hermit Glow", rarity = "Common", chance = 25,
	  ki = 1.05, luck = 1.02, power = 1.03, color = RGB(255, 240, 170), color2 = RGB(255, 200, 110), style = "glow" },
	{ id = "NamekSpirit", name = "Namekian Spirit", rarity = "Uncommon", chance = 15,
	  ki = 1.1, luck = 1.05, power = 1.05, color = RGB(120, 255, 140), color2 = RGB(40, 170, 80), style = "wave" },
	{ id = "Kaioken", name = "Kaioken", rarity = "Rare", chance = 9,
	  ki = 1.15, luck = 1.05, power = 1.12, color = RGB(255, 60, 50), color2 = RGB(255, 150, 70), style = "flame" },
	{ id = "DestructoDisc", name = "Destructo Disc", rarity = "Rare", chance = 5,
	  ki = 1.2, luck = 1.1, power = 1.15, color = RGB(255, 230, 90), color2 = RGB(255, 175, 40), style = "disc" },
	{ id = "GoldenFlame", name = "Golden Saiyan Flame", rarity = "Epic", chance = 3.5,
	  ki = 1.35, luck = 1.15, power = 1.25, color = RGB(255, 215, 60), color2 = RGB(255, 255, 180), style = "flame", bolts = true },
	{ id = "SpiritBomb", name = "Spirit Bomb", rarity = "Epic", chance = 1.6,
	  ki = 1.5, luck = 1.2, power = 1.35, color = RGB(110, 195, 255), color2 = RGB(225, 245, 255), style = "orb" },
	{ id = "MajinMark", name = "Majin Mark", rarity = "Legendary", chance = 0.6,
	  ki = 1.75, luck = 1.3, power = 1.5, color = RGB(200, 30, 60), color2 = RGB(40, 10, 25), style = "majin" },
	{ id = "DivineCrimson", name = "Divine Crimson", rarity = "Legendary", chance = 0.2,
	  ki = 2, luck = 1.4, power = 1.7, color = RGB(255, 70, 110), color2 = RGB(255, 180, 205), style = "flame", sparkle = true },
	{ id = "AzureDivinity", name = "Azure Divinity", rarity = "Mythic", chance = 0.07,
	  ki = 2.5, luck = 1.5, power = 2, color = RGB(50, 150, 255), color2 = RGB(160, 235, 255), style = "flame", sparkle = true, bolts = true },
	{ id = "SilverInstinct", name = "Silver Instinct", rarity = "Mythic", chance = 0.025,
	  ki = 3, luck = 1.75, power = 2.25, color = RGB(225, 230, 245), color2 = RGB(140, 160, 255), style = "silver", sparkle = true },
	{ id = "DestroyerPurple", name = "Destroyer's Purple", rarity = "Secret", chance = 0.004,
	  ki = 4, luck = 2, power = 2.75, color = RGB(175, 85, 255), color2 = RGB(70, 15, 150), style = "destroyer", sparkle = true },
	{ id = "OmniLight", name = "Omni Light", rarity = "Secret", chance = 0.001,
	  ki = 5, luck = 2.5, power = 3, color = RGB(255, 255, 255), color2 = RGB(255, 255, 255), style = "rainbow", sparkle = true, bolts = true },
}

AuraConfig.ById = {}
AuraConfig.RarityById = {}
for i, r in ipairs(AuraConfig.Rarities) do
	r.order = i
	AuraConfig.RarityById[r.id] = r
end
for i, a in ipairs(AuraConfig.List) do
	a.order = i
	AuraConfig.ById[a.id] = a
end

function AuraConfig.Get(id: string?)
	return id and AuraConfig.ById[id] or nil
end

function AuraConfig.RarityOrder(rarityId: string): number
	local r = AuraConfig.RarityById[rarityId]
	return r and r.order or 1
end

function AuraConfig.RarityColor(rarityId: string): Color3
	local r = AuraConfig.RarityById[rarityId]
	return r and r.color or Color3.new(1, 1, 1)
end

-- Taxılan auranın bonusu (stat = "ki" | "luck" | "power"); aura yoxdursa 1
function AuraConfig.Stat(id: string?, stat: string): number
	local a = AuraConfig.Get(id)
	return a and a[stat] or 1
end

-- Auranın çəkisi (luck > 1 olanda LuckFrom və daha nadirləri artır)
function AuraConfig.Weight(a, luck: number?): number
	if luck and luck > 1 and AuraConfig.RarityOrder(a.rarity) >= AuraConfig.RarityOrder(AuraConfig.LuckFrom) then
		return a.chance * luck
	end
	return a.chance
end

-- Faktiki şans (%), luck nəzərə alınmaqla
function AuraConfig.Chance(id: string, luck: number?): number
	local total = 0
	for _, a in ipairs(AuraConfig.List) do total += AuraConfig.Weight(a, luck) end
	return AuraConfig.Weight(AuraConfig.ById[id], luck) / total * 100
end

-- minRarityOrder: pity üçün (bu nadirlikdən aşağı çıxmır); luck: Shop Luck
function AuraConfig.Roll(rng: Random, minRarityOrder: number?, luck: number?): string
	local min = minRarityOrder or 1
	local total = 0
	for _, a in ipairs(AuraConfig.List) do
		if AuraConfig.RarityOrder(a.rarity) >= min then total += AuraConfig.Weight(a, luck) end
	end
	local roll = rng:NextNumber() * total
	local last
	for _, a in ipairs(AuraConfig.List) do
		if AuraConfig.RarityOrder(a.rarity) >= min then
			last = a.id
			roll -= AuraConfig.Weight(a, luck)
			if roll <= 0 then return a.id end
		end
	end
	return last
end

-- Bonus mətni: "x1.35 Ki • x1.15 Luck • x1.25 Power"
function AuraConfig.BonusText(a): string
	local parts = {}
	local function add(v, label)
		if v and v > 1 then table.insert(parts, "x" .. tostring(v) .. " " .. label) end
	end
	add(a.ki, "Ki"); add(a.luck, "Luck"); add(a.power, "Power")
	return table.concat(parts, " • ")
end

return AuraConfig
