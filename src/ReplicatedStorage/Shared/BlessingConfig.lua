-- ModuleScript: ReplicatedStorage/Shared/BlessingConfig
-- "Blessed by the Gods": hər 30 dəqiqədən bir server-wide boost (Duration müddətinə).
-- Cədvəl vaxtdan hesablanır (seed = pəncərə nömrəsi) -> bütün serverlər və klientlər eyni boostu görür.
-- Admin məcburi boost: ReplicatedStorage attributes "BlessingForceId" + "BlessingForceEnds" ("none" = söndür).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RGB = Color3.fromRGB

local BlessingConfig = {}

BlessingConfig.Interval = 30 * 60 -- hər 30 dəqiqədən bir başlayır
BlessingConfig.Duration = 10 * 60 -- nə qədər davam edir

-- stat: "ki" (Ki/s), "auraLuck" (aura roll luck), "zenkai" (Zenkai XP), "speed" (WalkSpeed), "rankLuck" (Rankings luck), "variantLuck" (kapsul variant şansı)
BlessingConfig.List = {
	{ id = "Ki", stat = "ki", mult = 1.5, name = "1.5x Ki", desc = "All fighters earn 1.5x Ki/s", icon = "💰", color = RGB(255, 210, 70) },
	{ id = "AuraLuck", stat = "auraLuck", mult = 2, name = "2x Aura Luck", desc = "Aura rolls have 2x luck", icon = "🍀", color = RGB(120, 255, 140) },
	{ id = "Zenkai", stat = "zenkai", mult = 1.5, name = "1.5x Zenkai Grind", desc = "Tower fights give 1.5x Zenkai XP", icon = "🔥", color = RGB(255, 120, 70) },
	{ id = "Speed", stat = "speed", mult = 1.5, name = "1.5x Speed", desc = "Everyone runs 1.5x faster", icon = "⚡", color = RGB(90, 200, 255) },
	{ id = "VariantLuck", stat = "variantLuck", mult = 2, name = "2x Variant Luck", desc = "Capsules hatch Shiny+ variants 2x more often", icon = "🌈", color = RGB(255, 170, 230) },
	{ id = "RankLuck", stat = "rankLuck", mult = 1.5, name = "1.5x Rankings Luck", desc = "Rankings rolls get 1.5x luck (S rank and up)", icon = "👑", color = RGB(220, 120, 255) },
	{ id = "TraitLuck", stat = "traitLuck", mult = 1.5, name = "1.5x Trait Luck", desc = "Trait rolls get 1.5x luck (Rare and up)", icon = "🔮", color = RGB(190, 120, 255) },
}
BlessingConfig.ById = {}
for _, b in ipairs(BlessingConfig.List) do
	BlessingConfig.ById[b.id] = b
end

local function scheduled(window: number)
	local rng = Random.new(window * 7349 + 211)
	return BlessingConfig.List[rng:NextInteger(1, #BlessingConfig.List)]
end

-- Hazırkı vəziyyət: blessing (nil = yoxdur), bitmə vaxtı, növbətinin başlama vaxtı
function BlessingConfig.Current(now: number)
	local window = math.floor(now / BlessingConfig.Interval)
	local start = window * BlessingConfig.Interval
	local nextStart = start + BlessingConfig.Interval

	local forceId = ReplicatedStorage:GetAttribute("BlessingForceId")
	local forceEnds = ReplicatedStorage:GetAttribute("BlessingForceEnds")
	if forceId and type(forceEnds) == "number" and forceEnds > now then
		if forceId == "none" then return nil, nil, nextStart end
		local b = BlessingConfig.ById[forceId]
		if b then return b, forceEnds, nextStart end
	end

	if now < start + BlessingConfig.Duration then
		return scheduled(window), start + BlessingConfig.Duration, nextStart
	end
	return nil, nil, nextStart
end

-- stat çarpanı hazırda (aktiv deyilsə 1)
function BlessingConfig.Mult(stat: string, now: number?): number
	local b = BlessingConfig.Current(now or os.time())
	return (b and b.stat == stat) and b.mult or 1
end

return BlessingConfig
