-- ModuleScript: ReplicatedStorage/Shared/TraitConfig
-- Fighter Trait-ləri: hər fighterdə 1 slot (item.trait = id). Trait Shop-da Trait Shard ilə reroll olunur.
-- Bonuslar (hamısı çarpan, 1 = bonus yox):
--   ki        = fighterin öz Ki/s çarpanı
--   power     = fighterin öz Power çarpanı (Tower / boss)
--   bossPower = boss / mini-boss mərtəbələrində power ƏVƏZİNƏ işləyir
--   xp        = Zenkai XP çarpanı (Tower döyüşləri)
--   teamKi    = pad-dakı BÜTÜN fighterlərə +faiz Ki (stack olur, cəmi max TeamKiCap)
--   auraKi    = pad-dakı bütün fighterlərə +faiz Ki (stack OLMUR, ən yaxşısı işləyir)
--   dropLuck  = Tower komandasında olanda silah drop şansı +faiz
-- Server və client hər ikisi oxuyur.
local TraitConfig = {}

local RGB = Color3.fromRGB

-- Reroll qiyməti (Trait Shard) fighterin nadirliyinə görə
TraitConfig.RerollCost = {
	Common = 1, Uncommon = 1, Rare = 1, Epic = 1, Legendary = 1, Mythic = 1, Divine = 1, Secret = 1,
}
-- Pity (hər fighterə özəl, item.tp[tier]): ən güclüsü birinci yoxlanılır. Bu qədər reroll-da tier+ çıxmasa, növbəti zəmanətlidir.
TraitConfig.Pity = {
	{ tier = "Mythic", every = 500 },
	{ tier = "Legendary", every = 100 },
}
TraitConfig.PityEvery = 100 -- (köhnə ad) Legendary pity
TraitConfig.PityTier = "Legendary"
TraitConfig.AutoStop = { "Epic", "Legendary", "Mythic" } -- Auto Roll-da dayanma seçimləri
TraitConfig.RollInterval = 0.6 -- Auto Roll arası (saniyə)
TraitConfig.AnnounceTier = "Mythic" -- bütün serverə elan
TraitConfig.ConfirmTier = "Legendary" -- cari trait bu və yuxarıdırsa reroll-dan əvvəl təsdiq soruşulur
TraitConfig.TeamKiCap = 0.15

-- Trait Shard mənbələri. Tower: HƏR qələbə verir (ilk keçid × FirstClearMult).
TraitConfig.Shards = {
	grunt = 0, -- adi mərtəbə (shard verilmir)
	mini = 1, -- mini-boss
	boss = 3, -- boss (50/100/150/200)
	FirstClearMult = 2,
	legendary = 40, -- Legendary Super Saiyan boss qələbəsi (köhnə: 20)
	eventBoss = 2, -- EventsServer bossları (Meteor Raid və s.)
	raid = 1, -- Meteor Raid golem öldürmək
}

TraitConfig.Tiers = {
	-- şanslar (cəmi 100). Köhnə: 55 / 28 / 12 / 4 / 0.9 / 0.1
	{ id = "Common", chance = 68, color = RGB(190, 190, 205) },
	{ id = "Uncommon", chance = 22, color = RGB(90, 220, 110) },
	{ id = "Rare", chance = 7, color = RGB(70, 160, 255) },
	{ id = "Epic", chance = 2.2, color = RGB(190, 90, 255) },
	{ id = "Legendary", chance = 0.7, color = RGB(255, 190, 40) },
	{ id = "Mythic", chance = 0.1, color = RGB(255, 70, 110), rainbow = true },
}

TraitConfig.List = {
	-- icon = trait loqosu (UI-da tier rəngli brilyant nişanın içində)
	-- Common
	{ id = "Disciplined", name = "Disciplined", tier = "Common", icon = "🧘", ki = 1.10 },
	{ id = "Sturdy", name = "Sturdy", tier = "Common", icon = "🛡️", power = 1.10 },
	{ id = "QuickLearner", name = "Quick Learner", tier = "Common", icon = "📖", xp = 1.20 },
	-- Uncommon
	{ id = "Focused", name = "Focused", tier = "Uncommon", icon = "🎯", ki = 1.25 },
	{ id = "Brawler", name = "Brawler", tier = "Uncommon", icon = "👊", power = 1.25 },
	{ id = "Prodigy", name = "Prodigy", tier = "Uncommon", icon = "🌟", xp = 1.40, power = 1.10 },
	-- Rare
	{ id = "TeamSpirit", name = "Team Spirit", tier = "Rare", icon = "🤝", ki = 1.10, teamKi = 0.03 },
	{ id = "Scavenger", name = "Scavenger", tier = "Rare", icon = "🧭", power = 1.15, dropLuck = 0.15 },
	{ id = "Balanced", name = "Balanced", tier = "Rare", icon = "☯️", ki = 1.30, power = 1.30 },
	-- Epic
	{ id = "KiOverflow", name = "Ki Overflow", tier = "Epic", icon = "🌊", ki = 1.60 },
	{ id = "Berserker", name = "Berserker", tier = "Epic", icon = "💢", power = 1.50, bossPower = 2.00 },
	{ id = "ZenkaiSpirit", name = "Zenkai Spirit", tier = "Epic", icon = "🔥", xp = 2.00, power = 1.20 },
	-- Legendary
	{ id = "SaiyanPride", name = "Saiyan Pride", tier = "Legendary", icon = "🦁", power = 2.00, ki = 1.50 },
	{ id = "GoldenTouch", name = "Golden Touch", tier = "Legendary", icon = "💰", ki = 2.00, xp = 1.30 },
	{ id = "Overlord", name = "Overlord", tier = "Legendary", icon = "👑", ki = 1.25, auraKi = 0.10 },
	-- Mythic
	{ id = "GodlyKi", name = "Godly Ki", tier = "Mythic", icon = "☀️", ki = 2.50, power = 2.00, xp = 1.50 },
	{ id = "UltraInstinct", name = "Ultra Instinct", tier = "Mythic", icon = "⚡", ki = 1.50, power = 3.00, bossPower = 3.50 },
}

TraitConfig.ById = {}
TraitConfig.TierById = {}
for i, t in ipairs(TraitConfig.Tiers) do
	t.order = i
	TraitConfig.TierById[t.id] = t
end
for i, tr in ipairs(TraitConfig.List) do
	tr.order = i
	TraitConfig.ById[tr.id] = tr
end

function TraitConfig.Get(id: string?)
	return id and TraitConfig.ById[id] or nil
end

function TraitConfig.TierOrder(id: string?): number
	local tr = TraitConfig.Get(id)
	return tr and TraitConfig.TierById[tr.tier].order or 0
end

function TraitConfig.TierColor(id: string?): Color3
	local tr = TraitConfig.Get(id)
	return tr and TraitConfig.TierById[tr.tier].color or RGB(170, 170, 185)
end

function TraitConfig.Cost(fighterRarity: string?): number
	return TraitConfig.RerollCost[fighterRarity or "Common"] or 1
end

-- Fighterin öz çarpanları
function TraitConfig.KiMult(id: string?): number
	local tr = TraitConfig.Get(id)
	return tr and tr.ki or 1
end
function TraitConfig.PowerMult(id: string?, boss: boolean?): number
	local tr = TraitConfig.Get(id)
	if not tr then return 1 end
	if boss and tr.bossPower then return tr.bossPower end
	return tr.power or 1
end
function TraitConfig.XPMult(id: string?): number
	local tr = TraitConfig.Get(id)
	return tr and tr.xp or 1
end

-- Pad-dakı fighterlərin trait-lərindən komanda Ki çarpanı (items = item siyahısı)
function TraitConfig.TeamKiMult(items): number
	local stack, best = 0, 0
	for _, item in ipairs(items) do
		local tr = TraitConfig.Get(item.trait)
		if tr then
			stack += tr.teamKi or 0
			best = math.max(best, tr.auraKi or 0)
		end
	end
	return (1 + math.min(stack, TraitConfig.TeamKiCap)) * (1 + best)
end

-- Komandadakı ən yaxşı drop luck (0.15 = +15%)
function TraitConfig.DropLuck(items): number
	local best = 0
	for _, item in ipairs(items) do
		local tr = TraitConfig.Get(item.trait)
		if tr and tr.dropLuck then best = math.max(best, tr.dropLuck) end
	end
	return best
end

-- Luck (məs. Gods' Blessing 1.5x Trait Luck): LuckFrom və yuxarı tierlərin çəkisi luck dəfə artır
TraitConfig.LuckFrom = "Rare"
local function tierWeight(t, luck: number?): number
	if luck and luck > 1 and t.order >= TraitConfig.TierById[TraitConfig.LuckFrom].order then
		return t.chance * luck
	end
	return t.chance
end

-- Faktiki tier faizi luck ilə (Grades üçün)
function TraitConfig.TierChanceLuck(tierId: string, luck: number?): number
	local total = 0
	for _, t in ipairs(TraitConfig.Tiers) do total += tierWeight(t, luck) end
	local t = TraitConfig.TierById[tierId]
	return t and tierWeight(t, luck) / total * 100 or 0
end

-- minTierOrder: pity üçün; luck: tier şans çarpanı
function TraitConfig.Roll(rng: Random, minTierOrder: number?, luck: number?): string
	local min = minTierOrder or 1
	local total = 0
	for _, t in ipairs(TraitConfig.Tiers) do
		if t.order >= min then total += tierWeight(t, luck) end
	end
	local roll = rng:NextNumber() * total
	local tier = TraitConfig.Tiers[#TraitConfig.Tiers]
	for _, t in ipairs(TraitConfig.Tiers) do
		if t.order >= min then
			roll -= tierWeight(t, luck)
			if roll <= 0 then tier = t break end
		end
	end
	local pool = {}
	for _, tr in ipairs(TraitConfig.List) do
		if tr.tier == tier.id then table.insert(pool, tr.id) end
	end
	return pool[rng:NextInteger(1, #pool)]
end

-- Tierin faizi (cəmi 100)
function TraitConfig.TierChance(tierId: string): number
	local total = 0
	for _, t in ipairs(TraitConfig.Tiers) do total += t.chance end
	local t = TraitConfig.TierById[tierId]
	return t and t.chance / total * 100 or 0
end

-- Fighterin pity sayğacları (item.tp): köhnə rəqəm formatını da oxuyur -> { [tier] = n }
function TraitConfig.PityOf(item): { [string]: number }
	local tp = item and item.tp
	if type(tp) == "table" then return tp end
	return { [TraitConfig.PityTier] = tonumber(tp) or 0 }
end

-- Trait loqosu (yalnız client): tier rəngli brilyant + trait ikonu. id = nil -> boş (❔) nişan
function TraitConfig.Badge(parent: Instance, id: string?, size: UDim2, pos: UDim2?): Frame
	local tr = TraitConfig.Get(id)
	local tier = tr and TraitConfig.TierById[tr.tier]
	local color = tier and tier.color or RGB(90, 88, 110)
	local holder = Instance.new("Frame")
	holder.Name = "TraitBadge"
	holder.BackgroundTransparency = 1
	holder.Size = size
	holder.Position = pos or UDim2.new()
	local ar = Instance.new("UIAspectRatioConstraint"); ar.Parent = holder
	local gem = Instance.new("Frame")
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Position = UDim2.fromScale(0.5, 0.5)
	gem.Size = UDim2.fromScale(0.72, 0.72)
	gem.Rotation = 45
	gem.BackgroundColor3 = Color3.new(1, 1, 1)
	gem.BorderSizePixel = 0
	gem.Parent = holder
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.18, 0); c.Parent = gem
	local g = Instance.new("UIGradient")
	g.Rotation = -45
	if tier and tier.rainbow then
		local keys = {}
		for i = 0, 6 do table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.7, 1))) end
		g.Color = ColorSequence.new(keys)
	else
		g.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color:Lerp(Color3.new(0, 0, 0), 0.45))
	end
	g.Parent = gem
	local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = color:Lerp(Color3.new(1, 1, 1), 0.5); st.Parent = gem
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.52)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	icon.Font = Enum.Font.FredokaOne
	icon.TextScaled = true
	icon.Text = tr and tr.icon or "❔"
	icon.TextColor3 = Color3.new(1, 1, 1)
	icon.ZIndex = gem.ZIndex + 1
	icon.Parent = holder
	holder.Parent = parent
	return holder
end

-- Bonus mətni: "x1.5 Ki • x2 Power (x3.5 vs Bosses) • +3% Team Ki"
function TraitConfig.BonusText(tr): string
	if type(tr) == "string" then tr = TraitConfig.Get(tr) end
	if not tr then return "" end
	local parts = {}
	if tr.ki then table.insert(parts, "x" .. tr.ki .. " Ki") end
	if tr.power then table.insert(parts, "x" .. tr.power .. " Power") end
	if tr.bossPower then table.insert(parts, "x" .. tr.bossPower .. " Power vs Bosses") end
	if tr.xp then table.insert(parts, "x" .. tr.xp .. " Zenkai XP") end
	if tr.teamKi then table.insert(parts, "+" .. math.floor(tr.teamKi * 100 + 0.5) .. "% Ki to all pads (stacks, max " .. math.floor(TraitConfig.TeamKiCap * 100) .. "%)") end
	if tr.auraKi then table.insert(parts, "+" .. math.floor(tr.auraKi * 100 + 0.5) .. "% Ki to all pads") end
	if tr.dropLuck then table.insert(parts, "+" .. math.floor(tr.dropLuck * 100 + 0.5) .. "% weapon drops (Tower team)") end
	return table.concat(parts, " • ")
end

return TraitConfig
