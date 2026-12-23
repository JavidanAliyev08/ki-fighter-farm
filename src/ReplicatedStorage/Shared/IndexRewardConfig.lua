-- ModuleScript: ReplicatedStorage/Shared/IndexRewardConfig
-- Index completion rewards: discover every fighter of a rarity (any variant counts) -> claim once.
-- Data: data.IndexClaimed{[rarityId] = true}; Action IndexClaim(rarityId) in GameServer; UI in IndexUI.
-- Ki reward = max(kiMin, current income x kiMinutes x 60), so it stays worth it at every stage.
local C = {}

C.Rewards = {
	Common    = { kiMinutes = 5,   kiMin = 2500,     shards = 0,  db = 0, senzu = 0 },
	Uncommon  = { kiMinutes = 10,  kiMin = 15000,    shards = 1,  db = 0, senzu = 0 },
	Rare      = { kiMinutes = 20,  kiMin = 120000,   shards = 3,  db = 1, senzu = 1 },
	Epic      = { kiMinutes = 30,  kiMin = 900000,   shards = 6,  db = 1, senzu = 1 },
	Legendary = { kiMinutes = 45,  kiMin = 6e6,      shards = 10, db = 2, senzu = 2 },
	Mythic    = { kiMinutes = 60,  kiMin = 4e7,      shards = 18, db = 3, senzu = 2 },
	Divine    = { kiMinutes = 90,  kiMin = 3e8,      shards = 30, db = 4, senzu = 3 },
	Secret    = { kiMinutes = 120, kiMin = 2e9,      shards = 50, db = 7, senzu = 5 },
}

-- fighters of a rarity, and how many of them are discovered (Discovered / DiscoveredVariants tables)
function C.Progress(Config, rarityId: string, discovered, discoveredVariants): (number, number)
	local total, have = 0, 0
	for _, f in ipairs(Config.Fighters) do
		if f.rarity == rarityId and not f.fusion and not f.exclusive then -- fusion / Daily exclusive unitləri mükafat üçün tələb olunmur
			total += 1
			local dv = discoveredVariants and discoveredVariants[f.id]
			if (discovered and discovered[f.id]) or (dv and next(dv) ~= nil) then have += 1 end
		end
	end
	return have, total
end

function C.KiAmount(rarityId: string, income: number): number
	local r = C.Rewards[rarityId]
	if not r then return 0 end
	return math.floor(math.max(r.kiMin, (income or 0) * r.kiMinutes * 60))
end

return C
