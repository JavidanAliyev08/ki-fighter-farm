-- ModuleScript: ReplicatedStorage/Shared/BossDrops
-- Boss-dan düşə bilən əşyaların HƏQİQİ şansları (serverin roll qaydası ilə eyni hesab: WeaponConfig.RollDrop, EvolutionConfig.RollEvent / RollTower).
-- Yalnız göstərmək üçündür (LegendaryHUD, TowerUI); heç nə vermir. Çəkən: Shared/BossDropsUI.
local Shared = script.Parent
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local EvolutionConfig = require(Shared:WaitForChild("EvolutionConfig"))

local BossDrops = {}

local function evoRow(id: string, chance: number, count: number?, needShare: number?)
	local it = EvolutionConfig.ItemById[id]
	if not it then return nil end
	return { id = "E" .. id, name = it.short or it.name, icon = it.icon, color = it.color, chance = chance, count = count or 1, needShare = needShare }
end

-- nadirdən adiyə doğru silah sətirləri
local function addWeapons(rows, source: string, floor: number?, share: number?, rolls: number, luck: number?)
	local table_ = WeaponConfig.DropChances(source, floor, share, rolls, luck)
	for i = #WeaponConfig.List, 1, -1 do
		local w = WeaponConfig.List[i]
		if w[source] and (floor or math.huge) >= (w.minFloor or 1) then
			table.insert(rows, { id = "W" .. w.id, weapon = w.id, name = w.name, icon = "⚔️", color = WeaponConfig.TierColor(w.id),
				chance = table_[w.id] or 0, count = 1, needShare = share and WeaponConfig.DamageScaling.minShare[w.tier] or nil })
		end
	end
end

-- Event boss (source = "legendary" | "blackgoku"). share = zərər payı 0..1.
-- Server giveRewards əvvəl GrantWrath verir, sonra roll edir: qalib üçün hər roll həmişə 2 cəhddir.
function BossDrops.Event(source: string, share: number)
	local rows = {}
	local d = EvolutionConfig.EventDrops[source]
	if d then
		local c = share >= d.minShare and d.chance or 0
		table.insert(rows, evoRow(d.item, 1 - (1 - c) ^ 2, share >= d.bigShare and (d.bigAmount or 2) or (d.amount or 1), d.minShare))
	end
	addWeapons(rows, "legendary", nil, share, 2) -- hər iki boss LegendaryWeaponRoll işlədir
	return rows
end

-- Budokai mərtəbəsi (mini / boss). guaranteed = bu dövrdə ilk keçid, wrath = Broly's Wrath aktivdir, luck = TraitConfig.DropLuck
function BossDrops.Tower(floor: number, kind: string, guaranteed: boolean, wrath: boolean, luck: number?)
	local rows = {}
	if kind ~= "boss" and kind ~= "mini" then return rows end
	local list = EvolutionConfig.TowerDrops[floor]
	if list then
		local c = EvolutionConfig.TowerChance[kind] or 0
		local total = guaranteed and 1 or 1 - (1 - c) ^ (wrath and 2 or 1)
		local count = ((EvolutionConfig.TowerAmount or {})[kind] or 1) + (guaranteed and (EvolutionConfig.FirstClearBonus or 0) or 0)
		for _, id in ipairs(list) do table.insert(rows, evoRow(id, total / #list, count)) end
	end
	addWeapons(rows, "boss", floor, nil, wrath and 2 or 1, luck)
	return rows
end

function BossDrops.Percent(c: number): string
	local p = c * 100
	if p >= 99.95 then return "100%" end
	if p >= 10 then return ("%d%%"):format(math.min(99, math.floor(p + 0.5))) end
	return (p >= 1 and "%.1f%%" or "%.2f%%"):format(p)
end

return BossDrops
